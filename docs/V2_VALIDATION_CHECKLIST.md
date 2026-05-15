# V2 UI Polish — Validation Checklist
### Target: iPhone 16 simulator (primary) + physical device (secondary)
### Reference spec: docs/UI_Polish_v2.md

Run through sections in order. Check each box only when confirmed visually or by interaction on the device/simulator. Items marked **[phys]** require a physical device to verify haptics.

---

## 1. Light Mode Walkthrough

### 1.1 App Shell & Navigation

- [ ] App background is warm cream `#F9F2D0` — not white, not yellow, visually "cream"
- [ ] Bottom nav bar has glass/translucent treatment — content visible through it when list is scrolled
- [ ] Bottom nav bar has 1pt `glassBorder` ring visible at its top edge
- [ ] Bottom nav bar glass extends behind the home indicator (no white bar below the tabs)
- [ ] 3 tabs visible: Home (house icon), Ledger (receipt icon), Account (person icon)
- [ ] Active tab icon is `primary` purple with a 64×32pt pill highlight behind it
- [ ] Inactive tab icons are neutral (generalText ~70% opacity) — not coloured
- [ ] Both active and inactive icons use **outlined/rounded** style (no filled icons)
- [ ] SR logo placeholder appears left of the AppBar title — 28×28pt dashed border rounded rect with "SR" in 10pt bold
- [ ] AppBar is transparent when list is fully scrolled to top (no background blur)
- [ ] AppBar gains glass blur when list is scrolled down and content passes under it
- [ ] `scrolledUnderElevation` is 0 — AppBar never shows a shadow or elevation line

### 1.2 Home Screen — Populated State

- [ ] Summary bar: 3 glass pills ("Net Balance", "Owed to You", "You Owe") span full width with 16pt horizontal margin and 8pt gap between pills
- [ ] Each pill: 11pt uppercase label above 24pt bold amount, min height ~80pt
- [ ] Net Balance amount is `generalText` colour; Owed amount is `positive` green; Owe amount is `negative` red
- [ ] Section header row is 44pt, full-width tap area, 1pt border colour divider below
- [ ] Section header shows label (18pt SemiBold) + collapsed chevron or expanded chevron on the right
- [ ] People tiles are 64pt minimum height, no chevron on trailing edge
- [ ] Person tile layout: 44pt monogram circle | name (17pt SemiBold) + optional meta row | right-aligned amount column
- [ ] Direction label ("owes you" / "you owe") is 12pt, `generalText` at ~60% opacity — never green or red
- [ ] Amount on tile is 17pt SemiBold, `positive` or `negative` colour
- [ ] Monogram avatar: circle filled with a pastel colour, initials in darker shade of same colour, correct initials (first+last initial)
- [ ] Tag tiles: 64pt, 44pt icon container with tag colour at 15% fill + category icon at full tag colour
- [ ] "See all (N)" row is 44pt, 14pt medium `primary` text, chevron_right icon right-aligned
- [ ] Settled tiles appear at the bottom of sections under a "Settled (N)" collapsed row
- [ ] Settled tile: name at 60% opacity, "Settled" pill with `positiveLight` fill + `positive` text

### 1.3 Home Screen — Overdue Indicators

- [ ] Person tile with 7–29 day outstanding balance shows "Overdue for N days" in `overdueAmber` below name
- [ ] Person tile with 30+ day balance shows "Overdue for 30+ days" in `negative` red below name
- [ ] Person tile with <7 day balance shows no overdue label

### 1.4 Home Screen — All Settled State (§13.7)

- [ ] "All settled up" banner appears above both sections — 52pt height, `positiveLight` fill
- [ ] Banner contains a `check_circle_outline_rounded` 24pt icon in `positive` green
- [ ] Banner text: "All settled up" — 16pt medium, `positive` green
- [ ] People section shows only its header row + a collapsed "Settled (N)" row (no expanded tiles)
- [ ] Tags section shows same — header + collapsed "Settled (N)" row only

### 1.5 Home Screen — Empty State (No Contacts, §13.8)

- [ ] Summary bar shows ₹0 for all three pills
- [ ] People section header is present
- [ ] Dashed-border placeholder tile below People header: 1pt dashed border, 12pt border-radius, transparent fill, "No contacts yet" at 50% opacity, ~56pt height
- [ ] Tags section header is present
- [ ] Same dashed placeholder tile under Tags: "No tags yet"
- [ ] FAB is standard circle (no label text)

### 1.6 Home Screen — Section Collapse / Expand

