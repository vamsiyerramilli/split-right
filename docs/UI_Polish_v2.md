# UI Polish — V2 Design Overhaul
### Finalized: 2026-05-12

This document is the definitive design specification for the V2 visual and interaction overhaul of SplitRight. It covers colour system, typography, design language, navigation, animations, gestures, components, and every screen. V1 remains the reference only for dimensions not explicitly updated here; where V2 and V1 conflict, V2 wins.

---

## 1. Colour System

### 1.1 Light Mode Tokens

| Token | Hex | Usage |
|---|---|---|
| `surface` | `#F9F2D0` | App background — slightly deeper cream than V1's `#FEFBF0` |
| `surfaceElevated` | `#FDFAF0` | Cards, input fields, glass fill base |
| `primary` | `#61428A` | Brand purple — CTA buttons, active states, icon borders |
| `onPrimary` | `#F9F2D0` | Text / icons sitting on `primary` surfaces |
| `highlights` | `#DFD9E8` | Chip backgrounds, icon container fills, inactive backgrounds |
| `border` | `#DFD9E8` | Dividers, icon rings, chip outlines, input borders |
| `generalText` | `#383E40` | Default body text |
| `textOnDark` | `#F9F2D0` | Text on `primary`-coloured surfaces |
| `positive` | `#5A9E5D` | Owed-to-you amounts, settled status |
| `positiveLight` | `#E8F5E9` | Positive tint backgrounds |
| `negative` | `#D45248` | You-owe amounts, overdue indicators |
| `negativeLight` | `#FCECEB` | Negative tint backgrounds |
| `overdueAmber` | `#C88A2A` | 7–29 day overdue label |
| `skeletonBase` | `#E0DAF0` | Skeleton loading base |
| `skeletonHighlight` | `#F9F2D0` | Skeleton shimmer highlight |
| `glass` | `rgba(253,250,240,0.85)` | Liquid Glass panel fill |
| `glassBorder` | `rgba(97,66,138,0.18)` | Liquid Glass panel border ring |

### 1.2 Dark Mode Tokens

| Token | Hex | Usage |
|---|---|---|
| `darkSurface` | `#1E1529` | App background — deep brand purple |
| `darkSurfaceElevated` | `#2A1F3D` | Cards, input fields, glass fill base |
| `darkPrimary` | `#9B6FD6` | Lighter vibrant purple for dark surface contrast |
| `darkAccent` | `#F5C842` | Yellow accent — replaces purple in chips, selected states, FAB ring only |
| `darkHighlights` | `#3A2C54` | Chip backgrounds, icon container fills |
| `darkBorder` | `#4A3868` | Dividers, icon rings, outlines |
| `darkGeneralText` | `#EDE6F8` | Default body text |
| `darkPositive` | `#4ADE80` | Neon green — owed-to-you amounts |
| `darkNegative` | `#F87171` | Neon coral — you-owe amounts |
| `darkOverdueAmber` | `#FBB040` | 7–29 day overdue label |
| `darkSkeletonBase` | `#2E2248` | Skeleton loading base |
| `darkSkeletonHighlight` | `#3D3010` | Skeleton shimmer — warm yellow glow |
| `darkGlass` | `rgba(30,21,41,0.85)` | Liquid Glass panel fill |
| `darkGlassBorder` | `rgba(155,111,214,0.25)` | Liquid Glass panel border ring |

### 1.3 AppColors Class (full replacement)

```dart
class AppColors {
  // ── Light ──
  static const surface          = Color(0xFFF9F2D0);
  static const surfaceElevated  = Color(0xFFFDFAF0);
  static const primary          = Color(0xFF61428A);
  static const onPrimary        = Color(0xFFF9F2D0);
  static const highlights       = Color(0xFFDFD9E8);
  static const border           = Color(0xFFDFD9E8);
  static const generalText      = Color(0xFF383E40);
  static const textOnDark       = Color(0xFFF9F2D0);
  static const positive         = Color(0xFF5A9E5D);
  static const positiveLight    = Color(0xFFE8F5E9);
  static const negative         = Color(0xFFD45248);
  static const negativeLight    = Color(0xFFFCECEB);
  static const overdueAmber     = Color(0xFFC88A2A);
  static const skeletonBase     = Color(0xFFE0DAF0);
  static const skeletonHighlight = Color(0xFFF9F2D0);

  // ── Dark ──
  static const darkSurface          = Color(0xFF1E1529);
  static const darkSurfaceElevated  = Color(0xFF2A1F3D);
  static const darkPrimary          = Color(0xFF9B6FD6);
  static const darkAccent           = Color(0xFFF5C842);
  static const darkHighlights       = Color(0xFF3A2C54);
  static const darkBorder           = Color(0xFF4A3868);
  static const darkGeneralText      = Color(0xFFEDE6F8);
  static const darkPositive         = Color(0xFF4ADE80);
  static const darkNegative         = Color(0xFFF87171);
  static const darkOverdueAmber     = Color(0xFFFBB040);
  static const darkSkeletonBase     = Color(0xFF2E2248);
  static const darkSkeletonHighlight = Color(0xFF3D3010);

  // ── Tag palette (8 colours, hashed by tag name) ──
  static const tagPalette = [
    Color(0xFF61428A), // Deep purple
    Color(0xFF2E8B7A), // Warm teal
    Color(0xFFC88A2A), // Amber
    Color(0xFFC94F6D), // Rose
    Color(0xFF3B7DD8), // Sky blue
    Color(0xFF5A9E5D), // Sage green
    Color(0xFFC4603A), // Terracotta
    Color(0xFF546E8A), // Slate
  ];

  // ── Avatar pastel palette (12 colours, hashed by person name) ──
  static const avatarPalette = [
    Color(0xFFB39DDB), // Lavender
    Color(0xFF80CBC4), // Soft teal
    Color(0xFFFFCC80), // Peach
    Color(0xFFF48FB1), // Blush
    Color(0xFF90CAF9), // Sky
    Color(0xFFA5D6A7), // Mint
    Color(0xFFFFAB91), // Coral
    Color(0xFFB0BEC5), // Silver
    Color(0xFFCE93D8), // Lilac
    Color(0xFF80DEEA), // Cyan
    Color(0xFFEF9A9A), // Rose
    Color(0xFFC5E1A5), // Lime
  ];
}
```

### 1.4 Note on Background Value
`#F9F2D0` is only 6–8 lightness points richer than the previous `#FEFBF0`. Validate side-by-side on a physical device before shipping; if it reads as "yellow" rather than "cream", back off to `#FBF5DA`.

---

## 2. Background

### 2.1 Flat Surface Colour
The app background is a flat, solid colour — no gradient.

**Light mode:** `AppColors.surface` = `#F9F2D0` (warm cream). Applied as `scaffoldBackgroundColor` and `NavigationBar` background.

**Dark mode:** `AppColors.darkSurface` = `#1E1529` (deep brand purple). Applied as `scaffoldBackgroundColor` and `NavigationBar` background.

The decision to use flat colour (vs. a radial gradient) was made during implementation review — subtle gradients can look noisy on physical devices and don't add enough value to justify the complexity. The cream and deep-purple tones are already warm and distinctive on their own.

---

## 3. Typography

System font stack: SF Pro (iOS), Roboto (Android). No custom font import.

| Role | Size | Weight | Line height | Usage |
|---|---|---|---|---|
| Hero Input | 36pt | Bold (700) | 1.1 | Add Expense amount input (focused entry) |
| Display | 28pt | Bold (700) | 1.2 | Balance card amount on Person/Tag Detail; "All settled up" totals |
| Title Large | 24pt | Bold (700) | 1.2 | Summary pill amounts |
| Section | 18pt | SemiBold (600) | 1.3 | Section headers (People, Tags, month dividers, "Shared expenses") |
| AppBar Title | 17pt | SemiBold (600) | 1.3 | All AppBar titles |
| Body Large | 17pt | SemiBold (600) | 1.4 | Tile primary text (person/tag names) **and** tile amounts — same size, colour differentiates |
| Body | 16pt | Regular (400) | 1.5 | Secondary list text, field values, descriptions |
| Caption | 14pt | Regular (400) | 1.4 | Dates, subtitles, overdue labels, "See all" |
| Label | 14pt | Medium (500) | 1.3 | Chip text, button text, tag chip text |
| Direction | 12pt | Regular (400) | 1.3 | "owes you" / "you owe" tile labels — uses `generalText` at 60% (no green/red) |
| Micro | 12pt | Regular (400) | 1.3 | Badge counts, helper text, section summaries, pill header labels |

**Key principles:**
- **Visual emphasis comes from colour, not size.** Tile names and tile amounts are the same 17pt SemiBold. The amount is differentiated by `positive`/`negative` colour only.
- **Direction labels are neutral.** "owes you" / "you owe" is `generalText` at 60% opacity — never green or red. Take the colour off the label, let the amount carry it.
- **iOS-native 17pt for body and AppBar titles** — feels native, less aggressive than 18pt+.

**Grid:** 8pt base grid for spacing (padding, margins, gaps). Text sizes are intentionally off-grid where iOS-native (17pt). 4pt allowed for micro-spacing between adjacent text lines.

**Horizontal content padding:** 16pt left and right throughout.

---

## 4. Design Language: Liquid Glass

### 4.1 Principles
Liquid Glass brings translucency and soft depth to the persistent shell and elevated surfaces. Content areas (list tiles, input fields) remain flat and opaque for legibility.

- **Translucent fills:** 8–10px blur, 85% opaque surface fill
- **Glass borders:** 1pt ring, `glassBorder` colour
- **No hard drop shadows:** replace with ambient glow (`BoxShadow` with large spread, zero offset, 0.08 opacity)
- **Corner radii:** 20pt for containers, 28pt for bottom sheets, 100pt for pill buttons
- **Consistent glass intensity:** same blur + opacity across all glass surfaces (shell, summary bar, FAB)

### 4.2 GlassContainer Widget

```dart
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final double borderRadius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: AppColors.glass,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: AppColors.glassBorder, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}
```

### 4.3 Glass Surface Map

| Surface | Glass? | Notes |
|---|---|---|
| AppBar | Yes (on scroll) | Transparent when unscrolled; glass blur activates when content scrolls beneath it |
| Bottom nav bar | Yes (always) | Translucent tab bar sitting above app content |
| FAB | Yes | Primary-tinted glass fill |
| Summary bar pills (3) | Yes | Floating glass pills above the scrolling list |
| Bottom sheets | Yes | Sheet surface; always glass |
| List tiles | No | Flat on background surface |
| Input fields | No | Opaque `surfaceElevated` for legibility |
| Modal dialogs | Yes | Glass `AlertDialog` |
| Section headers | No | Flat, same as background |

### 4.4 Cards vs Flat — The Rule

**List screens → flat tiles.** Anything in a scrolling list (person tiles, ledger entries, expense rows in Person Detail, contact rows) sits directly on the background surface with no card treatment. Separation is whitespace only.

**Detail screens → glass card for the primary summary block.** When a screen presents one primary object (an expense, a balance with one person, a settlement), the top summary block uses `GlassContainer`. Everything below it (split rows, history rows) is flat.

**Applying the rule to any new screen:** ask "Is this a list or a detail view?"
- List → flat tiles throughout
- Detail → one glass card at the top for the summary, flat rows below

This is the only place `GlassContainer` is used for content (as opposed to shell). Applying glass to individual list tiles is explicitly out of scope — it creates visual noise and multiple simultaneous `BackdropFilter` renders are expensive.

| Screen | Glass card? | Flat rows? |
|---|---|---|
| Home | No (summary bar pills are glass, but are shell elements) | Yes — person + tag tiles |
| Ledger | No | Yes — entry rows |
| Expense Detail | Yes — total card at top | Yes — split rows below |
| Person Detail | Yes — balance header | Yes — transaction history |
| Tag Detail | Yes — balance header | Yes — member + expense rows |
| Settlement | Yes — balance card | N/A (no list) |
| Add Expense | No | N/A (form, not a list) |

### 4.5 AppBar Specifics
- **Unscrolled:** fully transparent (background = app surface/gradient)
- **Scrolled:** glass blur activates
- `scrolledUnderElevation: 0` always — no elevation change, only blur
- `surfaceTintColor: Colors.transparent` always
- Logo placeholder: left of title, 28×28pt rounded rect (border-radius 6pt) with dashed `border` ring, "SR" initials in 10pt bold `primary`. Swap for `Image.asset` when logo is delivered.

### 4.6 Safe Areas & Device Matrix

#### Safe Area Handling

Use Flutter's `SafeArea` widget as the default throughout the app. Two exceptions:

