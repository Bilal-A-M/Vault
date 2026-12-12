---
name: Vault
description: A shared savings tracker for two, finished like a black metal card.
colors:
  platinum: "#D9DDE3"
  progress-lime: "#C8F06A"
  platinum-bright: "#F5F6F8"
  platinum-deep: "#C6CBD3"
  on-platinum: "#0E0F12"
  vault-black: "#09090B"
  graphite-card: "#121215"
  graphite-raised: "#1C1C21"
  text-primary: "#F3F4F6"
  text-secondary: "#A3A7AE"
  text-tertiary: "#8B8F97"
  bilal-sky: "#8FD3E0"
  bilal-sky-deep: "#5B8FD9"
  hiba-rose: "#E9B3B9"
  hiba-rose-deep: "#C9789A"
  light-paper: "#F4F5F7"
  light-ink: "#141416"
  light-secondary: "#5A5F68"
  light-graphite: "#4A5260"
  system-green: "#30D158"
  system-red: "#FF453A"
typography:
  money-hero:
    fontFamily: "Sora, Inter, sans-serif"
    fontSize: "50px"
    fontWeight: 500
    lineHeight: 1.05
    letterSpacing: "-1.8px"
    fontFeature: "tnum"
  money-row:
    fontFamily: "Sora, Inter, sans-serif"
    fontSize: "17px"
    fontWeight: 500
    fontFeature: "tnum"
  large-title:
    fontFamily: "SF Pro Display, -apple-system, sans-serif"
    fontSize: "34px"
    fontWeight: 700
    lineHeight: 1.15
  title:
    fontFamily: "SF Pro Display, -apple-system, sans-serif"
    fontSize: "22px"
    fontWeight: 700
  headline:
    fontFamily: "SF Pro Text, -apple-system, sans-serif"
    fontSize: "17px"
    fontWeight: 600
  body:
    fontFamily: "SF Pro Text, -apple-system, sans-serif"
    fontSize: "17px"
    fontWeight: 400
  subhead:
    fontFamily: "SF Pro Text, -apple-system, sans-serif"
    fontSize: "15px"
    fontWeight: 400
  footnote:
    fontFamily: "SF Pro Text, -apple-system, sans-serif"
    fontSize: "13px"
    fontWeight: 400
  label:
    fontFamily: "SF Pro Text, -apple-system, sans-serif"
    fontSize: "11px"
    fontWeight: 500
rounded:
  tag: "6px"
  segmented: "9px"
  grouped-list: "12px"
  button: "15px"
  pill: "18px"
  card: "22px"
  hero: "26px"
  full: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  card: "18px"
  page: "20px"
  hero: "22px"
  section: "24px"
components:
  button-primary:
    backgroundColor: "{colors.platinum}"
    textColor: "{colors.on-platinum}"
    typography: "{typography.headline}"
    rounded: "{rounded.button}"
    height: "54px"
  button-icon-add:
    backgroundColor: "{colors.platinum}"
    textColor: "{colors.on-platinum}"
    rounded: "{rounded.full}"
    size: "36px"
  card:
    backgroundColor: "{colors.graphite-card}"
    rounded: "{rounded.card}"
    padding: "{spacing.card}"
  list-row:
    backgroundColor: "{colors.graphite-card}"
    textColor: "{colors.text-primary}"
    typography: "{typography.body}"
    padding: "12px 0"
  chip:
    backgroundColor: "{colors.graphite-raised}"
    textColor: "{colors.text-primary}"
    typography: "{typography.subhead}"
    rounded: "{rounded.pill}"
    height: "36px"
  chip-selected:
    backgroundColor: "{colors.text-primary}"
    textColor: "{colors.vault-black}"
    rounded: "{rounded.pill}"
    height: "36px"
  milestone-badge:
    backgroundColor: "{colors.platinum}"
    textColor: "{colors.on-platinum}"
    typography: "{typography.footnote}"
    rounded: "{rounded.full}"
  tab-bar-item:
    textColor: "{colors.text-tertiary}"
    typography: "{typography.label}"
  tab-bar-item-selected:
    textColor: "{colors.text-primary}"
    typography: "{typography.label}"
---