- [ ] Tap People section header → section animates closed (AnimatedSize, ~300ms smooth)
- [ ] When People section collapses, Tags section expands to fill the freed space
- [ ] Collapsed header right side shows "N open, N settled" in 12pt `generalText` at 60%
- [ ] Tap the same header again → section re-expands
- [ ] Collapse state does not persist after cold app restart (section is open by default on next launch)

### 1.7 Home Screen — Summary Bar Filter

- [ ] Tap "You Owe" pill → People section shows only people with negative balance; pill gets 2pt `primary` border ring
- [ ] While "You Owe" is active, Tags section shows only tags with negative net balance
- [ ] While filtered, section header count shows "(N of M people)" format
- [ ] While filtered, settled rows are hidden from the list
- [ ] Tap "Owed to You" pill → shows only people/tags you're owed
- [ ] Tap the currently active pill again → filter clears, all items return, border ring gone
- [ ] Tap "Net Balance" pill → same as above, filter clears
- [ ] No explicit "Clear filter" button exists anywhere

### 1.8 Home Screen — Loading State

- [ ] Skeleton shimmer rows visible while balances load
- [ ] Caption "Loading your balances..." appears below skeleton rows in 14pt, `generalText` at 60%, centred
- [ ] Shimmer animates base→highlight→base with ~1.2s cycle

### 1.9 Home Screen — Error State

- [ ] `error_outline_rounded` icon 48pt in `negative` colour centred on screen
- [ ] "Couldn't load your balances" in 16pt medium `generalText`
- [ ] "Check your connection and try again" in 14pt `generalText` at 60%
- [ ] "Try again" primary pill button centred below text

### 1.10 Full People List Screen (`/people/all`)

- [ ] AppBar title "People" with back arrow
- [ ] All person tiles listed (not capped at 5), sorted: outstanding descending by balance, then settled alphabetically
- [ ] Swipe-to-settle available on outstanding tiles (person with balance ≥ ₹0.01)
- [ ] "Settled (N)" collapsed row at the bottom; tapping it expands inline to reveal settled tiles
- [ ] FAB present (standard circle, no label)
- [ ] Loading: skeleton (3 rows) + "Loading your balances..."
- [ ] No swipe available on settled tiles

### 1.11 Full Tags List Screen (`/tags/all`)

- [ ] AppBar title "Tags" with back arrow
- [ ] All tag tiles listed, sorted outstanding descending then settled alphabetically
- [ ] No swipe gesture on any tag tile
- [ ] Long press on a tag tile opens context sheet (covered in §3 Gestures)
- [ ] "Settled (N)" collapsed row at bottom

### 1.12 Ledger Screen

- [ ] Summary bar: same 3-pill glass treatment as Home
- [ ] Filter chip row: "All" chip + one chip per tag + one chip per person, 8pt gaps, 16pt horizontal padding, 44pt bar height
- [ ] Filter chips use 32pt height, 16pt border-radius pills; inactive = `highlights` fill + `generalText` text; active = `primary` fill + `onPrimary` text
- [ ] Entry rows use V2 icon containers (44×44pt circle, 1pt border, 20pt icon coloured by direction)
- [ ] Expense tile icon: `receipt_rounded` in `negative` (you owe) or `positive` (owed to you)
- [ ] Settlement tile icon: `handshake_rounded` in `generalText`
- [ ] Month group headers present; 1pt border colour divider below each date header
- [ ] Tag dot appears next to tag name on each expense tile
- [ ] Ledger empty state: "No transactions yet" + "Add an expense to get started" sub-line + "Add expense" primary pill button
- [ ] Loading: "Loading your ledger..." below skeleton shimmer

### 1.13 Person Detail Screen

- [ ] AppBar title = person's name (17pt SemiBold), edit icon (pencil) on right at 60% opacity
- [ ] Balance card at top: GlassContainer full-width with 20pt corner radius, 20pt padding
- [ ] Balance card state A (outstanding): direction label (12pt, generalText 60%) + amount (28pt bold, `positive`/`negative`) + "Settle" glass pill button centred below
- [ ] Balance card state B (settled): `check_circle_outline_rounded` 28pt in `positive` + "All settled up" text (16pt medium, `positive`), no Settle button
- [ ] Phone row (when number exists): 52pt height, `phone_rounded` icon + phone number (16pt), 1pt divider below
- [ ] Phone row absent when no phone number recorded
- [ ] "Shared expenses" section header (18pt SemiBold) present
- [ ] Expense tiles: flat on background, V2 icon containers, direction-coloured for outstanding; `generalText` at 60% opacity for settled
- [ ] Settlement tiles: `handshake_rounded` icon, sub-label "Settled" or "Forgiven"
- [ ] Date-level grouping dividers present between date groups
- [ ] Empty state: centred receipt icon 48pt + "No shared expenses yet" (16pt medium)
- [ ] FAB is extended pill with label "Add expense" (not a plain circle)
- [ ] Loading: "Loading expenses..." below skeleton

