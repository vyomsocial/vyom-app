-- Create all 12 onboarding & extended profile tables used by ProfileService / SupabaseProfileRepository
-- Fixes Step 17 persistence errors ("Could not save your personality details") and onboarding_progress tracking.

CREATE TABLE IF NOT EXISTS public.onboarding_progress (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  current_step int NOT NULL DEFAULT 0,
  completed_steps int[] NOT NULL DEFAULT '{}',
  completion_status text NOT NULL DEFAULT 'not_started',
  last_saved_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.user_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text,
  date_of_birth_private timestamptz,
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
  languages text[] NOT NULL DEFAULT '{}',
  education text,
  profession text,
  industry text,
  job_title text,
  work_mode text,
  instagram_id text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.personality_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  energy_type text,
  calm_vs_energetic int,
  spontaneous_vs_planner int,
  social_vs_private int,
  creative_vs_analytical int,
  emotional_vs_practical int,
  communication_style text,
  conflict_style text,
  social_energy text,
  love_languages text[] NOT NULL DEFAULT '{}',
  personal_values text[] NOT NULL DEFAULT '{}',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.interest_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  interests text[] NOT NULL DEFAULT '{}',
  hobbies text[] NOT NULL DEFAULT '{}',
  favourite_interests text[] NOT NULL DEFAULT '{}',
  custom_interests text[] NOT NULL DEFAULT '{}',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.lifestyle_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  routine_type text,
  fitness_frequency text,
  food_preferences text[] NOT NULL DEFAULT '{}',
  pet_preference text,
  travel_frequency text,
  socializing_frequency text,
  weekend_lifestyle text,
  smoking_preference text,
  alcohol_preference text,
  work_life_balance text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.relationship_preferences (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  relationship_intention text,
  preferred_age_min int NOT NULL DEFAULT 18,
  preferred_age_max int NOT NULL DEFAULT 45,
  preferred_distance_km int NOT NULL DEFAULT 50,
  preferred_genders text[] NOT NULL DEFAULT '{}',
  relationship_pace text,
  communication_preference text,
  ideal_first_date text,
  relationship_values text[] NOT NULL DEFAULT '{}',
  partner_qualities text[] NOT NULL DEFAULT '{}',
  deal_breakers text[] NOT NULL DEFAULT '{}',
  future_goals text,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.social_preferences (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  friendship_enabled boolean NOT NULL DEFAULT false,
  dating_enabled boolean NOT NULL DEFAULT false,
  activity_partner_enabled boolean NOT NULL DEFAULT false,
  travel_companion_enabled boolean NOT NULL DEFAULT false,
  networking_enabled boolean NOT NULL DEFAULT false,
  creative_collab_enabled boolean NOT NULL DEFAULT false,
  local_circles_enabled boolean NOT NULL DEFAULT false,
  community_enabled boolean NOT NULL DEFAULT false,
  event_participation boolean NOT NULL DEFAULT false,
  shared_interest_connections boolean NOT NULL DEFAULT false,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.physical_profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  height_cm text,
  hair_color text,
  eye_color text,
  fashion_styles text[] NOT NULL DEFAULT '{}',
  fitness_interests text[] NOT NULL DEFAULT '{}',
  appearance_tags text[] NOT NULL DEFAULT '{}',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.profile_media (
  id text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  media_type text NOT NULL,
  storage_reference text NOT NULL,
  caption text,
  sort_order int NOT NULL DEFAULT 0,
  is_primary boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.profile_prompts (
  id text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  prompt_id int NOT NULL,
  prompt_text text NOT NULL,
  answer text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.profile_visibility (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  profile_visibility text NOT NULL DEFAULT 'connections',
  photo_visibility text NOT NULL DEFAULT 'connections',
  age_visible boolean NOT NULL DEFAULT true,
  gender_visible text NOT NULL DEFAULT 'everyone',
  pronouns_visible text NOT NULL DEFAULT 'connections',
  interests_visible text NOT NULL DEFAULT 'everyone',
  lifestyle_visible text NOT NULL DEFAULT 'connections',
  online_status boolean NOT NULL DEFAULT true,
  approximate_distance boolean NOT NULL DEFAULT true,
  discoverability text NOT NULL DEFAULT 'everyone',
  message_permissions text NOT NULL DEFAULT 'connections',
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.consent_records (
  id text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  purpose text NOT NULL,
  consent_status boolean NOT NULL,
  notice_version text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  withdrawn_at timestamptz
);

-- Enable RLS and grant owner read/write access on all 12 tables
DO $$
DECLARE
  t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'onboarding_progress',
    'user_profiles',
    'personality_profiles',
    'interest_profiles',
    'lifestyle_profiles',
    'relationship_preferences',
    'social_preferences',
    'physical_profiles',
    'profile_media',
    'profile_prompts',
    'profile_visibility',
    'consent_records'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('DROP POLICY IF EXISTS %I_owner_all ON public.%I', t, t);
    EXECUTE format(
      'CREATE POLICY %I_owner_all ON public.%I FOR ALL TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id)',
      t, t
    );
  END LOOP;
END $$;
