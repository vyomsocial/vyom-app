# VYOM Supabase Storage Security Audit

## 1. Storage Buckets & Policies Inspected

| Bucket | Public | Size Limit | Allowed MIME Types | Path Structure | RLS / Storage Policy Summary |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `chat-media` | `false` | 25 MiB (`26214400`) | `image/jpeg`, `image/png`, `image/webp`, `video/mp4`, `video/quicktime`, `audio/mp4`, `audio/aac`, `audio/mpeg`, `application/pdf` | `chat/<convId>/<uid>/<file>` | SELECT: active member + conversation participant + `vyom_can_message_user_v1` block check. INSERT: active member + owner `<uid>` + participant. DELETE: owner `<uid>`. |
| `photos` | `false` | 10 MiB (`10485760`) | `image/jpeg`, `image/png`, `image/webp`, `video/mp4`, `video/quicktime`, `video/mov`, `video/m4v`, `video/x-m4v` | `<uid>/<file>` or `reels/<uid>/<file>` | SELECT: authenticated + `NOT vyom_private_profile_photo_object_v1`. INSERT/UPDATE: `vyom_photos_upload_allowed_v2` (strict regex + MIME + <=10 MB). DELETE: owner `<uid>` (`vyom_photos_media_delete_v1`). |
| `private-profile-media` | `false` | 10 MiB (`10485760`) | `image/jpeg`, `image/png`, `image/webp` | `<uid>/<avatar\|gallery\|cover>/<file>` | SELECT: `vyom_profile_media_path_read_v1`. INSERT/UPDATE/DELETE: authenticated owner `<uid>`. |
| `verification-docs` | `false` | 50 MiB (`52428800`) | Verification media allowlist | `<uid>/<timestamp>_<safeName>` | Owner INSERT, admin/service review only. |

## 2. Client-Side Security & Path Alignment Fixes
- **Fixed Stories Path (`profile_stories_screen.dart`)**: Changed `stories/<uid>/<uuid>.jpg` (which violated `vyom_photos_upload_allowed_v1` and `vyom_photos_media_delete_v1`) to `<uid>/story_<uuid>.<ext>`.
- **No Public URL Exposure for Private Buckets (`database_service.dart`)**: `uploadMediaBytes` now returns `vyom-private://<bucket>/<path>` for `photos`, `private-profile-media`, and `chat-media`.
- **Path Traversal Sanitization (`storage_media_service.dart`)**: Added `StorageMediaService.sanitizeFileName` to strip directory separators and unsafe characters.
- **No Production Migrations Deployed**: All existing RLS and Storage policies were preserved without weakening security.