# Design System: Vault

## Overview

**Creative North Star: "The Black Card"**

Vault is finished like a premium black metal card: brushed graphite, a fine
platinum edge, and nothing on it that does not need to be there. It is a
private ledger for two people, so the tone is calm, exact and quietly
confident. The interface is dark first, built from standard iPhone parts
(large titles, a labelled tab bar, grouped lists, segmented controls,
switches, swipe actions), and lets the material and the numbers carry the
character instead of decoration.

Colour is rationed. The app itself is black, white and platinum; the only
saturated colours belong to the two people who use it, sky for Bilal and rose
for Hiba, so who contributed what is readable at a glance. Moments of
progress (a milestone passed, a goal reached) are marked quietly in place and
celebrated in full only once.

Rejected along the way, by the user: champagne gold as the accent, ambient
colour glows, glass/frosted cards, gradient text, a custom floating tab bar,
and the brushed-metal hero panel (December 2026: it clashed with the flat
cards around it, so the hero became the vault dial).

**Key Characteristics:**
- Dark-first, near-black ground with graphite cards and hairline edges.
- One neutral accent (platinum) for actions and progress; graphite in light mode.
- Two person colours, used only for people and their data.
- Money set in Sora with tabular figures; everything else in SF Pro.
- Native iOS structure; brand lives in the material and the restraint.

## Colors

A cool, metallic neutral palette with one platinum accent and two soft person colours.

### Primary
- **Platinum** (`platinum`): the action accent. Primary buttons, the filled add button and links. Primary buttons use a brushed gradient from **Bright Platinum** (`platinum-bright`) to **Deep Platinum** (`platinum-deep`). Text on platinum is **Ink** (`on-platinum`).

