# VYOM Supabase Security Audit

## 1. Client-Side & Storage Security Verification
- **Zero `service_role` or secret API keys in `lib/`**: Verified 0 matches across all Dart files.
- **Private Storage Buckets**: `chat-media`, `photos`, `private-profile-media`, and `verification-docs` remain `public = false` with authenticated RLS policies.
- **No Public URL Exposure**: `DatabaseService.uploadMediaBytes` returns `vyom-private://<bucket>/<path>` for `photos`, `private-profile-media`, and `chat-media`.
- **Stories RLS Alignment**: Fixed `ProfileStoriesScreen` to upload to `<uid>/story_<uuid>.<ext>` instead of `stories/<uid>/...`, aligning with `vyom_photos_upload_allowed_v1` and `vyom_photos_media_delete_v1`.
- **Path Traversal Sanitization**: `StorageMediaService.sanitizeFileName` strips directory separators and unsafe characters.

## 2. Preserved Security Remediations
- **FCM-01**, **SEC-01**, **AUTH-01**, **STOR-01**, **SEC-02**, **AUTH-02**, **AUTH-03**, **P1-09**, **RLS-02**, **RLS-03**, **RLS-04**, **EDGE-01**, **EDGE-02**, **P1-19**, and **Free-only billing** remain intact.
- **No Production Migrations Deployed**: Zero destructive DB operations or remote policy changes were performed.
- **P1-10 Duplicate Migration Prefix**: Preserved untouched pending remote migration-history evidence.