### 1.14 Tag Detail Screen

- [ ] Balance header: GlassContainer top, tag-colour amount
- [ ] FAB: extended pill "Add expense" with this tag pre-fill context
- [ ] Member list: person tiles with monogram avatars showing per-person balance within this tag
- [ ] Long press on expense tile triggers context sheet (Edit / Duplicate / Delete / Cancel)
- [ ] Empty state: "No expenses for this tag yet" centred
- [ ] Loading: "Loading tag summary..." below skeleton

### 1.15 Expense Detail Screen

- [ ] Total card: GlassContainer full-width at top; amount 32pt bold `generalText`; date, paid-by, notes in 14pt stacked below
- [ ] Split rows: flat, icon container per person, name, share amount
- [ ] Split row status: "Outstanding" in `generalText` / "Settled" in `positive`
- [ ] Tags: horizontal chip row with coloured dots
- [ ] Delete button: text-only, `negative` colour, at bottom, 52pt tap area
- [ ] No long-press context menu on split rows (actions are via the AppBar edit icon or long-press in list views)

### 1.16 Add Expense — Step 1

- [ ] Amount input centred, 36pt bold, `primary` colour, currency symbol left of digits, 80pt tap area
- [ ] Description: V2 input field (surfaceElevated fill, 1pt border, floats label on focus, 52pt height)
- [ ] Paid By row: 52pt, icon container + "Paid by" label + selected name
- [ ] Split With row: 52pt, icon container + "Split with" label + "N people"
- [ ] Tag pill and Notes pill: equal width side by side, 8pt gap, secondary ghost pill style, 44pt height
- [ ] Tag pill shows "Tag" when empty; shows tag name + coloured dot when a tag is selected
- [ ] Notes pill shows "Notes" when empty; shows truncated note when set
- [ ] Tag picker opens as a bottom sheet (50% height, glass, drag handle)
- [ ] Notes sheet opens as a bottom sheet (50% height, glass, drag handle)
- [ ] "Next →" primary pill button full width at bottom, 52pt height
- [ ] Unsaved changes: after touching any field, tapping back shows "Discard changes?" sheet with "Discard" (negative) + "Keep editing" buttons

### 1.17 Add Expense — Step 2 (Split Detail)

- [ ] Amount display: 32pt bold, `primary`, centred, non-editable
- [ ] Split mode toggle: 3 equal-width pills ("%" / "₹" / "Shares"), 44pt height, 8pt gap
- [ ] Active mode pill: `primary` fill + `onPrimary` text; inactive: `highlights` fill + `generalText` text
- [ ] "Split equally" text button appears right-aligned below toggle, 14pt medium `primary`
- [ ] Person rows: 64pt minimum, monogram avatar + name (18pt medium) + input field (right, ~120pt)
- [ ] Input field border: 1pt `border` idle, 2pt `primary` when focused
- [ ] ₹ equivalent below input (12pt, generalText 60%) visible in % and Shares mode; hidden in ₹ mode
- [ ] Validation bar: full width, 48pt height
  - [ ] Valid state: `positiveLight` fill, green check icon, "Total: ₹X ✓" in `positive`
  - [ ] Under state: `highlights` fill, info icon, "Remaining: ₹X" in `generalText`
  - [ ] Over state: `negativeLight` fill, warning icon, "Over by ₹X" in `negative`
- [ ] Save button: primary pill, full width, 52pt, label "Save"
- [ ] Save button disabled (grey) when total is Over; enabled when Valid or Under
- [ ] Back arrow returns to Step 1 with no confirmation sheet
- [ ] Returning to Step 2 after going back restores exact split configuration (no data lost)

### 1.18 Record Settlement Screen

- [ ] Balance card: GlassContainer centred, same layout as Person Detail header
- [ ] Amount input: 36pt bold, same spec as Add Expense amount field
- [ ] Date field: 18pt text, 52pt minimum height
- [ ] Note field: 14pt, expands to 80pt when content added
- [ ] Confirm button: primary pill full width, 52pt
- [ ] Unsaved changes: after touching amount field, tapping back shows "Discard changes?" sheet
- [ ] Confirm button is pre-filled with person from context (no manual person selection needed when reached from Person Detail / Settle button)

### 1.19 Account Screen

