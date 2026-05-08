This document has the list of UI changes that need to be made in the first version of the product. It is divided into sections based on the different screens where things appear.

# Layout

## General
- Top bar with Logo and Name: 7.5% of height
    - Logo: 90% of bar height as diameter
    - Text: Size 30 or 32, depending on spacing

- Bottom Nav: 7.5% of height
    - Icon: 65% of the bar height as height
    - Text: 18 or 20, depending on spacing

- Summary Bar: 12.5% of height
    - Count: 3 (Net Balance, To Pay, To Receive)
    - Shape: Square with rounded edges
    - Header text: 18 or 20
    - Value text: 30 or 32
    - Spacing between icons or squares: 7.5% of width
    - Presense: Home, Ledger tabs

## Home

- People section: 30% of height
    - Header: 18 or 20 ("People")
    - Collapsible section by clicking on the header bar (can indicate with a toggle list)
    - Expandable via "See all" or closing Tags section
    - People Item: 6% of height
        - Icon: 15% of width (left aligned)
        - Icon border: thin border
        - Name: 15% of width (left aligned)
        - Name text: 18 or 20 (auto wrapped, overflow with ... after 2 lines)
        - Amount: 50% of width (right aligned)
        - Amount text: 24 or 28
        - Amount text colour: Green if To Receive, Red if To Pay
        - Amount indicator: "To Pay" or "To Receive" in 14 or 16
        - Amount indicator placement: Above amount, right aligned
        - Tag (optional): Tag name in 14 or 16
        - Tag placement: Below name, left aligned
        - Days since overdue: [days]d in 14 or 16
        - Days since overdue placement: Below name, after tag (if present), left aligned
    - Settled People:
        - Size: 18 or 20 (Settled People (count))
        - Collapsed list; same people item structure as above

- Tags section: 30% of height
    - Header: 18 or 20 ("Tags")
    - Collapsible section by clicking on the header bar (can indicate with a toggle list)
    - Expandable via "See all" or closing People section
    - Tag Item: 6% of height
        - Icon: 15% of width (left aligned)
        - Icon border: thin border
        - Name: 15% of width (left aligned)
        - Name text: 18 or 20 (auto wrapped, overflow with ... after 2 lines)
        - Amount: 50% of width (right aligned)
        - Amount text: 24 or 28
        - Amount text colour: Green if To Receive, Red if To Pay
        - Amount indicator: "Net To Pay" or "Net To Receive" in 14 or 16
        - Amount indicator placement: Above amount, right aligned
        - Days since overdue: [days]d in 14 or 16
        - Days since overdue placement: Below name, left aligned
    - Settled Tags:
        - Size: 18 or 20 (Settled Groups (count))
        - Collapsed list; same people item structure as above




# Colours

## Light Mode

- Background colour: #FEFBF0
- Standouts: #61428A
- General Text: #383E40
- Text on dark backgrounds: #FEFBF0
- Positive Amount Text: #5A9E5D
- Negative Amount Text: #D45248
- Highlights: #DFD9E8



### General

- Top Bar: 
    - Icon Colour: Standouts
    - Text: Standouts
    - Background: Background colour

- Bottom Nav: 
    - Icon colour: Standouts
    - Icon text colour: General Text
    - Tab highlight colour: Highlights
    - Background: Background colour, with some tint that comes naturally with Material V3

### Home screen
- Section Headers (People, Tags): General Text
- People Item:
    - All text: General text
    - Amount text: Green if To Receive, Red if To Pay
    - Icon background colour: Highlights
    - Icon outline and border: Standouts
- Tag Item:
    - All text: General text
    - Amount text: Green if To Receive, Red if To Pay
    - Icon background colour: Highlights
    - Icon outline and border: Standouts


---

## Minimum Height Requirements

All percentage-based heights have a minimum absolute value. At render time use whichever is larger (`max(percentage × screenHeight, minimum)`). This protects readability on smaller devices — iPhone SE is 667pt tall, so 6% of height = 40pt, which is below the 44pt Apple tap-target minimum.

| Component | % of height | Minimum |
|---|---|---|
| Top bar | 7.5% | 52pt |
| Bottom nav | 7.5% | 52pt |
| Summary bar | 12.5% | 80pt |
| Section header row | — | 44pt |
| List row (People, Tags, Ledger, Contacts) | 6% | 52pt |
| Filter chip bar | — | 44pt |
| Input field row | — | 52pt |
| Primary action button | — | 52pt |

---

## Ledger

- Summary Bar: same spec as Home (see General)
- Filter bar: horizontal scrollable chip row below summary bar
    - Height: 44pt minimum
    - Chips: "All", one per tag name, one per person name
    - Chip text: 14 or 16
    - Chip spacing: 8pt
    - Horizontal padding: 16pt
