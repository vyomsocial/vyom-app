# VYOM — Final Verified Findings Register

**Verification Date:** December 7, 2026  
**Methodology:** Independent source-level inspection across all `202` Dart files, `38` SQL migrations, `2` pgTAP suites, `4` Edge Functions, and Android release configuration.  
**Note:** SQL fixes (`202612061001`, `202612061002`, `batch2_authorization.test.sql`) are verified in source and marked `NEEDS RUNTIME VERIFICATION` because `psql`/`supabase`/`docker` are unavailable locally.

---

## 1. Summary Counts
- **Fixed (Source & Flutter Tests Verified):** **2** (`P0-02`, `P1-01`, plus `P1-03` — **3** Flutter-verified fixes)
- **Needs Runtime Verification (SQL Source Fixed):** **7** (`P0-01`, `P1-05`, `P1-06`, `P1-07`, `P1-08`, `SQL-01`, `SQL-02`)
- **Partial:** **1** (`P2-01` `discoverable_profiles_v2` block filter added; `security_invoker = true` still missing)
- **Open:** **1 P0** (`P0-03`), **14 P1** (`13` prior + `NEW-01`), **28 P2** (`25` prior + `NEW-02`, `NEW-03`, `NEW-04`), **9 P3**

---

## 2. Verified Findings Register (P0, P1 & New Findings)

