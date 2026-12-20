CREATE OR REPLACE FUNCTION public.verify_my_adult_dob_v1(p_dob date)
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT public.verify_my_dob_v2(p_dob, NULL::text);
$$;

REVOKE ALL ON FUNCTION public.verify_my_adult_dob_v1(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_my_adult_dob_v1(date) TO authenticated;

NOTIFY pgrst, 'reload schema';