- [ ] Profile hero: 160pt minimum height, radial gradient background
- [ ] Avatar: 80pt geometric or monogram circle, centred in hero
- [ ] Name: 20pt SemiBold below avatar, centred
- [ ] Phone: 14pt regular at 70% opacity below name
- [ ] Edit pencil icon top-right of hero at 60% opacity
- [ ] "Edit profile" row navigates to Edit Profile
- [ ] "Contacts" row navigates to Contacts list
- [ ] "Notification preferences" row navigates to Notifications prefs
- [ ] Dark mode toggle: inline `Switch` with `primary` active colour
- [ ] Divider (1pt) before "Sign out"
- [ ] Sign out: 52pt tap area, `negative` text + `logout_rounded` icon

### 1.20 Edit Profile Screen

- [ ] AppBar "Edit Profile", back arrow
- [ ] Hero at top identical to Account screen hero (160pt, avatar, name, phone)
- [ ] Display name: V2 input field pre-filled with current name
- [ ] Phone: read-only row with `phone_rounded` icon + current number + "Change" text button (14pt medium `primary`)
- [ ] Save button: primary pill, enabled only when display name differs from saved value; grey/disabled when unchanged
- [ ] Back with unsaved change: "Discard changes?" action sheet appears

### 1.21 Notification Preferences Screen

- [ ] AppBar "Notifications"
- [ ] Master toggle row: 56pt height, "All notifications" (18pt medium) + "Turn off to customise" sub-label (12pt, 60%) + Switch on right
- [ ] 1pt divider between master toggle and individual rows
- [ ] 4 individual preference rows (Expense added, Settlement recorded, Contact joined, Overdue reminders)
- [ ] Each row: 56pt, label + sub-label + Switch on right
- [ ] When master is ON: individual switches show ON but are greyed (opacity 0.4) and non-tappable
- [ ] When master is OFF: individual switches are interactive, each controls its own state
- [ ] Individual states persist; toggling master back ON does not erase individual states

### 1.22 Contacts List Screen (`/account/contacts`)

- [ ] AppBar "Contacts" + search icon on right
- [ ] Tap search icon → AppBar title replaced by inline search bar (surfaceElevated, 44pt, placeholder "Search contacts", "Cancel" right)
- [ ] Contact rows: 56pt, 44pt monogram circle + name (18pt medium) + phone (14pt, 60%) + optional balance pill trailing
- [ ] Balance pill: `positiveLight`/`negativeLight` fill, 12pt amount, 24pt height, 12pt border-radius
- [ ] Contacts sorted alphabetically by display name
- [ ] FAB: add icon, `primary` fill, navigates to `/contacts/new`
- [ ] Empty state: `person_add_rounded` 48pt icon + "No contacts yet" (16pt medium) + "Add someone to start splitting expenses" (14pt, 60%) + "Add contact" primary pill
- [ ] Loading: skeleton 3 rows + "Loading contacts..." caption

### 1.23 Add Contact Screen

- [ ] AppBar "Add Contact", back arrow
- [ ] "Full name" V2 input field, 52pt, required
- [ ] Phone: country code picker (80pt) + number field (remaining width), 52pt, phone keyboard
- [ ] "Add contact" primary pill, full width, 52pt
- [ ] Button disabled (grey) until name is non-empty AND phone has ≥6 digits
- [ ] Back after touching either field: "Discard changes?" sheet appears
- [ ] Back without touching fields: dismisses silently

### 1.24 Authentication Screens

- [ ] Background uses radial gradient matching app background
- [ ] Buttons use primary pill spec (28pt border-radius, 52pt height, `primary` fill)
- [ ] Input fields use V2 spec (surfaceElevated, floating label, 52pt)
- [ ] Error text appears in `negative` colour
- [ ] OTP screen: 6 separate input boxes (unchanged from V1)
- [ ] Welcome screen: app name 32pt bold `primary` + tagline 16pt `generalText` + "Get started" primary pill

---

## 2. Dark Mode Walkthrough

### 2.1 App Shell

- [ ] Background: deep purple `#1E1529` — not black, not navy, distinctly purple
- [ ] Bottom nav bar glass: dark translucent (`darkGlass` rgba fill)
- [ ] Bottom nav bar active tab: `darkHighlights` indicator pill behind icon, icon in `darkPrimary` (lighter purple)
- [ ] `darkAccent` yellow accent visible on selected filter chips (not purple like light mode)

### 2.2 Home Screen

