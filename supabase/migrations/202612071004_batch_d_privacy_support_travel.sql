-- Batch D: Privacy Center, Help Center Tickets, Cloud Travel Mode, Username Check
-- Feature gaps covered: Read Receipts column, support_tickets, user_travel_preferences,
-- check_username_available_v1 RPC.

-- 1. Read Receipts column on profile_visibility
ALTER TABLE public.profile_visibility
  ADD COLUMN IF NOT EXISTS read_receipts boolean NOT NULL DEFAULT true;

-- 2. Help Center support tickets
CREATE TABLE IF NOT EXISTS public.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  message text NOT NULL CHECK (length(btrim(message)) BETWEEN 10 AND 2000),
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'resolved')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS support_tickets_user_created_idx
  ON public.support_tickets (user_id, created_at DESC);

ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.support_tickets FROM PUBLIC, anon;
GRANT SELECT, INSERT ON TABLE public.support_tickets TO authenticated;

DROP POLICY IF EXISTS support_tickets_select_own ON public.support_tickets;
CREATE POLICY support_tickets_select_own
  ON public.support_tickets
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS support_tickets_insert_own ON public.support_tickets;
CREATE POLICY support_tickets_insert_own
  ON public.support_tickets
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_current_member_active()
    AND user_id = auth.uid()
  );

-- 3. Cloud-synced Travel Mode preferences
CREATE TABLE IF NOT EXISTS public.user_travel_preferences (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  is_active boolean NOT NULL DEFAULT false,
  city text NOT NULL DEFAULT 'Mumbai, India',
  vibe text NOT NULL DEFAULT 'Food & Culture',
  show_visiting_badge boolean NOT NULL DEFAULT true,
  locals_only boolean NOT NULL DEFAULT false,
  hide_exact_dates boolean NOT NULL DEFAULT true,
  start_date timestamptz,
  end_date timestamptz,
  saved_trips jsonb NOT NULL DEFAULT '[]'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.user_travel_preferences ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_travel_preferences FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE ON TABLE public.user_travel_preferences TO authenticated;

DROP POLICY IF EXISTS user_travel_preferences_select_own ON public.user_travel_preferences;
CREATE POLICY user_travel_preferences_select_own
  ON public.user_travel_preferences
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS user_travel_preferences_insert_own ON public.user_travel_preferences;
CREATE POLICY user_travel_preferences_insert_own
  ON public.user_travel_preferences
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS user_travel_preferences_update_own ON public.user_travel_preferences;
CREATE POLICY user_travel_preferences_update_own
  ON public.user_travel_preferences
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- 4. Real username availability check RPC (avoids exposing profiles table)
CREATE OR REPLACE FUNCTION public.check_username_available_v1(p_username text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_clean text := lower(btrim(coalesce(p_username, '')));
BEGIN
  IF length(v_clean) < 3 OR length(v_clean) > 32 THEN
    RETURN false;
  END IF;
  IF v_clean = ANY (ARRAY['admin', 'vyom', 'user', 'test', 'support', 'root']) THEN
    RETURN false;
  END IF;
  RETURN NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE lower(coalesce(p.username, '')) = v_clean
  );
END;
$$;

REVOKE ALL ON FUNCTION public.check_username_available_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_username_available_v1(text) TO authenticated;

NOTIFY pgrst, 'reload schema';