- Month section divider: 44pt minimum
    - Label: "Month Year" (e.g. "May 2026"), 14 or 16, General Text
- Ledger Entry Row: 6% of height, minimum 52pt
    - Description: 18 or 20, left aligned, overflow ... after 1 line
    - Direction label: "You paid" / "They paid" / "Settlement" in 14 or 16, below description
    - Tag (optional): 14 or 16, below direction label
    - Date: 14 or 16, right aligned, top
    - Amount: 24 or 28, right aligned, below date
    - Amount colour: Positive if they owe you, Negative if you owe them

---

## Expense Detail

- AppBar: expense description (18 or 20), edit icon right
- Total card: full width, top of body
    - Total amount: 30 or 32
    - Date: 14 or 16, below amount
    - Paid by: 14 or 16, below date ("Paid by [Name]")
    - Notes (if present): 14 or 16, below paid by
- Split section header: 44pt minimum, "Split" label 18 or 20
- Split row per person: 6% of height, minimum 52pt
    - Icon: same spec as People Item icon
    - Name: 18 or 20
    - Share amount: 24 or 28, right aligned
    - Status: "Settled" or "Outstanding" in 14 or 16, below share amount, right aligned
- Tags: horizontal chip row, 14 or 16 per chip, chip height 28pt minimum
- Delete button: text only, bottom of screen, 52pt minimum, Negative colour

---

## Add / Edit Expense

- Amount input: centred, 36 or 40 text size
    - Currency symbol: 24 or 28, left of digits
    - Tap area: 80pt minimum height
- Description field: 18 or 20, full width, 52pt minimum
- Paid By row: 6% of height, minimum 52pt
    - Label icon + "Paid by": 18 or 20
    - Value (selected person): 18 or 20, right aligned
- Split With row: 6% of height, minimum 52pt
    - Label icon + "Split with": 18 or 20
    - Value: "Add people" or "N people", right aligned
- Tag + Notes row: 44pt minimum, side by side
    - Tag chips: 14 or 16, chip height 28pt minimum
    - Notes toggle button: same height as tag row
- Notes field (when expanded): 14 or 16, minimum 80pt height
- Save / Update button: full width, 52pt minimum, 18 or 20 text

---

## Split Detail (sub-screen inside Add / Edit Expense)

- Per-person row: 6% of height, minimum 52pt
    - Checkbox: left aligned
    - Name: 18 or 20
    - Amount: 24 or 28, right aligned
- "Split equally" toggle row: 44pt minimum, 18 or 20 label
- Running total / validation label: 14 or 16, below list
    - Shows remaining unallocated amount

---

## Settlement / Record Settlement

- Balance card: centred, same shape as Summary Bar squares
    - Person name: 18 or 20
    - Direction: "owes you" / "you owe" in 14 or 16
    - Amount: 30 or 32
- Amount input: same spec as Add Expense amount input
- Date field: 18 or 20, full width, 52pt minimum
- Note field: 14 or 16, minimum 80pt height when expanded
- Confirm button: full width, 52pt minimum, 18 or 20 text

---

## Account

- Profile header: 15% of height, minimum 100pt
    - Avatar: 60pt diameter
    - Name: 20 or 24
    - Phone: 14 or 16, below name
    - Edit icon: top right
- Section header row: 44pt minimum, 14 or 16 label
- Setting row: 52pt minimum, 18 or 20 label
    - Toggle (theme, notifications): right aligned
- Sign out row: 52pt minimum, 18 or 20

---

## Contacts

- Search bar: 44pt minimum, 14 or 16 text
- Contact row: 6% of height, minimum 52pt
    - Icon: same spec as People Item icon
    - Name: 18 or 20
    - Phone: 14 or 16, below name
    - Balance (if any): 18 or 20, right aligned
- Add contact FAB: same spec as main FAB

---

## Add Contact

- Name field: 18 or 20, full width, 52pt minimum
- Phone field: 18 or 20, 52pt minimum
    - Country code picker: left of field, same height
- Save button: full width, 52pt minimum, 18 or 20 text

---

## Contact Detail / Person Detail

- Balance summary card: top of screen, same shape as Summary Bar
    - Net balance: 30 or 32
    - Direction label: "owes you" / "you owe" in 14 or 16
- Settle button: full width below card, 52pt minimum, 18 or 20 text
- Expense history header: 44pt minimum, "Shared expenses" in 18 or 20
- Expense row: 6% of height, minimum 52pt
    - Description: 18 or 20
    - Date: 14 or 16, below description
    - Your share: 24 or 28, right aligned
    - Status: "Settled" / "Outstanding" in 14 or 16, right aligned, below share