- [ ] Summary pills: `darkGlass` fill, `darkGlassBorder` ring visible
- [ ] Amount colours: `darkPositive` neon green for owed-to-you, `darkNegative` neon coral for you-owe
- [ ] `overdueAmber` label in dark mode uses `darkOverdueAmber` `#FBB040` (warm yellow)
- [ ] Monogram avatars maintain their pastel fill colours (same palette, no dark-mode inversion)
- [ ] Tag icon containers: tag colour at 15% opacity on dark surface — still discernible
- [ ] "All settled up" banner in dark mode: still `positiveLight` fill or a dark-appropriate tint, green text visible

### 2.3 Person Detail Screen

- [ ] Balance card uses `darkGlass` fill, `darkGlassBorder` ring
- [ ] Outstanding amount in `darkPositive` or `darkNegative`
- [ ] "All settled up" state: green check icon + text legible on dark surface

### 2.4 Add Expense / Split Detail

- [ ] Amount input text: `darkGeneralText` `#EDE6F8`
- [ ] Input field borders: `darkBorder` `#4A3868` idle, `darkPrimary` focused
- [ ] Split mode toggle: active pill uses `darkPrimary` fill (not yellow accent — yellow is chips only)
- [ ] Validation bar states readable on dark surface

### 2.5 Account Screen

- [ ] Hero gradient uses dark-mode variant (deep purple tones)
- [ ] Dark mode toggle Switch shows as ON with `darkPrimary` active colour

### 2.6 Ledger Screen

- [ ] Filter chips: selected state uses `darkAccent` yellow fill + `darkSurface` text (not `darkPrimary`)
- [ ] Unselected chips use `darkHighlights` fill

### 2.7 Bottom Sheets (dark mode)

- [ ] Sheet surface uses `darkGlass` fill
- [ ] Drag handle colour uses `darkBorder` or similar muted pill

---

## 3. Gesture Verification

### 3.1 Swipe-to-Settle — Person Tiles

- [ ] Swipe left on a person tile with outstanding balance → `primary`-coloured "Settle" action button slides in from right (iOS Mail pattern)
- [ ] Reveal animation has rubber-band/elastic feel (~200ms)
- [ ] Tapping the revealed "Settle" button navigates to Record Settlement with that person pre-filled
- [ ] Swiping back right (or tapping outside) dismisses the swipe reveal
- [ ] Settled person tiles: swipe left produces no reveal (gesture is disabled on settled tiles)
- [ ] Swipe available on Full People List screen (`/people/all`) on outstanding tiles — same behaviour

### 3.2 Long Press — Person Tile

- [ ] Long press on a person tile (Home or `/people/all`) → bottom action sheet appears with exactly 4 items:
  - [ ] "Edit contact" → navigates to person edit flow
  - [ ] "Settle now" → navigates to Record Settlement pre-filled with this person
  - [ ] "Record new expense" → navigates to Add Expense with this person in Split With
  - [ ] "Cancel" → dismisses sheet
- [ ] Sheet has glass fill, 28pt top corner radius, drag handle visible

### 3.3 Long Press — Tag Tile

- [ ] Long press on a tag tile (Home or `/tags/all`) → bottom action sheet with exactly 3 items:
  - [ ] "Record expense" → navigates to Add Expense with this tag pre-selected
  - [ ] "Edit tag name" → opens a bottom sheet with a single pre-filled V2 input field + "Save" primary pill
  - [ ] "Cancel" → dismisses sheet
- [ ] No swipe gesture on tag tiles (none revealed when swiped)

### 3.4 Long Press — Expense Tile (Ledger & Person Detail)

- [ ] Long press on expense tile in Ledger → bottom action sheet with exactly 4 items:
  - [ ] "Edit" → navigates to Edit Expense (pre-filled)
  - [ ] "Duplicate" → creates copy with today's date, same people + amounts → navigates to Edit Expense pre-filled for review
  - [ ] "Delete" → triggers delete confirmation sheet (see §3.5)
  - [ ] "Cancel" → dismisses
- [ ] Long press on expense tile in Person Detail → same 4-item sheet
- [ ] Long press does not appear on settlement tiles (handshake rows)

### 3.5 Delete Confirmation Sheet

- [ ] Delete confirmation is a bottom action sheet (not an AlertDialog)
- [ ] Sheet title: "Delete expense?" — 16pt SemiBold, `generalText`
- [ ] Sheet body: "This can't be undone." — 14pt regular, `generalText` at 60%
- [ ] "Delete expense" button in `negative` colour
- [ ] "Cancel" button in `generalText`
- [ ] No intermediate step — sheet IS the confirmation

### 3.6 Edit Tag Name Sheet

