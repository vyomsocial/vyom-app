# VYOM Migration Reconciliation Report

**Date:** 2026-12-20  
**Supabase Project:** `rfqfydxhdubkdyzisgih` (`ap-south-1`)  
**Current Counts:**
- **Production migration ledger (`supabase_migrations.schema_migrations`):** 145 entries
- **Local `supabase/migrations/`:** 106 files (97 original + 8 `20261220*` live production mirrors + 1 new `20261221130000_r2_dual_bucket_media_assets.sql`)
- **Matched by exact version:** 87
- **Live-only (in production ledger, no matching local version):** 58
- **Local-only (in `supabase/migrations/`, not in production ledger):** 19

---

## 1. Recent Production Fixes Verified & Mirrored Locally

All 8 `20261220*` production migrations were verified directly against `pg_proc`, `pg_views`, `pg_constraint`, and `supabase_migrations.schema_migrations` and mirrored into `supabase/migrations/`:

1. `20261220030717_align_legacy_dob_rpc_and_guardian_revocation_status.sql` — Verified `verify_my_adult_dob_v1` delegates adults to `verify_my_dob_v2` and rejects 12-17 with SQLSTATE `22023` guidance; `user_profiles_parental_consent_status_check` allows `'revoked'`.
2. `20261220092141_vyom_conversation_participants_compat_view.sql` — Verified `public.conversation_participants` view (`security_invoker = true`) over `public.conversations`.
3. `20261220092159_lock_down_conversation_participants_compat_view.sql` — Verified `REVOKE ALL` from `PUBLIC`/`anon`, `GRANT SELECT` to `authenticated`, `service_role`.
4. `20261220093016_allow_support_reply_notification_event_type.sql` — Verified `user_notifications_event_type_check` includes `'support_reply'`.
5. `20261220093027_allow_support_ticket_reply_audit_action.sql` — Verified `admin_audit_logs_action_check` includes `'support_ticket_replied'`.
6. `20261220120249_restrict_profile_completion_to_owner_or_admin.sql` — Verified `calculate_profile_completion_v1` restricts to owner, `service_role`, or `vyom_is_admin_v1()`, else SQLSTATE `42501`.
7. `20261220120638_fix_admin_age_review_permission_check.sql` — Verified `admin_review_age_restriction_v1` checks `auth.uid()` and `admin_has_permission(auth.uid(), 'members.manage')`.
8. `20261220120703_align_admin_gate_with_role_assignments.sql` — Verified `vyom_is_admin_v1` uses `admin_users` joined with `admin_role_assignments` (`SUPER_ADMIN`, `ADMIN`) or `service_role`.

---

## 2. Local-Only Migrations (19 Files)

