---
name: Velvet & Rose Light
colors:
  surface: '#fff7fa'
  surface-dim: '#e0d8db'
  surface-bright: '#fff7fa'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#faf2f4'
  surface-container: '#f4ecee'
  surface-container-high: '#eee6e9'
  surface-container-highest: '#e8e0e3'
  on-surface: '#1e1b1d'
  on-surface-variant: '#5b4042'
  inverse-surface: '#332f31'
  inverse-on-surface: '#f7eff1'
  outline: '#8f6f71'
  outline-variant: '#e3bdbf'
  surface-tint: '#bd053d'
  primary: '#b9003b'
  on-primary: '#ffffff'
  primary-container: '#dd2a51'
  on-primary-container: '#fffbff'
  inverse-primary: '#ffb2b8'
  secondary: '#b91641'
  on-secondary: '#ffffff'
  secondary-container: '#ff5070'
  on-secondary-container: '#5b0019'
  tertiary: '#67585c'
  on-tertiary: '#ffffff'
  tertiary-container: '#807075'
  on-tertiary-container: '#fffbff'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#ffdadb'
  primary-fixed-dim: '#ffb2b8'
  on-primary-fixed: '#40000e'
  on-primary-fixed-variant: '#91002c'
  secondary-fixed: '#ffdadc'
  secondary-fixed-dim: '#ffb2b9'
  on-secondary-fixed: '#40000f'
  on-secondary-fixed-variant: '#91002e'
  tertiary-fixed: '#f2dde2'
  tertiary-fixed-dim: '#d5c2c6'
  on-tertiary-fixed: '#23191c'
  on-tertiary-fixed-variant: '#514347'
  background: '#fff7fa'
  on-background: '#1e1b1d'
  surface-variant: '#e8e0e3'
typography:
  display-hero:
    fontFamily: Plus Jakarta Sans
    fontSize: 48px
    fontWeight: '800'
    lineHeight: 56px
    letterSpacing: -0.03em
  display-hero-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 36px
    fontWeight: '800'
    lineHeight: 44px
    letterSpacing: -0.025em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
    letterSpacing: -0.02em
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 26px
    fontWeight: '700'
    lineHeight: 34px
    letterSpacing: -0.015em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '700'
    lineHeight: 30px
    letterSpacing: -0.01em
  title-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: -0.005em
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 26px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 22px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 18px
  label-caps:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '700'
    lineHeight: 16px
    letterSpacing: 0.08em
  label-interactive:
    fontFamily: Plus Jakarta Sans
    fontSize: 15px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
rounded:
  sm: 0.5rem
  DEFAULT: 1rem
  md: 1.5rem
  lg: 2rem
  xl: 3rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-desktop: 1.5rem
  margin: 1rem
  margin-tablet: 2rem
  margin-desktop: 3rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2.5rem
---

## Brand & Style

This design system delivers an editorial, haute-couture sensory experience tailored for modern, high-intent romance. It merges the intimacy of tactile romance with the razor-sharp execution of a luxury fashion publication. Moving far beyond generic casual dating aesthetics, the atmosphere balances quiet architectural precision with unapologetic romantic boldness.

The interface evokes confidence, exclusivity, and electric allure. It treats user profiles and conversational moments like editorial spreads rather than rapid utility cards. Clean, expansive negative space paired with warm porcelain foundations ensures that vibrant romantic crimson accents command instant attention while sustaining visual poise.

## Colors

The palette is engineered around high tonal contrast and warm tactile balance:

- **Primary Canvas & Surfaces**: Clean porcelain and alabaster tones create a radiant, organic foundation. Base canvas relies on `#FAFAFA`, with surface elevation shifting between pristine `#FFFFFF`, soft cream `#F5F3F4`, and recessed container fill `#EDE8EA`.
- **Text & Editorial Elements**: Grounded deep velvet noir (`#1C191B`) offers rich, ink-like contrast for headlines. Secondary body text utilizes deep espresso-charcoal (`#2D272A`), with subdued metadata and placeholder content held by muted taupe-gray (`#5A5255`).
- **Signature Accents**: Romantic rose and deep crimson (`#E83358` and active shade `#D92348`) anchor affirmative user actions, matches, and heart indicators. Lively strawberry crimson (`#F04465`) powers high-energy micro-interactions.
- **Tonal Tints**: Pale blush tones (`#FFEAEF`, `#FCE3E8`) back active badges, unread chat ribbons, and subtle pill fills without overwhelming the viewer.
- **Structural Lines**: Subtle warm borders (`#EBE5E8` and focused edge `#E2DCDE`) softly define surfaces while avoiding rigid separation lines.

