# VYOM — Design Consistency & Token Adherence Report

**Product:** VYOM — AI-Powered Dating & Compatibility App  
**Design System:** Velvet & Rose Aesthetics (Light Theme Primary)  
**Standard Token References:** `DESIGN_LIGHT.md` & `DESIGN_DARK.md`

---

## 1. Palette Consistency Audit

All newly introduced screens strictly conform to the primary tokens defined in `AppColors`:

| Token | Hex Value | Usage Across Expansion |
|---|---|---|
| `primary` | `#B9003B` (Crimson Rose) | Primary CTA buttons, brand badges, active tab indicator, active score highlights |
| `primaryContainer` | `#FFD9DF` (Rose Tint) | Selected chip containers, accent backgrounds, soft score rings |
| `primaryFixed` | `#FFD9DF` | Hero icon circle backgrounds |
| `secondary` | `#9B3F56` (Deep Berry) | Secondary badges, subtitle accents, inactive quiz cards |
| `background` | `#FFF7FA` (Warm Off-White) | Universal scaffold background color for high-end editorial calm |
| `surface` | `#FFFFFF` (Pure White) | Card containers, bottom sheets, elevated dialogs |
| `surfaceVariant` | `#F4DDE2` (Muted Rose Surface) | Trait track backgrounds, search fields, input outlines |
| `outline` | `#847376` (Warm Gray) | Dividers, subtle borders, inactive story rings |
| `outlineVariant` | `#D6C2C6` (Light Rose Outline) | Card borders, secondary chip outlines |
| `onSurface` | `#22191B` (Deep Espresso Charcoal) | Primary headlines, title text, prominent labels |
| `onSurfaceVariant` | `#524346` (Muted Warm Charcoal) | Secondary body copy, timestamps, captions |

---

## 2. Typography Consistency

All screens exclusively leverage the typography scales in `AppTextStyles` utilizing **Plus Jakarta Sans**:

- **Display & Headlines:**
  - `headlineLg`: 28sp / Bold (e.g. Archetype Result, Speed Dating Title)
  - `headlineSm`: 22sp / Semi-Bold (e.g. Match Profile Name, Section Headers)
  - `titleLg` / `titleSm`: 18sp & 16sp / Medium to Semi-Bold (e.g. Card Titles, Dialog Headers)
- **Body & Captions:**
  - `bodyLg` / `bodySm`: 15sp & 13sp / Regular (e.g. Bios, Question Prompts, AI Advice)
  - `labelCaps`: 11sp / Bold / LetterSpacing 1.2 (e.g. "QUAD-HARMONY MODE", "AI SYNTHESIS")
  - `labelSm`: 12sp / Regular & Medium (e.g. Tags, Sub-labels)

---

## 3. Component Architecture & Reusability

1. **`VyomCard`:**
   - Standardized 16px border radius, subtle border (`AppColors.outlineVariant.withValues(alpha: 0.3)`), and soft drop shadow.
2. **`CompatibilityScoreRing`:**
   - Unified circular gradient sweep with internal percentage label, avoiding fragmented ad-hoc gauge widgets.
3. **`TraitProgressBar`:**
   - Smooth pill progress indicator with dynamic polarity labels (low vs. high trait anchors).
4. **`ChemistryRadarChart`:**
   - Canvas-painted synastry radar preserving 6-sided geometry with translucent rose fill and golden axis points.
5. **State Feedback Standard:**
   - All interactive forms include loading indicators (`CircularProgressIndicator(color: AppColors.primary)`), `EmptyStateView`, and `ErrorStateView` with retry callbacks.
