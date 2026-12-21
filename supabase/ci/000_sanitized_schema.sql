-- VYOM Isolated CI Database Baseline (Schema-Only, Sanitized)
-- Generated from read-only catalog inspection; contains ZERO table data, ZERO secrets, and ZERO production ACLs.
BEGIN;

CREATE SCHEMA IF NOT EXISTS private;
GRANT USAGE ON SCHEMA private TO authenticated, service_role;
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid NOT NULL,
  email text,
  full_name text DEFAULT ''::text NOT NULL,
  age integer,
  profession text,
  company text,
  location text,
  bio text DEFAULT ''::text,
  avatar_url text DEFAULT ''::text,
  tags text[] DEFAULT '{}'::text[],
  archetype text,
  compatibility_score integer,
  is_verified boolean DEFAULT false NOT NULL,
  is_incognito boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  is_suspended boolean DEFAULT false NOT NULL,
  first_name text DEFAULT ''::text NOT NULL,
  gender text,
  city text,
  avatar_urls text[] DEFAULT '{}'::text[] NOT NULL,
  attachment_style text,
  love_languages jsonb DEFAULT '{}'::jsonb NOT NULL,
  latitude double precision,
  longitude double precision,
  barg_user_id text,
  barg_username text,
  barg_profile_url text,
  barg_full_name text,
  barg_biography text,
  barg_external_url text,
  barg_external_url_shimmed text,
  barg_external_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
  barg_followers_count bigint,
  barg_follows_count bigint,
  barg_posts_count bigint,
  barg_igtv_video_count bigint,
  barg_highlight_reel_count integer,
  barg_has_channel boolean,
  barg_is_business_account boolean,
  barg_joined_recently boolean,
  barg_business_category_name text,
  barg_is_private boolean,
  barg_is_verified boolean,
  barg_has_public_story boolean,
  barg_is_restricted_profile boolean,
  barg_restriction_reason text,
  barg_profile_pic_key text,
  barg_business_address jsonb,
  barg_facebook_id text,
  barg_facebook_page jsonb,
  barg_related_profiles jsonb DEFAULT '[]'::jsonb NOT NULL,
  barg_latest_igtv_videos jsonb DEFAULT '[]'::jsonb NOT NULL,
  barg_threads_profile jsonb,
  barg_profile_raw jsonb DEFAULT '{}'::jsonb NOT NULL,
  barg_synced_at timestamp with time zone,
  barg_sync_status text DEFAULT 'not_connected'::text NOT NULL,
  barg_sync_error text,
  barg_ownership_verified_at timestamp with time zone,
  barg_profile_media jsonb DEFAULT '{}'::jsonb NOT NULL,
  barg_claim_status text DEFAULT 'not_applicable'::text NOT NULL,
  profile_field_sources jsonb DEFAULT '{}'::jsonb NOT NULL,
  profile_type text DEFAULT 'real_user'::text,
  instagram_id text,
  cover_url text,
  last_active_at timestamp with time zone,
  is_private boolean DEFAULT false NOT NULL,
  is_official boolean DEFAULT false NOT NULL,
  is_premium boolean DEFAULT false NOT NULL,
  username text,
  mobile_number text,
  mobile_verified boolean DEFAULT false NOT NULL,
  relationship_intention text,
  claimed_by_user_id uuid,
  claimed_at timestamp with time zone,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT ai_profiles_cannot_be_verified CHECK (profile_type <> 'ai_generated'::text OR is_verified = false),
  CONSTRAINT profiles_barg_claim_status_check CHECK (barg_claim_status = ANY (ARRAY['not_applicable'::text, 'pending'::text, 'linked'::text, 'claimed'::text])),
  CONSTRAINT profiles_profile_type_check CHECK (profile_type = ANY (ARRAY['real_user'::text, 'ai_generated'::text])),
  CONSTRAINT profiles_username_format_check CHECK (username IS NULL OR username ~ '^[a-z0-9._]{3,30}$'::text),
  CONSTRAINT profiles_claimed_by_user_id_fkey FOREIGN KEY (claimed_by_user_id) REFERENCES auth.users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS public.admin_users (
  user_id uuid NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT admin_users_pkey PRIMARY KEY (user_id),
  CONSTRAINT admin_users_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.admin_role_assignments (
  user_id uuid NOT NULL,
  role text NOT NULL,
  assigned_by uuid,
  assigned_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT admin_role_assignments_pkey PRIMARY KEY (user_id),
  CONSTRAINT admin_role_assignments_role_check CHECK (role = ANY (ARRAY['SUPER_ADMIN'::text, 'ADMIN'::text, 'OPERATIONS_MANAGER'::text, 'USER_SUPPORT'::text, 'MODERATOR'::text, 'VERIFICATION_REVIEWER'::text, 'ANALYST'::text, 'INFRASTRUCTURE_OPERATOR'::text, 'READ_ONLY_AUDITOR'::text])),
  CONSTRAINT admin_role_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES admin_users(user_id) ON DELETE SET NULL,
  CONSTRAINT admin_role_assignments_user_id_fkey FOREIGN KEY (user_id) REFERENCES admin_users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id bigint NOT NULL,
  request_id uuid NOT NULL,
  admin_user_id uuid,
  action text NOT NULL,
  target_user_id uuid,
  target_report_id uuid,
  previous_state jsonb,
  new_state jsonb,
  result text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  reason text,
  CONSTRAINT admin_audit_logs_pkey PRIMARY KEY (id),
  CONSTRAINT admin_audit_logs_request_id_key UNIQUE (request_id),
  CONSTRAINT admin_audit_logs_action_check CHECK (action = ANY (ARRAY['member_suspended'::text, 'member_restored'::text, 'member_verified'::text, 'member_unverified'::text, 'report_resolved'::text, 'report_dismissed'::text, 'admin_role_changed'::text, 'support_ticket_replied'::text])),
  CONSTRAINT admin_audit_logs_result_check CHECK (result = ANY (ARRAY['success'::text, 'no_change'::text, 'failure'::text]))
);

CREATE TABLE IF NOT EXISTS public.user_profiles (
  user_id uuid NOT NULL,
  display_name text,
  date_of_birth date,
  gender text,
  pronouns text,
  headline text,
  bio text,
  short_bio text,
  personal_intro text,
  about_me text,
  things_i_enjoy text,
  personal_strengths text,
  what_makes_happy text,
  ideal_weekend text,
  what_people_know text,
  city text,
  state text,
  country text,
  hometown text,
  languages text[] DEFAULT '{}'::text[],
  education text,
  profession text,
  industry text,
  job_title text,
  work_mode text,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  instagram_id text,
  date_of_birth_private text,
  cover_url text,
  age_verification_status text DEFAULT 'pending_age_verification'::text NOT NULL,
  age_verified_at timestamp with time zone,
  account_eligibility text DEFAULT 'pending'::text NOT NULL,
  safety_review_status text DEFAULT 'none'::text NOT NULL,
  restriction_reason text,
  age_tier text DEFAULT 'unknown'::text NOT NULL,
  teen_mode_enabled boolean DEFAULT false NOT NULL,
  parent_guardian_email text,
  parental_consent_status text DEFAULT 'not_required'::text NOT NULL,
  parental_consent_requested_at timestamp with time zone,
  parental_consent_verified_at timestamp with time zone,
  marital_status text,
  income_bracket text,
  onboarding_completed boolean DEFAULT false NOT NULL,
  CONSTRAINT user_profiles_pkey PRIMARY KEY (user_id),
  CONSTRAINT user_profiles_account_eligibility_chk CHECK (account_eligibility = ANY (ARRAY['pending_age_verification'::text, 'eligible_adult'::text, 'teen_safeguarded'::text, 'restricted_minor'::text, 'suspended'::text])),
  CONSTRAINT user_profiles_age_tier_check CHECK (age_tier = ANY (ARRAY['unknown'::text, 'under_12_restricted'::text, 'teen_12_17'::text, 'adult_18_plus'::text])),
  CONSTRAINT user_profiles_age_verification_status_chk CHECK (age_verification_status = ANY (ARRAY['pending_age_verification'::text, 'age_verified'::text, 'age_restricted'::text, 'suspended'::text, 'active'::text])),
  CONSTRAINT user_profiles_parental_consent_status_check CHECK (parental_consent_status = ANY (ARRAY['not_required'::text, 'pending_verification'::text, 'verified'::text, 'declined'::text, 'revoked'::text])),
  CONSTRAINT user_profiles_safety_review_status_chk CHECK (safety_review_status = ANY (ARRAY['none'::text, 'pending_review'::text, 'reviewed'::text, 'escalated'::text])),
  CONSTRAINT user_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.profile_visibility (
  user_id uuid NOT NULL,
  profile_visibility text DEFAULT 'connections'::text,
  photo_visibility text DEFAULT 'connections'::text,
  age_visible boolean DEFAULT true,
  gender_visible text DEFAULT 'visible'::text,
  pronouns_visible text DEFAULT 'connections'::text,
  interests_visible text DEFAULT 'visible'::text,
  lifestyle_visible text DEFAULT 'connections'::text,
  online_status boolean DEFAULT true,
  approximate_distance boolean DEFAULT true,
  discoverability text DEFAULT 'discoverable'::text,
  message_permissions text DEFAULT 'connections'::text,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  read_receipts boolean DEFAULT true NOT NULL,
  bio_visible boolean DEFAULT true NOT NULL,
  location_visible boolean DEFAULT true NOT NULL,
  education_visible boolean DEFAULT true NOT NULL,
  profession_visible boolean DEFAULT true NOT NULL,
  languages_visible boolean DEFAULT true NOT NULL,
  follow_lists_visible text DEFAULT 'everyone'::text NOT NULL,
  highlights_visible text DEFAULT 'everyone'::text NOT NULL,
  compatibility_visible text DEFAULT 'everyone'::text NOT NULL,
  CONSTRAINT profile_visibility_pkey PRIMARY KEY (user_id),
  CONSTRAINT profile_visibility_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.relationship_preferences (
  user_id uuid NOT NULL,
  relationship_intention text,
  preferred_age_min integer DEFAULT 18,
  preferred_age_max integer DEFAULT 50,
  preferred_distance_km integer DEFAULT 50,
  preferred_genders text[] DEFAULT '{}'::text[],
  relationship_pace text,
  communication_preference text,
  ideal_first_date text,
  relationship_values text[] DEFAULT '{}'::text[],
  partner_qualities text[] DEFAULT '{}'::text[],
  deal_breakers text[] DEFAULT '{}'::text[],
  future_goals text,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  CONSTRAINT relationship_preferences_pkey PRIMARY KEY (user_id),
  CONSTRAINT relationship_preferences_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.social_preferences (
  user_id uuid NOT NULL,
  friendship_enabled boolean DEFAULT true,
  dating_enabled boolean DEFAULT true,
  activity_partner_enabled boolean DEFAULT false,
  travel_companion_enabled boolean DEFAULT false,
  networking_enabled boolean DEFAULT false,
  creative_collab_enabled boolean DEFAULT false,
  local_circles_enabled boolean DEFAULT false,
  community_enabled boolean DEFAULT false,
  event_participation boolean DEFAULT false,
  shared_interest_connections boolean DEFAULT false,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  CONSTRAINT social_preferences_pkey PRIMARY KEY (user_id),
  CONSTRAINT social_preferences_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.vyom_user_locations (
  user_id uuid NOT NULL,
  latitude double precision NOT NULL,
  longitude double precision NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT vyom_user_locations_pkey PRIMARY KEY (user_id),
  CONSTRAINT vyom_user_locations_latitude_check CHECK (latitude >= '-90'::integer::double precision AND latitude <= 90::double precision),
  CONSTRAINT vyom_user_locations_longitude_check CHECK (longitude >= '-180'::integer::double precision AND longitude <= 180::double precision),
  CONSTRAINT vyom_user_locations_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.user_entitlements (
  user_id uuid NOT NULL,
  tier text DEFAULT 'free'::text NOT NULL,
  status text DEFAULT 'inactive'::text NOT NULL,
  product_id text,
  purchase_token_hash text,
  expires_at timestamp with time zone,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT user_entitlements_pkey PRIMARY KEY (user_id),
  CONSTRAINT user_entitlements_status_check CHECK (status = ANY (ARRAY['inactive'::text, 'active'::text, 'grace_period'::text, 'expired'::text, 'revoked'::text])),
  CONSTRAINT user_entitlements_tier_check CHECK (tier = ANY (ARRAY['free'::text, 'silver'::text, 'gold'::text, 'velvet_black'::text])),
  CONSTRAINT user_entitlements_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.friend_requests (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  requester_id uuid NOT NULL,
  recipient_id uuid NOT NULL,
  status text DEFAULT 'pending'::text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  responded_at timestamp with time zone,
  CONSTRAINT friend_requests_pkey PRIMARY KEY (id),
  CONSTRAINT friend_requests_requester_id_recipient_id_key UNIQUE (requester_id, recipient_id),
  CONSTRAINT friend_requests_check CHECK (requester_id <> recipient_id),
  CONSTRAINT friend_requests_status_check CHECK (status = ANY (ARRAY['pending'::text, 'accepted'::text, 'declined'::text, 'cancelled'::text])),
  CONSTRAINT friend_requests_recipient_id_fkey FOREIGN KEY (recipient_id) REFERENCES profiles(id) ON DELETE CASCADE,
  CONSTRAINT friend_requests_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.conversations (
  id text NOT NULL,
  participant_a uuid NOT NULL,
  participant_b uuid NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  last_message_at timestamp with time zone DEFAULT now() NOT NULL,
  auto_delete_hours integer,
  CONSTRAINT conversations_pkey PRIMARY KEY (id),
  CONSTRAINT conversations_participant_a_participant_b_key UNIQUE (participant_a, participant_b),
  CONSTRAINT conversations_auto_delete_hours_check CHECK (auto_delete_hours IS NULL OR (auto_delete_hours = ANY (ARRAY[1, 24, 168, 720]))),
  CONSTRAINT conversations_check CHECK (participant_a < participant_b),
  CONSTRAINT conversations_participant_a_fkey FOREIGN KEY (participant_a) REFERENCES profiles(id) ON DELETE CASCADE,
  CONSTRAINT conversations_participant_b_fkey FOREIGN KEY (participant_b) REFERENCES profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.explore_user_controls (
  user_id uuid NOT NULL,
  target_user_id uuid NOT NULL,
  control text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT explore_user_controls_pkey PRIMARY KEY (user_id, target_user_id, control),
  CONSTRAINT explore_user_controls_check CHECK (user_id <> target_user_id),
  CONSTRAINT explore_user_controls_control_check CHECK (control = ANY (ARRAY['block'::text, 'mute'::text])),
  CONSTRAINT explore_user_controls_target_user_id_fkey FOREIGN KEY (target_user_id) REFERENCES auth.users(id) ON DELETE CASCADE,
  CONSTRAINT explore_user_controls_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.user_reports (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  reporter_id uuid NOT NULL,
  reported_user_id uuid NOT NULL,
  category text NOT NULL,
  details text DEFAULT ''::text NOT NULL,
  status text DEFAULT 'open'::text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  resolved_at timestamp with time zone,
  CONSTRAINT user_reports_pkey PRIMARY KEY (id),
  CONSTRAINT user_reports_status_check CHECK (status = ANY (ARRAY['open'::text, 'resolved'::text, 'dismissed'::text])),
  CONSTRAINT user_reports_reported_user_id_fkey FOREIGN KEY (reported_user_id) REFERENCES profiles(id) ON DELETE CASCADE,
  CONSTRAINT user_reports_reporter_id_fkey FOREIGN KEY (reporter_id) REFERENCES profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.interest_profiles (
  user_id uuid NOT NULL,
  interests text[] DEFAULT '{}'::text[],
  hobbies text[] DEFAULT '{}'::text[],
  favourite_interests text[] DEFAULT '{}'::text[],
  custom_interests text[] DEFAULT '{}'::text[],
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  CONSTRAINT interest_profiles_pkey PRIMARY KEY (user_id),
  CONSTRAINT interest_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.personality_profiles (
  user_id uuid NOT NULL,
  dimensions jsonb DEFAULT '{}'::jsonb NOT NULL,
  evidence jsonb DEFAULT '{}'::jsonb NOT NULL,
  confidence jsonb DEFAULT '{}'::jsonb NOT NULL,
  summary text DEFAULT ''::text NOT NULL,
  completeness smallint DEFAULT 0 NOT NULL,
  source_answers_hash text DEFAULT ''::text NOT NULL,
  assessment_version text DEFAULT 'personality-self-report-v1'::text NOT NULL,
  revision integer DEFAULT 1 NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  energy_type text,
  calm_vs_energetic integer,
  spontaneous_vs_planner integer,
  social_vs_private integer,
  creative_vs_analytical integer,
  emotional_vs_practical integer,
  communication_style text,
  conflict_style text,
  social_energy text,
  love_languages text[] DEFAULT '{}'::text[] NOT NULL,
  personal_values text[] DEFAULT '{}'::text[] NOT NULL,
  CONSTRAINT personality_profiles_pkey PRIMARY KEY (user_id),
  CONSTRAINT personality_profiles_completeness_check CHECK (completeness >= 0 AND completeness <= 100),
  CONSTRAINT personality_profiles_revision_check CHECK (revision > 0),
  CONSTRAINT personality_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.swipes (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid,
  target_id text NOT NULL,
  action text NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  CONSTRAINT swipes_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.user_notifications (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid NOT NULL,
  actor_id uuid,
  event_type text NOT NULL,
  entity_id text NOT NULL,
  title text NOT NULL,
  body text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  read_at timestamp with time zone,
  CONSTRAINT user_notifications_pkey PRIMARY KEY (id),
  CONSTRAINT user_notifications_event_type_check CHECK (
    event_type = ANY (ARRAY[
      'friend_request'::text,
      'friend_accepted'::text,
      'direct_message'::text,
      'community_comment'::text,
      'community_like'::text,
      'event_rsvp'::text,
      'vibe_reel_like'::text,
      'vibe_reel_comment'::text,
      'support_reply'::text
    ])
  ),
  CONSTRAINT user_notifications_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL,
  CONSTRAINT user_notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS admin_audit_logs_admin_user_idx ON public.admin_audit_logs USING btree (admin_user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS admin_audit_logs_created_at_idx ON public.admin_audit_logs USING btree (created_at DESC);
CREATE INDEX IF NOT EXISTS conversations_last_message_idx ON public.conversations USING btree (last_message_at DESC);
CREATE INDEX IF NOT EXISTS explore_user_controls_block_reverse_idx ON public.explore_user_controls USING btree (target_user_id, user_id) WHERE (control = 'block'::text);
CREATE INDEX IF NOT EXISTS explore_user_controls_target_idx ON public.explore_user_controls USING btree (target_user_id, control, user_id);
CREATE INDEX IF NOT EXISTS friend_requests_accepted_reverse_pair_idx ON public.friend_requests USING btree (recipient_id, requester_id) WHERE (status = 'accepted'::text);
CREATE INDEX IF NOT EXISTS friend_requests_recipient_pending_idx ON public.friend_requests USING btree (recipient_id, created_at DESC) WHERE (status = 'pending'::text);
CREATE INDEX IF NOT EXISTS friend_requests_recipient_status_idx ON public.friend_requests USING btree (recipient_id, status);
CREATE INDEX IF NOT EXISTS friend_requests_requester_pending_idx ON public.friend_requests USING btree (requester_id, created_at DESC) WHERE (status = 'pending'::text);
CREATE INDEX IF NOT EXISTS idx_profiles_comp ON public.profiles USING btree (compatibility_score DESC);
CREATE UNIQUE INDEX IF NOT EXISTS profiles_barg_user_id_uidx ON public.profiles USING btree (barg_user_id) WHERE (barg_user_id IS NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS profiles_barg_username_uidx ON public.profiles USING btree (lower(barg_username)) WHERE (barg_username IS NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS profiles_barg_username_unique ON public.profiles USING btree (lower(barg_username)) WHERE ((barg_username IS NOT NULL) AND (btrim(barg_username) <> ''::text));
CREATE INDEX IF NOT EXISTS profiles_created_at_id_desc_idx ON public.profiles USING btree (created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS profiles_last_active_at_idx ON public.profiles USING btree (last_active_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS profiles_username_lower_uidx ON public.profiles USING btree (lower(username)) WHERE ((username IS NOT NULL) AND (btrim(username) <> ''::text));
CREATE INDEX IF NOT EXISTS profiles_username_trgm_idx ON public.profiles USING btree (lower(username));
CREATE UNIQUE INDEX IF NOT EXISTS user_entitlements_token_hash_idx ON public.user_entitlements USING btree (purchase_token_hash) WHERE (purchase_token_hash IS NOT NULL);
CREATE INDEX IF NOT EXISTS user_reports_status_created_idx ON public.user_reports USING btree (status, created_at DESC);

CREATE OR REPLACE FUNCTION public.handle_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.is_current_member_suspended()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce((
    select p.is_suspended from public.profiles p where p.id = auth.uid()
  ), false);
$function$;

CREATE OR REPLACE FUNCTION public.is_explore_pair_blocked(p_member_a uuid, p_member_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p_member_a is not null and p_member_b is not null
    and p_member_a <> p_member_b
    and (select auth.uid()) in (p_member_a, p_member_b)
    and exists (
      select 1 from public.explore_user_controls c
      where c.control = 'block'
        and ((c.user_id = p_member_a and c.target_user_id = p_member_b)
          or (c.user_id = p_member_b and c.target_user_id = p_member_a))
    );
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_age_v1(p_user_id uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN up.date_of_birth_private IS NULL THEN NULL
    ELSE EXTRACT(
      year FROM pg_catalog.age(
        CURRENT_DATE,
        (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
      )
    )::integer
  END
  FROM public.user_profiles AS up
  WHERE up.user_id = p_user_id;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE((
    SELECT
      private.vyom_user_age_v1(up.user_id) BETWEEN 18 AND 120
      AND up.account_eligibility = 'eligible_adult'
      AND up.age_verification_status IN ('age_verified', 'active')
    FROM public.user_profiles up
    WHERE up.user_id = p_user_id
  ), false);
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN p_user_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN private.vyom_user_is_adult_v1(p_user_id::uuid)
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_eligible_member_v1(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 12 AND 120,
    false
  );
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_eligible_member_v1(p_user_id text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN p_user_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN private.vyom_user_is_eligible_member_v1(p_user_id::uuid)
    ELSE false
  END;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_teen_v1(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 12 AND 17,
    false
  );
$function$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_teen_social_eligible_v1(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 SELECT COALESCE((SELECT private.vyom_user_age_v1(up.user_id) BETWEEN 12 AND 17
 AND up.age_tier='teen_12_17' AND up.teen_mode_enabled IS TRUE
 AND up.account_eligibility='teen_safeguarded'
 AND up.age_verification_status IN ('age_verified','active')
 AND up.parental_consent_status='verified' AND up.parental_consent_verified_at IS NOT NULL
 AND COALESCE(p.is_suspended,false)=false
 FROM public.user_profiles up JOIN public.profiles p ON p.id=up.user_id
 WHERE up.user_id=p_user_id),false);
$function$;

CREATE OR REPLACE FUNCTION private.vyom_current_user_is_adult_v1()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    private.vyom_user_is_adult_v1((SELECT auth.uid())),
    false
  );
$function$;

CREATE OR REPLACE FUNCTION private.vyom_current_user_is_eligible_member_v1()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    private.vyom_user_is_eligible_member_v1((SELECT auth.uid())),
    false
  );
$function$;

CREATE OR REPLACE FUNCTION private.vyom_users_same_age_bracket_v1(p_user_a uuid, p_user_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT
    (private.vyom_user_is_adult_v1(p_user_a) AND private.vyom_user_is_adult_v1(p_user_b))
    OR
    (private.vyom_user_is_teen_v1(p_user_a) AND private.vyom_user_is_teen_v1(p_user_b));
$function$;

CREATE OR REPLACE FUNCTION private.vyom_users_same_social_bracket_v1(p_user_a uuid, p_user_b text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_target uuid;
BEGIN
 IF p_user_a IS NULL OR p_user_b IS NULL THEN RETURN false; END IF;
 IF p_user_b !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
   RETURN false;
 END IF;
 v_target:=p_user_b::uuid;
 IF private.vyom_users_same_social_bracket_v1(p_user_a,v_target) THEN RETURN true; END IF;
 RETURN private.vyom_user_is_adult_v1(p_user_a)
   AND EXISTS(SELECT 1 FROM public.profiles p
      WHERE p.id=v_target AND p.barg_user_id IS NOT NULL
      AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=p.id));
END;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_users_same_social_bracket_v1(p_user_a uuid, p_user_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 SELECT (private.vyom_user_is_adult_v1(p_user_a) AND private.vyom_user_is_adult_v1(p_user_b))
 OR (private.vyom_user_is_teen_social_eligible_v1(p_user_a) AND private.vyom_user_is_teen_social_eligible_v1(p_user_b));
$function$;

CREATE OR REPLACE FUNCTION private.vyom_interests_public_v1(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE((
    SELECT pv.interests_visible IN ('everyone', 'visible')
    FROM public.profile_visibility pv
    WHERE pv.user_id = p_user_id
  ), true);
$function$;

CREATE OR REPLACE FUNCTION public.is_current_member_active()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_suspended = false
  );
$function$;

CREATE OR REPLACE FUNCTION public.vyom_pair_is_blocked_v1(p_other_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT auth.uid() IS NULL
    OR p_other_user_id IS NULL
    OR p_other_user_id = auth.uid()
    OR EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = auth.uid() AND c.target_user_id = p_other_user_id)
          OR (c.user_id = p_other_user_id AND c.target_user_id = auth.uid())
        )
    );
$function$;

CREATE OR REPLACE FUNCTION public.vyom_lock_user_pair_v1(p_first_user_id uuid, p_second_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_first uuid;
  v_second uuid;
  v_pair_key text;
BEGIN
  IF p_first_user_id IS NULL OR p_second_user_id IS NULL
     OR p_first_user_id = p_second_user_id THEN
    RAISE EXCEPTION 'A pair of different users is required'
      USING ERRCODE = '22023';
  END IF;

  v_first := LEAST(p_first_user_id, p_second_user_id);
  v_second := GREATEST(p_first_user_id, p_second_user_id);
  v_pair_key := v_first::text || ':' || v_second::text;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_first::text)
  );
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_second::text)
  );
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_pair_key)
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.vyom_get_or_create_conversation(partner_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  my_id uuid := auth.uid();
  conversation_id text;
  first_participant uuid;
  second_participant uuid;
BEGIN
  IF my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF partner_id IS NULL OR partner_id = my_id THEN
    RAISE EXCEPTION 'A different chat participant is required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(my_id, partner_id);

  IF NOT public.vyom_can_message_user_v1(partner_id) THEN
    RAISE EXCEPTION 'This user is not authorized for a conversation'
      USING ERRCODE = '42501';
  END IF;

  first_participant := LEAST(my_id, partner_id);
  second_participant := GREATEST(my_id, partner_id);

  SELECT c.id
  INTO conversation_id
  FROM public.conversations c
  WHERE c.participant_a = first_participant
    AND c.participant_b = second_participant
  ORDER BY c.created_at ASC
  LIMIT 1;

  IF conversation_id IS NULL THEN
    INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (
      pg_catalog.gen_random_uuid()::text,
      first_participant,
      second_participant
    )
    RETURNING id INTO conversation_id;
  END IF;

  RETURN conversation_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(p_other_user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_user_id uuid:=auth.uid(); v_user_private boolean; v_other_private boolean; v_legacy_barg boolean:=false;
BEGIN
 IF v_user_id IS NULL OR p_other_user_id IS NULL OR p_other_user_id=v_user_id
 OR NOT public.is_current_member_active() OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=v_user_id AND COALESCE(p.is_suspended,false)=false)
 OR NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=p_other_user_id AND COALESCE(p.is_suspended,false)=false) THEN RETURN false; END IF;
 SELECT (p.barg_user_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=p.id))
 INTO v_legacy_barg FROM public.profiles p WHERE p.id=p_other_user_id;
 IF v_legacy_barg THEN
   IF NOT private.vyom_user_is_adult_v1(v_user_id) THEN RETURN false; END IF;
 ELSIF NOT private.vyom_users_same_social_bracket_v1(v_user_id,p_other_user_id) THEN RETURN false;
 END IF;
 SELECT COALESCE(p.is_private,false) OR EXISTS(SELECT 1 FROM public.profile_visibility pv WHERE pv.user_id=p.id AND pv.profile_visibility='private')
 INTO v_user_private FROM public.profiles p WHERE p.id=v_user_id;
 SELECT COALESCE(p.is_private,false) OR EXISTS(SELECT 1 FROM public.profile_visibility pv WHERE pv.user_id=p.id AND pv.profile_visibility='private')
 INTO v_other_private FROM public.profiles p WHERE p.id=p_other_user_id;
 IF NOT v_user_private AND NOT v_other_private THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.friend_requests fr WHERE fr.status='accepted'
 AND ((fr.requester_id=v_user_id AND fr.recipient_id=p_other_user_id) OR (fr.requester_id=p_other_user_id AND fr.recipient_id=v_user_id)));
END;
$function$;

CREATE OR REPLACE FUNCTION public.vyom_is_admin_v1()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT
    COALESCE(auth.role() = 'service_role', false)
    OR EXISTS (
      SELECT 1
      FROM public.admin_users a
      JOIN public.admin_role_assignments r ON r.user_id = a.user_id
      WHERE a.user_id = auth.uid()
        AND r.role IN ('SUPER_ADMIN', 'ADMIN')
    );
$function$;

CREATE OR REPLACE FUNCTION public.admin_has_permission(p_admin_user_id uuid, p_permission text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_role text;
begin
  if coalesce(auth.role(), '') <> 'service_role'
     and auth.uid() is distinct from p_admin_user_id then
    return false;
  end if;

  select r.role into v_role
  from public.admin_role_assignments r
  join public.admin_users a on a.user_id = r.user_id
  where r.user_id = p_admin_user_id;

  if v_role is null then return false; end if;
  if v_role = 'SUPER_ADMIN' then return true; end if;

  return case v_role
    when 'ADMIN' then p_permission in ('overview.read','members.read','members.manage','reports.read','reports.manage','audit.read','analytics.read','verification.read','intelligence.read','personality.read','storage.read','ads.read','ads.manage')
    when 'OPERATIONS_MANAGER' then p_permission in ('overview.read','analytics.read','infrastructure.read','storage.read','ads.read')
    when 'USER_SUPPORT' then p_permission in ('overview.read','members.read','reports.read','support.read','support.respond')
    when 'MODERATOR' then p_permission in ('overview.read','reports.read','reports.manage')
    when 'VERIFICATION_REVIEWER' then p_permission in ('overview.read','members.read','verification.read')
    when 'ANALYST' then p_permission in ('overview.read','analytics.read','ads.read')
    when 'INFRASTRUCTURE_OPERATOR' then p_permission in ('overview.read','infrastructure.read','infrastructure.actions','storage.read')
    when 'READ_ONLY_AUDITOR' then p_permission in ('overview.read','audit.read','ads.read')
    else false
  end;
end;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_guard_private_dob_v1()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_age integer;
BEGIN
  IF TG_OP = 'UPDATE'
     AND OLD.date_of_birth_private IS NOT NULL
     AND NEW.date_of_birth_private IS DISTINCT FROM OLD.date_of_birth_private THEN
    IF pg_catalog.current_setting('vyom.age_review_bypass', true) IS DISTINCT FROM 'true' THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF NEW.date_of_birth_private IS NULL THEN
    IF NEW.display_name IS NOT NULL OR NEW.gender IS NOT NULL
       OR NEW.pronouns IS NOT NULL OR NEW.headline IS NOT NULL
       OR NEW.bio IS NOT NULL OR NEW.short_bio IS NOT NULL
       OR NEW.personal_intro IS NOT NULL OR NEW.about_me IS NOT NULL
       OR NEW.city IS NOT NULL OR NEW.country IS NOT NULL
       OR NEW.education IS NOT NULL OR NEW.profession IS NOT NULL THEN
      RAISE EXCEPTION 'Complete the age eligibility check before saving profile details'
        USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;

  v_age := EXTRACT(
    year FROM pg_catalog.age(
      CURRENT_DATE,
      (NEW.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
    )
  )::integer;

  IF v_age < 12 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM requires users to be at least 12 years old'
      USING ERRCODE = '22023';
  END IF;

  -- Enforce Teen Mode flags server-side; client cannot disable Teen Mode for 12-17
  IF v_age BETWEEN 12 AND 17 THEN
    NEW.age_tier := 'teen_12_17';
    NEW.teen_mode_enabled := true;
    NEW.account_eligibility := 'teen_safeguarded';
  ELSE
    NEW.age_tier := 'adult_18_plus';
    NEW.teen_mode_enabled := false;
    NEW.account_eligibility := 'eligible_adult';
    NEW.parental_consent_status := 'not_required';
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_guard_public_profile_age_v1()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_age integer;
BEGIN
  IF COALESCE(NEW.profile_type, 'real_user') <> 'real_user' THEN
    RETURN NEW;
  END IF;

  v_age := private.vyom_user_age_v1(NEW.id);

  -- Allow initial handle_new_user() shell profile creation on Auth signup
  -- before DOB is collected in onboarding; keep it hidden until verified.
  IF TG_OP = 'INSERT' AND v_age IS NULL AND NEW.age IS NULL THEN
    NEW.is_private := true;
    NEW.is_incognito := true;
    RETURN NEW;
  END IF;

  IF v_age IS NULL OR v_age < 12 OR v_age > 120 THEN
    RAISE EXCEPTION 'An eligible date of birth (12+) is required'
      USING ERRCODE = '42501';
  END IF;

  NEW.age := v_age;
  -- Safeguard: teen profiles (12-17) are forced private and non-adult-discoverable
  IF v_age BETWEEN 12 AND 17 THEN
    NEW.is_private := true;
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_guard_guardian_consent_v1()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is not null
     and pg_catalog.current_setting('vyom.guardian_consent_bypass', true) is distinct from 'true' then
    if tg_op = 'INSERT' then
      if new.parental_consent_status = 'verified'
         or new.parental_consent_verified_at is not null then
        raise exception 'Guardian consent must be verified through the guardian confirmation process'
          using errcode = '42501';
      end if;
    else
      if new.parental_consent_status is distinct from old.parental_consent_status
         and new.parental_consent_status not in ('pending_verification', 'not_required') then
        raise exception 'Users cannot self-verify guardian consent'
          using errcode = '42501';
      end if;

      if new.parental_consent_verified_at is distinct from old.parental_consent_verified_at
         and new.parental_consent_verified_at is not null then
        raise exception 'Guardian consent verification timestamp is server-managed'
          using errcode = '42501';
      end if;

      if new.parent_guardian_email is distinct from old.parent_guardian_email then
        new.parental_consent_status := 'pending_verification';
        new.parental_consent_verified_at := null;
        new.parental_consent_requested_at := pg_catalog.now();
      end if;
    end if;
  end if;

  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.vyom_guard_friend_request_age_bracket_v1()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF private.vyom_users_same_social_bracket_v1(NEW.requester_id,NEW.recipient_id) THEN RETURN NEW; END IF;
 IF private.vyom_user_is_adult_v1(NEW.requester_id)
 AND EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=NEW.recipient_id AND p.barg_user_id IS NOT NULL)
 AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=NEW.recipient_id) THEN
   RETURN NEW;
 END IF;
 RAISE EXCEPTION 'Connect requests are limited to users in the same age group.' USING ERRCODE='42501';
END;
$function$;

ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_role_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.explore_user_controls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interest_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.personality_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profile_visibility ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.relationship_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.social_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_entitlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vyom_user_locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.swipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_notifications ENABLE ROW LEVEL SECURITY;

DROP TRIGGER IF EXISTS vyom_private_dob_adult_guard_v1 ON public.user_profiles;
CREATE TRIGGER vyom_private_dob_adult_guard_v1
  BEFORE INSERT OR UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION private.vyom_guard_private_dob_v1();

CREATE POLICY "conversations_adult_access_guard_v1" ON public.conversations AS RESTRICTIVE FOR ALL TO authenticated USING ((private.vyom_current_user_is_eligible_member_v1() AND private.vyom_users_same_age_bracket_v1(participant_a, participant_b))) WITH CHECK ((private.vyom_current_user_is_eligible_member_v1() AND private.vyom_users_same_age_bracket_v1(participant_a, participant_b)));
CREATE POLICY "conversations_create_participant" ON public.conversations FOR INSERT TO authenticated WITH CHECK ((((participant_a = ( SELECT auth.uid() AS uid)) AND (participant_a < participant_b) AND vyom_can_message_user_v1(participant_b)) OR ((participant_b = ( SELECT auth.uid() AS uid)) AND (participant_a < participant_b) AND vyom_can_message_user_v1(participant_a))));
CREATE POLICY "conversations_read_authorized_participant_v2" ON public.conversations FOR SELECT TO authenticated USING ((((participant_a = ( SELECT auth.uid() AS uid)) AND vyom_can_message_user_v1(participant_b)) OR ((participant_b = ( SELECT auth.uid() AS uid)) AND vyom_can_message_user_v1(participant_a))));
CREATE POLICY "explore_user_controls_read_own" ON public.explore_user_controls FOR SELECT TO authenticated USING ((user_id = ( SELECT auth.uid() AS uid)));
CREATE POLICY "friend_requests_read_participants" ON public.friend_requests FOR SELECT TO authenticated USING ((((( SELECT auth.uid() AS uid) = requester_id) OR (( SELECT auth.uid() AS uid) = recipient_id)) AND (NOT is_explore_pair_blocked(requester_id, recipient_id))));
CREATE POLICY "friend_requests_select_participant" ON public.friend_requests FOR SELECT TO authenticated USING (((requester_id = ( SELECT auth.uid() AS uid)) OR (recipient_id = ( SELECT auth.uid() AS uid))));
CREATE POLICY "friend_requests_select_participants" ON public.friend_requests FOR SELECT TO authenticated USING (((auth.uid() = requester_id) OR (auth.uid() = recipient_id)));
CREATE POLICY "friend_requests_social_age_guard_v1" ON public.friend_requests AS RESTRICTIVE FOR ALL TO authenticated USING ((private.vyom_users_same_social_bracket_v1(auth.uid(), requester_id) AND private.vyom_users_same_social_bracket_v1(auth.uid(), recipient_id))) WITH CHECK (((requester_id = auth.uid()) AND private.vyom_users_same_social_bracket_v1(auth.uid(), recipient_id)));
CREATE POLICY "vyom_friend_requests_age_select_v2" ON public.friend_requests AS RESTRICTIVE FOR SELECT TO authenticated USING (((private.vyom_users_same_social_bracket_v1(( SELECT auth.uid() AS uid), requester_id) AND private.vyom_users_same_social_bracket_v1(( SELECT auth.uid() AS uid), recipient_id) AND (NOT is_explore_pair_blocked(requester_id, recipient_id))) OR admin_has_permission(( SELECT auth.uid() AS uid), 'members.read'::text)));
CREATE POLICY "Users can manage own interests" ON public.interest_profiles FOR ALL TO public USING ((auth.uid() = user_id));
CREATE POLICY "adult_profile_owner_guard_v1" ON public.interest_profiles AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1());
CREATE POLICY "interest_profiles_owner_all" ON public.interest_profiles FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can manage own personality profile" ON public.personality_profiles FOR ALL TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can view own personality profile" ON public.personality_profiles FOR SELECT TO public USING ((auth.uid() = user_id));
CREATE POLICY "adult_profile_owner_guard_v1" ON public.personality_profiles AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1());
CREATE POLICY "personality_profile_read_own" ON public.personality_profiles FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));
CREATE POLICY "personality_profiles_owner_all" ON public.personality_profiles FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can manage own visibility settings" ON public.profile_visibility FOR ALL TO public USING ((auth.uid() = user_id));
CREATE POLICY "adult_profile_owner_guard_v1" ON public.profile_visibility AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1());
CREATE POLICY "profile_visibility_owner_all" ON public.profile_visibility FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Members can insert their own profile" ON public.profiles FOR INSERT TO authenticated WITH CHECK (((( SELECT auth.uid() AS uid) = id) AND (NOT is_current_member_suspended())));
CREATE POLICY "Members can read their own profile" ON public.profiles FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = id));
CREATE POLICY "Members can update their own profile" ON public.profiles FOR UPDATE TO authenticated USING (((( SELECT auth.uid() AS uid) = id) AND (NOT is_current_member_suspended()))) WITH CHECK (((( SELECT auth.uid() AS uid) = id) AND (NOT is_current_member_suspended())));
CREATE POLICY "profiles_social_age_guard_v1" ON public.profiles AS RESTRICTIVE FOR ALL TO authenticated USING (((id = auth.uid()) OR (private.vyom_user_is_eligible_member_v1(auth.uid()) AND private.vyom_users_same_social_bracket_v1(auth.uid(), id)))) WITH CHECK ((id = auth.uid()));
CREATE POLICY "Users can manage own relationship preferences" ON public.relationship_preferences FOR ALL TO public USING ((auth.uid() = user_id));
CREATE POLICY "adult_profile_owner_guard_v1" ON public.relationship_preferences AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1());
CREATE POLICY "relationship_preferences_owner_all" ON public.relationship_preferences FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can manage own social preferences" ON public.social_preferences FOR ALL TO public USING ((auth.uid() = user_id));
CREATE POLICY "adult_profile_owner_guard_v1" ON public.social_preferences AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1());
CREATE POLICY "social_preferences_owner_all" ON public.social_preferences FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "user_entitlements_select_own" ON public.user_entitlements FOR SELECT TO authenticated USING ((user_id = auth.uid()));
CREATE POLICY "Users can insert own profile" ON public.user_profiles FOR INSERT TO public WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can update own profile" ON public.user_profiles FOR UPDATE TO public USING ((auth.uid() = user_id));
CREATE POLICY "Users can view own profile" ON public.user_profiles FOR SELECT TO public USING ((auth.uid() = user_id));
CREATE POLICY "user_profiles_owner_all" ON public.user_profiles FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY "Users can file reports for themselves" ON public.user_reports FOR INSERT TO authenticated WITH CHECK (((( SELECT auth.uid() AS uid) = reporter_id) AND is_current_member_active()));
CREATE POLICY "Users can read reports they filed" ON public.user_reports FOR SELECT TO authenticated USING (((( SELECT auth.uid() AS uid) = reporter_id) AND is_current_member_active()));
CREATE TABLE IF NOT EXISTS public.user_follows (
  follower_id uuid NOT NULL,
  target_id text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE IF NOT EXISTS public.calls (
  id uuid DEFAULT gen_random_uuid() NOT NULL PRIMARY KEY,
  caller_id uuid NOT NULL,
  receiver_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'ringing',
  accepted_at timestamp with time zone,
  ended_at timestamp with time zone,
  ended_by uuid,
  duration_seconds integer
);

CREATE OR REPLACE FUNCTION public.set_explore_user_control(
  p_target_user_id uuid,
  p_control text,
  p_enabled boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'A different target user is required' USING ERRCODE = '22023';
  END IF;
  IF p_control IS NULL OR p_control NOT IN ('block', 'mute') OR p_enabled IS NULL THEN
    RAISE EXCEPTION 'A valid control and enabled state are required' USING ERRCODE = '22023';
  END IF;
  PERFORM public.vyom_lock_user_pair_v1(v_user_id, p_target_user_id);
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_target_user_id) THEN
    RAISE EXCEPTION 'Target profile does not exist' USING ERRCODE = 'P0002';
  END IF;
  IF p_enabled THEN
    INSERT INTO public.explore_user_controls (user_id, target_user_id, control)
    VALUES (v_user_id, p_target_user_id, p_control)
    ON CONFLICT (user_id, target_user_id, control) DO NOTHING;
  ELSE
    DELETE FROM public.explore_user_controls
    WHERE user_id = v_user_id AND target_user_id = p_target_user_id AND control = p_control;
  END IF;
  IF p_control = 'block' AND p_enabled THEN
    DELETE FROM public.friend_requests
    WHERE (requester_id = v_user_id AND recipient_id = p_target_user_id)
       OR (requester_id = p_target_user_id AND recipient_id = v_user_id);
    DELETE FROM public.user_follows
    WHERE (follower_id = v_user_id AND target_id = p_target_user_id::text)
       OR (follower_id = p_target_user_id AND target_id = v_user_id::text);
  END IF;
  RETURN true;
END;
$function$;

CREATE POLICY "vyom_user_locations_owner_access" ON public.vyom_user_locations FOR ALL TO authenticated USING ((user_id = ( SELECT auth.uid() AS uid))) WITH CHECK ((user_id = ( SELECT auth.uid() AS uid)));
CREATE POLICY "Members can read own swipes" ON public.swipes FOR SELECT TO authenticated USING (((( SELECT auth.uid() AS uid) = user_id) AND is_current_member_active()));
CREATE POLICY "swipes_adult_only_guard_v1" ON public.swipes AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_adult_v1()) WITH CHECK (private.vyom_current_user_is_adult_v1());
CREATE POLICY "user_notifications_read_self" ON public.user_notifications FOR SELECT TO authenticated USING (((user_id = ( SELECT auth.uid() AS uid)) AND is_current_member_active()));
CREATE POLICY "user_notifications_mark_read_self" ON public.user_notifications FOR UPDATE TO authenticated USING (((user_id = ( SELECT auth.uid() AS uid)) AND is_current_member_active())) WITH CHECK (((user_id = ( SELECT auth.uid() AS uid)) AND is_current_member_active()));

CREATE TABLE IF NOT EXISTS public.communities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  description text,
  category text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.community_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL DEFAULT 'member',
  status text NOT NULL DEFAULT 'active',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (community_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.community_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id uuid REFERENCES public.communities(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  author_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  circle_name text,
  title text,
  content text,
  visibility text DEFAULT 'public',
  moderation_status text DEFAULT 'published',
  post_type text DEFAULT 'conversation',
  media_url text,
  media_object_key text,
  media_type text,
  is_deleted boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.media_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,
  bucket_name text NOT NULL DEFAULT 'vyom',
  object_key text,
  purpose text,
  content_type text,
  byte_size bigint,
  idempotency_key text,
  status text NOT NULL DEFAULT 'pending',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.vyom_reels (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  object_key text,
  caption text,
  status text NOT NULL DEFAULT 'published',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.explore_hidden_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  post_id uuid NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, post_id)
);

CREATE OR REPLACE FUNCTION public.is_community_member(p_community_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
  SELECT EXISTS (
    SELECT 1 FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = (SELECT auth.uid())
      AND cm.status = 'active'
  );
$fn$;

CREATE OR REPLACE FUNCTION public.is_explore_post_visible(p_post_id uuid, p_viewer_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
 SELECT p_viewer_id IS NOT NULL AND p_viewer_id=(SELECT auth.uid())
 AND public.is_current_member_active()
 AND EXISTS(SELECT 1 FROM public.community_posts p
 WHERE p.id=p_post_id AND p.moderation_status='published'
 AND private.vyom_users_same_social_bracket_v1(p.user_id,p_viewer_id)
 AND ((p.visibility='public' AND p.community_id IS NULL)
 OR (p.visibility IN ('circle','community') AND p.community_id IS NOT NULL AND public.is_community_member(p.community_id)))
 AND NOT EXISTS(SELECT 1 FROM public.explore_user_controls c WHERE c.user_id=p_viewer_id AND c.target_user_id=p.user_id AND c.control IN ('block','mute'))
 AND NOT EXISTS(SELECT 1 FROM public.explore_hidden_posts h WHERE h.user_id=p_viewer_id AND h.post_id=p.id)
 AND NOT EXISTS(SELECT 1 FROM public.explore_user_controls c WHERE c.user_id=p.user_id AND c.target_user_id=p_viewer_id AND c.control='block'));
$fn$;

GRANT EXECUTE ON FUNCTION public.is_community_member(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.is_explore_post_visible(uuid, uuid) TO authenticated, service_role;

COMMIT;
