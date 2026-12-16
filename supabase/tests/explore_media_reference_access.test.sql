BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT extensions.plan(3);

SELECT extensions.ok(
  pg_catalog.to_regprocedure(
    'public.vyom_can_read_community_post_media_v1(uuid)'
  ) IS NOT NULL,
  'community post media authorization helper exists'
);
SELECT extensions.ok(
  has_function_privilege(
    'authenticated',
    'public.vyom_can_read_community_post_media_v1(uuid)',
    'EXECUTE'
  ),
  'authenticated users can request an authorized community post media read'
);
SELECT extensions.ok(
  NOT has_function_privilege(
    'anon',
    'public.vyom_can_read_community_post_media_v1(uuid)',
    'EXECUTE'
  ),
  'anonymous users cannot request signed community post media URLs'
);

SELECT * FROM extensions.finish();
ROLLBACK;
