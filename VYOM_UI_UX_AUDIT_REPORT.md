# VYOM UI/UX Audit Report

**Date:** 2026-12-09  
**Scope:** Source-level review of the current Flutter theme and app structure. No full screen-by-screen device review was possible in this environment.

## Verified design-system source

- `lib/core/theme/app_theme.dart` builds centralized light and dark `ThemeData` from `AppTextStyles` and shared color tokens.
- `lib/core/theme/app_text_styles.dart` defines the compact Manrope scale and a `NotoSansDevanagari` fallback.
- `lib/core/theme/app_colors.dart` retains the VYOM blue `#326DBB` in light/dark tokens.
- Local font assets exist: `assets/fonts/manrope/Manrope-Variable.ttf` and `assets/fonts/noto_sans_devanagari/NotoSansDevanagari-Variable.ttf`; `pubspec.yaml` declares the family assets.
- Existing test source covers light/dark typography, English/Hindi text, 320×640 and 1080×2400 view sizes, and a 1.6 text scale. The corrected typography test passed (3/3, exit 0).

## Findings

| ID | Severity | Finding / root cause | Fix applied | Test/deployment status | Risk |
|---|---|---|---|---|---|
| VY-UI-01 | P2 | No physical small/large Android device or emulator screenshots were captured. | No speculative screen redesign was made. | Discover widget suite PASS (7 tests); device/theme rendering NOT VERIFIED. | Overflow and clipping could remain on physical screens. |
| VY-FONT-01 | P2 | Typography test accessed font fields on `ThemeData`, which has no such getters. | Test now checks `theme.textTheme.bodyLarge` fields. | Formatter PASS; typography test PASS (3/3, exit 0). | Font rendering is configured in source but not visually verified here. |
| VY-UI-02 | P2 | Existing local UI inventory is large (225 Dart files / 26 feature domains); not every custom widget has been inspected at runtime. | Central theme and representative discover/call paths inspected only. | NOT VERIFIED. | Hardcoded styles, keyboard overlap, or contrast defects may remain. |

## Constraints and next verification

No icon size or touch target was reduced. System text scaling is not globally disabled in the inspected theme. The typography widget test passes at 320×640 and 1080×2400 with 1.6 text scaling and Hindi/English sample text; the Discover widget suite also passes its seven cases. A complete acceptance pass still needs actual light/dark screenshots, screen-reader checks, and per-screen overflow logs on supported devices. The report does not claim those checks passed.

## Discover visual polish update (2026-12-11)

- Replaced hard-coded Discover header, profile-action, event, community, and feature-card colors with the existing adaptive VYOM color tokens where appropriate.
- Improved dark-theme surface treatment and card loading-state definition without changing section order, component dimensions, spacing, copy, text sizes, routes, or available actions.
- Discover widget regression tests passed (9/9), and targeted Flutter analysis reported no issues.
- Physical-device screenshots, screen-reader checks, and manual light/dark visual review remain unverified.