- [ ] Sheet opened from long press → "Edit tag name" action
- [ ] Single V2 input field pre-filled with current tag name
- [ ] "Save" primary pill button below the field
- [ ] Drag down or drag handle tap dismisses the sheet
- [ ] If name is unchanged and Save is tapped, sheet dismisses silently (no confirmation)
- [ ] If name changed and back/drag-dismiss: "Discard changes?" sheet appears

### 3.7 Pull-to-Refresh

- [ ] Pull-to-refresh works on Home screen — indicator colour is `primary` purple
- [ ] Pull-to-refresh works on Ledger screen
- [ ] Pull-to-refresh works on Person Detail screen
- [ ] Pull-to-refresh works on Tag Detail screen
- [ ] Pull-to-refresh works on Contacts list screen

### 3.8 Tab Double-Tap Behaviour

- [ ] Navigate Home → Person Detail → Expense Detail; double-tap Home tab → pops all the way back to Home root
- [ ] On Home tab at root with list scrolled down → double-tap Home tab → list scrolls back to top with animation
- [ ] Pop-to-root happens before scroll-to-top (never both at once)

---

## 4. Animation Verification

### 4.1 Page Push / Pop Transition

- [ ] Tapping into a detail screen (e.g. person tile → Person Detail): shared-axis Z forward — screen scales 0.92→1.0 with fade overlay, ~280ms
- [ ] Tapping back (AppBar back arrow or swipe-back gesture): shared-axis Z reverse, ~220ms, `easeInCubic`
- [ ] Transition feels smooth at 60 fps — no jank or white flash

### 4.2 Tab Switch Transition

- [ ] Switching between Home → Ledger → Account tabs: lateral slide (shared-axis X), ~250ms, `easeInOut`
- [ ] Slide direction is correct: tapping a tab to the right slides content in from the right

### 4.3 Bottom Sheet Spring

- [ ] Any bottom sheet (action sheet, tag picker, notes sheet) springs up from the bottom with spring physics (~380ms)
- [ ] Sheet has elastic overshoot feel rather than linear slide
- [ ] Dragging sheet down and releasing: sheet snaps closed with spring feel

### 4.4 Button Press Scale

- [ ] Tap and hold a primary pill button → button scales down to ~0.95 visibly
- [ ] Releasing finger → button springs back to 1.0 (spring release, not linear)
- [ ] Scale animation duration: ~120ms press, spring release

### 4.5 Filter Chip Fade

- [ ] Tap an unselected filter chip → background fades from `highlights` to `primary` (~180ms)
- [ ] Tap the active filter chip to deselect → background fades from `primary` back to `highlights` (~180ms)
- [ ] No abrupt colour jump — transition is a smooth fade

### 4.6 Split Mode Toggle

- [ ] Tap a different split mode pill → fill colour fades between `highlights` and `primary` (~180ms)
- [ ] Pill scale: briefly 0.97 on press
- [ ] Haptic fires on change (§5 Haptics section)

### 4.7 Section Collapse Animation

- [ ] Tap section header to collapse → tiles animate out via AnimatedSize, ~300ms, `easeInOutCubic`
- [ ] The other section simultaneously expands to fill freed space
- [ ] No layout jump or flicker during the transition

### 4.8 Staggered List Entrance

- [ ] When data loads and the list first renders, items slide in from the bottom with a 40ms stagger between each row
- [ ] Each item fade + slide takes ~220ms
- [ ] First item animates first; subsequent items follow with 40ms delay each

### 4.9 Success Confirmation

- [ ] After tapping "Save" on Add Expense (valid state): primary button briefly scales 1.0→1.06→1.0 (~200ms)
- [ ] After tapping "Confirm" on Settlement: same pulse animation on the button

### 4.10 Error Shake

- [ ] Trigger a validation error (e.g. submit Split Detail with total Over limit): input area or save button shakes horizontally ±6pt, 3 cycles, ~300ms total
- [ ] Shake motion is smooth oscillation, not a single jerk

---

## 5. Haptics Verification

*All items require physical device ([phys]) — haptics do not fire in simulator.*

- [ ] **[phys]** Tap "Save" on Add Expense → medium impact fires on button press
- [ ] **[phys]** Tap "Confirm" on Settlement → medium impact fires
- [ ] **[phys]** Tap "Add contact" on Add Contact screen → medium impact fires
- [ ] **[phys]** Tap any bottom nav tab → `selectionClick` fires regardless of whether it changes tabs
- [ ] **[phys]** Swipe person tile to the settle threshold (action button fully revealed) → medium impact fires at the reveal threshold, not at swipe start
- [ ] **[phys]** Tap a person tile to navigate → `selectionClick` fires
- [ ] **[phys]** Tap an expense tile to navigate → `selectionClick` fires
- [ ] **[phys]** Confirm delete in the delete action sheet → heavy impact fires
- [ ] **[phys]** Trigger validation failure (e.g. amount input format error) → vibrate fires
- [ ] **[phys]** Change split mode (tap "%" / "₹" / "Shares" pill) → `selectionClick` fires
- [ ] **[phys]** Tap FAB → medium impact fires
- [ ] **[phys]** Tap "Split equally" text button → `selectionClick` fires

