BEGIN;

ALTER TABLE public.user_entitlements
  ADD COLUMN IF NOT EXISTS auto_renewing boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS last_verified_at timestamptz,
  ADD COLUMN IF NOT EXISTS profile_boost_credits integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS call_credits integer NOT NULL DEFAULT 0;

UPDATE public.user_entitlements
SET is_active = tier IN ('premium', 'silver', 'gold', 'velvet_black')
    AND status IN ('active', 'cancelled', 'grace_period')
    AND (expires_at IS NULL OR expires_at > pg_catalog.now());

ALTER TABLE public.user_entitlements
  DROP CONSTRAINT IF EXISTS user_entitlements_tier_check,
  DROP CONSTRAINT IF EXISTS user_entitlements_status_check,
  DROP CONSTRAINT IF EXISTS user_entitlements_profile_boost_credits_check,
  DROP CONSTRAINT IF EXISTS user_entitlements_call_credits_check;

ALTER TABLE public.user_entitlements
  ADD CONSTRAINT user_entitlements_tier_check
    CHECK (tier IN ('free', 'premium', 'silver', 'gold', 'velvet_black')),
  ADD CONSTRAINT user_entitlements_status_check
    CHECK (
      status IN (
        'inactive',
        'pending',
        'active',
        'cancelled',
        'grace_period',
        'on_hold',
        'paused',
        'expired',
        'revoked',
        'refunded'
      )
    ),
  ADD CONSTRAINT user_entitlements_profile_boost_credits_check
    CHECK (profile_boost_credits >= 0),
  ADD CONSTRAINT user_entitlements_call_credits_check
    CHECK (call_credits >= 0);

CREATE TABLE IF NOT EXISTS public.play_purchase_records (
  purchase_token_hash text PRIMARY KEY
    CHECK (purchase_token_hash ~ '^[0-9a-f]{64}$'),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  product_id text NOT NULL
    CHECK (product_id IN (
      'vyom_premium',
      'vyom_profile_boost',
      'vyom_call_credits'
    )),
  product_type text NOT NULL
    CHECK (product_type IN ('subscription', 'consumable')),
  status text NOT NULL
    CHECK (
      status IN (
        'pending',
        'active',
        'cancelled',
        'grace_period',
        'on_hold',
        'paused',
        'expired',
        'revoked',
        'refunded'
      )
    ),
  order_id text,
  expires_at timestamptz,
  auto_renewing boolean NOT NULL DEFAULT false,
  quantity integer NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 1 AND 100),
  remaining_quantity integer NOT NULL DEFAULT 0
    CHECK (remaining_quantity BETWEEN 0 AND quantity),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT play_purchase_records_product_id_type_pair_check CHECK (
    (product_id = 'vyom_premium' AND product_type = 'subscription')
    OR
    (product_id IN ('vyom_profile_boost', 'vyom_call_credits')
      AND product_type = 'consumable')
  )
);

CREATE INDEX IF NOT EXISTS play_purchase_records_user_product_idx
  ON public.play_purchase_records(user_id, product_type, created_at);

