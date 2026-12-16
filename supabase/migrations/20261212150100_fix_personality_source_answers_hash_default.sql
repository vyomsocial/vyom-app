-- Ensure legacy source_answers_hash column has a default so onboarding upserts succeed.
-- Reconciled from duplicate version 202612030001 into a unique timestamp.
ALTER TABLE public.personality_profiles
  ALTER COLUMN source_answers_hash SET DEFAULT '';

NOTIFY pgrst, 'reload schema';
