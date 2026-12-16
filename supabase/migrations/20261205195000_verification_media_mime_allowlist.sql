-- Limit verification uploads to the formats used by the selfie and video flows.
-- Leave file_size_limit unchanged until a supported-size requirement is approved.

INSERT INTO storage.buckets (
  id, name, public, allowed_mime_types
)
VALUES (
  'verification-docs',
  'verification-docs',
  false,
  ARRAY['image/jpeg', 'video/mp4']::text[]
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    allowed_mime_types = EXCLUDED.allowed_mime_types;