## Typography

The type system relies exclusively on Plus Jakarta Sans, utilizing its humanist curves and geometric construction to deliver modern editorial weight.

- **Headlines & Display**: Large hero and display headers use tighter negative tracking (`-0.02em` to `-0.03em`) and heavy weights (`700`, `800`) to evoke fashion cover titles.
- **Editorial Bios & Stories**: Body text is set with generous line heights (`lineHeight: 26px` on `16px` base) to give bio prompts, personal manifestos, and prompts an effortless reading cadence.
- **Metadata & Sub-headers**: Set in `label-caps` with intentional wide tracking (`0.08em`) in uppercase to structure profile sections, compatibility badges, and prompt tags.

## Layout & Spacing

A disciplined 4pt/8pt rhythm guides all vertical flows and component internal paddings. 

- **Grid Architecture**: Mobile viewports utilize an edge-conscious 4-column layout with a standard `1rem` margin and `1rem` gutters. Tablet devices scale to 8 columns with `2rem` margins, while desktop screens expand to a centered 12-column structure (max container width: 1200px) with `3rem` margins.
- **Content Density**: Cards and personal profile modules preserve breathing room around images and typography. Margins contract slightly on mobile swipe viewports to maximize photographic impact, with UI overlays inset strictly by `space-md` or `space-lg`.

## Elevation & Depth

To sustain an ethereal, clean light aesthetic, elevation bypasses heavy multi-step drop shadows in favor of subtle layered surfaces and blush-tinted ambient glows:

- **Surface Layering**: The primary foundation is `#FAFAFA`. Cards rest on `#FFFFFF` with a hairline border (`1px solid #EBE5E8`).
- **Floating Controls**: High-tier floating actions (swipe reject/like triggers, audio voice note pills) use an ambient rose-tinted shadow: `0 12px 32px -4px rgba(232, 51, 88, 0.12), 0 4px 12px -2px rgba(28, 25, 27, 0.04)`.
- **Modals & Overlays**: Bottom sheets and profile inspection panels rely on a frosted glass treatment: `backdrop-filter: blur(20px)` over `rgba(255, 255, 255, 0.88)` bounded by a `#E2DCDE` outline.

## Shapes

The interface embraces a signature `ROUND_FULL` pill geometry (`roundedness: 3`), establishing a smooth, tactile, organic feel throughout all touchpoints:

- **Interactive Elements**: Buttons, chips, category tags, badges, and text input fields strictly feature complete pill geometry (`border-radius: 9999px`).
- **Cards & Structural Viewports**: Main profile decks, discovery viewports, and modal sheets apply `rounded-xl` (`3rem`) on top contours, creating a sculptural, inviting frame for portrait imagery.

## Components

- **Buttons**:
  - *Primary Call-to-Action*: Fully pill-shaped, coated in `#E83358` with crisp white text (`#FFFFFF`), scaling down slightly on press with an ambient crimson shadow.
  - *Secondary / Ghost*: Pill-shaped container filled with `#FFEAEF`, text in `#D92348`, borderless for relaxed interactive hierarchy.
  - *Minimal Outline*: `#FFFFFF` surface with `1.5px solid #EBE5E8` and deep velvet text (`#1C191B`).

- **Chips & Tag Badges**:
  - Interest, lifestyle, and horoscope pills use `#F5F3F4` background with `#2D272A` typography.
  - Selected or matched interest tags shift to `#FFEAEF` background, `#E83358` border, and `#D92348` text.

- **Inputs & Prompts**:
  - Chat and discovery filter inputs utilize `#FFFFFF` with a `1.5px solid #EBE5E8` contour, moving to a vibrant `#E83358` glow outline upon focus.
  - Placeholder text rests in warm muted taupe (`#5A5255`).

- **Cards & Discovery Deck**:
  - Profile photo cards feature continuous `3rem` corner radii, wrapped in hairline `#EBE5E8` borders.
  - Gradient scrims beneath profile titles use a velvet-noir fade: `linear-gradient(180deg, rgba(28, 25, 27, 0) 40%, rgba(28, 25, 27, 0.75) 100%)`.

- **Selection Controls (Radios & Checkboxes)**:
  - Checkboxes and radios maintain circular geometries. In active states, they fill with `#E83358` containing a white glyph; inactive states feature a soft `#EDE8EA` fill with `#E2DCDE` rim.

- **Signature Discovery Actions**:
  - The circular action cluster (Rewind, Pass, Super Crush, Like) employs varied scale pills/circles: Pass features a neutral cream base with `#5A5255` icon, while Like & Super Crush feature `#FFEAEF` and `#E83358` vibrant accents.