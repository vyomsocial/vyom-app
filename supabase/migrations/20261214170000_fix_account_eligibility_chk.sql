-- Allow 'teen_safeguarded' in user_profiles_account_eligibility_chk.
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_account_eligibility_chk;

ALTER TABLE public.user_profiles
  ADD CONSTRAINT user_profiles_account_eligibility_chk
  CHECK (
    account_eligibility IN (
      'pending_age_verification',
      'eligible_adult',
      'teen_safeguarded',
      'restricted_minor',
      'suspended'
    )
  );

NOTIFY pgrst, 'reload schema';
