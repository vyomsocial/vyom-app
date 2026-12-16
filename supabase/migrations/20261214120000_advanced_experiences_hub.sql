-- VYOM Advanced Experiences Hub: 12 Social & Premium Experiences + Safety
-- Idempotent, RLS-enforced migration reusing existing profiles, conversations,
-- user_entitlements, and adult-eligibility guards.

BEGIN;

-- ---------------------------------------------------------------------------
-- 1. VOICE PERSONALITY PROFILE
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.voice_profile_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  storage_bucket text NOT NULL DEFAULT 'voice-intros',
  object_path text NOT NULL,
  duration_seconds integer NOT NULL CHECK (duration_seconds BETWEEN 1 AND 60),
  format text NOT NULL DEFAULT 'm4a',
  file_size_bytes bigint NOT NULL CHECK (file_size_bytes > 0 AND file_size_bytes <= 10485760),
  visibility text NOT NULL DEFAULT 'connections' CHECK (visibility IN ('public', 'connections', 'private')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id)
);

ALTER TABLE public.voice_profile_assets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS voice_profile_assets_owner_all ON public.voice_profile_assets;
CREATE POLICY voice_profile_assets_owner_all
  ON public.voice_profile_assets FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS voice_profile_assets_read_permitted ON public.voice_profile_assets;
CREATE POLICY voice_profile_assets_read_permitted
  ON public.voice_profile_assets FOR SELECT TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND NOT EXISTS (
      SELECT 1 FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND ((e.user_id = (SELECT auth.uid()) AND e.target_user_id = voice_profile_assets.user_id)
          OR (e.target_user_id = (SELECT auth.uid()) AND e.user_id = voice_profile_assets.user_id))
    )
    AND (
      user_id = (SELECT auth.uid())
      OR visibility = 'public'
      OR (
        visibility = 'connections'
        AND EXISTS (
          SELECT 1 FROM public.user_follows uf
          WHERE uf.follower_id = (SELECT auth.uid())
            AND uf.target_id::text = voice_profile_assets.user_id::text
        )
      )
    )
  );

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'voice-intros',
  'voice-intros',
  false,
  10485760,
  ARRAY['audio/mp4', 'audio/aac', 'audio/mpeg', 'audio/wav', 'audio/ogg', 'audio/x-m4a']
)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS voice_intros_owner_insert ON storage.objects;
CREATE POLICY voice_intros_owner_insert
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'voice-intros'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS voice_intros_owner_update ON storage.objects;
CREATE POLICY voice_intros_owner_update
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'voice-intros'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS voice_intros_owner_delete ON storage.objects;
CREATE POLICY voice_intros_owner_delete
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'voice-intros'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS voice_intros_read_authorized ON storage.objects;
CREATE POLICY voice_intros_read_authorized
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'voice-intros'
    AND (
      (storage.foldername(name))[1] = (SELECT auth.uid())::text
      OR EXISTS (
        SELECT 1 FROM public.voice_profile_assets v
        WHERE v.object_path = name
          AND (
            v.visibility = 'public'
            OR (
              v.visibility = 'connections'
              AND EXISTS (
                SELECT 1 FROM public.user_follows uf
                WHERE uf.follower_id = (SELECT auth.uid())
                  AND uf.target_id::text = v.user_id::text
              )
            )
          )
      )
    )
  );

-- ---------------------------------------------------------------------------
-- 2. CHAT MINI GAMES
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.mini_game_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id text REFERENCES public.conversations(id) ON DELETE CASCADE,
  game_type text NOT NULL CHECK (game_type IN ('this_or_that', 'would_you_rather', 'two_truths_one_lie', 'guess_my_answer', 'rapid_fire')),
  inviter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  invitee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'completed', 'rejected', 'expired')),
  current_turn_user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  current_round integer NOT NULL DEFAULT 1,
  total_rounds integer NOT NULL DEFAULT 3 CHECK (total_rounds BETWEEN 1 AND 10),
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '48 hours'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (inviter_id <> invitee_id)
);

CREATE TABLE IF NOT EXISTS public.mini_game_answers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES public.mini_game_sessions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  round_number integer NOT NULL CHECK (round_number >= 1),
  answer_text text NOT NULL CHECK (length(btrim(answer_text)) BETWEEN 1 AND 500),
  is_correct boolean,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (session_id, user_id, round_number)
);