---

## 6. Action Sheet Contents

### 6.1 Person Tile Long-Press Sheet

- [ ] Sheet shows exactly 3 action items + Cancel (4 total rows)
- [ ] Actions listed top to bottom: "Edit contact", "Settle now", "Record new expense"
- [ ] "Cancel" is the last row
- [ ] No icon prefix on action rows (text only, or confirm icon treatment matches other sheets)
- [ ] Sheet glass fill, 28pt top corners, drag handle visible

### 6.2 Tag Tile Long-Press Sheet

- [ ] Sheet shows exactly 2 action items + Cancel (3 total rows)
- [ ] Actions listed: "Record expense", "Edit tag name"
- [ ] "Cancel" last row
- [ ] Tapping "Edit tag name" dismisses this sheet and opens the edit-name input sheet

### 6.3 Expense Tile Long-Press Sheet

- [ ] Sheet shows exactly 3 action items + Cancel (4 total rows)
- [ ] Actions listed: "Edit", "Duplicate", "Delete"
- [ ] "Delete" is visually destructive — appears in `negative` colour or with a warning style
- [ ] "Cancel" last row

### 6.4 Delete Expense Confirmation Sheet

- [ ] This is a separate sheet triggered by tapping "Delete" in §6.3
- [ ] Title: "Delete expense?" (16pt SemiBold)
- [ ] Body: "This can't be undone." (14pt, 60% opacity)
- [ ] "Delete expense" button in `negative` red
- [ ] "Cancel" button in `generalText`
- [ ] No "back" step — this sheet IS the final confirmation

### 6.5 Discard Changes Confirmation Sheet

- [ ] Triggered on: Add Expense back with any field touched, Edit Expense back with any change, Settlement back after touching amount, Edit Profile back with name changed, Add Contact back with any field touched, Edit tag name back with name changed
- [ ] Title: "Discard changes?"
- [ ] Body: "Your edits won't be saved."
- [ ] "Discard" button — 18pt medium, `negative` (destructive)
- [ ] "Keep editing" button — 18pt regular, `generalText`
- [ ] Tapping "Keep editing" dismisses the sheet and returns to the form (no navigation)
- [ ] Tapping "Discard" dismisses the form and navigates back
- [ ] NOT triggered on: Split Detail back (no unsaved changes), Edit tag name when name is unchanged

---

## 7. Keyboard Verification

### 7.1 Add Expense — Step 1

- [ ] Tap amount input → numeric keyboard appears, content scrolls up, "Next →" button stays visible above keyboard
- [ ] Tap description field → keyboard appears, "Next →" button stays above keyboard
- [ ] Tap on background (non-interactive area) → keyboard dismisses
- [ ] "Next →" button is never obscured by the keyboard at any point

### 7.2 Add Expense — Step 2 (Split Detail)

- [ ] Tap any person amount input → keyboard appears
- [ ] Sticky validation bar + Save button remain pinned just above the keyboard
- [ ] Person list is scrollable above the sticky bar while keyboard is open
- [ ] Split mode toggle and "Split equally" may scroll off screen top — that is expected behaviour
- [ ] Save button never moves behind the keyboard
- [ ] Tap on background → keyboard dismisses

### 7.3 Record Settlement Screen

- [ ] Tap amount input → keyboard appears, Confirm button pins above keyboard
- [ ] Confirm button is never obscured by the keyboard

### 7.4 Edit Profile Screen

- [ ] Tap display name field → keyboard appears, Save button stays visible above keyboard
- [ ] Tap on background → keyboard dismisses

### 7.5 Add Contact Screen

- [ ] Tap name field → keyboard appears, "Add contact" button stays above keyboard
- [ ] Tap phone field → numeric keyboard appears, "Add contact" button stays above keyboard
- [ ] Tap on background → keyboard dismisses

### 7.6 Contacts Search

- [ ] Tap search icon on Contacts AppBar → inline search bar appears with cursor focused
- [ ] Keyboard appears immediately
- [ ] FAB remains visible above keyboard while searching
- [ ] Tap "Cancel" → search bar collapses, query clears, keyboard dismisses

