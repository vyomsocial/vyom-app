---
name: Velvet & Rose
colors:
  surface: '#151316'
  surface-dim: '#151316'
  surface-bright: '#3b383c'
  surface-container-lowest: '#100d11'
  surface-container-low: '#1d1b1e'
  surface-container: '#211f22'
  surface-container-high: '#2c292c'
  surface-container-highest: '#373437'
  on-surface: '#e7e1e5'
  on-surface-variant: '#e2bec0'
  inverse-surface: '#e7e1e5'
  inverse-on-surface: '#322f33'
  outline: '#a9898b'
  outline-variant: '#5a4042'
  surface-tint: '#ffb2b9'
  primary: '#ffb2b9'
  on-primary: '#67001e'
  primary-container: '#ff5070'
  on-primary-container: '#5b0019'
  inverse-primary: '#b91641'
  secondary: '#ffb2be'
  on-secondary: '#660025'
  secondary-container: '#871b3a'
  on-secondary-container: '#ff97a9'
  tertiary: '#ffb2bf'
  on-tertiary: '#551d2b'
  tertiary-container: '#c77b89'
  on-tertiary-container: '#4c1724'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#ffdadc'
  primary-fixed-dim: '#ffb2b9'
  on-primary-fixed: '#40000f'
  on-primary-fixed-variant: '#91002e'
  secondary-fixed: '#ffd9de'
  secondary-fixed-dim: '#ffb2be'
  on-secondary-fixed: '#400014'
  on-secondary-fixed-variant: '#871b3a'
  tertiary-fixed: '#ffd9de'
  tertiary-fixed-dim: '#ffb2bf'
  on-tertiary-fixed: '#3a0817'
  on-tertiary-fixed-variant: '#713341'
  background: '#151316'
  on-background: '#e7e1e5'
  surface-variant: '#373437'
typography:
  display-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 48px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '500'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 10px
    fontWeight: '600'
    lineHeight: 14px
    letterSpacing: 0.04em
rounded:
  sm: 0.5rem
  DEFAULT: 1rem
  md: 1.5rem
  lg: 2rem
  xl: 3rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1.25rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2.5rem
---

## Brand & Style

This design system is built for an exclusive, high-end dating experience that feels intimate, magnetic, and effortlessly sophisticated. The target audience values aesthetics, curated connections, and emotional resonance. The UI evokes a sense of modern romance, mystery, and understated luxury through a dark-first canvas, deep burgundy undertones, and striking crimson accents.

The design style leans toward a polished, modern aesthetic with elements of glassmorphism—utilizing translucent layers, subtle background blurs, and glowing rose highlights to create depth and emotional warmth.

## Colors

The palette anchors on deep, immersive blacks and rich velvety darks, contrasted by vibrant crimson and soft rose. Gold highlights add a touch of exclusivity, while carefully balanced neutral text colors ensure pristine legibility without breaking the moody, intimate atmosphere.

- **Canvas (Primary Background):** `#0B090C`
- **Secondary Background:** `#151116`
- **Surface Elevation:** `#201820`
- **Primary Accent:** `#F04465` (Crimson / Rose)
- **Secondary Accent:** `#FF7894`
- **Deep Burgundy:** `#481321`
- **Gold Highlight:** `#D9B879`
- **Text Primary:** `#FFFFFF`
- **Text Secondary:** `#B9ADB5`
- **Text Muted:** `#817781`

## Typography

The typographic scale uses **Plus Jakarta Sans** exclusively to maintain a soft, approachable, yet premium tone. Generous tracking on small labels and tight letter-spacing on large display headers create a sophisticated editorial rhythm. Ensure text contrast remains high against dark surfaces, reserving pure white (`#FFFFFF`) for primary headings and key metrics.

## Layout & Spacing

This design system uses an edge-to-edge fluid grid tailored for immersive mobile-first and responsive web experiences. Content is allowed to bleed to the edges of the viewport where appropriate—particularly in media-heavy profile views—while interactive elements adhere to safe margins and comfortable touch targets (minimum 48px).

Spacing adheres to an 8px base rhythm, modulated through a scalable token set that guarantees consistent breathing room in dense profile cards and expansive discovery feeds.

## Elevation & Depth

Depth is achieved through ambient, tinted shadows and glowing highlights rather than stark black drops. By combining dark surfaces (`#201820`) with low-opacity crimson (`#F04465`) and gold (`#D9B879`) backlighting, elements appear to float off the `#0B090C` canvas. Frosted glass surfaces with subtle backdrop blurs are utilized for navigation bars, floating action pills, and modal overlays to maintain context while establishing clear hierarchical planes.

## Shapes

The shape language relies heavily on pill-shaped and soft rounded geometries (Level 3 roundedness). This creates a welcoming, tactile, and sensual feel that avoids sharp, aggressive angles. Interactive elements like primary action buttons, profile tags, and avatar frames use generous radii (`1rem` to full pill shape) to invite touch and soften the high-contrast dark interface.

## Components

### Buttons
- **Primary:** Pill-shaped (`rounded-full`), featuring a vibrant crimson-to-rose gradient (`#F04465` to `#FF7894`), accompanied by a soft, diffused glow on hover. Text is pure white, medium weight.
- **Secondary:** Semi-transparent dark surface (`#201820`) with a subtle border and gold or secondary accent text.
- **Icon Actions (Like/Pass):** Circular containers with high-blur backdrops, glowing shadows, and high-contrast iconography.

### Input Fields
- **Text Inputs:** Soft rounded containers (`0.75rem` radius) using the secondary background (`#151116`) with a low-contrast border. Focus states transition smoothly to a crimson outline with an ambient rose glow.

### Cards
- **Profile Cards:** Edge-to-edge media containers featuring bottom-heavy gradient overlays for text legibility. Rounded corners (`1rem` to `1.5rem`) isolate the profile within the canvas. Subtle gold or burgundy borders accent VIP or verified profiles.

### Chips & Tags
- Pill-shaped badges utilizing deep burgundy (`#481321`) or translucent surface fills, paired with soft rose or gold text, ideal for interests, prompts, and compatibility scores.

### Additional Components
- **Moment Stories:** Circular avatar rings featuring the gold highlight gradient to denote active status or unviewed stories.
- **Compatibility Meters:** Minimalist radial or linear progress bars shifting smoothly from deep burgundy to glowing crimson.