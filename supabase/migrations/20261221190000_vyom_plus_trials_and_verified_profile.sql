-- VYOM Plus (Essential / Pro / Elite), 7-Day Free Trial History,
-- and Manual Verified Profile Badge Application & Review System.

-- ---------------------------------------------------------------------------
-- 1. Extend user_entitlements & play_purchase_records for VYOM Plus base plans
-- ---------------------------------------------------------------------------
ALTER TABLE public.user_entitlements
  DROP CONSTRAINT IF EXISTS user_entitlements_tier_check;

ALTER TABLE public.user_entitlements
  ADD CONSTRAINT user_entitlements_tier_check
  CHECK (
    tier IN (
      'free',
      'essential',
      'pro',
      'elite',
      'premium',
      'silver',
      'gold',
      'velvet_black'
    )
  );

ALTER TABLE public.user_entitlements
  ADD COLUMN IF NOT EXISTS base_plan_id text,
  ADD COLUMN IF NOT EXISTS offer_id text,
  ADD COLUMN IF NOT EXISTS is_trial boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS trial_started_at timestamptz,
  ADD COLUMN IF NOT EXISTS trial_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS has_used_trial boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS last_monthly_grant_period text,
  ADD COLUMN IF NOT EXISTS last_granted_tier text;

ALTER TABLE public.play_purchase_records
  ADD COLUMN IF NOT EXISTS base_plan_id text,
  ADD COLUMN IF NOT EXISTS offer_id text,
  ADD COLUMN IF NOT EXISTS is_trial boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS trial_started_at timestamptz,
  ADD COLUMN IF NOT EXISTS trial_ends_at timestamptz;

