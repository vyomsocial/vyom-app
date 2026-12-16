# VYOM — Final Dependency & Regression Map

**Date:** December 7, 2026

| Fix / Change | Depends On | Potential Regressions if Ordered Wrong | Mitigation |
|---|---|---|---|
| **Any new SQL migration (`Batch A–E`)** | Reconcile `202612030001` (`P1-10`) on remote `schema_migrations` | `supabase db push` fails on duplicate version key | Query remote `schema_migrations` first; repair/rename unapplied file |
| **`P1-02` (`FlutterSecureStorage`)** | `AuthService.initialize()` + `P2-07` (`allowBackup="false"`) | Existing users logged out on app upgrade | One-time migration from legacy `SharedPreferences` session key |
| **`P1-09` (Storage owner delete)** | `202612060001` `vyom_private_profile_media_objects` | Over-permissive `DELETE` policy could expose other users' files | Keep `AS RESTRICTIVE` and require `auth.uid()` ownership |
| **`P1-16` (`vyom_start_call_v1` lock)** | `vyom_lock_user_pair_v1` (`20261205161600`) | None if lock order is canonical (`LEAST`/`GREATEST` UUIDs) | Always use `vyom_lock_user_pair_v1` |
| **`P1-17` (FCM token reassignment)** | `call_push_tokens` & `AuthService.signOut()` | Remote token hijack if non-device user could guess FCM token | FCM tokens are high-entropy Google Play Services secrets; also call `deleteToken()` on logout |
| **`P1-18` (Call tap navigation)** | `MainShell` & `CallScreen` lifecycle | Breaking cold-start incoming call dialog | Test both terminated-app and active-`CallScreen` notification taps |
| **`P1-04` (R8 / ProGuard)** | `Batches A–F` complete | Runtime `ClassNotFoundException` / `MissingMethodException` in `flutter_webrtc`, `firebase_messaging`, or `supabase_flutter` | Add explicit keep rules in `proguard-rules.pro` and run full physical-device QA on R8 APK |
| **`P1-19` (Drop 60s chat polling)** | Filtered Realtime `messages` channel | Missed unread badge updates if Realtime disconnects | Keep polling only as disconnected fallback when `RealtimeChannel` is not subscribed |
| **`P0-03` (Play Billing)** | Server-side entitlement table + Edge Function | Client-side spoofing or Play Store rejection | Never trust client purchase state without server-side Google Play API verification |