| Version & File | Local | Prod Ledger | Effects in Prod? | Classification | Re-apply Danger | Recommended Action |
|---|---|---|---|---|---|---|
| `202605120001_nearby_discovery.sql` | Yes | No | Yes (`vyom_user_locations` exists) | Alias / applied under another version | Low (`IF NOT EXISTS`) | Do not apply; mark/archive or keep as historical alias |
| `202611280001_follow_stats.sql` | Yes | No | Yes (`get_follow_stats_v1` exists) | Alias / applied under another version | Medium (may overwrite newer RPC hardening) | Do not apply |
| `202611280002_secret_crush_matching.sql` | Yes | No | Yes (`get_mutual_secret_crushes_v1` exists) | Alias / applied under another version | Medium (may overwrite newer RPC hardening) | Do not apply |
| `202611280003_trust_verification.sql` | Yes | No | Yes (`verification_submissions` exists) | Alias / applied under another version | Low (`IF NOT EXISTS`) | Do not apply |
| `202611280004_trust_reporting_contacts.sql` | Yes | No | Yes (`user_reports` exists) | Alias / applied under another version | Low (`IF NOT EXISTS`) | Do not apply |
| `202611290002_profile_follow_counts.sql` | Yes | No | Yes (`user_follows` indexes exist) | Alias / applied under another version | Low (`IF NOT EXISTS`) | Do not apply |
| `20261215020000_admin_ai_provider_config.sql` | Yes | No | **No** (`admin_ai_provider_config` missing!) | **Genuine missing migration** | Low (additive `CREATE TABLE IF NOT EXISTS`) | **Review & apply** (needed by `admin_panel/src/app/api/admin/route.ts`) |
| `20261215030000_get_discoverable_profiles_rpc.sql` | Yes | No | Yes (`get_discoverable_profiles_v1` matches live) | Applied directly / alias | Medium (replaces live RPC) | Do not apply |
| `20261215040000_fix_circle_post_visibility.sql` | Yes | No | **Superseded** (live `is_explore_post_visible` uses `vyom_users_same_social_bracket_v1`) | Superseded by teen social safeguards | **HIGH (would regress teen Explore posts to 18+ only)** | **Never apply** |
| `20261216100000_r2_voice_intro_assets.sql` | Yes | No | Yes (live `20261216141846_r2_voice_intro_assets`) | Renamed/re-timestamped alias | Medium | Do not apply |
| `20261216110000_explore_media_reference_compat.sql` | Yes | No | Yes (live `20261216141907_explore_media_reference_compat`) | Renamed/re-timestamped alias | **HIGH (older 18+-only version)** | **Never apply** |
| `20261217100000_age_matched_teen_social_chat.sql` | Yes | No | Yes (superseded by `20261218184150`–`20261218184318`) | Superseded draft | **HIGH (would overwrite newer live teen policies)** | **Never apply** |
| `20261217153900_guardian_consent_secure_verification.sql` | Yes | No | **No** (live uses `20261218131340`+) | Superseded draft | **HIGH (would alter live guardian consent RPCs)** | **Never apply** |
| `20261218135500_support_admin_mutations_atomic.sql` | Yes | No | **No** (`admin_add_support_note_v1` & `admin_update_support_ticket_status_v1` missing!) | **Genuine missing migration** | Low (adds two `service_role` RPCs) | **Review & apply** (required by Admin Panel support actions) |
| `20261218135600_guardian_consent_complete_verification.sql` | Yes | No | **No** (live uses `vyom_guardian_consent_decide_v1`) | Superseded draft | **HIGH (would conflict with live guardian consent)** | **Never apply** |
| `20261218135700_unify_legacy_dob_verification.sql` | Yes | No | **Superseded** by `20261220030717` | Superseded draft | **HIGH (would regress 12-17 `22023` error in `verify_my_adult_dob_v1`)** | **Never apply** |
| `20261220120000_google_play_billing.sql` | Yes | No | **No** (`play_purchase_records` missing) | **Genuine missing migration** | Low (additive table + RPCs; test with pgTAP first) | **Review & apply** with Play Billing rollout |
| `20261221120000_vyom_swipe_dating.sql` | Yes | No | **No** (`vyom_swipe_actions` missing) | **Genuine missing migration** | Low (additive; fixed locally to preserve teen chat & gate trial rollout) | **Review & apply** after pgTAP pass |
| `20261221130000_r2_dual_bucket_media_assets.sql` | Yes | No | **No** (`media_assets.bucket_name` missing) | **New additive migration** | Low (adds `bucket_name` default `'vyom'`) | **Review & apply** before dual-bucket `r2-media` deploy |

---

## 3. Live-Only Migrations (58 Entries in Production Ledger)

All 58 live-only entries are already applied in production (`rfqfydxhdubkdyzisgih`). They fall into 4 groups:

1. **Empty ledger markers (`stmt_count = 0`, 12 entries):** `20261117000000`, `20261117120000`, `20261117182000`, `20261118000000`, `20261118153000`, `20261119000000`, `20261120000000`, `20261121000000`, `20261126000000`, `20261127000000`, `20261128000000`, `20261128120000`, `20261128130000` (13 entries actually; ledger-only markers where SQL was applied via dashboard/CLI). **Action:** Do not re-apply; mirror as empty/commented files only if `supabase db pull` / CI requires parity.
2. **Renamed/re-timestamped `20261117*`–`20261119*` migrations (22 entries):** e.g. `20261117105222_20261117_create_user_media`, `20261117105224_20261117_admin_panel`, `20261118081731_barg_imported_profiles` through `20261119163846_vyom_reel_saves`. Their effects exist in production and many have local counterparts under different timestamps. **Action:** Do not re-apply; treat production ledger as authoritative.
3. **Production security/search_path/RLS/ad/R2 hotfixes (`20261215*`–`20261217*`, 12 entries):** `20261215182818_harden_mutable_function_search_paths`, `20261215182914_restrict_trigger_function_direct_execution`, `20261216081029`, `20261216081102`, `20261216113255`, `20261216113400`, `20261216113643`, `20261216141846`, `20261216141907`, `20261217031939_create_hybrid_ad_management_foundation`, `20261217065302`, `20261217074603`. **Action:** Already live; mirror into local `supabase/migrations/` if full CLI `db push` parity is desired.
4. **Production Guardian Consent & Teen Social hotfixes (`20261218*`, 11 entries):** `20261218131340`, `20261218131425`, `20261218142043`, `20261218182936`, `20261218183428`, `20261218183620`, `20261218183806`, `20261218183843`, `20261218184150`, `20261218184308`, `20261218184318`. **Action:** Already live; do not overwrite with older `20261217*` / `20261218135600` local drafts.
