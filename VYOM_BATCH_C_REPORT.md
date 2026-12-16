# VYOM — Batch C Completion Report

**Date:** December 7, 2026  
**Batch:** Batch C — FCM, Realtime and Storage Cleanup  

## 1. Findings Addressed
- `FCM-01` (**FIXED & UNIT TESTED**):
  - Persisted registered FCM token & UID in `SharedPreferences` (`vyom_call_push_token`, `vyom_call_push_uid`) in `lib/core/services/call_push_notification_service.dart`.
  - Implemented `unregisterTokenForUser` and `registerTokenForUser` with `_tokenEpoch` async race protection, strict `persistedUid == userId` ownership checks (`_clearPersistedTokenIfOwned`), missing UID/token guards, repeated-unregister safety, and offline retry queue (`vyom_pending_unregister_call_push_token` + `vyom_pending_unregister_call_push_uid`).
  - Added 4 comprehensive regression tests in `test/batch_b_calling_fcm_test.dart` (cold-start unregister + cross-user isolation, missing UID/token/repeated unregister, offline retry, and stale async race with User B login).
- `P1-19`: Scoped `MainShell._subscribeUnreadMessages` (`lib/features/main_shell.dart`) to user-filtered `messages` and `conversations` channels, and cancelled `_unreadDebounce` in `dispose()`.
- `STOR-01`: Updated `StorageMediaService._ownerId` (`lib/core/services/storage_media_service.dart`) for `chat-media/chat/<convId>/<uid>/...`, and updated `supabase/functions/delete-account/account_deletion.ts` to clean up legacy `profile-photos/chat/chat_<userId>_*` folders.

## 2. Verification & Status
- `flutter test --no-pub --concurrency=1`: **Exit `0`** (**138 passed, 0 failed, 0 skipped**, including all 9 tests in `batch_b_calling_fcm_test.dart`).
- `node --test supabase/functions/delete-account/account_deletion.test.mjs`: **Exit `0`** (**3 passed, 0 failed**).
- Physical device cold-start FCM wakeup & offline logout remain **NOT VERIFIED ON DEVICE**.
