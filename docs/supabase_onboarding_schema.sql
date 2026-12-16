-- ============================================================================
-- VYOM ONBOARDING & PROFILE SYSTEM - SUPABASE SCHEMA & SECURITY POLICIES
-- ============================================================================
-- Instructions: Run this script in your Supabase SQL Editor.
-- All tables enforce Row Level Security (RLS) guaranteeing private data separation.
-- Date of birth is stored in private tables and NEVER exposed via public profile APIs.
-- ============================================================================

-- 1. USER PROFILES
CREATE TABLE IF NOT EXISTS public.user_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name TEXT NOT NULL,
  date_of_birth DATE NOT NULL, -- Private: Age calculated on server/client, raw DOB never exposed
  gender TEXT,
  pronouns TEXT,
  headline TEXT,
  bio TEXT,
  short_bio TEXT,
  personal_intro TEXT,
  about_me TEXT,
  things_i_enjoy TEXT,
  personal_strengths TEXT,
  what_makes_happy TEXT,
  ideal_weekend TEXT,
  what_people_know TEXT,
  city TEXT,
  state TEXT,
  country TEXT,
  hometown TEXT,
  languages TEXT[] DEFAULT '{}',
  education TEXT,
  profession TEXT,
  industry TEXT,
  job_title TEXT,
  work_mode TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own profile" 
  ON public.user_profiles FOR SELECT 
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own profile" 
  ON public.user_profiles FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own profile" 
  ON public.user_profiles FOR UPDATE 
  USING (auth.uid() = user_id);

-- 2. PERSONALITY PROFILES
CREATE TABLE IF NOT EXISTS public.personality_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  energy_type TEXT,
  calm_vs_energetic INT CHECK (calm_vs_energetic BETWEEN 1 AND 5),
  spontaneous_vs_planner INT CHECK (spontaneous_vs_planner BETWEEN 1 AND 5),
  social_vs_private INT CHECK (social_vs_private BETWEEN 1 AND 5),
  creative_vs_analytical INT CHECK (creative_vs_analytical BETWEEN 1 AND 5),
  emotional_vs_practical INT CHECK (emotional_vs_practical BETWEEN 1 AND 5),
  communication_style TEXT,
  conflict_style TEXT,
  social_energy TEXT,
  love_languages TEXT[] DEFAULT '{}',
  personal_values TEXT[] DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.personality_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own personality profile" 
  ON public.personality_profiles FOR SELECT 
  USING (auth.uid() = user_id);

CREATE POLICY "Users can manage own personality profile" 
  ON public.personality_profiles FOR ALL 
  USING (auth.uid() = user_id);

-- 3. INTEREST PROFILES
CREATE TABLE IF NOT EXISTS public.interest_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  interests TEXT[] DEFAULT '{}',
  hobbies TEXT[] DEFAULT '{}',
  favourite_interests TEXT[] DEFAULT '{}',
  custom_interests TEXT[] DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.interest_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own interests" 
  ON public.interest_profiles FOR ALL 
  USING (auth.uid() = user_id);

-- 4. LIFESTYLE PROFILES
CREATE TABLE IF NOT EXISTS public.lifestyle_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  routine_type TEXT,
  fitness_frequency TEXT,
  food_preferences TEXT[] DEFAULT '{}',
  pet_preference TEXT,
  travel_frequency TEXT,
  socializing_frequency TEXT,
  weekend_lifestyle TEXT,
  smoking_preference TEXT, -- Sensitive, optional
  alcohol_preference TEXT, -- Sensitive, optional
  work_life_balance TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.lifestyle_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own lifestyle" 
  ON public.lifestyle_profiles FOR ALL 
  USING (auth.uid() = user_id);

