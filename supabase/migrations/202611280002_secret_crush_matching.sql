CREATE OR REPLACE FUNCTION public.get_mutual_secret_crushes_v1()
RETURNS TABLE (
  contact_user_id text,
  contact_name text,
  mutual_since timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT DISTINCT ON (selection.contact_identifier)
    selection.contact_identifier,
    selection.contact_name,
    GREATEST(selection.created_at, reciprocal.created_at)
  FROM public.secret_crushes AS selection
  JOIN public.secret_crushes AS reciprocal
    ON reciprocal.user_id::text = selection.contact_identifier
   AND reciprocal.contact_identifier = auth.uid()::text
  WHERE auth.uid() IS NOT NULL
    AND selection.user_id = auth.uid()
  ORDER BY
    selection.contact_identifier,
    GREATEST(selection.created_at, reciprocal.created_at) DESC;
$$;

REVOKE ALL ON FUNCTION public.get_mutual_secret_crushes_v1() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_mutual_secret_crushes_v1() FROM anon;
GRANT EXECUTE ON FUNCTION public.get_mutual_secret_crushes_v1() TO authenticated;
