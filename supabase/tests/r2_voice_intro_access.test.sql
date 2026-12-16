BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT extensions.plan(6);

SELECT extensions.ok(
  pg_catalog.to_regprocedure('public.vyom_can_upload_voice_intro_v1()') IS NOT NULL,
  'voice intro upload eligibility helper exists'
);
SELECT extensions.ok(
  has_function_privilege(
    'authenticated',
    'public.vyom_can_upload_voice_intro_v1()',
    'EXECUTE'
  ),
  'authenticated users can check voice intro upload eligibility'
);
SELECT extensions.ok(
  NOT has_function_privilege(
    'anon',
    'public.vyom_can_upload_voice_intro_v1()',
    'EXECUTE'
  ),
  'anonymous users cannot check voice intro upload eligibility'
);
SELECT extensions.ok(
  pg_catalog.to_regprocedure('public.vyom_can_read_voice_intro_v1(uuid)') IS NOT NULL,
  'voice intro read authorization helper exists'
);
SELECT extensions.ok(
  has_function_privilege(
    'authenticated',
    'public.vyom_can_read_voice_intro_v1(uuid)',
    'EXECUTE'
  ),
  'authenticated users can request an authorized voice intro read'
);
SELECT extensions.ok(
  NOT has_function_privilege(
    'anon',
    'public.vyom_can_read_voice_intro_v1(uuid)',
    'EXECUTE'
  ),
  'anonymous users cannot request signed voice intro URLs'
);

SELECT * FROM extensions.finish();
ROLLBACK;
