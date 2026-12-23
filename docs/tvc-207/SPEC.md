# Settle Up premium redesign spec (TVC-207, part of TVC-205)

Mock: `mock.html?s=home|add|settle|group&dark=1&ts=2` (390 px, ts = text scale). Screens below are rendered from it. Figures are the screenshot seed (`tool/screenshots/helpers/seed.ts`), so the built app can be shot with the same data and compared 1:1.

## 1. Brief
- Subject: Settle Up, a bill splitter for friends, flatmates and trips (India first, INR).
- Audience: groups of friends 20-35 who split trips and rent.
- One job of the first screen: show, at a glance, who owes you and how much, then let you add or settle.
- Direction: **"the settle circle"**. Money is a relationship between people, so the people are the hero, not a stat box. Owner complaint was "boxy squares, rectangles": we replace boxes with one round stage, capsules and hairline rows.

## 2. References (what we borrow)
1. Cash App home: one huge number on a single colour, two capsule actions under it. Borrow: the number is the page.
2. Splitwise friend list (category leader): per-person balance in green/red on the right. Borrow the reading order only; drop its grey boxes and dense chrome.
3. Pill app `capsule-look` branch (ours, TVC-202): full-radius capsules for every action and selector, full-width primary capsule. Borrow: capsule shape language, no square buttons anywhere.
(Also: divineleaf.in inset hero panel, margin 12 / radius 36, already in the Design Brain from TVC-189.)

## 3. Assets
- Hero figure `hero-settle-circle.svg`: drawn in code by us (own work, no licence restrictions, no credit). It is generated from real balances: each friend is a coin on an arc, strand thickness = share of what you are owed. In Flutter build it with `CustomPainter`, not an image.
- Avatars: initial on a colour coin (no stock photos). Group marks stay the user's emoji.
- Icons: Material Symbols Rounded (Apache-2.0, already in Flutter). No new packages.
- Fonts: Bricolage Grotesque (OFL) for display and headings, Inter (OFL) for everything else, both via `google_fonts` (already a dependency). DM Sans is retired.

## 4. Plan
### Colours (5 named + money pair)
| Token | Light | Dark | Use |
|---|---|---|---|
| Ground | `#F3F5FA` | `#0B0E15` | page |
| Ink | `#111622` | `#F3F5FA` | text |
| Muted | `#4C5566` | `#A9B1C0` | secondary text (6.9:1 / 9.0:1) |
| Stage | `#1C3A9E`→`#2A4CC0` radial | `#14286E`→`#1D3897` | hero panel only |
| Cobalt (accent) | `#2F5BD8` | `#9DB4FF` | links, selected, primary capsule off-stage |
| Owed / Owe | `#17663F` / `#A12F4B` | `#7EE2A8` / `#FF9EB3` | money direction only |
| Hairline / Chip | `#DCE1EB` / `#E6EAF3` | `#232A38` / `#1A202C` | dividers, unselected chips |
Every text pair checked: lowest is stage-mute on stage 4.99:1 (light). All ≥ 4.5:1.

### Type scale (sp, scales with system text size)
Display amount 52 (hero) / 76 (amount entry) / 56 (settle), Bricolage 700, tabular figures, letter-spacing -2%. Page title 34, section heading 22 Bricolage 600 sentence case (no ALL CAPS). Body 16-18 Inter 400/600. Nav labels 13 is the one exception (Material NavigationBar), active label is 600.

### Layout
- Home: greeting row → **Stage** (inset 12 px, radius 36): settle circle, "Overall, you are owed", amount, one-line status, capsules [Add expense (white, fills)] [Settle up (outline)] → "People" hairline rows (coin 44, name, group line, "owes you ₹" right) → "Recent" rows with day-number gutter → floating capsule nav (Home, Groups, Friends, Activity; inset 16, height 68). The FAB and the 3 round quick actions go; New group moves to the Groups tab.
- Add expense: full-screen sheet, amount 76 centred with live "Split equally, ₹x each", underline description field, group capsules, people coins (selected = cobalt ring), docked full-width capsule "Next: who paid".
- Settle up: small stage with the two coins and one strand, "Kabir pays you ₹6,000.00", "Settle in" group capsules (the group the settlement is recorded in, `Settlement.groupId`; no payment-method field exists, do not add one), other people as rows, docked capsule "Record ₹6,000 from Kabir".
- Group: big emoji + title 34, member line, ONE rounded panel (radius 28) "You get back ₹x here" with a stacked bar in people colours, expenses as rows, docked [Add expense 2fr][Settle 1fr].
- Only two rounded containers exist across the app: the Stage and the group balance panel. Lists are never cards.

### The one bold element
The settle circle on the stage. Everything else is quiet. Motion: strands flow slowly toward you (dash offset, 2.4 s loop); off when `MediaQuery.disableAnimations` is true.

## 5. Build notes for Engineering
- Tokens: update `lib/palette.dart` (`settleUpLight/Dark`) to the table; add `stage`, `owed`, `owe` to `SuColors`.
- `lib/theme.dart`: Inter text theme, Bricolage for display/headline; `FilledButton`/`OutlinedButton` shape `StadiumBorder`, min height 52; `ChipTheme` stadium, height 48.
- New widgets: `SettleCircle` (CustomPainter, input = top 3-5 friend balances from `AppProvider`; a "You owe" friend gets a rose strand pointing away from you), `StageCard`, `CapsuleNavBar`, `MoneyRow`.
- Screens: `home_screen.dart`, `shell_screen.dart` (nav, remove FAB), `expense/add_expense_sheet.dart`, `settle_screen.dart`, `groups/group_detail_screen.dart`. Friends, Groups and Activity lists switch to `MoneyRow` hairline rows.
- Empty state (no friends yet): stage shows only your coin and "Add your first expense to start a circle"; no fake friends.
- Do NOT add any permission screen; the app uses no runtime permissions.

## 6. Accessibility gates
- 200% text (`ts=2` shots): rows stack (amount under name, date inline above title), hero amount scales at 1.35× max and never breaks inside a number, capsules wrap to full width, nav sits below content. Hide the name labels inside the circle at ≥1.6× (the People list carries them).
- Semantics: the circle is one node, label "Kabir owes you ₹6,000, Meera ...". Tap targets ≥ 48 dp.
- Light and dark both shipped; dark stays default.

## 7. Content
Real seed data only; copy in plain words ("You owe nobody right now", "Clears everything in Goa trip"). No invented stats or reviews.

## 8. Proof
Before: `before-*.png` (current main, ce34da2). After: `after-{light,dark}-{home,add,settle,group}.png`, `after-*-home-200.png`. Side by side: `compare-*.jpg`. Engineer must re-shoot with `tool/screenshots` at 390 dp light/dark/200% and match these.