ALTER TABLE public.play_purchase_records ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.play_purchase_records
  FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.play_purchase_records
  TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_record_play_purchase_v1(
  p_user_id uuid,
  p_product_id text,
  p_purchase_token_hash text,
  p_status text,
  p_order_id text DEFAULT NULL,
  p_expires_at timestamptz DEFAULT NULL,
  p_auto_renewing boolean DEFAULT false,
  p_quantity integer DEFAULT 1
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_product_type text;
  v_existing public.play_purchase_records%ROWTYPE;
  v_inserted boolean := false;
  v_granted boolean := false;
  v_subscription record;
  v_user_id uuid := p_user_id;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'Service role required'
      USING ERRCODE = '42501';
  END IF;

  IF p_user_id IS NULL
     OR p_product_id IS NULL
     OR p_purchase_token_hash IS NULL
     OR p_status IS NULL
     OR p_quantity IS NULL
     OR p_product_id NOT IN (
       'vyom_premium',
       'vyom_profile_boost',
       'vyom_call_credits'
     )
     OR p_purchase_token_hash !~ '^[0-9a-f]{64}$'
     OR p_status NOT IN (
       'pending',
       'active',
       'cancelled',
       'grace_period',
       'on_hold',
       'paused',
       'expired',
       'revoked',
       'refunded'
     )
     OR p_quantity NOT BETWEEN 1 AND 100 THEN
    RAISE EXCEPTION 'Invalid verified Google Play purchase'
      USING ERRCODE = '22023';
  END IF;

  IF NOT private.vyom_user_is_adult_v1(p_user_id) THEN
    RAISE EXCEPTION 'Google Play benefits are available to adults only'
      USING ERRCODE = '42501';
  END IF;

  v_product_type := CASE
    WHEN p_product_id = 'vyom_premium' THEN 'subscription'
    ELSE 'consumable'
  END;

  SELECT *
  INTO v_existing
  FROM public.play_purchase_records
  WHERE purchase_token_hash = p_purchase_token_hash
  FOR UPDATE;

  IF FOUND THEN
    IF v_existing.user_id <> p_user_id
       OR v_existing.product_id <> p_product_id
       OR v_existing.product_type <> v_product_type THEN
      RAISE EXCEPTION 'Purchase token is already associated with another account or product'
        USING ERRCODE = '23505';
    END IF;

    IF v_product_type = 'consumable'
       AND v_existing.status IN ('revoked', 'refunded')
       AND p_status = 'active' THEN
      RETURN jsonb_build_object('granted', false, 'duplicate', true);
    END IF;

    IF v_product_type = 'consumable'
       AND v_existing.status = 'active'
       AND p_status IN ('revoked', 'refunded')
       AND v_existing.remaining_quantity > 0 THEN
      UPDATE public.user_entitlements
      SET profile_boost_credits = CASE
            WHEN p_product_id = 'vyom_profile_boost'
              THEN greatest(0, profile_boost_credits - v_existing.remaining_quantity)
            ELSE profile_boost_credits
          END,
          call_credits = CASE
            WHEN p_product_id = 'vyom_call_credits'
              THEN greatest(0, call_credits - v_existing.remaining_quantity)
            ELSE call_credits
          END
      WHERE user_id = p_user_id;
    END IF;

    UPDATE public.play_purchase_records
    SET status = p_status,
        order_id = COALESCE(p_order_id, order_id),
        expires_at = p_expires_at,
        auto_renewing = p_auto_renewing,
        remaining_quantity = CASE
          WHEN v_product_type = 'consumable'
               AND p_status IN ('revoked', 'refunded') THEN 0
          ELSE remaining_quantity
        END,
        updated_at = pg_catalog.now()
    WHERE purchase_token_hash = p_purchase_token_hash;
  ELSE
    INSERT INTO public.play_purchase_records (
      purchase_token_hash,
      user_id,
      product_id,
      product_type,
      status,
      order_id,
      expires_at,
      auto_renewing,
      quantity,
      remaining_quantity
    )
    VALUES (
      p_purchase_token_hash,
      p_user_id,
      p_product_id,
      v_product_type,
      p_status,
      p_order_id,
      p_expires_at,
      p_auto_renewing,
      p_quantity,
      CASE
        WHEN v_product_type = 'consumable' AND p_status = 'active'
          THEN p_quantity
        ELSE 0
      END
    );
    v_inserted := true;
  END IF;

  IF v_product_type = 'consumable' THEN
    IF v_inserted AND p_status = 'active' THEN
      IF p_product_id = 'vyom_profile_boost' THEN
        INSERT INTO public.user_entitlements (
          user_id,
          tier,
          status,
          profile_boost_credits,
          last_verified_at
        )
        VALUES (
          p_user_id,
          'free',
          'inactive',
          p_quantity,
          pg_catalog.now()
        )
        ON CONFLICT (user_id) DO UPDATE
        SET profile_boost_credits =
              user_entitlements.profile_boost_credits + EXCLUDED.profile_boost_credits,
            last_verified_at = pg_catalog.now();
      ELSE
        INSERT INTO public.user_entitlements (
          user_id,
          tier,
          status,
          call_credits,
          last_verified_at
        )
        VALUES (
          p_user_id,
          'free',
          'inactive',
          p_quantity,
          pg_catalog.now()
        )
        ON CONFLICT (user_id) DO UPDATE
        SET call_credits =
              user_entitlements.call_credits + EXCLUDED.call_credits,
            last_verified_at = pg_catalog.now();
      END IF;
      v_granted := true;
    ELSIF p_status IN ('revoked', 'refunded')
       AND v_existing.remaining_quantity > 0 THEN
      UPDATE public.user_entitlements
      SET last_verified_at = pg_catalog.now()
      WHERE user_id = p_user_id;
    END IF;

    RETURN jsonb_build_object(
      'granted', v_granted,
      'duplicate', NOT v_inserted
    );
  END IF;

  SELECT r.product_id,
         r.purchase_token_hash,
         r.status,
         r.expires_at,
         r.auto_renewing
  INTO v_subscription
  FROM public.play_purchase_records r
  WHERE r.user_id = p_user_id
    AND r.product_type = 'subscription'
    AND r.status IN ('active', 'cancelled', 'grace_period')
    AND r.expires_at > pg_catalog.now()
  ORDER BY r.expires_at DESC, r.updated_at DESC
  LIMIT 1;

  IF FOUND THEN
    INSERT INTO public.user_entitlements (
      user_id,
      tier,
      status,
      product_id,
      purchase_token_hash,
      expires_at,
      auto_renewing,
      is_active,
      last_verified_at
    )
    VALUES (
      p_user_id,
      'premium',
      v_subscription.status,
      v_subscription.product_id,
      v_subscription.purchase_token_hash,
      v_subscription.expires_at,
      v_subscription.auto_renewing,
      true,
      pg_catalog.now()
    )
    ON CONFLICT (user_id) DO UPDATE
    SET tier = 'premium',
        status = EXCLUDED.status,
        product_id = EXCLUDED.product_id,
        purchase_token_hash = EXCLUDED.purchase_token_hash,
        expires_at = EXCLUDED.expires_at,
        auto_renewing = EXCLUDED.auto_renewing,
        is_active = EXCLUDED.is_active,
        last_verified_at = pg_catalog.now();
  ELSE
    INSERT INTO public.user_entitlements (
      user_id,
      tier,
      status,
      product_id,
      purchase_token_hash,
      expires_at,
      auto_renewing,
      is_active,
      last_verified_at
    )
    VALUES (
      p_user_id,
      'free',
      p_status,
      p_product_id,
      p_purchase_token_hash,
      p_expires_at,
      false,
      false,
      pg_catalog.now()
    )
    ON CONFLICT (user_id) DO UPDATE
    SET tier = 'free',
        status = EXCLUDED.status,
        product_id = EXCLUDED.product_id,
        purchase_token_hash = EXCLUDED.purchase_token_hash,
        expires_at = EXCLUDED.expires_at,
        auto_renewing = false,
        is_active = false,
        last_verified_at = pg_catalog.now();
  END IF;

  RETURN jsonb_build_object(
    'granted',
      p_status IN ('active', 'cancelled', 'grace_period')
      AND p_expires_at > pg_catalog.now(),
    'duplicate', NOT v_inserted
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_record_play_purchase_v1(
  uuid, text, text, text, text, timestamptz, boolean, integer
) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_record_play_purchase_v1(
  uuid, text, text, text, text, timestamptz, boolean, integer
) TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_consume_billing_credit_v1(
  p_product_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_purchase public.play_purchase_records%ROWTYPE;
BEGIN
  IF v_user_id IS NULL
     OR NOT private.vyom_user_is_adult_v1(v_user_id)
     OR p_product_id NOT IN ('vyom_profile_boost', 'vyom_call_credits') THEN
    RAISE EXCEPTION 'This billing credit is unavailable'
      USING ERRCODE = '42501';
  END IF;

  SELECT *
  INTO v_purchase
  FROM public.play_purchase_records
  WHERE user_id = v_user_id
    AND product_id = p_product_id
    AND status = 'active'
    AND remaining_quantity > 0
  ORDER BY created_at
  LIMIT 1
  FOR UPDATE SKIP LOCKED;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No verified credit is available'
      USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.play_purchase_records
  SET remaining_quantity = remaining_quantity - 1,
      updated_at = pg_catalog.now()
  WHERE purchase_token_hash = v_purchase.purchase_token_hash;

  IF p_product_id = 'vyom_profile_boost' THEN
    UPDATE public.user_entitlements
    SET profile_boost_credits = profile_boost_credits - 1
    WHERE user_id = v_user_id
      AND profile_boost_credits > 0;
  ELSE
    UPDATE public.user_entitlements
    SET call_credits = call_credits - 1
    WHERE user_id = v_user_id
      AND call_credits > 0;
  END IF;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verified credit balance is inconsistent'
      USING ERRCODE = '23514';
  END IF;

  RETURN jsonb_build_object('consumed', true, 'productId', p_product_id);
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_consume_billing_credit_v1(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_consume_billing_credit_v1(text)
  TO authenticated;

DROP FUNCTION IF EXISTS public.vyom_get_my_entitlement_v1();

CREATE OR REPLACE FUNCTION public.vyom_get_my_entitlement_v1()
RETURNS TABLE (
  tier text,
  status text,
  product_id text,
  expires_at timestamptz,
  is_active boolean,
  auto_renewing boolean,
  profile_boost_credits integer,
  call_credits integer
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;

  IF NOT private.vyom_user_is_adult_v1(v_user_id) THEN
    RETURN QUERY
    SELECT 'free'::text, 'inactive'::text, NULL::text, NULL::timestamptz,
      false, false, 0, 0;
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    COALESCE(e.tier, 'free'),
    COALESCE(e.status, 'inactive'),
    e.product_id,
    e.expires_at,
    (
      e.tier = 'premium'
      AND e.status IN ('active', 'cancelled', 'grace_period')
      AND e.expires_at > pg_catalog.now()
    ) AS is_active,
    COALESCE(e.auto_renewing, false),
    COALESCE(e.profile_boost_credits, 0),
    COALESCE(e.call_credits, 0)
  FROM public.user_entitlements e
  WHERE e.user_id = v_user_id;

  IF NOT FOUND THEN
    RETURN QUERY
    SELECT 'free'::text, 'inactive'::text, NULL::text, NULL::timestamptz,
      false, false, 0, 0;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_get_my_entitlement_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_get_my_entitlement_v1()
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
