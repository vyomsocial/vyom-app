# VYOM — Final FCM Verification (`FCM-01`)

**Verification Date:** December 7, 2026  
**Finding ID:** `FCM-01`  
**Severity:** P2  
**Fix Status:** **FIXED AND VERIFIED (Local Unit Tests)**  
**Device Verification Status:** **BLOCKED BY ENVIRONMENT** (No physical Android device attached)

## 1. Source Verification (`lib/core/services/call_push_notification_service.dart`)
- **Same-User Unregister:** `unregisterTokenForUser` checks `_registeredUserId == userId` or `persistedUid == userId` (`vyom_call_push_uid`, `vyom_call_push_token`) before invoking `rpcUnregister`.
- **Different-User Protection:** If `persistedUid != userId`, `unregisterTokenForUser` returns without calling `rpcUnregister` and without clearing `_clearPersistedTokenIfOwned(userId)` or another user's pending unregister key.
- **Missing State:** Empty `userId` or missing/empty token returns safely without throwing.
- **Async Race Protection:** `_tokenEpoch` increments on every `registerTokenForUser` and `unregisterTokenForUser`; stale async completions (`epoch != _tokenEpoch`) cannot clear newly registered token metadata.
- **Offline Retry:** Failed `rpcUnregister` queues `(token, userId)` in `vyom_pending_unregister_call_push_token` / `vyom_pending_unregister_call_push_uid` and retries safely when online (skipping if token is now owned by another active user).

## 2. Automated Test Evidence (`test/batch_b_calling_fcm_test.dart`)
- `flutter test --no-pub --concurrency=1`: **Exit `0`** (**138 passed, 0 failed, 0 skipped**), including 9/9 tests in `batch_b_calling_fcm_test.dart`:
  - Cold-start same-user unregister & cross-user isolation
  - Missing UID, missing token, and repeated unregister no-op safety
  - Offline logout retry queue & account-switch isolation
  - Delayed stale async unregister vs. User B new token registration
