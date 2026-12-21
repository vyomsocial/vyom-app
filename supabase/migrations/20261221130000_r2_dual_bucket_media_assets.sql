BEGIN;

ALTER TABLE public.media_assets
  ADD COLUMN IF NOT EXISTS bucket_name text NOT NULL DEFAULT 'vyom';

ALTER TABLE public.media_assets
  DROP CONSTRAINT IF EXISTS media_assets_bucket_name_check;

ALTER TABLE public.media_assets
  ADD CONSTRAINT media_assets_bucket_name_check
  CHECK (bucket_name IN ('vyom', 'vyom-private-media'));

CREATE INDEX IF NOT EXISTS media_assets_bucket_status_idx
  ON public.media_assets (bucket_name, status);

COMMIT;
