CREATE TABLE IF NOT EXISTS public.user_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  reported_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category text NOT NULL,
  details text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'open',
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_reports_not_self CHECK (reporter_id <> reported_user_id)
);

ALTER TABLE public.user_reports ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  existing_policy record;
BEGIN
  FOR existing_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'user_reports'
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON public.user_reports',
      existing_policy.policyname
    );
  END LOOP;
END;
$$;

REVOKE ALL ON TABLE public.user_reports FROM anon, authenticated;
GRANT SELECT, INSERT ON TABLE public.user_reports TO authenticated;

DO $$
DECLARE
  report_id_sequence text;
BEGIN
  report_id_sequence := pg_get_serial_sequence('public.user_reports', 'id');
  IF report_id_sequence IS NOT NULL THEN
    EXECUTE format(
      'GRANT USAGE, SELECT ON SEQUENCE %s TO authenticated',
      report_id_sequence
    );
  END IF;
END;
$$;

CREATE POLICY user_reports_insert_own
  ON public.user_reports
  FOR INSERT TO authenticated
  WITH CHECK (
    reporter_id = auth.uid()
    AND reported_user_id <> auth.uid()
    AND status = 'open'
    AND char_length(COALESCE(details, '')) <= 2000
  );

CREATE POLICY user_reports_select_admin
  ON public.user_reports
  FOR SELECT TO authenticated
  USING ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

CREATE INDEX IF NOT EXISTS user_reports_reported_created_idx
  ON public.user_reports (reported_user_id, created_at DESC);

ALTER TABLE public.trusted_contacts ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  existing_policy record;
BEGIN
  FOR existing_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'trusted_contacts'
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON public.trusted_contacts',
      existing_policy.policyname
    );
  END LOOP;
END;
$$;

REVOKE ALL ON TABLE public.trusted_contacts FROM anon, authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.trusted_contacts TO authenticated;

DO $$
DECLARE
  contact_id_sequence text;
BEGIN
  contact_id_sequence := pg_get_serial_sequence(
    'public.trusted_contacts',
    'id'
  );
  IF contact_id_sequence IS NOT NULL THEN
    EXECUTE format(
      'GRANT USAGE, SELECT ON SEQUENCE %s TO authenticated',
      contact_id_sequence
    );
  END IF;
END;
$$;

CREATE POLICY trusted_contacts_owner_all
  ON public.trusted_contacts
  FOR ALL TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());
