# VYOM — Final Implementation Changelog

Date: 2026-12-08

## Security-critical remediation

- Explore now queries only rows with `visibility = 'public'`, `community_id IS NULL`, and `is_private = false` before applying database pagination. Refresh and ordinary pagination use the same predicates. The client adds a defensive filter; Circle feeds additionally require the current user to have active membership. RLS remains the authorization boundary.
- Added unapplied migration `supabase/migrations/20261208000100_post_chat_idempotency_visibility.sql`. It preflights required base-schema objects and historical rows, enforces the public/Circle invariant, tightens insert/update/read policies, adds the nullable chat idempotency UUID and unique index, and excludes Circle rows from the nearby public feed. It aborts instead of changing invalid historical data. No production migration was deployed.
- Chat image, video, and PDF sends now use one client UUID for the storage object path and message idempotency key. A retry first reconciles the message; same-process concurrent retries share one operation. Ambiguous failures retain the object rather than risking deletion of a committed attachment.
- Document selection now prefers in-memory bytes, safely falls back to a bounded local-file/read-stream read, treats picker cancellation as cancellation, and reports missing/inaccessible files. Chat documents are limited to PDF; extension/MIME allowlisting and PDF header/EOF checks supplement size and empty-file validation.
- Added Explore filter, send-coordinator, document-reader, storage-signature tests, and pgTAP files for community visibility and message uniqueness.

## Deliberate limitations

- `chat-media` remains private; existing conversation/sender-scoped Storage policies were not weakened or deployed.
- No automatic object deletion occurs after send failure. A client-side “check then delete” can race a concurrent retry; safe orphan reclamation needs a server-side, age-bounded process that rechecks committed message references. Failed sends may therefore leave an unreferenced private object.
- PDF checks identify expected markers, not full PDF structural validity or malware. A hostile client can bypass client-side validation; remote Storage authorization and any trusted content-scanning requirement remain separate.
- The repository omits base definitions for `community_posts`, `messages`, and several authorization functions. The migration deliberately fails if the expected remote schema does not match its preflight.

## Files changed

- `lib/core/services/database_service.dart`
- `lib/core/services/storage_media_service.dart`
- `lib/features/chat/screens/individual_chat_screen.dart`
- `lib/features/chat/services/chat_document_bytes.dart`
- `lib/features/chat/services/chat_media_send_coordinator.dart`
- `lib/features/chat/services/document_file_reader.dart` and platform implementations
- `lib/features/community/services/community_post_feed_filter.dart`
- `supabase/migrations/20261208000100_post_chat_idempotency_visibility.sql`
- `supabase/tests/community_posts_visibility.test.sql`
- `supabase/tests/chat_message_idempotency.test.sql`
- Focused tests under `test/`

There is no `.git` metadata in this checkout, so a repository diff could not be generated; no historical migration was edited.

## Splash-screen redesign

- Replaced the pure-canvas purple splash treatment with a full-bleed, bundled portrait Milky Way astrophotograph, using the existing transparent `assets/logos/vyom_logo.png` mark, a subtle `#326DBB` glow, and the requested “YOUR UNIVERSE. YOUR CONNECTIONS.” tagline.
- Kept entrance animation short and reduced-motion aware; only show a loading indicator while the authenticated profile check is pending. Existing recovery, signed-out, onboarding, and signed-in named-route decisions remain in `SplashScreen`.
- Matched Android `NormalTheme` backgrounds (light and dark resource variants) to the existing native launch background to avoid a theme-color flash.
- Added `assets/images/VYOM_SPLASH_ASSET_CREDITS.md` documenting author, source, CC BY 4.0 terms, and adaptation. The image is bundled locally; startup does not depend on network access.
- Added/updated `test/cosmic_splash_screen_test.dart` for asset inclusion, tagline, phone-size/text-scale layout, and signed-out routing. The current screen suite passed 3/3.
- Updated the splash assertions in `test/ecosystem_widgets_test.dart` and `test/widget_test.dart` to match the image-based logo/tagline instead of the retired pure-canvas treatment; both affected suites subsequently passed (16/16 and 3/3).
- Flutter widget tests found and fixed a missing class qualifier in the newly added oversized-PDF test; the updated storage suite now passes 9/9.
- Splash files/assets: `lib/features/auth/screens/splash_screen.dart`, `test/cosmic_splash_screen_test.dart`, `test/ecosystem_widgets_test.dart`, `test/widget_test.dart`, both `android/app/src/main/res/drawable*/launch_background.xml` variants, both Android `values*/styles.xml` variants, `assets/images/vyom_splash_milky_way.jpg`, and `assets/images/VYOM_SPLASH_ASSET_CREDITS.md`.
- Regression test correction: `test/storage_media_service_test.dart` now references `StorageMediaService.chatMediaBucketMaxBytes` in the oversized-file case.