-- ---------------------------------------------------------------------------
-- 2. Account-level trial history & monthly benefit grant idempotency ledger
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.subscription_trial_history (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  first_product_id text NOT NULL,
  first_base_plan_id text,
  first_offer_id text,
  first_purchase_token_hash text NOT NULL,
  trial_started_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  trial_ends_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.subscription_trial_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS subscription_trial_history_select_own
  ON public.subscription_trial_history;
CREATE POLICY subscription_trial_history_select_own
  ON public.subscription_trial_history
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

REVOKE ALL ON TABLE public.subscription_trial_history FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.subscription_trial_history TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscription_trial_history TO service_role;

CREATE TABLE IF NOT EXISTS public.entitlement_benefit_grants (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  purchase_token_hash text NOT NULL,
  grant_key text NOT NULL,
  tier text NOT NULL,
  boosts_granted integer NOT NULL DEFAULT 0 CHECK (boosts_granted >= 0),
  call_credits_granted integer NOT NULL DEFAULT 0 CHECK (call_credits_granted >= 0),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  UNIQUE (user_id, grant_key)
);

ALTER TABLE public.entitlement_benefit_grants ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.entitlement_benefit_grants FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.entitlement_benefit_grants TO service_role;

-- ---------------------------------------------------------------------------
-- 3. Notification event types for VYOM Plus & Verified Profile Badge
-- ---------------------------------------------------------------------------
ALTER TABLE public.user_notifications
  DROP CONSTRAINT IF EXISTS user_notifications_event_type_check;

ALTER TABLE public.user_notifications
  ADD CONSTRAINT user_notifications_event_type_check
  CHECK (
    event_type = ANY (ARRAY[
      'friend_request'::text,
      'friend_accepted'::text,
      'direct_message'::text,
      'community_comment'::text,
      'community_like'::text,
      'event_rsvp'::text,
      'vibe_reel_like'::text,
      'vibe_reel_comment'::text,
      'support_reply'::text,
      'profile_like'::text,
      'match_created'::text,
      'verification_submitted'::text,
      'verification_approved'::text,
      'verification_rejected'::text,
      'verification_more_info_required'::text,
      'subscription_trial_started'::text,
      'subscription_activated'::text
    ])
  );

-- ---------------------------------------------------------------------------
-- 4. Update vyom_record_play_purchase_v1 with base plan, trial & cycle grants
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.vyom_record_play_purchase_v1(
  uuid,
  text,
  text,
  text,
  text,
  timestamptz,
  boolean,
  integer
);

CREATE OR REPLACE FUNCTION public.vyom_record_play_purchase_v1(
  p_user_id uuid,
  p_product_id text,
  p_purchase_token_hash text,
  p_status text,
  p_order_id text DEFAULT NULL,
  p_expires_at timestamptz DEFAULT NULL,
  p_auto_renewing boolean DEFAULT false,
  p_quantity integer DEFAULT 1,
  p_base_plan_id text DEFAULT NULL,
  p_offer_id text DEFAULT NULL,
  p_is_trial boolean DEFAULT false,
  p_trial_started_at timestamptz DEFAULT NULL,
  p_trial_ends_at timestamptz DEFAULT NULL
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
  v_resolved_tier text := 'free';
  v_effective_active boolean := false;
  v_grant_key text;
  v_boost_grant integer := 0;
  v_call_grant integer := 0;
  v_grant_row_id uuid;
  v_has_used_trial boolean := false;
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

  v_resolved_tier := CASE
    WHEN p_product_id <> 'vyom_premium' THEN 'free'
    WHEN p_base_plan_id = 'essential-149' THEN 'essential'
    WHEN p_base_plan_id = 'pro-499' THEN 'pro'
    WHEN p_base_plan_id = 'elite-799' THEN 'elite'
    ELSE 'premium'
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
        base_plan_id = COALESCE(p_base_plan_id, base_plan_id),
        offer_id = COALESCE(p_offer_id, offer_id),
        is_trial = COALESCE(p_is_trial, is_trial),
        trial_started_at = COALESCE(p_trial_started_at, trial_started_at),
        trial_ends_at = COALESCE(p_trial_ends_at, trial_ends_at),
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
      remaining_quantity,
      base_plan_id,
      offer_id,
      is_trial,
      trial_started_at,
      trial_ends_at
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
        WHEN v_product_type = 'consumable' AND p_status = 'active' THEN p_quantity
        ELSE 0
      END,
      p_base_plan_id,
      p_offer_id,
      COALESCE(p_is_trial, false),
      p_trial_started_at,
      p_trial_ends_at
    );
    v_inserted := true;
  END IF;

  INSERT INTO public.user_entitlements (
    user_id,
    tier,
    status,
    is_active,
    profile_boost_credits,
    call_credits
  )
  VALUES (
    p_user_id,
    'free',
    'inactive',
    false,
    0,
    0
  )
  ON CONFLICT (user_id) DO NOTHING;

  IF v_product_type = 'subscription' THEN
    IF COALESCE(p_is_trial, false) THEN
      INSERT INTO public.subscription_trial_history (
        user_id,
        first_product_id,
        first_base_plan_id,
        first_offer_id,
        first_purchase_token_hash,
        trial_started_at,
        trial_ends_at
      )
      VALUES (
        p_user_id,
        p_product_id,
        p_base_plan_id,
        p_offer_id,
        p_purchase_token_hash,
        COALESCE(p_trial_started_at, pg_catalog.now()),
        COALESCE(p_trial_ends_at, p_expires_at)
      )
      ON CONFLICT (user_id) DO NOTHING;
    END IF;

    SELECT EXISTS (
      SELECT 1 FROM public.subscription_trial_history sth
      WHERE sth.user_id = v_user_id
    )
    INTO v_has_used_trial;

    SELECT
      r.product_id,
      r.purchase_token_hash,
      r.status,
      r.expires_at,
      r.auto_renewing,
      r.base_plan_id,
      r.offer_id,
      r.is_trial,
      r.trial_started_at,
      r.trial_ends_at
    INTO v_subscription
    FROM public.play_purchase_records r
    WHERE r.user_id = v_user_id
      AND r.product_type = 'subscription'
    ORDER BY
      (r.status IN ('active', 'cancelled', 'grace_period')
       AND (r.expires_at IS NULL OR r.expires_at > pg_catalog.now())) DESC,
      r.expires_at DESC NULLS LAST,
      r.updated_at DESC
    LIMIT 1;

    v_effective_active := v_subscription.status IN ('active', 'cancelled', 'grace_period')
      AND (v_subscription.expires_at IS NULL OR v_subscription.expires_at > pg_catalog.now());

    v_resolved_tier := CASE
      WHEN NOT v_effective_active THEN 'free'
      WHEN v_subscription.base_plan_id = 'essential-149' THEN 'essential'
      WHEN v_subscription.base_plan_id = 'pro-499' THEN 'pro'
      WHEN v_subscription.base_plan_id = 'elite-799' THEN 'elite'
      ELSE 'premium'
    END;

    UPDATE public.user_entitlements
    SET tier = v_resolved_tier,
        status = v_subscription.status,
        product_id = v_subscription.product_id,
        purchase_token_hash = v_subscription.purchase_token_hash,
        expires_at = v_subscription.expires_at,
        auto_renewing = v_subscription.auto_renewing,
        is_active = v_effective_active,
        base_plan_id = v_subscription.base_plan_id,
        offer_id = v_subscription.offer_id,
        is_trial = COALESCE(v_subscription.is_trial, false) AND v_effective_active,
        trial_started_at = v_subscription.trial_started_at,
        trial_ends_at = v_subscription.trial_ends_at,
        has_used_trial = v_has_used_trial,
        last_verified_at = pg_catalog.now(),
        updated_at = pg_catalog.now()
    WHERE user_id = v_user_id;

    -- Idempotent monthly credit grant per order/billing cycle (only when active)
    IF v_effective_active AND v_resolved_tier IN ('essential', 'pro', 'elite') THEN
      v_boost_grant := CASE v_resolved_tier
        WHEN 'essential' THEN 1
        WHEN 'pro' THEN 3
        WHEN 'elite' THEN 5
        ELSE 0
      END;
      v_call_grant := CASE v_resolved_tier
        WHEN 'essential' THEN 30
        WHEN 'pro' THEN 150
        WHEN 'elite' THEN 300
        ELSE 0
      END;
      v_grant_key := COALESCE(
        NULLIF(p_order_id, ''),
        p_purchase_token_hash || ':' || pg_catalog.to_char(pg_catalog.now(), 'YYYY-MM')
      );

      INSERT INTO public.entitlement_benefit_grants (
        user_id,
        purchase_token_hash,
        grant_key,
        tier,
        boosts_granted,
        call_credits_granted
      )
      VALUES (
        v_user_id,
        p_purchase_token_hash,
        v_grant_key,
        v_resolved_tier,
        v_boost_grant,
        v_call_grant
      )
      ON CONFLICT (user_id, grant_key) DO NOTHING
      RETURNING id INTO v_grant_row_id;

      IF v_grant_row_id IS NOT NULL THEN
        UPDATE public.user_entitlements
        SET profile_boost_credits = profile_boost_credits + v_boost_grant,
            call_credits = call_credits + v_call_grant,
            last_monthly_grant_period = v_grant_key,
            last_granted_tier = v_resolved_tier,
            updated_at = pg_catalog.now()
        WHERE user_id = v_user_id;
      END IF;
    END IF;

    v_granted := v_inserted AND v_effective_active;
  ELSIF v_inserted AND p_status = 'active' THEN
    UPDATE public.user_entitlements
    SET profile_boost_credits = CASE
          WHEN p_product_id = 'vyom_profile_boost'
            THEN profile_boost_credits + p_quantity
          ELSE profile_boost_credits
        END,
        call_credits = CASE
          WHEN p_product_id = 'vyom_call_credits'
            THEN call_credits + (p_quantity * 5)
          ELSE call_credits
        END,
        last_verified_at = pg_catalog.now(),
        updated_at = pg_catalog.now()
    WHERE user_id = v_user_id;

    v_granted := true;
  END IF;

  RETURN jsonb_build_object(
    'granted', v_granted,
    'duplicate', NOT v_inserted,
    'tier', v_resolved_tier,
    'has_used_trial', v_has_used_trial
  );
END;
$$;

-- Helper for Flutter client to fetch normalized entitlement + trial history
DROP FUNCTION IF EXISTS public.vyom_get_my_entitlement_v1();
CREATE OR REPLACE FUNCTION public.vyom_get_my_entitlement_v1()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_ent public.user_entitlements%ROWTYPE;
  v_has_used_trial boolean := false;
  v_active boolean := false;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_ent
  FROM public.user_entitlements
  WHERE user_id = v_uid;

  SELECT EXISTS (
    SELECT 1 FROM public.subscription_trial_history sth
    WHERE sth.user_id = v_uid
  ) INTO v_has_used_trial;

  v_active := COALESCE(v_ent.is_active, false)
    AND v_ent.status IN ('active', 'cancelled', 'grace_period')
    AND (v_ent.expires_at IS NULL OR v_ent.expires_at > pg_catalog.now());

  RETURN jsonb_build_object(
    'tier', CASE WHEN v_active THEN COALESCE(v_ent.tier, 'free') ELSE 'free' END,
    'status', COALESCE(v_ent.status, 'inactive'),
    'is_active', v_active,
    'product_id', v_ent.product_id,
    'base_plan_id', v_ent.base_plan_id,
    'offer_id', v_ent.offer_id,
    'expires_at', v_ent.expires_at,
    'auto_renewing', COALESCE(v_ent.auto_renewing, false),
    'is_trial', COALESCE(v_ent.is_trial, false) AND v_active,
    'trial_started_at', v_ent.trial_started_at,
    'trial_ends_at', v_ent.trial_ends_at,
    'has_used_trial', v_has_used_trial OR COALESCE(v_ent.has_used_trial, false),
    'profile_boost_credits', COALESCE(v_ent.profile_boost_credits, 0),
    'call_credits', COALESCE(v_ent.call_credits, 0),
    'can_apply_for_verified_badge',
      v_active AND COALESCE(v_ent.tier, 'free') IN ('pro', 'elite', 'velvet_black')
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_get_my_entitlement_v1() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_get_my_entitlement_v1() TO authenticated;

-- ---------------------------------------------------------------------------
-- 5. VYOM Verified Profile Badge Application & Audit System
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.identity_verification_applications (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'draft'
    CHECK (
      status IN (
        'not_applied',
        'draft',
        'submitted',
        'under_review',
        'additional_information_required',
        'approved',
        'rejected',
        'withdrawn',
        'expired'
      )
    ),
  full_legal_name text,
  document_type text
    CHECK (
      document_type IS NULL
      OR document_type IN (
        'passport',
        'national_id',
        'drivers_license',
        'pan_card',
        'aadhaar_masked'
      )
    ),
  document_country text,
  selfie_media_id uuid REFERENCES public.media_assets(id) ON DELETE SET NULL,
  selfie_storage_ref text,
  id_document_media_id uuid REFERENCES public.media_assets(id) ON DELETE SET NULL,
  id_document_storage_ref text,
  consent_accepted boolean NOT NULL DEFAULT false,
  consent_version text,
  consented_at timestamptz,
  applicant_note text,
  membership_tier_at_submission text,
  reviewer_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewer_notes text,
  rejection_reason text,
  requested_info_message text,
  submitted_at timestamptz,
  reviewed_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_identity_verification_active_per_user
  ON public.identity_verification_applications (user_id)
  WHERE status IN ('draft', 'submitted', 'under_review', 'additional_information_required');

CREATE INDEX IF NOT EXISTS idx_identity_verification_status_submitted
  ON public.identity_verification_applications (status, submitted_at DESC);

ALTER TABLE public.identity_verification_applications ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION private.vyom_is_verification_admin_v1(p_uid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_uid IS NOT NULL AND (
    (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    OR EXISTS (
      SELECT 1 FROM public.admin_role_assignments ara
      WHERE ara.user_id = p_uid
        AND pg_catalog.upper(ara.role) IN ('SUPER_ADMIN', 'ADMIN', 'VERIFICATION_REVIEWER', 'MODERATOR', 'TRUST_SAFETY')
    )
  );
$$;

DROP POLICY IF EXISTS identity_verification_apps_select_own
  ON public.identity_verification_applications;
CREATE POLICY identity_verification_apps_select_own
  ON public.identity_verification_applications
  FOR SELECT TO authenticated
  USING (
    user_id = auth.uid()
    OR private.vyom_is_verification_admin_v1(auth.uid())
  );

REVOKE ALL ON TABLE public.identity_verification_applications FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.identity_verification_applications TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.identity_verification_applications TO service_role;

CREATE TABLE IF NOT EXISTS public.identity_verification_audit_logs (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  application_id uuid NOT NULL REFERENCES public.identity_verification_applications(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  actor_role text NOT NULL CHECK (actor_role IN ('applicant', 'admin', 'system')),
  action text NOT NULL,
  previous_status text,
  new_status text,
  reason text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS idx_identity_verification_audit_app
  ON public.identity_verification_audit_logs (application_id, created_at DESC);

ALTER TABLE public.identity_verification_audit_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.identity_verification_audit_logs FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON TABLE public.identity_verification_audit_logs TO service_role;

-- Update R2 private media read gate so admins and owners can access verification media safely
CREATE OR REPLACE FUNCTION public.vyom_can_read_media_asset_v1(p_media_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_owner_id uuid;
  v_purpose text;
  v_reference text;
  v_is_admin boolean := false;
BEGIN
  IF v_viewer_id IS NULL OR p_media_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT ma.owner_id, ma.purpose
  INTO v_owner_id, v_purpose
  FROM public.media_assets ma
  WHERE ma.id = p_media_id
    AND ma.status = 'ready';

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF v_viewer_id = v_owner_id THEN
    RETURN true;
  END IF;

  v_is_admin := (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    OR EXISTS (
      SELECT 1
      FROM public.admin_role_assignments ara
      WHERE ara.user_id = v_viewer_id
        AND pg_catalog.upper(ara.role) IN ('SUPER_ADMIN', 'ADMIN', 'VERIFICATION_REVIEWER', 'MODERATOR', 'TRUST_SAFETY')
    );

  v_reference := 'r2://' || v_owner_id::text || '/' || p_media_id::text;

  CASE v_purpose
    WHEN 'profile_avatar', 'profile_gallery', 'profile_cover' THEN
      RETURN public.is_current_member_active()
        AND public.vyom_can_view_profile_media_v1(v_owner_id);
    WHEN 'chat_attachment' THEN
      RETURN EXISTS (
        SELECT 1
        FROM public.messages m
        JOIN public.conversations c ON c.id = m.conversation_id
        WHERE pg_catalog.strpos(m.content, v_reference) > 0
          AND (
            (c.participant_a = v_viewer_id AND public.vyom_can_message_user_v1(c.participant_b))
            OR
            (c.participant_b = v_viewer_id AND public.vyom_can_message_user_v1(c.participant_a))
          )
      );
    WHEN 'story' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.stories s
          JOIN public.profiles p ON p.id = s.user_id
          WHERE s.media_url = v_reference
            AND s.expires_at > pg_catalog.now()
            AND COALESCE(p.is_suspended, false) = false
            AND (
              (COALESCE(p.is_private, false) = false AND COALESCE(p.is_incognito, false) = false)
              OR EXISTS (
                SELECT 1 FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id AND uf.target_id = s.user_id::text
              )
            )
            AND NOT EXISTS (
              SELECT 1 FROM public.explore_user_controls e
              WHERE e.control = 'block'
                AND (
                  (e.user_id = v_viewer_id AND e.target_user_id = s.user_id)
                  OR (e.target_user_id = v_viewer_id AND e.user_id = s.user_id)
                )
            )
        );
    WHEN 'community_post' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.community_posts cp
          WHERE cp.user_id = v_owner_id
            AND cp.media_object_key = v_reference
            AND public.is_explore_post_visible(cp.id, v_viewer_id)
        );
    WHEN 'reel' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.vyom_reels r
          JOIN public.profiles p ON p.id = r.user_id
          WHERE r.object_key = v_reference
            AND r.status = 'published'
            AND COALESCE(p.is_suspended, false) = false
            AND (
              COALESCE(p.is_private, false) = false
              OR EXISTS (
                SELECT 1 FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id AND uf.target_id = r.user_id::text
              )
            )
            AND (r.user_id = v_viewer_id OR COALESCE(p.is_incognito, false) = false)
            AND NOT EXISTS (
              SELECT 1 FROM public.explore_user_controls e
              WHERE e.control = 'block'
                AND (
                  (e.user_id = v_viewer_id AND e.target_user_id = r.user_id)
                  OR (e.target_user_id = v_viewer_id AND e.user_id = r.user_id)
                )
            )
        );
    WHEN 'verification' THEN
      RETURN v_is_admin
        AND (
          EXISTS (
            SELECT 1
            FROM public.verification_submissions vs
            WHERE vs.storage_path = v_reference
          )
          OR EXISTS (
            SELECT 1
            FROM public.identity_verification_applications iva
            WHERE iva.selfie_media_id = p_media_id
               OR iva.id_document_media_id = p_media_id
               OR iva.selfie_storage_ref = v_reference
               OR iva.id_document_storage_ref = v_reference
          )
        );
    ELSE
      RETURN false;
  END CASE;
END;
$$;

-- Submit or resubmit a VYOM Verified Profile Badge application
CREATE OR REPLACE FUNCTION public.vyom_submit_identity_verification_v1(
  p_full_legal_name text,
  p_document_type text,
  p_document_country text,
  p_selfie_storage_ref text,
  p_id_document_storage_ref text,
  p_consent_accepted boolean,
  p_consent_version text DEFAULT 'vyom-verified-consent-v1',
  p_applicant_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile record;
  v_entitlement record;
  v_existing public.identity_verification_applications%ROWTYPE;
  v_has_pro_or_elite boolean := false;
  v_selfie_media_id uuid;
  v_id_media_id uuid;
  v_app_id uuid;
  v_prev_status text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  IF NOT private.vyom_user_is_adult_v1(v_uid) THEN
    RAISE EXCEPTION 'Verified Profile Badge is available to verified adults only'
      USING ERRCODE = '42501';
  END IF;

  SELECT id, is_suspended, is_verified
  INTO v_profile
  FROM public.profiles
  WHERE id = v_uid;

  IF NOT FOUND OR COALESCE(v_profile.is_suspended, false) THEN
    RAISE EXCEPTION 'This account is not eligible for verification'
      USING ERRCODE = '42501';
  END IF;

  IF COALESCE(v_profile.is_verified, false) THEN
    RAISE EXCEPTION 'Your profile is already verified'
      USING ERRCODE = '22023';
  END IF;

  IF p_consent_accepted IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Explicit verification consent is required'
      USING ERRCODE = '22023';
  END IF;

  IF p_full_legal_name IS NULL OR pg_catalog.btrim(p_full_legal_name) = '' THEN
    RAISE EXCEPTION 'Full legal name is required' USING ERRCODE = '22023';
  END IF;

  IF p_document_type IS NULL OR p_document_type NOT IN (
    'passport', 'national_id', 'drivers_license', 'pan_card', 'aadhaar_masked'
  ) THEN
    RAISE EXCEPTION 'Valid government ID document type is required' USING ERRCODE = '22023';
  END IF;

  IF p_selfie_storage_ref IS NULL OR p_selfie_storage_ref !~ '^r2://[0-9a-f-]{36}$'
     OR p_id_document_storage_ref IS NULL OR p_id_document_storage_ref !~ '^r2://[0-9a-f-]{36}$' THEN
    RAISE EXCEPTION 'Private verification selfie and government ID document are required'
      USING ERRCODE = '22023';
  END IF;

  v_selfie_media_id := pg_catalog.substr(p_selfie_storage_ref, 6)::uuid;
  v_id_media_id := pg_catalog.substr(p_id_document_storage_ref, 6)::uuid;

  IF NOT EXISTS (
    SELECT 1 FROM public.media_assets m
    WHERE m.id = v_selfie_media_id
      AND m.owner_id = v_uid
      AND m.purpose = 'verification'
      AND m.status = 'ready'
  ) OR NOT EXISTS (
    SELECT 1 FROM public.media_assets m
    WHERE m.id = v_id_media_id
      AND m.owner_id = v_uid
      AND m.purpose = 'verification'
      AND m.status = 'ready'
  ) THEN
    RAISE EXCEPTION 'Verification media files must belong to your account and be uploaded privately'
      USING ERRCODE = '42501';
  END IF;

  SELECT tier, status, is_active, expires_at
  INTO v_entitlement
  FROM public.user_entitlements
  WHERE user_id = v_uid;

  v_has_pro_or_elite := COALESCE(v_entitlement.is_active, false)
    AND v_entitlement.status IN ('active', 'cancelled', 'grace_period')
    AND (v_entitlement.expires_at IS NULL OR v_entitlement.expires_at > pg_catalog.now())
    AND v_entitlement.tier IN ('pro', 'elite', 'velvet_black');

  SELECT *
  INTO v_existing
  FROM public.identity_verification_applications
  WHERE user_id = v_uid
    AND status IN ('draft', 'submitted', 'under_review', 'additional_information_required')
  ORDER BY created_at DESC
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    IF v_existing.status IN ('submitted', 'under_review') THEN
      RAISE EXCEPTION 'You already have a verification application under review'
        USING ERRCODE = '23505';
    END IF;
    -- Existing 'draft' requires Pro/Elite; 'additional_information_required' may finish review
    IF v_existing.status = 'draft' AND NOT v_has_pro_or_elite THEN
      RAISE EXCEPTION 'Active VYOM Plus Pro or Elite membership is required to apply for a Verified Profile Badge'
        USING ERRCODE = '42501';
    END IF;

    v_prev_status := v_existing.status;
    UPDATE public.identity_verification_applications
    SET status = 'submitted',
        full_legal_name = pg_catalog.btrim(p_full_legal_name),
        document_type = p_document_type,
        document_country = NULLIF(pg_catalog.btrim(COALESCE(p_document_country, '')), ''),
        selfie_media_id = v_selfie_media_id,
        selfie_storage_ref = p_selfie_storage_ref,
        id_document_media_id = v_id_media_id,
        id_document_storage_ref = p_id_document_storage_ref,
        consent_accepted = true,
        consent_version = COALESCE(NULLIF(p_consent_version, ''), 'vyom-verified-consent-v1'),
        consented_at = pg_catalog.now(),
        applicant_note = NULLIF(pg_catalog.btrim(COALESCE(p_applicant_note, '')), ''),
        membership_tier_at_submission = COALESCE(v_entitlement.tier, v_existing.membership_tier_at_submission),
        submitted_at = COALESCE(v_existing.submitted_at, pg_catalog.now()),
        updated_at = pg_catalog.now()
    WHERE id = v_existing.id
    RETURNING id INTO v_app_id;
  ELSE
    IF NOT v_has_pro_or_elite THEN
      RAISE EXCEPTION 'Active VYOM Plus Pro or Elite membership is required to apply for a Verified Profile Badge'
        USING ERRCODE = '42501';
    END IF;

    v_prev_status := 'not_applied';
    INSERT INTO public.identity_verification_applications (
      user_id,
      status,
      full_legal_name,
      document_type,
      document_country,
      selfie_media_id,
      selfie_storage_ref,
      id_document_media_id,
      id_document_storage_ref,
      consent_accepted,
      consent_version,
      consented_at,
      applicant_note,
      membership_tier_at_submission,
      submitted_at
    )
    VALUES (
      v_uid,
      'submitted',
      pg_catalog.btrim(p_full_legal_name),
      p_document_type,
      NULLIF(pg_catalog.btrim(COALESCE(p_document_country, '')), ''),
      v_selfie_media_id,
      p_selfie_storage_ref,
      v_id_media_id,
      p_id_document_storage_ref,
      true,
      COALESCE(NULLIF(p_consent_version, ''), 'vyom-verified-consent-v1'),
      pg_catalog.now(),
      NULLIF(pg_catalog.btrim(COALESCE(p_applicant_note, '')), ''),
      v_entitlement.tier,
      pg_catalog.now()
    )
    RETURNING id INTO v_app_id;
  END IF;

  INSERT INTO public.identity_verification_audit_logs (
    application_id, actor_id, actor_role, action, previous_status, new_status
  )
  VALUES (
    v_app_id,
    v_uid,
    'applicant',
    CASE WHEN v_prev_status = 'additional_information_required' THEN 'resubmitted' ELSE 'submitted' END,
    v_prev_status,
    'submitted'
  );

  INSERT INTO public.user_notifications (
    user_id, actor_id, event_type, title, body, entity_id
  )
  VALUES (
    v_uid,
    v_uid,
    'verification_submitted',
    'Verification Application Submitted',
    'We received your VYOM Verified Profile application. Our Trust & Safety team will review it shortly.',
    v_app_id::text
  );

  RETURN jsonb_build_object(
    'application_id', v_app_id,
    'status', 'submitted',
    'submitted_at', pg_catalog.now()
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_submit_identity_verification_v1(
  text, text, text, text, text, boolean, text, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_submit_identity_verification_v1(
  text, text, text, text, text, boolean, text, text
) TO authenticated;

CREATE OR REPLACE FUNCTION public.vyom_withdraw_identity_verification_v1(
  p_application_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_app public.identity_verification_applications%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_app
  FROM public.identity_verification_applications
  WHERE id = p_application_id
    AND user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verification application not found' USING ERRCODE = 'P0002';
  END IF;

  IF v_app.status NOT IN ('draft', 'submitted', 'under_review', 'additional_information_required') THEN
    RAISE EXCEPTION 'Only pending applications can be withdrawn' USING ERRCODE = '22023';
  END IF;

  UPDATE public.identity_verification_applications
  SET status = 'withdrawn',
      updated_at = pg_catalog.now()
  WHERE id = p_application_id;

  INSERT INTO public.identity_verification_audit_logs (
    application_id, actor_id, actor_role, action, previous_status, new_status
  )
  VALUES (
    p_application_id, v_uid, 'applicant', 'withdrawn', v_app.status, 'withdrawn'
  );

  RETURN jsonb_build_object('application_id', p_application_id, 'status', 'withdrawn');
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_withdraw_identity_verification_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_withdraw_identity_verification_v1(uuid) TO authenticated;

-- Admin review RPC (service_role from Admin Panel API or authenticated Trust & Safety admin)
CREATE OR REPLACE FUNCTION public.vyom_admin_review_identity_verification_v1(
  p_application_id uuid,
  p_decision text,
  p_reason text DEFAULT NULL,
  p_reviewer_notes text DEFAULT NULL,
  p_actor_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_is_service boolean := COALESCE(
    COALESCE(NULLIF(pg_catalog.current_setting('request.jwt.claim.role', true), ''), auth.role()) = 'service_role'
    AND COALESCE(pg_catalog.current_setting('role', true), '') <> 'authenticated'
    AND current_user IN ('service_role', 'postgres', 'supabase_admin'),
    false
  );
  v_caller_uid uuid := COALESCE(p_actor_id, auth.uid());
  v_is_admin boolean := false;
  v_app public.identity_verification_applications%ROWTYPE;
  v_notif_event text;
  v_notif_title text;
  v_notif_body text;
BEGIN
  IF v_is_service IS DISTINCT FROM true THEN
    IF auth.uid() IS NULL THEN
      RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    v_is_admin := COALESCE((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
      OR EXISTS (
        SELECT 1 FROM public.admin_role_assignments ara
        WHERE ara.user_id = auth.uid()
          AND pg_catalog.upper(ara.role) IN ('SUPER_ADMIN', 'ADMIN', 'VERIFICATION_REVIEWER', 'MODERATOR', 'TRUST_SAFETY')
      );
    IF v_is_admin IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Admin permissions required to review identity verification'
        USING ERRCODE = '42501';
    END IF;
    v_caller_uid := auth.uid();
  END IF;

  IF p_decision IS NULL OR p_decision NOT IN (
    'under_review',
    'approved',
    'rejected',
    'additional_information_required'
  ) THEN
    RAISE EXCEPTION 'Invalid verification review decision' USING ERRCODE = '22023';
  END IF;

  IF p_decision IN ('rejected', 'additional_information_required')
     AND (p_reason IS NULL OR pg_catalog.btrim(p_reason) = '') THEN
    RAISE EXCEPTION 'A reason or instruction message is required for this decision'
      USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_app
  FROM public.identity_verification_applications
  WHERE id = p_application_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verification application not found' USING ERRCODE = 'P0002';
  END IF;

  IF v_app.status NOT IN ('submitted', 'under_review', 'additional_information_required') THEN
    RAISE EXCEPTION 'Application in status % cannot be reviewed', v_app.status
      USING ERRCODE = '22023';
  END IF;

  UPDATE public.identity_verification_applications
  SET status = p_decision,
      reviewer_id = v_caller_uid,
      reviewer_notes = COALESCE(NULLIF(pg_catalog.btrim(COALESCE(p_reviewer_notes, '')), ''), reviewer_notes),
      rejection_reason = CASE
        WHEN p_decision = 'rejected' THEN pg_catalog.btrim(p_reason)
        ELSE rejection_reason
      END,
      requested_info_message = CASE
        WHEN p_decision = 'additional_information_required' THEN pg_catalog.btrim(p_reason)
        ELSE requested_info_message
      END,
      reviewed_at = CASE
        WHEN p_decision IN ('approved', 'rejected', 'additional_information_required')
          THEN pg_catalog.now()
        ELSE reviewed_at
      END,
      updated_at = pg_catalog.now()
  WHERE id = p_application_id;

  IF p_decision = 'approved' THEN
    UPDATE public.profiles
    SET is_verified = true,
        updated_at = pg_catalog.now()
    WHERE id = v_app.user_id;
  END IF;

  INSERT INTO public.identity_verification_audit_logs (
    application_id,
    actor_id,
    actor_role,
    action,
    previous_status,
    new_status,
    reason
  )
  VALUES (
    p_application_id,
    v_caller_uid,
    'admin',
    p_decision,
    v_app.status,
    p_decision,
    NULLIF(pg_catalog.btrim(COALESCE(p_reason, '')), '')
  );

  IF p_decision IN ('approved', 'rejected', 'additional_information_required') THEN
    v_notif_event := CASE p_decision
      WHEN 'approved' THEN 'verification_approved'
      WHEN 'rejected' THEN 'verification_rejected'
      ELSE 'verification_more_info_required'
    END;
    v_notif_title := CASE p_decision
      WHEN 'approved' THEN 'You are VYOM Verified!'
      WHEN 'rejected' THEN 'Verification Application Update'
      ELSE 'Additional Info Needed for Verification'
    END;
    v_notif_body := CASE p_decision
      WHEN 'approved' THEN 'Your VYOM Verified Profile Badge is now active on your profile.'
      WHEN 'rejected' THEN 'Your verification application could not be approved: ' || pg_catalog.btrim(p_reason)
      ELSE 'Please update your verification application: ' || pg_catalog.btrim(p_reason)
    END;

    INSERT INTO public.user_notifications (
      user_id, actor_id, event_type, title, body, entity_id
    )
    VALUES (
      v_app.user_id,
      COALESCE(v_caller_uid, v_app.user_id),
      v_notif_event,
      v_notif_title,
      v_notif_body,
      p_application_id::text
    );
  END IF;

  RETURN jsonb_build_object(
    'application_id', p_application_id,
    'user_id', v_app.user_id,
    'previous_status', v_app.status,
    'status', p_decision
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_admin_review_identity_verification_v1(
  uuid, text, text, text, uuid
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_admin_review_identity_verification_v1(
  uuid, text, text, text, uuid
) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
