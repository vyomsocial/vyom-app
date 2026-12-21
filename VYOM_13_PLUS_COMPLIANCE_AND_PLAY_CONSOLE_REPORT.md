# VYOM — 13+ Social Platform, Adult-Only Dating Separation & Play Console Report

Date: December 21, 2026  
Project: `C:\Users\Administrator\Desktop\Vyom` (`com.connect.vyom`)  
Status: Local implementation complete; **no production migrations, Edge Functions, website deploys, or Play Console submissions executed.**

---

## 1. Phase 1 Audit Summary & Migration Plan

### Existing Production/Repo Architecture Audited
- **Tables & Canonical Columns:** `public.user_profiles` (`date_of_birth`, `date_of_birth_private`, `age_tier`, `account_eligibility`, `age_verification_status`, `teen_mode_enabled`, `parent_guardian_email`, `parental_consent_status`, `parental_consent_requested_at`, `parental_consent_verified_at`, `safety_review_status`, `restriction_reason`), `public.guardian_consent_challenges`, `public.guardian_consent_audit`.
- **Server Authorization Helpers:** `private.vyom_user_is_adult_v1(uuid)`, `private.vyom_user_is_teen_v1(uuid)`, `private.vyom_user_is_teen_social_eligible_v1(uuid)`, `private.vyom_users_same_social_bracket_v1(uuid, uuid)`, `private.vyom_user_is_eligible_member_v1(uuid)`, `private.vyom_guard_private_dob_v1()`.
- **Gap Found:** Existing migrations (`20261214150000_teen_mode_12_plus_eligibility.sql`, `20261217153632`, `20261221150000`), Flutter (`adult_eligibility.dart`, `step02_age_eligibility_screen.dart`, `edit_profile_screen.dart`, `adult_only_route_gate.dart`, `codex_screen.dart`, `support_helpdesk_screen.dart`), and Admin Panel (`route.ts`, `AdminModulesWorkspace.tsx`) enforced a **12+** minimum age with `teen_12_17`.

### Migration Plan (`supabase/migrations/20261221160000_vyom_13_plus_social_and_adult_dating.sql`)
1. Extend `user_profiles_age_tier_check` to include `'under_13_restricted'` and `'teen_13_17'` while keeping legacy values readable.
2. Add `parental_consent_policy_version text` and `parental_consent_evidence jsonb NOT NULL DEFAULT '{}'::jsonb` to `public.user_profiles`.
3. Migrate legacy `teen_12_17` accounts aged **13–17** to `teen_13_17` (`teen_safeguarded`).
4. **Fail closed for <13:** Existing accounts under 13 (including 12-year-olds) are **not** silently converted into eligible teen accounts; they are transitioned to `under_13_restricted` / `restricted_minor` / `age_restricted` / `pending_review`.
5. Update `vyom_user_is_eligible_member_v1`, `vyom_user_is_teen_v1`, `vyom_user_is_teen_social_eligible_v1`, `vyom_guard_private_dob_v1`, `verify_my_dob_v2`, and `verify_my_adult_dob_v1` to enforce **13+**, `teen_13_17` (13–17), and `adult_18_plus` (18+).
6. Lock `parental_consent_policy_version` and `parental_consent_evidence` against client updates in `vyom_guard_private_dob_v1`.

---

## 2. Child Data, Guardian Consent & Legal Review Flags (Indian DPDP Act)

- **Implemented Technical Controls:**
  - Single-use expiring email verification + revocation tokens (`guardian_consent_challenges`, `guardian_consent_audit`).
  - Email change automatically revokes/expires active guardian consent challenges (`vyom_invalidate_guardian_challenges_on_email_change`).
  - Consent policy version (`2026-12-21-v2`) and verification evidence (`parental_consent_evidence`) recorded server-side.
  - Under-13 registration blocked server-side and client-side.
  - Zero third-party ad SDKs; AI personalization is strictly opt-in (`Settings -> AI & Privacy`).