ALTER TABLE public.mini_game_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mini_game_answers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS mini_game_sessions_participant_select ON public.mini_game_sessions;
CREATE POLICY mini_game_sessions_participant_select
  ON public.mini_game_sessions FOR SELECT TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND ((SELECT auth.uid()) = inviter_id OR (SELECT auth.uid()) = invitee_id)
  );

DROP POLICY IF EXISTS mini_game_sessions_inviter_insert ON public.mini_game_sessions;
CREATE POLICY mini_game_sessions_inviter_insert
  ON public.mini_game_sessions FOR INSERT TO authenticated
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND inviter_id = (SELECT auth.uid())
    AND NOT EXISTS (
      SELECT 1 FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND ((e.user_id = inviter_id AND e.target_user_id = invitee_id)
          OR (e.target_user_id = inviter_id AND e.user_id = invitee_id))
    )
  );

DROP POLICY IF EXISTS mini_game_sessions_participant_update ON public.mini_game_sessions;
CREATE POLICY mini_game_sessions_participant_update
  ON public.mini_game_sessions FOR UPDATE TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND ((SELECT auth.uid()) = inviter_id OR (SELECT auth.uid()) = invitee_id)
    AND expires_at > now()
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND ((SELECT auth.uid()) = inviter_id OR (SELECT auth.uid()) = invitee_id)
  );

DROP POLICY IF EXISTS mini_game_answers_participant_all ON public.mini_game_answers;
CREATE POLICY mini_game_answers_participant_all
  ON public.mini_game_answers FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND EXISTS (
      SELECT 1 FROM public.mini_game_sessions s
      WHERE s.id = mini_game_answers.session_id
        AND ((SELECT auth.uid()) = s.inviter_id OR (SELECT auth.uid()) = s.invitee_id)
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND user_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.mini_game_sessions s
      WHERE s.id = mini_game_answers.session_id
        AND s.status = 'active'
        AND s.expires_at > now()
        AND ((SELECT auth.uid()) = s.inviter_id OR (SELECT auth.uid()) = s.invitee_id)
    )
  );

-- ---------------------------------------------------------------------------
-- 3. DAILY VYOM QUESTION
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.daily_questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  question_date date NOT NULL UNIQUE,
  question_text text NOT NULL,
  options jsonb NOT NULL DEFAULT '[]'::jsonb,
  category text NOT NULL DEFAULT 'connection',
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.daily_question_answers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  question_id uuid NOT NULL REFERENCES public.daily_questions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  selected_option text NOT NULL,
  allow_similar_discovery boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (question_id, user_id)
);

ALTER TABLE public.daily_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.daily_question_answers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS daily_questions_read_auth ON public.daily_questions;
CREATE POLICY daily_questions_read_auth
  ON public.daily_questions FOR SELECT TO authenticated
  USING (is_active = true);

DROP POLICY IF EXISTS daily_question_answers_own_all ON public.daily_question_answers;
CREATE POLICY daily_question_answers_own_all
  ON public.daily_question_answers FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS daily_question_answers_discover_optin ON public.daily_question_answers;
CREATE POLICY daily_question_answers_discover_optin
  ON public.daily_question_answers FOR SELECT TO authenticated
  USING (
    allow_similar_discovery = true
    AND private.vyom_current_user_is_adult_v1()
  );

INSERT INTO public.daily_questions (question_date, question_text, options, category)
VALUES
  (CURRENT_DATE, 'What makes a first conversation feel effortless?', '["Shared humor", "Deep curiosity", "Good listening", "Similar music or hobbies"]'::jsonb, 'connection'),
  (CURRENT_DATE + 1, 'How do you like to spend a free Sunday?', '["Long coffee walk", "Cooking at home", "Exploring a new place", "Quiet reading or music"]'::jsonb, 'lifestyle'),
  (CURRENT_DATE + 2, 'What matters most to you in a close bond?', '["Honesty & trust", "Emotional support", "Shared goals", "Playful energy"]'::jsonb, 'values')
ON CONFLICT (question_date) DO NOTHING;

