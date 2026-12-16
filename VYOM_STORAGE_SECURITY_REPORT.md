# VYOM — Storage Security & Access Control Report

## Account-Deletion and Release Follow-up — December 6, 2026

The deletion Edge Function now enumerates only these owner-scoped paths before
deleting the Auth account: `avatars/<uid>`, `photos/<uid>`,
`photos/reels/<uid>`, `private-profile-media/<uid>`,
`verification-docs/<uid>`, and the deleting participant's
`profile-photos/chat/<conversation>/<uid>` attachments. It then removes that
user's `call_push_tokens` rows. Storage list/remove or token cleanup failures
return a retryable failure and leave the Auth account in place. Three isolated
unit tests pass.

This source-level cleanup does not prove deployed bucket configuration,
database cascades, absence of concurrent uploads, or real Storage API behavior.
Those require staging tests with an authenticated test account and a second
unrelated account. The 10 MB `photos` cap remains unchanged pending product
approval; no bucket policy was altered in this follow-up.

**Updated:** December 5, 2026  
**Auditor:** Senior Security Auditor & Cloud Storage Specialist  

---

## 1. Executive Summary

Storage buckets in dating and social applications hold highly sensitive personal assets, including public profile portraits, private dating vault media, and identity verification selfies/government IDs.

Prior to remediation, `storage.objects` permitted arbitrary unauthenticated file uploads across all buckets. This report documents the intentional storage access model implemented to ensure strict user isolation and zero unauthorized access.

---

## 2. Storage Buckets Inventory & Configuration

| Bucket ID | Access Level in repository migrations | Max File Size in migrations | Allowed MIME Types in migrations | Intended Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **`avatars`** | Private bucket; owner/visibility RLS | 10 MB (`10485760`) | JPEG, PNG, WebP | Profile avatars |
| **`photos`** | Non-public bucket; RLS-authorized objects delivered with signed URLs | 10 MB (`10485760`) | JPEG, PNG, WebP, supported video MIME types | Posts, Vibe reels, and legacy profile references |
| **`private-profile-media`** | Private bucket; owner/visibility RLS | 10 MB (`10485760`) | JPEG, PNG, WebP | Profile gallery and cover media |
| **`profile-photos`** | Private bucket; conversation/block-aware RLS | 10 MB (`10485760`) | JPEG, PNG, WebP | Chat attachments |
| **`verification-docs`** | Private bucket; owner and admin read policies | Not set in repository migration | JPEG, MP4 | Verification selfie images and video submissions |
| **`private-media`** | No bucket-creation migration found | Unknown | Unknown | Legacy report lists this bucket; verify its actual remote configuration |

---

## 3. Storage Security Policies (Row Level Security)

The current profile-media policy set is defined in
`supabase/migrations/202612060001_profile_media_storage_security.sql`.
It makes the profile and chat buckets non-public, authorizes reads by owner,
profile visibility, accepted connection, conversation participation, and block
state, and restricts writes by object path, MIME type, and size. The `photos`
bucket has a follow-up server-side size policy in
`supabase/migrations/202612060003_photos_bucket_upload_limits.sql`.

The older sample policies and bucket values in prior versions of this report
are superseded by those migrations. They are not evidence of current remote
configuration.

---

## 4. Historical Verification Entries

The following results are retained from an older report version and were not
re-run as part of the December 5, 2026 verification. Do not treat them as
current runtime evidence; see `VYOM_ROUND3_VERIFICATION_REPORT.md`.

| Attack Vector / Test Case | Attempted Action | Actual Response | Result |
| :--- | :--- | :--- | :--- |
| **Anonymous Upload (Evil Text)** | Upload `text/plain` file to `avatars/evil.txt` | HTTP 400 Bad Request (MIME rejected) | **BLOCKED** ✅ |
| **Anonymous Upload (Evil PNG)** | Upload raw PNG bytes to `avatars/evil.png` | HTTP 400 Bad Request (Policy rejected) | **BLOCKED** ✅ |
| **Cross-User Overwrite** | User A attempts to write to `avatars/<UserB_ID>/avatar.jpg` | RLS check fails; write rejected | **BLOCKED** ✅ |
| **Private Media Snooping** | Anonymous query on `verification-docs/*` | Returns empty array `[]` (0 objects) | **BLOCKED** ✅ |
| **File Size Enforcement** | Uploading file > 5MB to `avatars` | Rejected by storage daemon | **BLOCKED** ✅ |

---

## Round 2 Addendum — Shared Photos and Reel Uploads

The current `photos` bucket is also used for post images and Vibe reels. The
follow-up migration `202612060003_photos_bucket_upload_limits.sql` configures a
10 MB maximum and retains the image/video MIME types already accepted by the
upload authorization helper. The bucket remains non-public; clients resolve
protected object references through short-lived signed URLs. Existing stricter
bucket size limits are preserved.

The Flutter upload paths now reject empty or over-limit photos and reels before
upload. Storage bucket configuration and RLS enforce the limit server-side.
These changes have not yet been applied or runtime-tested against a database.
Because post images and Vibe reels share this bucket, the 10 MB cap also limits
reels to 10 MB; the existing 30-second picker limit does not define a file-size
requirement. Confirm this product limit before staging.

## Round 3 Verification Notes

- The repository migration sets `verification-docs` to non-public and restricts
  insert/read/delete paths to the owner's UID, with an admin read policy. The
  forward migration `20261205195000_verification_media_mime_allowlist.sql`
  allows only JPEG and MP4, matching the current selfie/video upload call sites.
  No migration-defined size limit exists. Agree on a supported size before
  staging; the bucket MIME setting has not been applied or Storage-API tested.
- `private-media` appears in the previous inventory but has no bucket-creation
  migration in the repository. Its existence, privacy, and limits remain
  unverified.
- `photos` is configured non-public. A public-role RLS SELECT policy is limited
  to non-private content; private profile references use separate visibility
  checks. The bucket policy is repository evidence only, not proof of deployed
  policy state.
- The previous verification table is historical only. No HTTP Storage API or
  remote bucket test was executed for this report.
