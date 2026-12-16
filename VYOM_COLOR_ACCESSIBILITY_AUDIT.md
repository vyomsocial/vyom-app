# VYOM Color Accessibility Audit (WCAG 2.1 AA)

## 1. Methodology
Every foreground/background token pair in both Light and Dark themes was evaluated using the WCAG 2.1 relative luminance formula:
- Normal text target: **>= 4.5:1**
- Large text / UI components target: **>= 3.0:1**

## 2. Token Adjustments Made for WCAG 2.1 AA Compliance
Initial token verification identified five Light-theme tokens and one Dark-theme token that fell below 4.5:1 on one or more surfaces. These were refined while preserving the exact purple-neutral hue family:

| Theme | Token | Initial Hex | Initial Min Ratio | Adjusted Hex | Verified Ratios (All Surfaces) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Light | `secondaryAccent` | `#8B6AA8` | 3.77:1 (on `primarySoft`) | `#785795` | 5.44:1 (`background`), 5.84:1 (`surface`), 5.13:1 (`surfaceSecondary`), 4.95:1 (`primarySoft`) |
| Light | `success` | `#23845D` | 3.93:1 (on `primarySoft`) | `#1D7753` | >= 4.50:1 across `background`, `surface`, `surfaceSecondary`, `primarySoft` |
| Light | `warning` | `#B7791F` | 3.09:1 (on `primarySoft`) | `#965F10` | 4.96:1 (`background`), 5.33:1 (`surface`), 4.68:1 (`surfaceSecondary`), 4.52:1 (`primarySoft`) |
| Light | `error` | `#C04452` | 4.25:1 (on `primarySoft`) | `#B83B4A` | 5.20:1 (`background`), 5.58:1 (`surface`), 4.90:1 (`surfaceSecondary`), 4.73:1 (`primarySoft`) |
| Light | `info` | `#426FA5` | 4.40:1 (on `primarySoft`) | `#3C689D` | 5.34:1 (`background`), 5.74:1 (`surface`), 5.04:1 (`surfaceSecondary`), 4.87:1 (`primarySoft`) |
| Dark | `textTertiary` | `#8E8498` | 4.12:1 (on `primarySoft`) | `#9A90A4` | 6.33:1 (`background`), 5.91:1 (`surface`), 5.54:1 (`surfaceSecondary`), 5.04:1 (`surfaceElevated`), 4.82:1 (`primarySoft`) |

*Note on Light `textTertiary` (`#96909D`)*: Retained at `#96909D` (2.89–3.10:1) strictly for disabled controls and non-essential decorative states; all readable captions, metadata, and input hints use `textSecondary` (`#706879`, 4.51–5.32:1).

## 3. Core Contrast Matrix (Verified)

### Light Theme
- `textPrimary` (`#211A28`) on `background` (`#F8F6FA`): **15.73:1** (AAA)
- `textPrimary` (`#211A28`) on `surface` (`#FFFFFF`): **16.89:1** (AAA)
- `textSecondary` (`#706879`) on `background` (`#F8F6FA`): **4.96:1** (AA)
- `textSecondary` (`#706879`) on `surface` (`#FFFFFF`): **5.32:1** (AA)
- `textSecondary` (`#706879`) on `surfaceSecondary` (`#F2EFF5`): **4.67:1** (AA)
- `primary` (`#40106C`) on `surface` (`#FFFFFF`): **13.92:1** (AAA)
- `textOnPrimary` (`#FFFFFF`) on `primary` (`#40106C`): **13.92:1** (AAA)

### Dark Theme
- `textPrimary` (`#F5F1F8`) on `background` (`#100D14`): **17.27:1** (AAA)
- `textPrimary` (`#F5F1F8`) on `surface` (`#19151F`): **16.11:1** (AAA)
- `textSecondary` (`#B7AEBF`) on `surface` (`#19151F`): **8.40:1** (AAA)
- `primary` (`#B99AD8`) on `background` (`#100D14`): **7.96:1** (AAA)
- `primary` (`#B99AD8`) on `surface` (`#19151F`): **7.43:1** (AAA)
- `textOnPrimary` (`#1B1421`) on `primary` (`#B99AD8`): **7.42:1** (AAA)

## 4. Dark Mode Purple Contrast Safeguard
Dark mode never uses `#40106C` on dark backgrounds (`#100D14` / `#19151F`) for text, icons, or primary controls. All primary interactive controls in Dark Mode use `#B99AD8` with `#1B1421` foreground (`7.42:1`).
