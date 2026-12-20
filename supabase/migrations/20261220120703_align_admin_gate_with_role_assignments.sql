CREATE OR REPLACE FUNCTION public.vyom_is_admin_v1()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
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
REVOKE ALL ON FUNCTION public.vyom_is_admin_v1() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.vyom_is_admin_v1() FROM anon;
GRANT EXECUTE ON FUNCTION public.vyom_is_admin_v1() TO authenticated, service_role;
