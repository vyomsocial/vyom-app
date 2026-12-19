# VYOM Flutter Android Audit — Phase 1

**Audit date:** 2026-12-16  
**Repository scope:** Flutter source and tests, checked-in Supabase migrations/functions/tests, Admin Panel source, and Android manifest.  
**Method:** Read-only source review and static name searches. No app source was changed, no tests were run, no live Supabase or Cloudflare resource was queried, and no secret values were read.

## Executive summary

- Seven Dart occurrences of `receiver_id` were found. Three relate to the `calls` table and match the checked-in call schema. One other query filter targets `messages.receiver_id`; the chat message insert path does not write that column, and no checked-in chat migration adds it.
- Flutter has three syntactic direct INSERT operations on `user_notifications`: one community-invite call, one primary helper insert, and one legacy fallback. The repository does not define that table or its client INSERT grant/RLS policy, so the deployed permission outcome cannot be determined from this repository alone. If the authenticated role is denied INSERT, these notification writes are swallowed while the parent action can still report success.
- Static comparison found 54 unique literal RPC names called by Flutter. Six have no SQL function definition in the checked-in repository. All six Edge Function names invoked by Flutter have a local `index.ts`; all seven additional RPC names called inside those Edge Functions also match checked-in migrations. Local definitions do not establish that an object is deployed.
- New Flutter media uploads route through the `r2-media` Edge Function and signed Cloudflare R2 uploads. Supabase Storage references remain for legacy signed reads and legacy voice-intro deletion.
- The highest-severity finding is that a teen DOB verification returns eligible while parental consent remains `pending_verification`; the eligibility helper checks age only and the repository has no consent-verification flow or access gate.

## 1. Every Flutter `receiver_id` occurrence

The search covered all Dart files under `lib/` and `test/`. There are seven matches in `lib/` and none in `test/`.

