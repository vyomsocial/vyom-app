-- Sync working hashed CDN avatar URLs from public.profiles back into
-- public.barg_profiles so direct barg_profiles queries also return 200 OK URLs.

BEGIN;

UPDATE public.barg_profiles b
SET
  avatar_url = p.avatar_url,
  avatar_urls = CASE
    WHEN pg_catalog.cardinality(COALESCE(p.avatar_urls, ARRAY[]::text[])) > 0
      THEN p.avatar_urls
    ELSE ARRAY[p.avatar_url]
  END,
  barg_updated_at = pg_catalog.now()
FROM public.profiles p
WHERE (
  p.id = b.barg_id
  OR (
    NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
    AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
        pg_catalog.lower(pg_catalog.btrim(b.barg_username))
  )
)
AND NULLIF(pg_catalog.btrim(p.avatar_url), '') IS NOT NULL
AND p.avatar_url IS DISTINCT FROM b.avatar_url;

COMMIT;
