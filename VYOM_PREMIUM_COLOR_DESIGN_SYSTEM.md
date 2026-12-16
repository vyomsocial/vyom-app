# VYOM Premium Color Design System

## 1. Design Philosophy
VYOM's color system is built for a **Premium Minimal Social Media Experience**:
- **Content-first**: Photography, video, profiles, and conversations remain visually dominant on neutral, low-glare surfaces.
- **Restrained brand accent**: Preserves VYOM's signature Royal Deep Violet (`#40106C`) in Light Mode and adapts to a high-contrast soft lavender (`#B99AD8`) in Dark Mode.
- **No decorative clutter**: Eliminates neon glows, excessive gradients, and competing rose/pink backgrounds in favor of clean borders, subtle elevation, and clear typography hierarchy.

## 2. Centralized Design Tokens (`VyomColorTokens` & `AppColors`)
Implemented in [app_colors.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/theme/app_colors.dart) as a `ThemeExtension<VyomColorTokens>` with `BuildContext` access via `context.vyomColors`.

### Light Theme Tokens
| Category | Token | Hex | Usage |
| :--- | :--- | :--- | :--- |
| Brand | `primary` | `#40106C` | Primary CTAs, active tabs, brand accents |
| Brand | `primaryHover` | `#512184` | Hover / focus state |
| Brand | `primaryPressed` | `#321052` | Pressed / active state |
| Brand | `primarySoft` | `#F0EAF6` | Soft tinted pills, subtle icon badges, selected chips |
| Brand | `secondaryAccent` | `#785795` | Secondary accents (WCAG AA adjusted from `#8B6AA8`) |
| Background | `background` | `#F8F6FA` | Main scaffold canvas |
| Background | `surface` | `#FFFFFF` | Cards, app bars, bottom navigation, dialogs |
| Background | `surfaceSecondary` | `#F2EFF5` | Input fills, secondary containers, hero cards |
| Background | `surfaceElevated` | `#FFFFFF` | Modals, bottom sheets, elevated menus |
| Text | `textPrimary` | `#211A28` | Primary headings, body copy, primary icons |
| Text | `textSecondary` | `#706879` | Subtitles, metadata, timestamps, inactive icons |
| Text | `textTertiary` | `#96909D` | Disabled labels, non-essential decorative hints |
| Text | `textOnPrimary` | `#FFFFFF` | Text & icons on `primary` / semantic fills |
| Borders | `border` | `#E8E2ED` | Card borders, input outlines, chip borders |
| Borders | `borderSubtle` | `#F0ECF2` | Subtle container outlines |
| Borders | `divider` | `#EAE5EE` | Section dividers, list separators |
| States | `success` | `#1D7753` | Verified / success states (WCAG AA adjusted) |
| States | `warning` | `#965F10` | Super-like / caution / VIP highlights (WCAG AA adjusted) |
| States | `error` | `#B83B4A` | Destructive actions, error states, unread badges (WCAG AA adjusted) |
| States | `info` | `#3C689D` | Informational badges (WCAG AA adjusted) |

### Dark Theme Tokens
| Category | Token | Hex | Usage |
| :--- | :--- | :--- | :--- |
| Background | `background` | `#100D14` | Main scaffold canvas |
| Background | `surface` | `#19151F` | Cards, app bars, bottom navigation |
| Background | `surfaceSecondary` | `#211A2A` | Input fills, secondary containers, hero cards |
| Background | `surfaceElevated` | `#292232` | Modals, bottom sheets, elevated menus |
| Brand | `primary` | `#B99AD8` | Primary CTAs, active tabs, brand accents |
| Brand | `primaryHover` | `#C9AFE3` | Hover / focus state |
| Brand | `primaryPressed` | `#A784CA` | Pressed / active state |
| Brand | `primarySoft` | `#30233C` | Soft tinted pills, subtle icon badges |
| Brand | `secondaryAccent` | `#C3A8D8` | Secondary accents |
| Text | `textPrimary` | `#F5F1F8` | Primary headings, body copy, primary icons |
| Text | `textSecondary` | `#B7AEBF` | Subtitles, metadata, timestamps, inactive icons |
| Text | `textTertiary` | `#9A90A4` | Disabled labels, subtle hints (WCAG AA adjusted from `#8E8498`) |
| Text | `textOnPrimary` | `#1B1421` | High-contrast text & icons on `primary` |
| Borders | `border` | `#352D3D` | Card borders, input outlines |
| Borders | `borderSubtle` | `#292330` | Subtle container outlines |
| Borders | `divider` | `#302938` | Section dividers, list separators |
| States | `success` | `#64B88C` | Verified / success states |
| States | `warning` | `#E2B35D` | Super-like / caution / VIP highlights |
| States | `error` | `#E17D87` | Destructive actions, error states, unread badges |
| States | `info` | `#82A9D8` | Informational badges |

## 3. Intentional Hardcoded-Color Exceptions
The following color usages in `lib/` are intentional and preserved:
1. **Media & Photography Scrims**: `AppColors.cardScrimGradient` (`#100D14` alpha stops), `Colors.black.withValues(...)`, and `Colors.white` text/icons placed directly over user photography or video thumbnails (e.g. `DiscoverHeader` / `CustomAppBar(isTransparent: true)`, `VibeScreen` full-screen video overlay, `FeaturedProfileCard` portrait match-percentage pill).
2. **Cosmic Splash & Decorative Canvas Painters**: `lib/features/auth/widgets/cosmic_splash/` (`cosmic_particle.dart`, `earth_horizon_painter.dart`, `star_field_painter.dart`, `orbit_logo_painter.dart`) which render the dark cosmic brand splash artwork.
3. **Metallic Gold VIP/Official Verification Badge**: `VyomOfficialTheme` in [vyom_verification_badge.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/widgets/brand/vyom_verification_badge.dart) (`#FFE066`, `#D4AF37`, `#996515`) and Gold-tier profile card borders.
4. **Camera & Biometric Verification Overlays**: `selfie_verification_screen.dart` and `video_verification_screen.dart` camera preview framing overlays.
