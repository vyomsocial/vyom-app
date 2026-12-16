-- Batch E: Server-Side Entitlements & Google Play Billing Schema (P0-03)
-- Client applications can only read their own entitlement; writes are restricted
-- to service_role via the verify-play-purchase Edge Function.

CREATE TABLE IF NOT EXISTS public.user_entitlements (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  tier text NOT NULL DEFAULT 'free' CHECK (tier IN ('free', 'silver', 'gold', 'velvet_black')),
  status text NOT NULL DEFAULT 'inactive' CHECK (status IN ('inactive', 'active', 'grace_period', 'expired', 'revoked')),
  product_id text,
  purchase_token_hash text,
  expires_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE UNIQUE INDEX IF NOT EXISTS user_entitlements_token_hash_idx
  ON public.user_entitlements (purchase_token_hash)
  WHERE purchase_token_hash IS NOT NULL;

ALTER TABLE public.user_entitlements ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_entitlements FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.user_entitlements TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_entitlements TO service_role;

DROP POLICY IF EXISTS user_entitlements_select_own ON public.user_entitlements;
CREATE POLICY user_entitlements_select_own
  ON public.user_entitlements
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.vyom_get_my_entitlement_v1()
RETURNS TABLE (
  tier text,
  status text,
  product_id text,
  expires_at timestamptz,
  is_active boolean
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

  RETURN QUERY
  SELECT
    e.tier,
    e.status,
    e.product_id,
    e.expires_at,
    (
      e.status IN ('active', 'grace_period')
      AND (e.expires_at IS NULL OR e.expires_at > pg_catalog.now())
    ) AS is_active
  FROM public.user_entitlements e
  WHERE e.user_id = v_user_id;

  IF NOT FOUND THEN
    RETURN QUERY
    SELECT
      'free'::text,
      'inactive'::text,
      NULL::text,
      NULL::timestamptz,
      false;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_get_my_entitlement_v1() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_get_my_entitlement_v1() TO authenticated;

NOTIFY pgrst, 'reload schema';
