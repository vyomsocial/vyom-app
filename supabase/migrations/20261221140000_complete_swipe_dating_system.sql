BEGIN;

-- 1. Allow Swipe Like and Mutual Match notification event types on existing user_notifications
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
      'match_created'::text
    ])
  );

CREATE UNIQUE INDEX IF NOT EXISTS user_notifications_swipe_idempotency_idx
  ON public.user_notifications (user_id, actor_id, event_type, entity_id)
  WHERE event_type IN ('profile_like', 'match_created');

CREATE TABLE IF NOT EXISTS public.swipe_match_push_outbox (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  conversation_id text NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  actor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'processing', 'sent', 'failed')),
  attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
  last_error text,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  sent_at timestamptz,
  CONSTRAINT swipe_match_push_outbox_unique UNIQUE (conversation_id, recipient_id)
);

ALTER TABLE public.swipe_match_push_outbox ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.swipe_match_push_outbox FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.swipe_match_push_outbox TO service_role;

-- 2. Ensure direct client writes to public.swipes are never permitted; all writes go via record_swipe RPC
ALTER TABLE public.swipes ENABLE ROW LEVEL SECURITY;
REVOKE INSERT, UPDATE ON TABLE public.swipes FROM PUBLIC, anon, authenticated;

-- 3. Complete atomic, concurrency-safe, adult-only public.record_swipe(p_target_id uuid, p_action text)
CREATE OR REPLACE FUNCTION public.record_swipe(
  p_target_id uuid,
  p_action text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_existing_action text;
  v_matched boolean := false;
  v_conversation_id text;
  v_a uuid;
  v_b uuid;
  v_like_title text;
  v_like_body text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF NOT public.is_current_member_active() THEN
    RAISE EXCEPTION 'Active member account required' USING ERRCODE = '42501';
  END IF;

  -- Dating and matchmaking are strictly 18+ on the server, not just hidden in the UI.
  IF NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'Dating and matchmaking features are available only to adults aged 18 or older.'
      USING ERRCODE = '42501';
  END IF;

  IF p_action IS NULL OR p_action NOT IN ('like', 'pass', 'super_like') THEN
    RAISE EXCEPTION 'Invalid swipe action' USING ERRCODE = '22023';
  END IF;

  IF p_target_id IS NULL
     OR p_target_id = v_user_id
     OR NOT private.vyom_user_is_adult_v1(p_target_id) THEN
    RAISE EXCEPTION 'Dating profile is unavailable' USING ERRCODE = 'P0002';
  END IF;

  IF public.vyom_pair_is_blocked_v1(p_target_id) THEN
    RAISE EXCEPTION 'Profile is unavailable' USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id AND u.deleted_at IS NULL
    LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
    LEFT JOIN public.user_profiles up ON up.user_id = p.id
    WHERE p.id = p_target_id
      AND COALESCE(p.profile_type, 'real_user') = 'real_user'
      AND COALESCE(p.is_suspended, false) = false
      AND COALESCE(p.is_incognito, false) = false
      AND COALESCE(p.is_private, false) = false
      AND COALESCE(pv.profile_visibility, 'connections') <> 'private'
      AND COALESCE(up.safety_review_status, 'none') <> 'escalated'
  ) THEN
    RAISE EXCEPTION 'Profile is unavailable' USING ERRCODE = 'P0002';
  END IF;

  v_a := pg_catalog.least(v_user_id, p_target_id);
  v_b := pg_catalog.greatest(v_user_id, p_target_id);

  -- Serialize concurrent swipes for the same pair to prevent duplicate conversations or missed mutual matches.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_a::text || ':' || v_b::text, 0)
  );

  SELECT s.action
  INTO v_existing_action
  FROM public.swipes s
  WHERE s.user_id = v_user_id
    AND s.target_id = p_target_id::text
  ORDER BY s.created_at DESC NULLS LAST, s.id DESC
  LIMIT 1;

  IF v_existing_action IS NOT NULL AND v_existing_action = p_action THEN
    IF p_action IN ('like', 'super_like') AND EXISTS (
      SELECT 1
      FROM public.swipes s
      WHERE s.user_id = p_target_id
        AND s.target_id = v_user_id::text
        AND s.action IN ('like', 'super_like')
    ) THEN
      v_matched := true;
      SELECT c.id
      INTO v_conversation_id
      FROM public.conversations c
      WHERE c.participant_a = v_a
        AND c.participant_b = v_b
      ORDER BY c.created_at ASC
      LIMIT 1;

      IF v_conversation_id IS NULL THEN
        INSERT INTO public.conversations (id, participant_a, participant_b)
        VALUES (pg_catalog.gen_random_uuid()::text, v_a, v_b)
        ON CONFLICT (participant_a, participant_b) DO NOTHING
        RETURNING id INTO v_conversation_id;

        IF v_conversation_id IS NULL THEN
          SELECT c.id
          INTO v_conversation_id
          FROM public.conversations c
          WHERE c.participant_a = v_a
            AND c.participant_b = v_b
          ORDER BY c.created_at ASC
          LIMIT 1;
        END IF;
      END IF;
    END IF;

    RETURN pg_catalog.jsonb_build_object(
      'action', v_existing_action,
      'duplicate', true,
      'matched', v_matched,
      'conversation_id', CASE WHEN v_matched THEN v_conversation_id ELSE NULL END
    );
  END IF;

  DELETE FROM public.swipes
  WHERE user_id = v_user_id
    AND target_id = p_target_id::text;

  INSERT INTO public.swipes (user_id, target_id, action)
  VALUES (v_user_id, p_target_id::text, p_action);

  IF p_action IN ('like', 'super_like') THEN
    IF EXISTS (
      SELECT 1
      FROM public.swipes s
      WHERE s.user_id = p_target_id
        AND s.target_id = v_user_id::text
        AND s.action IN ('like', 'super_like')
    ) THEN
      v_matched := true;

      SELECT c.id
      INTO v_conversation_id
      FROM public.conversations c
      WHERE c.participant_a = v_a
        AND c.participant_b = v_b
      ORDER BY c.created_at ASC
      LIMIT 1;

      IF v_conversation_id IS NULL THEN
        INSERT INTO public.conversations (id, participant_a, participant_b)
        VALUES (pg_catalog.gen_random_uuid()::text, v_a, v_b)
        ON CONFLICT (participant_a, participant_b) DO NOTHING
        RETURNING id INTO v_conversation_id;

        IF v_conversation_id IS NULL THEN
          SELECT c.id
          INTO v_conversation_id
          FROM public.conversations c
          WHERE c.participant_a = v_a
            AND c.participant_b = v_b
          ORDER BY c.created_at ASC
          LIMIT 1;
        END IF;
      END IF;

      -- Idempotently notify both participants of the mutual match.
      INSERT INTO public.user_notifications (
        user_id, actor_id, event_type, entity_id, title, body
      )
      VALUES
        (
          v_user_id,
          p_target_id,
          'match_created',
          v_conversation_id,
          'It''s a Match!',
          'You both liked each other. Start chatting!'
        ),
        (
          p_target_id,
          v_user_id,
          'match_created',
          v_conversation_id,
          'It''s a Match!',
          'You both liked each other. Start chatting!'
        )
      ON CONFLICT (user_id, actor_id, event_type, entity_id)
        WHERE event_type IN ('profile_like', 'match_created')
        DO NOTHING;

      INSERT INTO public.swipe_match_push_outbox (
        conversation_id, recipient_id, actor_id
      )
      VALUES
        (v_conversation_id, v_user_id, p_target_id),
        (v_conversation_id, p_target_id, v_user_id)
      ON CONFLICT (conversation_id, recipient_id) DO NOTHING;
    ELSE
      v_like_title := CASE
        WHEN p_action = 'super_like' THEN 'New Super Like'
        ELSE 'New Profile Like'
      END;
      v_like_body := CASE
        WHEN p_action = 'super_like' THEN 'Someone super-liked your profile!'
        ELSE 'Someone liked your profile.'
      END;

      -- Idempotently notify the recipient of a new Like / Super Like.
      INSERT INTO public.user_notifications (
        user_id, actor_id, event_type, entity_id, title, body
      )
      VALUES (
        p_target_id,
        v_user_id,
        'profile_like',
        v_user_id::text,
        v_like_title,
        v_like_body
      )
      ON CONFLICT (user_id, actor_id, event_type, entity_id)
        WHERE event_type IN ('profile_like', 'match_created')
        DO NOTHING;
    END IF;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'action', p_action,
    'duplicate', false,
    'matched', v_matched,
    'conversation_id', CASE WHEN v_matched THEN v_conversation_id ELSE NULL END
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.record_swipe(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_swipe(uuid, text) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