-- 5. RELATIONSHIP PREFERENCES
CREATE TABLE IF NOT EXISTS public.relationship_preferences (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  relationship_intention TEXT,
  preferred_age_min INT DEFAULT 18,
  preferred_age_max INT DEFAULT 50,
  preferred_distance_km INT DEFAULT 50,
  preferred_genders TEXT[] DEFAULT '{}',
  relationship_pace TEXT,
  communication_preference TEXT,
  ideal_first_date TEXT,
  relationship_values TEXT[] DEFAULT '{}',
  partner_qualities TEXT[] DEFAULT '{}',
  deal_breakers TEXT[] DEFAULT '{}',
  future_goals TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.relationship_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own relationship preferences" 
  ON public.relationship_preferences FOR ALL 
  USING (auth.uid() = user_id);

-- 6. SOCIAL PREFERENCES
CREATE TABLE IF NOT EXISTS public.social_preferences (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  friendship_enabled BOOLEAN DEFAULT TRUE,
  dating_enabled BOOLEAN DEFAULT TRUE,
  activity_partner_enabled BOOLEAN DEFAULT FALSE,
  travel_companion_enabled BOOLEAN DEFAULT FALSE,
  networking_enabled BOOLEAN DEFAULT FALSE,
  creative_collab_enabled BOOLEAN DEFAULT FALSE,
  local_circles_enabled BOOLEAN DEFAULT FALSE,
  community_enabled BOOLEAN DEFAULT FALSE,
  event_participation BOOLEAN DEFAULT FALSE,
  shared_interest_connections BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.social_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own social preferences" 
  ON public.social_preferences FOR ALL 
  USING (auth.uid() = user_id);

-- 7. PHYSICAL PROFILES (Optional disclosures)
CREATE TABLE IF NOT EXISTS public.physical_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  height_cm TEXT,
  hair_color TEXT,
  eye_color TEXT,
  fashion_styles TEXT[] DEFAULT '{}',
  fitness_interests TEXT[] DEFAULT '{}',
  appearance_tags TEXT[] DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.physical_profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own physical profile" 
  ON public.physical_profiles FOR ALL 
  USING (auth.uid() = user_id);

-- 8. PROFILE MEDIA
CREATE TABLE IF NOT EXISTS public.profile_media (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  media_type TEXT NOT NULL, -- 'photo', 'video', 'voice'
  storage_reference TEXT NOT NULL,
  caption TEXT,
  sort_order INT DEFAULT 0,
  is_primary BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.profile_media ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own media" 
  ON public.profile_media FOR ALL 
  USING (auth.uid() = user_id);

-- 9. PROFILE PROMPTS
CREATE TABLE IF NOT EXISTS public.profile_prompts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  prompt_id INT NOT NULL,
  prompt_text TEXT NOT NULL,
  answer TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.profile_prompts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own prompts" 
  ON public.profile_prompts FOR ALL 
  USING (auth.uid() = user_id);

-- 10. PROFILE VISIBILITY SETTINGS
CREATE TABLE IF NOT EXISTS public.profile_visibility (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  profile_visibility TEXT DEFAULT 'connections',
  photo_visibility TEXT DEFAULT 'connections',
  age_visible BOOLEAN DEFAULT TRUE,
  gender_visible TEXT DEFAULT 'visible',
  pronouns_visible TEXT DEFAULT 'connections',
  interests_visible TEXT DEFAULT 'visible',
  lifestyle_visible TEXT DEFAULT 'connections',
  online_status BOOLEAN DEFAULT TRUE,
  approximate_distance BOOLEAN DEFAULT TRUE,
  discoverability TEXT DEFAULT 'discoverable',
  message_permissions TEXT DEFAULT 'connections',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.profile_visibility ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own visibility settings" 
  ON public.profile_visibility FOR ALL 
  USING (auth.uid() = user_id);

-- 11. CONSENT RECORDS (DPDP Compliance)
CREATE TABLE IF NOT EXISTS public.consent_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  purpose TEXT NOT NULL,
  consent_status BOOLEAN NOT NULL,
  notice_version TEXT DEFAULT '1.0',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  withdrawn_at TIMESTAMPTZ
);

ALTER TABLE public.consent_records ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own consent records" 
  ON public.consent_records FOR ALL 
  USING (auth.uid() = user_id);

-- 12. ONBOARDING PROGRESS (Resume support)
CREATE TABLE IF NOT EXISTS public.onboarding_progress (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  current_step INT DEFAULT 0,
  completed_steps INT[] DEFAULT '{}',
  completion_status TEXT DEFAULT 'not_started', -- 'not_started', 'in_progress', 'completed'
  last_saved_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.onboarding_progress ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own onboarding progress" 
  ON public.onboarding_progress FOR ALL 
  USING (auth.uid() = user_id);

-- Automatically update updated_at timestamp function
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply triggers
DROP TRIGGER IF EXISTS set_user_profiles_updated_at ON public.user_profiles;
CREATE TRIGGER set_user_profiles_updated_at
  BEFORE UPDATE ON public.user_profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS set_personality_updated_at ON public.personality_profiles;
CREATE TRIGGER set_personality_updated_at
  BEFORE UPDATE ON public.personality_profiles
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();
