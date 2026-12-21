CREATE TABLE IF NOT EXISTS public.guardian_consent_challenges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  guardian_email text NOT NULL,
  token_hash text NOT NULL UNIQUE,
  revocation_token_hash text,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'verified', 'declined', 'expired', 'revoked')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  expires_at timestamptz NOT NULL,
  used_at timestamptz,
  verified_at timestamptz,
  revocation_expires_at timestamptz,
  delivery_status text NOT NULL DEFAULT 'prepared'
    CHECK (delivery_status IN ('prepared', 'accepted', 'failed')),
  provider_accepted_at timestamptz,
  attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count >= 0)
);

CREATE UNIQUE INDEX IF NOT EXISTS guardian_consent_revocation_token_hash_uidx
  ON public.guardian_consent_challenges (revocation_token_hash)
  WHERE revocation_token_hash IS NOT NULL;
CREATE INDEX IF NOT EXISTS guardian_consent_challenges_user_status_created_idx
  ON public.guardian_consent_challenges (user_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS guardian_consent_challenges_user_created_idx
  ON public.guardian_consent_challenges (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.guardian_consent_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  challenge_id uuid REFERENCES public.guardian_consent_challenges(id) ON DELETE SET NULL,
  event_type text NOT NULL,
  actor text NOT NULL DEFAULT 'system',
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.guardian_consent_challenges
  ADD COLUMN IF NOT EXISTS revocation_token_hash text,
  ADD COLUMN IF NOT EXISTS revocation_expires_at timestamptz,
  ADD COLUMN IF NOT EXISTS delivery_status text NOT NULL DEFAULT 'prepared',
  ADD COLUMN IF NOT EXISTS provider_accepted_at timestamptz,
  ADD COLUMN IF NOT EXISTS attempt_count integer NOT NULL DEFAULT 0;
ALTER TABLE public.guardian_consent_challenges
  DROP CONSTRAINT IF EXISTS guardian_consent_challenges_status_check;
ALTER TABLE public.guardian_consent_challenges
  ADD CONSTRAINT guardian_consent_challenges_status_check
  CHECK (status IN ('pending', 'verified', 'declined', 'expired', 'revoked'));
ALTER TABLE public.guardian_consent_challenges
  DROP CONSTRAINT IF EXISTS guardian_consent_challenges_delivery_status_check;
ALTER TABLE public.guardian_consent_challenges
  ADD CONSTRAINT guardian_consent_challenges_delivery_status_check
  CHECK (delivery_status IN ('prepared', 'accepted', 'failed'));
ALTER TABLE public.guardian_consent_challenges
  DROP CONSTRAINT IF EXISTS guardian_consent_challenges_attempt_count_check;
ALTER TABLE public.guardian_consent_challenges
  ADD CONSTRAINT guardian_consent_challenges_attempt_count_check
  CHECK (attempt_count >= 0);

ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_parental_consent_status_check;
ALTER TABLE public.user_profiles
  ADD CONSTRAINT user_profiles_parental_consent_status_check
  CHECK (parental_consent_status IN (
    'not_required',
    'pending_verification',
    'verified',
    'declined',
    'revoked'
  ));

ALTER TABLE public.guardian_consent_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guardian_consent_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.guardian_consent_challenges FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.guardian_consent_audit FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.guardian_consent_challenges TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.guardian_consent_audit TO service_role;

CREATE OR REPLACE FUNCTION private.vyom_invalidate_guardian_challenges_on_email_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF lower(coalesce(NEW.parent_guardian_email, '')) IS DISTINCT FROM
     lower(coalesce(OLD.parent_guardian_email, '')) THEN
    WITH invalidated AS (
      UPDATE public.guardian_consent_challenges AS challenge
      SET status = CASE
            WHEN challenge.status = 'verified' THEN 'revoked'
            ELSE 'expired'
          END,
          used_at = coalesce(challenge.used_at, now()),
          revocation_token_hash = NULL,
          revocation_expires_at = NULL
      WHERE challenge.user_id = NEW.user_id
        AND challenge.status IN ('pending', 'verified')
      RETURNING challenge.id, challenge.status
    )
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    SELECT NEW.user_id,
           invalidated.id,
           'guardian_email_changed_challenge_invalidated',
           'system',
           jsonb_build_object('resulting_status', invalidated.status)
    FROM invalidated;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS vyom_guardian_email_invalidate_challenges
  ON public.user_profiles;
CREATE TRIGGER vyom_guardian_email_invalidate_challenges
AFTER UPDATE OF parent_guardian_email ON public.user_profiles
FOR EACH ROW
EXECUTE FUNCTION private.vyom_invalidate_guardian_challenges_on_email_change();

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_request_status_v1()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile public.user_profiles%ROWTYPE;
  v_last_request timestamptz;
  v_has_request boolean;
  v_cooldown integer := 60;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = v_user_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'profile_missing');
  END IF;

  SELECT max(created_at), count(*) > 0
  INTO v_last_request, v_has_request
  FROM public.guardian_consent_challenges
  WHERE user_id = v_user_id;

  RETURN jsonb_build_object(
    'ok', true,
    'status', coalesce(v_profile.parental_consent_status, 'not_required'),
    'guardian_email', v_profile.parent_guardian_email,
    'verified_at', v_profile.parental_consent_verified_at,
    'has_request', coalesce(v_has_request, false),
    'can_request',
      v_profile.account_eligibility = 'teen_safeguarded'
      AND v_profile.parental_consent_status IN ('pending_verification', 'revoked')
      AND (v_last_request IS NULL OR v_last_request <= now() - make_interval(secs => v_cooldown)),
    'cooldown_seconds_remaining',
      CASE
        WHEN v_last_request IS NULL OR v_last_request <= now() - make_interval(secs => v_cooldown)
          THEN 0
        ELSE greatest(1, ceil(extract(epoch FROM (v_last_request + make_interval(secs => v_cooldown) - now())))::integer)
      END
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_update_email_v1(p_guardian_email text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile public.user_profiles%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;
  IF p_guardian_email IS NULL
     OR length(btrim(p_guardian_email)) > 254
     OR p_guardian_email !~* '^[A-Z0-9.!#$%&''*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?(?:\.[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?)+$' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_email');
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = v_user_id
  FOR UPDATE;

  IF NOT FOUND OR v_profile.account_eligibility IS DISTINCT FROM 'teen_safeguarded' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_eligible');
  END IF;
  IF lower(btrim(v_profile.parent_guardian_email)) = lower(btrim(p_guardian_email)) THEN
    RETURN jsonb_build_object('ok', true, 'unchanged', true);
  END IF;

  UPDATE public.user_profiles
  SET parent_guardian_email = lower(btrim(p_guardian_email)),
      parental_consent_status = 'pending_verification',
      parental_consent_verified_at = NULL,
      updated_at = now()
  WHERE user_id = v_user_id;

  INSERT INTO public.guardian_consent_audit (user_id, event_type, actor, metadata)
  VALUES (v_user_id, 'guardian_email_changed', 'user', '{}'::jsonb);

  RETURN jsonb_build_object('ok', true, 'unchanged', false);
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_prepare_v1(
  p_user_id uuid,
  p_token_hash text,
  p_revocation_token_hash text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile public.user_profiles%ROWTYPE;
  v_recent_count integer;
  v_last_request timestamptz;
  v_challenge_id uuid;
  v_expires_at timestamptz;
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL
     OR p_token_hash !~ '^[0-9a-f]{64}$'
     OR p_revocation_token_hash !~ '^[0-9a-f]{64}$'
     OR p_token_hash = p_revocation_token_hash THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_request');
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = p_user_id
  FOR UPDATE;
  IF NOT FOUND
     OR v_profile.account_eligibility IS DISTINCT FROM 'teen_safeguarded'
     OR v_profile.parental_consent_status IS NULL
     OR v_profile.parental_consent_status NOT IN ('pending_verification', 'revoked')
     OR v_profile.parent_guardian_email IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_eligible');
  END IF;

  SELECT count(*), max(created_at)
  INTO v_recent_count, v_last_request
  FROM public.guardian_consent_challenges
  WHERE user_id = p_user_id
    AND created_at > now() - interval '1 hour';

  IF v_recent_count >= 5 THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'rate_limited');
  END IF;
  IF v_last_request IS NOT NULL AND v_last_request > now() - interval '60 seconds' THEN
    RETURN jsonb_build_object(
      'ok', false,
      'reason', 'cooldown',
      'retry_after_seconds',
      greatest(1, ceil(extract(epoch FROM (v_last_request + interval '60 seconds' - now())))::integer)
    );
  END IF;

  WITH invalidated AS (
    UPDATE public.guardian_consent_challenges AS challenge
    SET status = 'expired',
        used_at = coalesce(challenge.used_at, now()),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE challenge.user_id = p_user_id
      AND challenge.status = 'pending'
    RETURNING challenge.id
  )
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  SELECT p_user_id, invalidated.id, 'guardian_consent_challenge_superseded', 'system', '{}'::jsonb
  FROM invalidated;

  v_expires_at := now() + interval '24 hours';
  INSERT INTO public.guardian_consent_challenges (
    user_id,
    guardian_email,
    token_hash,
    revocation_token_hash,
    status,
    expires_at,
    revocation_expires_at
  )
  VALUES (
    p_user_id,
    lower(btrim(v_profile.parent_guardian_email)),
    p_token_hash,
    p_revocation_token_hash,
    'pending',
    v_expires_at,
    now() + interval '2 years'
  )
  RETURNING id INTO v_challenge_id;

  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  VALUES (
    p_user_id,
    v_challenge_id,
    'guardian_consent_request_prepared',
    'user',
    jsonb_build_object('expires_at', v_expires_at)
  );

  RETURN jsonb_build_object(
    'ok', true,
    'challenge_id', v_challenge_id,
    'guardian_email', lower(btrim(v_profile.parent_guardian_email)),
    'expires_at', v_expires_at
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_finalize_delivery_v1(
  p_user_id uuid,
  p_challenge_id uuid,
  p_provider_accepted boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile public.user_profiles%ROWTYPE;
  v_challenge public.guardian_consent_challenges%ROWTYPE;
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = p_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'profile_missing');
  END IF;

  SELECT * INTO v_challenge
  FROM public.guardian_consent_challenges
  WHERE id = p_challenge_id AND user_id = p_user_id
  FOR UPDATE;
  IF NOT FOUND
     OR v_challenge.status IS DISTINCT FROM 'pending'
     OR v_challenge.expires_at <= now()
     OR v_profile.parent_guardian_email IS NULL
     OR lower(v_challenge.guardian_email) IS DISTINCT FROM lower(v_profile.parent_guardian_email) THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'challenge_unavailable');
  END IF;

  IF p_provider_accepted THEN
    UPDATE public.guardian_consent_challenges
    SET delivery_status = 'accepted',
        provider_accepted_at = now()
    WHERE id = v_challenge.id;
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    VALUES (
      p_user_id, v_challenge.id, 'guardian_email_provider_accepted', 'system', '{}'::jsonb
    );
    RETURN jsonb_build_object('ok', true, 'delivery_status', 'accepted');
  END IF;

  UPDATE public.guardian_consent_challenges
  SET delivery_status = 'failed',
      status = 'expired',
      used_at = coalesce(used_at, now()),
      revocation_token_hash = NULL,
      revocation_expires_at = NULL
  WHERE id = v_challenge.id;
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  VALUES (
    p_user_id, v_challenge.id, 'guardian_email_provider_rejected', 'system', '{}'::jsonb
  );
  RETURN jsonb_build_object('ok', true, 'delivery_status', 'failed');
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_decide_v1(
  p_token_hash text,
  p_decision text,
  p_revocation_token_hash text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid;
  v_profile public.user_profiles%ROWTYPE;
  v_challenge public.guardian_consent_challenges%ROWTYPE;
  v_latest_id uuid;
  v_now timestamptz := now();
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF p_token_hash IS NULL OR p_token_hash !~ '^[0-9a-f]{64}$'
     OR p_decision IS NULL OR p_decision NOT IN ('approve', 'decline') THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_token');
  END IF;
  IF p_decision = 'approve'
     AND (p_revocation_token_hash IS NULL
       OR p_revocation_token_hash !~ '^[0-9a-f]{64}$'
       OR p_token_hash = p_revocation_token_hash) THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_request');
  END IF;

  SELECT user_id INTO v_user_id
  FROM public.guardian_consent_challenges
  WHERE token_hash = p_token_hash;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_token');
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'profile_missing');
  END IF;

  SELECT * INTO v_challenge
  FROM public.guardian_consent_challenges
  WHERE token_hash = p_token_hash AND user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_token');
  END IF;
  IF v_challenge.status IS DISTINCT FROM 'pending' THEN
    UPDATE public.guardian_consent_challenges
    SET attempt_count = attempt_count + 1
    WHERE id = v_challenge.id;
    RETURN jsonb_build_object('ok', false, 'reason', 'already_used');
  END IF;
  IF v_challenge.expires_at IS NULL OR v_challenge.expires_at <= v_now THEN
    UPDATE public.guardian_consent_challenges
    SET status = 'expired', used_at = coalesce(used_at, v_now)
    WHERE id = v_challenge.id;
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    VALUES (v_user_id, v_challenge.id, 'guardian_consent_token_expired', 'system', '{}'::jsonb);
    RETURN jsonb_build_object('ok', false, 'reason', 'expired');
  END IF;
  IF v_profile.account_eligibility IS DISTINCT FROM 'teen_safeguarded'
     OR v_profile.parental_consent_status IS DISTINCT FROM 'pending_verification'
     OR v_profile.parent_guardian_email IS NULL
     OR lower(v_profile.parent_guardian_email) IS DISTINCT FROM lower(v_challenge.guardian_email) THEN
    UPDATE public.guardian_consent_challenges
    SET status = 'expired',
        used_at = coalesce(used_at, v_now),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE id = v_challenge.id;
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    VALUES (v_user_id, v_challenge.id, 'guardian_consent_token_invalidated', 'system', '{}'::jsonb);
    RETURN jsonb_build_object('ok', false, 'reason', 'guardian_email_changed');
  END IF;

  SELECT id INTO v_latest_id
  FROM public.guardian_consent_challenges
  WHERE user_id = v_user_id AND status = 'pending'
  ORDER BY created_at DESC, id DESC
  LIMIT 1;
  IF v_latest_id IS DISTINCT FROM v_challenge.id THEN
    UPDATE public.guardian_consent_challenges
    SET status = 'expired',
        used_at = coalesce(used_at, v_now),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE id = v_challenge.id;
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    VALUES (v_user_id, v_challenge.id, 'guardian_consent_token_superseded', 'system', '{}'::jsonb);
    RETURN jsonb_build_object('ok', false, 'reason', 'superseded');
  END IF;

  WITH invalidated AS (
    UPDATE public.guardian_consent_challenges AS challenge
    SET status = CASE
          WHEN challenge.status = 'verified' THEN 'revoked'
          ELSE 'expired'
        END,
        used_at = coalesce(challenge.used_at, v_now),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE challenge.user_id = v_user_id
      AND challenge.id <> v_challenge.id
      AND challenge.status IN ('pending', 'verified')
    RETURNING challenge.id, challenge.status
  )
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  SELECT v_user_id,
         invalidated.id,
         'guardian_consent_prior_challenge_invalidated',
         'system',
         jsonb_build_object('resulting_status', invalidated.status)
  FROM invalidated;

  IF p_decision = 'approve' THEN
    UPDATE public.guardian_consent_challenges
    SET status = 'verified',
        used_at = v_now,
        verified_at = v_now,
        revocation_token_hash = p_revocation_token_hash,
        revocation_expires_at = v_now + interval '2 years'
    WHERE id = v_challenge.id;
    UPDATE public.user_profiles
    SET parental_consent_status = 'verified',
        parental_consent_verified_at = v_now,
        updated_at = v_now
    WHERE user_id = v_user_id;
    INSERT INTO public.guardian_consent_audit (
      user_id, challenge_id, event_type, actor, metadata
    )
    VALUES (v_user_id, v_challenge.id, 'guardian_consent_approved', 'guardian', '{}'::jsonb);
    RETURN jsonb_build_object('ok', true, 'status', 'verified');
  END IF;

  UPDATE public.guardian_consent_challenges
  SET status = 'declined',
      used_at = v_now,
      revocation_token_hash = NULL,
      revocation_expires_at = NULL
  WHERE id = v_challenge.id;
  UPDATE public.user_profiles
  SET parental_consent_status = 'declined',
      parental_consent_verified_at = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id;
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  VALUES (v_user_id, v_challenge.id, 'guardian_consent_declined', 'guardian', '{}'::jsonb);
  RETURN jsonb_build_object('ok', true, 'status', 'declined');
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_guardian_revoke_v1(
  p_revocation_token_hash text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid;
  v_profile public.user_profiles%ROWTYPE;
  v_challenge public.guardian_consent_challenges%ROWTYPE;
  v_now timestamptz := now();
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF p_revocation_token_hash IS NULL
     OR p_revocation_token_hash !~ '^[0-9a-f]{64}$' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_token');
  END IF;
  SELECT user_id INTO v_user_id
  FROM public.guardian_consent_challenges
  WHERE revocation_token_hash = p_revocation_token_hash;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'invalid_token');
  END IF;

  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'profile_missing');
  END IF;
  SELECT * INTO v_challenge
  FROM public.guardian_consent_challenges
  WHERE revocation_token_hash = p_revocation_token_hash
    AND user_id = v_user_id
  FOR UPDATE;
  IF NOT FOUND
     OR v_challenge.status IS DISTINCT FROM 'verified'
     OR v_challenge.revocation_expires_at IS NULL
     OR v_challenge.revocation_expires_at <= v_now
     OR lower(v_challenge.guardian_email) IS DISTINCT FROM lower(v_profile.parent_guardian_email)
     OR v_profile.parental_consent_status IS DISTINCT FROM 'verified' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'revocation_unavailable');
  END IF;

  UPDATE public.user_profiles
  SET parental_consent_status = 'revoked',
      parental_consent_verified_at = NULL,
      updated_at = v_now
  WHERE user_id = v_user_id;

  WITH invalidated AS (
    UPDATE public.guardian_consent_challenges AS challenge
    SET status = 'revoked',
        used_at = coalesce(challenge.used_at, v_now),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE challenge.user_id = v_user_id
      AND challenge.status IN ('pending', 'verified')
    RETURNING challenge.id
  )
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  SELECT v_user_id, invalidated.id, 'guardian_consent_revoked_by_guardian', 'guardian', '{}'::jsonb
  FROM invalidated;

  RETURN jsonb_build_object('ok', true, 'status', 'revoked');
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_user_revoke_v1(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile public.user_profiles%ROWTYPE;
  v_now timestamptz := now();
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_profile
  FROM public.user_profiles
  WHERE user_id = p_user_id
  FOR UPDATE;
  IF NOT FOUND
     OR v_profile.account_eligibility IS DISTINCT FROM 'teen_safeguarded'
     OR v_profile.parental_consent_status IS DISTINCT FROM 'verified' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_verified');
  END IF;

  UPDATE public.user_profiles
  SET parental_consent_status = 'revoked',
      parental_consent_verified_at = NULL,
      updated_at = v_now
  WHERE user_id = p_user_id;
  WITH invalidated AS (
    UPDATE public.guardian_consent_challenges AS challenge
    SET status = 'revoked',
        used_at = coalesce(challenge.used_at, v_now),
        revocation_token_hash = NULL,
        revocation_expires_at = NULL
    WHERE challenge.user_id = p_user_id
      AND challenge.status IN ('pending', 'verified')
    RETURNING challenge.id
  )
  INSERT INTO public.guardian_consent_audit (
    user_id, challenge_id, event_type, actor, metadata
  )
  SELECT p_user_id, invalidated.id, 'guardian_consent_withdrawn_by_user', 'user', '{}'::jsonb
  FROM invalidated;
  RETURN jsonb_build_object('ok', true, 'status', 'revoked');
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_guardian_consent_request_status_v1()
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_update_email_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_prepare_v1(uuid, text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_finalize_delivery_v1(uuid, uuid, boolean)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_decide_v1(text, text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_guardian_revoke_v1(text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_guardian_consent_user_revoke_v1(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_request_status_v1()
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_update_email_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_prepare_v1(uuid, text, text)
  TO service_role;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_finalize_delivery_v1(uuid, uuid, boolean)
  TO service_role;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_decide_v1(text, text, text)
  TO service_role;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_guardian_revoke_v1(text)
  TO service_role;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_user_revoke_v1(uuid)
  TO service_role;