### 7.7 Edit Tag Name Sheet

- [ ] Sheet opens → tag name field is auto-focused, keyboard appears
- [ ] "Save" button is above the keyboard inside the sheet

### 7.8 Authentication — Enter Phone

- [ ] Phone number field → numeric keyboard appears
- [ ] "Send code" button stays above keyboard

### 7.9 Authentication — OTP Verify

- [ ] First OTP box auto-focused on screen open → numeric keyboard
- [ ] Paste full 6-digit code fills all boxes
- [ ] All 6 boxes visible above keyboard on iPhone SE (verify on SE 3rd gen)

---

## 8. Edge Cases

### 8.1 iPhone SE 3rd Gen (667pt height, no Dynamic Island)

- [ ] App launches without overflow on 667pt-height screen
- [ ] Home screen: summary bar pills + section headers + at least 2 tiles visible without scrolling
- [ ] Add Expense Step 1: all fields accessible by scrolling; "Next →" button not clipped
- [ ] Add Expense Step 2 with keyboard open: sticky bar + Save button visible, not obscured
- [ ] Settlement screen with keyboard: Confirm button above keyboard
- [ ] Account hero (160pt): does not overflow or clip on 667pt screen
- [ ] OTP screen: all 6 boxes + keyboard simultaneously visible without overflow
- [ ] Bottom sheet (50% screen height ≈ 333pt on SE): drag handle + content + Save button fit within sheet, no overflow

### 8.2 Very Long Names

- [ ] Person tile with a 30+ character name: name truncates to 2 lines with ellipsis, does not overflow into amount column
- [ ] Tag tile with a very long tag name: truncates with ellipsis, amount column still right-aligned
- [ ] Person Detail AppBar with very long name: title truncates with ellipsis (or AppBar title clips correctly)
- [ ] Monogram avatar for a single-word long name: shows first letter only (not garbled)
- [ ] Monogram avatar for "John Michael Doe Lastname": shows "JM" (first two initials only, max 2)
- [ ] Contact row in Contacts list with 40+ char name: ellipsis on one line, phone below

### 8.3 Zero / Tiny Balances

- [ ] Person with ₹0.00 balance: shows "Settled" pill (not ₹0.00 amount), swipe-to-settle is disabled
- [ ] Person with ₹0.01 balance: shows amount in direction colour, swipe-to-settle IS available
- [ ] Summary bar when all balances are zero: all three pills show ₹0, no filter interaction needed
- [ ] Tag with ₹0.00 balance: appears in Settled row, not in active list

### 8.4 No-Contacts Empty State Navigation

- [ ] Fresh account (no contacts): tapping "See all" on People section from Home navigates to `/people/all` which shows the empty state ("No contacts yet" centred)
- [ ] Tapping FAB on empty Home screen navigates to Add Expense (even with no contacts)
- [ ] On Add Expense with no contacts, Split With picker shows "Add new contact" row as the only non-self option

### 8.5 Tag Colour Consistency

- [ ] Create a tag named "Food": it gets a specific colour from the palette
- [ ] The same tag "Food" shows the same colour on Home tile, Ledger chip, and expense inline chip
- [ ] Create two tags with different names: they get different colours (hash distribution working)

### 8.6 Avatar Colour Consistency

- [ ] Person "Alice Smith" monogram circle is the same pastel colour on Home tile, Person Detail header, Split Detail row, and Contacts list row
- [ ] Two people with different names get different avatar colours

### 8.7 Dark Mode Toggle Persistence

- [ ] Toggle dark mode ON in Account screen → app switches to dark
- [ ] Navigate away, navigate back → dark mode persists
- [ ] Kill and relaunch app → dark mode preference persists (not reset to light on restart)

### 8.8 Realtime Updates

- [ ] Add an expense from a second device/session → Home balance updates without manual pull-to-refresh
- [ ] Record a settlement → Person Detail balance card updates within a few seconds
- [ ] Pull-to-refresh on Home as a manual backup: spinner appears and list refreshes

### 8.9 Background Colour Accuracy

- [ ] On a physical device with True Tone and Night Shift OFF: `#F9F2D0` reads as cream, not yellow
- [ ] If it reads as yellow on device, note for spec adjustment to `#FBF5DA` (§1.4)

### 8.10 Navigation — Contacts Redirect

- [ ] Any deep link or nav call to `/contacts/:id` correctly redirects to `/person/:id` with the same ID
- [ ] No 404 / "Route not found" error for old `/contacts/:id` paths

---

*End of checklist.*