| ID | Priority | Feature | Exact File & Line | Root Cause | Status | Recommended Fix & Migration | Dependencies / Regression Risk |
|---|---|---|---|---|---|---|---|
| `P0-01` | P0 | Community Join Requests | `202612020004:77-92` -> `202612061001` + `202612061002` | `UPDATE` policy lacked `WITH CHECK`; `1001` added unused `'cancelled'` | **NEEDS RUNTIME VERIFICATION** | Fixed in `202612061002`; run `batch2_authorization.test.sql` on staging | Depends on `202612030001` reconciliation; low regression risk |
| `P0-02` | P0 | Discover Profiles | `database_service.dart:96-185`, `202612061001:471` | Unbounded `discoverable_profiles_v2` / `profiles` query | **FIXED** | Bounded `.range()` (`limit: 20`) + `profiles_created_at_id_desc_idx` | Callers load page 0; add "load more" UI if needed |
| `P0-03` | P0 | Subscriptions / Paywall | `paywall_screen.dart:83-118`, `subscription_tiers_screen.dart:35,47,86,191-202` | No Play Billing SDK; `"Coming Soon"` stubs | **OPEN** | Integrate Play Billing + server receipt Edge Function, or hide paid UI | New `subscriptions` table + RLS (Batch E); `subscription_tiers_screen_test.dart` |
| `P1-01` | P1 | Auth & Routing | `welcome_screen.dart:295-310`, `app_routes.dart:79-125` | Unguarded demo bypass & missing route auth checks | **FIXED** | Gated behind `kDebugMode` + route guards in `AppRoutes` | `batch1_batch2_regression_test.dart` passes; low risk |
| `P1-02` | P1 | Session Storage | `auth_service.dart:61-69`, `pubspec.yaml:52` | `flutter_secure_storage` unused; plaintext `SharedPreferences` | **OPEN** | Implement `SecureLocalStorage` adapter + one-time migration | Must migrate existing sessions to avoid forced logout |
| `P1-03` | P1 | Password Recovery | `auth_service.dart:72-88`, `reset_password_screen.dart`, `splash_screen.dart:140-147` | Missing `passwordRecovery` listener & update UI | **FIXED** | Listener + `ResetPasswordScreen` + cold-start check | Needs real-device deep-link verification |
| `P1-04` | P1 | Android Release | `android/app/build.gradle.kts:78-84` | `isMinifyEnabled` / `isShrinkResources` omitted | **OPEN** | Enable R8 + `proguard-rules.pro` for WebRTC/FCM/Supabase | High regression risk if keep rules incomplete; test release APK |
| `P1-05` | P1 | Community Join Insert | `202612020004:57-75` -> `202612061001:7-30` | `INSERT` policy didn't enforce `status = 'pending'` | **NEEDS RUNTIME VERIFICATION** | Fixed in `202612061001`; verify via `batch2_authorization.test.sql` | Low |
| `P1-06` | P1 | User Follows | `202612010002:11,21-50` -> `202612061001:69-115` | `UPDATE` allowed; `INSERT` ignored blocks/private profiles | **NEEDS RUNTIME VERIFICATION** | `REVOKE UPDATE` + block/private checks in `202612061001` | Verify follow button flows in staging |
| `P1-07` | P1 | Nearby RPCs | `202605120001`, `202612030006` -> `202612061001:207-395` | `nearby_*` RPCs omitted auth, blocks, privacy, `age >= 18` | **NEEDS RUNTIME VERIFICATION** | Fixed in `202612061001`; verify via `batch2_authorization.test.sql` | Depends on `is_current_member_active()` |
| `P1-08` | P1 | Messaging Read Locks | `20261205161600:178-201` -> `202612061001:119-203` | `vyom_lock_user_pair_v1` inside `SELECT` RLS helper | **NEEDS RUNTIME VERIFICATION** | Removed locks from read path; kept in `vyom_get_or_create_conversation` | Re-run `chat_authorization.test.sql` (87 assertions) |
| `P1-09` | P1 | Storage Owner Delete | `202612060001:825-837` | `vyom_photos_media_delete_guard_v1` blocks owner delete | **OPEN** | Allow object owner in restrictive `DELETE` policy (new migration) | Test owner vs non-owner `DELETE` |
| `P1-10` | P1 | Migration History | `202612030001_chat_partner_profiles_rpc.sql` & `202612030001_fix_personality_source_answers_hash_default.sql` | Duplicate `202612030001` version prefix | **OPEN** | Query remote `schema_migrations` & repair/rename before push | Blocks `supabase db push` if un-reconciled |
| `P1-11`, `P1-12` | P1 | App Architecture | `pubspec.yaml`, `database_service.dart` (4,904 lines) | No state management; monolithic `DatabaseService` | **OPEN** | Incremental repository extraction behind facades (Batch F) | Moderate refactor risk; keep facades |
| `P1-13` | P1 | Onboarding Legal | `step01_account_setup_screen.dart:393,401` | Dead `onLinkTap: () {}` on Terms & Privacy links | **OPEN** | Wire to `CodexScreen` (Batch A) | Low |
| `P1-14` | P1 | Vibe Memory Leak | `vibe_screen.dart:944` | `commentCtrl` never disposed | **OPEN** | Extract stateful sheet / dispose on close (Batch A) | Low |
| `P1-15` | P1 | Swallowed Errors | `profile_screen.dart:176`, `vibe_screen.dart:650`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364` | Empty `catch` / `debugPrint`-only hides failures as empty UI | **OPEN** | Add error state + retry UI / user snackbars (Batch B/F) | Update affected widget tests |
| `P1-16` | P1 | Duplicate Call Race | `20261205161600:739-831`, `individual_chat_screen.dart:219-283` | `vyom_start_call_v1` dropped `pg_advisory_xact_lock`; no client debounce | **OPEN** | Restore `vyom_lock_user_pair_v1` in `vyom_start_call_v1` + UI guard (Batch B) | Low |
| `P1-17` | P1 | FCM Token Collision | `202612050003:224-235`, `call_push_notification_service.dart:250-264`, `auth_service.dart:143-149` | Offline logout leaves token bound; RPC blocks next user on device | **OPEN** | `deleteToken()` on logout + device-token reassignment in RPC (Batch B) | Test multi-account switching |
| `P1-18` | P1 | Call Tap Navigation | `call_push_notification_service.dart:218-231`, `main_shell.dart:185` | `pushNamedAndRemoveUntil` wipes stack; cold-start lifecycle race | **OPEN** | Auth check before queue; preserve active stack; handle cold start (Batch B) | Test cold/warm call tap |
| `P1-19` | P1 | Realtime & Polling | `main_shell.dart:355-363`, `database_service.dart:1581-1595`, `chats_screen.dart:47-57`, `vibe_screen.dart:231-234` | Unfiltered `messages` listeners; 60s poll + Realtime; resume refetch | **OPEN** | Filter channels, drop redundant poll, debounce resume (Batch F) | Verify unread badge updates |
| `NEW-01` | P1 | Controller Leaks | `step11_photos_screen.dart:296`, `profile_screen.dart:323,326` | `captionController`, `titleCtrl`, `contentCtrl` never disposed | **OPEN** | Dispose controllers when modal/dialog closes (Batch A) | Low |
| `NEW-02` | P2 | Missing `mounted` | `selfie_verification_screen.dart:52`, `create_post_screen.dart:82`, `travel_mode_screen.dart:485`, `step11_photos_screen.dart:127`, `profile_screen.dart:223`, `vibe_screen.dart:178` | `setState` called after `await` without `if (!mounted) return;` | **OPEN** | Add `mounted` guards before `setState` (Batch F) | Low |
| `NEW-03` | P2 | Dark Mode Colors | 17 screens/widgets (see `VYOM_UI_UX_GLITCH_REPORT.md`) | Hardcoded `Colors.white` / `Colors.black` | **OPEN** | Replace with `ThemeController` / `Theme.of(context)` tokens (Batch F) | Visual QA in light & dark mode |
| `NEW-04` | P2 | Help Center Stub | `help_center_screen.dart:93-106,135-156` | FAQ search has no listener; support modal has no backend | **OPEN** | Wire search filter + `support_tickets` table/RLS (Batch D) | New SQL migration |

*(All `P2-01`–`P2-26` and `P3-01`–`P3-09` remain tracked in `VYOM_COMPLETE_PRODUCTION_AUDIT.md` and scheduled across Batches A–G.)*
