-- Add onboarding columns to existing personality_profiles and onboarding_progress tables
-- (These tables already existed with older schemas, so CREATE TABLE IF NOT EXISTS skipped them.)

ALTER TABLE public.personality_profiles
  ADD COLUMN IF NOT EXISTS energy_type text,
  ADD COLUMN IF NOT EXISTS calm_vs_energetic int,
  ADD COLUMN IF NOT EXISTS spontaneous_vs_planner int,
  ADD COLUMN IF NOT EXISTS social_vs_private int,
  ADD COLUMN IF NOT EXISTS creative_vs_analytical int,
  ADD COLUMN IF NOT EXISTS emotional_vs_practical int,
  ADD COLUMN IF NOT EXISTS communication_style text,
  ADD COLUMN IF NOT EXISTS conflict_style text,
  ADD COLUMN IF NOT EXISTS social_energy text,
  ADD COLUMN IF NOT EXISTS love_languages text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS personal_values text[] NOT NULL DEFAULT '{}';

ALTER TABLE public.onboarding_progress
  ADD COLUMN IF NOT EXISTS current_step int NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS completed_steps int[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS completion_status text NOT NULL DEFAULT 'not_started',
  ADD COLUMN IF NOT EXISTS last_saved_at timestamptz NOT NULL DEFAULT now();

NOTIFY pgrst, 'reload schema';