- **Items Flagged for Qualified Legal Review:**
  1. **Verifiable Parental Consent (DPDP Act 2023 & Rules):** VYOM currently verifies guardian consent via a single-use email confirmation link to `parent_guardian_email`. Qualified Indian privacy counsel must confirm whether email-link verification satisfies the final notified DPDP Rules for verifiable parental consent, or whether government-ID / DigiLocker / token-based parent identity verification is required before enabling Teen Mode in India.
  2. **Turning-18 Transition:** A 17-year-old who turns 18 remains in `teen_13_17` (`teen_mode_enabled = true`) until explicit adult verification/review completes; legal & product should confirm the exact adult re-verification UX (e.g., selfie/ID verification).
  3. **Retention Windows:** VYOM does not invent fixed retention day counts in `website/privacy-policy.html` for CSAE legal holds, `admin_audit_logs`, or infrastructure backups; counsel should approve formal statutory retention schedules if required.

---

## 3. Paid Features & Teen Isolation Verification

- `vyom_record_play_purchase_v1` (`20261220120000_google_play_billing.sql`) enforces `private.vyom_user_is_adult_v1(p_user_id)` — non-adult/teen/unknown accounts are rejected server-side (`42501`) for `vyom_premium`, `vyom_profile_boost`, and `vyom_call_credits`.
- Teen accounts (`teen_13_17`) cannot access Swipe, Speed Dating, Likes/Super Likes, or adult discovery, and `vyom_users_same_social_bracket_v1` blocks adult-to-teen discovery and unsolicited messaging.
- Paid membership does **not** grant verified identity badges (identity verification remains separate via `identity-verification` / `user_profiles.age_verification_status`).

---

## 4. Google Play Console Declaration Recommendations

- **App Category:** **Social** (Social / Social networking / Chat / Community — **not** Dating-only).
- **Store Listing Positioning:** Lead with social discovery, interest Communities/Circles, Vibe stories, and 1-on-1 chat/calls; explicitly disclose that **Swipe & Dating is a secondary feature strictly restricted to verified 18+ adults**.
- **Target Audience:** Select **`13–15`**, **`16–17`**, and **`18+`**.
  - **Do NOT** select under-13 age bands.
  - **Do NOT** enable **"Restrict Minor Access"** in Play Console if you intend to serve the 13+ social platform with safeguarded Teen Mode (enabling Restrict Minor Access restricts distribution to 18+ only).
- **UGC, Communication & Content Rating:** Declare user-generated content (posts, photos, videos, chat), user-to-user text/voice/video communication, in-app reporting/blocking, and 18+ gated dating/matching features accurately in the IARC content rating questionnaire.
- **Permissions & Privacy Policy:**
  - `BLUETOOTH_CONNECT` is requested at runtime only when starting a WebRTC call (`WebRtcCallController.requestBluetoothAudioPermissionIfNeeded`), with graceful fallback to earpiece/speaker if denied or permanently denied.
  - `website/privacy-policy.html` discloses all 8 active service providers (Supabase, Cloudflare R2, Firebase FCM, Google Play, Metered, Geoapify, Resend, Google Gemini/OpenAI), account deletion, retention behavior without fabricated day counts, and user rights.
  - Clickable Privacy Policy links are present before login (`WelcomeScreen`), during onboarding (`Step01AccountSetupScreen`), and in `SettingsScreen`.

---

## 5. Approval Required Before Production Actions

1. Review & approve deploying `supabase/migrations/20261221160000_vyom_13_plus_social_and_adult_dating.sql` (plus earlier pending migrations) to Supabase production `rfqfydxhdubkdyzisgih`, and run pgTAP suite `supabase/tests/vyom_13_plus_social_and_adult_dating.test.sql` in CI/Docker.
2. Approve deploying updated `website/privacy-policy.html` to `https://www.vyomsocial.com/privacy-policy.html`.
3. Approve deploying updated `admin_panel/` to `https://admin.vyomsocial.com/`.
4. Approve updating Google Play Console declarations (Target Audience `13–15`, `16–17`, `18+`, Social category, Data Safety, Privacy Policy URL) when submitting the release.