1. **Account screen hero** — intentionally bleeds under the status bar for the full-bleed gradient effect. Handle status bar icon colour manually: `SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark)` on light hero, `.light` on dark mode.
2. **Screens with a standard `AppBar`** — Flutter's `AppBar` already handles the top safe area; no additional `SafeArea` wrapper needed on those screens.

The Liquid Glass bottom nav bar must extend its glass surface *behind* the home indicator while keeping tappable content above it:

```dart
NavigationBar(
  // The bar's glass background bleeds into the home indicator zone
  // but destinations are padded above it automatically by Flutter
)
// Wrap in a widget that absorbs the bottom padding if needed:
// padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewPadding.bottom)
```

#### Target Device Matrix

| Device | Tier | Key constraint |
|---|---|---|
| iPhone 17 Pro | Primary | Dynamic Island, latest screen size |
| iPhone 16 / 16 Pro | Primary | Dynamic Island |
| iPhone SE 3rd gen | Required | 667pt height, smallest supported, no notch |
| iPhone 14 | Regression | Notch (not Dynamic Island), large installed base |
| Android — Pixel 8 | Android primary | Punch-hole cutout, stock Android |
| Android — Samsung Galaxy S24 | Android secondary | Punch-hole, One UI, common aspect ratio |

Primary devices must pass every screen. SE and regression devices must pass with no layout overflow or clipped content. The SE is the binding constraint for minimum heights — if it fits on SE, it fits everywhere.

Automated test format and CI integration to be defined in a separate engineering discussion.

### 4.7 Keyboard Behaviour (Global Rule)

Applies to every screen with input fields. No per-screen exceptions unless noted.

- **`resizeToAvoidBottomInset: true`** on all `Scaffold`s — the body shrinks when the keyboard appears, content is pushed up naturally.
- **Primary action button always stays above the keyboard.** If the button is at the bottom of the screen (Save, Confirm, Send code, Add contact), it must be wrapped in a `SafeArea`-padded bottom bar that pins above the keyboard inset. It must never be obscured by the keyboard.
- **No manual scrolling required** to reach the Save button while the keyboard is open.
- **Tap outside to dismiss** — tapping on any non-interactive surface (background, section headers, list areas) dismisses the keyboard. Use `GestureDetector` wrapping the scaffold body with `onTap: () => FocusScope.of(context).unfocus()`.
- **Settlement screen special case:** the amount input is centred on screen and the Confirm button is at the bottom. When the keyboard appears, the Confirm button pins above it using the same sticky-bar pattern as Split Detail (§19.5).

### 4.8 Unsaved Changes — Global Rule

Any screen where the user has touched at least one field shows a discard confirmation before navigating back. "Touched" means the field value differs from its initial state (empty for new forms, pre-filled value for edit forms).

**Confirmation sheet (always the same):**
```
Title:    "Discard changes?"
Body:     "Your edits won't be saved."
Button 1: "Discard" — 18pt medium, negative (destructive)
Button 2: "Keep editing" — 18pt regular, generalText
```

**Applies to:**

| Screen | Trigger condition |
|---|---|
| Add Expense Step 1 | Any single field touched (amount, description, paid by, split with, tag, notes) |
| Edit Expense Step 1 | Any field changed from pre-filled value |
| Record Settlement | Amount field touched |
| Edit Profile | Display name changed from current value |
| Add Contact | Name or phone field touched |
| Edit tag name sheet | Tag name field changed |

**Does not apply to:**

| Screen | Reason |
|---|---|
| Split Detail (Step 2) | Back navigates to Step 1, split state is preserved in memory — nothing is lost. No confirmation. Returning to Step 2 restores the user's split configuration exactly as they left it. |
| Edit tag name sheet — if unchanged | Field matches original value — no confirmation, dismiss silently |

---

## 5. Navigation

### 5.1 Bottom Tab Bar — 3 Tabs

| Index | Label | Icon unselected | Icon selected |
|---|---|---|---|
| 0 | Home | `home_outlined` (rounded) | `home_rounded` |
| 1 | Ledger | `receipt_long_outlined` | `receipt_long_rounded` |
| 2 | Account | `person_outline` (rounded) | `person_rounded` |

**Notifications tab removed.** The in-app notifications screen was deferred to the V2 enhancements PRD. Push notifications still happen via OS-level delivery; preferences for them live at `/account/notifications` (§22.5).

**Icon style:** Rounded Material icons throughout. Switch from current Outlined set.

**Selection state:** Both selected and unselected icons are outlined (no fill toggle). Selected tab gets a `highlights` background pill (64pt wide, 32pt tall) centred behind the icon. Icon colour: `primary` when selected, `generalText` at 70% opacity when unselected. Tab bar background: glass.

### 5.2 Tab Tap Behaviour (Already on Active Tab)

When the user taps a bottom nav tab they are already on:

1. **If deep in a navigation stack** (e.g. Home → Person Detail → Expense Detail): pop all screens back to the tab root. Uses `context.go('/')` (or the tab's root path) which the current `ShellRoute` + `GoRouter` already handles correctly.
2. **If already at root and the list is scrolled down**: animate scroll back to the top. Requires a `ScrollController` on each tab's primary `ListView`, held in the shell state and triggered on repeated tab tap.
3. **Order:** pop to root first, then scroll to top — never both simultaneously.

**Haptic:** `selectionClick` on tab tap regardless of state.

### 5.3 FAB

- Shape: circle (standard) when no context; extended pill (label visible) when inside a Tag or Person Detail screen
- Fill: Liquid Glass with `primary` tint
- Circle size: 56pt diameter
- Extended pill: `borderRadius: 18pt`, label in 16pt medium `onPrimary`
- Context-aware:
  - **Inside Tag Detail:** FAB label "Add expense", tapping opens Add Expense with that tag pre-selected
  - **Inside Person Detail:** FAB opens Add Expense with that person pre-selected in "Split with"
  - **Home / Ledger / other:** standard FAB, no pre-fill
- Haptic: medium impact on press

---

## 6. Icon System

### 6.1 Style
All icons use **Material Rounded** family. No mixed styles.

### 6.2 Icon Container (list tile leading icons)

```
Shape:    Circle
Size:     44 × 44pt
Fill:     highlights (light) / darkHighlights (dark)
Border:   1pt, border colour
Icon:     20pt, coloured per context
```

| Context | Icon | Colour |
|---|---|---|
| Expense (you owe) | `receipt_rounded` | `negative` |
| Expense (owed to you) | `receipt_rounded` | `positive` |
| Settlement | `handshake_rounded` | `generalText` |
| Write-off | `do_not_disturb_rounded` | `generalText` |
| Tag | Category-based (see §11) | Tag's assigned colour |
| Person | Monogram (see §12) | Avatar pastel colour |

### 6.3 Split Placeholder Icon
Use `payments_rounded` (bag of money / coins) as the placeholder for the "split" concept in Add Expense toggle headers and anywhere a custom split icon would go. Commission a custom SVG once brand identity is locked.

### 6.4 Navigation Bar Icons (confirmed list)
- Home: `home_rounded` / `home_outlined`
- Ledger: `receipt_long_rounded` / `receipt_long_outlined`
- Notifications: `notifications_rounded` / `notifications_outlined`
- Account: `person_rounded` / `person_outlined`

---

## 7. Animations

### 7.1 Page Transitions

| Transition | Pattern | Duration | Easing |
|---|---|---|---|
| Push (go deeper) | Shared-axis Z forward (scale 0.92→1.0 + fade) | 280ms | `Curves.easeOutCubic` |
| Pop (go back) | Shared-axis Z reverse | 220ms | `Curves.easeInCubic` |
| Tab switch | Shared-axis X (lateral slide) | 250ms | `Curves.easeInOut` |
| Modal bottom sheet | Spring physics, slide up from bottom | 380ms | `SpringDescription(mass:1, stiffness:200, damping:20)` |

Use `package:animations` (`SharedAxisTransition`, `FadeThroughTransition`) for page-level transitions.

### 7.2 Micro-interactions

| Interaction | Animation | Duration |
|---|---|---|
| Button tap (primary) | Scale 1.0→0.95, spring release | 120ms |
| List tile tap | `highlights` ripple, then navigate | 150ms |
| Chip select | Background fade `highlights`→`primary` | 180ms |
| Chip deselect | Background fade `primary`→`highlights` | 180ms |
| Section collapse | AnimatedSize, other section expands to fill freed space | 300ms, `Curves.easeInOutCubic` |
| Swipe action reveal | Slide with rubber-band feel | 200ms |
| Amount update | Animated number counter (roll digits) | 300ms |
| Success confirmation | Scale 1.0→1.06→1.0 on primary button | 200ms |
| Error shake | Horizontal translate ±6pt, 3 cycles | 300ms |
| Staggered list entrance | Items slide in from bottom, 40ms stagger | 220ms, `Curves.easeOutCubic` |

### 7.3 Haptics

| Event | Type |
|---|---|
| Primary button confirm | `HapticFeedback.mediumImpact()` |
| Destructive action (delete confirm) | `HapticFeedback.heavyImpact()` |
| List tile select | `HapticFeedback.selectionClick()` |
| Error / validation fail | `HapticFeedback.vibrate()` |
| Swipe action threshold reached | `HapticFeedback.mediumImpact()` |

### 7.4 Loading States

All async data views:
1. **Skeleton shimmer** while loading first time. Base → highlight → base cycle, 1.2s, sinusoidal easing.
2. **Loading text** below skeleton: see §10 for screen-specific copy.
3. **Staggered list entrance** on data arrival.
4. **Pull-to-refresh** (all list screens): real-time subscription is the default refresh trigger; PTR is available as a manual backup. Indicator colour: `primary`.

---

## 8. Gesture System

### 8.1 Swipe-to-Settle (Person Tiles)
- **Available on:** person tiles with `absBalance >= 0.01` only. Settled people tiles: no swipe.
- **Direction:** swipe left.
- **Reveal:** a `primary`-coloured "Settle" action button slides in from the right (iOS Mail pattern).
- **Haptic:** medium impact when the reveal threshold is crossed.
- **Tap "Settle":** navigates to Record Settlement screen with that person pre-filled.
- **Dismiss:** swipe back right, or tap anywhere outside.

### 8.2 Long Press — Expense Tile
Long press on any expense tile (Ledger screen, Person Detail) shows a bottom action sheet with:

| Action | Behaviour |
|---|---|
| **Edit** | Navigates to Edit Expense screen |
| **Duplicate** | Creates a copy with today's date, same people + amounts → navigates to Edit Expense (pre-filled) for review before saving |
| **Delete** | Triggers delete confirmation action sheet (see §8.4) |
| **Cancel** | Dismisses |

### 8.3 Long Press — Person Tile
Long press on a person tile (Home screen or full People list) shows:

| Action | Behaviour |
|---|---|
| **Edit contact** | Navigates to /person/:id edit flow (§15.5) |
| **Settle now** | Navigates to Record Settlement pre-filled with this person |
| **Record new expense** | Navigates to Add Expense with this person in Split With |
| **Cancel** | Dismisses |

### 8.3a Long Press — Tag Tile
Long press on a tag tile (Home screen or full Tags list) shows:

| Action | Behaviour |
|---|---|
| **Record expense** | Navigates to Add Expense with this tag pre-selected |
| **Edit tag name** | Opens a bottom sheet with a single V2 input field (§9.9) pre-filled with current tag name and a "Save" primary pill button |
| **Cancel** | Dismisses |

No swipe gesture on tag tiles. Settling within a tag is a multi-person operation — it belongs in the Tag Detail screen where the user can review before committing.

### 8.4 Delete Confirmation
Always via a bottom action sheet (not `AlertDialog`):
- Destructive button: "Delete expense" in `negative` colour
- Cancel button: "Cancel" in `generalText`
- No intermediate confirm step — the action sheet is the confirmation

### 8.5 Pull-to-Refresh
Available on: Home, Ledger, Person Detail, Tag Detail, Contacts. Real-time subscription fires updates silently; PTR is a user-initiated backup fetch.

---

## 9. Component Library

### 9.1 Primary Button (Pill)
```
Shape:         Pill (borderRadius: 28pt)
Fill:          primary
Text:          18pt medium, onPrimary
Min height:    52pt
Min width:     120pt
Padding:       16pt horizontal
Animation:     scale 0.95 on press + spring release
Haptic:        mediumImpact
```

### 9.2 Primary Glass Button
```
Shape:         Pill (borderRadius: 28pt)
Fill:          glass (primary-tinted, 85% opaque)
Text:          16pt medium, onPrimary
Min height:    48pt
```

### 9.3 Secondary / Ghost Button
```
Shape:         Pill, outlined 1pt border (primary)
Fill:          Transparent
Text:          16pt medium, primary
Min height:    48pt
```

### 9.4 Destructive Button
```
Shape:         Pill
Fill:          negativeLight
Text:          16pt medium, negative
Min height:    48pt
```

### 9.5 Text Button
```
Fill:          Transparent
Text:          16pt medium, primary
Min height:    44pt
```

### 9.6 Filter Chips
```
Height:         32pt minimum
Border radius:  16pt (pill)
Fill (off):     highlights
Fill (on):      primary (light) / darkAccent (dark)
Text (off):     14pt medium, generalText
Text (on):      14pt medium, onPrimary (light) / darkSurface (dark)
Checkmark:      hidden
Padding:        12pt horizontal, 0pt vertical
Spacing:        8pt between chips
```

### 9.7 Tag Chip (inline, on expense tiles)
```
Height:         24pt
Border radius:  12pt
Fill:           tag colour at 15% opacity
Dot:            6pt circle, filled tag colour, left of label text
Text:           12pt medium, tag colour
```

### 9.8 Summary Bar Pills (3 floating glass pills)
```
Fill:           glass
Border:         1pt glassBorder
Border radius:  20pt
Padding:        12pt horizontal, 10pt vertical
Min width:      equal (1/3 of screen width minus 32pt margins and 8pt gaps)
Header label:   11pt regular, generalText at 60%, uppercase, letter-spacing 0.5
Amount:         24pt bold, direction-coloured (generalText for Net, positive for Owed, negative for Owe)
Min height:     80pt
Tap:            active pill gets 2pt primary border ring, filters home sections
```

### 9.9 Input Fields
```
Fill:            surfaceElevated
Border idle:     1pt, border colour, borderRadius 12pt
Border active:   2pt, primary colour
Label:           12pt, generalText at 70%, floats above on focus
Text:            18pt, generalText
Min height:      52pt
```

### 9.10 Bottom Sheets
```
Height:          50% of screen height
Border radius:   28pt top corners
Fill:            glass
Drag handle:     visible pill at top (36pt wide, 4pt tall, border colour)
Gesture:         drag down to dismiss + handle tap
Padding:         16pt horizontal, 8pt below drag handle
```

### 9.11 Section Headers (Home)
```
Height:         44pt minimum
Layout:         row — label left, summary + chevron right
Label:          18pt SemiBold, generalText
Summary (collapsed): 12pt regular, generalText at 60% — "N open, N settled"
Chevron:        chevron_right_rounded (collapsed) / keyboard_arrow_down_rounded (expanded), 22pt, generalText at 50%
Tap area:       full row width
Border:         1pt border colour below row
Collapse anim:  AnimatedSize, 300ms, easeInOutCubic
```

---

## 10. Loading and Error States

### 10.1 Loading Text (shown below skeleton shimmer)

| Screen | Text |
|---|---|
| Home | "Loading your balances..." |
| Ledger | "Loading your ledger..." |
| Person Detail | "Loading expenses..." |
| Tag Detail | "Loading tag summary..." |
| Expense Detail | "Loading expense..." |
| Contacts | "Loading contacts..." |

Text style: 14pt regular, `generalText` at 60%, centred below the skeleton.

### 10.2 Error States
Friendly two-line message + retry button. Replace current single-line "Failed to load".

```
Icon:      error_outline_rounded, 48pt, negative
Line 1:    16pt medium, generalText — screen-specific (e.g. "Couldn't load your balances")
Line 2:    14pt regular, generalText at 60% — "Check your connection and try again"
Button:    Primary pill button "Try again", 48pt, centred below message
```

### 10.3 Empty States (Micro-copy)

| Screen / State | Copy |
|---|---|
| Home — no contacts at all | People section: dashed tile "No contacts yet" · Tags section: dashed tile "No tags yet" |
| Home — all settled | "All settled up" banner with checkmark above sections · settled rows remain visible |
| Ledger — empty | "No transactions yet" + subline "Add an expense to get started" + "Add expense" button |
| Person Detail — no shared expenses | "No shared expenses yet" centred, receipt icon above |
| Tag Detail — no entries | "No expenses for this tag yet" centred |
| Notifications — empty | "You're all caught up" centred, notifications icon above |
| Contacts — empty | "No contacts yet" + "Add a contact" button |

---

## 11. Tag Visual Identity

### 11.1 Auto-Colour Assignment
Tags are assigned one of 8 colours deterministically — `tagPalette[tagName.hashCode % 8]`. The same tag name always gets the same colour. Colour is used for:
- Coloured dot in inline tag chips on expense tiles
- Tag icon container fill (at 15% opacity) and icon colour
- Filter chip selected state in Ledger

### 11.2 Auto-Icon Assignment
Icons are assigned based on keyword matching in the tag name. Case-insensitive, partial match.

| Keywords | Icon |
|---|---|
| food, eat, lunch, dinner, breakfast, restaurant, cafe | `restaurant_rounded` |
| travel, trip, flight, hotel, holiday, vacation | `flight_rounded` |
| rent, house, home, flat, apartment | `home_rounded` |
| grocery, groceries, market, supermarket | `shopping_cart_rounded` |
| movie, film, cinema, entertainment, show, concert | `local_movies_rounded` |
| gym, fitness, sport, game | `sports_rounded` |
| medical, health, doctor, pharmacy, medicine | `local_hospital_rounded` |
| party, celebration, birthday, wedding | `celebration_rounded` |
| transport, cab, auto, uber, bus, metro | `directions_car_rounded` |
| shopping, clothes, purchase | `shopping_bag_rounded` |
| *(no match)* | `label_rounded` |

---

## 12. Avatar System

### 12.1 Person / Contact Avatars — Monogram Circles
```
Shape:     Circle
Size:      Matches icon container (44pt in list tiles, 80pt in person detail header, 28pt in expense tile)
Fill:      avatarPalette[name.hashCode % 12] — pastel colour, consistent per name
Text:      Initials (first letter of first name + first letter of last name, or just first letter if single name)
Text size: 40% of circle diameter
Text colour: Colour.lerp(fill, Colors.black, 0.4) — darkened version of fill for legibility
Border:    none (avatar replaces icon container on screens where it appears)
```

### 12.2 Own Profile Avatar — Abstract Geometric
Used on the Account screen hero and in the Account tab icon area. The geometric pattern is generated deterministically from the user's ID using a simple algorithm (e.g. a `CustomPainter` that draws 4–6 overlapping circles or polygons at fixed positions seeded from the ID hash). The palette should use `primary`, `highlights`, and `surface` tones on light mode; `darkPrimary`, `darkHighlights`, `darkSurface` on dark.

This is a custom implementation — defer to a focused engineering task. Fallback until implemented: same monogram circle style as contacts.

---

## 13. Home Screen

### 13.1 Dynamic Section Order

Evaluated on **app load only** (not live during session).

```
IF any tag has outstanding_balance > 0:
  → Tags section on top
  → People section below
ELSE:
  → People section on top
  → Tags section below
```

Section heights are defined by **row counts**, not percentages. Tile height = 64pt (§13.2 updated), section header = 44pt, "See all" row = 44pt.

| State | Primary section | Secondary section |
|---|---|---|
| Tags on top | Header + **3 tag tiles** + "See all" row = 280pt | Header + **3 people tiles** + "See all" row = 280pt |
| People on top | Header + **5 people tiles** + "See all" row = 408pt | Header + **3 tag tiles** + "See all" row = 280pt |

Primary sections show more tiles because they contain more actionable items. If a section has fewer items than its allocated row count, it shrinks to fit (no phantom empty rows).

### 13.2 Section Tiles — People

Each person tile:
```
Height:         64pt minimum
Layout:         [avatar] [name + meta] [amount column]
Icon:           Monogram circle, 44pt (§12.1)
Name:           17pt SemiBold, generalText, maxLines 2, overflow ellipsis, 35% of width
Meta row:       14pt regular, generalText at 60% — tag name (if any) · overdue label (if applicable)
Amount column:  right-aligned, 30% of width
  Direction label: 12pt regular, generalText at 60% — "owes you" / "you owe"
  Amount:          17pt SemiBold, positive or negative — same size as name, colour differentiates
No chevron:     The whole tile is tappable; trailing chevron is omitted to reduce visual noise.
Settled tile:   Same layout; amount column replaced by "Settled" pill (§13.5)
```

### 13.3 Section Tiles — Tags

Same layout pattern as people tiles:
```
Height:         64pt minimum
Icon:           44pt circle, tag colour at 15% fill + category icon at full tag colour
Name:           17pt SemiBold, generalText
Amount column:  Direction label (12pt, generalText at 60%) + amount (17pt SemiBold, positive or negative)
No chevron.
```

### 13.4 "See all" Row
```
Height:    44pt
Text:      "See all (N)" — 14pt medium, primary
Icon:      chevron_right_rounded, 16pt, primary, right-aligned
Tap:       Navigates to full-screen People or Tags list (new route)
```

Full-screen list: same tile structure, all items (not just top N), settled items collapsed at bottom in "Settled (N)" row.

### 13.5 Settled Items
Settled tiles appear at the bottom of each section, collapsed under a "Settled (N)" row (44pt, 14pt medium generalText at 60%).

Settled tile layout:
```
Name:   18pt medium, generalText at 60%
Amount column: "Settled" pill — 24pt × 20pt, border-radius 12pt, positiveLight fill, positive text, 12pt medium
```

### 13.6 Section Collapse
- Tap section header → section animates closed (AnimatedSize, 300ms)
- Other section expands proportionally to fill freed space
- Collapsed header shows: section label + "N open, N settled" in 12pt at right
- Collapse state resets on every app open (not persisted)

### 13.7 Summary — "All Settled" State
When ALL people AND all tags are settled (net balance = 0 across the board):
- A full-width "All settled up" banner appears above the sections:
  ```
  Fill:    positiveLight
  Icon:    check_circle_outline_rounded, 24pt, positive
  Text:    "All settled up" — 16pt medium, positive
  Height:  52pt
  ```
- People section shows its header + collapsed "Settled (N)" row only
- Tags section same

### 13.8 Empty State (No Contacts)
When user has no contacts at all:
- Summary bar shows ₹0 / ₹0 / ₹0
- People section header present + dashed-border placeholder tile:
  ```
  Fill:          transparent
  Border:        1pt dashed, border colour
  Border radius: 12pt
  Text:          "No contacts yet" — 14pt regular, generalText at 50%
  Height:        56pt
  ```
- Tags section header + same dashed tile: "No tags yet"
- Standard FAB only (no label)

### 13.9 Overdue Indicator
Shown in the meta row below the person name on their tile.

| Threshold | Label | Colour |
|---|---|---|
| 7–29 days | "Overdue for N days" | `overdueAmber` |
| 30+ days | "Overdue for 30+ days" | `negative` |
| < 7 days | Not shown | — |

Day count = days since the oldest outstanding expense with this person.

### 13.10 Summary Bar Tap-to-Filter
1. Tap "You Owe" pill → People section shows only people you owe, Tags section shows only tags with negative net. Active pill: 2pt `primary` border.
2. Tap "Owed to You" → same, reversed direction.
3. Tap "Net Balance" or tap the active pill again → filter cleared, all items shown.
4. While filtered: section headers update count to "(N of M people)", settled rows hidden.
5. No separate clear button.

### 13.11 Full People List Screen (`/people/all`)

Reached by tapping "See all (N)" row or the People section header on Home.

**AppBar:** "People", back arrow. No search (deferred to next version).

**Content:**
```
All person tiles — same spec as §13.2, no row cap
Sort:    outstanding first, descending by absBalance; then settled alphabetically
Swipe:   swipe-to-settle available (§8.1), outstanding tiles only
Long press: person tile context menu (§8.3)
```

**Settled row:** "Settled (N)" collapsed row at the bottom, same pattern as Home (§13.5). Expands inline on tap to reveal settled tiles.

**FAB:** present, standard Add Expense (no person pre-fill — user is browsing all people, not one specific person).

**Loading:** skeleton (3 rows) + "Loading your balances..."

**Empty:** not reachable if the home section showed items, but defensively: centred person icon + "No contacts yet".

### 13.12 Full Tags List Screen (`/tags/all`)

Reached by tapping "See all (N)" row or the Tags section header on Home.

**AppBar:** "Tags", back arrow. No search (deferred to next version).

**Content:**
```
All tag tiles — same spec as §13.3, no row cap
Sort:    outstanding first, descending by absBalance; then settled alphabetically
Swipe:   no swipe gesture on tag tiles (settling a tag is multi-person, lives in Tag Detail)
Long press: tag tile context menu (§8.3a)
```

**Settled row:** "Settled (N)" collapsed row at the bottom.

**FAB:** present, standard Add Expense (no tag pre-fill at this level).

**Loading:** skeleton (3 rows) + "Loading your balances..."

---

## 14. Ledger Screen

- Month-based grouping (unchanged)
- Summary bar: same 3-pill glass treatment as Home
- Filter bar: scrollable chip row — "All" + one chip per tag + one chip per person
  - Chip style: see §9.6
  - 8pt gap between chips, 16pt horizontal padding, 44pt bar height
- Entry rows: same `_LedgerRow` tile structure as V1 but with V2 icon containers and spacing
- Tag dot: coloured dot next to tag name label on each tile

---

## 15. Person / Contact Detail Screen

**Contact Detail (`/contacts/:id`) is merged into this screen.** The canonical route is `/person/:id`. `/contacts/:id` redirects to `/person/:id` with the same ID. There is no longer a separate "address book" screen — all information about a person lives here.

### 15.1 AppBar
```
Title:      person's display name — 17pt SemiBold (AppBar Title size)
Right icon: edit_rounded, 22pt, generalText at 60%
            Tapping navigates to Edit Contact (§15.5)
```

### 15.2 Balance Card (glass, top of body)
```
Style:      GlassContainer, full-width, border-radius 20pt top corners only
Padding:    20pt all sides

State A — outstanding balance:
  Direction:    12pt regular, generalText at 60% — "Dhruv owes you" / "You owe Dhruv"
  Amount:       28pt bold, positive or negative
  Settle btn:   Primary Glass pill, centred below amount, 48pt min height

State B — all settled (absBalance < 0.01):
  Icon:         check_circle_outline_rounded, 28pt, positive
  Text:         "All settled up" — 16pt medium, positive
  (No Settle button)
```

### 15.3 Contact Info Row
Flat row below the glass card. Shown only when a phone number is recorded for this contact.

```
Height:     52pt
Leading:    phone_rounded icon, 20pt, generalText at 50%
Text:       phone number — 16pt regular, generalText
Trailing:   none
Divider:    1pt border colour below row
```

### 15.4 Transaction History
```
Section header:   "Shared expenses" — 18pt SemiBold, generalText, 44pt row
Date headers:     day-level grouping, same _DateHeader style as V1
Expense tiles:    flat, same tile structure as V1 with V2 icon containers + colours
  Outstanding:    direction-coloured (positive / negative)
  Settled:        generalText colour, 0.6 opacity — visually receded
Settlement tiles: generalText, handshake icon, "Settled" / "Forgiven" sub-label
Long press tile:  context menu — Edit, Duplicate, Delete (§8.2)
Tap tile:         navigates to /expense/:id if expenseId present
Empty:            centred receipt icon (48pt) + "No shared expenses yet" (16pt medium)
```

### 15.5 Edit Contact
Reached from the AppBar edit icon. Allows editing the display name (and phone for unregistered contacts). Spec is the same pattern as Edit Profile (§22.3) — V2 input fields, unsaved-changes action sheet on back, Save button enabled only when a field changes.

For **registered SplitRight users** (the contact has their own account): only display name (nickname) is editable. Phone is their auth credential — shown as read-only, no Change button.

For **unregistered contacts** (phone-only, no account): both name and phone are editable inline.

### 15.6 FAB
Context-aware: tapping FAB on this screen opens Add Expense with this person pre-selected in "Split with".

---

## 16. Tag Detail Screen

- Same structure as Person Detail
- Balance header: glass, tag-coloured amount
- FAB: context-aware (pre-fills tag)
- Member list: person tiles (monogram avatars, per-person balance within this tag)
- Long press on expense: same context menu as Person Detail

---

## 17. Expense Detail Screen

- AppBar: expense title, edit icon right (no visual changes to structure)
- Total card: `GlassContainer`, full-width
  - Amount: 32pt bold, `generalText`
  - Date, paid by, notes: 14pt regular stacked
- Split section: tile per person, icon container, name, share amount
  - Status: "Outstanding" in `generalText`, "Settled" in `positive`
- Tags: horizontal chip row with coloured dots
- Delete: bottom of screen, text-only button, `negative` colour, 52pt tap area
- Long press on tile: no context menu here (expense-level actions only from Edit button or long press on expense tiles in lists)

---

## 18. Add Expense / Edit Expense — Step 1

Both screens are identical in layout. Edit Expense opens with all fields pre-filled from the existing expense. The Save button label differs: "Save" (Add) vs "Update" (Edit). No other differences.

Visual redesign only. Flow structure (2 steps) unchanged until dedicated discussion.

**Tag and Notes now live exclusively on Step 1.** They are removed from Step 2.

**Back / unsaved changes:** follows the global rule (§4.8) — any single field touched triggers the discard confirmation sheet before dismissing.

### 18.1 Layout (top to bottom)

```
Amount input
  Size:        36pt bold, primary colour
  Currency:    24pt, left of digits
  Tap area:    80pt minimum height
  Centred

Description field   (V2 input spec §9.9, full width)

Paid By row         (52pt, icon container + "Paid by" label + selected name)
Split With row      (52pt, icon container + "Split with" label + "N people")

Tag pill + Notes pill
  Layout:      equal width, side by side, 8pt gap
  Style:       Secondary / Ghost pill (§9.3), 44pt height
  Tag pill:    shows tag name + coloured dot when tag selected; "Tag" label when empty
  Notes pill:  shows truncated note when set; "Notes" label when empty
  Glass treatment on pressed state

Tag picker sheet    (50% height GlassContainer, drag handle, §9.10)
Notes sheet         (50% height GlassContainer, drag handle, §9.10)

Next button         (Primary pill §9.1, full width, 52pt, label "Next →")
```

### 18.2 Delete Confirmation (Edit Expense only)
Bottom action sheet (not AlertDialog):
```
Title:    "Delete expense?" — 16pt SemiBold, generalText
Body:     "This can't be undone." — 14pt regular, generalText at 60%
Button 1: "Delete expense" — 18pt medium, negative
Button 2: "Cancel" — 18pt regular, generalText
```

---

## 19. Add / Edit Expense — Step 2 (Split Detail)

**Back behaviour:** tapping the AppBar back arrow returns to Step 1 with **no confirmation sheet**. The split state (mode selection, all individual amounts) is preserved in memory — returning to Step 2 via "Next →" restores the configuration exactly as the user left it. Nothing is lost by going back.

### 19.1 Layout (top to bottom)

```
Amount display
  Value:     32pt bold, primary
  Centred, not editable on this screen

Split mode toggle    (see §19.2)

"Split equally" action    (see §19.3)

Person list          (see §19.4)

Sticky bottom bar    (see §19.5)
```

### 19.2 Split Mode Toggle — 3 Individual Pills

Three equal-width standalone pills in a horizontal row. Full content width (screen - 32pt padding). 8pt gap between pills.

```
Each pill:
  Width:          (contentWidth - 16pt) / 3
  Height:         44pt
  Border radius:  22pt (full pill shape)
  Fill (active):  primary
  Fill (inactive):highlights
  Text (active):  16pt medium, onPrimary
  Text (inactive):16pt medium, generalText
  Labels:         "%" · "₹" · "Shares"
  Animation:      fill fades 180ms, scale 0.97 on press
  Haptic:         selectionClick on change
```

### 19.3 "Split equally" Action

```
Position:  right-aligned text button row, 8pt below toggle, 16pt right padding
Style:     Text button (§9.5) — 14pt medium, primary
Label:     "Split equally"
Behaviour: Distributes total equally among all participants, fills all input
           fields with equal values, triggers validation recalculation
Haptic:    selectionClick
```

### 19.4 Person Rows

```
Height:        64pt minimum
Layout:        [avatar] [name] [input field]
               [               ] [₹ equivalent]

Avatar:        44pt monogram circle (same colour as this person's contact
               everywhere in the app — consistent across all screens)
Name:          18pt medium, generalText, 1 line, ellipsis
               left side, vertically centred with input

Input field (right side, ~120pt wide):
  Style:       V2 input field (§9.9), compact — no floating label
  Border idle: 1pt, border colour, borderRadius 12pt
  Border focus:2pt, primary colour
  Fill:        surfaceElevated
  Text:        18pt, generalText, right-aligned
  Content:     value in active mode (e.g. "25.00" in % mode, "555.50" in ₹ mode, "1" in Shares)

₹ equivalent (below input, right-aligned):
  Text:        12pt regular, generalText at 60%
  Content:     "₹555.50" — shows calculated rupee value when in % or Shares mode
               Hidden when in ₹ mode (input IS the rupee value)

Row divider:   None — whitespace only (8pt vertical padding per row)
```

### 19.5 Sticky Validation Bar + Save Button

Pinned to bottom of screen, sits above keyboard when keyboard is open.

```
Validation bar:
  Height:    48pt
  Width:     full
  States:
    Valid (total matches):
      Fill:   positiveLight
      Icon:   check_circle_rounded, 16pt, positive
      Text:   "Total: 100% ✓" / "Total: ₹2,222 ✓" / "4 shares" — 14pt medium, positive
    Under (total < required):
      Fill:   highlights
      Icon:   info_rounded, 16pt, generalText at 60%
      Text:   "Remaining: 18%" / "Remaining: ₹450" — 14pt medium, generalText
    Over (total > required):
      Fill:   negativeLight
      Icon:   warning_rounded, 16pt, negative
      Text:   "Over by 3%" / "Over by ₹67" — 14pt medium, negative

Save button:
  Style:     Primary pill (§9.1), full width, 52pt
  Label:     "Save" (Add flow) / "Update" (Edit flow)
  Disabled:  when validation state is Over; grey fill, generalText at 40%
  Enabled:   when Under or Valid (user can save a partial split)
```

### 19.6 Keyboard Behaviour
When any input field is focused, the keyboard pushes the screen content up. The sticky bar (validation + Save) stays pinned just above the keyboard. The person list scrolls freely above the bar. The toggle and "Split equally" action scroll off the top if needed.

---

## 20. Settlement / Record Settlement Screen

- Balance card: `GlassContainer`, centred, same layout as Person Detail header
- Amount input: same spec as Add Expense
- Date field: 18pt, 52pt minimum
- Note field: 14pt, 80pt when expanded
- Confirm button: Primary pill, full width, 52pt

---

## 21. Notifications Screen — Moved to V2 Enhancements PRD

**Out of scope for this version.** The in-app notifications screen, badge, and tab have been deferred to the next product iteration. Tracked in `docs/V2_PRD.md` alongside other V2 enhancements (phone contact import, etc.).

Push notifications continue to fire via the OS notification system. Push tap handlers in `lib/core/router/router.dart` (the `_handleNotificationTap` method) remain functional. Push notification *preferences* live at `/account/notifications` (§22.5).

---

## 22. Account Screen

### 22.1 Profile Hero
```
Height:       160pt minimum
Fill:         RadialGradient matching app background (cream bottom → light lavender top-right)
Avatar:       80pt abstract geometric circle, centred vertically in hero
Name:         20pt SemiBold, generalText, below avatar, centred
Phone:        14pt regular, generalText at 70%, below name
Edit icon:    edit_rounded, top-right of hero, 22pt, generalText at 60%
              Tapping navigates to Edit Profile screen
```

### 22.2 Settings Rows
Standard list below hero:
- Edit profile → `/account/edit-profile`
- Contacts → `/account/contacts`
- Notification preferences → `/account/notifications`
- Dark mode toggle (inline `Switch`, `primary` active colour)
- Divider (1pt `border` colour)
- Sign out (52pt tap area, `negative` text + `logout_rounded` icon, at bottom separated by divider)

### 22.3 Edit Profile Screen (`/account/edit-profile`)

**AppBar:** "Edit Profile", back arrow. Back tap triggers unsaved-changes check before dismissing.

**Hero (top):**
```
Identical layout to Account screen hero (§22.1)
Avatar:   80pt geometric pattern — display only, not tappable (auto-generated, not editable)
Name:     shows current display name
Phone:    shows current phone number
Height:   160pt minimum
```

**Fields (below hero):**

1. **Display Name**
   ```
   Style:      V2 input field (§9.9)
   Label:      "Display name"
   Pre-filled: current display name
   Width:      full
   Min height: 52pt
   ```

2. **Phone Number**
   Phone is the auth credential — it cannot be edited inline. Display it as a read-only row with a "Change" action:
   ```
   Layout:     row — phone_rounded icon + current number (18pt, generalText) + "Change" text button (right)
   Height:     52pt
   "Change":   14pt medium, primary
   Tap:        navigates to Change Phone sub-flow (see §22.4)
   ```

**Save button:**
```
Style:    Primary pill (§9.1), full width, 52pt
Label:    "Save"
State:    Enabled only when display name field differs from current value
          Disabled (grey) when no changes
```

**Unsaved changes — back gesture / back button:**
```
Trigger:  any time display name field differs from saved value and user navigates back
Sheet:    Bottom action sheet
Title:    "Discard changes?"
Body:     "Your edits won't be saved."
Button 1: "Discard" — 18pt medium, negative (destructive)
Button 2: "Keep editing" — 18pt medium, generalText
```

### 22.4 Change Phone Sub-flow

Triggered from the "Change" button on the phone row in Edit Profile. Three screens in sequence, each pushed onto the navigation stack:

**Step 1 — Enter new number** (`/account/change-phone`)
```
AppBar:     "Change Phone Number"
Body:       V2 input field, country code picker on left, phone number on right
            Label: "New phone number"
Subtext:    "A verification code will be sent to this number." — 14pt, generalText at 60%
Button:     "Send code" — Primary pill, full width, 52pt
            Disabled until valid phone format entered
```

**Step 2 — Verify OTP** (reuses existing OTP screen with updated title)
```
AppBar:     "Verify New Number"
Body:       Same 6-box OTP layout as auth OTP screen
Subtext:    Shows masked new number
On success: Update phone in Supabase auth + profile, pop back to Edit Profile,
            show success toast "Phone number updated"
```

**Toast on success:**
```
Style:    SnackBar, positiveLight fill, positive text
Message:  "Phone number updated"
Duration: 3 seconds
```

### 22.5 Notification Preferences Screen (`/account/notifications`)

**AppBar:** "Notifications", back arrow.

#### Master Toggle

```
Row height:   56pt
Label:        "All notifications" — 18pt medium, generalText
Subtitle:     "Turn off to customise" (master ON) /
              "Choose which to receive" (master OFF) — 12pt, generalText at 60%
Switch:       right-aligned, primary active colour
```

**Behaviour:**
- **Master ON** → effective state for all notifications is ON. Individual preference rows display their switches in the ON position, greyed out and non-interactive. Communicates "you're receiving everything."
- **Master OFF** → individual preference rows become fully interactive. Each switch reflects and controls its own stored state.
- Individual states persist in storage at all times. When master is turned ON, individual states are not erased — they are simply overridden. If master is turned back OFF, individual toggles revert to their last stored state.
- Effective notification rule: `masterOn ? true : individualState`

#### Individual Preference Rows

Appear below the master toggle, always visible. Interactive only when master is OFF.

```
Row height:   56pt
Layout:       label (left) + Switch (right)
Switch:       primary active colour when ON; greyed border when disabled (master ON state)
Disabled:     Switch opacity 0.4, not tappable
```

| Row | Label | Sub-label |
|---|---|---|
| Expense added | "Expense added" | "When someone adds an expense with you" |
| Settlement recorded | "Settlement recorded" | "When someone records a settlement with you" |
| Contact joined | "Contact joined" | "When a contact of yours joins SplitRight" |
| Reminders | "Overdue reminders" | "Nudge when a balance is 30+ days outstanding" |

#### Section divider
1pt `border` colour divider between the master toggle row and the individual rows.

### 22.6 Contacts List Screen (`/account/contacts`)

**AppBar:** "Contacts", back arrow. Search icon (`search_rounded`) right — tapping reveals an inline search bar that filters the list by name or phone.

**Search bar (expanded state):**
```
Replaces AppBar title row
Fill:       surfaceElevated, full width
Height:     44pt
Placeholder:"Search contacts" — 16pt, generalText at 50%
Cancel:     "Cancel" text button right — collapses search, clears query
```

**Contact rows:**
```
Height:       56pt minimum
Leading:      44pt monogram circle (§12.1)
Primary:      18pt medium, generalText — display name, 1 line ellipsis
Secondary:    14pt regular, generalText at 60% — phone number
Trailing:     balance pill (if absBalance ≥ 0.01):
                Fill:   positiveLight (owed to you) or negativeLight (you owe)
                Text:   12pt medium, positive or negative — formatted amount
                Height: 24pt, borderRadius 12pt
Tap:          navigates to /person/:id
```

**Sorted** alphabetically by display name. No alphabetical section headers (use search for navigation when list is long).

**FAB:** `add_rounded` icon, `primary` fill — navigates to `/contacts/new`. Sits above keyboard when search is active.

**Empty state:**
```
Icon:    person_add_rounded, 48pt, generalText at 40%
Text:    "No contacts yet" — 16pt medium
Subtext: "Add someone to start splitting expenses" — 14pt, generalText at 60%
Button:  "Add contact" — Primary pill, 48pt
```

**Loading:** skeleton shimmer (3 rows) + "Loading contacts..." caption.

---

### 22.7 Add Contact Screen (`/contacts/new`)

Reachable from: (1) Contacts list FAB, (2) "Add new contact" row at top of Paid By and Split With pickers.

**AppBar:** "Add Contact", back arrow. Back tap triggers unsaved-changes check if either field has been touched.

**Fields:**

1. **Name** (required)
   ```
   Style:      V2 input field (§9.9)
   Label:      "Full name"
   Width:      full, 52pt minimum
   ```

2. **Phone** (required)
   ```
   Layout:     row — country code picker (80pt) + number field (remaining width)
   Label:      "Phone number"
   Keyboard:   phone
   Height:     52pt minimum
   ```

**Save button:**
```
Style:    Primary pill (§9.1), full width, 52pt
Label:    "Add contact"
Enabled:  name non-empty AND phone has ≥ 6 digits
Disabled: grey fill, generalText at 40%
```

**Entry from picker (inline Add Contact flow):**
When opened from the Paid By or Split With picker, the same Add Contact screen is pushed. On successful save, the app pops back to the picker and automatically selects the newly added contact. The caller passes a callback or uses the router result pattern to receive the new contact ID.

**Unsaved changes:**
If either field has been touched and user taps back, show the discard action sheet (same pattern as §22.3 — "Discard changes?" / "Discard" / "Keep editing").

---

## 23. Authentication Screens

No structural changes. Visual updates only:
- Background: radial gradient (same as app)
- Buttons: updated to Primary pill spec (§9.1)
- Input fields: updated to V2 spec (§9.9)
- Error text: `negative` colour
- OTP: keep 6 separate boxes (no change to UX)
- Welcome: minimal — app name (32pt bold, `primary`) + tagline (16pt `generalText`) + "Get started" primary pill button

---

## 24. Spacing Reference

| Usage | Value |
|---|---|
| Screen horizontal padding | 16pt |
| Between list items (vertical) | 0pt gap (whitespace from 8pt vertical padding per tile) |
| Section header to first tile | 0pt (header bottom padding + tile top padding = 8pt total) |
| Between sections | 8pt |
| Between chips | 8pt |
| Icon container to text | 12pt |
| Between text lines (body to caption) | 4pt |
| Summary bar horizontal gap between pills | 8pt |
| Summary bar vertical offset from AppBar | 0pt (no gap) |
| Summary bar horizontal padding | 16pt |

---

## 25. Dividers

| Location | Style |
|---|---|
| Between section headers | Full-width 1pt `border` colour |
| Between list items (same section) | None — whitespace only |
| Between date headers (Ledger, Person Detail) | Full-width 1pt `border` colour |
| Account screen before sign out | Full-width 1pt `border` colour |
| Bottom sheet drag handle | See §9.10 |

---

## 26. Implementation Plan

### 26.0 Approach

Five phases. Each phase is gated — the next phase starts only after the previous merges to `main`. Within Phase A2, C, and D, multiple agents run in parallel in git worktrees. The user serves as the merge gate: each agent commits to its worktree, the user reviews the diff and runs the screen in the iPhone 16 simulator before merging.

| Phase | Agents | Mode |
|---|---|---|
| A1 | 1 | Sequential, main tree |
| A2 | 3 | Parallel, worktrees |
| B | 1 | Sequential, main tree (can run alongside A2) |
| C | 7 | Parallel, worktrees |
| D | 3 | Parallel, worktrees |
| E | 0 + 1 helper | Manual + helper agent for checklist |

**Agent self-verification (the "done" bar before reporting back):**
1. `flutter analyze` passes (zero errors; warnings flagged)
2. `flutter test` passes OR the agent lists which tests need rewriting with `file:line`
3. `flutter run` launches the app on iPhone 16 simulator without crashing
4. The agent's screen(s) navigate without runtime errors
5. Agent commits to its worktree with a clear message

**Merge gate (user):**
Review the worktree diff in a code editor, run the app in the iPhone 16 simulator, walk through the screen(s) for visual/layout correctness, then `git merge` the worktree branch into `main`. Merges are serialised by the user even when builds were parallel.

**Worktree conventions:**
- Worktrees live in `../split-right-<agent-id>` next to the main repo.
- Each branch is `v2/<phase>-<agent>` e.g. `v2/c1-home`.
- Worktrees are deleted after merge: `git worktree remove ../split-right-<agent-id>`.

### 26.1 Dependency Graph

```
A1 → A2 (3 parallel) ─┐
A1 → B ───────────────┤
                      ↓
                      C (7 parallel)
                      ↓
                      D (3 parallel)
                      ↓
                      E
```

A2 and B both depend on A1 being merged. C depends on A1, A2, B all merged. D depends on C all merged. E is manual.

---

### 26.2 Phase A1 — Foundation Theme (1 agent, sequential)

**Scope:** Replace `AppColors`, wire the radial background gradient, add the dark theme, run the rounded-icons sweep, add tag/avatar palettes and the tag-icon-from-keyword utility.

**Spec to read first:** §1 (Colour System), §2 (Background), §3 (Typography — for context), §4.5 (AppBar), §6 (Icon System), §11 (Tag Visual Identity), §12 (Avatar System).

**Agent prompt:**
```
Phase A1 — V2 Foundation Theme. Branch: main directly (no worktree).

Read these spec sections from docs/UI_Polish_v2.md BEFORE writing any code:
§1.1, §1.2, §1.3, §1.4, §2, §3, §4.5, §6, §11, §12.

Tasks (in this order):

1. lib/core/theme/theme.dart
   Replace AppColors class with the full V2 token set from §1.3 (light, dark, tagPalette, avatarPalette). Preserve any old token names other code references by keeping them as deprecated aliases mapped to new tokens, OR update all references in the same commit.

2. lib/app.dart
   Wrap the MaterialApp body in a DecoratedBox with the RadialGradient from §2.1 (light + dark variants based on theme brightness).
   Wire darkTheme with the dark token set: scaffoldBackgroundColor: AppColors.darkSurface, colorScheme.fromSeed with darkPrimary, appBarTheme background transparent, navigationBarTheme with darkHighlights indicator.

3. lib/core/utils/tag_icon.dart (new)
   Pure-Dart function: IconData iconForTag(String tagName). Uses the keyword table in §11.2. Case-insensitive substring match. Returns Icons.label_rounded if no match.

4. lib/core/utils/tag_colour.dart (new)
   Color colourForTag(String tagName) → AppColors.tagPalette[tagName.hashCode.abs() % 8].

5. lib/core/utils/avatar_colour.dart (new)
   Color colourForName(String name) → AppColors.avatarPalette[name.hashCode.abs() % 12].

6. Rounded icons sweep:
   For all .dart files under lib/, find Icons.X_outlined references where X has a rounded variant. Replace with Icons.X_rounded. Use grep + ripgrep, do not blanket find-replace — verify each replacement makes sense in context. Skip cases where outlined is intentional (e.g. inactive nav state icons).

Out of scope:
- Do not build the GlassContainer widget (that is Phase A2).
- Do not change any screen file beyond what is needed to update icon names.
- Do not modify the router.

Acceptance:
- flutter analyze passes.
- flutter run launches the app on iPhone 16 simulator.
- Light mode shows the cream background with a barely-visible lavender tint in the top-right.
- Toggling dark mode (via existing toggle in account screen if wired) shows the dark purple background.
- All existing screens still render — fonts/colours may look "broken" relative to V2 spec since V2 screens aren't built yet, that is expected.
- Commit per logical unit: one commit for theme.dart, one for app.dart, one for the utils files, one for the icons sweep.

Report back: list of commits, any references to AppColors that broke and how you fixed them, any tests that need rewriting.
```

---

### 26.3 Phase A2 — Widget Library (3 parallel agents in worktrees)

All three agents start after A1 is merged. They run in parallel in separate worktrees and create non-overlapping widget files in `lib/core/widgets/`. Phase B can also run in parallel with A2.

#### Agent A2a — Glass Widgets

**Scope:** Build `GlassContainer` and its named variants for AppBar, nav bar, FAB, bottom sheet.

**Worktree setup:**
```bash
git worktree add ../split-right-a2a -b v2/a2a-glass
cd ../split-right-a2a
```

**Agent prompt:**
```
Phase A2a — Glass widget library. Branch: v2/a2a-glass.

Read from docs/UI_Polish_v2.md: §4.1, §4.2, §4.3, §4.5, §9.10. Also §1.1 for token names.

Files to create:
- lib/core/widgets/glass_container.dart
  GlassContainer widget per §4.2 spec (ClipRRect + BackdropFilter + Container with rgba glass fill + 1pt glassBorder).
  Light-mode and dark-mode aware via Theme.of(context).brightness — picks the right glass + glassBorder tokens.
  Props: borderRadius (default 20), padding (default EdgeInsets.zero), child.

- lib/core/widgets/v2_app_bar.dart
  V2AppBar widget — wraps AppBar with scrolledUnderElevation: 0, surfaceTintColor: transparent, backgroundColor that becomes a BackdropFilter blur when scrolled (uses MaterialPageRoute's NotificationListener<ScrollUpdateNotification>, or simpler: always glass-blurred). Includes the SR logo placeholder (28x28pt dashed border rounded rect with "SR" text) on the leading slot when not overridden.

- lib/core/widgets/v2_nav_bar.dart
  V2NavBar widget — wraps Material 3 NavigationBar. Glass background using BackdropFilter. Selected indicator: 64pt wide × 32pt tall highlights pill. Both selected and unselected icons are outlined (rounded variant).
  Accepts: List<V2NavDestination> destinations, int currentIndex, ValueChanged<int> onChanged.
  Includes haptic selectionClick on every tap.

- lib/core/widgets/v2_fab.dart
  V2Fab widget — 56pt circle by default; switches to extended pill (radius 18pt, label visible) when label is non-null. Glass fill with primary tint. Haptic mediumImpact on press.
  Props: VoidCallback onPressed, String? label, IconData icon (default Icons.add_rounded).

- lib/core/widgets/v2_bottom_sheet.dart
  Function: Future<T?> showV2BottomSheet<T>({required BuildContext context, required Widget Function(BuildContext) builder, double heightFraction = 0.5}).
  Uses showModalBottomSheet with isScrollControlled: true, builds a GlassContainer with 28pt top corners, includes the drag handle (36pt × 4pt pill at top), spans heightFraction of screen height.

Out of scope:
- Do not touch any screen file.
- Do not modify app.dart or theme.dart.

Acceptance:
- flutter analyze passes.
- Add a temporary debug screen at lib/screens/_v2_demo.dart that imports each widget and renders them in a Column for visual verification. Wire a temporary /v2-demo route in router.dart, navigate to it, screenshot. Delete the demo screen + route BEFORE committing (use `git restore` or remove them). Or: skip the demo and just verify the widgets analyze cleanly — leave a comment in each file showing example usage.
- One commit per widget file or one combined commit — agent's call.

Report back: list of widgets created, any decisions made on prop names, any issues with BackdropFilter rendering.
```

#### Agent A2b — Buttons, Inputs, Chips

**Worktree setup:**
```bash
git worktree add ../split-right-a2b -b v2/a2b-controls
```

**Agent prompt:**
```
Phase A2b — Button + input + chip widgets. Branch: v2/a2b-controls.

Read: §9.1, §9.2, §9.3, §9.4, §9.5, §9.6, §9.7, §9.9. Also §3 for type sizes, §1 for colours.

Files to create:
- lib/core/widgets/v2_buttons.dart
  Exports: V2PrimaryButton, V2GlassButton, V2SecondaryButton, V2DestructiveButton, V2TextButton.
  Each matches the corresponding §9.x spec exactly (sizes, fills, borders, padding, min height).
  All include scale-to-0.95 press animation (180ms spring) and mediumImpact haptic on tap.
  Props consistent across variants: VoidCallback? onPressed (null = disabled state), String label, double? minWidth.

- lib/core/widgets/v2_input.dart
  V2Input widget — text field per §9.9 (surfaceElevated fill, 12pt radius, floating label, 52pt min height, 18pt body text).
  Props: TextEditingController controller, String label, String? hint, TextInputType keyboardType, FormFieldValidator<String>? validator, bool obscureText, int? maxLines.

- lib/core/widgets/v2_filter_chip.dart
  V2FilterChip widget per §9.6. selected: bool, onSelected: ValueChanged<bool>, String label.
  showCheckmark: false. Filled `primary` (light) or `darkAccent` (dark) when selected.

- lib/core/widgets/v2_tag_chip.dart
  V2TagChip widget per §9.7 — inline tag chip with coloured dot + tag name text.
  Props: String tagName, bool showRemove (default false), VoidCallback? onRemove.
  Uses colourForTag() utility from Phase A1.

Out of scope:
- No screen files.
- No widget that handles full tag/notes picker logic — those live with the screens that use them.

Acceptance:
- flutter analyze passes.
- Brief comment-doc usage example at the top of each widget file.

Report back: any prop naming decisions, any deviation from spec sizes (should be none).
```

#### Agent A2c — Tiles, States, Atoms, EditTagNameSheet

**Worktree setup:**
```bash
git worktree add ../split-right-a2c -b v2/a2c-atoms
```

**Agent prompt:**
```
Phase A2c — Avatar, section header, summary pill, skeleton, error, empty, edit-tag sheet. Branch: v2/a2c-atoms.

Read: §9.8, §9.11, §10, §12.1, §8.3a.

Files to create:
- lib/core/widgets/monogram_avatar.dart
  MonogramAvatar widget per §12.1. Generates initials from displayName (first letter of each whitespace-separated word, max 2 letters). Fill colour from avatarColour() utility. Text colour is Color.lerp(fill, Colors.black, 0.4). Text size is 40% of diameter.
  Props: String displayName, double size (required, no default).

- lib/core/widgets/v2_section_header.dart
  V2SectionHeader per §9.11. Props: String label, String? summary (right-aligned, 12pt, generalText at 60%), bool collapsed, VoidCallback? onToggle.
  Renders chevron_right_rounded when collapsed, keyboard_arrow_down_rounded when expanded.

- lib/core/widgets/summary_pill.dart
  SummaryPill per §9.8 — glass pill with header label (11pt uppercase, generalText at 60%, letter-spacing 0.5) + amount (24pt bold, direction-coloured).
  Props: String label, double amount, bool selected (for filter state — adds 2pt primary border), Color amountColor, VoidCallback? onTap.

- lib/core/widgets/v2_skeleton.dart
  Extends/replaces existing lib/core/widgets/skeleton.dart. Adds V2SkeletonWithText widget — shimmer rows + caption text below per §10.1 spec.
  Keep the existing Skeleton widget for backwards compatibility OR migrate callers (agent picks).

- lib/core/widgets/v2_error_state.dart
  V2ErrorState widget per §10.2. Props: String title (line 1), String subtitle (line 2, default "Check your connection and try again"), VoidCallback onRetry.

- lib/core/widgets/v2_empty_state.dart
  V2EmptyState widget. Props: IconData icon, String title, String? subtitle, V2PrimaryButton? button.

- lib/core/widgets/edit_tag_name_sheet.dart
  EditTagNameSheet — bottom sheet content for the "Edit tag name" long-press action (§8.3a).
  Single V2Input field pre-filled with current name + Save Primary button. Function helper: Future<String?> showEditTagNameSheet(BuildContext context, String currentName) → returns new name on save, null on cancel.

Out of scope:
- No screen files.
- No swipe/long-press gesture logic — that's Phase D.

Acceptance:
- flutter analyze passes.
- Each widget has an example usage comment at the top.

Report back: any decisions made (e.g. whether existing Skeleton widget kept or replaced).
```

---

### 26.4 Phase B — Routing + Realtime Refactor (1 agent, sequential)

**Worktree setup:** main tree directly OR `git worktree add ../split-right-b -b v2/b-routing` if running alongside A2. Recommend worktree.

**Agent prompt:**
```
Phase B — Routing additions + realtime subscription refactor. Branch: v2/b-routing.

Read: §5.1, §13.11, §13.12, §15 (note the redirect from /contacts/:id), §22.3, §22.4, §22.6, §22.7. Also read lib/core/router/router.dart in full.

Tasks:

1. New routes in lib/core/router/router.dart:
   - GoRoute('/people/all') → AllPeopleScreen (create a stub screen file lib/screens/home/all_people_screen.dart that returns Scaffold(appBar: AppBar(title: Text('People')), body: Center(child: Text('Coming soon'))))
   - GoRoute('/tags/all') → AllTagsScreen (stub)
   - GoRoute('/account/change-phone') → ChangePhoneScreen (stub)
   - GoRoute redirect: '/contacts/:id' → redirect to '/person/:id' with the same ID

2. Realtime subscription refactor:
   The existing _setupRealtimeSubscription in _AppShell mixes routing concerns with data concerns. Move it to a new file:
   - lib/providers/realtime_provider.dart
   - Define a Provider or AsyncNotifier that owns the supabase realtime channel for ledger_entries
   - On insert events, invalidate sharesWithContextProvider, homeDataProvider, ledgerEntriesProvider
   - The provider should be auto-disposed when its container goes away

   In _AppShellState, replace the inline subscription with a single `ref.watch(realtimeProvider)` (or equivalent) so the shell no longer holds the channel directly.

3. Route extras / pre-fill mechanism for FAB context-awareness:
   Add a simple state provider lib/providers/expense_prefill_provider.dart that holds an optional ExpensePrefill object containing prefillTagId, prefillPersonId.
   FAB call sites (Tag Detail, Person Detail) set this provider before navigating to /expense/new.
   AddExpenseScreen reads it on initState and clears it.

4. Tab bar reduction to 3 tabs:
   The current _AppShell already has 3 tabs (Home/Ledger/Account). Verify nothing references a Notifications tab and no Notifications route exists. If found, remove.

5. Bottom nav bar widget swap (optional, can defer to D3):
   If V2NavBar from Phase A2a is merged, swap the existing NavigationBar in _AppShell for V2NavBar. If A2a is not yet merged, skip this — D3 will do it.

Out of scope:
- Do not rebuild any screen content beyond the stubs above.
- Do not add the gestures/animations layer.
- Do not modify theme.dart or AppColors.

Acceptance:
- flutter analyze passes.
- flutter run launches.
- Navigating to /contacts/<some-id> in the app goes to /person/<some-id> instead.
- Real-time still works — adding an expense from another logged-in device updates home in real time.
- Stub screens for /people/all, /tags/all, /account/change-phone all show their AppBar + placeholder.

Report back: list of new files, any places where the old realtime code was holding state that needed careful migration.
```

---

### 26.5 Phase C — Screen Rebuilds (7 parallel agents in worktrees)

All seven agents start after A1, A2 (all three), and B are merged. They run in parallel in separate worktrees. **Each agent owns its files exclusively** — no two agents touch the same screen file.

#### Agent C1 — Home + Full People List + Full Tags List

**Worktree setup:**
```bash
git worktree add ../split-right-c1 -b v2/c1-home
```

**Agent prompt:**
```
Phase C1 — Home screen + full People list + full Tags list. Branch: v2/c1-home.

Read carefully:
§13 (entire section, 13.1 through 13.12), §9.8, §9.11, §10.3, §12.1, §11.

Files to modify:
- lib/screens/home/home_screen.dart — full rewrite to V2 spec

Files to create (replacing stubs from Phase B):
- lib/screens/home/all_people_screen.dart — full People list (§13.11)
- lib/screens/home/all_tags_screen.dart — full Tags list (§13.12)

Foundation available (already merged):
- GlassContainer, V2AppBar, V2NavBar, V2Fab — lib/core/widgets/glass_container.dart etc.
- SummaryPill — lib/core/widgets/summary_pill.dart
- V2SectionHeader — lib/core/widgets/v2_section_header.dart
- MonogramAvatar — lib/core/widgets/monogram_avatar.dart
- V2Skeleton, V2ErrorState, V2EmptyState — lib/core/widgets/v2_*.dart
- Tag/avatar colour utilities — lib/core/utils/

Implementation notes:
- Home AppBar: V2AppBar with logo placeholder + "SplitRight" title (17pt SemiBold).
- Summary bar: 3 SummaryPill widgets in a Row. Tap-to-filter logic per §13.10.
- Section ordering logic per §13.1 — evaluate ONCE on first build, not reactive within the session.
- Dynamic section row counts per §13.1 table (3/3 or 5/3 depending on state).
- Person tiles per §13.2: 64pt height, monogram avatar 44pt, name 17pt SemiBold, amount 17pt SemiBold (positive/negative colour), direction label 12pt generalText at 60%. NO trailing chevron.
- Tag tiles per §13.3: same structure, tag icon container + auto-icon + auto-colour.
- Overdue indicator per §13.9 — shown in meta row when ≥ 7 days.
- "See all" row per §13.4.
- Settled (N) collapsed row at bottom of each section per §13.5.
- Empty state per §13.8 — dashed placeholder tiles when no contacts.
- All-settled state per §13.7 — banner above sections.
- Full lists (C1's other 2 screens) per §13.11 and §13.12: same tile spec, no row cap, FAB present, no search.

Out of scope:
- Swipe-to-settle gesture (Phase D1 wires this in).
- Long-press menus (Phase D1).
- Section collapse animation (Phase D2 — for now implement collapse with default AnimatedSize, D2 will refine).
- Filter chip interactions in summary bar are inert visually only — D2 wires the actual filter state if needed (or this agent does the inline state if simple).

Acceptance:
- flutter analyze passes.
- flutter run + iPhone 16 simulator: home screen renders, summary pills visible, person/tag tiles render at 64pt with V2 typography (17pt SemiBold names + amounts, 12pt 60% direction labels).
- Tap "See all" navigates to the full list screen.
- Empty state and all-settled state render correctly for accounts in those states (test with a fresh account if available, or temporarily filter the data to simulate).
- Commit per logical area: one for home screen rewrite, one for full lists.

Report back: list of files changed, any deviations from spec.
```

#### Agent C2 — Ledger

**Worktree setup:**
```bash
git worktree add ../split-right-c2 -b v2/c2-ledger
```

**Agent prompt:**
```
Phase C2 — Ledger screen. Branch: v2/c2-ledger.

Read: §14, §9.6, §9.8 (summary bar same as home), §11 (tag dot), §10.

Files to modify:
- lib/screens/ledger/ledger_screen.dart — full rewrite to V2 spec

Foundation: SummaryPill, V2FilterChip, V2TagChip, MonogramAvatar, V2Skeleton, V2ErrorState, V2EmptyState. V2AppBar for the AppBar.

Implementation notes:
- Summary bar: same 3 SummaryPill row as Home.
- Filter bar: scrollable horizontal V2FilterChip row — "All" chip + chip per tag (with coloured dot) + chip per person.
- Month-based grouping (existing behaviour, retain).
- Entry tiles: same V2 typography rules — 17pt SemiBold name + amount, 12pt direction label generalText at 60%, no chevron. Tag dot inline if entry has a tag.
- Empty state: "No transactions yet" + "Add an expense to get started" + V2PrimaryButton "Add expense" navigating to /expense/new.

Out of scope:
- Long-press menu on entries (Phase D1).

Acceptance:
- flutter analyze passes.
- Ledger renders, filter chips work (in-screen state), month grouping correct, tiles use V2 typography.

Report back: any changes to ledger_provider needed (none expected).
```

#### Agent C3 — Person/Contact Detail (Merged) + Tag Detail

**Worktree setup:**
```bash
git worktree add ../split-right-c3 -b v2/c3-detail
```

**Agent prompt:**
```
Phase C3 — Person/Contact Detail (merged) + Tag Detail. Branch: v2/c3-detail.

Read: §15 (full section — note Contact Detail is merged into Person Detail), §16, §10, §8.3.

Files to modify:
- lib/screens/home/person_detail_screen.dart — full rewrite per §15
- lib/screens/home/tag_detail_screen.dart — full rewrite per §16
- lib/screens/contacts/contact_detail_screen.dart — convert to thin stub OR delete (Phase B set up the /contacts/:id → /person/:id redirect; the file isn't routed any more)

Foundation: GlassContainer (for balance card), MonogramAvatar, V2Buttons (Primary Glass), V2Skeleton, V2ErrorState, V2EmptyState, V2AppBar, V2TagChip.

Implementation notes — Person/Contact Detail:
- AppBar: V2AppBar with display name (17pt SemiBold) + edit icon right.
- Balance card per §15.2: GlassContainer with state A (outstanding) or state B (all settled). 28pt bold amount, 12pt direction at 60%.
- Contact info row per §15.3: phone icon + number, shown only when phone is recorded.
- Transaction history per §15.4: section header "Shared expenses" 18pt SemiBold, day-grouped, V2 typography on tiles.
- Settled expenses use generalText at 60% opacity.
- FAB present per §15.6 — wires the pre-fill provider from Phase B (sets prefillPersonId before navigating to /expense/new).

Implementation notes — Tag Detail (§16):
- Same structure as Person Detail. Balance card uses tag colour for amount text.
- Member list: person tiles using MonogramAvatar with per-person balance within the tag.
- FAB pre-fills the tag.

Out of scope:
- Long-press menu (Phase D1).
- Edit Contact screen flow (§15.5) — handled by C6 (Account family).

Acceptance:
- flutter analyze passes.
- Navigating from home tile to person detail renders V2 layout.
- Navigating /contacts/<id> (typed in URL or pushed) redirects to /person/<id> (Phase B's redirect) — verify.
- Tag detail renders with tag-coloured amount.

Report back: confirmation that contact_detail_screen.dart is removed or stubbed, any provider changes needed.
```

#### Agent C4 — Add/Edit Expense Step 1 + Step 2

**Worktree setup:**
```bash
git worktree add ../split-right-c4 -b v2/c4-expense
```

**Agent prompt:**
```
Phase C4 — Add Expense / Edit Expense Step 1 + Step 2 (Split Detail). Branch: v2/c4-expense.

Read: §18 (full), §19 (full), §4.7 (keyboard rule), §4.8 (unsaved changes rule). Also §9.9 (input), §9.1 (primary button), §9.10 (bottom sheets), §11 (tag dot in tag pill).

Files to modify:
- lib/screens/expense/add_expense_screen.dart — full rewrite for Step 1 per §18
- lib/screens/expense/edit_expense_screen.dart — should reuse Step 1 layout per §18 intro; refactor as appropriate (either share a stateful widget or have edit pass an initial-state object into the same screen)

Files to create:
- lib/screens/expense/split_detail_screen.dart — new screen for Step 2 per §19. Pushed as a route or full-screen child within the same Navigator.

Foundation: V2Input, V2PrimaryButton, V2SecondaryButton, V2BottomSheet, MonogramAvatar, V2TagChip, V2AppBar.

Implementation notes — Step 1:
- Amount input: 36pt bold primary, ₹ symbol at 24pt left of digits, 80pt tap area.
- Description V2Input.
- Paid By / Split With rows — 52pt each, icon container + label + selected value, tap opens picker bottom sheet.
- Tag pill + Notes pill side-by-side, equal width, Secondary Ghost style (§9.3), 44pt height. Tag pill shows tag name + coloured dot when selected. Notes pill shows truncated note when set.
- Tag picker sheet: bottom sheet at 50% height (V2BottomSheet). Pre-fill from expense_prefill_provider if set.
- Notes sheet: V2Input multi-line at 50% height.
- Next button: V2PrimaryButton "Next →" navigates to Split Detail screen.
- Unsaved changes per §4.8 — any field touched + back → discard confirmation bottom sheet.

Implementation notes — Step 2:
- Amount display at top: 32pt bold primary, not editable.
- Split mode toggle per §19.2 — 3 individual pills, full width, equal sub-widths with 8pt gaps. Active fill primary, inactive highlights.
- "Split equally" text button right-aligned per §19.3.
- Person rows per §19.4: 64pt minimum, MonogramAvatar, name 17pt SemiBold, V2Input (compact, no floating label) on right at ~120pt width, ₹ equivalent 12pt at 60% below the input.
- Sticky validation bar + Save button per §19.5: pinned above keyboard, shows valid/under/over state with appropriate colour.
- Keyboard behaviour per §4.7 — resizeToAvoidBottomInset: true, sticky bar above keyboard, tap outside to dismiss.
- Back from Step 2: NO confirmation sheet. Split state preserved in memory.

Out of scope:
- Long-press context menu on saved expenses (Phase D1).
- Page transition animation refinement (Phase D2).

Acceptance:
- flutter analyze passes.
- New expense flow end-to-end works: enter amount, description, paid by, split with, optional tag/notes, Next, configure split, Save.
- Edit expense from ledger or person detail opens the same screen pre-filled.
- Back from Step 1 with changes shows discard sheet. Back from Step 2 returns to Step 1 silently with split state preserved.

Report back: any provider changes, decisions on Step 1 vs Edit sharing logic.
```

#### Agent C5 — Settlement + Expense Detail

**Worktree setup:**
```bash
git worktree add ../split-right-c5 -b v2/c5-settle-expense
```

**Agent prompt:**
```
Phase C5 — Settlement screen + Expense Detail. Branch: v2/c5-settle-expense.

Read: §17 (Expense Detail), §20 (Settlement), §4.7 (keyboard), §4.8 (unsaved changes), §8.4 (delete confirmation).

Files to modify:
- lib/screens/settlement/record_settlement_screen.dart — full rewrite per §20
- lib/screens/expense/expense_detail_screen.dart — full rewrite per §17

Foundation: GlassContainer, V2PrimaryButton, V2DestructiveButton, V2Input, MonogramAvatar, V2TagChip, V2AppBar.

Implementation notes — Settlement (§20):
- Balance card: GlassContainer at top, same layout as Person Detail header (name, direction at 12pt 60%, amount 28pt bold).
- Amount input: same 36pt bold primary spec.
- Date V2Input.
- Note V2Input multi-line.
- Confirm button: V2PrimaryButton full width, 52pt.
- Keyboard: confirm button sticky above keyboard per §4.7 special case.
- Unsaved changes per §4.8 — amount touched + back → discard sheet.
- On success: SnackBar positiveLight + positive text "Settlement recorded" 3s.

Implementation notes — Expense Detail (§17):
- Total card: GlassContainer at top per §4.4 rule. 28pt bold amount, date / paid by / notes stacked below at 14pt regular.
- Split section: tile per person with MonogramAvatar, name, share amount, status ("Outstanding" generalText / "Settled" positive). NO chevron on these tiles (consistent with V2 tile rule).
- Tags: horizontal V2TagChip row.
- Delete button: bottom of screen, text-only V2 button negative colour, 52pt tap area.
- Delete tap: bottom action sheet per §8.4 + §18.2 ("Delete expense?" / "This can't be undone." / "Delete expense" destructive / "Cancel").

Out of scope:
- Long-press menus.

Acceptance:
- flutter analyze passes.
- Recording a settlement works end-to-end.
- Expense detail renders with V2 typography.
- Delete confirmation sheet appears.

Report back: any provider/repository changes needed.
```

#### Agent C6 — Account Family

**Worktree setup:**
```bash
git worktree add ../split-right-c6 -b v2/c6-account
```

**Agent prompt:**
```
Phase C6 — Account, Edit Profile, Change Phone (2 screens), Notification Preferences, Contacts List, Add Contact. Branch: v2/c6-account.

Read: §22 (entire section — 22.1 through 22.7), §15.5 (Edit Contact pattern shared from C3), §4.7, §4.8.

Files to modify:
- lib/screens/account/account_screen.dart — full rewrite per §22.1 + §22.2 (hero + settings list)
- lib/screens/account/edit_profile_screen.dart — full rewrite per §22.3
- lib/screens/account/notification_prefs_screen.dart — full rewrite per §22.5
- lib/screens/account/contacts_screen.dart — full rewrite per §22.6 (Contacts List)
- lib/screens/contacts/add_contact_screen.dart — full rewrite per §22.7

Files to create:
- lib/screens/account/change_phone_screen.dart — Step 1 of Change Phone sub-flow per §22.4 (replaces the Phase B stub)
- (Step 2 of Change Phone reuses existing OTP screen with different params, per spec)

Foundation: V2AppBar, V2Input, V2PrimaryButton, V2SecondaryButton, V2TextButton, V2DestructiveButton, MonogramAvatar, V2Skeleton, V2EmptyState, V2BottomSheet.

Implementation notes:
- Account hero (§22.1): full-bleed RadialGradient background (same brand gradient), 80pt geometric avatar circle CENTRED IN HERO, name 20pt SemiBold below, phone 14pt at 70% below name, edit icon top-right. For now, the geometric avatar falls back to a MonogramAvatar 80pt using user's display name (per §12.2 fallback note).
- Account settings rows (§22.2): standard list rows for Edit profile / Contacts / Notification prefs + dark mode toggle Switch with primary active colour. Sign out at bottom separated by 1pt border divider, negative colour text + icon, 52pt tap area.
- Edit Profile (§22.3): hero same as Account at top (display only), Display Name V2Input below, Phone row with "Change" text button.
- Change Phone Step 1 (§22.4): V2Input with country code picker + phone field, subtext, V2PrimaryButton "Send code". Reuse existing OTP screen for Step 2 (push with new params).
- Notification Preferences (§22.5): master toggle row + individual rows. Implement the inverted-master logic from §22.5 carefully — when master is ON, individuals show ON state visually but are disabled.
- Contacts List (§22.6): AppBar "Contacts" + search icon (reveals inline search). MonogramAvatar tiles with name + phone + optional balance pill. V2Fab navigates to /contacts/new. Empty state per spec.
- Add Contact (§22.7): two fields (name, phone with country code), V2PrimaryButton "Add contact". Unsaved changes per §4.8.

Edit Contact flow (§15.5):
- Reached from /person/:id AppBar edit icon (set up by C3).
- Build at lib/screens/contacts/edit_contact_screen.dart (NEW). Same pattern as Edit Profile.
- For registered users: only display name editable. For unregistered contacts: name + phone both editable.
- Add the route in router.dart: '/contacts/:id/edit' → EditContactScreen.

Out of scope:
- The geometric avatar custom painter — defer (use MonogramAvatar as fallback per §12.2 spec).

Acceptance:
- flutter analyze passes.
- Every screen in the account family renders, navigates, and saves correctly.
- Master notification toggle inverted-logic works per §22.5.

Report back: any provider changes, decisions on edit_contact_screen route location.
```

#### Agent C7 — Auth Screens

**Worktree setup:**
```bash
git worktree add ../split-right-c7 -b v2/c7-auth
```

**Agent prompt:**
```
Phase C7 — Auth screens (Welcome, Phone Entry, OTP, Onboarding). Branch: v2/c7-auth.

Read: §23, §9.1, §9.9, §2 (background gradient).

Files to modify:
- lib/screens/auth/welcome_screen.dart
- lib/screens/auth/phone_entry_screen.dart
- lib/screens/auth/otp_screen.dart
- lib/screens/auth/onboarding_screen.dart

Foundation: V2Input, V2PrimaryButton, V2AppBar.

Implementation notes:
- All auth screens: background uses the same radial gradient (inherited from theme — verify no override).
- Welcome: minimal — app name 32pt bold primary, tagline 16pt generalText, V2PrimaryButton "Get started" at bottom 10%.
- Phone Entry: instruction text 18pt centred + 52pt input row (country code picker + phone field) + V2PrimaryButton "Next".
- OTP: 6 separate boxes (unchanged structurally per §M2 decision), V2 colours (primary active border, border colour idle), V2PrimaryButton "Verify".
- Onboarding: instruction text + V2Input name + V2PrimaryButton "Continue".

Out of scope:
- No OTP structural change (keep 6 boxes).
- No logo asset — placeholder remains.

Acceptance:
- flutter analyze passes.
- Auth flow end-to-end works for a new user.

Report back: any issues with the existing AuthRepository integration.
```

---

### 26.6 Phase D — Cross-cutting (3 parallel agents in worktrees)

All three start after C is merged. They modify behaviour across screens that C built.

#### Agent D1 — Gestures

**Worktree setup:**
```bash
git worktree add ../split-right-d1 -b v2/d1-gestures
```

**Agent prompt:**
```
Phase D1 — Swipe-to-settle + long-press context menus across the app. Branch: v2/d1-gestures.

Read: §8.1, §8.2, §8.3, §8.3a, §8.4. Also §18.2 for delete confirm copy.

Tasks:
- Add swipe-to-settle to person tiles in: home_screen.dart (§13.2), all_people_screen.dart (§13.11). Use Flutter's Dismissible or a custom Slidable. Pattern per §8.1 — iOS Mail style "Settle" button reveal.
- Add long-press to person tiles in same files — action sheet with Edit contact / Settle now / Record new expense / Cancel (§8.3).
- Add long-press to tag tiles in home_screen.dart and all_tags_screen.dart — action sheet with Record expense / Edit tag name (uses EditTagNameSheet helper from A2c) / Cancel (§8.3a).
- Add long-press to expense tiles in ledger_screen.dart, person_detail_screen.dart, tag_detail_screen.dart — Edit / Duplicate / Delete / Cancel (§8.2).
- Duplicate behaviour: creates a copy of the expense with today's date, navigates to Edit Expense screen pre-filled, user reviews then saves.
- Delete confirmation per §8.4 — bottom action sheet with destructive Delete button.
- Haptic on swipe threshold and on every long-press tap (selectionClick on item selection, mediumImpact on swipe threshold reached).

Foundation: V2BottomSheet helper (showV2BottomSheet) for the action sheets. EditTagNameSheet for tag rename.

Out of scope:
- Animation pass (D2) — gesture motion uses default Flutter feel, D2 may refine.

Acceptance:
- flutter analyze passes.
- Swipe left on a person tile reveals Settle button, tap navigates to settlement screen pre-filled.
- Long press on each tile type opens the correct action sheet.
- Duplicate creates a today-dated copy and opens edit screen.

Report back: any places where the existing tile widgets needed restructuring to accept gesture detection.
```

#### Agent D2 — Animations + Haptics

**Worktree setup:**
```bash
git worktree add ../split-right-d2 -b v2/d2-anim
```

**Agent prompt:**
```
Phase D2 — Page transitions, micro-interactions, haptics. Branch: v2/d2-anim.

Read: §7 (full).

Tasks:
1. Page transitions:
   - Push/pop: shared-axis Z (use package:animations SharedAxisTransition with SharedAxisTransitionType.scaled).
   - Tab switch: shared-axis X (SharedAxisTransitionType.horizontal).
   - Configure via GoRouter pageBuilder for each route.

2. Micro-interactions:
   - Button scale 0.95 on press — verify V2PrimaryButton etc. have this. Add if missing.
   - Chip select fade animation per §7.2.
   - Section collapse: verify AnimatedSize is used with easeInOutCubic 300ms (Phase C1 may have used default — refine here).
   - Amount counter animation when balance changes (animated number roll, 300ms). Apply to summary pills + balance cards.
   - Success scale-up on Save button when navigating away (1.0→1.06→1.0).
   - Error shake on validation fail (±6pt 3 cycles).

3. Haptics:
   - Audit all button press handlers, add HapticFeedback.mediumImpact() on primary actions.
   - HapticFeedback.heavyImpact on destructive confirm.
   - HapticFeedback.selectionClick on chip select, list tile tap.
   - HapticFeedback.vibrate on validation error.

4. Staggered list entrance:
   - On first data load for Home people/tag tiles, ledger entries, person detail history: items slide in from bottom with 40ms stagger, 220ms easeOutCubic.
   - Use SlideTransition + interval delays or AnimationLimiter package.

Foundation: package:animations (add to pubspec.yaml if not present).

Out of scope:
- Don't touch screen layouts.
- Don't refactor providers.

Acceptance:
- flutter analyze passes.
- Page push feels like a scale + fade, not the default slide.
- Tab switch is a lateral slide.
- Buttons scale on press.
- Haptics fire on every relevant interaction.

Report back: any package additions to pubspec.yaml, performance impact observations.
```

#### Agent D3 — Tab Tap Behaviour + Logo Placeholder

**Worktree setup:**
```bash
git worktree add ../split-right-d3 -b v2/d3-shell
```

**Agent prompt:**
```
Phase D3 — Tab tap (pop to root + scroll to top) and logo placeholder swap. Branch: v2/d3-shell.

Read: §5.2, §4.5 (logo placeholder).

Tasks:
1. Tab tap behaviour (§5.2):
   - In _AppShell (router.dart), the onDestinationSelected callback currently calls context.go for new tabs but does nothing if tapping the active tab.
   - Modify: when tapping the already-active tab, dispatch a "pop to root + scroll to top" action.
   - Use a Riverpod StateProvider<int>? called `tabResetSignal` that increments each time the active tab is tapped. Each tab's primary scrollable (Home ListView, Ledger ListView, Account ListView) listens to this signal and:
     a) Pops its Navigator to root if depth > 1
     b) Animates the scroll controller to 0 (300ms easeOutCubic)
   - Order: pop first, then scroll.
   - Add HapticFeedback.selectionClick on every tab tap.

2. Logo placeholder swap (if not already done by C1):
   - V2AppBar already includes the placeholder per its spec (A2a). Verify it shows on Home, Ledger, Account.
   - If a real logo asset has been delivered (lib/assets/logo.svg or similar), wire it. Otherwise keep the placeholder.

3. V2NavBar wiring (if not done in Phase B):
   - Replace NavigationBar in _AppShell with V2NavBar from A2a.

Foundation: V2NavBar, V2AppBar.

Out of scope:
- New screens.
- Animation system refinements (D2).

Acceptance:
- flutter analyze passes.
- Tapping the active tab: navigates from nested route back to tab root, then scrolls list to top.
- Logo placeholder visible on all main screens.

Report back: any issues with ScrollController access in nested widgets.
```

---

### 26.7 Phase E — Validation (manual + 1 helper agent)

After D is merged, the user does final validation. A helper agent can compile a checklist.

**Helper agent prompt:**
```
Phase E — Validation checklist generation. Run on main branch directly.

Read: docs/UI_Polish_v2.md (skim — focus on §10.3 empty states, §13.7 all-settled, §13.8 empty home, and any "Acceptance" criteria across sections).

Tasks:
- Generate docs/V2_VALIDATION_CHECKLIST.md with a structured checklist for the user to walk through on iPhone 16 simulator + a physical device:
  - Light mode walkthrough: each screen, each state (populated, empty, loading, error)
  - Dark mode walkthrough: each screen
  - Gesture verification: swipe-to-settle, long press on each tile type
  - Animation verification: page push, tab switch, button press, chip select
  - Keyboard verification: each input screen — keyboard appears, save button stays visible, tap outside to dismiss works
  - iPhone SE 3rd gen simulator pass: verify nothing clips, scrolling allowed

Acceptance:
- File docs/V2_VALIDATION_CHECKLIST.md created with markdown checkboxes.

Report back: file created, total checklist count.
```

---

### 26.8 Commit and Merge Discipline

- **Per-agent worktrees commit independently.** Each agent makes as many commits as they need in their worktree to break work into logical units (theme update, widget A, widget B, etc.).
- **User merges manually.** After agent reports done, user runs the worktree's branch in simulator, reviews `git diff`, then `git checkout main && git merge --no-ff v2/<agent-branch>`. Tag merge commits.
- **Worktree cleanup after merge:** `git worktree remove ../split-right-<agent-id>` and `git branch -d v2/<agent-branch>`.
- **Conflict handling:** if two parallel agents' branches both modify the same file (which the plan tries to avoid by file-ownership), user resolves at merge. If conflicts are non-trivial, the second agent's work may need redoing on top of the first merge.
- **Tests:** breaking tests is OK; agents list which tests need rewriting. A final test-fix pass happens before E.

---

## 27. Deferred — Dedicated Discussions

| Item | Status |
|---|---|
| Add Expense: single-screen vs 2-step restructure | Deferred |
| Notifications: in-app feed, schema, mark-read, badge | **Moved to V2 enhancements PRD** — out of scope for current version |
| Own profile: abstract geometric avatar implementation | Engineering task |
| Summary bar: exact tap-to-filter animation detail | Implement in step 10, revisit if needed |
| Home section heights on iPhone SE | Validate during implementation step 11 |
| Cards vs flat list convergence | ~~Resolved — see §4.4~~ |
| BackdropFilter performance fallback | Deferred to V3 — always glass on primary targets (iPhone 16/17). Revisit if performance complaints surface on older devices. |
| Safe areas + device matrix | ~~Resolved — see §4.6~~ |
| Edit Profile screen | ~~Resolved — see §22.3–22.4~~ |
| Notification Preferences screen | ~~Resolved — see §22.5~~ |
| Contact Detail vs Person Detail merge | ~~Resolved — see §15~~ |
| Add Contact / Contacts List V2 spec | ~~Resolved — see §22.6–22.7~~ |
| "See all" full-screen People / Tags lists | ~~Resolved — see §13.11–13.12~~ |
| Tag gestures (swipe + long press) | ~~Resolved — no swipe; long press spec at §8.3a~~ |
| Keyboard behaviour global rule | ~~Resolved — see §4.7~~ |
| Tab tap when already on active tab | ~~Resolved — see §5.2~~ |
| Unsaved changes global rule | ~~Resolved — see §4.8~~ |
