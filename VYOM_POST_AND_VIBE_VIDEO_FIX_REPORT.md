# VYOM Post, Stories & Vibe Video Fix Report

## 1. Actual Issues Found
1. **`uploadVibeVideo` Swallowed DB Insert Failure (`database_service.dart`)**: When `vyom_reels` insert failed, `uploadVibeVideo` caught and logged the error but still returned `videoUrl`, causing `VideoUploadScreen` to show `"Vibe uploaded & published!"` while leaving an orphaned video in Storage.
2. **`.mov` MIME Type Mismatch**: `uploadVibeVideo` sent `contentType: 'video/$ext'`, producing `'video/mov'` instead of `'video/quicktime'`.
3. **`uploadMediaBytes` Returned `getPublicUrl` for Private `photos` Bucket**: Updated `uploadMediaBytes` to return `vyom-private://photos/...` so private bucket objects are never persisted as public URLs.
4. **Stories RLS Path Violation (`profile_stories_screen.dart`)**: Uploaded to `stories/<uid>/...` in `photos`, which violated `vyom_photos_upload_allowed_v1` (allows `<uid>/<file>` or `reels/<uid>/<file>`) and `vyom_photos_media_delete_v1` (`split_part(name, '/', 1) = auth.uid()::text`).

## 2. Files Modified
- [database_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/database_service.dart)
- [video_upload_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/vibe/screens/video_upload_screen.dart)
- [profile_stories_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/connections/screens/profile_stories_screen.dart)

## 3. Exact Fixes Implemented
- Validated Vibe videos with `StorageMediaService.validateMedia` (maps `.mov` -> `video/quicktime`, enforces 10 MB `photos` bucket limit).
- Made `uploadVibeVideo` clean up the uploaded video object and return `null` if `vyom_reels` insert fails.
- Added duplicate-publish guard, file size/type validation, and Dark/Light theme tokens to `VideoUploadScreen`.
- Updated `ProfileStoriesScreen` to upload to `<uid>/story_<uuid>.<ext>` with accurate MIME detection and `uploadBinaryWithRetry`.