| Exact occurrence | Use | Audit result |
|---|---|---|
| [lib/features/main_shell.dart:127](./lib/features/main_shell.dart#L127) | Realtime stream filter on `calls.receiver_id` | Matches the call table’s `receiver_id` column. |
| [lib/features/main_shell.dart:149](./lib/features/main_shell.dart#L149) | Pending incoming call query on `calls.receiver_id` | Matches the call table’s `receiver_id` column. |
| [lib/features/main_shell.dart:387](./lib/features/main_shell.dart#L387) | Realtime filter on `messages.receiver_id` | **Likely schema/payload mismatch; see F-02.** |
| [lib/features/chat/screens/individual_chat_screen.dart:294](./lib/features/chat/screens/individual_chat_screen.dart#L294) | `p_receiver_id` argument to `vyom_start_call_v1` | RPC parameter, not a query filter; matches the checked-in call RPC signature. |
| [lib/features/call/screens/call_history_screen.dart:46](./lib/features/call/screens/call_history_screen.dart#L46) | `calls` query OR-filter for caller or receiver | Matches the call table schema. |
| [lib/features/call/screens/call_history_screen.dart:53](./lib/features/call/screens/call_history_screen.dart#L53) | Reads `receiver_id` from a call row | Call-history result mapping. |
| [lib/features/call/screens/call_history_screen.dart:146](./lib/features/call/screens/call_history_screen.dart#L146) | Reads `receiver_id` while rendering a call row | Call-history result mapping. |

The checked-in call schema declares `calls.receiver_id` at [supabase/migrations/202612050001_one_to_one_calls.sql:5](./supabase/migrations/202612050001_one_to_one_calls.sql#L5). The `vyom_start_call_v1` RPC signature also declares `p_receiver_id` at [supabase/migrations/202612050001_one_to_one_calls.sql:39](./supabase/migrations/202612050001_one_to_one_calls.sql#L39).

## 2. Findings

### F-01 — P1: Teen access is granted while parental consent is unverified

**Bug and reproduction:** Create a 12–17-year-old account through Quick Signup and provide any syntactically valid parent/guardian email. The client accepts the address by format at [lib/features/onboarding/screens/quick_signup_setup_screen.dart:298](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L298), then calls `verify_my_dob_v2` at [lib/features/onboarding/screens/quick_signup_setup_screen.dart:364](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L364). The migration stores `pending_verification` but returns `eligible: true` at [supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql:337](./supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql#L337) and [supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql:341](./supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql#L341). Quick Signup ignores the returned status and proceeds to save the profile at [lib/features/onboarding/screens/quick_signup_setup_screen.dart:386](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L386).

**Root cause:** The server eligibility helper only checks that age is between 12 and 120 at [supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql:27](./supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql#L27). The follow-up DOB migration also returns `eligible: true` while consent is pending at [supabase/migrations/20261214160000_fix_verify_dob_display_name.sql:120](./supabase/migrations/20261214160000_fix_verify_dob_display_name.sql#L120) and [supabase/migrations/20261214160000_fix_verify_dob_display_name.sql:124](./supabase/migrations/20261214160000_fix_verify_dob_display_name.sql#L124). A repository-wide search found no code that sends a consent confirmation, changes the status to `verified`/`declined`, or gates member access on that status. The teen tests cover age boundaries and route blocking, but do not exercise parent-email ownership or consent state.

**Severity:** P1 — the app records consent as pending but permits teen onboarding as eligible.

**Minimal fix:** Add an actual parent/guardian consent confirmation flow and make server-side eligibility/RLS require the verified state before account access is enabled. Keep the existing age-bracket and teen-safety restrictions.

**Required tests:** SQL/integration cases for 12–17 with missing, malformed, pending, verified, and declined consent; assert pending/declined users cannot proceed or access member-only data, verified teens can access only teen-safe features, under-12 remains rejected, and adult signup is unchanged.

### F-02 — P2: Incoming-message unread subscription filters on an unpopulated `receiver_id`

**Bug and reproduction:** With two accounts, send a chat message to the account whose app is open on the main shell. That shell subscribes to `messages` filtered by `receiver_id` at [lib/features/main_shell.dart:387](./lib/features/main_shell.dart#L387). The Dart message insert writes `conversation_id` and `sender_id` at [lib/core/services/database_service.dart:2643](./lib/core/services/database_service.dart#L2643) and [lib/core/services/database_service.dart:2644](./lib/core/services/database_service.dart#L2644), with no `receiver_id`. The tracked chat migration contains no `receiver_id` occurrence for `messages`; the checked-in `receiver_id` schema belongs to `calls`.

**Root cause:** The unread-count realtime filter appears to use the old direct-recipient message shape while current messages are conversation-based. The tracked chat migration has no `receiver_id` occurrence for `messages`; its message indexes are keyed by conversation/sender at [supabase/migrations/20261130054900_realtime_chat.sql:10](./supabase/migrations/20261130054900_realtime_chat.sql#L10) and [supabase/migrations/20261130054900_realtime_chat.sql:13](./supabase/migrations/20261130054900_realtime_chat.sql#L13). Unless an out-of-repository database column/trigger populates `messages.receiver_id`, incoming inserts will not match this subscription and the unread badge can remain stale until another refresh.

**Severity:** P2 — incoming-message unread updates may be missed in an active session.

**Minimal fix:** Subscribe using a supported conversation/participant signal or a server-side unread event that matches the current conversation-based schema; do not rely on a recipient column that message inserts do not populate.

**Required tests:** Verify the checked-in message schema and insert payload together, then add a realtime/integration test that inserts an incoming message using the production payload and asserts the recipient unread count refreshes.

### F-03 — P2: Notification reader expects legacy `type`, while writers use `event_type` and `entity_id`

**Bug and reproduction:** A profile follow/like, post like/comment, community invite, chat message, or support reply can create a row with `event_type` and `entity_id`. For example, `_notifyUser` writes those columns at [lib/core/services/database_service.dart:6436](./lib/core/services/database_service.dart#L6436) and [lib/core/services/database_service.dart:6437](./lib/core/services/database_service.dart#L6437), and the community invite does the same at [lib/core/services/database_service.dart:5702](./lib/core/services/database_service.dart#L5702). The support-reply trigger also writes `event_type`/`entity_id` at [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:241](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L241).

When the user opens notifications, `fetchNotifications` reads only `row['type']` at [lib/core/services/database_service.dart:6264](./lib/core/services/database_service.dart#L6264), derives `target_id` only from the encoded legacy value at [lib/core/services/database_service.dart:6267](./lib/core/services/database_service.dart#L6267), and overwrites `actor_id` from that same value at [lib/core/services/database_service.dart:6273](./lib/core/services/database_service.dart#L6273). The screen consumes `base_type` and `target_id` at [lib/features/notifications/screens/notifications_screen.dart:47](./lib/features/notifications/screens/notifications_screen.dart#L47) and [lib/features/notifications/screens/notifications_screen.dart:52](./lib/features/notifications/screens/notifications_screen.dart#L52).

**Root cause:** The writer uses the current structured columns but the reader still decodes only the legacy `type` string. Notifications may display as `general`, lose actor enrichment, and lack their deep-link target.

**Severity:** P2 — notification content may remain visible, but classification, actor display, and tap navigation can be wrong.

**Minimal fix:** Normalize both schemas when reading: prefer `event_type`, `entity_id`, and the explicit `actor_id`; fall back to parsing legacy `type` only when needed.

**Required tests:** Unit tests for new structured rows, legacy `type` rows, and mixed-schema rows; assert the rendered type, actor, target, and tap route for follow, like, comment, invite, chat, and support reply notifications.

### F-04 — P2: Flutter notification INSERT permissions cannot be verified from checked-in SQL

**Every direct Flutter INSERT:** community invitation at [lib/core/services/database_service.dart:5699](./lib/core/services/database_service.dart#L5699); `_notifyUser` primary insert at [lib/core/services/database_service.dart:6433](./lib/core/services/database_service.dart#L6433); legacy fallback insert at [lib/core/services/database_service.dart:6445](./lib/core/services/database_service.dart#L6445). These are three syntactic operations across two logical call paths.

**Permission comparison:** The checked-in repository has no `CREATE TABLE`, `GRANT INSERT`, or INSERT RLS policy for `public.user_notifications`. The only SQL occurrence is the support-reply trigger insert at [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:241](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L241), inside a `SECURITY DEFINER` trigger function at [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:217](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L217). That does not establish permission for an authenticated Flutter client.

**Which calls fail:** The live database permission state is not present in this repository, so I cannot truthfully identify which of the three currently fail without querying the external database. If the authenticated role lacks table INSERT privilege or an applicable INSERT policy, all three client operations fail. The community invite catches the notification error and still returns success at [lib/core/services/database_service.dart:5708](./lib/core/services/database_service.dart#L5708) and [lib/core/services/database_service.dart:5713](./lib/core/services/database_service.dart#L5713). `_notifyUser` retries only for missing-column error `42703` and swallows other insert failures at [lib/core/services/database_service.dart:6442](./lib/core/services/database_service.dart#L6442) and [lib/core/services/database_service.dart:6459](./lib/core/services/database_service.dart#L6459). Thus the parent action can succeed while the notification is silently absent.

**Severity:** P2 — notification delivery is conditional on an untracked database permission and failures are non-fatal.

**Minimal fix:** Version the notification table grants/RLS policy in a migration and prefer one server-side notification RPC/trigger with recipient ownership checks. Do not rely on best-effort client inserts for required notification delivery.

**Required tests:** pgTAP permission/RLS tests for authenticated own-recipient insert and cross-user rejection; tests proving invite/follow/like actions report notification delivery failures appropriately; a schema test for the legacy fallback columns.

### F-05 — P2: Six Flutter RPC names have no checked-in SQL definition

A static scan compared 54 unique literal RPC names in `lib/**/*.dart` with all 84 migration SQL files and 103 repository SQL files. Forty-eight names match checked-in migration definitions. These six do not:

| Missing SQL RPC | Flutter call site | Observed fallback |
|---|---|---|
| `create_community_comment` | [lib/core/services/database_service.dart:6200](./lib/core/services/database_service.dart#L6200) | Direct table insert fallback exists at [lib/core/services/database_service.dart:6221](./lib/core/services/database_service.dart#L6221). |
| `get_community_poll_results` | [lib/core/services/database_service.dart:3416](./lib/core/services/database_service.dart#L3416) | Call is caught; poll result behavior falls back to the client’s default option data. |
| `join_community` | [lib/core/services/database_service.dart:5637](./lib/core/services/database_service.dart#L5637), [lib/core/services/database_service.dart:5974](./lib/core/services/database_service.dart#L5974) | Direct membership upsert is attempted only for `PGRST202`/`42703`. |
| `record_swipe` | [lib/core/services/database_service.dart:427](./lib/core/services/database_service.dart#L427), [lib/core/services/database_service.dart:440](./lib/core/services/database_service.dart#L440) | Earlier table fallbacks are attempted, then two parameter-name variants of the absent RPC. |
| `submit_community_poll_vote` | [lib/core/services/database_service.dart:6112](./lib/core/services/database_service.dart#L6112) | No write fallback; the catch returns `false` at [lib/core/services/database_service.dart:6120](./lib/core/services/database_service.dart#L6120). |
| `toggle_community_post_like` | [lib/core/services/database_service.dart:6053](./lib/core/services/database_service.dart#L6053) | Direct like-table fallback exists at [lib/core/services/database_service.dart:6077](./lib/core/services/database_service.dart#L6077). |

**Root cause and reproduction:** A clean environment applying only checked-in migrations has no definitions for these names. Community poll voting fails on that environment because the only write path is the absent RPC. Some other operations have direct-table fallbacks; those fallbacks still depend on their own table grants/RLS and do not prove the RPC is unnecessary. Existing deployments may have out-of-band functions, which this repository-only audit cannot verify.

**Severity:** P2 — a community feature (poll voting) has no repository-defined backend implementation; other callers have conditional fallbacks.

**Minimal fix:** Add forward-only migrations for required RPCs with explicit grants and authorization, or change callers to a checked-in supported path after verifying the required RLS behavior.

**Required tests:** Add a static source-to-migration RPC inventory check and pgTAP tests for poll voting, membership, swipe, comment, and like authorization/return behavior on a database built from repository migrations.

### F-06 — P2: R2 deletion errors are swallowed before voice-intro metadata is deleted

**Bug and reproduction:** If the R2 delete request fails transiently while a user removes a voice intro, `removeObjectQuietly` catches and suppresses the error at [lib/core/services/storage_media_service.dart:520](./lib/core/services/storage_media_service.dart#L520) and [lib/core/services/storage_media_service.dart:528](./lib/core/services/storage_media_service.dart#L528). `deleteVoiceIntro` then deletes the `voice_profile_assets` row at [lib/features/experiences/services/advanced_experiences_service.dart:134](./lib/features/experiences/services/advanced_experiences_service.dart#L134) and [lib/features/experiences/services/advanced_experiences_service.dart:141](./lib/features/experiences/services/advanced_experiences_service.dart#L141).

**Root cause:** Cleanup reports no success/failure to the caller, so the metadata is removed even when the private R2 object may remain. The object can become an orphan with no app-level reference or retry path.

**Severity:** P2 — user-requested deletion can leave private storage objects behind.

**Minimal fix:** Return a deletion result or propagate failures; retain a retryable cleanup record and remove metadata only after confirmed deletion.

**Required tests:** Simulate success, R2 HTTP/network failure, and retry; assert metadata remains retryable after a failed delete and is removed after confirmed cleanup.

### F-07 — P2: No in-repository Admin Panel workflow can reply to support tickets

**Bug and reproduction:** A member can create/reply to a ticket through [lib/features/help/services/support_ticket_service.dart:112](./lib/features/help/services/support_ticket_service.dart#L112), where the client always inserts `sender_type: member` at [lib/features/help/services/support_ticket_service.dart:117](./lib/features/help/services/support_ticket_service.dart#L117). The SQL migration permits administrators with `support.respond` to insert replies at [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:173](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L173) and [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:189](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L189), and a trigger sends a notification for non-internal admin replies at [supabase/migrations/20261212180000_complete_support_ticketing_system.sql:240](./supabase/migrations/20261212180000_complete_support_ticketing_system.sql#L240). However, the Admin Panel exposes only analytics/users/claims/controls tabs at [admin_panel/src/app/page.tsx:98](./admin_panel/src/app/page.tsx#L98); its API returns “Unknown action” for unsupported requests at [admin_panel/src/app/api/admin/route.ts:108](./admin_panel/src/app/api/admin/route.ts#L108) and [admin_panel/src/app/api/admin/route.ts:186](./admin_panel/src/app/api/admin/route.ts#L186). No support ticket query/reply code is present under `admin_panel/src`.

**Root cause:** Database authorization/trigger support exists, but no in-repository admin UI or API uses it. External/manual database tooling could provide a response path, but that is outside this repository.

**Severity:** P2 if the VYOM Command Center is intended to support the ticket workflow; staff cannot reply from the checked-in admin application.

**Minimal fix:** Add an admin-protected ticket list/detail/reply path using the existing `support.read`/`support.respond` permissions and preserve internal-note visibility rules.

**Required tests:** Admin can list and reply only with the proper permission; members can read/reply only to their own tickets; internal notes remain hidden from members; an external admin reply updates status and creates a correctly linked notification.

## 3. Notification-flow inventory

`_notifyUser` is used by profile likes at [lib/core/services/database_service.dart:457](./lib/core/services/database_service.dart#L457), connection requests/acceptance at [lib/core/services/database_service.dart:698](./lib/core/services/database_service.dart#L698) and [lib/core/services/database_service.dart:1122](./lib/core/services/database_service.dart#L1122), follows at [lib/core/services/database_service.dart:1341](./lib/core/services/database_service.dart#L1341), and chat messages at [lib/core/services/database_service.dart:2719](./lib/core/services/database_service.dart#L2719). Post likes notify through [lib/core/services/database_service.dart:6065](./lib/core/services/database_service.dart#L6065); post comments notify through [lib/core/services/database_service.dart:6211](./lib/core/services/database_service.dart#L6211). Community invitations use their own direct insert at [lib/core/services/database_service.dart:5699](./lib/core/services/database_service.dart#L5699). Support replies notify from the SQL trigger described above.

No `receiver_id` filter is used for notification rows; the notification table queries use `user_id`. No Flutter or SQL test file references `user_notifications`, so INSERT permissions, the current/legacy schema fallback, and deep-link normalization are not covered by repository tests.

## 4. RPC and Edge Function inventory

### Direct Flutter RPCs

The 54 unique literal RPC names were compared against checked-in SQL definitions. Forty-eight are defined by repository migrations; the six absent names are listed in F-05. The other direct calls include the chat, call, profile, age, support, billing, community, and media-related RPCs.

### Edge Functions invoked by Flutter

All six invoked function names have a matching checked-in Edge Function entry point:

| Flutter invocation | Caller | Repository entry point |
|---|---|---|
| `ai-wingman` | [lib/core/ai/ai_providers.dart:161](./lib/core/ai/ai_providers.dart#L161) | [supabase/functions/ai-wingman/index.ts:1](./supabase/functions/ai-wingman/index.ts#L1) |
| `call-turn-credentials` | [lib/features/call/services/webrtc_call_controller.dart:383](./lib/features/call/services/webrtc_call_controller.dart#L383) | [supabase/functions/call-turn-credentials/index.ts:1](./supabase/functions/call-turn-credentials/index.ts#L1) |
| `delete-account` | [lib/core/services/database_service.dart:3960](./lib/core/services/database_service.dart#L3960) | [supabase/functions/delete-account/index.ts:1](./supabase/functions/delete-account/index.ts#L1) |
| `r2-media` | [lib/core/services/storage_media_service.dart:493](./lib/core/services/storage_media_service.dart#L493) | [supabase/functions/r2-media/index.ts:1](./supabase/functions/r2-media/index.ts#L1) |
| `send-incoming-call-notification` | [lib/features/chat/screens/individual_chat_screen.dart:300](./lib/features/chat/screens/individual_chat_screen.dart#L300), [lib/features/call/services/webrtc_call_controller.dart:881](./lib/features/call/services/webrtc_call_controller.dart#L881) | [supabase/functions/send-incoming-call-notification/index.ts:1](./supabase/functions/send-incoming-call-notification/index.ts#L1) |
| `verify-play-purchase` | [lib/core/services/billing_service.dart:99](./lib/core/services/billing_service.dart#L99) | [supabase/functions/verify-play-purchase/index.ts:1](./supabase/functions/verify-play-purchase/index.ts#L1) |

The seven additional RPC names called inside these Edge Functions also match checked-in migrations: `vyom_acquire_turn_rotation_lease_v1`, `vyom_can_upload_voice_intro_v1`, `vyom_check_edge_rate_limit_v1`, `vyom_claim_call_push_notification_v1`, `vyom_finish_call_push_notification_v1`, `vyom_record_turn_rotation_result_v1`, and `vyom_release_turn_rotation_lease_v1`. This is repository-definition coverage only; deployment, secrets, and live authorization were not queried.

## 5. R2 media flow

New Flutter uploads call `StorageMediaService.uploadBinaryWithRetry` directly, or use `uploadBinaryIfMissing` for chat attachments (which delegates to that method). Call sites include profile/photo, cover, verification, voice-intro, chat attachment, story, and quick-signup paths at [lib/core/services/database_service.dart:4037](./lib/core/services/database_service.dart#L4037), [lib/core/services/database_service.dart:4089](./lib/core/services/database_service.dart#L4089), [lib/core/services/database_service.dart:6736](./lib/core/services/database_service.dart#L6736), [lib/features/experiences/services/advanced_experiences_service.dart:73](./lib/features/experiences/services/advanced_experiences_service.dart#L73), [lib/features/chat/screens/individual_chat_screen.dart:1070](./lib/features/chat/screens/individual_chat_screen.dart#L1070), [lib/features/connections/screens/profile_stories_screen.dart:272](./lib/features/connections/screens/profile_stories_screen.dart#L272), and [lib/features/onboarding/screens/quick_signup_setup_screen.dart:220](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L220).

The shared service calls `r2-media` for `init-upload` at [lib/core/services/storage_media_service.dart:380](./lib/core/services/storage_media_service.dart#L380), PUTs bytes to the returned signed URL at [lib/core/services/storage_media_service.dart:404](./lib/core/services/storage_media_service.dart#L404), then calls `complete-upload` at [lib/core/services/storage_media_service.dart:412](./lib/core/services/storage_media_service.dart#L412). The Edge Function has corresponding upload/read actions at [supabase/functions/r2-media/index.ts:282](./supabase/functions/r2-media/index.ts#L282), [supabase/functions/r2-media/index.ts:445](./supabase/functions/r2-media/index.ts#L445), and [supabase/functions/r2-media/index.ts:494](./supabase/functions/r2-media/index.ts#L494).

No direct Supabase Storage upload call was found in Flutter source. Supabase Storage remains for legacy signed reads at [lib/core/services/storage_media_service.dart:667](./lib/core/services/storage_media_service.dart#L667) and legacy voice-intro deletion at [lib/features/experiences/services/advanced_experiences_service.dart:138](./lib/features/experiences/services/advanced_experiences_service.dart#L138). R2 deletion uses the Edge Function through [lib/core/services/storage_media_service.dart:527](./lib/core/services/storage_media_service.dart#L527).

## 6. Signup, DOB, and safety review

- The email-auth sheet is explicitly an 18+ signup path and uses `verify_my_adult_dob_v1` at [lib/features/auth/widgets/email_auth_bottom_sheet.dart:81](./lib/features/auth/widgets/email_auth_bottom_sheet.dart#L81) and [lib/features/auth/widgets/email_auth_bottom_sheet.dart:112](./lib/features/auth/widgets/email_auth_bottom_sheet.dart#L112).
- Quick Signup is the 12+ path and sends `p_parent_email` for teen DOB verification at [lib/features/onboarding/screens/quick_signup_setup_screen.dart:337](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L337) and [lib/features/onboarding/screens/quick_signup_setup_screen.dart:368](./lib/features/onboarding/screens/quick_signup_setup_screen.dart#L368). The DB enforces 12+ age and the same-age-bracket rules; the consent-state bypass is F-01.
- Under-12 and adult DOB rules have unit/SQL coverage, but the pending/verified/declined guardian-consent state has no test coverage in the checked-in Flutter or pgTAP tests.

## 7. Support tickets, calling, FCM, and relevant tests

- **Support:** Member ticket creation/replies exist in the Flutter service. The database migration defines ticket RLS, admin `support.respond`, and a notification trigger. The checked-in Admin Panel has no support ticket tab or API action (F-07). `supabase/tests/support_ticketing_system.test.sql` exercises database ticket access; it does not establish an in-app admin reply workflow.
- **Calls:** The call table schema and `vyom_start_call_v1` use the same `receiver_id`/`p_receiver_id` convention as Flutter. `call-turn-credentials` and `send-incoming-call-notification` are defined locally. The Edge notification payload sends `type` and `callId` at [supabase/functions/send-incoming-call-notification/index.ts:427](./supabase/functions/send-incoming-call-notification/index.ts#L427) and [supabase/functions/send-incoming-call-notification/index.ts:428](./supabase/functions/send-incoming-call-notification/index.ts#L428); Flutter handlers consume those fields at [lib/core/services/call_push_notification_service.dart:194](./lib/core/services/call_push_notification_service.dart#L194) and [lib/core/services/call_push_notification_service.dart:195](./lib/core/services/call_push_notification_service.dart#L195). The current merged Android release manifest includes `POST_NOTIFICATIONS` at [build/app/intermediates/packaged_manifests/release/processReleaseManifestForPackage/AndroidManifest.xml:14](./build/app/intermediates/packaged_manifests/release/processReleaseManifestForPackage/AndroidManifest.xml#L14).
- **FCM tests:** [test/batch_b_calling_fcm_test.dart:60](./test/batch_b_calling_fcm_test.dart#L60) and later cases cover token registration/unregistration state and stale async operations. They do not exercise Firebase delivery or a real device. [supabase/tests/chat_authorization.test.sql:139](./supabase/tests/chat_authorization.test.sql#L139) begins the broad call/chat authorization suite. No Edge-to-FCM integration test was run.
- **R2 tests:** [test/storage_media_service_test.dart:8](./test/storage_media_service_test.dart#L8) covers the R2 resolver and [test/storage_media_service_test.dart:37](./test/storage_media_service_test.dart#L37) covers legacy Storage reads; [supabase/tests/r2_media_assets.test.sql:48](./supabase/tests/r2_media_assets.test.sql#L48) covers media table/RLS behavior. These do not execute the `r2-media` HTTP handler against Cloudflare.
- **DOB/support tests:** [test/adult_eligibility_test.dart:6](./test/adult_eligibility_test.dart#L6), [test/age_verification_and_child_safety_test.dart:12](./test/age_verification_and_child_safety_test.dart#L12), and [test/teen_mode_12_plus_test.dart:12](./test/teen_mode_12_plus_test.dart#L12) cover DOB calculations and selected UI guards. [supabase/tests/age_verification_and_child_safety.test.sql:4](./supabase/tests/age_verification_and_child_safety.test.sql#L4) starts the SQL age test, which primarily exercises the adult verifier and does not cover guardian-consent verification. [supabase/tests/support_ticketing_system.test.sql:4](./supabase/tests/support_ticketing_system.test.sql#L4) starts the support persistence/RLS test; it does not establish an Admin Panel reply flow.

## 8. Validation limits

This was a repository-only, read-only audit. No Flutter/SQL tests were executed, no live Supabase permissions or deployed RPC/Edge Function state were queried, and no Cloudflare resources were read or modified. In particular, current `user_notifications` client grants/RLS cannot be determined from the checked-in SQL; F-04 therefore identifies the exact conditional failing calls without claiming that a live insert has already failed.
