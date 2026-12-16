# VYOM Typography and Logo Upgrade Report

**Date:** 2026-12-09

## Font installation

- Bundled the official Google Fonts variable font files locally: [Manrope](./assets/fonts/manrope/Manrope-Variable.ttf) (164,700 bytes) and [Noto Sans Devanagari](./assets/fonts/noto_sans_devanagari/NotoSansDevanagari-Variable.ttf) (641,944 bytes). Their OFL licenses are included beside each font.
- Configured weights 400, 500, 600, 700 and 800 in [pubspec.yaml](./pubspec.yaml). The same variable font file serves each weight, so there are no duplicate font binaries.
- Removed the `google_fonts` dependency and all test-only Google Fonts runtime-fetch setup. Fonts are bundled; runtime network access is not used.
- Registered Noto Sans Devanagari as the font fallback. A cmap check confirmed glyph coverage for the tested Hindi code points (`U+0928`, `U+092E`, `U+0938`, `U+094D`, `U+093F`) and Latin `VYOM`.
- `flutter pub get` completed successfully on retry with exit code 0. Its first attempt stalled and was interrupted with exit code 1.
- The generated Flutter font manifest was not inspected because the build did not complete, so font recognition by a completed Flutter build remains unverified.

## Central typography system

- [app_text_styles.dart](./lib/core/theme/app_text_styles.dart) is the shared Manrope style source, with the bundled Devanagari fallback and compact line heights.
- [app_theme.dart](./lib/core/theme/app_theme.dart) applies the shared text theme to both existing light and dark themes and sets typography for app bars, bottom navigation, navigation bars, buttons, inputs, tabs, dialogs, snackbars, popup menus, chips and list tile subtitles.
- [main.dart](./lib/main.dart) applies those themes to bootstrap, loading and initialization-error surfaces too.
- Replaced the direct Plus Jakarta Sans overrides in [vyom_text_field.dart](./lib/features/onboarding/widgets/vyom_text_field.dart) and [onboarding_step_indicator.dart](./lib/features/onboarding/widgets/onboarding_step_indicator.dart). Screens and reusable widgets inherit Manrope from the root theme; the privacy center's monospace code styling remains intentional.
- Kept the current light/dark color tokens and VYOM primary blue `#326DBB`. System text scaling remains enabled.

### Final type scale

| Role | Size | Weight | Line height |
| --- | ---: | ---: | ---: |
| Display heading | 26 px | 700 | 1.23 |
| Compact display | 24 px | 700 | 1.25 |
| Main screen heading | 22 px | 700 | 1.25 |
| Intermediate heading | 20 px | 600 | 1.30 |
| Secondary heading | 18 px | 600 | 1.30 |
| Section heading | 16 px | 600 | 1.30 |
| Card title | 14 px | 600 | 1.35 |
| Body large / input text | 14 px | 400 | 1.50 |
| Body normal | 13 px | 400 | 1.50 |
| Body small | 12 px | 400 | 1.40 |
| Button | 13 px | 600 | 1.35 |
| Input label / secondary label | 12 px | 500 | 1.35 |
| Caption | 11 px | 400 | 1.30 |
| Navigation / compact label | 10.5 px | 500 | 1.30 |

## Supplied logo and splash refresh

- Replaced the in-app logo asset with the supplied transparent PNG at [vyom_logo.png](./assets/logos/vyom_logo.png) (1558 x 475, 214,169 bytes). Its transparent alpha channel was confirmed.
- Routed splash, community header and reusable logo placements through the same asset. This covers the shared mark and wordmark used by Discover, app bars and the navigation drawer. Removed the old duplicate purple wordmark asset.
- Updated all five Android launcher mipmap sizes using the emblem region of the supplied logo on a dark teal background.
- Refreshed [splash_screen.dart](./lib/features/auth/screens/splash_screen.dart) with a teal/blue glow, a glass-style logo panel, compact Manrope tagline and responsive horizontal sizing. Existing authentication checks, session restoration and named-route navigation remain unchanged.
- Updated splash test expectations and removed obsolete Google Fonts test setup from affected test files.

## Verification results

| Check | Result | Actual exit code / evidence |
| --- | --- | --- |
| `flutter pub get` | **PASSED on retry** | Exit code 0. The first attempt stalled and was interrupted (exit code 1). |
| `dart format` on modified Dart files | **PASSED** | Exit code 0; 15 Dart files were formatted, with 2 requiring changes in the final pass. |
| Bundled font and logo files | **PASSED** | Both font binaries and licenses exist locally; the supplied PNG is 1558 x 475 with transparent alpha. |
| Noto Sans Devanagari cmap | **PASSED** | The Hindi and Latin code points listed above map to glyphs in the bundled font. |
| `flutter analyze --no-pub` | **NOT VERIFIED** | Stalled at `Analyzing Vyom...`; interrupted after 30 seconds, exit code 1. This is the interrupt status, not an analyzer result. |
| Focused `dart analyze` | **NOT VERIFIED** | Stalled while analyzing the typography file and was interrupted, exit code 1. |
| `flutter test --no-pub --timeout 30s --reporter expanded test/app_typography_test.dart test/cosmic_splash_screen_test.dart` | **NOT VERIFIED** | The runner remained at `loading .../test/app_typography_test.dart`; interrupted after about 40 seconds, exit code 1, before reporting test cases. |
| Existing widget/unit tests | **NOT VERIFIED** | The test runner did not get past the focused test-loading stage. No completed existing test results are available. |
| `flutter build apk --release --no-pub` | **NOT VERIFIED** | Gradle remained in `assembleRelease`; the command was interrupted, exit code 1. A pre-existing APK had an older timestamp and is not counted as this build's output. |
| `flutter build bundle --release --no-pub` | **NOT VERIFIED** | The command was interrupted without a final result or exit code. |
| Light/dark visual review, Hindi rendering and small/large device overflow | **NOT VERIFIED** | The test includes 320 x 640 and 1080 x 2400 logical sizes at 1.6 text scaling, but the runner did not complete. No app/device screenshots were available. |

## Remaining verification

1. Rerun the Flutter analyzer and focused plus existing widget/unit tests when the runner completes normally.
2. Complete a release build and inspect its generated font manifest.
3. Review light and dark themes on small and large Android devices with larger system text scaling, including splash, chat, feed, forms and safety/legal screens.

No unresolved implementation issue was observed in the source review. The analyzer, runtime glyph rendering, overflow review and release output remain unverified as recorded above.