### Progress
- **Electric Lime** (`progress-lime`): the one colour that means "you are getting closer". Every progress arc and bar, the savings and balance chart lines, milestone badges ("★ 75%"), "Goal reached" pills, the "Vacation passed 75%" line, the new percentage in the Add deposit preview, and the celebration screen. Text on lime is **Ink** (`on-platinum`). Never on buttons, links, cards or text blocks, and never for a decrease (a withdrawal's new percentage stays neutral). In light mode it becomes deep olive (#4A740A), which clears 4.5:1 as text on every light surface.

### Secondary
- **Bilal Sky** (`bilal-sky`, gradient to `bilal-sky-deep`): Bilal's avatar ring, his share of every split bar and stacked chart, his legend dot.
- **Hiba Rose** (`hiba-rose`, gradient to `hiba-rose-deep`): the same roles for Hiba. Users can pick other colours at setup (lavender, sage, coral, slate); these are the defaults.

### Neutral
- **Vault Black** (`vault-black`): screen background.
- **Graphite Card** (`graphite-card`): cards and list groups.
- **Raised Graphite** (`graphite-raised`): chips, inputs and grouped lists inside sheets.
- **Primary Text** (`text-primary`), **Secondary Text** (`text-secondary`), **Tertiary Text** (`text-tertiary`): titles and values; supporting lines and labels; tab labels and chart axes only. Tertiary is the floor; nothing dimmer carries text.
- Hairlines are white at 7% on cards and 10–12% for row separators and bars.
- **Light mode:** **Paper** (`light-paper`) ground, white cards, **Light Ink** (`light-ink`) text, **Light Secondary** (`light-secondary`), and **Light Graphite** (`light-graphite`) replacing platinum as the accent (platinum vanishes on white). The light primary button is a graphite gradient with white text.
- **System colours:** iOS green (`system-green`) for switches that are on, iOS red (`system-red`) for Delete only.

### Named Rules
**The Three Colours Rule.** Sky is Bilal, rose is Hiba, lime is progress. Nothing else gets colour: goals are told apart by icon, and actions are platinum.

**The Platinum Is a Promise Rule.** Platinum means "you can act on this". It never decorates.

**The Lime Is Earned Rule.** Lime appears only where something grew. If a screen has no progress on it, it has no lime.

**The No Gold, No Glow Rule.** No warm metallic accent, no coloured halos, no ambient colour blobs. A single faint neutral haze at the top of a screen is the maximum.

## Typography

**Display Font:** Sora (with Inter, then the system sans)
**Body Font:** SF Pro (the iOS system font)

**Character:** SF Pro keeps every screen native and readable under Dynamic Type; Sora's round geometric figures give money its own voice, so amounts never look like labels.

### Hierarchy
- **Money hero** (Sora 500, 50pt, -1.8pt tracking): the total on the Dashboard. Cents are dropped when zero.
- **Rounding rule:** goal progress, targets and quick-add chips use whole dollars. Totals of real entries (a month, a share, a range in Insights) keep cents when they have any, so the same figure reads the same on every screen. Percentages are whole numbers rounded down (`VaultMath.percentText`), so 99.6% never reads 100%; a before → after pair gets one decimal only when the change is under a whole point.
- **Large title** (SF Pro 700, 34pt): the top of each tab ("Hi, Bilal", "Goals", "History").
- **Title** (SF Pro 700, 22pt): section headers ("Goals", "Recent activity").
- **Headline** (SF Pro 600, 17pt): card titles, buttons, navigation titles.
- **Body** (SF Pro 400, 17pt): list rows and settings rows.
- **Subhead** (SF Pro 400, 15pt): labels above figures, links, chips.
- **Footnote** (SF Pro 400, 13pt): row subtitles, sync status, section labels.
- **Label** (SF Pro 500, 11pt): tab bar labels only; 700 when selected.
- **Money in rows** (Sora 500, 17pt, tabular): every amount outside the hero.

### Named Rules
**The Money Has Its Own Voice Rule.** Every dollar figure uses Sora with tabular figures; nothing else does.

**The 11pt Floor Rule.** No text below 11pt, and 11pt is reserved for tab labels.

## Layout

A single-column, fluid iPhone layout with a 20pt page margin. The two target phones are the iPhone 18 Pro Max (440 × 956pt) and the iPhone 17 Pro (402 × 874pt); every screen stretches between them, charts scale with the width, and the Goals row simply shows more of the next card on the wider phone. Safe areas: content starts below the Dynamic Island (about 62pt from the top) and the tab bar keeps 34pt for the home indicator. Sections are separated by 24pt. Home uses a two-step rhythm instead: tight gaps inside a group (12pt between the dial and the month) and 36pt between groups (dial + month, Goals, Recent activity); cards pad 18pt; list rows are at least 44pt tall with 12pt vertical padding. Top-level tabs open with a 34pt large title that collapses to an inline title on scroll. Content keeps about 124pt clear at the bottom for the floating tab bar. The Goals row on the Dashboard is a horizontal scroller with 156pt cards that bleed off the right edge to signal more. A standard tab bar sits at the bottom with a translucent system material behind it.

## Elevation & Depth

Depth comes from tonal layering (black ground, graphite cards, raised graphite controls) and hairline edges, not from shadows. The vault dial sits straight on the page with no card or shadow; its size and place at the top make it the main object.

### Shadow Vocabulary
- **Primary button** (`inset 0 1px 0 rgba(255,255,255,.6), 0 8px 18px -10px rgba(0,0,0,.9)`): a lit top bevel on the platinum gradient.

### The vault dial (build notes)
The hero is a safe dial placed straight on the page, with no card, edge or shadow (December 2026: the card boxed in a circle). The dial is up to 320pt wide and sits right under the large title, with 8pt above and 12pt of extra space below. It has no header of its own: the sync status is the navigation subtitle under "Hi, Bilal" ("Synced · just now", "Syncing…", "Synced 2h ago"), and the hide-balance eye is a nav bar button beside settings. The dial: 72 fine ticks in tertiary text (a longer one every 30°) around a ring split into equal arcs, one per goal in sorted order, each a 7% track with a lime fill for that goal's progress (round caps like every progress ring, with gaps wide enough for both caps; a plain track when there are no goals). Each goal's SF Symbol rides between the ticks and its arc in a small disc filled with the page background (ticks are left out behind it), so only the symbol shows, turns with the dial but stays upright, and dims when another goal is selected; a reached goal shows a lime check instead. A fixed ink index mark sits above the dial at 12 o'clock. The centre shows the total in Sora (large) and "4 goals · 49%", where the percentage counts each goal up to its target. Percentages on the dial round down to whole numbers, like the goal cards. Until someone has spun the dial on this phone, the summary line reads "Spin to see goals" instead, and the first time Home appears the dial turns itself 18° and springs back once (never under Reduce Motion). A sideways drag spins the ticks, arcs and icons together (a mostly vertical swipe that lands on the dial scrolls the page instead); once a spin starts it follows the finger all the way round, and on release the nearest goal snaps under the mark (spring, with a selection haptic) and the centre switches to that goal: icon and name with a chevron, its saved amount, and "of $target · 78%" with the percentage in lime. The other arcs dim to 35%. While a goal is showing, a small "Total" chip (↩, raised pill) under its numbers spins the dial back to the total. Tapping the ring steps to the next goal and, after the last, back to the total; tapping the centre opens the selected goal. Leaving Home (another tab, or into a goal) puts the dial back on the total, so Home always opens on it. The Goals strip below follows the dial, scrolling the selected goal's card to the front. VoiceOver treats the dial as one adjustable element (swipe up or down to move between goals) with an "Open goal" action. Under Reduce Motion the dial jumps instead of spinning. The dial has no buttons: adding and logging happen from the round ＋ beside the tab bar (its sheet switches between Deposit and Withdrawal). The sync subtitle always states its time.

### Named Rules
**The One Object Rule.** The dial is the one object on Home, and it stands out by size and position, not elevation. No surface gets a drop shadow (the primary button's bevel is the only shadow left); every surface is flat graphite.

## Shapes

Soft, continuous corners throughout, larger for bigger surfaces: 22pt for cards, 15pt for primary buttons, 12pt for grouped lists, 9pt for segmented controls, and full pills for chips, badges and the add button. Progress is always a lime ring with round caps, drawn clockwise from 12 o'clock, on a 7% white track. Avatars are circles with a 1.5pt gradient ring in the person's colour.

## Components

### Buttons
- **Shape:** gently rounded (15pt), 54pt tall, full width.
- **Primary:** brushed platinum gradient with ink text and a plus icon where it adds; one per screen. The Dashboard has none: the round ＋ is its add action.
- **Add (floating):** the round glass ＋ beside the tab bar, always visible. It is the only way to add a deposit or log a withdrawal from Home.
- **Text buttons and links:** platinum, 600 weight, with a chevron when they navigate ("See all 4 ›").

### Chips
- **Style:** raised graphite pills, 36pt tall; person chips lead with a 28pt avatar.
- **State:** the selected chip inverts to primary text on a white fill.

### Cards / Containers
- **Corner Style:** 22pt.
- **Background:** graphite card with a 7% white hairline.
- **Shadow Strategy:** none.
- **Internal Padding:** 18pt.

### Inputs / Fields
- **Style:** grouped list rows on raised graphite, label left and value right, as in iOS Settings. The amount field is a centred Sora number at 64pt with quick +$50 / +$100 / +$500 chips.
- **Focus:** a 1.5pt platinum border on text fields.
- **Segmented controls:** the standard iOS style (grey track, lifted grey thumb) for Deposit/Withdrawal, time ranges and appearance.

### Navigation
- **Tab bar:** Apple's floating Liquid Glass style. A glass pill (64pt tall, 16pt from the screen edges, 30pt above the bottom) holds four labelled tabs: Home, History, Goals, Insights. The selected tab sits in a lighter capsule with a filled icon and a bold white label; the others are light grey. Beside it, a round 64pt glass button with a ＋ opens Add deposit from anywhere. Light mode uses frosted white glass with dark icons.
- **Settings:** not a tab. It opens from the avatar pair (top-left) and the settings button (top-right) on Home, and shows a "‹ Home" back link.
- **Navigation bar:** large title at rest; inline title once scrolled (the floating ＋ covers adding). Back buttons are the standard chevron and the previous title.

### Month summary (Home)
"December +$326" with the two-person split bar and each person's amount, set straight on the page right under the dial, with no card, and kept to the dial's 320pt width so the two read as one object (full width at accessibility text sizes, where its rows stack). With no deposits yet, a centred hint takes its place.

### Activity row (signature)
A 40pt person avatar, a 17pt title, a 13pt subtitle (who · when · goal), and the amount in Sora on the right. Deposits show "+$200"; withdrawals show "−$125.50" in the same colour, with "Withdrawal from …" in the subtitle. A deposit from the other person since you last opened the app carries an outlined "New" tag, and its subtitle states the effect ("Vacation passed 75%") on its own line under the details, with a lime star, so neither gets cut off. A move between goals reads "Moved to House deposit" with "from Vacation" below and the plain amount (the total is unchanged); on a goal's page it shows as +$1,000 or −$1,000 for that goal.

### Move money
Opened from the Goals tab ("Move money between goals") and from a goal's page ("Move money"), never from the round ＋. A card shows the two sides joined by a down arrow: each side has the goal's ring and name (tap to change), what it loses or gains in Sora ("−$1,000" in primary text, "+$1,000" in lime), and its balance and percentage before → after. Quick chips add $100 / $500 / $1,000, and "All" takes everything the source holds. The vault total never changes.

### Hide balance
The eye button in the nav bar (beside settings) hides every dollar amount on the screen (total, monthly split, goal cards, activity), replacing each with "••••" in Sora; percentages stay. Its label toggles between "Hide balance" and "Show balance", and the icon gains a slash while hidden. The two-person split bar also turns into a plain track while hidden, since its proportions would give the split away.

### Milestone badge (signature)
A platinum pill with a star and the percentage ("★ 75%"), shown on a goal card until the new milestone has been seen. Earned milestones on goal screens are tinted platinum pills; unearned ones are outlined.

### App icon
The vault dial on flat graphite (#16181C): a platinum index mark at 12 o'clock pointing down, 24 ticks (long platinum ones every 45°, short dim ones between), and a lime arc about 62% round a dark track, with round caps, drawn clockwise from 12 o'clock. No gradient, no shadow, no text. The dark variant uses a deeper graphite; the tinted variant is grayscale on black so iOS can tint it. The 1024px PNGs (no alpha) are drawn in code: `swift tools/render_icon.swift Vault/Resources/Assets.xcassets/AppIcon.appiconset`.

## Do's and Don'ts

### Do:
- **Do** keep the accent platinum (`#D9DDE3`) in dark mode and graphite (`#4A5260`) in light mode.
- **Do** use the standard iOS tab bar, grouped lists, segmented controls, switches and swipe actions.
- **Do** set every amount in Sora with tabular figures, and drop ".00" on whole-dollar totals.
- **Do** show sync status wherever totals appear (on Home, the subtitle under the greeting: "Synced · just now", or "Opening the vault…" while loading), and design the empty, can't-sync and loading states. The loading placeholder mirrors the page: a pulsing dial outline with its tick ring, then the month and two goal cards.
- **Do** mark a crossed milestone quietly in place, and save the full celebration for the first time it happens.

- **Do** delete entries in one tap and offer Undo: a solid graphite bar above the tab bar for five seconds, "Deleted Payday top-up · Undo". Goals, which take their history with them, still ask first.

### Don't:
- **Don't** use gold or any warm metallic accent.
- **Don't** add ambient colour glows, glow filters, glass/frosted cards or gradient text.
- **Don't** put the dial back on a card, or add brushed metal, grain or sheen behind it; its character comes from the dial itself.
- **Don't** give goals their own colours; goals are told apart by icon.
- **Don't** use lime on buttons, links or anything that is not progress, or in light mode on white (it fails contrast there).
- **Do** give text greys, hairlines, tracks and the progress colour stronger versions for Increase Contrast (`VaultColor`).
- **Don't** add more than four tabs to the floating bar, or put anything but Add deposit in the round button.
- **Don't** word actions as if Vault moves money ("Withdraw", "Send", "Pay"); it records what you did ("Add deposit", "Log withdrawal").

## Code map

The app is built (on mock data) from this file: tokens live in
`Vault/DesignSystem/Tokens` (`VaultColor`, `VaultType`) and components in
`Vault/DesignSystem/Components`. See README.md for the full folder map and how
to run it. The screen mockups in `mockups/` remain the visual reference.
