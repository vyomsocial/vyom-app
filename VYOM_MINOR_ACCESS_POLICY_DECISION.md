# VYOM Minor-Access Policy Decision

**Review date:** 2026-12-09  
**Working recommendation:** Model A — restrict VYOM to adults aged 18 and over.  
**Approval state:** Recommended from source-code/product evidence; Play Console classification and final owner/legal approval are still outstanding.

## Why adult-only is the appropriate working model

The repository contains core dating and matchmaking features, including Discover, SoulMatch, relationship preferences, likes/matches, private chat, calls, and date planning. This is source evidence, not proof of the app's declared Play Store category or target audience. If dating/matchmaking is a core feature, Google Play's age-restricted-content policy requires the developer to restrict minor access; the developer must confirm the applicable classification in Play Console. See [Google Play: Age-restricted content and functionality](https://support.google.com/googleplay/android-developer/answer/16302250?hl=en-GB&rd=1).

No teen mode was created. A separate teen experience would materially change product scope and requires explicit product, legal, privacy, moderation, and platform-policy approval.

## Implemented source foundation

- Client-side age calculation and exact birthday boundary checks are centralized in [`adult_eligibility.dart`](./lib/core/utils/adult_eligibility.dart).
- Signup, sign-in, splash restoration, onboarding completion/resume, and protected named routes now fail closed unless the private DOB indicates age 18+; see [`adult_only_route_gate.dart`](./lib/core/widgets/adult_only_route_gate.dart), [`app_routes.dart`](./lib/core/routes/app_routes.dart), and the auth/onboarding screens.
- Pre-age signup permission prompts for location, camera, and microphone were removed. Location capture remains after the age/profile save path.
- [`20261209120000_adult_only_age_gate.sql`](./supabase/migrations/20261209120000_adult_only_age_gate.sql) is a new, unapplied server-side gate with a no-rewrite historical-data preflight, adult DOB checks, derived public age, restrictive RLS guards, and adult-aware discovery/message functions.

These controls use a user-entered DOB. They are not identity-backed or vendor-backed age assurance and cannot prove a person's real-world age.

## Release decision

**Do not represent this as production-ready or as verified minor protection.** Before release, the owner must confirm Play Console classification/target audience; resolve migration history and data preflight; review the migration against the actual database; run local/staging pgTAP and RLS tests; confirm the `private` schema is not API-exposed; configure a real child-safety point of contact and age-review path; publish and operationalize child-safety standards; and complete device/abuse-response exercises.

Google Play's [Child Safety Standards](https://support.google.com/googleplay/android-developer/answer/14747720?hl=en-GB) apply to Social and Dating apps even where children are not allowed. This source pass does not complete Play Console declarations or establish operational compliance. India-specific obligations require qualified counsel; see the [POCSO Act on India Code](https://www.indiacode.nic.in/indiacode/handle/123456789/2079?view_type=browse) and the current [MeitY IT Rules listing](https://www.meity.gov.in/documents/act-and-policies/information-technology-intermediary-guidelines-and-digital-media-ethics-code-rules-2021-it-rules-2021-IjM5QjMtQWa?pageTitle=Information-Technology-%28Intermediary-Guidelines-and-Digital-Media-Ethics-Code%29-Rules%2C-2021).

## Verification boundary

| Dimension | State |
|---|---|
| Source adult-only UX gate | Implemented locally; targeted tests passed |
| Server-side age/RLS migration | Authored locally; not applied or database-tested |
| Google Play classification/declarations | Not verified; owner action required |
| Strong age assurance / review appeal | Not implemented; provider and support route missing |
| Remote database / storage enforcement | Not verified |
| Two-device / abuse-response QA | Not run |
