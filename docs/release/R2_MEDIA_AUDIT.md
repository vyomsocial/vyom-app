# R2 media audit

## Result

New Flutter user media uploads use the `r2-media` Edge Function and a private
Cloudflare R2 bucket. The Edge Function checks ownership, purpose, declared
size, content type, uploaded object size/type/signature, and read authorization.
Upload URLs expire after 300 seconds; private read URLs expire after 60 seconds.
The client retries uploads and reports upload stages. Production R2 configuration
and physical end-to-end media tests were not available in this audit.

The provided production target is bucket `vyom` with CDN
`https://cdn.mygopal.in`; neither value was verified against live Cloudflare
configuration. The source currently returns short-lived, signed R2 URLs and
does not reference `cdn.mygopal.in`.

| Media feature | Upload implementation | Storage | Retrieval / authorization | Status |
|---|---|---|---|---|
| Profile avatar/photo/gallery | `DatabaseService` and signup use `StorageMediaService.uploadBinaryWithRetry` with `profile_avatar` / `profile_gallery` | R2 via `r2-media` | Signed URL; access RPC | Source path verified; live config not verified |
| Profile cover | `DatabaseService` with `profile_cover` | R2 via `r2-media` | Signed URL; access RPC | Source path verified; live config not verified |
| Explore post image/video | Post creation uses `community_post` | R2 via `r2-media` | Signed URL; community post access RPC | Source path verified; live config not verified |
| Vibe/reel video | `DatabaseService` with `reel` | R2 via `r2-media` | Signed URL; media access RPC | Source path verified; live config not verified |
| Stories | `ProfileStoriesScreen` with `story` | R2 via `r2-media` | Signed URL; media access RPC | Source path verified; live config not verified |
| Circle/community post media | `DatabaseService` / community post flow with `community_post` | R2 via `r2-media` | Signed URL; community post access RPC | Source path verified; live config not verified |
| Chat images, videos, documents | `IndividualChatScreen` with `chat_attachment` | R2 via `r2-media` | Signed URL; conversation membership/access checks | Source path verified; live config not verified |
| Voice introductions | `AdvancedExperiencesService` with `voice_intro` | R2 for new uploads | Voice-intro eligibility and read RPCs | New uploads verified; legacy Supabase Storage delete/read compatibility remains |
| Verification media | `DatabaseService` with `verification` | R2 via `r2-media` | Private signed access | Source path verified; live config not verified |
| Admin-uploaded media | No upload path found in `admin_panel/src`; a root bundled `_admin_app.js` contains an R2 invocation, but it is not editable source | Unknown for deployed Admin Panel | Must compare deployed Admin Panel with source | Blocked: deployed source/config not verified |

## Remaining Supabase Storage references

- `lib/features/experiences/services/advanced_experiences_service.dart` retains
  legacy `voice-intros` removal paths for old stored references.
- `supabase/functions/delete-account/index.ts` lists/removes Supabase Storage
  objects as legacy account cleanup and also invokes R2 cleanup.
- A targeted search of Flutter source found no remaining direct Supabase
  Storage upload call. Existing legacy objects are not migrated or deleted by
  this audit.

## Configuration and release blockers

- The Edge Function requires `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`,
  `R2_SECRET_ACCESS_KEY`, `R2_BUCKET_NAME`, and `R2_MEDIA_ALLOWED_ORIGINS`.
  Values were not inspected.
- The repository setup guide used `vyom-media-private-prod` as an example,
  which conflicts with the provided production bucket name `vyom`. Confirm
  `R2_BUCKET_NAME` and the actual Cloudflare bucket before deployment.
- `R2_MEDIA_ALLOWED_ORIGINS` must contain the exact deployed web origins.
  Android native requests do not depend on browser CORS.
- `https://cdn.mygopal.in` is not wired into the current media service. Do not
  assume CDN delivery is active; current protected reads use signed R2 URLs.
- No production bucket inventory, object-level authorization test, or
  physical-device upload/playback test was performed.

No existing media was migrated, deleted, or made public.