---

## Tag Detail

- Tag name header: 18 or 20, in AppBar
- Net balance card: same shape as Summary Bar squares
    - Net amount: 30 or 32
    - Direction label: 14 or 16
- Members section header: 44pt minimum, 18 or 20
- Member row: same spec as People Item (6% height, minimum 52pt)
- Expense list section: same spec as Contact Detail expense rows
- Settle All button: full width, 52pt minimum

---

## Auth — Welcome

- Logo: centred, 20% of screen height as diameter
- App name: 30 or 32, centred, below logo
- Tagline: 16 or 18, centred, below name
- Get Started button: full width, 52pt minimum, 18 or 20 text, positioned at bottom 10% of screen

---

## Auth — Phone Entry

- Instruction text: 18 or 20, centred, top third of screen
- Input row: 52pt minimum
    - Country code picker: fixed width left portion, 18 or 20
    - Phone number field: fills remaining width, 18 or 20
- Error text: 14 or 16, below input row
- Next button: full width, 52pt minimum, 18 or 20 text

---

## Auth — OTP Verification

- Instruction text: 16 or 18, centred, shows masked phone number
- 6-box OTP input: centred
    - Box: equal width, minimum 44 × 44pt per box, spaced 8pt apart
    - Text inside box: 24 or 28
    - Active box border: 2pt
    - Inactive box border: 1pt
- Resend link: 14 or 16, centred, below input
- Verify button: full width, 52pt minimum, 18 or 20 text

---

## Auth — Onboarding (Name Entry)

- Instruction text: 18 or 20, centred
- Name field: 18 or 20, full width, 52pt minimum
- Continue button: full width, 52pt minimum, 18 or 20 text

---

# Colours (continued)

## Light Mode — remaining components and screens

### Summary Bar
- Card background: Highlights
- Card border: Standouts
- Header text colour: General Text
- Value text colour: General Text
- Net Balance card accent: General Text
- To Pay card accent: Negative colour
- To Receive card accent: Positive colour

### Settled Items (People / Tags)
- All text: General Text
- Amount: General Text (no green/red; balance is zero)
- Icon background: Highlights
- Icon border: Standouts

### Ledger Screen
- Filter chip (unselected): background Highlights, text General Text
- Filter chip (selected): background Standouts, text Text on dark backgrounds
- Month divider background: Background colour
- Month divider text: General Text
- Entry amount — Positive: Positive colour
- Entry amount — Negative: Negative colour
- Reversed / deleted entry text: General text

### Expense Detail
- Total card background: Highlights
- Total amount text: General Text
- Settled status text: Positive colour
- Outstanding status text: Positive colour if To Receive, Negative colour if To Pay
- Delete button: Negative colour

### Add / Edit Expense
- Amount text: Standouts
- Active field border / underline: Standouts
- Inactive field border: Highlight
- Save button background: Standouts
- Save button text: Text on dark backgrounds
- Error / validation text: Negative colour
- Tag chip (unselected): background Highlights, text General Text
- Tag chip (selected): background Standouts, text Text on dark backgrounds

### Settlement / Record Settlement
- Balance card background: Highlights
- Balance amount — Positive: Positive colour
- Balance amount — Negative: Negative colour
- Confirm button background: Standouts
- Confirm button text: Text on dark backgrounds

### Account Screen
- Profile header background: Highlights
- Avatar background: Highlights
- Avatar border: Standouts
- Section header text: General Text
- Toggle active colour: Standouts
- Sign out text and icon: Negative colour

### Contacts
- Name text: General Text
- Phone text: General Text
- Balance — Positive: Positive colour
- Balance — Negative: Negative colour

### Contact Detail / Person Detail
- Balance card background: Highlights
- Balance amount: Positive or Negative colour
- Settle button background: Standouts
- Settle button text: Text on dark backgrounds
- Expense amount: General Text
- Settled status: Positive colour
- Outstanding status: General Text

### Tag Detail
- Same as Contact Detail / Person Detail for shared components
- Settle All button background: Standouts
- Settle All button text: Text on dark backgrounds

### Auth — Welcome
- App name text: Standouts
- Tagline text: General Text
- Get Started button background: Standouts
- Get Started button text: Text on dark backgrounds

### Auth — Phone Entry / OTP / Onboarding
- Instruction text: General Text
- Active field border: Standouts
- Inactive field border: Highlights
- Active OTP box border: Standouts
- Inactive OTP box border: Highlights
- Error text: Negative colour
- Primary button background: Standouts
- Primary button text: Text on dark backgrounds
- Resend / secondary link: Standouts