CREATE OR REPLACE FUNCTION public.get_daily_question_stats_v1(p_question_id uuid)
RETURNS TABLE(option_label text, vote_count bigint, percentage integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH counts AS (
    SELECT selected_option, count(*)::bigint AS cnt
    FROM public.daily_question_answers
    WHERE question_id = p_question_id
    GROUP BY selected_option
  ),
  total AS (
    SELECT COALESCE(sum(cnt), 0)::bigint AS tot FROM counts
  )
  SELECT
    c.selected_option AS option_label,
    c.cnt AS vote_count,
    CASE WHEN t.tot = 0 THEN 0 ELSE round((c.cnt::numeric / t.tot::numeric) * 100)::integer END AS percentage
  FROM counts c
  CROSS JOIN total t
  ORDER BY c.cnt DESC;
$$;

GRANT EXECUTE ON FUNCTION public.get_daily_question_stats_v1(uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. SOCIAL SPEED CONNECT
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.social_connect_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  interest_topic text NOT NULL,
  description text NOT NULL DEFAULT '',
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz NOT NULL DEFAULT (now() + interval '4 hours'),
  max_participants integer NOT NULL DEFAULT 50,
  status text NOT NULL DEFAULT 'live' CHECK (status IN ('upcoming', 'live', 'ended')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.social_connect_participants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id uuid NOT NULL REFERENCES public.social_connect_sessions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'joined' CHECK (status IN ('joined', 'left', 'matched')),
  consent_to_connect boolean NOT NULL DEFAULT false,
  joined_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (session_id, user_id)
);

ALTER TABLE public.social_connect_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.social_connect_participants ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS social_connect_sessions_read_auth ON public.social_connect_sessions;
CREATE POLICY social_connect_sessions_read_auth
  ON public.social_connect_sessions FOR SELECT TO authenticated
  USING (private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS social_connect_participants_read_auth ON public.social_connect_participants;
CREATE POLICY social_connect_participants_read_auth
  ON public.social_connect_participants FOR SELECT TO authenticated
  USING (private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS social_connect_participants_own_write ON public.social_connect_participants;
CREATE POLICY social_connect_participants_own_write
  ON public.social_connect_participants FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

INSERT INTO public.social_connect_sessions (title, interest_topic, description, status)
SELECT v.title, v.topic, v.descr, 'live'
FROM (VALUES
  ('Coffee & Deep Talks', 'Lifestyle', 'Quick 3-minute prompts with people who enjoy thoughtful conversations.'),
  ('Music & Indie Vibes', 'Music', 'Match with listeners who share your favourite genres and playlists.'),
  ('Travel & Weekend Explorers', 'Travel', 'Connect with fellow travelers planning their next city or mountain trip.'),
  ('Creative Minds & Tech', 'Technology', 'Meet builders, designers, photographers, and curious thinkers.')
) AS v(title, topic, descr)
WHERE NOT EXISTS (SELECT 1 FROM public.social_connect_sessions s WHERE s.title = v.title);

-- ---------------------------------------------------------------------------
-- 5. SHARED INTEREST ROOMS
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.interest_rooms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  title text NOT NULL,
  category text NOT NULL,
  description text NOT NULL DEFAULT '',
  tags text[] NOT NULL DEFAULT '{}'::text[],
  owner_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  is_active boolean NOT NULL DEFAULT true,
  member_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.interest_room_members (
  room_id uuid NOT NULL REFERENCES public.interest_rooms(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role text NOT NULL DEFAULT 'member' CHECK (role IN ('member', 'moderator', 'owner')),
  is_muted boolean NOT NULL DEFAULT false,
  joined_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (room_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.interest_room_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  room_id uuid NOT NULL REFERENCES public.interest_rooms(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (length(btrim(body)) BETWEEN 1 AND 1000),
  is_deleted boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.interest_rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interest_room_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interest_room_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS interest_rooms_read_auth ON public.interest_rooms;
CREATE POLICY interest_rooms_read_auth
  ON public.interest_rooms FOR SELECT TO authenticated
  USING (is_active = true AND private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS interest_room_members_read_auth ON public.interest_room_members;
CREATE POLICY interest_room_members_read_auth
  ON public.interest_room_members FOR SELECT TO authenticated
  USING (private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS interest_room_members_own_write ON public.interest_room_members;
CREATE POLICY interest_room_members_own_write
  ON public.interest_room_members FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS interest_room_messages_read_member ON public.interest_room_messages;
CREATE POLICY interest_room_messages_read_member
  ON public.interest_room_messages FOR SELECT TO authenticated
  USING (
    is_deleted = false
    AND private.vyom_current_user_is_adult_v1()
    AND EXISTS (
      SELECT 1 FROM public.interest_room_members m
      WHERE m.room_id = interest_room_messages.room_id
        AND m.user_id = (SELECT auth.uid())
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND ((e.user_id = (SELECT auth.uid()) AND e.target_user_id = interest_room_messages.user_id)
          OR (e.target_user_id = (SELECT auth.uid()) AND e.user_id = interest_room_messages.user_id))
    )
  );

DROP POLICY IF EXISTS interest_room_messages_insert_member ON public.interest_room_messages;
CREATE POLICY interest_room_messages_insert_member
  ON public.interest_room_messages FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND private.vyom_current_user_is_adult_v1()
    AND EXISTS (
      SELECT 1 FROM public.interest_room_members m
      WHERE m.room_id = interest_room_messages.room_id
        AND m.user_id = (SELECT auth.uid())
        AND m.is_muted = false
    )
  );

CREATE OR REPLACE FUNCTION public.sync_interest_room_member_count_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_room_id uuid;
BEGIN
  v_room_id := COALESCE(NEW.room_id, OLD.room_id);
  UPDATE public.interest_rooms
  SET member_count = (
    SELECT count(*)::integer FROM public.interest_room_members WHERE room_id = v_room_id
  )
  WHERE id = v_room_id;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_interest_room_member_count ON public.interest_room_members;
CREATE TRIGGER trg_sync_interest_room_member_count
  AFTER INSERT OR DELETE ON public.interest_room_members
  FOR EACH ROW EXECUTE FUNCTION public.sync_interest_room_member_count_v1();

INSERT INTO public.interest_rooms (slug, title, category, description, tags)
VALUES
  ('music-lounge', 'Music Lounge', 'Music', 'Share songs, playlists, concerts, and late-night tracks.', ARRAY['Music', 'Playlists']),
  ('cinema-club', 'Movies & Series', 'Movies', 'Discuss films, hidden gems, and weekend watchlists.', ARRAY['Movies', 'Cinema']),
  ('travel-explorers', 'Travel Explorers', 'Travel', 'Swap city guides, solo trips, and favorite cafes.', ARRAY['Travel', 'Cities']),
  ('gaming-squad', 'Gaming Hub', 'Gaming', 'Co-op nights, story games, and casual tournaments.', ARRAY['Gaming', 'Co-op']),
  ('fitness-crew', 'Fitness & Wellness', 'Fitness', 'Morning runs, gym routines, yoga, and healthy habits.', ARRAY['Fitness', 'Wellness']),
  ('photo-walk', 'Photography Walk', 'Photography', 'Street shots, portraits, and camera gear tips.', ARRAY['Photography', 'Visuals']),
  ('art-makers', 'Art & Design', 'Art', 'Sketching, digital art, exhibitions, and creative inspo.', ARRAY['Art', 'Design']),
  ('tech-builders', 'Tech & AI Talk', 'Technology', 'Apps, AI tools, gadgets, and side projects.', ARRAY['Technology', 'AI']),
  ('book-nook', 'Book Club', 'Books', 'Fiction, biographies, and favorite quotes.', ARRAY['Books', 'Reading']),
  ('mindful-lifestyle', 'Mindful Lifestyle', 'Lifestyle', 'Slow mornings, journaling, food, and balance.', ARRAY['Lifestyle', 'Food'])
ON CONFLICT (slug) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 6. VYOM WRAPPED (REAL AUTHORIZED STATS RPC)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_vyom_wrapped_v1(p_period text DEFAULT 'month')
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_since timestamptz;
  v_connections integer := 0;
  v_conversations integer := 0;
  v_posts integer := 0;
  v_vibes integer := 0;
  v_events integer := 0;
  v_communities integer := 0;
  v_interests text[] := '{}'::text[];
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  v_since := CASE
    WHEN p_period = 'year' THEN now() - interval '365 days'
    ELSE now() - interval '30 days'
  END;

  SELECT count(*)::integer INTO v_connections
  FROM public.user_follows
  WHERE (follower_id = v_uid OR target_id::text = v_uid::text)
    AND created_at >= v_since;

  SELECT count(*)::integer INTO v_conversations
  FROM public.conversations
  WHERE (participant_a = v_uid OR participant_b = v_uid)
    AND created_at >= v_since;

  SELECT count(*)::integer INTO v_posts
  FROM public.community_posts
  WHERE user_id = v_uid
    AND created_at >= v_since;

  SELECT count(*)::integer INTO v_vibes
  FROM public.vyom_reels
  WHERE user_id = v_uid
    AND created_at >= v_since;

  SELECT count(*)::integer INTO v_events
  FROM public.community_event_rsvps
  WHERE user_id = v_uid
    AND created_at >= v_since;

  SELECT count(*)::integer INTO v_communities
  FROM public.community_members
  WHERE user_id = v_uid
    AND status = 'active';

  SELECT COALESCE(interests, '{}'::text[]) INTO v_interests
  FROM public.interest_profiles
  WHERE user_id = v_uid;

  RETURN jsonb_build_object(
    'period', CASE WHEN p_period = 'year' THEN 'year' ELSE 'month' END,
    'connections_count', v_connections,
    'conversations_count', v_conversations,
    'posts_count', v_posts,
    'vibes_count', v_vibes,
    'events_count', v_events,
    'communities_count', v_communities,
    'top_interests', to_jsonb(v_interests)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_vyom_wrapped_v1(text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 7. SMART DATE PLANNER + DATE SAFETY CHECK-IN
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.date_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  partner_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  date_type text NOT NULL DEFAULT 'coffee',
  venue_name text NOT NULL,
  venue_address text NOT NULL DEFAULT '',
  venue_category text NOT NULL DEFAULT 'cafe',
  scheduled_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'proposed' CHECK (status IN ('proposed', 'accepted', 'declined', 'rescheduled', 'cancelled', 'completed')),
  notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (creator_id <> partner_id)
);

CREATE TABLE IF NOT EXISTS public.date_checkins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  date_plan_id uuid REFERENCES public.date_plans(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  trusted_contact_name text,
  trusted_contact_phone text,
  status text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'checked_in', 'safe_ended', 'alert_triggered')),
  checkin_note text NOT NULL DEFAULT '',
  checked_in_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.date_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.date_checkins ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS date_plans_participant_all ON public.date_plans;
CREATE POLICY date_plans_participant_all
  ON public.date_plans FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND ((SELECT auth.uid()) = creator_id OR (SELECT auth.uid()) = partner_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND ((SELECT auth.uid()) = creator_id OR (SELECT auth.uid()) = partner_id)
  );

DROP POLICY IF EXISTS date_checkins_owner_all ON public.date_checkins;
CREATE POLICY date_checkins_owner_all
  ON public.date_checkins FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

-- ---------------------------------------------------------------------------
-- 8. PRIVATE DISCOVERY MODE
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.discovery_preferences (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  private_discovery_enabled boolean NOT NULL DEFAULT false,
  discoverable_by text NOT NULL DEFAULT 'everyone' CHECK (discoverable_by IN ('everyone', 'connections', 'nobody')),
  show_in_travel_discovery boolean NOT NULL DEFAULT false,
  show_age boolean NOT NULL DEFAULT true,
  show_city boolean NOT NULL DEFAULT true,
  allow_voice_on_public boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.discovery_preferences ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS discovery_preferences_owner_all ON public.discovery_preferences;
CREATE POLICY discovery_preferences_owner_all
  ON public.discovery_preferences FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1())
  WITH CHECK (user_id = (SELECT auth.uid()) AND private.vyom_current_user_is_adult_v1());

-- ---------------------------------------------------------------------------
-- 9. PROFILE INSIGHTS (DEDUPLICATED AGGREGATED ANALYTICS)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profile_activity_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  actor_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  event_type text NOT NULL CHECK (event_type IN ('view', 'like', 'comment', 'vibe_view')),
  event_date date NOT NULL DEFAULT CURRENT_DATE,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_profile_activity_unique_daily
  ON public.profile_activity_events (profile_user_id, actor_user_id, event_type, event_date);

ALTER TABLE public.profile_activity_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS profile_activity_events_owner_read ON public.profile_activity_events;
CREATE POLICY profile_activity_events_owner_read
  ON public.profile_activity_events FOR SELECT TO authenticated
  USING (profile_user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS profile_activity_events_actor_insert ON public.profile_activity_events;
CREATE POLICY profile_activity_events_actor_insert
  ON public.profile_activity_events FOR INSERT TO authenticated
  WITH CHECK (actor_user_id = (SELECT auth.uid()) AND actor_user_id <> profile_user_id);

CREATE OR REPLACE FUNCTION public.record_profile_view_v1(p_profile_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR p_profile_user_id IS NULL OR v_uid = p_profile_user_id THEN
    RETURN;
  END IF;
  INSERT INTO public.profile_activity_events (profile_user_id, actor_user_id, event_type, event_date)
  VALUES (p_profile_user_id, v_uid, 'view', CURRENT_DATE)
  ON CONFLICT (profile_user_id, actor_user_id, event_type, event_date) DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_profile_insights_v1()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_is_premium boolean := false;
  v_views_7d integer := 0;
  v_views_30d integer := 0;
  v_likes_received integer := 0;
  v_followers_total integer := 0;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.user_entitlements ue
    WHERE ue.user_id = v_uid
      AND ue.is_active = true
      AND (ue.expires_at IS NULL OR ue.expires_at > now())
  ) INTO v_is_premium;

  SELECT count(*)::integer INTO v_views_7d
  FROM public.profile_activity_events
  WHERE profile_user_id = v_uid AND event_type = 'view' AND event_date >= CURRENT_DATE - 7;

  SELECT count(*)::integer INTO v_views_30d
  FROM public.profile_activity_events
  WHERE profile_user_id = v_uid AND event_type = 'view' AND event_date >= CURRENT_DATE - 30;

  SELECT COALESCE(sum(likes_count), 0)::integer INTO v_likes_received
  FROM public.community_posts
  WHERE user_id = v_uid;

  SELECT count(*)::integer INTO v_followers_total
  FROM public.user_follows
  WHERE target_id::text = v_uid::text;

  RETURN jsonb_build_object(
    'is_premium', v_is_premium,
    'views_7d', v_views_7d,
    'views_30d', CASE WHEN v_is_premium THEN v_views_30d ELSE NULL END,
    'post_likes_total', v_likes_received,
    'followers_total', v_followers_total
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_profile_view_v1(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_profile_insights_v1() TO authenticated;

-- ---------------------------------------------------------------------------
-- 10. PROFILE STUDIO (SERVER-VALIDATED CUSTOMIZATION + ENTITLEMENT CHECK)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profile_customizations (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  theme_id text NOT NULL DEFAULT 'vyom_classic',
  frame_id text NOT NULL DEFAULT 'none',
  background_style text NOT NULL DEFAULT 'clean',
  highlight_style text NOT NULL DEFAULT 'pill',
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.profile_customizations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS profile_customizations_read_auth ON public.profile_customizations;
CREATE POLICY profile_customizations_read_auth
  ON public.profile_customizations FOR SELECT TO authenticated
  USING (private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS profile_customizations_owner_delete ON public.profile_customizations;
CREATE POLICY profile_customizations_owner_delete
  ON public.profile_customizations FOR DELETE TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.save_profile_customization_v1(
  p_theme_id text,
  p_frame_id text,
  p_background_style text,
  p_highlight_style text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_is_premium boolean := false;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
  END IF;

  IF p_theme_id NOT IN ('vyom_classic', 'ocean_blue', 'midnight_slate', 'aurora_premium', 'royal_cobalt_premium') THEN
    RAISE EXCEPTION 'Unsupported theme_id' USING ERRCODE = '22023';
  END IF;
  IF p_frame_id NOT IN ('none', 'soft_blue', 'verified_ring_premium', 'cosmic_glow_premium') THEN
    RAISE EXCEPTION 'Unsupported frame_id' USING ERRCODE = '22023';
  END IF;

  IF p_theme_id LIKE '%_premium' OR p_frame_id LIKE '%_premium' THEN
    SELECT EXISTS (
      SELECT 1 FROM public.user_entitlements ue
      WHERE ue.user_id = v_uid
        AND ue.is_active = true
        AND (ue.expires_at IS NULL OR ue.expires_at > now())
    ) INTO v_is_premium;

    IF NOT v_is_premium THEN
      RAISE EXCEPTION 'Premium entitlement required for this studio style' USING ERRCODE = '42501';
    END IF;
  END IF;

  INSERT INTO public.profile_customizations (user_id, theme_id, frame_id, background_style, highlight_style, updated_at)
  VALUES (v_uid, p_theme_id, p_frame_id, COALESCE(p_background_style, 'clean'), COALESCE(p_highlight_style, 'pill'), now())
  ON CONFLICT (user_id) DO UPDATE SET
    theme_id = EXCLUDED.theme_id,
    frame_id = EXCLUDED.frame_id,
    background_style = EXCLUDED.background_style,
    highlight_style = EXCLUDED.highlight_style,
    updated_at = now();

  RETURN jsonb_build_object(
    'saved', true,
    'theme_id', p_theme_id,
    'frame_id', p_frame_id
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.save_profile_customization_v1(text, text, text, text) TO authenticated;

COMMIT;

NOTIFY pgrst, 'reload schema';
