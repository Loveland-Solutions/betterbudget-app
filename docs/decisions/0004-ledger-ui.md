# 0004 — Ledger UI: Midnight, and the rules the register follows

**Status:** Accepted
**Date:** 2026-09-16

## Context

The README asks for a ledger that is polished and professional. The owner added a sharper
brief while reviewing designs: *sexy, professional, beautiful*, and **"Everything has a
purpose. I don't want to just copy other budget apps."**

Three desktop register directions were mocked up from the same synthetic data:
*Private Banking* (light, serif figures), *Midnight* (dark), and *Precision* (dense
Swiss grid). The mockups and their generator are in [`design/ledger/`](../../design/ledger/),
and the published canvas is at https://claude.ai/artifact/PVysW4N9RyarWTr4zZMgV5.
Midnight was chosen. The decisions below came out of reviewing the mockups and then
using the working app. Each one was a correction the owner made, so none of them should
be quietly undone.

## Decision

### Visual direction: Steppe night (dark mode)

- **Chosen by the owner 2026-09-29** (canvas board "Z2 · Night, gray denim sidebar"),
  replacing Midnight (`#060D1E` ground, `#0B1630` panel: "too dark"). It is the dark
  pair of Steppe, the light mode under consideration. Tokens live in
  `app/lib/ui/theme.dart` (`Mid`).

  | Token | Hex | Role |
  | --- | --- | --- |
  | ground | `#0D1522` | page and title bar, blue-black |
  | side | `#243550` | sidebar, gray denim; chosen account `sideSel` (white 10%) |
  | panel | `#141D2D` | register, dialogs |
  | card | `#1A2436` | balance header |
  | raised | `#222E44` | hover, menus, active tabs |
  | ink / ink2 / ink3 | `#ECEFF4` / `#AAB3C2` / `#8D97AA` | text, three levels (ink3 lifted to read on the sidebar) |
  | blue | `#6FA8F0` | interactive, chart line, "Budget" in the wordmark (steppe sky), the Add button (dark text) |
  | sun | `#F5C518` | sidebar marks: open section, chosen account's edge |
  | gold | `#E8C15A` | reconciled, scheduled |
  | green | `#5CCB8E` | money in |
  | coral | `#F08A8A` | below zero, errors |
- Rejected on the way: Steppe's bright blue `#1B5BA8` as the dark sidebar ("awful"),
  deep steppe blue `#163B6E`, an ink sidebar darker than the page, and Steppe "felt"
  (warm near-black). The title bar stays the ground color, so a strip of it shows above
  the sidebar.

### Light mode and the Appearance setting (owner, 2026-09-29)

- **Settings → Appearance: "Same as this Mac" (default), Light, Dark.** Under the
  first, a line says which one shows now. Kept per computer in a small `appearance`
  file beside the ledger, not in it, so a phone on the same ledger keeps its own. ⌘Z
  switches back; no toast (the whole window changing says it happened).
- **Light is Steppe with the same gray denim sidebar** (owner chose this over Steppe's
  bright blue sidebar), so only the page changes between modes. Light tokens: ground
  `#F6F1E7` (felt cream), panel and card `#FFFFFF`, raised `#EEE8DC`, ink / ink2 / ink3
  `#1A2230` / `#4E5666` / `#6C7382`, blue `#1B5BA8`, gold `#9A721A`, green `#2E7D4F`,
  coral `#C0392F`; text on filled buttons is white (`onAccent`).
- **Add buttons are blue, not red (owner, 2026-09-29):** red reads as a warning. Blue
  already means "what you click". Rejected: sun yellow (too close to gold, which means
  reconciled or scheduled) and green (it means money in). There is no red token now.
- The sidebar has its own constants (`Mid.side*`, `Mid.sun`) because it is dark in
  both modes; the wordmark uses them too. The title bar follows the page color, on a Mac and on Windows 11 (Windows 10 has only a dark or a light one; #880)
  over a `betterbudget/window` channel.

- Brand colors were measured from the pixels of `assets/logo/logo-english.png`: navy
  `#03173E`, royal `#0342B2`, gold `#C9A96B`, slate `#707784`. The logo is now a bee
  (`assets/logo/Better Budget Logo - *.svg`, 2026-09-29): wings are two B's in navy
  `#031A42` and royal `#0342B2`, the body gold `#C9A96B` between black stripes. The
  SVGs' leftover green fills (hidden under each shape's style) were removed.
- **App icon (owner, 2026-09-29):** the bee on a white macOS tile, **tilted 45°** so it
  flies up and to the right, drawn 27% larger than upright with room kept to the edge.
  Rejected: the bee upright (smaller), and the largest tilt that fits (stinger and
  wing crowd the edge). Made by `design/icon/app_icon.swift`. Android has the same
  tilted bee on white since 2026-10-07 (`app/tool/gen_android_icons.sh`), and its name
  under the icon is "BetterBudget"; the iPhone app still has Flutter's icon.
- **Logo in the app (owner, 2026-09-29):** the top left of the sidebar shows the
  logo's wordmark alone (was a gold diamond and "BetterBudget" in Onest):
  `lib/ui/brand.dart`, cropped SVG in `app/assets/brand/`. On the dark ground its navy
  "Better" becomes ink and royal "Budget" the lifted blue. Rejected: the bee on a small
  white tile beside it, and the logo on the recovery-key screens. *(Superseded
  2026-09-30: the sidebar shows a dark-mode logo; see "Color schemes".)*
- **The bee is back, left of the wordmark, with no tile (owner, 2026-09-29).**
  `app/assets/brand/bee.svg` is the logo's bee cropped. It is recolored like the
  wordmark (navy wing ink, royal wing lifted blue), and its antennae become `sideInk2`
  so they show on the denim. It is 40 px tall beside the 22 px wordmark. The body keeps
  the logo's black and gold stripes: with the black stripes turned light gray, the gold
  one couldn't be seen (owner).

### Color schemes, and the logo in its own colors (owner, 2026-09-30)

- **The owner couldn't pick one palette, so the user picks** (owner: "let the user
  choose. Use every color scheme from this page",
  figma.com/resource-library/color-combinations). Settings → Appearance, under
  Same as this Mac / Light / Dark, has **Colors**: BetterBudget (the app's own
  Steppe pair) and then Figma's 100 combinations in its seven groups and
  order (Monochromatic, Romantic, Playful, Vibrant, Neutral, Tranquil, Seasonal),
  each tile its four colors over its name. A click switches the whole window; no
  toast; ⌘Z goes back. Kept per computer on the `appearance` file's second line.
  The colors are in `lib/ui/schemes.dart`; nothing is fetched.
- The hex codes are the ones printed on Figma's images. Two printed codes don't
  match their swatch ("#CC550" in Golden hour, "#00F0FF" under Bubblegum pop's pale
  cyan), so those two are the swatch's color.
- **A scheme sets the colors; Light / Dark still applies** (owner chose this over
  "the scheme decides light or dark"). `Palette.of` turns four colors into a light
  and a dark palette: the darkest color becomes the sidebar (made dark enough for its
  light text), the most colorful one what you click (the Add button, links, the
  chart), the next most colorful the sidebar's marks, and the page takes the darkest's
  hue in dark mode and the lightest's in light mode. Surfaces and text sit at the
  same brightness as the Steppe pair, and every color is moved lighter or darker
  until it reads (text 4.5:1 or more, tested for every scheme in both modes).
- **Money's colors never change with the scheme:** green money in, coral below
  zero, gold reconciled or scheduled, so a scheme can't make a shortfall look fine.
- **From both reviews (2026-09-30):** what you click (and so the forecast line, a
  card's owed line, a selected bill's edge) never takes a red, orange, gold, green or
  gray from a scheme: the next most colorful swatch is used, or the steppe sky blue
  when none is left (37 of the 100, the warm, green and gray ones). It gets some
  saturation so it never looks like text. The sidebar's marks may be gold, never red
  or green (a red edge on the chosen account read as a problem). Tested for all 200 palettes.
- **The picker is folded** (review): Colors shows the scheme in use and "See all 101
  colors"; unfolded, every tile and "Hide the colors". Otherwise 100 tiles pushed
  Language and the recovery-key warning far down Settings. Not done: tiles drawn as
  the app would look rather than Figma's four swatches (they are what the owner
  asked to choose from).
- The `appearance` file is written beside itself and renamed, so a crash mid-write
  can't reset it. An older build reading a file with a scheme falls back to "Same as
  this Mac" (downgrades only).
- **A dark-mode logo in the sidebar** (owner, 2026-09-30). The sidebar is dark in
  every scheme, so it shows the logo drawn for dark backgrounds: "Better" near-white
  `#F2F5FA` where the logo is navy, "Budget" a lighter royal `#6FA3FF` (the royal's
  hue), antennae `#D9DEE7`/`#C4CAD5`, and the body's gold and black as drawn. It is
  the same in every scheme (brand colors, not the scheme's). Files: `assets/logo/*
  (dark).svg` beside the originals, and `app/assets/brand/{bee,wordmark}-dark.svg`;
  a test checks it reads on all 202 sidebars. Rejected on the way the same day: the
  original colors on a light band across the sidebar's top ("I don't like the white
  stripe"), the original colors with a soft white glow around them ("That logo isn't
  working"), and the original colors straight on the sidebar ("Better" vanishes).
  Earlier (2026-09-29) the logo took the scheme's sidebar ink and blue; the owner
  asked to go back to the logo's colors, which is what the dark-mode logo keeps.
- **Blue eclipse is the default** (owner, 2026-09-30: "I like blue eclipse. Let's
  make it default"): shown until someone picks, and for a file from before schemes.
  BetterBudget's Steppe pair stays first in the picker.

### The logo's colors (owner, 2026-10-08; built 2026-10-09 for the owner to see)

The owner: "The app is dark and drab, the coloring in the logo doesn't look right, and
neither does the icon," then drew a new logo (a navy B over a green B with a stack of
gold coins) and four Savings pictures, and said "I'm going to change the theme, logo,
and some assets to what's here." A committee (colour expert, layout, interaction,
words, a first-time reader) worked the colors out; five options were drawn on the real
screens at https://claude.ai/artifact/45WadFF4LmDnbYxTTNeT8S.

- **The app's own colors ("BetterBudget" in Settings → Appearance) are the logo's.**
  Tokens in `app/lib/ui/theme.dart` (`Palette.light`, `Palette.dark`):

  | Token | Day | Night | Role |
  | --- | --- | --- | --- |
  | ground | `#EEF2F7` | `#0D1522` | page and title bar |
  | panel, card | `#FFFFFF` | `#141D2D`, `#1A2436` | register, balance header |
  | raised | `#E4E9F1` | `#222E44` | hover, menus |
  | ink / ink2 / ink3 | `#14213A` / `#434F68` / `#5C6780` | `#ECEFF4` / `#AAB3C2` / `#96A0B3` | text |
  | side | `#13305A` | `#15335F` | sidebar: the logo's navy, a little lighter at night so its edge shows |
  | blue | `#1B5BA8` | `#6FA8F0` | what you click: links, the chosen row and tab, the forecast line (the navy's own hue, lifted) |
  | fill / onFill | `#4DB594` / `#0F2045` | `#5FC9A3` / `#0F2045` | the main filled buttons: the logo's green, navy letters |
  | green | `#007F56` (was `#0E7560`) | `#45E6A0` (was `#7EDDBB`) | money in; more vivid since 2026-12-15 (#759) |
  | coral | `#9E3320` | `#EE807B` | money out, below zero, errors |
  | gold | `#866100` | `#F2BD4B` | reconciled, scheduled |
  | sun, toast | `#FEBD35` | `#FEBD35` | sidebar marks and the saved popup: the coins' gold, navy text |

- **Green buttons (owner, 2026-10-08: "Why no green in the color scheme?").** The
  committee had kept green for money in alone, and the first three options came out
  navy and blue under a navy and green logo. Option 4 was built: Add, Save, Continue
  and the other main filled buttons are the logo's green with navy letters
  (`Palette.fill`, `onFill`). The row and tab you've chosen, links and the forecast
  line stay blue, so clicking a grocery row never tints it the color of pay. Money in
  is a deeper green than the button by day. At night the two are close mints, and only
  the button's shape and navy letters tell them apart (its label is "+ Add", so the
  plus doesn't): the budget review's weakest spot, with a deeper night button
  suggested. In every other color scheme the filled
  buttons keep the scheme's own click color (a scheme's green can't be told from money
  in). **This undoes "Add buttons are blue … Rejected: green (it means money in)"
  (2026-09-29)** for the app's own colors: the logo had no green then.
- **Also undone, each by this change:** the gray denim sidebar (2026-09-29) is the
  logo's navy; the felt-cream page (2026-09-29) is a cool white, because cream is the
  coins' hue and dulled the green beside it; sun yellow `#F5C518` and the toast's
  `#E8C15A` are both the coins' gold; "Budget" in the wordmark is green, not blue.
  Blue eclipse is still what a new install shows (2026-09-30): the owner was asked
  whether the new colors should take its place and had not answered when this was
  built. The owner's own Mac was set to BetterBudget, so it shows the new colors.
- **Money's colors moved for people who can't tell red from green** (expert,
  computed): the night pair before (`#5CCB8E`, `#F08A8A`) came out as one color to a
  deuteranope; the new night pair stays apart. By day the two differ in hue and
  hardly in lightness, so the plus and the minus still do real work. Coral stays warm
  ("so a shortfall doesn't read as a stop sign") and goes deeper.
- **The tab you're on is tinted like the row you've chosen** (`blueWash`, the label
  in blue), in the register's and the Budget page's tab rows; before, it was a gray
  chip.
- **Rejected:** blue for every button (options 1 and 3: no green anywhere but the
  logo); the logo's navy for Add and Save (option 2: the button is the sidebar's color,
  so only its shape says "click", and at night it must be another color anyway); green
  for everything you click (option 5: a chosen spending row turns the color of pay);
  the logo's navy as the night page (one color in shades: Midnight again); a pale
  sidebar; a green-white page (the page would carry money in's hue).
- **Asked with the canvas and not answered when this was built:** whether a scheduled
  row stops being gold (gray dashes and a blue Confirm, keeping gold for reconciled
  rows and the saved popup: with coins in the logo a first-time reader took gold on a
  row to mean "money I have"); whether the new colors replace Blue eclipse as the
  default, with the phone following its own day and night setting.
- **Logo.** The sidebar shows the logo drawn for dark backgrounds, as before
  (2026-09-30): the first B and "Better" near-white `#F7F9FC`, the second B and
  "Budget" the lighter green `#5FC9A3`, the coins as drawn; 40 px beside the 22 px
  word. The owner kept the existing "BetterBudget" word, recolored. The bee is gone.
- **Art.** The owner converted the logo and the four Savings pictures to vectors
  (`assets/logo/Images/*_Light_Mode.svg`). `assets/logo/prepared/prepare.py` makes the
  app's files from them: cropped, one navy and one green, a night copy of each, and
  what the app shows written into `app/assets/brand/`. The owner took "3-6 MONTHS" and
  the "$" out of pictures 3 and 4 themselves, so the "$" came off the Safety net coin
  and "DEBT" off the ball as well (words in a picture can't be translated, and "$"
  says dollars in a tugrik ledger). The Savings pictures are on the Savings page since
  2026-10-09, one to a step ("Four Savings steps" below).
- **App icon.** The logo upright on a white tile, on Android
  (`app/tool/gen_android_icons.sh`), and until 2026-10-09 on the Mac. This
  replaces the bee tilted 45° (2026-09-29). The iPhone and Windows builds still have
  Flutter's icon. **On the Mac it is the logo's night form on a navy tile** (owner,
  2026-10-09: "Let's redo the main app icon… Make a nice one with the new icon"):
  the sidebar's navy, lit a little from above, with the white B, the green B and
  the coins, so the subject stays light when macOS's dark style turns tiles
  charcoal (`design/icon/app_icon.py`). Drawn beside it and not chosen: the same
  logo on a soft white tile. **Android has the navy tile too since 2026-12-26**
  (the owner, of the white one on their phone: "it's using the wrong icon").

### Gold is an accent, and the new colors come first (owner, 2026-10-09)

Shown the real screens side by side (https://claude.ai/artifact/1xJW37g537PUgA5BRLkzvq),
the owner settled what was left of the first color scheme on the computer.

- **A new install shows the app's own colors**, not Blue eclipse (which had been the
  default since 2026-09-30). Blue eclipse and the other 99 schemes stay in Settings →
  Appearance ("let's leave them there for now"). A computer whose
  appearance was never touched changes with this; one that picked a scheme keeps it,
  and so does one where only Light or Dark was chosen (that wrote Blue eclipse down). The test screenshots are drawn
  in the app's own night colors.
- **"Gold is an accent color. Don't overuse it."** Gold is for what is done and safe:
  the reconciled diamond and the button that locks a reconcile, the saved popup, the
  sidebar's marks (and the recovery key's letters). It had also meant "not yet" and
  "heads-up", about forty places, and by day those came out brown-olive, nothing like
  the coins. Now:
  - A scheduled row is gray dashes with a gray date and a **blue Confirm**; the
    calendar's days after today are plain, and "After today · it will be scheduled"
    says the rest. **This undoes "gold: reconciled, scheduled"** (2026-09-29).
  - A heads-up with nothing wrong is quiet ink (`Mid.note`): "new category" beside
    Add, the notes on Budget, Import, Pay and setup. Where a quiet line sat beside it
    already ("on track" against "₮200,000 short"), the one to notice is in full ink.
  - A heads-up about money that could be missed and regretted is full ink, and
    heavier where it shares a line (budget review, 2026-10-09: with the gold gone
    "due 22 days ago" read the same as "next of 4 scheduled"): a late bill on its row
    and in the forecast's list, late income "not counted", a card carrying a balance
    on Savings, an import with no balance to check against. Not coral: nothing is
    short.
  - What was gold to say "click here" is blue: "Add pay", the dot on the Income tab,
    the Savings buttons still waiting for an answer. The go-ahead button of a warning
    that isn't a deletion is the green filled button.
- **Money out is ordinary ink, with its minus** (owner, 2026-10-09: "I said I wanted
  the outflow to be normal color instead of red"), in the register and the import
  preview. **This undoes "money out is red with a minus in front"** (2026-10-06); the
  minus and money in's green and plus still tell the two apart. Red (coral) is left
  for what is wrong: a balance below zero, a forecast that runs out, a category
  overspent, an error. The phone still shows it red until its own turn.
- **A row in Not categorized wears the red chip** (owner, 2026-11-20: "I want the 'Not
  categorized' to show as red in the ledger rows to make them more easily visible"; then
  "just the badge, colored like the red tab at the top of the page"): the category chip
  of a row still waiting takes the Not categorized tab's coral text, faint fill and faint
  outline. It is something left to do, so it is red. Computer only; the phone's turn comes later.
- **At night the Add button is the day's green** (`#4DB594`, was `#5FC9A3`), so it
  can't be read as money in's mint; an amount's cents in the register are at 80%, was
  60%.
- **The phone is left on dark Blue eclipse** until its own turn (owner: "Let's start
  with just the computer"); `main.dart` sets it.
- **The Savings steps are going to change** (owner, when asked where the four Savings
  pictures go: "We're going to change the steps. We'll get to that when we get to the
  budget page"). Changed on 2026-10-09: "Four Savings steps" below.

### Color: how the dark and light modes were reached (owner, 2026-09-29)

The owner: Midnight is "a bit too dark. We need some color." Sketched on one canvas,
https://claude.ai/artifact/DuV7bmBYHEiCpG4qBY2Wdb (the ledger screen with demo data).
What's known so far:

- **Categories get their own color** in their chip ("Lovely"). Violet Housing, orange
  Groceries, sky Phone & internet, slate Bank fees, pink Dining out, teal Transport,
  green income. Transfers and splits stay plain text.
- **Dark mode must not be one color in lighter and darker shades** (owner: "I don't
  need to stick to a dark color with a slightly less dark version of the same color").
  Surfaces should differ from each other. This is what was wrong with Midnight, and
  with the Dusk, Graphite and all-green sketches.
- **A light mode is wanted** alongside dark (this reverses "a light theme is not
  planned" below). **Charcoal & paper** was liked for it: a charcoal sidebar and
  balance header over a light register.
- **Dark: Forest & brass is the favorite** (deep green-black, brass for what you click,
  bone balance card). The bone card is too bright for dark mode; offered instead: a
  bronze card `#2B2517` (recommended) or charcoal `#1C1F1D`. Not chosen yet.
- The owner also proposed a green palette (light `#F8FAF7`/`#35A66F`, dark
  `#101613`/`#4CC98A`, teal secondary); sketched. Open points raised: its brand green
  and income green are the same color, and no color in it comes from the bee logo.
- Rejected: Dusk (lifted navy), Daylight, navy two-tone, Graphite, Espresso, Plum,
  charcoal with a royal, teal or warm block ("all look kind of gross together"), navy
  with copper, apricot or cream, and three uses of sage `#7FB069`. Oxblood & bone,
  Steppe and Ink & tangerine are still on the canvas, not picked. Also rejected
  ("the worst", 2026-09-29): the three Midnight navies with a pine teal `#355344`
  sidebar and a dark coffee `#39281E` balance card.
- **Steppe for light mode is being considered (2026-09-29).** Its dark pair keeps the
  sun yellow and red and turns the cream to a blue-black ("night", `#0D1522`) or warm
  near-black ("felt"). Rejected ("awful"): Steppe's bright blue `#1B5BA8` as the dark
  sidebar. Offered instead: deep steppe blue `#163B6E` (recommended), gray denim
  `#243550`, or an ink sidebar `#070B13` darker than the page. **Gray denim chosen**
  (see "Visual direction" above).
- **Type: Onest, with Manrope as fallback.** Both are bundled; no font is fetched at
  runtime. **Onest has no ₮ (U+20AE) glyph.** Without the fallback every tugrik sign
  renders as a box. Browsers hide this by substituting a system font, which is why the
  HTML mockups looked fine. Any future font change must be checked for ₮, Ө and Ү.
- The macOS title bar is transparent over the ground color. The native title bar is kept
  so window dragging works.

### Rules the register follows

1. **Every element earns its place.** Before adding a chart, column, badge or avatar,
   name the decision it helps the user make. Removed on these grounds: a decorative
   running-balance chart, letter avatars, and a breadcrumb that repeated the sidebar.
   (Nav for unbuilt screens was removed at first, then brought back deliberately as
   placeholders by the owner; see rule 14.)
2. **The header's chart is a forecast, not history.** It runs from today to the next
   scheduled income, steps down on each scheduled bill, and names the lowest point. It
   turns coral only when the balance will go below zero. **The line under the headline
   never names payees** (owner's correction: names can be any length, and several bills
   won't fit). It reads "3 bills · ₮2,790,200 before 10.10". Clicking it opens a list of
   every bill before that date, then the income that ends it, each with date, payee,
   amount and the balance after it (coral below zero). Clicking a bill opens it, like
   a dot; Esc or clicking outside closes the list. Rejected: naming the two biggest bills
   plus "and N more" (A), and naming the bill that tips it under (C).
   With no bank sync, "will I make it to payday?" is the question only the user's own
   ledger can answer. **It makes no suggestions about savings or moving money.** The
   owner said savings come later. **Each dot is a way into its bill** (owner's request):
   hovering shows a card with date, payee, memo or category, amount and the balance
   after (bills on the same day share a dot and a card); clicking the dot, or the payday
   label, switches the register to Scheduled and selects that transaction. No link
   inside the card, since the dot itself is the click. **The chart's ends are labeled
   with plain dates** ("09.17" … "10.10"), so it's clear what span it covers. They
   replaced "Today" and "10.10 Salary" (owner's correction: the end label was unclear,
   and the income's name added nothing the headline doesn't already say). Short dates
   are month.day, as in YYYY.MM.DD, so "10.10" is 10 October; the owner, still getting
   used to that format, first read it as an amount.
   Hovering the end date still shows the income, and clicking it opens it. When the account is already
   under zero the headline says "Below zero now", not a future "runs out" date.
   **Scheduled money coming in lifts the line** (owner's call, from the budget-app
   review): a transfer from another account, or a refund, is a step up, and the line
   under the headline adds it ("2 bills · ₮990,200 before 10.10 · +₮1,000,000 in").
   **Late money in isn't counted until it arrives** (owner's call, option A of three,
   from review finding 1 on PR #6). A salary or refund due today or earlier and not
   confirmed is left out; the forecast runs to the next salary not yet due, or 30 days.
   The small label above the headline says so in gold, with the amount and how late:
   "Next 30 days · +₮2,500,000 in, 2 days late · not counted" ("in, due today"; several:
   "+₮2,650,000 in, 2 not arrived · not counted"). The amount, not a name or a date: it
   says whether the warning would clear if the money came, and "10.10" beside amounts
   read as money (owner's call, from its review); "+… in" because late bills use the
   same gold (owner's call). Only the amount part shrinks, so "not counted" always
   shows. **On payday the warning is conditional** (owner's call): "Runs out 10.15
   unless ₮2,500,000 due today comes". The bill list marks bills and transfers past due
   and counted as today ("· due 3 days ago"), so money the user forgot to move doesn't
   look covered (owner's call). Clicking the note opens that row (the first, when
   several), like a dot, so it can be confirmed. **Salary due today waits too** (owner's
   call): on payday morning it may still be late, and ending the forecast there hid
   rent due in two days. **A late transfer between the user's own accounts counts** on
   both sides, as due today (owner's call): leaving it out of the receiving account
   while the sending one still took it off put the money in neither. Before, a late
   salary counted as arriving today and ended the forecast there, so next week's rent
   vanished from it just when pay was late. Late bills still count, as due today.
   Confirming the money when it lands brings it back. A card is unchanged, since owing
   never warns. Rejected: counting it as today but running on past it (B), which says
   you're fine while rent bounces if pay is later still, and a second dashed line for
   "if it arrives today" (C), one more thing to explain.
   **Only a row in a payday income category (Salary; see rule 24) ends the forecast.** It used to ignore
   transfers in, so moving money from savings before rent still showed "Runs out", and any
   scheduled money in, even a ₮5,000 refund, ended it as if it were payday.
   **A credit card forecasts what will be owed** (owner's call): "Next 30 days",
   "₮0 owed after 09.25", "1 payment · ₮640,200 before 10.16", a blue line, never coral
   and never "runs out". Owing on a card is normal.
   **How far it looks is a dropdown on its small title** (2026-10-05; see "From the
   2026-10-05 call" below): the pay period as before, or 30, 60 or 90 days, six
   months or a year, with the paydays and plan bills after the scheduled ones
   projected that far.
3. **One signed amount column, not In/Out.** A transaction moves money one way in one
   account. The two-column layout is a paper-checkbook and bank-statement habit.
   **Money out is red with a minus in front; money in is green with a `+`** (owner,
   2026-10-06: "it's hard to tell if the values are negative or positive. Outflow
   should be red and have a negative symbol in front of them"). Until then money out
   was plain ink with no sign, and in a column of mostly outflows a row of money in
   was the only one marked. The red is `Mid.coral`, the same red a balance below zero
   has, so red means "below zero" in both columns; zero stays plain. It holds in every
   register (All accounts, a card, scheduled rows) and in the import's preview. (On a
   credit card the preview still showed the opposite of its register until 0.13.1: a
   purchase green with a plus, then red with a minus once imported. The budget review
   of 2026-10-07 caught it; the preview is where someone checks money in and money out
   are the right way round.) The search box takes the sign as typed: "-30000" finds
   the row. On a
   card a purchase is money out like anywhere else and a payment is money in; the
   total and the Owed column stay positive in normal ink (rule 6).
   **A credit card's own page signs its rows the same way** (owner, 2026-10-07, option
   A of three, asked because the budget review found a minus beside an Owed that goes
   up). On Golomt Visa, "Owed ₮640,200": a ₮50,000 purchase is red `−₮50,000` and Owed
   rises to ₮690,200; a ₮350,000 payment is green `+₮350,000` and Owed falls. A card
   purchase reads as a checking purchase does beside it in All accounts, and a row
   never changes sign between its own page and All accounts. *Accepted with it:* the
   Amount column is the one place on a card's page that isn't written as what's owed
   (rule 6 covers the total, the Owed column and the sidebar), so the header's
   Uncleared line counts that same purchase as ₮50,000 more owed; and red is on a
   card's page again, as the sign of money out, not as a warning. *Rejected:* **B**,
   signs that follow Owed (green `+₮50,000` for a purchase, red `−₮350,000` for a
   payment: every row adds up to Owed, but spending turns green, paying a card down
   turns red, and a row changes sign between pages); **C**, signs that follow Owed
   with colors by meaning (red `+₮50,000`, green `−₮350,000`: it adds up, but a red
   plus breaks "red has a minus"). *Not decided:* an opening balance still takes its
   sign like any row (green plus on Cash wallet, red minus on the Visa); plain ink
   with no sign was suggested and not picked up.
4. **Every row shows its full date (`YYYY.MM.DD`). No month subheadings or month
   subtotals.** The owner asked for these to be removed; don't reintroduce them.
   **Every other posted row is tinted a faint royal blue** (`Mid.stripe`, blue at 4.5%;
   owner's request, so transactions are easy to tell apart across the wide row). The
   first row is plain. **Hovering a row lifts it clearly above the stripe**
   (`Mid.rowHover`, a pale tint at 8%, laid over the stripe on tinted rows). The old
   hover was as faint as the stripe, so a hovered plain row looked like its striped
   neighbour (owner's correction). A selected row keeps its blue wash and outline. The dashed scheduled rows aren't striped; their
   dashed border already sets each one apart.
5. **Cleared-state symbols must not look like checkboxes or like math.** An empty circle
   beside a row reads as "select me", and a dash reads as a minus sign in the header's
   sum. The owner caught both. The symbols are: a small clock for uncleared (waiting to
   clear), ✓ cleared, ◆ reconciled (gold, from the logo's diamond).
6. **The header is the key to those symbols, written as a sum.** It reads like a
   receipt: *Cleared* (settled at the bank), then *Uncleared* as a signed amount (not
   settled yet), a rule, and *Working* as the total. **The total is the header's one
   big number**; there's no separate large balance above the sum (owner's call). It teaches why working and cleared differ. Below that,
   *Reconciled* shows **only when**: "Last reconciled on 09.10". The amount was dropped
   as unimportant (owner's call). Each line
   shows symbol, name, amount and meaning. Hovering
   a line fades non-matching rows; hovering a row's symbol lights up its line; clicking a
   line filters. Discoverable meaning beats a legend or a help screen. **Uncleared
   doesn't mean the bank hasn't seen it.** Banks often show a transaction as *pending*
   before it clears, so copy must say "not cleared yet", never "not posted" (an owner
   correction). Nor "settled" (owner, 2026-09-30: it reads as AI-written): the app's
   word is **cleared**.
   **With nothing uncleared the line carries no note** (owner, 2026-10-03: "Everything
   has cleared" told them what they already know); "3 not cleared yet" still shows.
   **Search sits in the register's tab row**, between the tabs and Add (owner,
   2026-09-30), not at the top of the page: the page starts higher and gives the
   header more room. **Its hint shows ⌘F** (owner, 2026-10-03), the Mac's own key
   for finding in a list; ⌘K, copied from other apps' command palettes, still works
   but isn't shown.
   **On a credit card every amount is what's owed, positive** (the header, the Owed
   column and the sidebar; a row's own Amount is signed as money out or in since
   2026-10-07, rule 3), as the bank shows it
   (owner's call, from the budget-app review): the total reads "Owed ₮640,200" in
   normal ink, the register's last column is "Owed", and the sidebar says "₮640,200
   owed". Coral on a card read as an emergency, which teaches people to ignore coral
   where it matters. Rejected: keeping the minus signs and only dropping the coral.
7. **Data entry works in any field order.** Enter in any field adds the transaction if
   complete, otherwise it moves to the first missing field. Started rows outline the
   required fields still empty and say "needs N more". There is a visible Add button.
   Autocomplete gets the first Enter only while a half-typed name has suggestions
   showing. **The new-transaction row is hidden until the blue Add button (or ⌘N)
   opens it**. Add sits at the right end of the register's tab row, just above where the
   row opens (owner's call; it started in the page header beside search) (owner's call: the always-there blank row was clutter). It opens with the
   cursor in Payee, stays open after each add so a batch goes quickly, and closes on
   Esc or when you click away from it empty; with anything typed it stays. **A memo
   line sits under Payee while the row is in use** (option A; rejected: a memo field
   beside Add, too narrow). **No "+ for money in" hint** (owner: it only made sense in
   retrospect); `+` before an amount still means money in.
8. **One row at a time; its actions attach under it.** Clicking a row selects it and
   opens a bar inside its highlight with only what applies: Edit, Categorize (not on
   splits or transfers), Mark cleared *or* Mark uncleared, Delete, and ✕. Buttons are
   outlined (owner's call) so they read as buttons; Delete's outline is coral.
   **A reconciled row keeps Edit and Categorize, but its date and amount are locked**
   (owner's call: "sometimes I maybe want to change the payee; changing the amount would
   be a problem"). A statement confirms date, amount and account, not payee, memo or
   category. The bar reads "Reconciled on 09.10 · date and amount locked"; the editor
   shows the date and amount as plain text. A reconciled transfer can't move to another
   account, and a category can't turn into a transfer. Delete and clearing stay off.
   Rejected: locking everything, category chip included. Clicking the row again, ✕ or Esc closes it;
   the filter tabs stay put. Tab counts are in parentheses, "Uncleared (2)" (owner's call). No hint text: it should be obvious. Multi-select was
   removed once (⌘-click, Shift-click and a bulk bar that replaced the tabs) and
   came back as checkboxes and **Bulk actions** (2026-12-15, #776; see "Deleting
   rows: a lock, buttons at the right, Bulk actions"). The bar's buttons sit at
   its **right end**, ✕ last (owner, 2026-12-15). Delete never removes a reconciled row (owner's
   correction: it once did), enforced in the database. **A transfer reconciled on one
   side is locked on both.** From the other account the row keeps its own ✓ or clock and
   can still be cleared there, and its payee and memo edited, but its bar reads
   "Reconciled in TDB Checking · date and amount locked" and there's no Delete. Editing it from that side once changed the locked side's
   amount; the database now refuses.
9. **Every action can be undone; only real changes get a toast.** **⌘Z (Ctrl+Z on
   Windows) undoes the last action**, then the one before, back through the session:
   add, edit, categorize, clear or unclear, delete, confirm, reconcile (owner's call).
   In a text field it undoes typing instead (rule 13). An undo says what it undid
   ("Undone · Unitel marked cleared"), because it may change a row that isn't in view.
   **Toasts appear only when a record was changed and saved or removed** (edit,
   categorize, delete, confirm, reconcile), with an Undo button for that one action.
   **A toast's Undo works only while its action is still the newest.** Otherwise it says
   "Undo the newer changes first · ⌘Z": undoing an older action out of order once wiped
   a later clear without saying so (code review, 2026-09-17). An undo the database
   refuses says "Couldn't undo … it changed since" instead of pretending it worked.
   **Clearing a row is quiet** (owner's correction: a toast on every symbol click was
   noise, especially while reconciling). The symbol changing is the confirmation.
   Adding stays quiet too, because the row appears. **Toasts are gold with dark
   text** (owner's call) so they get noticed; the dark toast they replaced was easy to
   miss. **The popup is a card in the page's bottom-right corner** (owner, 2026-10-06,
   "Not loving the way this looks", option A of two; see "The popup is a card" below).
   **A failure has its own plain popup** (owner, 2026-10-10; #128): "Couldn't
   save: …" came in the gold popup with the error's whole text, a screen of library
   paths. Gold now means only that something was saved. Anything that didn't happen
   (a failure, a refusal, a row that can't be saved yet, a nudge such as "Save or
   discard the open row first" or "Nothing to undo") is the page's own card with
   ordinary ink, a coral edge and a coral mark before the sentence (owner,
   2026-10-21: "the color should stand out in some way"; option A of three, since
   coral's job is errors. *Rejected:* a coral card, as loud as an alarm for a
   nudge, and a light card, which stands out without saying anything is wrong). It says what
   didn't happen in one line. The technical reason waits behind **Show details**,
   which reveals it, selectable, and holds the popup until it's closed. It stays 12
   seconds instead of 6. "Couldn't undo … it changed since" has no Details, since
   the line already says all of it.
   **A row that can't be saved says why in the same popup** (owner, 2026-10-03):
   beside Add there was room for "Say how muc…" and no more. It goes away once the row
   is edited. The wording is an instruction in plain office English ("Enter the amount
   arriving in Chase", "Enter the date as 2026.09.16"), never "Say how much…", which
   the owner read as written by a child. The short notes that show while typing
   ("needs amount", "= ₮150.00", "new category") stay beside Add. Undo is bold
   (underlined until 2026-10-06; the offer is now the only bordered thing in the
   popup, so Undo no longer needs telling apart from it). **One row is open for typing at a time** (owner, 2026-10-03: Edit and a
   new transaction were open together). Add closes an untouched Edit, and Edit closes
   an empty new row; if the open one holds changes it stays and the popup says "Save
   with Enter, or press Esc to discard your changes". **An Edit closes with the mouse
   too** (owner, 2026-10-03: Esc was the only way out): a **Cancel** button sits beside
   Save where "Esc to cancel" was written, and a click away closes an Edit nothing was
   changed in. One with changes stays through a click away, so nothing typed is lost;
   Cancel or Esc drops it. **⌘⇧Z redoes** (Ctrl+Y or Ctrl+Shift+Z on
   Windows), and any new action clears what could be redone. The history lasts for the
   session and isn't saved.
10. **Confirming a scheduled item means it happened now.** Confirming before its due
    date posts it today, never on a future date, and the toast says so ("Zaisan
    Residence confirmed early · ₮1,800,000 · posted today, 09.16").
    **Confirm opens the bill to check its amount** (owner's call, option A of three,
    from review finding L: "some bills are hard to predict"). It turns the row into
    the editor with the amount selected (after its `+`, so typing the figure can't
    turn money in into money out). **A bill not due yet is dated today; an overdue bill
    or transfer keeps its due date**, since a standing order or auto-pay left then, and
    a statement will show it then (both review passes: dating it today moved it
    silently and broke the next reconcile). **Overdue money in is dated today** (owner's
    call): late means it didn't come on its date, and dating a late salary back put
    money in the balance before it arrived; Enter (or the row's Confirm
    button) confirms whatever it says, so a bill that matched costs one keystroke. The
    date can be changed to the day it really went out, but not to a future day (the
    calendar greys them). When the amount changed, the toast names the plan:
    "Electricity confirmed · ₮64,210, planned ₮60,000", and when the date isn't the
    planned one it says so ("· posted 09.12"). Esc leaves it scheduled.
    Rejected: posting at once with "Change amount" in the toast (B), easy to miss for
    bills that usually vary, and marking some scheduled items "amount varies" (C), a
    setting to maintain.
    **Money in confirmed short can stay owed** (owner's call, after a committee of three:
    household money, design, ledger integrity). When a salary or refund is
    confirmed below plan, a line under the amount reads "₮1,250,000 less than planned:
    (•) Still owed, due 10.10 ( ) Paid in full". **Still owed is chosen when more than a tenth is
    missing** (owner's call; otherwise Paid in full, since take-home pay and refunds
    after an exchange rate move vary a little), so Enter keeps
    the rest scheduled on the planned date (payee, memo and category as confirmed) in
    the same write. Past that date it's late, so rule 2 leaves it out of the forecast and names
    it. A remainder nobody wanted is visible and one Delete away; a forgotten one would
    vanish. The toast says "· ₮1,250,000 still owed, due 10.10", and one Undo puts back
    the single planned row. Bills never see the line: one that came in lower owes
    nothing more. Nor do transfers between the user's own accounts: moving less is
    their own decision, and a kept remainder would count in the forecast (late
    transfers count) as money that was never going to move (both review passes). Wording was the owner's pick ("Rest still coming" was disliked;
    rejected: "Expect the rest / That's all", "Keep ₮X scheduled / Drop it"). Rejected
    designs: a toast action (toasts are missed), keeping the rest automatically (varying
    income would leave a remainder every month), "Paid in full" as the default (a
    forgotten remainder disappears), and waiting for recurring schedules (they make next
    month's salary, not this month's shortfall).
11. **A future-dated manual entry is scheduled**, not posted. It shows in the forecast
    and in Scheduled but in no balance until confirmed. The same applies when an edit
    moves a posted transaction into the future.
12. **Editing happens in place, in the same row as adding.** Double-click a row (or
    select it and press Enter, or click Edit in its action bar) and it becomes the
    entry row, filled in, with a memo line and the cursor in the cell that was clicked.
    A single click only selects, with no delay, because double-click is detected from
    two single clicks. **A row opening into the editor, or its action bar, grows smoothly** and
    shrinks back when it closes (owner's request): 180 ms, ease out, from whatever
    height it has at that moment, so a double-click (bar, then editor) eases the whole
    way instead of jumping. The new-transaction row opens the same way (160 ms). A
    window resize doesn't animate. Instant with the OS reduced-motion setting. Enter or Save keeps the changes, Esc cancels, and Undo restores
    the whole transaction. Clicking another row with unsaved changes doesn't discard
    them; it says how to save or cancel. Reconciled rows don't open, and a message says
    why.
13. **Plain-key shortcuts never steal typing.** C, Enter and Esc act on the
    selected row only while no text field has focus. **No key deletes a row**
    (owner, 2026-12-13; see "No key deletes a row" below). Clicking a row takes focus out
    of any field.
14. **The sidebar is organized by section (option A of three considered).** Ledger,
    Budget and Savings are section headers in one sidebar. The section you're in
    expands; the others collapse to one line. Under Ledger are the accounts, grouped.
    Net worth stays pinned at the bottom. Budget and Savings are placeholders marked
    "Later" that open a "Not built yet" page. **"Savings" is a working name** until the
    section is defined. Rejected: an icon rail plus a per-section panel (B), and
    accounts-only sidebar with sections as a top switch (C). "All accounts" was first held back
    for cross-account search; the owner asked for it with categories (rule 23).
    **Opening a section spills its contents down** (owner's request): the space opens
    and the items fade and drop into place one after another, top to bottom, while
    the sections below slide down. Opening takes 360 ms and
    closing plays back in 200 ms. With the OS reduced-motion setting on, it opens
    instantly. Any section's contents can use it (`_Spill`); only Ledger has
    contents today. The timing is a first version and can be tuned.
    **No chevron on section headers** (owner's correction): a chevron promises a
    toggle, where clicking an open section closes it again. Here clicking a section
    switches to it, and it stays open until you pick another. The blue icon and bold
    label already mark the current section. Accounts line up with the section label.
    **A coral dot after an account's name says its forecast runs out** (2026-10-05;
    see "From the 2026-10-05 call" below).
15. **The date field opens a calendar under it (option A of three considered).** It
    shows while the date field has focus, styled in Midnight, Monday first. Typing
    still works and the calendar follows it to the typed month. Clicking a day fills
    the date and moves to Payee; Esc closes the calendar first, and a second Esc
    reaches the row. The selected day is filled blue and today is underlined. **Days
    after today are gold**, because picking one schedules the transaction (rule 11);
    hovering or selecting one says "After today · it will be scheduled". It marks
    nothing else. The same calendar opens when editing a transaction's date. Rejected:
    Today/Yesterday buttons under the calendar (B), since the field already starts on
    today, and Flutter's modal date picker dialog (C), which looks stock, blocks
    typing and pulls you out of the row.
16. **Reconcile happens in the header (option A of three considered).** An outlined
    Reconcile button sits beside "Last reconciled on…". The reconciled line itself
    still filters, like the other key lines. The balance sum is replaced by
    Statement date (today by default; the calendar can't pick future days), Bank
    balance ("Bank says you owe" on credit accounts, entered as a positive number),
    Cleared here, and **Off by**. The forecast stays beside it. Bank balance starts
    filled with the cleared total, so if it already matches, reconciling takes one
    click. The register narrows to rows not yet reconciled up to the statement date,
    labeled "Not reconciled, through …", where rows are marked cleared the usual way
    (symbol click or C). "Off by" updates live and reads "Matches" in green at zero.
    **Bank balance starts empty, with the cursor in it** (owner: "that's bad" about the
    old prefill). It used to start at the cleared total, so Reconcile then Enter locked
    everything without anyone reading the bank's number. Next to the empty field: "Not
    the “available” balance" (bank apps show one that takes off pending holds and won't
    match). **Lock stays disabled until the numbers match.** When they don't, the panel
    helps find why: "Bank is lower" or "Bank is higher" (opposite causes), and a line
    naming the one row whose amount is exactly the difference, if exactly one is ("Unitel
    on 09.16 is ₮30,000 and isn't cleared", "… cleared here · not at the bank yet?",
    "… dated 09.18, after the statement"); otherwise "Clear the rows your bank shows".
    While reconciling, the last column is **Cleared balance**, a running total of cleared
    rows only, to compare line by line with the statement; uncleared rows show none.
    **A difference nobody can find goes in as a named adjustment** (owner's call). In
    place of the disabled Lock, an outlined (not gold) "Add ₮30,000 adjustment and lock"
    posts one cleared "Reconcile adjustment" row on the statement date against a
    "Balance adjustments" account (equity, like opening balances, so never spending), and
    locks it with the rest. Its toast says "· ₮30,000 adjustment added", and Undo removes
    the adjustment with the locks. Rejected: staying strict with only the finding aids
    (people would make up a spending row to force a match). The button
    names how many rows it locks. Locking marks this account's cleared entries up to
    the date reconciled, records the statement, and offers Undo. The other side of a
    transfer isn't locked. Esc cancels (after closing the calendar). A date before the
    last reconciliation or after today is refused with a reason. Rejected: a yes/no
    "does your bank show X?" first step (B), which invites clicking Yes without
    checking, and waiting for bank import (C). Import can reuse the "Off by" line.
    **A reconcile can be taken back at any time, not just this session** (owner's
    call). A locked row's bar says "Reconciled on 09.10 · locked because it matches
    that statement". Rows locked by the account's newest reconcile also get **Undo this
    reconcile**, which puts that reconcile's rows back to cleared. Reconciles come
    undone newest first, so every lock left in place still matches its statement.
    Later reconciles that locked nothing go with it. The toast has Undo, and ⌘Z / ⌘⇧Z
    work too. Each entry stores the reconcile that locked it (schema version 2);
    older data was linked to the first statement dated on or after each row. **Only
    an account's own side is ever reconciled**, and always by a statement. Older data
    also locked category, opening-balance and statement-less sides, which made rows
    look unlocked but refuse edits, or stay locked forever. Schema version 3 puts those
    back to cleared. The database also refuses statement dates out of order, and
    the forecast offers no clicks while a reconcile is open (the register hides
    scheduled rows then; see "The chart has one hover owner and one focus stop").

17. **A transfer says which way it goes before it's added** (owner's call, from
    budget-app review finding H). While the category is "→ Account", a line under
    category and amount, level with the memo line, reads "₮640,200.00 from TDB
    Checking to Golomt Visa", and "Swap" turns it around (it adds or removes the
    `+`). The category reads "→ Golomt Visa" whichever way the money goes, so a
    transfer entered from the receiving account used to go the wrong way unnoticed.
    Editing a transfer shows the same line; on a reconciled one there's no Swap.
18. **"Move to" fixes a transaction entered in the wrong account** (owner's call,
    finding I). It sits in the row's action bar, after clearing, and lists the other
    accounts. Only this account's side moves; date, amount, payee and category stay.
    **The moved side starts uncleared**, because the other bank hasn't been checked,
    and the toast says so ("· uncleared there until it clears"). Not offered on
    reconciled rows (either side), opening balances, or onto a transfer's own other
    side. ⌘Z puts it back as it was, cleared state included.
19. **Backups stay on this machine** (owner's call, finding K). Once a day, when the
    app opens (and hourly while it stays open), a copy goes to `Backups/` beside the
    database. **Kept: the newest 14, plus the first copy of each of the last 12
    months** (owner's call, from the review: a mistake found a month later still has
    a copy from before it). **Backups live in Settings** (owner's call: "where we'll
    have other settings"). A gear labelled "Settings" sits at the bottom of the sidebar, just above the Net
    worth section, lined up under the section icons (owner's corrections: it started
    right of Net worth, then left of it, and got its label), and opens a Settings page in the main area (option A; rejected: a menu
    from the gear, too small for status or later settings, and a gear beside search
    in every account's header). The page's first section, Backups, shows the daily
    copy ("Today 09:30 · on this computer"), what's kept, and two buttons. They first
    sat as links under Net worth. **"Back up to…"** saves a copy wherever the user
    picks (another drive, a USB stick); the toast names the file. The automatic copies
    share a disk with the data, which is why it exists. **"Restore from…"** sits beside
    it (owner's call). The picker opens on the daily
    copies. Nothing is replaced until a dialog shows the backup's date and time, what
    it holds and what's here now ("19 transactions · 4 accounts"); Enter or Restore
    confirms. What's here is saved first, the toast says so, and Undo (or ⌘Z) brings it
    back. A restore clears the earlier undo history, since those actions point at rows
    it replaced. A backup from an older version is upgraded on the way in; one from a
    newer version, a damaged file, or a file that isn't a BetterBudget backup is
    refused with a reason. Rejected: copying a file over the data by hand, which can
    corrupt it (SQLite's `-wal` file stays behind). **A failing daily copy says so**
    (owner's call), once the newest copy is over two days old; a single failed hour
    stays quiet. The gear gets a coral dot, and Settings says "Failing · the last one
    is from …" in coral.
    **A month without a copy off this computer is said under Net worth** (owner's
    call, 2026-10-09, of two: there, seen on every page, or only in Settings beside
    "Back up to…"). The daily copies share a disk with the ledger. Once "Back up
    to…" hasn't been used for more than 30 days, a small line in plain ink under
    the Net worth figure reads "Last backup 41 days ago", or "No backup yet" when it
    never has been (first "Last copied elsewhere 41 days ago", which the owner read
    as another machine having backed it up: "Did it actually detect that someone on
    another machine backed it up somewhere else?" It says only what this computer
    did, in the button's word) (counted from the day this
    computer first looked, so a new ledger isn't told on its first day). It opens
    Settings, where a "Backed up" line above the button says when, or "Not yet ·
    Back up to… saves a copy to another drive". Never while the ledger is stored
    in a folder, nor in setup. It is a heads-up, so no dot and no coral. The date
    is this computer's own, in a small file beside the ledger (`copied-elsewhere`),
    not in the ledger, where a restore would turn it back.
    Backups are unencrypted until SQLCipher; that work must encrypt or remove them.
    **Start over** (owner, 2026-09-24, for the alpha: "a clean start with no demo
    accounts") is the last section of Settings: "Start a new ledger…" opens a coral
    warning with what goes ("19 transactions · 4 accounts · 1 reconcile", then pay,
    payees, and the Budget and Savings settings) and a box, ticked by default, to
    keep the open categories with no rows (a default, not a required choice). What's
    here is saved first as `before-new-ledger-….sqlite` in `Backups/`; Undo or ⌘Z
    puts it back, and Restore from… can later. It clears the undo history like a
    restore. A ledger emptied this way stays empty: the demo data only fills a file
    that has never had a ledger started in it.
    **Made plain that everything goes** (owner, 2026-09-29: "it needs to be more clear
    that all their old stuff will go away"; option A of three). "Start a new ledger"
    read like adding a second ledger, so it's **"Erase everything and start over…"**,
    and the card says it erases every account and transaction (no "Done trying
    things out?" in front: owner removed it, 2026-09-29). The dialog, titled
    "Erase everything and start over?", lists under "All of this is erased:" each
    account by name with its balance as the sidebar shows it ("₮640,200 owed"), the
    transactions with their first and last dates, then pay, reconciles, payees and
    settings, and says "You start with no accounts and no money in the app." **The
    categories are a visible choice** (owner: "the option to leave the categories or
    delete them should be clearly visible"): "Your 15 categories" with "Keep them,
    empty" (default) or "Erase them too", and a line saying what each means. The
    button reads "Erase everything"; the toast "Everything erased · what you had is
    saved in Backups". Still one click, saved first, undoable (warn, don't block).
    Rejected: stronger words with counts only (B), and a before/after comparison
    (C). The recovery-key screen's "Start a new ledger instead…" keeps its name: it
    moves the old ledger aside, not erasing it.

20. **Old items say on the row why Working may be off** (owner's call, option A of
    three, from review finding G). Working leaves out scheduled rows and keeps
    uncleared ones, so two kinds of old row skew it without a word. **A scheduled row
    past its date** says "· due 7 days ago" in gold after the payee, in place of "next
    of N scheduled" (the Scheduled tab counts them). It isn't in Working until
    confirmed, though it probably happened; the forecast already counts it as due today.
    **An uncleared row 14 days old or more** says "· not cleared for 34 days" after its
    memo, a shade brighter than the memo. Card holds usually drop within that, so it
    may never have happened (cancelled, or entered twice) yet still lowers Working.
    Nothing changes Working by age on its own. Rejected: a header line that filters to
    these rows (B), and both (C).

    **Changed 2026-10-09** (the owner said to work the open items; each was built as
    it had been recommended in STATUS, then refined by the two reviews). **The
    uncleared note goes by the statement, not by age, once an account has been
    reconciled**: a row the last statement should have had says "· not on the 09.10
    statement", since a statement that didn't have it is the reason to doubt it. By
    age it was noise for someone who reconciles monthly. "Should have had" leaves
    out a row from the statement's last 3 days (30 on a card or loan): that is a
    hold the statement was too early for. An account never reconciled still counts
    days ("not cleared for 34 days") from 14, and from 30 on a card or loan, where a
    hold from abroad sits 20 to 30 days; a row newer than the last statement says
    its age only from 45 days, for the account reconciled once and then left. A cash
    account never says it: nothing clears cash. **A late bill counts the other late
    ones**: All shows only the first scheduled row, so it reads "· due 7 days ago ·
    1 more overdue", and the count opens the Scheduled tab as "next of N scheduled"
    does ("2 overdue" read as two others). **What's said of a scheduled row goes
    under its name** (#556, 2026-11-23; the owner: "I can't read the text on this
    entry, and hovering over it or clicking it doesn't tell me what it says"), as
    a posted row's memo does: "due 7 days ago · not in your balance yet · 1 more
    overdue", the account in All, or "next of 4 scheduled", on a line of its own
    that wraps rather than being cut. **Confirm names a row already in**
    (since 2026-10-21 the bill's row says it without Confirm: see "A bill paid
    another way" under rule 27). Confirming a late bill that was typed from the bank
    app, or imported, put it in twice. A row for it is one the
    same way, dated from 6 days before the bill to 6 days after (a week would find
    last week's weekly bill), or up to today when the bill is late, with the same
    payee; failing that, for a category's bill, a row in that category for between
    half and twice the amount. **The payee may be the bank's spelling of it** (owner,
    2026-10-09, "Fix these"): "МОБИКОМ КОРПОРАЦИ ХХК" is a bill called Mobicom, told
    by putting both in lower-case Latin letters, with c and k, kh and h, w and v, y
    and i made one, and seeing whether one holds the other (a name under four
    letters has to be the whole of it). Last, a row still in Not categorized, as
    an import leaves it, counts when it is for exactly the bill's amount. The
    surest kind wins, then one in the bill's own account, then the nearest date.
    **The line leads to its row**: clicked,
    the row it names is outlined and the list scrolls just far enough to show it;
    in the Scheduled tab, which lists no such rows, the row is drawn under the
    line. Confirm is still there (warn, don't block). A payday is not looked
    for: money in is made a pay's paycheck from its own row's Category. **The Move
    popup has Show**, which opens the account the row went to with the row chosen
    (a scheduled one in the Scheduled tab). **Not built: a `+` put in the amount
    when a payee's last row was money in.** It was on the same list, and it is a
    guess filled into a field, which the owner sent back on 2026-10-08 ("Don't
    autofill").

21. **Accounts are added and managed where they're used** (owner's call, option A of
    three). A quiet "+ Add account" sits under the accounts in the sidebar and opens a
    form in the main area: a name ("New account" if left empty) and a kind, Bank account
    (already chosen) or Credit card. A bank field was left out because nothing shows it.
    **A new account's first screen asks what's in it** ("What do you owe on it
    today?" on a card), with a date. The answer becomes a cleared opening balance, so
    the first reconcile starts from it. Left empty, the account starts at ₮0 with the
    entry row open. **The name renames in place** when clicked (Enter or leaving the
    field saves, Esc cancels). A ⋯ beside it holds Rename, Change to credit card / bank
    account, Archive… and Delete…. **Right-clicking an account in the sidebar opens the
    same menu** (owner's request, after trying it). The account stays lit while the
    menu is open, and Rename there opens the account with its name ready to edit.
    Every action undoes with ⌘Z. Rejected: an Accounts
    page in Settings (B, managing accounts away from the ledger) and typing a new
    account straight into the sidebar (C, no place to ask the kind).
    **Warn, don't block** (owner, 2026-09-18: "I really hate it when a developer tries
    to save me from myself"). The first design allowed archiving only at a zero
    balance and deleting only an account with no rows. Now both are always allowed,
    and a dialog says exactly what will happen first. **Archive** takes the account
    out of the sidebar, transfers and Move to, but keeps it in net worth. It asks
    only when something is left behind ("₮4,182,450 is still in it…", "4 scheduled
    rows … won't show in any forecast"). Settings lists archived accounts with "Show in
    sidebar". **Delete is stark and final** (owner's correction: don't promise it
    can be brought back). The title is coral, and the dialog gives the rows that go and
    how many were reconciled, how far net worth moves, and where transfers stay. The
    button names the account, and Enter doesn't press it. The toast has no Undo,
    though ⌘Z still works as it does for everything in the session (the dialog doesn't
    say it can't be undone, since that wouldn't be true). **Deleting an account never
    changes another account** (owner's call). Its transfers stay on the other account
    as "TDB Checking (deleted)", so balances, cleared totals and reconciles there are
    untouched, and a lock that came from the deleted account's statements lifts.
    Rejected: turning those transfers into ordinary rows with no category, which hides
    where the money came from.
    **From the reviews** (decided along the lines above):
    - The second kind is **"Card or loan"**, with a hint naming loans and Storepay.
      Salary loans, mortgages and buy-now-pay-later all show as owed. The form says
      accounts are in tugrik for now.
    - The start hint shows before anything is typed. On a card it says "what you've
      used, not the available limit". The question follows the date ("What was in it
      on 08.31?").
    - After a balance, the entry row opens, because the bank's number already
      includes everything cleared. **No toast** (owner's correction, 2026-09-30: the
      account was just made on purpose; it used to say "Started at … · add only what
      hasn't settled yet"). ⌘Z still takes the balance back, and Esc on the entry row
      leaves ⌘Z working without a click. The opening row's category reads **"Opening
      balance"**, singular like its payee (owner, 2026-09-30; was "Opening balances").
    - **Changing the kind flips an unreconciled opening balance**, since it was typed
      in the kind's own sign. Changing back flips it back.
    - The archive warning separates bills (dropped from every forecast) from scheduled
      transfers (still on the other account's forecast). The delete warning names
      scheduled transfers that stay.
    - Balances in the warnings read "₮3,000 overdrawn" or "₮5,000 in credit: the bank
      owes you", and show the fraction when there is one.
    - Net worth adds "incl. ₮X in archived" when archived accounts hold anything.
    - Deleting an account with no rows and no transfers skips the dialog.
    - Undo of adding an account only works while it is still empty.
    - The database refuses new rows in a deleted account.

22. **Categories are managed on the Budget screen** (owner's call). Categories belong
    to both the ledger and the budget, and one place should own them. The Budget
    screen is where every category will be a line, so its first version is just the
    list. It is grouped Spending and Income, and each category shows "42 rows · last
    09.12 · 1 scheduled", which is what decides whether to keep, merge or archive it.
    There are **no ₮ amounts yet**; the budget model (envelopes or targets, still open)
    adds its columns to these rows. Budget no longer says "Later". Rejected, and
    first recommended: a Categories page under Ledger, which would have become a second
    place once the budget came; and a top-level Categories section, for the same
    reason. **Add category** opens an inline row (name, Spending or Income; income ends
    a forecast, like payday). **Click a name to rename it**; ⋯ or a right-click gives
    Rename, Change to income / spending, Archive and Delete…, like accounts (rule 21).
    (Replaced 2026-10-02 by rule 29: the menu is Edit and Delete, and the rest is in
    Edit.)
    **Archive** needs no dialog, since nothing is lost: the category leaves the menus
    and the entry row, and its rows keep its name. "Show archived (n)" lists archived
    categories with "Show in menus". **Delete with rows asks where they go** ("1 row is
    filed under it. It moves to: [Groceries]"), then merges. The rows are moved, not
    lost, so this isn't a block. Deleted rows move too, so undoing their delete
    later finds a live category. An empty category just goes, with ⌘Z.
    **A new category can be made while typing a transaction.** In the entry row, a
    name that isn't a category shows "+ New category 'Coffee'" in the list and a gold
    "new category" note, so a typo is visible before saving. Saving makes it (income
    if the amount had `+`), and the toast says "Nomin Coffee added · new category
    'Coffee'". One ⌘Z takes both back. "Gro" plus Enter still picks Groceries: the
    "+ New" line never counts as a match.
    **From the reviews** (decided along the lines above):
    - An archived category's name is still known. Editing or confirming one of its
      rows keeps it; only the lists leave it out. The first build treated it as new
      and quietly made a second one.
    - A typed name becomes a category only when that's clearly meant: "+ New" was
      picked, or the name looks like nothing else. If it's part of another name,
      saving from another field says "'Gro' isn't a category · pick Groceries, or +
      New category". If it's an account's name, it says "Did you mean '→ Golomt
      Visa'?". This protects against slips; it doesn't refuse anything, since "+ New"
      is always there.
    - The note says "new income category" when the amount has `+`, and it stays
      beside a calculator sum.
    - The category and its row are one write, and one undo takes both.
    - No duplicates: adding a name that exists (any case) says so. If it's archived,
      it comes back instead. Renaming onto another category's name offers "Merge
      Gifts into Entertainment?", the same operation as delete-with-move.
    - Delete counts deleted rows too, so undoing their delete later finds a category.
      The dialog says how many are scheduled, and when moving between spending and
      income it says what changes.
    - A split merged into its own other line shows the category twice. Balances are
      right; accepted until splits can be edited.
    - The Add category row stays open for the next one. Dates from another year show
      in full. Names sort ignoring case.
    - The database refuses category actions on anything that isn't a live category.

23. **All accounts is a view under Ledger** (owner's request, from clicking a
    category's usage). "All accounts" sits above the account groups in the sidebar
    and shows every account's rows in one register. **The last column is Account**,
    in place of Balance: a running total mixing checking, a card and cash means
    nothing. **A transfer shows once**, from the account the money leaves ("To Khan
    Savings" in TDB Checking's row). Scheduled rows name their account where one
    account's register says "next of 4 scheduled". **Adding a row asks for the
    account** (owner's call: the dropdown is for adding, not filtering). It's a
    dropdown in the Account column that starts on the account last open and stays
    on the last one picked, so a batch from one account is picked once. The note and
    Add move to a line under it. A row's own actions (edit, clear, categorize, Move
    to, delete, confirm) work on its own account. **Nothing sits above the register
    but filters** (owner's call, option A): net worth is in the sidebar, and the
    forecast and reconcile stay per account, since "will I make it to payday?" and a
    statement are about one account. Rejected: a slim summary line (B) and a
    combined forecast (C). **Clicking a category's usage on the Budget screen**
    ("2 rows · last 09.16") opens All accounts with a chip, "Category: Groceries ✕",
    and what matched: "2 rows · ₮276,650.50 spent". A split counts only its line in
    that category. ✕ or Esc takes the filter off. This is the first slice of Search
    (roadmap item 10): chips for account, date and amount can join it.
    **From the reviews** (decided along the lines above):
    - **The picker starts on the account last open each time All accounts is
      opened, then stays on the last pick for the batch.** A pick from days ago
      doesn't carry on. (The first build reset after every save, so the second row
      of a batch went to the wrong account.) It comes after Amount in Tab order.
      With an account chosen, Enter adds; Space or ↓ opens the list. Keys pressed
      on it never reach the row shortcuts, and hovering its list doesn't close an
      empty row.
    - Nothing moves money to its own account (enforced in the database). "→ Cash
      wallet" from Cash wallet says "Can't transfer to the same account".
    - **A transfer's symbol shows the less settled side**, with a tooltip naming
      it ("In Golomt Visa: Uncleared…"). Clicking clears that side, and
      Uncleared counts it. "Has my card payment landed?" can be answered here.
    - A transfer is shown from an open account's side before an archived one's.
    - Scheduled rows name their account even when overdue ("· due 3 days ago ·
      TDB Checking"). Search matches account names too.
    - **A new row that won't show under the filter or search says where it
      went** ("Nomin added to Cash wallet · not in this view"), so it isn't typed
      twice.
    - The filter line counts the posted rows its total covers, gives the span,
      and counts scheduled rows apart: "2 rows · ₮276,650.50 spent since
      2026.09.12 · 1 scheduled". More back than spent reads "refunded".
    - Rename, Add account and "Show in sidebar" from All accounts open that
      account. Switching views with an unsaved edit stops, as clicking another
      row does.

24. **Pay: paydays end the forecast, and the app asks for pay** (owner's calls,
    2026-09-19). **Only a payday income ends a forecast** (option A of three).
    Income categories carry a payday mark: on for Salary and Pension (every existing
    income category kept it when upgraded), off for the rest. Child allowance on the
    12th no longer ends the forecast before rent on the 20th. Toggle it with "Mark as
    payday" / "Not a payday" in the category's ⋯ (in Edit since rule 29). Rejected: ending the forecast at
    the first income big enough to cover the bills (B), and always forecasting 30
    days (C). **Putting in pay** (option A): a pay setup names the category, the
    account it's paid into, who from (optional), whether it's about the same each
    time or varies, the amount, and when it comes (monthly on a day, twice a month,
    or every N weeks from a payday), with a weekend payday moved to the Friday
    before or the Monday after, or **kept on its day** (owner, 2026-09-30: "some
    people are paid on a Saturday"; "Keep the day", schema v9). It opens from the forecast, from a payday category
    on the Budget screen ("payday · pay not set up", gold, until it is; or
    "payday · ₮2,100,000 or more on the 10th and 25th · next 09.25"), and from
    Settings. **The next payday is always scheduled from the plan**: saving
    schedules one, and confirming it schedules the one after at the planned
    amount, whatever came. Rejected: a Pay section only in Settings (B), and
    prompting after each payday with nothing scheduled (C). **The app keeps asking
    until there's pay:** an account's forecast with no payday to run to says
    "Next 30 days · no payday ahead · Add your pay →" in gold.
    **The forecast runs through the next pay period** (owner's call, 2026-09-30,
    option A of three; before, it stopped at the next payday, so with payday
    tomorrow it showed one day). From today, the next paycheck is a step up (its
    date labelled under a green line), and the forecast ends as the paycheck after
    it lands, a date from the pay plan (only the next payday is ever scheduled).
    The label reads "Until your 10.15 paycheck" (first tried "Through the next pay
    period"; owner, 2026-09-30: a new user can't tell what it means). Bills on that last payday count;
    money in on it doesn't, except a transfer. Without a plan (pay scheduled by
    hand, or a bonus while the plan's own payday is scheduled) it ends at payday as
    before. Rejected: at least 30 days, ending on a payday (B), and the next payday
    unless it's within a week (C). **It has to read for someone new** (owner's
    correction, 2026-09-30, on a flat line with a jump under "Never below today's
    ₮4,289,291": "What does it mean?"; option A of three). With pay but no bills,
    there's no chart: a list under a bold, centered **"Forecast"** title: "Today's
    balance ₮X", then each payday as "10.01 Expected income +₮Y" and "10.15 Expected
    income +₮Y" (the app doesn't know what kind of income it is; "Pay" and "Next
    pay" were wrong, since the first one is the next pay), then "Nothing has been
    budgeted. Once you fill out your budget, this area will show you a forecast."
    (owner's wording, 2026-09-30; it replaced a hint and an "Add a bill" link they
    called AI-speak). That sentence shows only while no category in use has a
    plan or an amount assigned; with a budget but no bills in this account, the
    line above already says there are none, and nothing is added (#129). Every state has the "Forecast" title. With bills, the chart names its amounts beside their points:
    where it starts, the lowest point, and "+₮Y pay" on the paycheck's step (one
    that would cover another is left off). Rejected: a labeled chart even with no
    bills (B), and always a list, no chart (C). **From the reviews:** the headline
    says "Lowest ₮X, today" when nothing goes under today's balance, and "Lowest ₮X
    on 10.01, after payday" when the low leans on the paycheck; the lines under it
    say "through 10.10" (that day's bills count), not "before"; a moved split
    paycheck is matched to its payday by amount. Left for later: a "scheduled bills
    only" note, following the budget's own pay schedule when two earners share an
    account, cents in the forecast for dollar accounts, and a late paycheck making
    the span swing (30 days on payday morning, two periods the day after).
    **Pay that varies is an estimate on the low side** (owner: "better to have too
    much money than too little"). The setup's amount reads "Expect at least", with
    the advice that the forecast counts on it. Your last paychecks' lowest and highest
    show beside it. Typing more than some of them says so in gold ("Higher than 2 of
    your last 6 paychecks: the forecast may look better than it'll be"), and it
    still saves. Confirming under the estimate isn't "still owed". The toast says
    "₮180,000 under the estimate", and the payday card says "at least, an
    estimate". When the last three came in over 5% above it, the Budget screen line
    says "Last 3 came in above ₮X · raise the estimate?". Nothing changes the
    estimate but the user.
    **Budget by month or pay period, the user's choice** (owner's call: people
    paid every two weeks). ~~It's in the pay setup and in Settings ("Budget by: Month
    / Pay period")~~ Since 2026-10-05 it's a view on the Budget page, and each
    category has its own period (see "Two earners" below); it starts on Month. A
    pay period needs a pay schedule; with two earners, whose pay it follows is the
    choice. Every-two-weeks pay notes "26
    paydays a year: two months a year have three". For now it decides the span of a
    category's rows opened from Budget: a "This month · 09.01–09.30" (or "This pay
    period") chip, removed with ✕ or Esc for all time. The budget's periods will use
    the same setting.
    **From the reviews** (decided along the lines above):
    - **Early or late pay belongs to its planned payday.** Pay confirmed on the
      23rd for the 25th schedules next month's, not the 25th again. A payday the
      user deletes (unpaid leave) stays skipped. Paydays the app takes away itself
      (a changed plan, an undo) are unlinked, so they don't count as skipped.
    - **A salary the user had scheduled by hand** within a week of the first
      payday is taken over by the new schedule, and undo brings it back.
      Since 2026-12-26 it is asked about instead ("Expected paycheck, or extra money?").
    - While a payday is overdue, the next one is scheduled too, so the forecast
      still has a payday to run to.
    - Confirming a bill never touches pay; confirming a payday schedules only its
      own schedule's next one.
    - An every-N-weeks start date later than today is the first payday.
    - **"Add your pay" asks only while there's no pay set up anywhere.** Once
      there is, accounts that pay doesn't go into say plainly "Next 30 days". A
      click can't start a second Salary by mistake.
    - The amount is labelled "Each payday". For twice a month and every N weeks,
      the summary adds "about ₮X a month", so a monthly figure typed by mistake
      shows as double before saving. "It varies" says to leave bonuses out.
      Estimates and history come from the schedule's own paychecks, not
      everything filed under Salary.
    - **Nudges point the safe way.** Pay that varies suggests raising the
      estimate only when the *lowest* of the last six beat it by 5%. Pay that's
      the same notices when the last two came in alike and off the plan ("Last 2
      came in at ₮X, less than planned · update it?").
    - Undo puts back exactly which schedule the budget ran by, and a category's
      payday mark. Editing a schedule no longer re-marks a category the user set
      to "Not a payday".
    - Paydays skip archived or deleted accounts and categories. Settings says
      so ("(archived · no paydays until it's back)"), names two earners by
      employer, and the dialog says which pay the budget follows when it's
      another's.
    - Date arithmetic is in calendar days, safe across daylight saving. A
      restore schedules paydays as a launch does.
    **Two amounts, and no regular pay** (owner said yes to both, 2026-09-29):
    - **Twice a month can have a different amount each paycheck** (an advance on
      the 10th, the rest on the 25th). The default stays one amount: "The same each
      paycheck" / "A different amount each paycheck" shows under the amount once
      "Twice a month" is picked, and the second choice turns the amount into
      "On the 10th" and "On the 25th", earlier day first. (Owner's correction,
      2026-09-29: "a different amount each day" was misleading; it's each
      paycheck.) Each payday is
      scheduled at its own day's amount, a weekend move included; the summary
      shows the next payday's amount and "about" the two added together. The
      Budget screen and Settings say "₮500,000 on the 10th and ₮1,600,000 on
      the 25th". Estimates and nudges compare each paycheck with its own day's
      plan, so an advance never reads as a short paycheck. The "higher than
      your last paychecks" warning is off for split pay (its history mixes
      advances and the rest). The same amount typed twice saves as one.
      Stored as a second amount on the schedule (schema v7).
    - **"I don't have regular pay"** sits bottom left in "Add your pay" while
      there's no pay anywhere (self-employed, between jobs). It turns off the
      forecast's "Add your pay →" and the Budget screen's gold "pay not set
      up" (it reads "payday · no regular pay"). Settings says "You said you
      don't have regular pay, so the forecast doesn't ask for it" with **Ask me
      again**; "Add your pay" stays in Settings the whole time. ⌘Z undoes
      either.
    - From the code review (decided along those lines): going back to one
      amount (same both days, or another rule) keeps the larger of the two,
      since the advance alone would undercount pay. Split pay confirmed late
      belongs to the payday whose amount it matches (an advance on the 18th is
      still the 10th's, and the rest on the 25th stays scheduled). Both days on
      the 28th or later warn in gold that shorter months have one payday, not
      two. Adding pay after "I don't have regular pay" clears the saying, and
      undo brings it back; the button isn't offered again once it's set.
25. **Savings is the steps to getting financially prepared** (owner's calls,
    2026-09-19). **The six steps below became four on 2026-10-09** ("Four Savings
    steps"); how a step works is as written here unless that section says
    otherwise. It follows the order of the Church's *Personal Finances for
    Self-Reliance* course ("What Is My Current Financial Priority?", chapter 5;
    see [self-reliance-course.md](../self-reliance-course.md)), **for everyone**.
    Tithing is left out: "I'm not going to push tithing. I want to push getting
    financially prepared." Six steps: one month of expenses set aside; health
    coverage; no consumer debt; 3 to 6 months set aside; saving for retirement;
    paying off the mortgage and student loans. **Option A of three** (a ladder).
    Rejected: B, the payday split (tithing, then the fund, then the rest) as the
    section itself (it may come with the budget), and C, a course companion with
    weekly lessons (courses may be added later). Also set aside for now: the
    earlier Growth page, balance sheet and goals concepts
    ([personas.md](../personas.md) §2).
    **How it works** (decided along those lines):
    - Every step shows. **The current step is the first not done** ("Now",
      outlined in blue); done steps have a green check. Nothing is locked: any
      step can be **set aside** from its ⋯ and brought back (warn, don't block). (On screen since 2026-10-26: "Skip this step for now", and the step reads "Skipped for now": "set aside" is the app's word for money, so a step set aside looked saved.)
    - **A month is a month of expenses, not pay** (the course's own wording):
      the average of spending categories over the last 3 months (or since the
      ledger began, from 4 weeks), rounded up. Refunds count against it; transfers,
      card payments and opening balances don't. The user can type their own
      ("as you typed it"); emptying it goes back to the average. With under 4
      weeks of rows it asks for one.
    - **The fund lives in accounts the user picks** ("Kept in Khan Savings",
      a menu of bank accounts). Until one is picked, step 1 isn't done whatever
      is saved.
    - **Consumer debt** is every card or loan owing, unless marked a mortgage, a
      student loan, or "paid in full every month" (a card used for convenience).
      Each shows its balance, smallest first, with the course's advice: extra
      on one at a time, smallest balance or highest interest first, then roll
      its payment into the next. While step 1 is current, it names the debts to
      pay only minimums on.
    - **Health coverage and retirement are the user's answers** (the money
      usually never passes through the ledger). "Not yet" is the default.
    - The bigger fund aims for 3 months unless the user picks 4, 5 or 6.
    - Answers are quiet clicks (like clearing a row); marking an account, a
      typed month and setting a step aside toast. All of them undo and redo.
    - Stored as an account role and a small preferences table (schema v6).
    **From the reviews** (decided along the lines above):
    - The month's average starts at the first spending row, so an opening
      balance dated months back doesn't shrink it and tick step 1 early.
      Payments into a marked mortgage or student loan count as a month's
      expenses ("loan payments included"); card payments don't, since the
      card's own spending already counts. Worked out in whole integers.
    - **A check means paid off or yes, never "not marked".** With no loan
      marked, step 6 asks: "I have none", "Paying extra on them" or "Not yet".
    - A card marked "paid in full every month" that has owed something every
      day for over five weeks says so in gold ("Owed every day since …"). It
      stays the user's call.
    - Step 3 marks one debt **"Pay extra here"**: the smallest, or one picked
      from its menu ("Pay extra on this one").
    - One word for the figure: "a month of expenses", the course's word.
    - The fund and the month are set on step 1 only; step 4 adds the months.
      Archived accounts count nowhere in Savings (they can't be seen or
      changed there).
    - Row keys (Delete, C) act only on the ledger, so they can't reach a
      hidden row from Savings; answers read the newest ledger, so quick
      clicks both count.
    - **Later:** showing the three monthly totals under the average (a
      student's swings); keeping the "a separate account works best" hint
      when the fund's account is also spent from; the rate and minimum payment
      per debt (with card due dates, personas §1).
26. **The budget: envelopes with three numbers a line** (owner's calls,
    2026-09-30; envelopes were decided the same day, ROADMAP "Decided").
    - **Each category reads Assigned · Spent · Left** for the period on screen
      (month or pay period, the Settings choice), option A of three. Left is
      what the envelope holds now, so it includes what carried over ("₮500,000
      from before" under it when it differs). A line at the top gives the money
      not assigned to a category yet. Click Assigned to type an amount.
      (Owner's correction, 2026-09-30: "What does 'put in' even mean?? Change
      it to 'Assigned'"; "not given out" went with it.) Rejected:
      Left only, with a bar and the other two numbers in an action bar (B); a
      list plus a give-out panel for payday (C).
    - **Overspending carries as minus** (option A of three). A category keeps
      its own balance below zero: October's −₮32,000 in Dining out starts
      November's ₮150,000 at ₮118,000. Money can be moved in from another
      category any time. Rejected: the next period's money not given out
      absorbs it and the category restarts at zero (B); covered at once from
      the money not given out, so nothing goes below zero (C).
    - **Card debt reduces the money** (option A of two). Not given out = cash
      and bank, minus what cards owe, minus what's in categories. Groceries
      bought on the card come out of Groceries and nothing else; paying the
      card moves nothing on the Budget page; card debt from before the budget
      shows as less to give out on day one. Rejected: a card-payment category
      per card that fills as the card is used (B), the common convention.
    **How the first build works** (decided along those lines, 2026-09-30):
    - ‹ › beside the title step through periods ("This month · 09.01–09.30",
      "October · 10.01–10.31", "Pay period · …"); "Back to today" returns.
      Switching Settings between month and pay period starts over at
      today's period. Amounts are stored by the day their period starts,
      and a category's balance is every amount less its spending, so
      switching loses nothing.
    - Spent shows no sign ("₮276,650.50"); more back than spent shows as
      "+₮X". A minus there read as a double negative.
    - **Typing an amount is quiet**, like clearing a row: on payday it's
      typed a dozen times. ⌘Z takes any back. Enter or clicking away saves,
      **Tab saves and opens the next category**, Esc cancels; sums work
      (`100000+50000`); something that isn't an amount stays in the field,
      outlined, and nothing is saved. Emptying it assigns nothing. Clicking
      an arrow mid-typing saves it in the period it was typed in. Typing
      replaces everything the category has anywhere in the period (after
      a switch between months and pay periods, amounts can sit mid-period),
      and ⌘Z puts each back on its own day.
    - **The budget begins in the period the first amount is assigned to**,
      and that day (and the budget's currency) is saved then, so neither
      moves on its own later: assigning to an earlier period adds money,
      it doesn't pull in that period's spending. Spending before the start
      counts against no category. From then on a category that spends with
      nothing assigned goes below zero (the money is gone either way), and
      "₮X from before" shows under Left when the period began with a
      balance.
    - **Starting partway through a period offers the next one** (owner's
      call, 2026-09-30, option A of three; first asked in words the owner
      called confusing). When the first period is already under way and
      categories with nothing assigned have spent, a gold note says "You're
      starting partway through this period: ₮295,090.50 was already spent
      in 7 categories with nothing assigned, and it counts against them."
      with **Start the budget on 10.01 instead** (moves what was assigned
      to the next period, one ⌘Z) and **Keep it as it is**. Rejected:
      counting all of the period with no note (B), and counting only from
      the day the first amount was typed (C), which overstates what's left.
    - The top line reads "₮X not assigned to a category yet", "₮X more
      assigned than you have" (coral), "Cards owe ₮X more than you have in
      cash and bank" (coral, when nothing is assigned and cards alone put
      it below zero), or "Everything is assigned to a category". Its
      tooltip shows the sum with real numbers. Amounts assigned for a later
      period count against it now: that money is spoken for.
    - **"Not categorized" holds no money** (owner's call, option A of two):
      imported rows waiting there count straight in the top line, and a
      gold line under it says "12 rows not categorized (−₮84,300), counted
      in the line above · show them". Rejected: its own line pinned first.
    - **Mortgages and student loans** (their Savings marks) are left out of
      the money: they're paid over years. **Their payments come out of a
      category** (owner's call, option A of three): the loan's menu has
      "Payments come out of ▸ Housing", and a transfer into the loan from
      cash, bank or a card is that category's spending. With "No category"
      the payment just lowers the money not assigned. Rejected: only
      saying on the page what was paid (B), and counting the loans like
      cards (C). Other loans count like cards. Each currency is
      counted on its own (rule 28).
    - Spent opens the category's rows for that period in All accounts (the
      chip names the period). The usage ("42 rows · last 09.12") moved to
      the top of the category's ⋯ menu, where keep, merge and archive are,
      and opens every row (the bottom of Edit since rule 29). Income lines show what came in that period.
    - A merge moves the amounts with the rows; deleting a category, merging
      it into an income one, or changing it to income gives its money back,
      and the toast says so with the amount ("₮150,000 assigned to Dining
      out goes back to not assigned"). An archived category keeps its
      balance, shown in the archived list. A pay period that no longer is
      one (the schedule changed) resets to today's.
    - **The page is as wide as the window** (owner's correction,
      2026-10-01: "It only takes up 2/3's of the page"), like an account's
      register, with every other row tinted so the eye can follow a name
      across to its amounts. Rejected: a column capped at 820 px.
    - **Two dotted lines part the three columns** (owner, 2026-10-07: "It's
      hard to differentiate between the Assigned, Spent, and Left columns",
      then, shown three rebuilt rows, "I don't really like any of those.
      Can't you just put two vertical dotted lines between the columns?").
      One runs between Assigned and Spent and one between Spent and Left,
      from the headings down every row, stopping at an open Edit. The
      three headings are centred in their columns (owner, the same day:
      "Assigned, Spent, Left should be centered"); the amounts stay
      against the right so their digits line up. Nothing else about the
      row changed. Rejected: Assigned in a filled box with
      Spent underlined and Left larger (A); Assigned moved beside the name
      (B); two-line rows with the words on the row and no headings (C);
      and, with them, leaving a zero amount empty. The committee's mockups:
      <https://claude.ai/artifact/TdSp3spEoNhwLg6NxACkvb>.
    - **Left for later** (from the reviews): "same as last period" for one
      category or all (every payday otherwise means typing each again); a
      line summing what's overspent ("₮X over in 3 categories comes out of
      next period"); pay that lands a day or two early counted in the
      period it's for; a Spent click showing loan payments (they aren't
      filed under the category); moving money out of an archived category.

27. **Plans: what a category is for** (owner's types, 2026-09-30; built
    2026-10-01; two types instead of four, owner 2026-10-03). A spending
    category can have a plan, which decides how much it should be assigned
    each period. A category with no plan works exactly as before.
    - **One question: "Is there a due date?"** (owner, 2026-10-04). The
      panel asked "When will the money be spent?" with No plan · Any time
      · On a date, and the owner put a finger on it: "Any time: what is
      that? It's going to be spent some time." The question only existed
      to name two code paths. Asked the way a person would, it's one
      yes-or-no: **No** means a set amount each month or pay period
      (groceries, car repairs); **Yes** means an amount by a date (rent,
      СӨХ, insurance, a birthday). "No plan" is no longer a button: an
      empty amount is no plan, a default rather than a choice. The two
      types below stay as the code's names for the two answers. (The
      2026-10-03 wordings, "Money goes out" and then "When will the money
      be spent?" with tooltips on each choice, are superseded.) After a
      budget expert walked their own scenarios through: groceries, car
      repairs, a birthday, the water bill, an annual subscription, a VPN
      bought every two or three years, quarterly garbage). The four kinds
      of 2026-10-01 were Spend through the month, Save up spend any time,
      Due on a date and Goal; Spend and Save up came to the same number
      every period, and Due on a date (once) and Goal asked the same two
      things and differed only in what a missed part did. *Rejected:*
      keeping Save up with the cap as its one difference; a step-by-step
      wizard when a category is made (groceries is one number, and
      everything about a category is in Edit; the panel's first line is
      the wizard's one question).
    - **The panel is designed as one thing, not a row of fields** (owner,
      2026-10-04: "it looks like we just have all the features shoved on
      a page"; a design committee of four agents, `ui-designer`,
      `ux-writer`, `interaction-designer` and `first-time-user`, walked
      it, and five mockups were drawn). The name is the panel's heading,
      big and editable; Currency and Accounts sit quiet beside it with no
      labels (their values say what they are; the label is the tooltip),
      since they're set once. Then a short labelled form, label column
      on the left, one note beside the field that needs it: "Is there a
      due date? No | Yes"; No: "Set aside each month ₮[nothing set]"
      ("Leave it empty and you decide each month."), "What's left at
      month's end: Stays here | Goes back to not assigned", "Stop at
      ₮[no limit]" ("Once it holds this much, it stops asking."); Yes:
      "Amount due", "Due [date] [How often: Once · Every month … Every 3
      years]", "Paid from [No account]" ("Shows in TDB Checking's
      forecast on 01.10; you confirm it when it's paid."), and "Set aside
      each month: ₮67,500 · worked out from the date", which the app
      works out rather than asks for. Under the form, **"The row will
      read"** and the category's row drawn as it will look after Save,
      with its note and Assign link, in place of a loose line of text a
      first-time reader took for a fact. Content stops at 820 px so the
      form doesn't sprawl across the window. Clicking a dropdown takes
      the keys from the date field, so its calendar doesn't sit over the
      rows below. *Rejected:* the same row of controls with better words
      and alignment (mockups A and B), the three answers as a list with
      their help beside the fields (C), and three answer cards under
      "When will the money be spent?" (D), all of which still read as
      features laid out on a page. The words that went: "Up to" (now
      "Stop at", which says what it does), "optional" (now "no limit"),
      "Not scheduled" (now "No account"), "Repeats: Doesn't repeat" (now
      "How often: Once"), and the help lines and tooltips, replaced by
      one note beside the field that needs it.
      - **Any time** (groceries, car repairs): a set amount each period.
        Asks: the amount; **What's left carries over** (default) or
        **goes back to not assigned**; and, carrying over, an optional
        **Up to ₮X**. Once the category holds that much the line stops
        asking and reads "₮1,500,000 set aside"; after a repair it asks
        again. The cap counts from what the category held when the period
        began, so a repair this period is asked for from the next one.
        What's overspent carries either way (rule 26).
      - **On a date** (water on the 1st, annual insurance, quarterly СӨХ,
        a certificate every three years, a birthday in August): an amount
        by a date. Asks: the amount, **How often**, the date, and **Paid
        from**, optional (below). The note reads "₮270,000 due 01.10 ·
        ₮90,000 a month" for one that repeats and "$100 by 08.20 · $12.50
        a month" for one that doesn't.
    - **How often handles every situation, not a fixed list** (owner,
      2026-10-04; option A of two, with "tie it to a paycheck" added).
      One dropdown: Once · Every week · Every 2 weeks · Every month ·
      Every 3 months · Every year · **Every payday** (one entry per pay
      schedule, named by who pays when there are several; absent when pay
      isn't set up) · **Every…** (opens a number and a unit: days, weeks,
      months, years, so every 6 weeks, every 10 days, every 3 years all
      read the same way) · **On these dates…** (a list typed as "04.15,
      06.15, 09.15, 01.15", repeating each year, for gaps that aren't
      even: taxes, school terms; the button then says "4 dates a year").
      Every payday takes its dates from the pay schedule, with an
      optional "[2] days after payday" ("on payday" while it's 0); the
      pay schedule's weekend rule already applies, and if the schedule
      is stopped the plan keeps the one date it was made on. Every other
      repeating pattern gets a weekend rule beside its date, **On the
      day** by default, or **Before a weekend** / **After a weekend**,
      the same rule pay has. Twice a month has its own choice (below,
      "A bill twice a month"; "On these dates: 01, 15" never worked).
      Tuition and Tsagaan Sar (amounts or dates that change each time)
      stay a once-plan that will offer "set the next" when its date
      passes (left for later). *Rejected:* the pay schedule's radio rows
      reused as they are (B): six rows for a question most answer
      "monthly", and no uneven dates. Schema v15 adds `every_days`,
      `on_dates`, `pay_schedule_id`, `days_after_pay` and `weekend` to
      `category_plans`.
    - **How a dated plan's parts are counted** (owner, 2026-10-03: "spread
      it out"). What's still missing is split over the periods left
      through the date, each part rounded up to a whole ₮ or $, the last
      part whatever is left. A thin period raises the parts after it
      instead of being asked for all at once; a period that put in more
      lowers them. With one period left the part is the rest, so a
      monthly bill still catches up at once. **It counts what was
      assigned, not what's left** (the owner's birthday: $100 by August,
      and a $20 gift bought in April is part of the $100, so $80 is there
      in August): spending the money on the thing itself isn't falling
      behind, and an amount set aside and then spent stays "set aside".
      Each repeat is counted on its own, from the plan's first period or
      from the period after the one before it was due, so a bill skipped
      and never owed isn't asked for again. What the category held when
      the plan began counts toward the first; anything beyond a whole
      bill toward the next; a minus (the last one cost more than was
      saved) is added to the next. The plan counts from the period it was
      made in, or the budget's first period if that's later; and if
      nothing was assigned in that first period (the month's money was
      already given out), from the next, so a new plan isn't "short" in
      its first weeks. Two bills due inside one period (a monthly bill
      just before a payday a weekend moved) are both asked for. Changing
      the amount, the date or how often it comes starts the count again
      from today; a cap or Paid from doesn't. *Replaced:* equal parts
      with the whole gap asked for at once (a bill), beside a goal that
      spread it: the same miss got two answers only because of the
      type's name.
    - **"₮X short" (gold) means behind: what last period asked for and
      didn't get.** A part that rose and was then kept up with isn't
      "short" again. On payday, before anything is assigned, a plan that's
      up to date says nothing after its part; once this period's part is
      in it says **"on track"** (one that repeats) or **"set aside"** (a
      one-time amount, all of it in). A one-time amount whose date has
      passed drops "a month" and asks for all that's missing, as "₮X was
      due 11.20". *Replaced:* "short" against the original equal parts
      (it stayed "short" for the rest of the plan after one thin month),
      and "on track" needing the money to still be there (the count is by
      what was assigned now).
    - **Paid from: the plan keeps its bill scheduled** (owner's pick,
      2026-10-03, A of two). The Budget page and the forecast didn't talk
      to each other: a plan's date never reached an account's forecast,
      which reads the register's scheduled rows, so garbage was set up
      twice. Choosing an account under Paid from schedules the bill there
      on its date, named by its category the way a payday with no "who
      from" is, so that account's forecast steps down on it, and it
      confirms like any scheduled row (rule 10), early or late (the water
      bill that clears on the 30th instead of the 1st). Confirming one
      schedules the next; the same ⌘Z undoes both. A scheduled bill the
      user deletes is skipped and doesn't come back, like a payday. A
      changed amount, date, repeat or account takes the still-scheduled
      bill away and schedules the new one; confirmed ones stay. One that
      doesn't repeat is scheduled once. Rows link to the category
      (`transactions.plan_category_id`), as paydays link to their
      schedule; launch, restore, a save and an undo keep the next bill
      scheduled. **A bill the plan scheduled counts on the date it was
      for** (budget review): December's water taken 11.30 is December's
      bill, not an extra one in November that would double December's
      ask; a row typed by hand on 11.30 is November's. Only rows from the
      day the plan was made are its (code review): tuition re-dated from
      01.15 to 08.20 after January's was confirmed reaches the forecast
      again. Undo of a plan change brings back the very bill it took
      away, memo and all, not a fresh one (code review). An account put
      away schedules nothing, and Edit says so in gold (budget review).
      *Rejected:* the forecast reading dated plans directly
      (B): two kinds of entry in the bill list, and a plan would still
      have had to say which account's forecast it belonged in.
      **Since 2026-10-05 Paid from is the one accounts row** of Edit (see
      "From the 2026-10-05 call" below): the bill is scheduled in the one
      account left checked there.
    - **A bill paid another way** (#88, 2026-10-21). The bill confirms
      like a payday, but a payment that came in another way (typed, entered
      on the phone by someone else in the household, or imported) left the
      bill overdue until someone opened Confirm, and the forecast counted
      it twice: in the balance, and as due today. **The rule is the
      owner's:** "Electricity bills only come once per time period. Really
      any bills. So if any transaction in that category takes place, it
      should be assumed to be paying that bill. We can pop up a
      confirmation window if needed." So a money-out row in a category's
      bill (or with a line in it), in any account in its currency, pays the
      bill of its date: the nearest of the plan's dates (the rule a
      confirmed bill is counted by), or, the bill being late, any day from
      its date up to the next bill's. The first such row pays it; a later
      small one is spending. Soonest bill first, each row once. A bill
      typed by hand, with no plan, keeps the match by payee or amount.
      **Mark it paid, ask if unsure** (owner's pick, A of two; rejected:
      always asking once, a question every month for every bill). Near the
      bill (from nine tenths of it to half again over, a winter
      electricity bill), the bill is paid with no question: a row typed,
      edited or filed under the category here pays it as its own action,
      with "Mobicom bill paid. Next due 11.15." and one ⌘Z; a phone's rows
      or a bank file's pay theirs with the rows, and their popup says "1
      bill paid." and takes the ties away with its Undo. Otherwise a window
      asks, in the UX writer's words (the owner sent back "Looks paid",
      "That's this bill", "Not it", "It didn't come" and "Skip it": "I
      really hate the language you're using"): "Did this pay the Mobicom
      bill? / You paid Mobicom ₮5,000 from Golomt on 10.13. / The bill is
      ₮41,500, due 10.15." with **No, something else** (the default under
      half the bill) and **Yes, it's paid**; "Is ₮21,500 still to pay?"
      for part of it, with **Not this bill**, **No, the bill is paid** and
      **Yes, pay the rest by 10.15** (the default; the rest stays scheduled
      on the bill's date with its payee and memo); "Did this pay 2
      Цахилгаан bills?" when it is two or three bills' worth, with **Only
      one bill** and **Yes, both bills**, which skips the bills after it
      and schedules the one past them. Enter takes the default, Esc closes
      it with nothing decided. A typed row that isn't near opens the window
      at once; from the phone or a file the popup says "1 bill to check."
      with Show. Until it's answered the bill's row asks: "Paid on 10.13?
      Mobicom, −₮40,000.00, from Golomt" with **Yes** and **No**, and the
      forecast says "A bill may already be paid. It's counted until you
      say yes." with a click to it (owner: "yeah, idea"). No is kept as a
      setting (`bill.notIt.<bill>`), merged when both computers say it.
      **Not this bill** on a row taken as a bill brings that bill back to
      pay and doesn't ask about the row again. **No bill this time**
      takes Delete's place on a category's scheduled bill, which already
      skipped it: "No Mobicom bill on 10.15. Its ₮41,500 stays for the one
      due 11.15." On the Budget page **a bill there won't be asks
      nothing** and what was put aside for it counts toward the next
      (owner: "By default it's set for December, but of course, it's free
      to move if needed"): a deleted bill still tied to the plan, with no
      row that paid it, is one there won't be, and the period saves for
      the next; paid ahead, the minus is made up by the periods up to the
      next bill, a bill's worth each. Rent isn't paid in parts (owner:
      "You pay it all at once"), so part payment is for a bill shared, not
      rent. **Not in #88:** a repeat on a scheduled transfer. The owner:
      "Anything scheduled as a payment should have a category. If it
      doesn't have a category, we're not budgeting it."
      **A bank row still in Not categorized** (#558, 2026-11-23; the owner:
      "These aren't matching", a Tithing bill waiting for Confirm over the
      bank's row of its exact amount four days later). An import pays such a
      bill as it comes in (#597), but a row in already, or one the import
      didn't take for it, has no category to tie it. So a row in Not
      categorized, of exactly a category's bill, in the bill's account, from
      3 days before the bill to 10 after (the import's window), is that
      bill when no row in its category is. Only the amount says so, so it
      is asked on the bill's line, never paid without asking (not on a
      save, a phone's rows or a bank file); Yes files the row under the
      bill's category in the same write, and Undo puts it back.
      **A split pays each of its payments** (#714, 2026-12-02; the owner
      paid Tithing and Fast offering with one bank row split in two, and
      only Tithing was taken as paid). "Each row once" now means once in
      each category: a split's line pays that category's payment, judged by
      the line's amount, not the row's. A save that pays two says "Tithing
      and Fast offering payments made." with one ⌘Z, and any that aren't
      near are asked one window after another. The row's bar has a **Not
      the Tithing payment** button for each it paid. No schema change: the
      row keeps its first tie, and each further one is a setting
      (`bill.paid.<row>.<category>`). A row already in from before isn't
      tied on its own; the payment still scheduled asks on its line.
      **A payment confirmed long after it was due stays its own** (#344,
      0.194.1). Rent due 10.01, confirmed with the day it was really paid,
      10.20, was taken by the nearest date for November's, paid early:
      October never read as paid, and with the app left open since before
      10.01 November's rent was never scheduled, so the forecast left it
      out. When a confirm, an edit or a bank file dates a payment nearer
      another of the plan's dates than its own, its own date is kept on the
      row (`bill.paid.<row>`, the setting a row taken as a bill paid
      already has, naming itself). Only what the row was scheduled for is
      kept, never a guess from the day an older version confirmed it. A
      payment moved to the plan's next date before that one is scheduled is
      that one, and the one after comes next, as before. A row taken as a
      late bill paid, a transfer into the card or loan included, is likewise
      that bill's when the next is scheduled, and isn't asked about again.
      **A row filed elsewhere after it paid a payment leaves it to pay
      again** (#824, 0.194.2). A row filed under Internet by mistake paid
      Internet's 10.05 payment; filed under Phone afterwards, Internet's
      stayed paid with nothing spent on it, and Phone's asked nothing. Now
      the toast says "Filed under Phone · Not the Internet payment. It's
      still due 10.05.", and the row can pay Phone's; that popup says both
      ("Phone paid. Next due 11.08. · Not the Internet payment. …"). It
      holds wherever the category changes: the row's Category list, its Edit
      (a split's line that leaves, or a transfer into a card made something
      bought), Bulk actions, and the phone's Edit. Payees files only rows in
      Not categorized, which have paid nothing. ⌘Z takes back the payment the
      row then made, and again the filing, which makes the first payment paid
      again. Filed under Not categorized, no window asks at once whether the
      row was that payment; the payment's own line does.
      Two rows that paid one payment between them: each leaves its own part
      to pay, and both the whole. Of several payments of one category let go
      of **at once**, only the latest is to pay again and the toast adds
      "Earlier payments stay paid.", so that a year of rows moved to a new
      category doesn't leave a year of payments overdue. A row moved alone
      always leaves its payment to pay: a rule that kept it paid once a later
      one was (first built) said nothing when last week's row of a weekly
      payment was corrected. A payment doesn't come back when the plan has
      no such payment any more (another day, or none scheduled) or its
      account is closed. One the person confirmed on its own row stays
      confirmed, whatever the row is filed under.
      **A category deleted into another lets go of its payments** (#826,
      0.194.3). Internet deleted into Phone took its rows there, but the
      one that had paid Internet's payment stayed tied to it, so Phone's
      asked nothing about the row. Now it asks ("Paid on 10.07? …"); it is
      never paid without asking. The same for a payment confirmed on its own
      row, and for a card's payments when their category is deleted. A
      payment of Internet's still to come moves to Phone and stays that
      payment, so a bank file's row of it pays it; the forecast expects none
      after it, as no plan stands behind it any more. Undo ties it all again.
      **"Not this payment" on one of two rows that paid one payment leaves
      that row's part to pay** (#826): of ₮50,000 paid as ₮20,000 and
      ₮30,000, the first leaves ₮20,000 due. It had said the payment was
      still due and scheduled nothing. When nothing can be due, the toast is
      only "Not the Internet payment.": the rest was confirmed on its own
      row (which had its amount changed to the whole payment's), or won't
      come, or the plan has no such payment any more.
    - **A note under the category's name** says the plan (owner's pick,
      option A of three, 2026-10-01): "₮900,000 a month", "₮100,000 a
      month · up to ₮1,500,000", "₮1,500,000 set aside", "₮270,000 due
      01.10 · ₮90,000 a month · on track", "$100 by 08.20 · $12.50 a
      month"; in the last period before the date the part is the rest,
      "₮202,500 this month" (budget review: "a month" wasn't one). The
      three columns stay as they are. Rejected: a fourth Planned column
      before Assigned (B), empty for most categories; and the list split
      into a section per kind with its own columns (C), which breaks the
      one alphabetical list the entry row's menu also shows.
    - **Getting the amounts into Assigned** (owner's pick, option A of
      three): a button under the top line, **"Assign what's planned ·
      ₮1,462,500 in 4 categories"**, assigns every plan's amount that isn't
      assigned yet this period, with one toast and one ⌘Z; and each line's
      note ends with its own **"Assign ₮200,000"**, quiet like typing.
      Both top a line up to what its plan wants and never lower one, and
      both name what gets added (a line with ₮500,000 of ₮900,000 says
      "Assign ₮400,000"). When
      the plans want more than there is, the button still works: a coral
      "₮262,500 more than you have left to assign" says so beside it first, and
      the top line turns coral after (warn, don't block). Rejected: filled
      in on their own when a period begins (B), since "not assigned" would
      drop with nobody having done anything; and per line only (C).
      This replaces the "same as last period" idea from rule 26's reviews.
    - **A dated plan that's behind asks for its raised part**, not the
      whole gap (above). A period where more than the part went in lowers
      the next one's.
    - **Clicking the note opens the plan**; so does **Plan…** in the
      category's ⋯ menu, the only way in for a category without one
      (since rule 29 the plan is part of Edit, as its Type). The
      plan opens under the row, which grows like a register row (rule 12):
      the one question, "Is there a due date?",
      one line saying what the chosen one does, then its fields, and a line showing what the note will say
      before it's saved ("₮2,000,000 due 2027.01.15 · ₮400,000 a month").
      Enter or Save keeps it, Esc cancels, a missing amount or date is
      outlined. Saving is quiet (the note is the
      confirmation); **Remove plan** toasts with Undo. A plan opened low
      in the list scrolls into view.
    - **A date typed without a year** is the next such day ("03.15" in
      October is next March); for a bill that repeats, its next time
      round ("10.10" typed on 10.15 for a monthly bill is 11.10). A year
      more than a hundred ahead isn't taken as a date.
    - **Changing or removing a plan that didn't carry over** brings back
      what earlier periods returned (nothing is stored; the emptying is
      worked out from the plan). The panel says so in gold before Save,
      and the toast after: "₮440,000 that went back returns to Groceries,
      so not assigned goes down by that much" (warn, don't block).
    - Parts are rounded up to a whole ₮ or $; the last part is whatever is
      left. With the budget by pay period the note reads "each pay period"
      and a dated plan is split into pay periods.
    - A category that doesn't carry over is emptied by the periods as
      Settings has them now: switching between month and pay period
      re-cuts past periods, so what went back can shift a little.
    - Schema v11 (`category_plans`, one row per category); v14 adds the
      cap (`up_to_minor`), the account (`paid_from_id`) and the link from
      a scheduled row to its category (`transactions.plan_category_id`),
      and maps the four kinds to two: spend and save up become "each"
      (save up carrying over), due on a date and goal become "by date". A
      deleted category keeps its plan for undo; a merge doesn't move it.
      Starting over erases plans.
    - **Left for later** (from the reviews and the owner's scenarios):
      switching Settings between month and pay period leaves a "₮900,000
      a month" plan reading "₮900,000 each pay period", twice as much
      (dated plans re-split correctly); rows added later to a past period
      change what went back from it; tuition each semester (uneven dates
      and amounts) and Tsagaan Sar (a date that moves) want "when it's
      passed, ask for the next date" (a one-time amount keeps "was due
      11.20" under the name once its date passes); the first amount and
      the budget's start aren't one write; Paid from offers only accounts
      in the category's currency; "short" names last period's miss, not
      two in a row; a bill paid from the register or an import without
      confirming the scheduled row leaves that row to delete (it hits the
      TDB import hardest: every Paid-from bill becomes a stale overdue
      row until it's deleted; the import matching a scheduled row was
      the owner's to call, and is called: see "An import pays a bill
      waiting for Confirm"); a scheduled bill left unconfirmed
      past its date gets the next one scheduled beside it, as a payday
      does; late in a period a repeating bill's note still names the date
      this period saved for ("due 11.01" on 11.25) while the forecast
      shows the next; a monthly bill set up mid-month splits into two
      halves, which the preview shows.
28. **A category is in one currency and uses the accounts you leave
    checked** (owner's call, 2026-10-02). The owner's case: car insurance
    paid from a dollar account. Until here the whole budget was in one
    currency, so that plan could only be typed in tugrik and the dollar
    payment didn't count against it at all.
    - **The owner's design, in their words:** "They have to choose a
      single currency the budget category is tied to. Once they choose,
      the category has a list of accounts with that currency with all the
      boxes checked. If the user wants a specific account dedicated to
      that category, they can uncheck the accounts they don't want."
      Considered and not chosen: tying a category to a currency only (my
      recommendation; it can't dedicate an account), tying it to one
      account (breaks whenever the money leaves by another route), and a
      category holding both currencies at once.
    - **A pool per currency.** The top of the page has one "not assigned"
      line for each currency there are accounts or categories in (the
      budget's first currency first), each with its own "Assign what's
      planned" and its own not-categorized rows. Tugrik and dollars are
      never added together and no rate is used. Moving money between the
      pools is a real transfer between accounts.
    - **Choosing the currency.** With accounts in both, a new spending
      category takes ₮ or $ beside Spending / Income (the budget's first
      currency to begin with), and one made from the entry row takes the
      currency of the account the row is in. With accounts in one
      currency there's nothing to choose. Income categories aren't tied.
    - **The ledger's lists offer only the row's currency** (owner's
      correction, 2026-10-06: "I don't love that USD category options are
      showing up in the dropdown on my mnt ledger"). A row's category chip,
      Categorize in its action bar and the list under Category while typing
      a row hold the spending categories in that row's currency, plus Income
      and Not categorized, which take any. A card's "payments come out of"
      list is narrowed the same way, since a payment is only counted against
      a category in the card's currency. Nothing is forbidden: a row already
      filed under a category in the other currency keeps it and its tick,
      and a name typed in full still finds it (the gold note on the Budget
      page says the row isn't counted). In All accounts the list follows
      the row's account.
    - **Currency and accounts…** in the category's ⋯ menu ("Accounts…"
      with one currency) opens a panel under the row (part of Edit since
      rule 29): the currency, then
      "Accounts this category uses" over every open account in it that
      counts as money (cash, bank and cards; not mortgages or student
      loans), each with a checkbox and its balance (a card's as a minus),
      all checked to begin with. **Cards are in the list** (owner's
      correction, 2026-10-02: "If they plan to pay with the visa, you
      should let them. It's a separate account."). I had taken them out
      after the budget review, because a category limited to a card always
      read as short; instead a category that uses only cards gets no
      "its accounts hold less" warning, since a card isn't where money is
      kept, and with a card and bank accounts checked only the bank
      accounts are compared.
      Only the unchecked ones are stored, so a new account is used by
      every category that uses them all; a category already narrowed
      doesn't take a new account on its own (it starts unchecked there).
      Enter or Save keeps it, Esc cancels; unchecking is quiet, ⌘Z undoes.
    - **What unchecking does** (decided along "warn, don't block"):
      - The line says where its money is kept, under its name: "only from
        Khan Savings", "only from 2 of 3 accounts".
      - It still draws on its currency's one pool, so there's one "not
        assigned" number per currency, not one per account. But it can't
        have more left than its accounts hold: then the line says so in
        coral, with the page's own word and the account's name, "₮800,000
        left here, but Khan Savings holds ₮500,000" (or "₮1,100,000 left
        in 2 categories kept in the same accounts, which hold
        ₮1,000,000"). Today's balances, so only in today's period.
      - **What it doesn't do, said in the panel with the real amounts:**
        "₮10,000,000 of what's in Khan Savings is for Emergency fund. The
        other ₮2,600,000 there can still be assigned to any category."
        The account isn't walled off: only what the category has left has
        to be there. Whether the whole account should be reserved is the
        owner's to decide.
      - A payment from an unchecked account still counts against the
        category, and the line names it in gold: "₮276,650.50 paid from
        TDB Checking, which this category doesn't use". It goes once that
        much has been moved into the paying account this period from one
        the category does use (cash taken out, checking paid back, the
        card paid), so it means "the money hasn't been moved yet". A
        purchase on an unchecked card is named the same way; a refund
        never is. Clicking opens the rows.
    - **A row in the other currency** filed under the category can't be
      counted, so the line says it's there, in gold, until it's fixed:
      "₮300,000 in 1 row isn't counted here (this category is in $); it
      came out of ₮ not assigned". Clicking opens the category's rows.
    - **Changing a category's currency later** is allowed. Its amounts
      and its plan were in the old currency, so they go: the panel says
      so in gold before Save ("Changing the currency takes back $120.00
      assigned to it"), the toast says it after, and one ⌘Z brings all
      of it back. **Merging into a category in the other currency** moves
      the rows but not the amounts, which go back to not assigned, and
      the toast says so (the budget review: ₮900,000 became $900,000).
    - **Income shows what came in in each currency**, one line each, so
      pay in dollars doesn't read as ₮0.00.
    - **In its new currency a category counts from the period the change
      was made in** (code review): the dollar payments filed under it
      before were never counted against it, and counting them all at once
      would start it off far below zero.
    - **Existing ledgers:** with amounts assigned, every category takes
      the currency the budget began in. With none yet, each takes the
      currency most of its own rows are in, or the one most open accounts
      are in. Schema
      v12 (`category_accounts_off`; a category's currency is its row's
      existing `currency` column).
    - **Left for later:** the entry row's category menu doesn't mark or
      sort categories by currency (the Budget page names the row after);
      a loan's "payments come out of" category must be in the loan's
      currency to count; two categories narrowed to overlapping but
      different accounts aren't checked against each other; clicking the
      "paid from" note opens all the category's rows for the period, not
      only that account's.

29. **A category has one Edit, and its menu is Edit and Delete** (owner's
    correction, 2026-10-02: "I like the information on the budget
    categories, but I don't like how it's executed. First, there are too
    many menus"). Before, a category had a click-to-rename name, a menu of
    up to nine items, a plan panel and a currency-and-accounts panel.
    - **Right-click a row (or ⋯): Edit, Delete…** and nothing else.
    - **Double-click a row: Edit**, as a register row opens (rule 12). A
      single click on the name does nothing now; Assigned, Spent and the
      notes under the name keep their own clicks.
    - **Edit opens under the row and holds everything**: Name (selected,
      so typing renames); Spending or Income; for spending, **Type** (No
      plan, or one of rule 27's four, with its fields and the line saying
      what it comes to), Currency (with accounts in both) and "Accounts
      this category uses" (rule 28); for income, Payday or not, and Pay…
      (rule 24). At the bottom: how much it's used ("42 rows · last 09.12
      · show them"), Archive, Cancel, Save. Enter saves, Esc cancels.
    - **Esc closes Edit, and so does a second double-click on its row**
      (owner's correction, same day). Esc works wherever the last click
      was: on a choice in the panel, or on the page outside it. What was
      typed and not saved is dropped, as Cancel does.
    - **Currency is a dropdown** (owner's correction, same day: "I want
      to support all the currencies, so the way you're laying out the
      currencies won't work"), labelled Currency, in Edit and in Add
      category. It lists the currencies there are accounts in. Rejected:
      a button for each currency (it only fits two). Add account still
      has the two buttons; it changes when more currencies come.
    - **"Accounts this category uses" is a dropdown of checkboxes**
      (owner's correction, same day), beside Currency. Its button says
      "All accounts", the one account's name, "2 of 4 accounts" or "No
      accounts"; the list shows each account with its checkbox and
      balance and stays open while they're checked and unchecked. Esc or
      Enter closes an open dropdown first, then acts on Edit. Rejected:
      the checklist laid out in the panel (it grew with every account).
    - **One Save, one ⌘Z.** A single change is said and undone as it was
      before (a rename's toast, a plan saved quietly). Several at once are
      written together and undone together, with one toast ("Changes to
      Groceries").
    - **"No plan" is a Type**, replacing the Remove plan button.
    - **The plan's note and the lines about its accounts open the same
      Edit**; from the note the cursor starts in the plan's amount.
    - **What a change will take is said before Save**, in gold (rule 21's
      "warn, don't block"): a change of currency takes back what's
      assigned and removes the plan (the Type goes back to No plan, and a
      new one can be picked in the same Save); made income, what it has
      left goes back to not assigned.
    - **Archive is in Edit**, since the menu is only Edit and Delete.
    - **From the reviews** (2026-10-02): Currency comes before Type,
      whose amount is in it, and a change of currency keeps the type,
      date and repeat and empties only the amount; No plan picked over a
      plan that didn't carry over says in gold what returns to the
      category; the sentence under Payday follows the choice; Archive
      sits by the usage line, apart from Cancel and Save; the cursor is
      put in Edit when it opens (the screen held the keys, so Esc and
      Enter did nothing until a field was clicked); pay set up from Pay…
      while Edit is open isn't undone by Save.
    - **Left for later:** ~~Add category opening this same Edit~~ (done
      2026-10-05, see "From the 2026-10-05 call" below); a rename
      that becomes a merge closes Edit first, so cancelling the merge
      drops the other changes typed with it; opening another row's Edit,
      or Archive, drops what was typed without a word; a plan typed in a
      new currency shows no line saying what it comes to until it's
      saved; archiving a category that still holds money doesn't name the
      amount.
    - Rejected: keeping the click-to-rename name beside Edit (two ways to
      do one thing, and a double-click would have started a rename).

30. **There is one Income, and it's the app's own** (owner's call,
    2026-10-03). Asked what an income category was for, the answer was
    that it isn't a budget category at all: it's a label for money
    arriving, and "not assigned to a category yet" is already the place
    that says there's money needing a category. The owner: "do we even
    need a category or just a place that says we have money that needs a
    category?" This replaces the income categories of rules 22 and 24 and
    the Spending or Income and payday choices of rule 29.
    - **One built-in category, Income** ("Орлого"), made by the app. Money
      coming in that isn't a refund is filed under it. It can't be deleted
      or merged away.
    - **It's in the ledger's category dropdown** (owner: "There should
      still be an option in the ledger dropdown for income"). Picking it
      makes the amount money in, as an income category did.
    - **It's per currency** (owner: "we have to track where the money is
      and if the budget category has that account selected and is for
      that currency"). A row under Income is in the currency of the
      account it came into, and it raises that currency's "not assigned".
      Which categories can use that money is still rule 28's accounts.
    - **The Budget page has no Income list.** Under the "not assigned"
      lines, one line says the period's income, each currency on its own
      ("Income: ₮2,500,000.00 · $120.00"; a click shows the rows). It
      first read "Came in: …" (owner's correction, the same day: "Why
      are you talking like a cave man. It's income"),
      and beside it what pay is set up ("Pay: ₮2,100,000 on the 25th ·
      next 10.25"), or "Pay not set up" (gold), or that the estimate wants
      updating (rule 24's nudges). A click opens that pay. With more than
      one pay, the note is about the one that wants updating, else the one
      the budget's period follows, else the one that comes next.
    - **Edit and Add category have no Spending or Income choice** and no
      payday choice. Every category the user makes is a spending one. A
      new name typed in the entry row with a `+` amount makes a spending
      category holding a refund, and the gold note says so: "new category ·
      money in counts as a refund to it; for pay, pick Income". No
      category of the user's can be called Income or Орлого; typing either
      as a new name means Income.
    - **Pay is filed under Income.** The pay setup no longer asks which
      category. Settings names a pay by its payee, or "Income".
    - **What ends a forecast** (owner: "The forecast can still track
      hand-typed income if needed"): a payday from pay that was set up.
      Income typed by hand ends it only when no pay is set up anywhere;
      once any is, it's money in that lifts the line, in every account.
      There is no payday mark any more. First built as "when no set-up
      payday is ahead in this account"; both reviews found that an
      allowance then ended the forecast before the rent after it, in an
      account pay doesn't come into and on the morning a paycheck is late
      (the case rule 24 fixed).
    - **From the reviews** (2026-10-03): saving pay takes over income
      scheduled by hand only when it's the same pay (the same payer, or
      with none named the same amount) and the toast says it did; before,
      it would have taken an allowance near the first payday. The pay
      setup's "your last paychecks" counts only income from the payer
      typed, and shows nothing with none. A payday with no payer is
      named by its category in the user's language, not stored as
      "Income". Merging into Income sends the category's assigned money
      back to not assigned and says so. Income can't be renamed, archived
      or given a budget amount or plan. The New ledger dialog doesn't
      count Income among "your categories".
    - **A category can still be merged into Income** (Delete…, or a rename
      onto its name): the fix for one made for income by mistake. The
      dialog says in gold that its rows will count as money in.
    - **The upgrade (schema v13)** turns every income category into
      Income: their rows and pay move to it and the old names go (owner:
      "I'm not using this in production. Stop worrying about the data").
    - Rejected: keeping income categories off the Budget page, managed
      somewhere smaller (an element without much purpose); and, earlier
      the same day, moving the Spending or Income choice to a small line
      at the bottom of Edit.
    - Left as it was: imported money in still lands in "Not categorized",
      so the Income line doesn't count it until it's filed under Income (asked
      of the owner: should the line name it?). Telling salary from other
      income is by payee only.

### From the 2026-10-05 call with Cynthia G. Loveland (owner's notes)

The owner went through the Budget page with Cynthia (see "Credits") and
brought back six notes; all six are built on the `budget-page-layout`
branch, the last three after the owner's calls the same day.

- **Add category opens Edit under the new row** (her question: "Why don't I
  see the budget wizard when I first create the budget category?"). Typing a
  name and pressing Enter makes the category and opens its Edit at once, the
  cursor in the amount, so the panel's one question is asked when it
  matters. The add box closes (one thing open at a time, rule 6); a name
  that's taken keeps the box with the name selected; a name that's an
  archived category's brings that one back and opens it. This closes rule
  29's "Add category opening this same Edit". There is still no wizard
  (rule 27): Edit is the whole of it.
- **One account control, "Paid from"** (her question: "Why are there two
  account selectors in the budget creation wizard? Just have one."). The
  quiet "All accounts" dropdown beside the name (rule 28's "Accounts this
  category uses") and the dated plan's "Paid from" dropdown (rule 27) were
  one idea twice: where the category's money is. Now there's one row,
  **Paid from**, under both answers to "Is there a due date?": the same
  dropdown of checkboxes over the accounts in the category's currency, all
  checked to begin with (rule 28's meaning and warnings stand). For a dated
  plan **the bill is scheduled in the one account left checked**; with
  several checked, or none, the note beside it says so with the count
  (below) and nothing is scheduled. A plan saved with a Paid from account
  (before this row, or one since archived) keeps that account while the
  checks aren't touched, and the note names it; changing the checks is
  what moves the bill. Rejected: two controls with clearer labels (the
  labels weren't
  the problem), and a single-pick dropdown in the dated form only (an
  emergency fund kept in one savings account has no date and still needs
  the row).
- **The forecast looks as far as you say** (her note: "We should be able to
  change the date range that it covers"). The small title above the
  forecast's headline ("Until your 10.10 paycheck", "Next 30 days") is a
  dropdown: the pay period as before (named by the paycheck's date, and
  offered when a payday ends this account's forecast), Next 30 days, Next
  60 days, Next 90 days, Next 6 months, Next year. One choice for every
  account, kept in the ledger (`forecast.span`), changed quietly like the
  Budget page's period (no toast, no undo). Only the next payday of a pay
  schedule and the next bill of a plan are ever scheduled, so a longer
  forecast **projects the ones after**: paydays from the pay schedule (its
  dates and amounts, weekend rule included), bills from the plan's How
  often, each drawn as a copy of the scheduled row, so a click opens that
  row. Rows scheduled by hand are what they are. To a chosen date,
  everything through it counts, the paycheck is a step like any other, and
  the end is just where it stops looking (no closing paycheck line). Through
  the pay period nothing changes.
- **A coral dot beside an account that will run out** (her note: an alert
  when "the account balance drops to zero or below", as "a red badge for
  that account under the ledger heading, and/or red clickable text above the
  forecast pane"). The sidebar's account tile gets a 7 px coral dot after
  its name whenever that account's forecast goes below zero, with the
  header's own warning as its tooltip ("Runs out on 10.15 · up to ₮X
  short"); clicking the tile opens the account, whose headline is already
  coral. An account already below zero shows its balance in coral there
  instead, as before. Cards never (owing isn't a warning, rule 2).
  **The owner's call on her "red clickable text above the forecast pane"
  (2026-10-05):** it's the account's own forecast pane, and "if at any
  point in the paychecks tracked for that account, the balance drops to or
  below zero, we need to let the user know." So the app looks **a year of
  paychecks ahead** for every account, whatever span is on screen (the same
  projection the spans use). When the balance goes to zero or below past
  what the forecast shows, a coral line sits above the "Forecast" title:
  "Past 10.10: runs out on 11.20 · up to ₮1,107,750 short"; clicking it
  picks the shortest span that reaches that day, where the headline then
  says it. Within the view the headline already says it, so the line isn't
  repeated. The sidebar's dot uses the same year's look-ahead. **To zero or
  below:** landing exactly on zero now counts as short ("Runs out on
  11.20", with no "short" amount), where before only below zero did.

- **Spending and Income are tabs on the Budget page, and pay lives on
  Income** (her first note: pay tracked "in a highly visible place like the
  budget income tab, not the settings menu"; several sources, in several
  currencies if need be; owner's call, 2026-10-05, option A of three). The
  panel's top row holds two tabs drawn like the register's, Spending and
  Income; over the categories the column heads stay on that row. **Income**
  shows this period's income, each currency on its own ("Income:
  ₮2,500,000.00 · $120.00", a click shows the rows) and beside it, once
  some pay has come, how much was pay ("₮2,100,000 from pay · ₮400,000
  other"); then one striped line per pay, as Settings listed them: who from
  (or "Income"), "₮2,100,000 or more · every 2 weeks · into Cash wallet ·
  next 10.15", an estimate nudge in gold under it, and Edit; with no pay,
  "Pay not set up" in gold, or the "You said you don't have regular pay"
  line with **Ask me again**. The page's top-right button is **Add
  category** on Spending and **Add your pay** / **Add other pay** on
  Income: one button for the tab that's on. A gold dot on the Income tab
  says pay wants attention (not set up, or an estimate to update), since
  rule 30's gold note left the Spending tab with the Income line. Settings
  → Budget keeps only Budget by; its Pay list, Add pay and Ask me again
  moved here, and the no-regular-pay toast now points at the Income tab.
  Rejected: an Income section above the Spending list on one page (B), and
  the one Income line opening the pay list on a click (C), the least
  visible. Several pay schedules in several currencies were already there
  (rule 24): each is in its account's currency.

- **How often's "Every…" is "Custom…", an Outlook-like block** (her note:
  "a better recurrence selector like what Outlook uses"; owner's call,
  2026-10-05, option A of three, with the name changed from "Every…" to
  "Custom…"). The dropdown keeps its quick choices (Once, Every week, Every
  2 weeks, Every month, Every 3 months, Every year, Every payday, On these
  dates…) and reads "Custom" while the block is open. **Custom…** opens a
  block of rows in place, under the Due date it starts from: **Repeat
  every** [N] [days | weeks | months | years]; every so many weeks, **On** a
  row of weekday chips (Mo … Su; none picked means the date's own weekday);
  every so many months or years, **On** "Day of the month" or "A weekday"
  with two dropdowns, first · second · third · fourth · last and Monday …
  Sunday (picking A weekday starts from the date typed: 10.15 is the third
  Thursday); and **Ends**: Never · On a date [YYYY.MM.DD] · After [N]
  times. The first bill of a weekday pattern is the first match on or
  after the Due date (October's second Tuesday being before 10.15, the
  first is November's). Past its last bill a plan asks for nothing,
  schedules nothing, is projected no further, and its note reads
  "₮300,000 · ended 2027.01.12". Schema v16 adds `weekdays`, `nth`,
  `nth_weekday`, `end_date` and `end_count` to `category_plans`. Rejected:
  Outlook's full dialog as a popup (B), and only an Ends field added to
  the row (C). Not taken from Outlook: "every weekday", and a separate
  start date (the Due date is the start).

**From the reviews (2026-10-05, decided along the lines above):**

- **The year's look-ahead is only for accounts pay goes into** (the
  owner's "paychecks tracked for that account"). Any other account, fed by
  transfers the app can't project, gets the dot only when its forecast on
  screen goes under; before, a cash wallet with kindergarten paid from it
  wore the dot from day one, for a year of bills and no money in.
- **The dot and the coral line name the first dip, not the year's low:**
  "After 10.10: runs out on 11.20 · ₮120,000 short" is what has to be moved
  in before 11.20; the headline keeps "up to ₮X short" once the span is
  widened. "Past 10.10" became "After 10.10" (it read as the past).
- **Expected rows say so.** A payday or bill the forecast projects past the
  scheduled one reads "· expected" in the bill list, and the line under the
  headline adds "· 3 of them expected", so the count no longer disagrees
  with the Scheduled tab without saying why.
- **Paid from with several accounts checked says what that does**, in the
  warn-don't-block voice with the count: "Checked in 3 accounts, so this
  bill isn't in any forecast. Uncheck down to one to see it there." (The
  old note read as if done.)
- **Ends shows under every repeat typed as every so many**, not only in
  Custom…: "Every month, 12 times" is an installment plan (лизинг), the
  common ending plan. A pattern (weekdays, a weekday of the month) is what
  makes a plan Custom…
- **Two pays with no payer are told apart by their account** on the Income
  tab ("Income into Khan Savings").
- Left as decided: zero counting as short (the owner's words), the one-word
  "Paid from" for an emergency fund with no date, projected pay at the
  "or more" floor.
- **From the code review:** an ended plan no longer asks for bills past
  its end when several fall in one period (every week, twice, in a month);
  the Spending list stays mounted under the Income tab, so an Edit open
  there keeps what was typed through a tab switch; chosen weekdays turn
  the weekend rule off (a Saturday moved to Friday doubled Friday's bill);
  the sidebar's look-ahead is worked out once per ledger snapshot; "other"
  income never reads below zero; a v15 file's upgrade is tested.
- **The Income tab says "₮2,100,000 received of ₮4,200,000 expected this
  period"** (the owner's wording, 2026-10-05), one per currency pay is set
  up in: what the schedules expect in the period (each payday's amount, the
  "or more" floor for pay that varies) against the paydays confirmed in it.
  It replaced "from pay · other" from the first build. **Since #461 it
  says "₮2,500,000 received · ₮2,100,000 still to come"** (just "received"
  when nothing more is due): "expected" kept a payday that went by without
  its pay, which the sum at the top no longer counts on, so the line
  invited a subtraction the page didn't honour. Both budget reviews
  (2026-11-17) agreed the counting was right and only the line misled;
  rejected: dropping the line (it is the one place to see whether pay came
  without opening the Ledger) and counting "received" by account (a salary
  that plainly arrived would have read ₮0).
- **The question says what each answer means** (owner, 2026-10-05, on the
  panel's first line: "What happens if there isn't a due date? We can spend
  throughout the month like groceries?"). Beside "Is there a due date?", No
  reads "A set amount you spend through each month, like groceries." (or
  "each pay period") and Yes "An amount to have ready by a date, like rent
  or insurance." One note beside the field that needs it, as the panel's
  rule has it. And **"What's left at month's end: Stays here | Goes back to
  not assigned" shows under No whether or not an amount is typed** (owner:
  "We never zero it out again?"): the answer is on the panel the moment No
  is picked, Stays here the default. Stop at still needs an amount.
- **Asked of the owner, in plain examples** (new ways of counting): whether
  a 6-month forecast should also take out what's budgeted for groceries,
  transport and the rest each month (today it shows pay in and rent and
  water out, nothing else, so it climbs richer than the household will
  be); and whether a new Rent plan should start with TDB Checking checked
  on its own (where the rent rows were paid from) so the bill shows in the
  forecast at once, instead of "All accounts" and no forecast until one is
  left checked.

### Two earners: each category's own period, and a view (owner, 2026-10-05)

"Jeff and Jenny are married. They both get paychecks. Can they use this
budget?" Mostly, since pay was already a list; what didn't hold was Budget by
pay period, which followed one pay for the whole budget (rule 24: "with two
earners, whose pay it follows is the choice"), and the words that assumed one
person. The owner's design, built (version 0.8.0, schema v17):

- **Budget by leaves Settings and the pay setup. It's a view on the Budget
  page:** a dropdown beside the period, "Month ▾" or a pay's name, shown once
  there's pay. The owner: "The budget screen is the only place we need to see
  it." A view, not a change to the money: no toast (⌘Z still puts the last
  view back), and switching never re-buckets anything. The choice is kept in
  the ledger as before (one pay at most). Rejected: the budget's grain as one
  global setting flipped from the page with a warning (the first draft here;
  the owner: "Not necessarily").
- **Each category says how it's budgeted** (owner: "When you create a budget
  category, you would need to tell how you want it. Once a month, or by pay
  period, and if so, for which paycheck."). A set amount (No due date) has a
  **How often** row: "Every month" (the default, so a new category isn't
  asked; rule: a default over a required choice) or "Every pay period" (·
  name, with more than one pay). It's the plan's own period: its amount is
  per it, "What's left at the period's end" happens at its ends, and its
  wording ("Set aside each pay period") follows it, not the view. A bill
  (Yes) has a due date and How often already, and divides over whatever
  periods are on screen. Stored in the plan's existing pay column; v17 sets it
  on every set amount of a ledger that budgeted by pay period, so those keep
  meaning "each pay period".
- **Seen by another period than its own, a set amount is prorated** (owner:
  "if you make a view that is from a different paycheck and they don't fall
  on the same day, you would just prorate it"). Assigned, Spent and Left need
  none of it: they're sums over the dates on screen, exact for any span.
  Only the plan's "what should be here" is: each of its own periods the span
  touches still wants its amount less what was put in before the span began,
  spread by days over the rest of that period, and the span takes its days'
  share. Shares add up to the whole over time, a period already filled asks
  for nothing more, and a span that holds all of a period's rest asks for the
  whole, exactly. A cut share reads "about": "₮600,000 each pay period · Jeff
  · about ₮280,000 this pay period"; "Assign ₮280,000" at the note's end
  assigns the share. Rejected: prorating a bill (a bill due on the 1st seen
  by fortnights is "₮300,000 this paycheck, ₮300,000 next", which the dated
  plan's parts already do; a day-share would leave them short).
- **A pay has a name** (owner: "the user should be able to name the
  paycheck"). The setup's first line, "Name", hint "Jenny, or Jeff’s job
  (optional)"; the employer stays as "From" (history is matched by it). The
  name is what the view dropdown, How often, the plan note and the Income tab
  call the pay by; unnamed, the payer, then "Income" or "Income into TDB
  Checking" with two. Still one person's words elsewhere ("Until your 10.15
  paycheck", "your last 6 paychecks"): left for a later pass.
- **One purse.** "Not assigned" is one pool per currency across every
  account, so Jenny's view counts Jeff's balance too: for a couple who pool
  money that's right, and a bill they split needs nothing (the envelope wants
  the whole; a transfer between their accounts is a move, not spending). A
  couple who truly keep separate money are two ledgers. No person entity.
- **From the budget review (2026-10-05):** money assigned from a view that
  isn't the category's own is dated into each of its own periods the span
  touches (by the plan's shares, else by days; the rows already there stay),
  so a no-carry-over category isn't handed a month's worth in one fortnight
  and the rest given back at the next payday. Inside a span, only period
  ends up to today empty anything ("₮150,000 went back to not assigned on
  10.09"). A new category's How often starts as the period on screen. A cut
  share rounds to ₮100. A stopped pay reads "Jeff (stopped)" where a
  category is still per it.
- **A share bigger than the amount says why** (owner, 2026-10-05: "fix it").
  When the category's period before was never filled and the rest of it is
  in view, the note reads "₮600,000 each pay period · Jeff · ₮600,000 still
  to put in for 10.23–11.24 · plus about ₮180,000 toward the next" instead
  of "about ₮780,000 this pay period", which read as a contradiction.
- **Stopping a pay warns and moves what was per it** (owner, 2026-10-05:
  "warn them and give them a chance to move the abandoned categories to a
  new income source"). With categories budgeted per the pay (a set amount
  each of its periods, or a bill every payday of it), Stop first shows a
  coral dialog: "2 categories are budgeted per this pay: Groceries, Housing",
  then "From now, budget them": Every month, or "Every pay period · Jenny"
  for each other pay. With exactly one other pay that's the offered answer;
  otherwise the month. A bill every payday moved to the month comes every
  month from the stopped pay's next payday (plus its days after), and the
  dialog says so. Stop goes ahead either way (warn, don't block); the toast
  reads "Pay no longer scheduled · 2 categories now Every pay period ·
  Jenny" and one ⌘Z puts the pay and every plan back. Rejected: leaving them
  on the stopped pay's rhythm, shown "(stopped)" (the first build).
- Left for later: the forecast on a shared account still runs to the first
  payday it sees and through that pay's period (rule 24's note); a bill paid
  "Every payday" is pinned to one pay.

### The top pane: the key (owner, 2026-10-05)

"Let's make this top pane prettier. It looks like a mess up there." The
Budget page's top pane was three sentences in three colours and three sizes
("$4,963,768.91 more assigned than you have" in coral, "₮4,289,291.14 not
assigned to a category yet", "2 rows not categorized (₮0.00), counted in the
line above · show them" in gold), stacked at one edge, the number a person
needs inside one of them and the sum behind a hover tooltip. The design
committee (ui-designer, ux-writer, interaction-designer, first-time-user) ran;
three mockups were drawn (`docs/mockups/budget-top-pane.html`); **the owner
picked B, "the key"**.

- **A card like an account page's header**: "You have" (cash and bank, less
  what cards owe; the old tooltip's words are its tooltip), "In categories"
  (what they hold now: assigned less spent, below zero when overspent), a
  rule, then **"Not assigned"** big: the result. The payday question ("I got
  paid ₮2,100,000, why is only ₮1,400,000 free?") answers itself. One column
  per currency, the budget's first, so two currencies are two of the same
  thing. Then the rows card. Rejected: A, the figure with a label and the
  sentences under it (the sum still a tooltip, the height jumping with each
  state); C, one block per currency with the sum as a sentence under the
  figure (prose again, two blocks fighting for width).
- **Each note sits on the row it is about**, so colour means state, not
  position: the gold "2 rows not categorized · show them" (or "−₮84,300 in 2
  rows not categorized · show them"; "(₮0.00)" and "counted in the line
  above" are gone) on You have, since they are money in accounts; the "Assign
  what's planned" chip on In categories, with "That's ₮X more than you have"
  in coral beside it when it would overdraw; the one real warning on Not
  assigned, the figure coral and a sentence that says what will happen:
  "Spend what the categories hold and the accounts go $4,963,768.91 below
  zero." (Replaced 2026-10-06 by a row of its own: see "Assigned too much".) Cards owing more than there is colours You have and says "Cards owe
  more than you have". Everything assigned is ₮0.00 and no sentence (the
  owner's rule: don't tell them what they already know).
- **"Rows not categorized" left the Budget page** (owner, 2026-10-06: "great,
  but it belongs on the ledger page, not on the budget page"). It is a job
  done in the register, so it is said there: a **Not categorized (2)** tab in
  the register's tab row, after Scheduled, on an account's page and on All
  accounts, shown only while rows wait there. A click shows just those rows;
  when the last one gets a category the tab goes and every row is back. No
  amount beside it (the rows show their own), and the Budget page's You have
  row carries no note.
- **The first-period offer is a strip in the same card**, under a rule, worded
  "₮295,090.50 was spent in 7 categories before anything was assigned. It
  counts against them this period." with its two buttons. One card, not a box
  above a card.
- **The period title is the view's dropdown** ("This month · 10.01–10.31 ⌄"
  opens Month / Jeff / Jenny), as the forecast's title is: one control. The
  separate "Month ▾" beside it, built that morning ("Two earners"), read as
  the same thing twice to a first-time reader. Without pay the title is plain.
- **⌘N on the Budget page adds a category** (Add pay on the Income tab); it
  used to jump to the Ledger and open an entry row.
- Costs: about 50px taller than the old one-line common case, and it never
  jumps with the state.

### Assigned too much: no minus beside "Not assigned" (owner, 2026-10-06)

The owner, looking at "Not assigned −$4,963,768.91" with "Spend what the
categories hold and cash and bank go $4,963,768.91 below zero." beside it:
"Does it make sense to have a negative assigned. Shouldn't it then say I
assigned more than I have?" The first answer kept the minus, because the
three rows are a sum, and only reworded the sentence. The owner: "You're
thinking like a computer. The arithmetic is right, but it's confusing to
users."

- **"Not assigned" never goes below zero.** With more assigned than there
  is, nothing is left unassigned, so it reads $0.00, in plain ink.
- **A coral row of its own, "Assigned too much", sits under it** with the
  amount, big, no minus, and only when there is one. No sentence: the label
  and the figure say it. With two currencies the figure is in the column of
  the one that is over and the other column is empty. The card is a row
  taller in that state.
- Rejected (three were sketched; the owner picked this one): $0.00 with a
  coral sentence beside it carrying the amount (the number a person needs
  inside small text, which the key was built to end); the coral amount in
  Not assigned's place with "too much" after it (the row would still be
  labeled Not assigned). Rejected first, by the owner: keeping the minus
  so the sum checks.

### The smallest window (owner, 2026-10-01)

The owner's correction: "We seem to be letting the app collapse farther than
it should." An account page ran out of room at the old 1200-wide minimum
(the header's key, the Import button, the payee column).

- **The window stops at 1360 × 760**, where the header's key sits whole
  beside the forecast and the payee column can be read. On a screen smaller
  than that the window gets what the screen has.
- **Windows' window does the same** (0.207.1, #880): it opens at 1440 × 900 in the
  middle of the screen and stops at 1360 × 760. Until then it opened at
  1280 × 720, so the app was always drawn shrunk there. Built before the owner
  was asked; approved by them 2026-12-25 ("Match the Mac this way on Windows":
  "Yes, all of it"), with three things the Mac has no example of: Windows 10's
  title bar is plain dark or light, switching Windows' own light or dark leaves
  the title bar as the app's, and a window dragged to a screen with different
  scaling and too little room is cut to fit it.
- **Where a window can still be smaller** (such a screen, or Linux), the whole app is drawn at 1360 × 760
  and shrunk to fit (`FitWindow`). Nothing is cut off or striped.
- **The register's Category, Amount and Balance columns are narrower** (190,
  156, 156; were 220, 170, 170), so the payee has the room.
- **The sidebar's accounts scroll by themselves** when they outgrow the
  window (0.201.0; before, all the sections scrolled together, and Forecast's
  "Runs out 11.05" could be out of sight under a long list of accounts).
  Budget, Forecast, Savings, Payees and Reports stay in sight under them,
  Settings and Net worth at the bottom. A thin bar beside the accounts shows
  that there are more. Claude's call, not yet seen by the owner. What it
  costs: in a small window fewer accounts show at once, and Add account can
  be a scroll away.
- Rejected: laying each page out again for narrow windows (the phone apps
  are their own design, ADR 0005).

### Language: English and Mongolian (owner, 2026-09-30)

Before beta the owner asked for a Mongolian option. The choices:

- **Where it's picked: Settings → Language**, under Appearance and working the
  same way: "Same as this Mac" (or Windows), English, Монгол. "Same as this Mac"
  opens in Mongolian when Mongolian comes before English in the Mac's languages;
  any other language gets English. Kept per computer in a small file beside the
  ledger, like the appearance. No toast; ⌘Z switches back. *Rejected:* always
  opening in Mongolian whatever the Mac says; asking at first launch.
- **Who writes it: drafted here, checked by a native speaker before beta.** The
  words follow what Mongolian banks show (pending is "Хүлээгдэж буй"); the shared
  terms are in [the glossary](../l10n-glossary.md), and a review sheet lists every
  phrase with where it appears. *Rejected:* shipping the draft unchecked; waiting
  for an outside translation.
- **Dates: "9-р сарын 30"** inside sentences and lists ("2026 оны 9-р сарын 30"
  with the year); the calendar's title reads "2026 оны 9-р сар". Rows and the
  chart keep 09.30 and 2026.09.30 in both languages. *Rejected:* 2026.09.30
  everywhere; leaving dates as they are.
- Amounts, ₮ and shortcuts are the same in both languages. Payee and category
  names are the user's own and are never translated.
- From the budget review: the working balance is **"Үлдэгдэл"**, never "Боломжит"
  (that's the bank's available balance, the figure the app tells people not to
  type); confirming a scheduled row is **"Бүртгэх"**, so it can't be mistaken for
  cleared ("Баталгаажсан"); the transfer category is **"Данс хооронд"**, since
  banks call any payment to a person шилжүүлэг; the lowest point reads **"Доод
  үлдэгдэл"**; cards and loans group as **"Карт, зээл"**.
- The app's own names (opening balances, adjustments) follow the language; a
  new account left unnamed is saved as "New account" or "Шинэ данс", whichever
  is showing, and stays that way until renamed.

### Import: the bank file's own columns (owner, 2026-09-30)

Mongolian banks don't export OFX or QFX, so import reads whatever file the bank gives
(TDB's `.xls`, `.xlsx`, CSV) and the person says what each column holds. The owner's
two assumptions: files are tables, and a person keeps using the same export for an
account. Design in [ADR 0002](0002-tdb-import-format.md), "Any bank's file".

- **Option A, file first (chosen).** The window shows the file's own columns and its
  first rows, with a choice over each column: Date, Amount (+ in, − out), Money in,
  Money out, Payee, Memo, Bank's balance, Not used. The file's name for a column sits
  under the choice. Rows that won't come in (headings, totals, blank lines) show
  dimmed. *Rejected, option B:* the app's fields listed, each with a menu of the
  file's columns. It hides the data behind menus, so you can't see what you're matching.
- **The app guesses first.** Each column's choice starts at the app's best guess, and
  the bank's running balance proves the amounts are read right. A date like 03.04
  that reads both ways gets two choices, each showing the date it would make. One amount column
  gets a choice of which sign is money out.
- **Remembered per account.** Confirming saves the columns for that account. A later
  file of the same layout opens straight on the rows with "Read with the columns you
  set for this account last time" and Change columns. The open dialog offers the
  file type used last on that account first.
- **One window: columns above, rows below.** The summary reads "63 new rows · 12 match
  rows you typed, which become cleared · 4 already in the ledger · 3 rows with no
  date or amount left out". Each row is tagged New, Matches (the typed row's payee
  and date) or Already in. Enter or **Import 63 rows** writes it; a file with nothing
  new says so in place of the button.
- **Warn, don't block.** If the bank's balance doesn't add up, a big coral line says
  which row and both numbers, and the import still goes ahead on a click. A second line
  compares the cleared balance after the import with the file's last balance.
- **Where it starts:** Import… beside Reconcile in the account header (both are about
  matching the bank). ⌘Z undoes the whole import as one action. The toast names the
  rows, the typed rows now cleared, and "Not categorized" when it was used.
- **From the reviews (2026-09-30):** each row's tag can be clicked. A match becomes
  its own row, then Left out; a new row is Left out and back. When the new rows fall on
  days this account already has imported rows, a big coral line names the dates and the
  count, with **Leave the new rows out**. Typed rows in the file's dates that nothing
  matched are listed in gold ("…aren't in this file: Номин ₮12,000.00 on 09.14"),
  since the bank never had them or has them at another amount. The cleared-balance line
  gives the gap. Lines without a date (headings, totals) are counted quietly; a row with a
  date but no readable amount is named in coral. The button says what happens: "Import
  63 rows · clear 12". Columns saved from a file whose balance didn't add up are shown
  again next time, not skipped.
- **Rows before the opening balance (owner, 2026-09-30, option a):** a big coral
  line with the numbers ("3 rows are dated before this account's opening balance
  (₮1,023,000.00 on 2026.09.16), which already counts them"), and by default **Move
  the opening balance to 2026.09.09 at ₮1,000,000.00**: the day before the file, less
  what its rows add, so today's balance doesn't change. "Leave it (those rows count
  twice)" is the other choice; ⌘Z undoes either. *Rejected (b):* importing only rows
  after it by default.
  **A reconciled opening balance (owner, 2026-11-02: "We don't need that much
  information. It's too much. Just skip them"):** the rows it holds are skipped, with no
  warning and no choice. *Rejected:* three layouts that explained the choice (groups, two outcomes, a side panel). The
  same call took out the line that the bank's running balance adds up (it's said only
  when it doesn't) and the count of lines without a date. The line that this account
  already has imported rows in the file's dates no longer counts this file's own rows.
  Apart from the bank, the line adds what the skipped rows come to, since a row the
  same day as the balance, after it was true, is new money (budget review). An opening
  balance holds rows up to the day it was true for, wherever a move has put its date.
  **The rows are gone from the window (owner, 2026-11-02: "I don't need to see the
  transactions. Just show me how many were imported and how many were skipped"):** it
  says "3 rows to import · 12 skipped", with the balance line under it, and fits what
  it holds. This replaces the summary, the preview, and each row's clickable tag
  described above: a row can't be turned in or out by hand any more. What's left is
  said only when something needs it: the balance apart from the bank, a file that
  doesn't add up, another currency, typed rows the file lacks, a same purchase.
  **Rows on its own day count too (2026-10-15, version 0.34.3):** the owner typed a
  balance in setup, which dates it today, then imported the bank's last 15 days, and
  the balance came out off by today's rows: the line only caught rows dated *before*
  the balance's day. A balance typed today is what the bank showed after today's
  rows, so rows on that day are now held by it too ("dated on or before"); "Leave it"
  still covers a balance typed before a later row that day.
- **A match's date (owner, 2026-09-30, option a):** the typed date stays unless the
  bank's is in another month; then it takes the bank's, so the month's reconcile
  matches the statement. The preview says so ("dated 10.02, the bank's"). *Rejected:*
  always the bank's date (b); always the typed one (c).
- **Categories:** each new row gets the income or spending category last used with its
  payee on that account (never another account, so an own-name payee can't turn rows
  into transfers); otherwise **Not categorized** (Ангилаагүй), an ordinary category the app
  makes in the language showing, which the person can rename or delete. It isn't
  called "Unassigned": in an envelope budget that means money waiting for a job.

**Three calls on a US credit union's files (owner, 2026-10-06; detail in ADR 0002 "The
owner's calls"):**

- **The bank's own category is not brought in.** ("No, I don't want to use the bank's
  categorization.") A column named Classification or Category, or an OFX memo that
  holds nothing else, starts left out; the person can still pick it. Rejected: putting
  it in the memo, which is the field for their own notes.
- **An OFX file's one balance is shown** with its day against the cleared balance after
  the import, as the table's last balance is.
- **Rows already imported from the bank's other kind of file are caught** by day and
  amount and start left out, tagged "Already in · same day and amount"; a click brings
  one in. The owner's worry, two things at one price on one day, is answered by
  counting (one row already in answers for one row of the file) and by name.

**A new account can be answered by its bank file (owner, 2026-10-06: "Don't you think
on the account creation wizard there should be an import option that could answer the
balance question?"; picked A of three):**

- Beside **Start account** on "What's in this account today?" is **Or import a file
  from your bank** (not on a cash account: there's no file). It opens the import
  window, whose first line reads "This file starts at $412.08 on 1 June 2026 and
  ends at $1,860.75 on 5 October 2026. The account starts from it."
- **The starting balance is the file's**, dated the day before its first row: a
  table's first balance less its first row; an OFX file's one balance less every row.
  Import writes it and the rows together, and one ⌘Z takes both back to the question.
- **A file with no balance says so and asks** the same question in the window ("This
  file doesn't give a balance. What's in this account today?"); what's typed is worked
  back through the rows coming in. Left empty, the account starts at zero before them.
- *Rejected:* B, type the balance first and be offered Import after (answering a
  question the file could have); C, type it and import, the app comparing the two (the
  safest, and the most work; the window already shows the bank's figure to check
  against the banking app).
- **This changes the onboarding sequence below:** import was step 3, "optional and
  skipped by default", after every balance had been typed in step 2. It is now one of
  the two ways to answer step 2 for an account that has a file.
- **Start from** (owner, 2026-10-06: "Yes, it should default to the current budget
  period"; the `budget-expert` agent's advice). The window has a **Start from** date,
  first set to the first day of the budget period today is in (the month, or the pay
  period the Budget page is viewed by) when the file reaches back before it, else to
  the file's first row. Rows before it don't come in and aren't listed; beside the date
  it says "4,474 earlier rows in this file are left out" and a **The whole file**
  button brings them back. The line under it reads "The account starts on 1 October
  2026 at $2,140.11. The file ends at $1,860.75 on 5 October 2026.", the balance being
  the file's for that day. *Why not everything:* rows from before the budget began
  change no figure on the Budget page, a new ledger has no categories for them to
  learn, Savings looks back three months only, and 4,500 rows waiting in Not
  categorized never get done. A short start can be made longer later (importing the
  file again offers to move the opening balance back); a long one can't be made
  shorter once the session's undo is gone. *Rejected:* defaulting to the whole file.

**The Not categorized tab holds this budget period's rows** (owner, 2026-10-06: "don't
give the user all that noise that serves no purpose. The uncategorized tab's view
should default to those transactions that are uncategorized within a given budget
period."). The tab and its count are the rows waiting in the period today is in (the
month, or the pay period the Budget page is viewed by); with none in it the tab isn't
there. Older ones are still in All, and a search for "Not categorized" finds them.
*Not built:* choosing another period for the tab.

### One currency left, one account left (owner, 2026-10-07)

The owner deleted every account but one, in tugrik, added a category, and its Edit
still offered a Currency dropdown of tugrik and dollars; **Paid from** read "All
accounts" with one account to choose from ("I don't even know if this is worth
changing").

- **A new category is made in a currency there is an account in.** It used to start
  in the currency the budget began in (`budget.currency`, kept so that adding a
  dollar account can't change what amounts mean), which here was dollars with no
  dollar account left: the category came out in dollars, with no choice shown, and
  that is why its Edit offered both. Now it starts in the budget's currency only
  while an account is in it, else in the currency the accounts are in.
- **The budget is in the currency it began in only while something is in it**
  (`Budget.currencyOf`): an account, archived ones included, or a spending category.
  Once the last is gone, it is the currency the accounts are in, so the Budget page
  doesn't lead with a column for a currency nothing is in.
- **A category that really is in a currency with no account left keeps the dropdown**
  in its Edit: it is the one way to bring it over, and changing a category's currency
  drops its plan and says what it loses first (rule 28). It isn't changed on its own.
- **Paid from names the account when there is only one** in the category's currency
  ("TDB Checking"); "All accounts" is for two or more, and "No accounts" when the
  currency has none.
- **Deleting a category asks where its rows go only when it has rows that still
  exist** (owner, same day: clearing out the dollar categories, each Delete said "Only
  deleted rows are filed under it. They move to:" and wouldn't go on until a category
  was picked, for rows that went with the dollar account). A row that was deleted,
  on its own or with its account, isn't counted: nobody can see it, so nobody can say
  where it belongs. The category is deleted at once, with the usual popup and Undo,
  and the deleted rows stay filed under it. They can only come back by undoing their
  own delete, which the session's undo reaches after it has undone the category's
  (newest first), so they find it there. *Before:* the database refused to delete a
  category with any row at all, deleted ones included, so that an old delete undone
  later would find a live category; that made a required choice out of something the
  owner couldn't see. A merge (Delete with rows, or a rename onto another name) still
  moves deleted rows along.

### The popup is a card (owner, 2026-10-06)

The owner sent the popup after a category was picked, in light mode, and said "Not
loving the way this looks". It was one line as wide as its words, centered on the
window: with a bank's 41-letter payee it ran nearly the window's width, lay over Net
worth in the sidebar and the last row, said the payee and the category twice, and was
white on brown (light mode's deeper gold), which read as a warning. The design
committee ran on it; two mockups went to the owner, who picked A.

- **A card 440 wide in the page's bottom-right corner** (40 from the right, 36 from
  the bottom), on every page. It never reaches the sidebar. In a register it covers
  the last rows' amounts and balances and the right 75 px or so of their Category
  column (a long chip such as "Not categorized" runs a little under it; the code
  review of 2026-10-07 corrected the claim here that the chips were left free). One
  width, so Undo and × are in the same place in every popup.
- **Three parts, each only when there's something for it.** What happened, with Undo
  and × at its right; it wraps as far as it needs and is never cut (its last clause is
  often the amount). Then **the row it happened to, on its own line**, smaller, cut
  with "…": a bank's payee is data, not part of a sentence, so the sentence above it
  never contains it ("Filed under Bank fees", not "EB-INTERBANK… → Bank fees"), and
  Mongolian never has to hang a case ending on a bank's string. An undo keeps the
  line, so "Undone · Filed under Bank fees" still says which row. Only a row's
  category and Always file use the line so far; the other popups keep their one
  sentence. Then **the one further thing on offer, as an outlined button** across the
  card.
- **Gold with dark text in both modes** (`Mid.toast`, `Mid.onToast`): light mode had
  drifted to white on its deeper gold. In light mode the card has an edge in that
  deeper gold and a lighter shadow.
- **It stays while the pointer is on it**, so it can't go from under a click.
  Otherwise 6 seconds, 12 with an offer, as before. From the reviews (2026-10-07),
  which found three ways the first build broke that promise:
  - Once the pointer leaves, it stays the longer of what's left of its own time and
    four seconds. (Leaving used to restart it at four, so an offer the pointer merely
    crossed on its way elsewhere went after 5 seconds instead of 12.)
  - A popup that takes the place of one the pointer is on (⌘Z, the card's own Undo,
    its offer button) stays under the pointer too. (It used to run its 6 seconds and
    go, and the click meant for its Undo landed on the row beneath.)
  - Only a pointer that moved or clicked on the card holds it. One that appears under
    a pointer left resting in that corner leaves in its own time. (It used to stay for
    good, over the last rows' amounts.)
- **A click on the card isn't a click away** from a row open for typing: × or the
  offer leaves an empty Add row open and a half-typed one its cursor.
- **Opening an Edit puts the card away** (a row's, or a category's on the Budget
  page): in the corner it lay over the Edit's Cancel and Save, and a pointer going
  for Save landed on the card and held it there. ⌘Z still undoes what it said. For
  the same reason **a new category says nothing in a popup**: its Edit opens under
  its row, which is the confirmation (as a new account says nothing).
- **A row with no payee has no second line** (it was drawn empty).
- **Undo is level with the sentence on a Mac** (owner's screenshot, 2026-10-07). A
  Mac draws buttons 8 shorter than the tests' platform does (Flutter's compact
  density on desktop), so in the real app Undo sat 4 above the sentence beside it and
  the offer button was 26 high, not 34, while every golden showed them right. The
  card's two buttons now keep the standard size on every platform, and a test run as
  a Mac checks it. **The same gap may be elsewhere:** goldens are drawn at standard
  density, so they can't show a button the Mac shrinks.
- *Rejected:* **B**, centered on the page at 520 wide with the payee on top, a filled
  button and a sentence under it (more lines, and it sits over the category chips);
  keeping the strip and capping its width (still the row of controls); asking it as a
  question with "Yes, every row" (it promises more than happens: only this account's
  rows still in Not categorized are filed).
- *Not built, a new feature to ask about:* the same offer at the foot of a row's
  category dropdown, so one that was missed can be found again. *Left as they were:*
  popups that aren't saved changes (why a row can't be saved, "Couldn't…") take the
  same card.

**"Always file LoveSol under Income"** (owner, 2026-10-06: "you'd need to treat income
the same as any other category. If I get something from LoveSol, and I choose my
Loveland Solutions pay check from the ledger category dropdown, then the app should
offer to remember that for the future."):

- Picking a category from a row's dropdown shows, in the popup at the bottom, a
  button: **Always file this payee here, and 9 more rows now** (reworded 2026-10-06
  with the popup's redesign: the payee and the category are on the popup's own lines
  above it, so the button names neither; it used to read "Always file LoveSol under
  Income · 9 more rows waiting". One sentence since the words pass of 2026-10-07:
  after a dot, "9 more rows now" had no verb and read as a count, where "and" carries
  "file" over to the rows). Taken back, the popup reads "Undone · Always filed under
  Income" and no longer says rows were filed. Clicking it files that payee's rows still in Not categorized
  on this account and keeps the rule; the popup then reads "Always filed under Income ·
  9 more rows filed" over the payee. One ⌘Z takes back the rows and the rule. Not offered on a transfer or split, for Not categorized
  itself, or when it's already the rule.
- **A payee fits when its name starts with the one clicked**, whatever the capitals
  (owner: "This is all good" to that), because banks put a date or a number after a
  name. The longest beginning wins. Kept per account
  (`import.rules.<account>` in preferences, `PayeeRule` in `import/mapping.dart`; no
  schema change). An import asks the rule first, then the category the payee had last.
- **Each pay is in the dropdown by its name** (owner, 2026-10-06: "if there is an
  income transaction, then the Income categories should be at the top of the dropdown.
  Otherwise, the outflow should be there. Obviously, you'd need to be able to assign
  income to a given paycheck otherwise the whole budget app would fall apart").
  - **On money in**, the dropdown starts with each pay paid into that account
    ("Income · Loveland Solutions"; "Income · paycheck" for a single pay with no name),
    then Income, then the spending categories. **On money out**, the spending
    categories come first and Income last, and no pay is offered.
  - **Picking a pay makes the row that pay's paycheck** (`takeAsPay`): it's filed
    under Income and tied to the pay, so the Budget page's Income tab counts it as
    received; the payday it stands for (the nearest planned one, early or late) stops
    being expected, so the forecast doesn't count it twice; the next payday is
    scheduled. The row's chip then reads "Income · Loveland Solutions". One ⌘Z.
  - **The offer carries the pay:** after "Filed under Income · Loveland Solutions",
    the button moves that payee's waiting money-in rows as paychecks, oldest first,
    and the next import does the same (`PayeeRule.payId`; `ImportRecord.paid` for the
    import's undo). Money out from the same payee is never a paycheck.
  - **Typing a new row** (owner, 2026-10-06: "Well. Build it."): the Category field
    lists each pay paid into the row's account by the same names, filed under Income.
    Saving makes the row that pay's paycheck, in the same write and the same ⌘Z. The
    list follows the same order: with `+` typed before the amount (money in) the pays
    and Income lead; otherwise the spending categories do. A payee's remembered
    category never fills in a pay by itself. A row dated ahead is only scheduled, and
    is the paycheck once it is confirmed. Since 2026-12-26 it is asked whether it is
    the paycheck or extra ("Expected paycheck, or extra money?"). Not while editing a row: there the dropdown on
    the row does it.
- **Loose ends:** the offer isn't made from a row's Edit, only from the dropdown.
  The list of rules, and the way to drop one, is the Payees section (below, "Payees:
  its own section").

### Every currency (owner, 2026-10-02)

"I want to support all the currencies." The list, where it comes from and how
each is shown is in [currencies.md](../currencies.md): 155 ISO currencies, each
with its own decimals (yen has none, a Kuwaiti dinar three), and the symbol its
own people write (`$` for a Canadian dollar too, `¥` for the yuan, `kr`, `zł`;
and **every currency has one** (owner: "every currency should have a symbol"):
where the usual source has none it's the sign or abbreviation in common use,
`฿`, `₸`, `KD`, and a small bundled font draws the 13 signs the app's fonts
lacked). Two that share a symbol are told
apart only while a ledger holds both: then the Canadian reads `CA$`. Add account picks from a dropdown of all
of them with a search; a category's dropdown lists the currencies there are
accounts in. **Every row of the list reads the same way** (owner's correction:
"you have the three digit abbreviation in the wrong place on some of these"):
the symbol in a column at the start, empty for a currency with none of its own,
then the name, then the code at the end. The code never stands in the symbol's
place there. **The symbol in that column is the currency's real one** (owner's
correction: "I think the symbols aren't right now on the left side", of `CA$`
and `CN¥` standing where `$` and `¥` belong, and of most rows having none).
Tried and rejected on the way: a made-up symbol no other currency shares
(`CA$` always), and dropping symbols made of letters (`R`, `zł`). The list is
tugrik and dollars, then by name. The owner was asked how two `$` currencies should read and whether
yen shows no decimals, and said to go ahead; both are as above until they say
otherwise. What follows about tugrik and dollars holds for any pair.

### Tugrik and dollars (owner, 2026-09-30)

The owner asked that accounts can be made in MNT (₮) or USD ($). ROADMAP E had
already decided the rest: totals shown per currency and never converted, and both
sides of a transfer between currencies. Built on that:

- **The sidebar shows whole amounts, cents included** (owner, 2026-09-30: "I'd prefer
  to have the whole amount here"): each account's balance and net worth read
  ₮4,289,291.00 and $9.00. *Rejected:* rounding to whole units there.
- **Spelled "tugrik" in English** (owner, 2026-09-30: plain English
  letters). *Rejected:* "tögrög".
- **Chosen when the account is made:** Currency, "₮ Tugrik" or "$ Dollar", under
  Type (owner, 2026-10-03: the label read "Kind"; the word is "Type"). It defaults to the currency most accounts are in (₮ for a first account, not
  whichever account is on screen), a default rather than a required choice. The hint
  says it can't be changed later yet; whether to add that is with the owner.
- **An account's money is in its symbol everywhere:** register, header, forecast,
  reconcile, pay, import, the sidebar, toasts. In All accounts each row shows its own.
- **Never added across currencies:** net worth is a line per currency ("₮16,228,750"
  then "$250"); a category's total reads "₮X · $Y". *Rejected (ROADMAP E):* one
  total at a typed rate.
- **A transfer between currencies takes both amounts** (taken out on 2026-12-26, see
  "Money moves only within one currency"; older ones still read this way). Under the transfer line the
  entry row asks "Arrives in Chase:" (or "Left Chase:" for money in), and shows the
  rate once both are in ("₮3,450.00 per $1"). The row then reads "$1,000.00 there ·
  ₮3,450.00 per $1". Each currency's entries pass through a hidden "Currency
  exchange" account, so each still adds up to zero and no rate is stored.
- **Move to** offers only accounts in the same currency; a transfer between
  currencies stays where it is.
- **From the reviews:** the amount field's hint carries the symbol (₮0.00, $0.00), so
  a receipt can't slip into the wrong currency in All accounts; "Sent from Chase:"
  (not "Left", which read as a balance); the row reads "Chase: $1,000.00 · ₮3,450.00
  per $1"; an import file that names the other currency gets a big warning with a
  real row ("₮86,400 would become $86,400"); a category total words each currency
  ("₮120,000 spent · $20 refunded").
- **Savings counts one currency** for now: the one most open accounts are in (₮ on
  a tie). It names what it leaves out ("Not counted here yet: Khan USD $3,000."), the
  fund picker shows those accounts but can't pick them, and a typed month of spending
  is kept with its currency. The owner decides how Savings treats two currencies.

### Onboarding: the first half hour (owner, 2026-10-05)

A new person's first launch opened on the demo's TDB Checking and Golomt Visa with
nothing saying it was a demo, and Settings → Start over was the only way to their own
money. The `budget-expert` agent designed the setup from the accounting: what has to be
true before the first period's numbers mean anything. Its three findings about the app
as it stood:

- **An unmarked home loan makes the Budget page unusable.** "You have" is cash and bank
  less what the cards owe (`Budget.of`, `BudgetPool.money`), and a mortgage or student
  loan is left out of it only if the account carries that role — which could only be set
  on the Savings page. A ₮68,000,000 home loan added as "Card or loan" gave You have
  = −₮61,210,000 and a top pane reading "Cards owe more than you have", with nothing
  saying why.
- **A savings balance switches the coral warning off.** Money in Khan Savings counts in
  Not assigned, so "more assigned than you have" can't fire until that money is spoken
  for. On ₮6,790,000 across the accounts with ₮1,755,000 assigned, Not assigned read
  ₮5,035,000 in black, ₮6,200,000 of it renovation money.
- **Nobody chose when the budget started.** `BudgetKeys.began` was written as a side
  effect of the first assignment (`_setBudgetAmount`), set to the period's first day.

The decisions:

- **Money already saved gets an envelope in the wizard** (owner, 2026-10-05). A step
  asks what the saved money is for and makes a category with that one account checked,
  on the dedicated-account rule and the Stop at cap. Nothing changes in how money is
  counted; the coral warning starts working because the money has a job. *Rejected:*
  leaving accounts marked as the fund out of You have (spending from them then breaks:
  the money was never in the pool it's spent from), and saying it in words under Not
  assigned while the warning stays off.
- **What's owed is not the Budget page's job** (owner, 2026-10-05: "Cards should just be
  budget categories. We'll track their balance and paydown later on the Savings page." …
  "Same with Loans." … "the savings page that we haven't really worked on will track what
  they owe and help them pay it off. That's not the job of the budget screen."). This
  **reverses the 2026-09-30 call** recorded above under the first build ("Card debt
  reduces the money", option A, which rejected a card-payment category as the common
  convention). What forced the reversal: option A made the pane's first figure an
  intermediate subtotal — accounts less debt — that no bank shows, nobody holds in their
  head, and nothing can be checked against. The owner asked twice what it meant ("What
  does 'You have' mean???"), which is the answer.
  - **"You have" is cash and bank, and nothing else.** No subtraction, nothing hidden,
    no tooltip doing the real work. It ties to the sidebar and to a bank app. In the
    demo ledger it reads ₮16,868,950 while net worth reads ₮16,228,750; the difference
    is the Visa, which is what net worth is for.
  - **A credit card or loan's payment is budgeted as a category, like rent** (owner's
    choice of two): you make a category, give it an amount and a due date, and paying
    the card from the bank is that category's spending. *Rejected:* a category that
    fills itself as the card is used — always arithmetically right, but it's the
    convention other apps use and it's a category that behaves unlike every other one.
  - **What is owed, and paying it down, belong to Savings**, which is barely built. The
    Budget page never shows a balance owed.
  - **The consequence, accepted:** buying on a credit card *raises* Not assigned, by the
    amount of the purchase, until the card is paid. The category records the spending
    while no money leaves the bank, and `notAssigned = money − held` does the rest. This
    is unavoidable once a balance owed is out of the sum — the only alternative is the
    self-filling category that was rejected. Covered by a test in `budget_test.dart`.
  - **Two predicates, not one.** `Budget.counts` is money to budget: assets only.
    `Budget.spendable` is the accounts a category can be spent from: cash, bank and
    credit cards, never a mortgage or student loan — the owner's 2026-10-02 correction
    ("a card is an account; if they plan to pay with it, let them") lives here. They were
    one function, and separating them is what keeps the Visa in a category's **Paid
    from** list while taking it out of the money.
  - **Every credit card and loan can name the category its payment comes from**, through
    the account menu's "Payments come out of ▸"; it used to be offered for a mortgage or
    student loan only.
  - **Gone with it:** "Credit cards owe more than you have" on the pane (impossible now),
    and the `paidOverTime` role plus the "Paid off" question on Add account, both built
    earlier the same day for the superseded model. Keeping a control that changes nothing
    would have been an element without a purpose.
  - **Say "credit card", never "card"** (owner, 2026-10-05: "Are they gift cards?").
    "Credit card or loan" on Add account and in the account menu, "Credit cards owe…"
    wherever it survives. The UI-card sense in translator notes is left alone.
  - **The first row is "Cash & bank"**, not "You have" (owner, 2026-10-06: "come up with
    something better than 'You have', for heaven's sake"; the `ux-writer` pass chose it).
    The figure stopped being a possession and became a place — the money sitting in two
    kinds of account — so the label names the place. **Deliberately the same words as the
    sidebar group**, so the number can be checked twice: against the sidebar and against
    a bank app. It also ends the collision with **Net worth** below it, which counts what
    's owed and is therefore smaller: one row says where the money is, the sidebar says
    what it all comes to. The pane now reads `Cash & bank → In categories → Not assigned`.
    *Rejected:* "In accounts" (good parallel with "In categories", but a credit card is
    an account, so it would be wrong about the Visa and would need the tooltip back);
    "In the bank" (leaves out cash, which is not a rounding error in Mongolia);
    "Accounts" bare (reads as a section heading); and "Spendable", "Available",
    "To Budget", "Ready to Assign" — other apps' words, and abstractions nothing can be
    checked against.
  - **"Not assigned" stays.** The "reads like an error state" finding came from the vague
    row above it; with the top row naming a place, the bottom row is plainly the rest.
  - **The tooltip is gone.** `planKeyHaveTip` said "Cash and bank", which is now the
    label — an element with no purpose. Its Mongolian still said "less what the cards
    owe", which had become false. The `tip:` parameter it was the only user of went too.
  - **The label column is measured from the Mongolian**, not the English: "Бэлэн мөнгө ба
    банк" wrapped to two lines at 120 px and made the first row ragged, so it is 150.
  - `planOverConsequence` now says cash and bank go below zero, not "the accounts" — a
    credit card is an account but isn't in this sum.
  - **Cash is its own Type** (owner, 2026-10-06: "I don't even think we should call it
    'Cash and bank' unless one of the accounts is cash. That should probably be an
    account type."). Add account offers **Bank account · Cash · Credit card or loan**.
    Both of the first two are `AccountType.asset` to the ledger — the double-entry model
    is untouched — and the Type the person picked is kept in the sidebar-group column,
    which was already derived from the type and is never edited by hand
    (`LedgerGroups.cash` / `.bank` / `.credit`, `AccountInfo.isCash`).
    - **A cash account is offered neither Reconcile nor Import**, and loses the "Last
      reconciled" line: there is no statement to be checked against and no bank file to
      read. This is what earns the Type beyond the label; it was wrong before and nobody
      had noticed. A counting flow for cash is still not wanted and stays on the roadmap.
    - **The sidebar has three groups**, Bank / Cash / Credit, where it had two.
    - **The Budget row names what the ledger actually holds**: "Cash & bank" only with
      both, otherwise "Bank" or "Cash" — the same principle as telling two currencies
      apart only when a ledger holds both. With no asset accounts at all it reads
      "Cash & bank", the fullest name for what could go there.
    - **Schema v18** renames the old `Cash & bank` group to `Bank`. **No existing
      account is made cash**: the ledger can't know which is a wallet, and guessing from
      a name would be wrong in any language. The person says so, by making it or by
      changing its Type. Covered in `migration_test.dart`.
    - Cash counts as money to budget exactly as before. Nothing about the arithmetic
      moved.
- **No demo at first launch** (owner, 2026-10-05). The wizard is the first screen, on an
  empty ledger. What a filled-in Budget page looks like is shown as a picture where an
  envelope has to be explained — nothing written to the database. Fake money teaches
  nothing about the person's own money. *Rejected:* the demo as a labelled second ledger
  opened and closed from Help (the app has no notion of two ledgers; worth revisiting as
  a tour), and leaving it as it was.
- **The sequence**, six screens of real work, about half an hour. The recovery key stays
  first, before any data, and is never mentioned again.
  1. **One date for every opening balance**, defaulted to today — the heading of step 2,
     not a screen of its own. Accounts dated different days make You have a figure from
     no single day.
  2. **The accounts and what's in each today**, with a list to jog memory (the bank pay
     goes into, other banks, savings, cash in the wallet, every card, Storepay or
     лизинг, a dollar account, a home loan, money for a business — a business till
     inside the household wallet makes the shop's takings read as income). **An account
     that owes money is asked how it gets paid** — in full each month, or a set amount —
     which is what decides whether its balance comes off You have ("Only debt due now"
     above), and a set amount leads on to the payment as a bill. A home or student loan
     is marked here too, not left on the Savings page. One cash question: "How do you pay
     for everyday things? Card and bank · Cash · Both", because the drift from unrecorded
     cash never corrects itself.
     **Corrected (owner, 2026-10-07: "we only want them to add bank accounts they
     want to track").** The step doesn't ask for every account. Its line is "Add the
     accounts you want to track", and the memory list is gone: the mockup had drawn it
     as nine add buttons under "Add every account you keep money in or owe money on",
     which pressed for completeness. The add buttons are the app's three Types.
     Cash & bank is then the money in the accounts they chose to track.
  3. **Import, optional and skipped by default** — and **before the first assignment**,
     because rows imported into a budgeted period push envelopes under with no warning.
     Placed earlier, the first-period offer catches them. It buys payee autocomplete and
     real figures to look at; nothing the budget's correctness needs.
  4. **Which period the budget starts in:** this one, or the next when the period is
     more than half gone and nothing has been assigned.
  5. **Pay**, the setup that exists, reached in order instead of from the gold nag.
     Answered, never skipped: "I don't have regular pay" is one of the answers, or the
     Income tab wears a gold dot an irregular earner can never clear. The amount is
     **what arrives in the bank, after any loan taken from the salary** — typed gross,
     the forecast is optimistic every period.
  6. **The bills with dates:** rent or the home loan payment, СӨХ, electricity and
     heating, water, phone and internet, kindergarten or school, insurance, an
     instalment. These are the ones that fail silently.
  7. **Two or three everyday amounts:** food, transport, everything else. Every field
     may be left empty, so it blocks nothing.
  8. **Money already saved: what is it for?** Shown only when an account they don't
     spend from holds money. "Nothing yet" is a valid answer.
  9. **Assign what you have now**, the bills due before the next payday first.
  10. **What to do tomorrow**, one screen and no data: record everything including cash;
      **moving money between your own accounts is a transfer, never a category** (the
      commonest way an envelope budget breaks: the envelope empties and the money reads
      as spent); confirm a scheduled bill instead of typing it fresh; come back on
      payday and assign the rest.
- **Eight to ten categories on day one, not fourteen.** Three to six dated bills, two or
  three everyday amounts, one line for money already saved. Splitting a category later
  is a name and one question; un-splitting four is a merge. *Rejected on day one:* a
  category per card or instalment (a card envelope can never be spent from), and
  "Bank fees" as its own ₮380 line.
- **Decided along the owner's rules rather than asked:** Paid from defaults to the one
  account pay lands in (answering the 2026-10-05 open question — a dated bill with no
  account left checked is in nobody's forecast); the wizard writes the budget's start
  on purpose instead of it falling out of the first assignment; a mid-period start says
  so in a quiet line ("This period counts from 10.10") because Spent is then only part
  of a month and the plans read short until payday; the first period's Income reads ₮0
  with opening balances only, which is a line and not data (recording the paycheck would
  take the money out of the accounts twice).
- **Uncleared rows are not asked about at setup.** The opening balance is cleared, the
  bank's figure already holds everything posted, and the budget and forecast read posted
  rows whatever their cleared state. One sentence beside a card covers the exception: a
  charge made today that hasn't posted means the owed figure is low.
- **The wizard sets `ledger.started` the moment it opens**, or a wizard opened and
  abandoned gets the demo seeded underneath it at the next launch
  (`seedDemoIfEmpty` skips only a ledger where `startedOwnLedger()` is true).

Still to build for the sequence: the loan question, writing `began` deliberately, the
mid-period line, and every step after the accounts.

**Presentation: setup inside the app's own window** (owner, 2026-10-07, "Let's do A",
from three mockups drawn out of the design committee's reports in
[committee/onboarding/](../committee/onboarding/)). The sidebar is the real one, empty
at first, and fills under Bank / Cash / Credit as accounts are added; the page holds one
step; the steps are named in words across the top once there is more than one. The
balances on the left stand still while categories are assigned on the right, which is
the answer to the first-time reader who thought assigning moved money at the bank.
*Rejected:* one "Set up" page of lines that open in place (the order — import before
assigning, saved money before assigning — is the accounting, and a list only suggests
it), and one large question per screen with the accounts in a side panel.

**The accounts step, built first (0.14.0):**

- **A new, empty ledger opens on setup, and the app no longer seeds the demo.**
  `LedgerScreen.demo` is false in the app and true in most tests.
- **Setup shows** while `setup.done` is unset and either `setup.date` is set or the
  ledger has never had an account, deleted ones counted (`inSetup`,
  `domain/setup.dart`). A ledger that had accounts before setup existed has neither key
  and never sees it, even with its last account deleted (the code review caught the
  first version opening setup there). Three keys in the existing
  `Preferences` table; no schema change.
- **One line per account**: name, currency, and Balance or You owe, opened by one of
  three buttons (Bank account, Cash, Credit card or loan) that set its Type. The
  account and its balance are one write and one ⌘Z. × removes one, with Undo on the
  popup.
- **"Balances as of"** is one date above the list. Changing it moves every opening
  balance already typed (`redateOpeningBalances`), and ⌘Z moves them back.
  A reconciled opening balance stays where its statement has it.
- **The foot total** is "Cash & bank" (named as the Budget page names it) and what's
  owed, one line for each currency.
- **A line still being typed is kept.** Another Type's button keeps its name and
  amount, and "Open my ledger" adds it first; if its amount can't be read, that is said
  and setup stays. A name left empty is the Type's word, which is what the field shows
  in grey.
- **"How do you pay for everyday things?"** is asked only while there is no Cash
  account, since that is the only time the answer changes anything. From the bank
  (card, QR or transfer) · Cash · Both. "Card and bank" was the committee's wording; bare "card" is a word the
  owner rejected. With Cash or Both and no Cash account, a gold line says what will go
  wrong (money from an ATM reads as spent the day it's taken out, and the wallet isn't
  counted) and offers "Add a Cash account"; nothing is refused.
- **"BetterBudget never connects to your bank."** Said once, under the heading: the
  first-time reader expected a bank login, and nothing said otherwise.
- **Decided along the owner's rules rather than asked:** an account that owes money is
  not asked how it gets paid here. The answer once decided whether the balance came off
  "You have"; since 2026-10-05 nothing owed does. Whether there is a set payment each
  month is asked on the Bills step, where it becomes a bill. The step names across the
  top wait for the second step: one name alone is an element with nothing to do.
  Settings can't be reached during setup, so the language is the Mac's until it ends.

**The Pay step, built second (0.15.0):**

- **The step names are across the top**, in words: Accounts › Pay. The one on the page
  is underlined; the other is a click. Pay is grey until there is an account, since
  until then there is nothing for it. Only steps that are built are named.
- **Steps only move.** Continue, Back and a step's name write nothing but which step
  setup is on (`setup.step`), so a quit comes back to it. Continue and the Pay name add
  an account line still being typed first, as "Open my ledger" used to.
- **"Your pay" is the pay form that exists, on the page** instead of in a dialog
  (`_PayForm`; `_PaySetupDialog` now only wraps it). The page has the heading, so the
  form doesn't repeat it. Same fields, same words, same writes and the same ⌘Z.
- **One new line, under the amount, in setup only:** "The amount that lands in the
  account, not your salary before tax. A loan payment the bank takes afterwards is a
  bill." The first-time reader would have typed the salary. The committee's wording,
  "after tax and any loan taken from your salary", was dropped on the budget review: a
  loan the bank takes the day after pay lands would be taken off here and again as a
  bill. Not shown when pay goes into a Cash account, and not added to the dialog the
  owner already uses.
- **Two answers and no bare Continue:** "Save pay" and "I don't have regular pay".
  While neither is given the form is open, with no Cancel (nothing to go back to) and
  no "Open my ledger". Back still leaves.
- **Once answered, the answer is what the page shows**: each pay on a line worded as
  the Income tab words it ("₮2,100,000 · monthly on the 25th · into TDB Checking · next
  10.23") with Edit, and "Add other pay" for a second earner; or the one line "No
  regular pay" with "Add your pay". No popup: the line appearing is the confirmation.
  "Open my ledger" is at the foot, and isn't there while the form is open, since
  what's typed in it would be dropped.
- **Pay starts in the first bank account**, not a wallet listed above it.
- **The amount has the keys on arriving**, so a number can be typed at once (the
  form's own autofocus doesn't take on a page, where the register holds the keys).
  Esc closes an Edit or "Add other pay" wherever the last click was, as Cancel does.
- **A pay whose account was since removed** is still listed, without Edit, under the
  line saying pay needs an account. Removing an account doesn't stop its pay, in setup
  or in the app: not decided.
- **With only an account that owes**, the page says pay goes into a bank account or
  Cash and to add one on Accounts; the ledger still opens.
- **Decided along the owner's rules rather than asked:** the filled button on the Pay
  step is still "Open my ledger" because Pay is the last step built; it becomes
  Continue when Bills is. The filled buttons in setup no longer show a ⌘N tooltip (⌘N
  does nothing there).


### Four Savings steps (owner, 2026-10-09)

The owner: "Let's work on the savings portion of this budget. There will be four
steps. 1. Build a safety net 2. Eliminated Debt (credit cards, vehicles, not house)
3. Build a three to six month savings 4. Final Save for the future." They are the
four pictures the owner drew (`assets/logo/Images/Savings_*`). This replaces rule 25's
six steps; everything else in rule 25 stands.

- **The titles are the owner's words:** Build a safety net · Eliminate debt · Build
  three to six months of savings · Save for the future. Each step shows its picture
  to the left of its number, the night copy on a dark page (`SavingsPicture` in
  `ui/brand.dart`; the files are copied into `app/assets/brand/` by `prepare.py`).
- **Step 1, the safety net, is still one month of expenses** (rule 25). The owner
  renamed the step and gave no new amount.
- **A month of expenses comes from the budget** (owner, on seeing the step: "Shouldn't
  you know what a month of their expenses is? Maybe pull it from the budget and let
  them adjust it."). In order: the figure they typed; else what the budget holds for
  this calendar month (for each spending category, what its plan asks for the month
  or what is assigned to it, whichever is more), said as "from your budget"; else the
  three-month average of spending as before; else it asks. A card or loan payment
  budgeted as a category is in it like rent, which the average left out. "Type your
  own month" stays.
- **The safety net is kept apart: "in a different account (ideally) or a different
  category"** (owner's correction, the same day). The first build counted the whole
  of the account picked, and with one account that was every tugrik they had, their
  rent money included ("No, man"). A second build let them tick accounts and
  categories in a "Kept in" menu; the owner could not follow it ("I don't know what
  you're saying here"), and it counted money twice once a ticked category's money
  was moved into a ticked account.
- **The safety net is one budget category, and its Left is the count** (owner,
  2026-10-09: "Yes, build a, but I'll need to use it to see if it works"; the
  `budget-expert` agent's way A of three). The owner's two cases, saving straight
  into a savings account and assigning to a category then moving the money when they
  can, come to one figure: a transfer between their own accounts changes where the
  money is, never how much is saved.
  - **Safety net is built into the app, like Income** (owner, shown a button that
    made the category: "No, I think we should have a dedicated safety net category
    built into the app"). Every ledger past setup has one: it is made, with no
    button and no question, the first time such a ledger is opened without it, in
    the currency most accounts are in. It is the spending category carrying the
    mark an account used to carry (`AccountRole.emergencyFund`), so there is no
    schema change. It can be renamed and edited like any category; its menu has no
    Delete and its Edit no Archive. A category the owner had made with the earlier
    button, or one already named Safety net, becomes it, with its rows and amounts
    as they were.
  - The step counts what is Left in it. When the category's **Paid from** is only
    some accounts, the step says where the money is: "₮600,000 in Khan Savings ·
    ₮400,000 still to move there", or "All of it is in Khan Savings". With two or
    more accounts and no such limit, it says how to set one.
  - Money saved straight into an account is Not assigned on the Budget page; the
    step says "₮1,000,000 in your budget is not assigned to anything." with a
    button, "Assign ₮1,000,000 to Safety net" (no more than fills it).
  - The category is left out of a month of expenses.
  - **On the Budget page it sits last, under a quiet heading "Saved"** (owner: "we
    should probably create some type of visual separation"; and "Just safety net"
    when asked whether every category being saved in goes there). The top line is
    unchanged.
  - *Rejected:* B, both ticks with the overlap taken off (the figure rests on a rule
    nobody can see, and money saved straight into the account still reads Not
    assigned); C, only the savings account counts (with one account there could
    never be a safety net).
  - **An account marked as holding the fund before this is no longer counted.** Its
    mark stays in the ledger and nothing reads it.
- **Step 2 is every card and loan owing except the house:** not one marked Mortgage,
  and not a card marked "Paid in full every month". **A student loan counts here now**
  (it waited with the mortgage before): the owner left out only the house. "Student
  loan" is offered in a debt's menu only to an account already marked one. What was
  "Consumer debt" on a debt's line reads **"Debt to pay off"**.
- **Step 3** is as before. Its title no longer carries the number of months, so the
  3, 4, 5, 6 months buttons always show on it, not only while it is the current step.
- **Step 4, Save for the future, holds what were steps 5 and 6** as two headed parts:
  "Saving for retirement" (I am / Not yet) and "Paying off the mortgage" (as step 6
  was, less student loans). It is done when both are. What else belongs in it is the
  owner's to say (ROADMAP D: goals with dates).
- **Health coverage is no longer a step.** An answer already given stays in the
  ledger (`ready.health`) and nothing reads it.
- **Nothing in a ledger is changed or dropped,** and there is no schema change. The
  three steps that carried over keep the names a set-aside step is stored under; a
  set-aside "health", "retirement" or "longLoans" is passed over.
- **The page fills the window** (the owner's correction on the Budget page), with
  each step's words held to a width that reads.
- **From the reviews** (decided along the lines above): an account marked a student
  loan under the six steps shows as "Debt to pay off", already ticked, and picking
  that leaves its mark alone (the mark still keeps its payments in a month of
  expenses); "Paying extra on it" with no loan marked reads "Paying extra", not the
  question again. What the budget review found and was left for the owner is in
  STATUS ("Waiting on the owner" 17, and "Known bugs").

### A debt's interest rate on step 2 (owner, 2026-10-14)

Asked whether each debt on Eliminate debt should take its interest rate and its
monthly payment, the owner: "There should be a place to record the interest rate.
They should be able to update it there in savings or when they create the card.
There should be a tooltip or something that tells the interest rate is used in step
2." No monthly payment was asked for.

- **The rate sits on each debt's line** (layout A of three, the owner's pick): "Add
  rate" while there is none, else "2% a month"; a click opens a field under the line
  with %, the switch, Cancel and Save (Enter saves, Esc cancels, empty takes it off,
  one undo). An ⓘ beside it: "Step 2 uses this rate to show which debt costs you
  the most each month, so you know where to pay extra first." *Rejected:* B, the
  rate behind the debt's menu (out of sight); C, a table with Owed, Rate and
  Interest a month headings (busier).
- **A month's rate or a year's is the person's choice** (owner: "Let them chose how
  the interest rate works so that they have something that works in both the US and
  in Mongolia"). A switch, "a month" / "a year", beside the field. Where it starts
  is a default, not a question: a tugrik card or loan starts at "a month", since
  Mongolian banks say сарын хүү; any other currency at "a year".
- **On Add account**, a credit card or loan has an optional Interest rate line with
  the same switch, and under it: "Not required. Step 2 of Savings uses it to show
  which debt costs you the most each month."
- **What it shows:** under a debt with a rate, "about ₮48,000 a month in interest"
  (what's owed × the month's rate; a year's rate over twelve; whole tugrik).
  Debts are listed by that, most first, those without a rate last. Once two or more
  have a rate, the costliest reads "· costs you the most"; with one, there's
  nothing to compare. **The debt to pay extra on is still the smallest unless one is
  picked**: the order says what each costs, the pick stays theirs.
- **Kept as a Savings answer, not an account column:** `ready.rate.<account id>`,
  "2 month" or "24 year". No schema change, so the phone needs no new build; the
  other computer gets it through the change files like any preference. An account
  added and then undone leaves its rate unread beside it; redo brings both back.
- **The line "In the order of Personal Finances for Self-Reliance…" is gone** (owner:
  the steps are their own now). With it went the need for the course's Mongolian
  title.
- **Save for the future stays as it is** (owner: "We can put something on the road
  map, but let's keep it as is for now"); goals with dates are in ROADMAP D.
- A step's sentences stay 640 wide; the step is 760, so a debt line's name, amount,
  rate, what it counts as and "Pay extra here" fit in English and Mongolian.
- **From the reviews** (decided along the lines above):
  - The tip and the Add account line say only what the figure is: "Step 2 uses this
    rate to show about how much interest each debt costs you a month." The first
    wording added "so you know where to pay extra first", which the figure doesn't
    measure: a big loan at 1.5% a month costs more each month than a small card at
    3%, yet extra money saves more on the card.
  - "About" is said in two figures: ₮48,000, not ₮47,836. The costliest reads
    "about ₮300,000 a month in interest, the most of your debts", and not when the
    top two read the same.
  - Debts are sorted by cost only once two or more have a rate; until then, smallest
    first as before.
  - A rate that looks typed under the wrong period is warned about under the field,
    never refused: over 8% a month ("21.6% a month is 259.2% a year. If your bank's
    21.6% is a year's rate, pick a year."), or a tugrik rate under 3% a year.
  - "Add interest rate", not "Add rate" (the app has exchange rates too). A rate is
    digits with one decimal point or comma, and an optional %.

### Paying off debt: two ways, side by side (owner, 2026-10-27, #103)

How far along each Savings step is (#103). Steps 1 and 3 already said "₮600,000 of
₮1,800,000 · ₮1,200,000 to go" with a bar; step 2 said only "₮2,800,000 owed".
Asked what step 2 should count from, the owner: "The debt payoff should follow the
snowball method", then "you should also take into account the interest rates", then,
having read up: "I was wrong … Let's give them both the avalanche and snowball
methods. They should have a preview showing when they'll have things paid off with
either method." Of three sketches (A, cards side by side; B, a switch above the list;
C, a timeline for each way), the owner picked **A**.

- **Progress on step 2** counts whole debts: "1 of 5 debts paid off · ₮9,800,000 to
  go". Until one is paid off it stays "₮9,800,000 owed". A paid-off debt keeps a line,
  "Paid off" in green. Paid off means it owed something since the last day none of
  the step's cards and loans did, and owes nothing now.
- **A bar only on the debt being paid extra on**: "₮300,000 of ₮900,000 paid off",
  counted from the most it owed at the end of a day since it last owed nothing. New
  borrowing raises that mark; that's honest. **Step 4's house loan** has the same bar
  (owner: "Yes, the same way").
- **Two ways, the person's pick:** **Smallest first** (the snowball, rates left out)
  and **Highest rate first** (the avalanche; debts without a rate last). Smallest
  first until picked (`ready.method`). The list follows the pick, and so does "Pay
  extra here" unless a debt was picked by hand, which goes first under either way and
  is said. The two cards compare the ways themselves; with a hand pick neither is
  marked, a line says so, and a click on either follows that way and clears the pick
  (one undo). This settles #174: the list is no longer sorted by what each costs a
  month, and "the most of your debts" is gone; each line still says its interest a
  month. The guide names one way: "Pay the minimum on each, and everything extra on
  the first one in the list. When it's paid off, put its payment toward the next."
- **The preview:** under the list, "Extra each month, on top of the payments" (a
  button with the amount, "None" to start, `ready.extra`), then two cards side by side,
  each with when everything is paid off, about how much interest, and which debt goes
  first and when. A click on a card picks it, with undo. One paragraph under them says
  the difference: what one way saves in interest, whether one ends sooner, which
  clears its first debt sooner. Last, quietly: "If you keep paying these amounts and
  add nothing new to the cards."
- **How it's worked out** (`domain/payoff.dart`, the `budget-expert` agent's way):
  month by month, interest on each balance (a year's rate over twelve), each debt's
  own payment, then the extra and every freed payment to the first debt in the order
  still owing. Over 30 years is said as not paid off. A debt without a rate counts as
  no interest, and the step says the dates may come too early. Fewer than two rates,
  or the same order both ways: one sentence, no cards.
- **Each debt's monthly payment:** "Add what you pay a month" under its line opens a
  field (Cancel, Save, Enter, Esc, empty takes it off), kept as `ready.pay.<id>`.
  Without one typed, the plan of the category its payments come out of is used,
  said as "Pays ₮250,000 a month, from Car loan payment". What was paid in over the
  last three whole months is offered beside the field, "Use ₮150,000", never filled
  in (no autofill). Until every debt has one there are no dates, and the step says
  which debts need one: a date that leaves one out would be wrong about "everything".
  A payment no bigger than the interest is said: "₮32,000 a month only covers its
  interest. It goes down once another debt's payment moves to it."
- **Kept as Savings answers**, like the rate: no schema change.
- *Rejected:* B, the switch (one way at a time: comparing means clicking back and
  forth); C, the timelines (the most room for what the cards say in three lines).
  Counting progress from the most owed by all debts together (one bar for the step),
  and from the day step 2 began (the app would have to remember a figure).
- **From the reviews** (decided along the lines above):
  - Interest on the two cards is said to the place their difference needs
    (₮2,653,000 and ₮2,600,000, not ₮2,700,000 and ₮2,600,000 beside "saves about
    ₮53,000"), so the cards and the sentence agree.
  - "First paid off: Golomt Visa, November 2027", and when that isn't the debt
    getting the extra, "The extra goes to Khan loan first."
  - A card spent on in the last three months is said in normal ink under the cards,
    with the figure: "₮420,000 went on Golomt Visa in the last three months. These
    dates count none of it." One spent on in the last five weeks isn't counted as
    paid off: a card cleared by each statement isn't a win every month.
  - While the safety net isn't full and there is extra: "Your safety net comes
    first. Until it's full, the extra waits, so these dates come later than shown."
    Warned, not blocked.
  - A payment below its interest says what's owed grows; "it goes down once
    another debt's payment moves to it" only of a debt behind another in the list.
  - A paid-off loan archived afterwards still counts in "1 of 5 debts paid off".
  - The payment from Budget is taken only from a plan due every so many months, its
    amount spread over them; a plan by pay period isn't a month's figure, so that
    one is typed. "Use ₮X" divides by the whole months the debt has had (up to
    three), so a young loan isn't offered a third of its payment.
  - The two settings a card click changes are written together.
  - Leftovers (#306): "Debt to pay off", every step 2 line's own, shows only on
    the line the pointer is on (or where Tab is), and opens the menu from there;
    "Paid in full each month" and "Mortgage or house loan" stay said. A rate or
    payment field left open on a debt that leaves the list (paid off, or marked
    otherwise) is closed, so it doesn't come back with the cursor in it. Interest
    is a year's rate over twelve though banks charge by the day: on ₮5,000,000 at
    4% a month about ₮6,500 a month, within "about"; left so.

### Goals on Savings (owner, 2026-10-27, #101 and #102)

"Other budgets help you make it through the month. This budget helps you make it
through life." Goals with a date (a wedding, a mission, school, a home, a car), each
saying whether it's on track. Of three sketches (A, a Goals section on Savings under
the four steps; B, a third part inside step 4; C, a Goals page of its own with a
timeline), the owner picked **A**.

- **A goal is a once-only "On a date" line on Budget, marked a goal**
  (`ready.goal.<category id>`; no schema change). Budget already splits its amount
  over the months left and spreads a missed part, so Budget and Savings say the same
  figures. A once-only line that isn't marked (a birthday present) stays off Savings.
  Each such line's Edit asks **Show on Savings as a goal? No / Yes**; a bill that
  comes again, and the Safety net, aren't asked.
- **Added on Savings:** Add a goal opens a panel: What is it for? (Wedding, Mission,
  University, Down payment on a home, Car fill the name only; no amount is
  guessed), How much?, By when?, then what Budget will ask, worked out by Budget on
  the line as it would be made: "That's ₮1,250,000 a month until October 31, 2031."
  Add goal and Cancel; Esc and a click away (when nothing was typed) close it; what's
  typed is kept by the screen. It is made in Savings' currency, left out of a month
  of expenses (a wedding would make the safety net look too small; its Edit can put
  it back), and undone with one ⌘Z. A goal in dollars is changed in its Edit.
- **Each goal's card:** its name, "by June 30, 2028", Edit (its Edit on Budget), a
  bar and "₮12,000,000 of ₮30,000,000 · on track", then "₮1,250,000 a month on
  Budget". **Saved** is everything assigned to it up to today: money spent on the
  thing itself (the hall's deposit) is still saved toward it (owner: "This is like
  saving for a birthday or Christmas"); money moved out to another category isn't.
  **Behind** is Budget's "short", so it never reads behind on the 1st before payday:
  "₮1,500,000 behind", "To be ready by March 31, put in ₮2,400,000 a month from now.
  At ₮2,000,000 a month it's ready in April 2027." with **Move the date to April
  2027** (one undo). **Ready** is a green bar and "Ready: ₮5,000,000"; Budget stops
  asking.
- **A date passed short is the person's choice** (owner: "There maybe should be a
  way for the user to choose here. This isn't really something I want to answer for
  them"): "March 31 has passed with ₮6,000,000 still to go." with **Keep ₮2,000,000 a
  month** (the default, so Budget doesn't empty Not assigned into a car while rent
  waits), **Ask for the rest this month** (as a missed bill does,
  `ready.goalLate.<id>` = `all`), and Move the date. A line that isn't a goal asks for
  the rest at once, as before.
- **Goals and the four steps:** a goal can be added at any step, and doesn't change
  whether step 4 is done. While step 2 has debts, under the Goals heading: "You
  still owe ₮9,800,000 on cards and loans. Money saved here now means those take
  longer to pay off."; else while step 1 is the current step, "Your safety net isn't
  full yet. Money put here could go there first." Warned, not blocked.
- **Step 2's extra stays as typed** (owner: "I'll follow your recommendation"). While
  a goal asks money and there is extra: "₮500,000 a month now goes to Wedding. If it
  comes out of the extra, these dates come later."
- *Rejected:* B (hides goals until step 4, though a wedding's date can't wait for
  the steps); C (takes goals off Savings, where "make it through life" belongs);
  every once-only line counted as a goal (a birthday present is noise there);
  "Saved toward it already" in the panel (the sketch had it: Budget counts money
  assigned this month inside this month's part, so the panel's figure and Budget's
  would differ; money already saved is assigned on Budget, as for any line); asking
  for the rest at once after the date, for everyone; lowering step 2's extra by what
  goals ask.
- **From the reviews** (decided along the lines above):
  - Saved is what Budget counts toward it (`PlanLine.toward`): what the category
    held when the plan began, and what was assigned since. A category with a past
    (two years of repairs) made a goal doesn't read Ready on money long spent.
  - A goal's Edit keeps where it began through a new amount or date, as Move the
    date does, so a deposit already paid stays saved toward it; a line that isn't a
    goal starts over, as before.
  - Late is from the month Budget would call a bill overdue (with pays, the last
    payday before the date), so a goal due the 10th isn't late on the 20th while
    Budget still asks the rest that month.
  - A late choice goes with the goal's mark and with Move the date, so "ask for the
    rest" can't come back on its own.
  - A name another category has opens that one's Edit on Budget, where it can be
    made a goal.
  - A goal ready, past its date and spent is left off Savings.
  - Step 2's line says what goals ask a month while kept up with, not a one-off rest.
  - Known: Savings counts by the calendar month; seen by pay, Budget asks the same
    money a pay at a time.
- **Two more answers from the owner** (the budget review's questions, 2026-10-27,
  "Yes" to both):
  - **It's done:** a goal past its date short has a third choice beside Keep and Ask
    for the rest, for a wedding that happened with the family covering the rest
    (`ready.goalLate.<id>` = `done`). Budget asks nothing more and its row says only
    when it was due; the card reads "Done", and "₮800,000 is still in Wedding on
    Budget." while its category holds money. Spent to nothing, it leaves Savings.
  - **The total:** with two or more goals asking money, under the Goals heading,
    "₮2,650,000 this month to your goals", each currency on its own line. Said as
    "this month" because it is this month's asks, catch-ups included.

### Two computers: what is said when the ledger comes from another one (2026-10-09)

Built with step 1 of "More than one computer on one ledger"
([ADR 0005](0005-mobile-companion.md)); the owner has not seen these yet.
**The Undo described below was taken off on 2026-10-10** ("Two computers: combined
without a question, and no Undo on another's changes", at the end of this record).

- **A newer ledger opened by itself** is a popup, since it is a saved change: "Opened
  the ledger saved on Tom’s MacBook Air", under it the folder and when, as Settings
  writes them ("My Drive/BetterBudget · Yesterday 21:40"), and Undo. ⌘Z doesn't
  reach it, as with the phones' entries.
- **Both changed** is a question, "Your ledger was changed on two computers": a line
  for each ledger in real numbers ("In the folder · 21 transactions · 4 accounts",
  with "Saved on The laptop · Today 10:00" under it; "On this computer · 20
  transactions · 4 accounts"), then what it means and what waiting costs, and three
  buttons: Not now, Keep this computer's ledger, Keep the folder's ledger. None is
  the default: either choice sets work aside. Esc and a click away are Not now.
  One verb, **keep**, here and on the Settings button ("Choose which to keep…")
  (budget review: the first wording had "use", "keep" and "go on with").
- **Said where it's fixed:** while it is undecided the "Stored in" line is red,
  "My Drive/BetterBudget · changed on another computer too · this computer’s
  changes aren’t in the folder", with the button beside the folder's other buttons,
  and the gear has its dot.
- This question is the stand-in until the app combines the two; it goes when that is
  built. Offered by the budget review and not built, because combining replaces it:
  listing under each line the entries only that side has.

### Phone screens: Ledger first (owner, 2026-10-08)

"On the phone app, I don't want all the pluses on the categories. I want this UI to be
intuitive. I want it to open ledger first with everything they need to enter a
transaction. They can select and/or type the category from a dropdown." Said after
using option B below, which this replaces where the two differ. What B settled about
payees, bills, overspent words, cents and the Accounts link still holds.

- **Two screens, Ledger and Budget, with the switch along the bottom.** The app opens
  on Ledger. What is being typed stays through a look at Budget. The phone's Back on
  Budget goes to Ledger.
- **Ledger is the entry**: the amount in red with a minus, then Payee, Category, Paid
  from and Date (Today), the pad's own number keys, and Save. **Payee is above
  Category** (owner, 2026-10-08: "I want the payee to be above the Category"; the
  first build had Category first). Anything can be filled in first; Save names the
  first thing missing above it, in the screen's order ("Enter an amount", "Enter a
  payee", "Choose a category", "Choose an account"). **Clear** is at the top right only
  once something is typed or chosen.
- **Nothing is said about what is left until a category is chosen**; then the line
  under the amount reads as before. Its place is kept, so the rows don't move.
- **Category opens a list of every category** with what is left in each, the bills
  apart, in Budget's order. A box at the top narrows it as a name is typed: names that
  begin with the letters, then names that hold them; the first is marked and the
  keyboard's Done takes it. The keyboard stays down until the box is tapped, so the
  whole list can be scrolled.
- **"+ New category" is at the foot of that list** ("In a pinch, if they're out of the
  house, they should be able to create a new category. I know this deviates from what I
  said earlier, but it's what they would need"). With nothing typed it puts the cursor
  in the box; with "Cof" typed it reads "+ New category “Cof”", makes it and goes back
  to the entry with it chosen, asking nothing. A name that is already a category,
  whatever its capitals, is in the list and isn't offered again.
- **A category made on the phone holds nothing**, and says so: "Nothing assigned yet"
  under the amount and under its name on Budget, not "Overspent by", which would blame
  them for a category made a moment ago. What is spent in it shows red on Budget. It is
  in the currency of the account being paid from, and waits for the Mac as entries do:
  "1 of your entries and 1 new category are waiting for your computer". The waiting list
  shows it with Delete, which first says what goes with it: "Delete Coffee and the 1
  entry in it (₮4,500.00)?".
- **Budget has "+ New category" too**, where the new row lands: after the money to
  spend, above Bills. It asks the name; a name already taken is said under the box.
- **A category row on Budget has no +.** Tapping it goes to Ledger with that category
  chosen and whatever was typed kept.
- **Paid from is never filled in for them** (owner, 2026-10-08: "Don't autofill. I
  don't want to set people up for bad data entry in the name of convenience"). The row
  is empty until an account is chosen, and Save says "Choose an account". The first
  build showed the first account, then the chosen category's own account in the
  ledger; the owner was asked which of two guesses to show and wanted neither. It is
  empty again after each Save. Only a ledger with one account it could be shows that
  account: there is nothing to choose. The accounts offered are those in the
  category's currency.
- **After Save the form empties, and a toast says what the entry did to its category**
  (owner, 2026-10-08: "There should be some type of a toast notification showing how
  the transaction impacted the given category"). It reads "Saved · Nomin −₮12,500.00",
  and under it "Groceries · ₮135,500.00 left", or "Eating out · overspent by
  ₮48,400.00" in red, or "Coffee · nothing assigned yet", with Undo.
- **It is a real toast** (owner, same day: "It's not really toast. I would like it if
  it appeared and disappeared like a regular toast notification"). It slides in over
  the top of Ledger, where the emptied form shows nothing, and goes after 6 seconds or
  at the next key or choice, so its Undo can't write over an entry begun since. Two
  builds were sent back: a line above Save that said only what was saved, then a card
  set into the page above Save that stayed until the next key. Not at the foot: there
  it covers Save and the switch to Budget.
- **A payee is always needed** (owner, same day, asked whether Save could go ahead
  without one for a taxi or a market stall: "What? No. There should always be a payee.
  They would write 'Taxi' or 'Market Stall'").
- **The phone says "your computer", not "the Mac"** (owner, same day: "Your computer
  would obviously be better, or 'a computer' considering they may be sharing with a
  partner"): "From your computer today 08:10", "waiting for your computer". "Your" was
  taken because the phone's setup screens already say it.
- **Money in is a +/− button beside the amount** (owner, 2026-10-08: "What if I go to
  walmart and return some things. Wouldn't I want to create a positive entry in my
  phone ledger? I don't think it lets you do that right now"). A small round button to
  the left of the amount turns −₮12,500 in red into +₮12,500 in green, and back. With
  money in, Paid from reads **Paid into**, and the line under the amount goes up:
  "₮148,000.00 left now · ₮160,500.00 after this", or for an overspent category
  "Overspent by ₮18,400.00 · ₮81,600.00 left after this". The toast reads "Saved ·
  Walmart +₮12,500.00" over "Groceries · ₮160,500.00 left". Money in filed in a
  spending category is a refund to it, as on the computer. The next entry is money out
  again, Clear takes money in back, and the waiting list shows it green with its plus.
  Three ways were sketched and the owner took this one over the one recommended.
  Rejected: a two-part switch at the top left, Money out | Money in (recommended, for
  saying it in words); a fifth row, Refund, with an on/off switch (refunds only, and it
  pushes Save further down a small phone).
- **With money in, the Category list offers Income first** (owner, same day, asked
  whether ₮50,000 someone pays them in cash should be recordable, or refunds only:
  "Offer Income too"). It is the app's one Income, with no figure beside it. Nothing is
  said under the amount, since Income holds no budget, and the toast is its one line.
  Money out never offers it, and an entry turned back to money out with Income chosen
  has its Category emptied. Neither the list nor Budget's "+ New category" makes a
  category called Income, in either language. Income's name typed in the list while
  the entry is money out isn't a blank page: under the box it says "To record income,
  tap +/− beside the amount first." Income has no currency of its own: the amount is
  in the currency of the account it is paid into.
- **An account the chosen category can't use is let go** (from the code review of
  money in). Paid from set to a dollar account, then a tugrik category chosen: the row
  is empty again, and stays empty when the category changes later. The first build
  only hid the account, and choosing Income brought it back unasked, which is the
  autofill the owner turned down.

Asked of four reviewers first (layout, flow, words, a first-time reader). Where they
disagreed: the pad stays (the first digit lands with no tap; the layout review wanted
the phone's keyboard), and the category box isn't focused on open. Rejected: a + on
each row; a dialog for the new category's name in the list.

Not built: renaming a category made on the phone, fixing a waiting entry, and all of
what reaches the Mac.

### Phone screens: Budget is home (owner, 2026-10-07; replaced in part on 2026-10-08)

The phone app ([ADR 0005](0005-mobile-companion.md)) records a transaction and shows
what is left in a category. Three ways to arrange that were drawn
(<https://claude.ai/artifact/9Eogm6wChncxhKgRbdmPAc>) and the owner chose **B**, after
first leaning to A.

- **The app opens on "Left in October"**: every spending category with what is left in
  it, and under the heading when the figures came from the Mac ("From your Mac today
  08:10"). An overspent category's amount is red with a minus.
- **Each row has a +.** Tapping the row opens the amount pad with that category already
  chosen: the amount in red with a minus, "₮148,000.00 left now · ₮135,500.00 after
  this" under it, then Payee, Paid from and Date (Today), the pad's own number keys,
  and Save. Cancel is at the top right.
- **No payee is filled in, and none are laid out to pick from** (owner, 2026-10-07,
  after using it: "It should not have any payee, and I don't like the prefilled
  options there, either. Maybe autofill based on history"). The first build chose the
  category's last payee and showed three more as buttons, so amount then Save could
  record the wrong shop. Payee is an empty row; tapping it opens a box on the phone's
  keyboard, and as a name is typed the ledger's own payees that fit are offered under
  it, this category's first.
- **An overspent category is said in words** under the amount: "Overspent by
  ₮18,400.00 · by ₮30,900.00 after this", not a minus beside "left".
- **Money waiting for a bill is listed apart** (owner, 2026-10-07: "Let's make it
  look less confusing"). A category saving for a bill not yet paid (Rent, due on the
  20th) comes after the categories with money to spend, under a small heading,
  **Bills**, with "Due 10.20" under its name and its amount in quieter ink. Its + still
  opens the amount pad, to pay it. With no such category there is no heading. The
  first build listed it among the rest in the same ink, where ₮1,800,000.00 read as
  money to spend.
- **Examples use the names a person would** (same day: "Why would rent be in my
  housing budget?? It would be in my rent budget category"). The question about this
  was asked with the demo ledger's category, Housing; the rent category is Rent.
- **The heading follows the Mac's Budget page**: "Left in October" by months, "Left
  until 10.14" by pay periods.
- **Save with something missing says it above Save** ("Enter an amount", "Enter a
  payee") and saves nothing.
- **Entries the Mac hasn't taken in** are counted in what is left at once. While there
  are any, a line under the list says "3 of your entries are waiting for the Mac";
  it opens the list, where each can be deleted.
- **Accounts** is a link at the top right: each balance, a card or loan as "Owed ₮X".
- **The full amount, cents included, while there is room** (owner: "Show the full
  tugrik amount if there is room"). Where a long name and a large amount don't both
  fit a row, the cents go and the name stays whole.

Rejected: **A**, two tabs with Add first (the amount pad, then Payee, Category, Paid
from and Date as four rows): the category is the slowest thing to choose on a phone
and "can I afford this?" is asked before anything is typed. **C**, a form that starts
with the payee on the phone's own keyboard, its Budget tab sorted into Overspent, Money
left and Nothing left.

**Transfers on the phone are picked in the Category list** (owner, 2026-10-09, of
three sketched; asked with ₮100,000 taken out of an ATM from TDB Checking into Cash
wallet). The list ends with a heading, "Move to an account", and the other accounts
as the computer writes a transfer, "→ Cash wallet", each with its balance ("Owed
₮312,000.00" on a card). Picked, the entry is a transfer: the Payee row and the +/−
button go (nobody was paid, and it is neither out nor in; a payee typed before is
dropped), the amount is plain ink with no sign, the Category row reads "→ Cash
wallet", the account row is **From**, and under the amount "TDB Checking ·
₮2,331,800.00 after this", red if that is below zero. The toast reads "Saved · TDB
Checking → Cash wallet ₮100,000.00" over "Cash wallet · ₮186,000.00 now" (a card:
"Golomt Visa · ₮112,000.00 owed now"), with Undo; the waiting list names it "TDB
Checking → Cash wallet" over "Transfer · 2026.10.07". Offered: accounts in the same
currency as the one paying, never that one, never for money in, and only where there
are two accounts in a currency; between tugrik and dollars it is still done on the
computer. "ATM" or "Transfer" typed in the list's box brings the accounts up, as
does a word that fits no category, so cash taken out isn't made a new category;
an account's name narrows them and the keyboard's Done takes it. Rejected: a third
turn of the +/− button (⇄), and a screen of its own behind a "Transfer" link.

Not built yet: fixing a waiting entry instead of deleting it, other
phones' entries, and the figures coming from the Mac at all: the screens run on
invented figures (`app/lib/phone_preview.dart`) until the Mac writes its snapshot.
"Left in October" names the calendar month though a category can run by a pay period;
that heading has to be settled when real figures arrive.

## Credits

- **Settings ends with a credit line** under the version (owner, 2026-10-05): "The
  Budget page was laid out with help from Cynthia G. Loveland." One line where someone
  already looks to learn about the app. Rejected: a separate About page (a page holding
  one name has nothing else to do) and the macOS About panel's credits file (macOS only,
  outside the l10n files, gone on the phones).

## Consequences

- Desktop and mobile get separate layouts over one data layer
  ([ledger-features.md §J](../ledger-features.md)). These rules are written for desktop;
  mobile must honor 1–7 and 9–16 in its own form.
- ~~A light theme is not planned.~~ The owner wants a light mode (2026-09-29); see
  "Color: being redone" above.
- The 1440×900 window shows about five transactions under the header. Collapsing the
  header on scroll is an open idea, not a decision.
- Golden screenshot tests (`app/test/goldens/`) pin these rules visually. Update them
  only for intentional changes.

### Two computers: combined without a question, and no Undo on another's changes (2026-10-10)

Built as step 2 of "More than one computer on one ledger"
([ADR 0005](0005-mobile-companion.md), "Built, 2026-10-10").

- **What another computer changed arrives as a popup**, worded as the phone's is:
  "4 transactions from Tom’s MacBook Air"; "4 transactions and other changes from …"
  when it also changed something that isn't a new transaction (one changed or
  deleted counts here, so the number is only ever of rows that arrived); "Changes
  from …" when no transaction is new. Its second line is the folder and the time,
  unless there is something to look at. Another computer's erase or restore is said
  as what that person did (0.174.2, #451, from the review of step 5's second part,
  decided along the owner's lines): "The laptop erased everything", "The laptop
  restored the copy from 20 November 2026" (the words of this computer's own
  "Restored the copy from …"), or "… undid Erase everything" / "… undid restoring
  the copy from …", with "This computer’s ledger from before is saved in Backups"
  under an erase or a restore. An erase undone before this computer looked is no
  erase: only what is left is said. Still no Undo. The copy is kept as
  `before-others-erase-…` or `before-others-restore-…`, five of each, apart from the
  everyday `before-restore-…` copies, which turn over within a day. The phone's
  notice says the same title. On the computer that erased, an account or category
  that comes back because a person on another computer added to it says so: "Cash
  wallet is back: The laptop added to it, though it had been deleted here" (not for
  a payday or payment the app scheduled by itself). On the other side, one the erase
  took out that stays, because something was added to it here before the erase
  came: "TDB Checking stays, holding only what was added to it here before this
  came in." Rejected: counting the rows ("412 transactions and other changes
  from …"), which said nothing of what happened.
- **Undo is only for what the person at this computer did or decided** (owner,
  2026-10-10, asked whether Undo on that popup should say first that it takes Tom's
  four transactions out of the ledger on both computers, or give way to Show: "Only
  undo what the user in front of the computer did or decided. Nothing else"). So
  the popup has no Undo. Nor has "Opened the ledger saved on …", which step 1 gave
  one: taking in a newer ledger is also the other computer's doing. In both cases
  this computer's ledger as it was is in Backups (`before-restore-…`), and Restore
  from… is the person's own act. Rejected: Undo with a warning naming what it
  removes on both computers (the recommendation). The phone's popup keeps its Undo
  (owner, 2026-10-08): those are entries the same person typed.
- **A row that looks the same as one already here is said, not settled** (owner,
  2026-10-10: yes). One person typed "Nomin ₮45,000" and the other imported the
  bank file with it: both rows are in, and the popup's second line says "1 looks
  the same as one already here", with **Show**, which opens the account with the
  row that came chosen. Alike means the same account and amount within 6 days (the
  span "Already in this account" uses), against rows made here since the two
  computers last agreed, each matched once. Nothing is merged or deleted for them.
- **More assigned than there is, is said** (owner, 2026-10-10: yes). Each assigns
  one pay to different categories and the two together assign it twice: the popup
  says "₮3,000,000 more is assigned than you have", the Budget page's Assigned too
  much, only when combining made it so or made it worse. With a row alike as well,
  each has its own line.
- The question's sentence "BetterBudget can’t put the two together yet" lost its
  "yet": it now comes up only when the two can't both stand.

### A second computer set up in one step (2026-10-12)

The owner set up a second account as a second computer on 2026-10-10: Restore
from… the folder's `Ledger.betterbudget` brought the ledger over, and nothing said
that "Move my ledger to a folder…" had to follow, so that computer went its own way
("let's put this on a list of things to do"; taken up 2026-10-12).

- **The restore dialog offers it, ticked.** When the file picked is
  `Ledger.betterbudget` in a folder that isn't the app's own, and the ledger here
  is stored on this computer, "Restore this backup?" has a checkbox under its note,
  ticked: **Share the ledger in My Drive/BetterBudget** (owner, 2026-10-12:
  "Definitely"; it first read "Keep this computer on this folder's ledger"), and
  under it "What you
  change here goes to My Drive/BetterBudget, and what is changed on another
  computer comes here." Restore then does both. A default rather than a required
  choice: unticked, it is the restore it always was. A backup under any other name,
  or one opened with another ledger's recovery key, is offered nothing.
- **Rejected: a second question after Restore** ("Keep this computer on this
  folder's ledger?", Yes the main button, as the roadmap first had it). It is one
  more dialog in a row of them, and closing it has no plain meaning: the person
  has already pressed Restore.
- **On a Mac the folder is chosen once more**, in the Mac's own dialog, which opens
  on that folder with the button "Use This Folder". The Mac gives a sandboxed app
  the file that was picked and nothing around it, and the app needs the folder
  (the phones' files are there too). Closed without choosing, or another folder
  chosen, the restore dialog is back and nothing was done.
- **The popup** says "This computer is now on the ledger in My Drive/BetterBudget ·
  what you had is saved", with Undo: this is the person's own act. Undo takes the
  computer off the folder before putting back what it had, so that never reaches
  the ledger the computers share.
- The offer at first launch says where to look, first: "If your ledger is stored in
  a folder, such as Google Drive, open Ledger.betterbudget there."
- **It is called a ledger, not a backup** (budget review): for the folder's file the
  dialog is titled "Bring this ledger here?", says "Last changed" where a backup
  has "Backup from", and "Everything here is replaced by this ledger." The button
  stays Restore. Unticked, the note under the box changes to what that leaves:
  "This computer gets its own copy. What you change here won't reach My
  Drive/BetterBudget." On a Mac the ticked note ends "Your Mac asks for the folder
  next: press Use This Folder." The review's "Share the ledger in My Drive/BetterBudget" for the
  checkbox was put to the owner and taken. Its "Bring your ledger here?" as the
  first offer's title was put too, and the owner asked instead whether a new
  computer should open on three choices (Start fresh, Restore from backup, Open
  ledger): not decided, sketches to come.

### How a new computer starts (2026-10-12)

A computer with no ledger opened on "Enter your recovery key", with "New to
BetterBudget? Set up a ledger" as a small link under it, and someone who typed a key
was then asked "Open your newest backup?". Asked whether that question should be
retitled, the owner asked instead: "Do we always assume they have a backup? This may
need to change. We may just have wizard like they're installing an OS: 1. Start
Fresh 2. Restore from Backup 3. Open Ledger (it shouldn't matter if they're sharing
or not)."

- **Three ways to start, and the one clicked opens in place** (owner, 2026-10-12,
  from three sketches at <https://claude.ai/artifact/Nzasw8pEQATkPRZpBEpSL5>: "I
  like that one best"). "How do you want to start?" over three rows, in the owner's
  order: **Start fresh**, **Restore from backup**, **Open ledger**. Start fresh goes
  to the screen that shows a new recovery key. The other two open where they are,
  with the recovery key and one button, "Choose the backup…" or "Choose the
  folder…". A click on an open row's name closes it; another row opens in its place.
- **Each row says who it is for, without leaning on "ledger"** (owner, 2026-10-12:
  "the word 'Ledger' may be jargon that throws them off. Just ask if they already
  use BetterBudget"): "My household is new to BetterBudget." / "I have a backup
  file, saved with Back up to… in Settings. This computer gets its own copy." /
  "My household already uses BetterBudget on another computer, and the ledger is
  in a folder, such as Google Drive. This computer shares it." A newcomer never
  has to know the word. It is the household, not "I" (budget review): a spouse
  setting up the second laptop has never opened the app, and "I'm new to
  BetterBudget" was true of them. The last two end with what this computer ends
  up with, its own copy or the shared ledger, since that is all that parts them.
- **The key is kept only once it opens what was picked.** The button under the key
  opens the file or folder dialog first; the key is then tried on what was picked,
  and only if it opens is it stored and a ledger made here. A key from another
  ledger, a folder with no ledger, a dialog closed: said under the key field,
  where it is fixed, with nothing stored. (As first built the key was stored
  before the pick, and a wrong one left no way back: both reviews.) Under the
  field: "It was shown when BetterBudget was first set up, and is in
  “BetterBudget recovery key.txt” if it was saved." Esc closes an open row.
- **Pointing at My Drive is enough**: the one folder directly inside it that holds
  a ledger is the one meant.
- **Open ledger is one pick, of the folder.** The ledger there is brought here and
  this computer stays on it: no file to pick, no Share box, no second Mac dialog,
  and no question about what it replaces, since nothing is here. The popup says
  "This computer is now on the ledger in My Drive/BetterBudget", with Undo. A
  folder with no `Ledger.betterbudget` in it is never written to: "There's no
  ledger in My Drive/Photos · if the folder is still arriving on this computer, try
  again in a minute" (now: "There's no ledger in My Drive/Photos · choose the folder
  that holds Ledger.betterbudget. If it is still copying to this computer, try
  again in a minute.").
- **With a key kept and still no ledger, it asks where the ledger is.** The
  restore cancelled at its last question, or one that failed, brings "Where is
  your ledger?": In a backup / In a folder, such as Google Drive / Start empty.
  The same question comes at each later launch while the ledger is still empty
  and unanswered. "Start empty" stays its own word: it goes on with the key
  already typed, where Start fresh makes a new one. It
  replaces "Open your newest backup?", which assumed a backup.
- Rejected: A, the three rows each leading to a screen of its own (the owner liked
  it, then C more); B, "Do you already have a BetterBudget ledger?" then where it
  is (liked, but for its word "ledger"; its plain question went into C's rows).
- A ledger already on the computer that the kept key doesn't open, or with no key
  kept, still gets "Enter your recovery key" as before.

### Payees: its own section (owner, 2026-10-12)

Asked where the list of "Always file" rules should be, with three sketches (on the
account's menu, recommended; a section of Settings; a line in the category's Edit),
the owner took none: "I don't want to hide this. For now, let's put it on its own
Payees row under Savings. I know it's unorthodox, and I may change it later, but I
find myself often needing to manage it, and I think it deserves its own dedicated
section." A thing they manage often gets a place of its own in the sidebar, not a
menu item.

- **Payees is the sidebar's fourth section, under Savings.** Its page fills the
  window and is one table, a line per rule, every open account's together, by name
  (a shop paid from two accounts has its lines together):
  - **Payee starts with**: the beginning the rule goes by, in the capitals it was
    written in (the row it was made from, or as typed here; `PayeeRule.name`, kept
    beside the lower-case beginning that is matched. A rule kept before this takes
    its capitals from a row of that payee). Clicked, it is retyped in place: Enter or
    a click away saves, Esc leaves it, as the account's name does. A bank puts a date
    or a number after a name, so a rule made on "NOMIN 0412" is cut back to "Nomin"
    here. A beginning the account already has isn't saved: the popup says "Nomin is
    already in the list".
  - **Account**, only while the ledger has more than one: with one there is nothing
    for it to tell apart.
  - **Always filed under**: the category, as the chip a row has, and a dropdown of
    the categories in the account's currency. Once the payee is income, the pays
    paid into the account lead the list by their names, as on a row. Picking another
    changes what the next import does and moves no row already in the ledger.
  - **Stop**: the payee is no longer filed by itself. Rows already filed stay.
- **Each of the three is a saved change**: the popup says it ("No longer always
  filed under Groceries", "Always filed under Phone & internet") with the payee on
  its own line, and has Undo; ⌘Z and ⌘⇧Z too.
- **A retyped beginning says what it now fits**, in real numbers: "14 rows in TDB
  Checking start with this", or "No row in TDB Checking starts with this yet". It was
  first "Payee changed", which read as the payee renamed through the ledger (budget
  review, 2026-10-12); nothing in the ledger is renamed. A typo shows as no row and a
  beginning cut too short ("IB-") as a large count: said, not prevented. Where some
  of those rows are still in Not categorized, the popup's button files them, "File
  the 9 still in Not categorized", as making a rule does; its own Undo takes the rows
  back and leaves the beginning as retyped.
- **With no rule** the page says how one is made: "No payee is always filed yet.
  Pick a category on a row in the Ledger, and the popup offers “Always file this
  payee here”."
- **Rules are read and written in one step** (`changePayeeRules`), so two changes
  made a moment apart both count (code review, 2026-10-12). A payee on an archived
  account isn't listed until the account is back.
- *Rejected by the owner:* the three places sketched, each of which put the list
  behind something else. *Not built:* making a rule on this page for a payee that has
  none; the offer from a row's Edit. *Asked again and not understood as worded*
  (2026-10-12): the same offer at the foot of a row's category dropdown; it needs
  asking with a picture of the row, not in words.
- **Owner, 2026-10-12, on seeing the questions about the page:** "What is 'Stop'? I
  don't know what you mean by this", and "You aren't using plain language. I don't
  understand what 'always filed' is." The words "Always filed under", "Stop" and the
  popup's "Always file this payee here" are not plain; they are to be replaced with
  the owner's own way of saying it (2026-10-06: "the app should offer to remember
  that for the future"). *Rejected by the owner:* an offer to move the rows already
  filed under the old category when a payee's category is changed ("No, that would
  be really bad").
- **Owner, 2026-10-12, later:** "Just put delete. Why would you put stop?" The button
  is **Delete**, the popup "Deleted" with the payee on its line. The column is
  **Category**, and the popup's offer is in the owner's own words from 2026-10-06
  ("remember that for the future"): "Remember this for next time", then "Groceries
  remembered for next time · 9 more rows filed". The page is to become a real
  feature ("Like 'contains' this text, etc."): the expert's brief and the owner's
  choice are recorded under "Payees: the real feature" when made.

### Payees: the real feature (owner, 2026-10-12)

"Let's make this a real feature. Fire up an agent who is expert in this area and see
what feature we need to add to make this really nice. Like 'contains' this text,
etc." The expert's brief (ROADMAP "Payees: the real feature") found that "starts
with the payee" misses most rows of a Mongolian bank file: a TDB row with no
counterparty is the bank's own text ("POS 12345678: НОМИН"), and Khan and Golomt
put the shop or person in the middle. Two layouts were drawn
(<https://claude.ai/artifact/7RXhhAREPqtfxLMDrU12ac>); the owner: "B. Looks
great." Then: "We should allow them to apply a payee rule to multiple accounts."

- **A payee is a row of a table now** (`payee_rules`, schema v19), not JSON in a
  setting: its words, where they are looked for, its category or pay, and the
  accounts it holds on (`payee_rule_accounts`). The upgrade carries every rule the
  setting `import.rules.<account>` held over, with an id that is the same on every
  computer that carries the same setting (the first look after both upgrade still
  asks, as any change of version does; from then on the two hold one rule, not
  two), and leaves the setting in place. One whose
  category is gone is left behind.
- **Layout B.** A closed line reads as a sentence: "starts with «Unitel»" or "has
  «Номин» anywhere", the words in ink and the rest quiet, whatever order the
  language puts them in; then its accounts (one by name, "All accounts" with more
  than one, a few by name; the column only with more than one account), its
  category as a row's chip, and **Delete**. A click on the line, or **Add a payee**
  (green, top right; ⌘N on this page), opens its Edit in place (redrawn on
  2026-11-18: "A payee's Edit: the payee's card", below; what follows is how it
  was): the words as the
  heading field; **Where**, two buttons, "At the start of the payee" and "Anywhere
  in the payee or the bank's description"; **Accounts**, a dropdown of checkboxes
  as Paid from is, nothing ticked on a new payee (owner: no autofill; with one
  account there is no row and no choice); **Category**, the row's dropdown with the
  accounts' pays leading by name; the count in real numbers as the words are typed,
  "14 rows have this · 9 still in Not categorized · 2 in another category" (a word
  too short, "QPay", shows itself as a large count: said, not prevented); **How a
  row will read**, one real row that fits, drawn with the chosen category; Cancel
  and Save. Enter saves, Esc closes (a dropdown first), a click on the page away
  from it closes it. Save with something missing says what, in red: "Type a payee,
  or a word in it · Pick an account · Pick a category".
- **Save says what it remembered**, "Groceries remembered for next time", and
  offers "File the 9 still in Not categorized": those rows, and only those, are
  filed under the category (or taken as the pay's paychecks), its own Undo. Rows
  already in a category are never moved (owner: "No, that would be really bad").
- **Delete means the app stops putting that payee there by itself.** The popup:
  "Deleted · new rows of this payee stop going to Groceries by themselves". Rows
  already filed stay. (Until 2026-10-26 an import with no line filed a payee where
  it went last, and a deleted line was kept to block that; since the Payees comb
  only remembered payees are filed, and a deleted line is kept only so another
  computer's copy combines as deleted.)
- **On import**, the longest words win, then the one made later (the latest
  decision), then the id; words anywhere look in the payee and the bank's
  description; "at the start" looks only at the payee. The same words twice on one
  account aren't saved ("«Nomin» is already in the list"). The popup on a ledger
  row still remembers the payee by the start of its name, on that account.
- *Not built, on the list* (ROADMAP): a payee that is money moved to another
  account; "Shown as" (a clean name on import); only money in or out; an amount
  floor; a second spelling on one line; the offer from a row's Edit and at the foot
  of its category dropdown.

**The owner's answers the same day:** (1) TDB's export carries no shop name on a card
row (the payee is the card's number, the memo the terminal's and the bank's words
for a purchase): "Nope. That's why it's so important for users to enter their
transactions rather than relying on TDB." Nothing to build; the app's worth is in
what people enter themselves (the phone, the entry row), and an import is the
check. (2) The popup on a row keeps remembering the whole payee by its start: "By
default, yes, it should remember the whole thing, but they should have the
ability to fine tune if needed"; the Payees page is where it is fine-tuned. (3)
Instead of a line at the foot of a row's category dropdown: "Let's add a check box
on the transaction for associating the payee with the category."

- **A box under the row**, in the new-transaction row and a row's Edit: "Remember
  this category for this payee", level with the lines under the category and
  amount (where "still owed" sits), a Tab stop after the amount since the Payees
  comb (#488): Space ticks it, Enter still saves the row. Shown
  only while there is a payee and a category to remember (a new one too; not a
  transfer, not Not categorized) and the payee isn't already remembered so on that
  account. Unticked to start. Ticked, the category is remembered when the row is
  saved, in the same write and the same undo as the row: the popup reads "Gobi
  added · Clothing remembered for next time", or "Changes saved · Dining out
  remembered for next time", with the offer to file that payee's rows still in Not
  categorized. The popup's own offer after a category is picked stays.
- **By keys, in a payee's Edit** (owner, 2026-11-18, of the Tab order: "Ooh, fix
  that"): Tab goes round the Edit and stays in it: the words, Where, Accounts,
  Category, Cancel, Save, then Delete, and on to the words again; Shift+Tab goes
  back the same way. After a pick in Category by keys, the keys are Category's, so
  Tab goes on to Cancel. Enter on a button presses it; from anywhere else it saves.
- **Latin and Cyrillic spellings stay two lines** (owner, 2026-11-18, of "Nomin"
  and "Номин" each a line of its own, sorted apart: "I don't think this is a
  bug"): the app doesn't join them by itself. But one line may hold several
  spellings the person types (owner, 2026-11-18, of #117's "a second spelling on
  one line": "Yes, there should be multiple ways of spelling the same payee").

- **#117, the expert's other ideas, answered** (owner, 2026-11-18): a payee that
  is money moved to another account, a clean "Shown as" name on import with the
  bank's text kept in the memo, several spellings on one line, and the offer to
  remember from a row's Edit and the foot of its Category list: "do it" to each.
  A payee for money in or out only, or above an amount: "I don't like this idea."
- **The box in a row's Category list** (#117): "Remember this category for this
  payee", the words of the box under a row, at the top of the list under New
  category (not its foot, where a long list hides it until scrolled to, and it is
  ticked before a category is picked). Shown while the row has a payee; unticked
  each time the list opens; the list stays open when it is ticked. A pick with it
  ticked files the row and remembers the payee (and files that payee's rows still
  waiting) in one undo; the popup says "Groceries remembered for next time", not
  "Filed under Groceries" as well. A pay picked so is remembered as that pay's.

### A payee's Edit: the payee's card (owner, 2026-11-18)

Of the Edit that layout B gave (the words as the heading, Where, Category, a
count, one row): "I don't like the way this screen looks. It looks disorganized. I
don't think the average user would find this intuitive. We also need to have the
display name feature where [the bank's words for a shop] can be displayed as [its
name]." The design committee found one cause under the rest: the loudest thing on
the panel was the bank's raw text, so the payee had no name, and the first-time
reader took that box for the name. Three sketches, live
(<https://claude.ai/artifact/BqkEgEuvBQAZMzLje9nnf4>): A, the payee's card, its
name first; B, three questions top to bottom; C, the row itself as the form. The
owner: "Let's go with A". Rejected: B (taller, the right half empty) and C (typing
into a picture of a row is a new habit, and a new payee has no row to draw).

- **The first sketches drew every spelling as "contains"** and asked about it
  under them; the owner: "None of those address the 'Starts with', 'contains' or
  'exact match' question. Are these all 'contains' rules?" The choice stays, on
  each spelling, in those words: **contains** (anywhere in the payee or the memo),
  **starts with** (the payee begins with it), **is exactly** (the payee is it and
  nothing more; new). A new spelling starts as contains: where a bank row has the
  shop's name is the bank's choice. A payee saved before keeps how it was looked
  for.
- **Name**, the heading field, empty until typed ("Give it a name"; no autofill):
  what the ledger shows for the payee. **Required since 2026-11-18** (owner: "I
  want the name field on the payees to be mandatory"): Save with it empty says
  "Type a name" first in the red line, and the field is marked. A payee saved
  before keeps no name until its Edit is saved with a change (owner: "Okay"). One
  remembered from a row's box ("Remember this category for this payee", under the
  row or in its Category list) is named what the row calls it, the person's own
  words, unless it has a name already (owner: "Yes"); so the bank's next "LOVESOL
  PAY 0915" shows as "LoveSol", its words kept in the memo. A closed line whose only
  spelling is its name again shows the name alone ("Unitel", not "Unitel   Unitel"). A row brought in from a bank file that
  fits takes the name as its payee and keeps the bank's words at the front of its
  memo. A row whose payee is the name fits the payee too. With no name, rows keep
  the bank's words, as before.
- **How the bank writes it**, on the left: a line per spelling, each with its
  dropdown, its words, how many rows of the chosen accounts it finds as it is
  typed ("4 rows", "no row yet"), and an x. An empty line is always there after
  the last, for the next. A spelling another payee on one of the accounts already
  goes by is marked, "already in the list, with Dining out", and Save says so and
  keeps the Edit open, as before. Then **Accounts** (with more than one) and
  **Category**: accounts first, since the categories offered follow from them.
- **The next one from the bank**, on the right: one real row "As the bank sends
  it", an arrow, and the same row "As your ledger shows it", with the name, the
  bank's words under it and the category; under them the count, "6 rows so far
  are written this way · 2 still in Not categorized · …". "Next", because Save
  changes no row already in.
- **Rows already in show the name only when asked.** After Save the popup offers
  "Show «Nomin Supermarket» on the 6 rows already in", beside "File the 2 still in
  Not categorized" when both apply (the popup takes a second button for it); its
  own Undo. Asked of the owner with the sketches and not answered; built as
  recommended, the choice that changes nothing of theirs unless they click. The
  same offer is a button in the payee's Edit while there is a row for it, since
  the popup is gone in seconds. It counts the rows an import would have named:
  ones brought in from a bank file (a row typed by hand, here or on the phone,
  says what the person wrote and is left), and this payee's by the test an import
  makes, so not one a longer payee wins (budget review, 2026-11-18).
- **A row that shows a name keeps what the bank wrote**, twice: at the front of
  its memo, for the eye and for search, and apart on the row (`bank_payee`), which
  is what the payee's spellings and a later bank file are compared with. So the
  row is still that payee's when the name is changed or taken away, "starts with"
  and "is exactly" included, and a second file's copy of it is still seen as its
  repeat (code review, 2026-11-18).
- **Remember this category, on a row that shows a name**, changes that payee, with
  every spelling it has, so the next row from the bank follows; a second payee for
  the name alone would have left the bank's rows where they were (both reviews).
- **Delete** is quiet, at the left of Cancel and Save's row. **By keys**: Tab goes
  round the name, each spelling (its dropdown, its words, its x), Accounts,
  Category, Cancel, Save, Delete.
- **The closed line** is the name in ink with the spellings quiet after it
  ("Unitel Mobile   Unitel · Юнител"); with no name, each spelling as a sentence
  ("starts with «Unitel»", "contains «Номин»", "is exactly «Nomin»"). The list is
  in order of what each is called.
- **Kept in the file** (schema v27) as two columns on a payee, its name and its
  spellings, and one on a row, what the bank wrote; every payee already there
  reads as its one spelling, looked for as it was, with no name, and no row
  already there shows one, so nothing is filed or shown differently by the
  upgrade. A computer still on the build before can change a payee's words
  afterwards: its change is taken as the first spelling.
- **A payee that is money moved to another account** (#117, owner, 2026-11-18:
  "do it"; same currency only). Its Category list has, after every category,
  the other open accounts in the payee's currency as the entry row's list
  writes them, "→ Khan Savings"; not an account the payee is on (ticking that
  one as an account lets the pick go), and none when its accounts are in two
  currencies (a bank row has one amount; an exchange asks for both). Nothing
  new to the file: a payee's category is an account already.
  - **On import** a row it fits comes in as a transfer: cleared on this
    account, uncleared on the other, whose own bank file then matches it as it
    matches a typed row. The row names the other account ("To Khan Savings"),
    as every transfer does, so the bank's words go in its memo (and apart, as
    `bank_payee`) whether or not the payee has a name.
  - **The other account's file came in first**: its row of the opposite
    amount, within ten days, still in Not categorized and not reconciled, *is*
    that transfer. The import joins the two (that row's Not categorized side
    moves to this account, cleared, with the bank's key, and this bank's
    words are added to its memo) instead of making a second copy, which
    would have put the money in Khan Savings twice. Only when exactly one
    row fits: with two of one round amount (a relative's ₮500,000 and the
    move to savings) the app doesn't guess, and the transfer is made apart
    (budget review). Undo puts it back in Not categorized. A row there
    already filed in a category is never moved (owner, 2026-10-12: moving
    filed rows "would be really bad"), so then the transfer is made as
    usual.
  - **"File the 3 still in Not categorized" joins the same way** (both
    reviews): both banks' files are often in before the payee is made, each
    side waiting in Not categorized. Filing takes Khan Savings' own row as the
    other side (its bank key and cleared state come over, the second copy
    goes), else makes the transfer. One Undo puts both rows back as they
    were. A reconciled row isn't offered or filed as a transfer: a statement
    holds its accounts, as it does in a row's Edit. Undo leaves a transfer's
    side once that bank's file has matched it.
  - **The popups say it as a transfer**: "Transfers with Khan Savings
    remembered for next time", "3 rows are now transfers with Khan Savings"
    after File the 3 still in Not categorized (its Undo moves them back), and
    "Deleted · transfers with Khan Savings no longer remembered for next time".
  - **The payee's card** draws the next row as the ledger will show it, "To
    Khan Savings" (or From, by its sign) with the bank's words under it.
  - A row typed with that payee in the entry row starts at "→ Khan Savings",
    as a remembered category fills (only remembered payees are filled).
  - The phone doesn't fill a transfer payee in (it fills remembered
    categories only). No "Show «name»" offer for a transfer payee: its rows
    name the account.
  - **What the reviews left, done** (#516, 2026-11-18, at the owner's "Let's
    do what needs to be done"):
    - The accounts are at the top of a payee's Category list, under the pays,
      with a line under them: after every category, a long list hid them.
    - The box under a row, "Remember this category for this payee", is
      offered on a transfer in one currency too ("→ Cash wallet"); the popup
      says "Transfers with Cash wallet remembered for next time".
    - The import's popup says a join: "1 is the other side of a row Khan
      Savings already had".
    - When the other account already has a row of the same money near the
      day filed under a category, the transfer is still made and that row
      stays where the person filed it, but the popup says it with real
      numbers, "Khan Savings already has ₮500,000 on 11.09 under Groceries:
      it may be the same money", and Show opens it (warn, don't block).
    - Two computers, one of which joined a bank row to the other account's
      row while the other made it a transfer of its own: the combine asks
      which ledger to keep, as for any bank row filed two ways; nothing is
      doubled (a test pins it). Rare enough (both computers bringing in
      different files of the same days) to leave so.
- **What the reviews left, done when the owner took up #488 again (2026-12-03,
  "let's do 488")**, on the computer's card and the phone's, from one place
  (`ui/payee_words.dart`):
  - **The ways its rows are written.** Under a spelling whose rows are written
    more than one way, a line lists them: "Its rows are written 3 ways: «Номин
    Даатгал» · «Номин-Эрдэнэ» · «НОМИН ХОС»", the rarest first (the stray
    shop is the one to see), three at most and "and 2 more". So a short word
    that also takes in an insurer or a person shows it before Save, which the
    bare count didn't. A row whose payee lacks the words (a TDB card row's
    "POS 12345678") is listed by its memo, without the person's note after
    " · ". A word with a digit in it (a terminal, a reference, a card number)
    is left out, and one name in two alphabets is one way, so one supermarket's
    26 terminals aren't 26 ways (both reviews). No line for one way: it would
    only repeat the spelling.
  - **What a wider way would find.** "starts with" and "is exactly" look at
    the payee only, so on card rows they find nothing, or only some of a
    shop's rows; when the next wider way finds more, the line says how many:
    "6 more have «НОМИН» further in. Contains would take them." For "is
    exactly" the next is "starts with" ("No row is just «UNI», but 2 start
    with it."), else contains. The choice stays the person's.
  - **What each choice looks at**, under its name in the list: "anywhere in
    the payee or memo", "the payee begins with it", "the payee is this,
    nothing more" ("the payee begins with it, not the memo", since that is why
    card rows miss it; on the phone, under the three buttons, for the one
    picked).
  - **The label is "How it's written"**, not "How the bank writes it", and the
    empty line's hint is "Or how you type it": a row typed "Nomin" fills no
    category unless "Nomin" is one of the ways. The longer hint was cut off.
  - **The same purchase at another amount** (the import's offer) now takes two
    names as one when one payee holds both ways they're written, or when they
    are one name in Latin and Cyrillic ("Nomin", "НОМИН ХОС"), as a
    recurring payment's match already did: only for between half and twice
    the amount, and never when the bank row's payee files it under another
    category than the typed row's ("Nomin" groceries isn't the bank's "НОМИН
    ДААТГАЛ" kept as Insurance; budget review). The typed row's own memo
    isn't looked in. It is still offered, never assumed, and the Payees
    list still doesn't join "Nomin" and "Номин" into one line (owner,
    2026-11-16): this is only the import's offer.

### Two computers: the one row both changed (2026-10-12)

Built as the rest of decision 1 of "More than one computer on one ledger"
([ADR 0005](0005-mobile-companion.md), "Built, 2026-10-12: asking about the one
row"). Owner, 2026-10-12, told the app would still ask which whole ledger to keep
when two computers changed one row's amount two ways: "There is no way around this.
If they both changed the same entry, you'll have to have someone decide which one
to keep if they're different. Let's do it."

- **Three sketches were offered** (one list of every row with two sides each; one
  row at a time; a list with "all of this computer's" and "all of the laptop's"
  at the top). The owner chose none of them as drawn: "It would be very rare that
  there would be multiples like this, but if there did, there should be an option
  to accept from remote machine, accept from local machine or reject altogether
  for each entry. We can have those buttons on every transaction being asked
  about, though, so there aren't a million screens to look at." So: **one window,
  a card for each thing, three buttons on each card**: **Keep this computer's**,
  **Keep The laptop's** (the other computer's own name), **Neither: as it was**.
  Each card says what each computer says and, under both, "As it was: …". One
  **Save my choices**; **Not now** and Esc leave it as it is.
- **What is asked**: a transaction changed two ways (an amount, a date, a payee, a
  memo, the category), a transaction deleted on one and changed on the other (the
  card says Deleted), and what one category is assigned for one budget period
  changed two ways. The owner said yes to the deleted-and-changed kind too ("Also
  deleted vs changed"). A row both made, a pay or plan changed on both, an
  account renamed on both, a setting changed on both, and **a reconciled row**
  still ask which whole ledger to keep: a lock the owner chose stays whatever is
  picked.
- **A default, not a required choice**: each card starts on Keep this computer's,
  which changes nothing on this screen. Save is never greyed.
- **Nothing comes in, and nothing is written to the folder, until it is answered**,
  so that only one computer is ever asked. What doesn't conflict comes in with the
  answer, in one write. Put off, Settings says "changed on another computer too",
  in red, with **Choose…** (the same button the whole-ledger question has).
- The popup after is the one for other computers' changes, with no Undo: this
  computer's ledger as it was is in Backups.
- Sent to the budget-app review and the code review before it was called done;
  see STATUS.
- **The same day, the owner reopened the whole design** ("I don't want them to
  have to make this decision"; "Databases are made for this type of thing") and,
  after four expert reports, chose a change file per computer with the shared
  ledger a derived snapshot (ADR 0005 "Two computers: the way chosen,
  2026-10-12"). This window survives it; it will read as a thing already done
  that the person may change, since both computers settle a crossed change the
  same way first. Rejected with it: patching the one shared file (A) and the
  owner's master-plus-lock proposal as written (C).

### Two computers, step 4: told after, not asked before (2026-10-17)

Step 4 of ADR 0005's change files: both computers settle a change made two ways the
same way at once (a fact first, then the computer that had seen more, then a fixed
order), so the ledgers agree and nothing waits for an answer. Only the person whose
change was replaced is told. Three sketches were offered for how (a popup in the
corner with Show; the popup plus a "Changed on both" tab in the register; the window
opening by itself, saying it's done). The owner chose **A, the popup** (2026-10-17:
"let's go with A").

- **The popup is the one for another computer's changes** (gold, in the corner), with
  a whole sentence per thing replaced: "Nomin on 2026.10.07 was changed on both
  computers. The laptop's ₮21,000 is kept on both; yours was ₮17,000." More than
  one: a count and Show. It **stays until closed or Show is clicked** (the first run
  on two Mac accounts: a popup went away before the owner looked).
- **Show opens the row window as a thing already done**: titled "Changed on both
  computers", "Both computers now show the same, so nothing waits on you. Change any
  you want, and The laptop gets your change too. What was replaced is saved in
  Backups." Each card keeps its three buttons, with the version in the ledger
  marked "in the ledger now" and its button on; **Done** closes it, saving any
  button changed. An answer is an ordinary change the other computer takes in.
  There's no Undo on the popup (another computer's doing); a button changed in the
  window is this person's own act, with undo and redo.
- **Nothing is held back any more**: this computer's changes and the phones'
  entries go to the folder at once. "Not now", the red "changed on another computer
  too" line in Settings and its Choose… go.
- Settled with no card at all (the money rules agreed 2026-10-12): a rename on both
  keeps this computer's name; deleted on one and changed on the other stays, said
  with Show and "Delete it anyway"; one payday confirmed on both is one payday.
- Rejected: B, a register tab that would almost always be empty; C, a window over
  the person's work for something already settled.
- **Built 2026-10-17** (ADR 0005, "Built, 2026-10-17: step 4"). Decided along
  the way: a rename on both can't keep each computer's own name (the two
  ledgers would never agree), so one name is kept on both by the same rule as
  everything else, and the computer whose name was replaced is told: "Groceries
  was renamed on both computers. The laptop’s name, Food, is kept on both; yours
  was Food & drink." A pay, a plan or a setting changed on both, and an account
  deleted here and used there (it stays), are said in the popup only, with no
  card in the window. A row whose reconciled or bank-matched money was kept
  with the other computer's category shows a third box, "In the ledger now",
  since neither computer's version is what the ledger holds; no button is on
  until one is picked. The version in the ledger now is marked "in the ledger
  now" in gold (done and safe). The popup's sentence names what differs, as a
  person would say it: the amount, else the categories, the date, the payee or
  the memo.
- **From the reviews, decided (2026-10-18).**
  - *The popup that says something was replaced is never replaced.* Any other
    popup shows above it; bringing in the other computer's changes and the
    phones' entries goes on while it is up. What it says is kept in the
    encrypted ledger as this computer's own setting (`sync.told`, with the
    ledger's id) until the window is opened or it is closed with ×, so after a
    quit it is back at launch; it goes with a restore, an erase, a ledger taken
    whole from the folder, and when the folder is stopped, and is never shown
    on another ledger. Show reads each thing again from the ledger as it is
    now, the lock with it: a row reconciled or matched to the bank since keeps
    that money whatever is picked.
  - *The window lists everything the popup counts.* A pay, a plan, a setting or
    something that stays is its whole sentence, with no buttons.
  - *The title keeps the payee* when one transaction came: "E-Mart from The
    laptop", "E-Mart and 1 change from The laptop"; the thing settled isn't
    counted among "other changes".
  - *The sentence is about what this computer changed*: "Your cleared tick on
    Nomin ₮17,000 (2026.10.07) was undone; The desk Mac changed it at the same
    time." A row deleted here that stays gives its amount, account and what
    that does to the balance: "You deleted Nomin ₮17,000 (TDB Checking) on
    2026.10.07; The laptop changed it, so it’s back, and TDB Checking is
    ₮17,000 lower than you left it." The account is named when it differs, a
    transfer's amount is said once, a split gives each category's amount, the
    sign is kept when the two go opposite ways, and an empty memo or payee is
    said ("no memo"). A pay gives its amount and day ("The laptop’s ₮2,500,000
    on the 15th is kept on both; yours was ₮2,450,000 on the 10th"); a pay is
    settled column by column. A setting is named where it can be; "stays" names
    the transaction put in it.
  - *When a fact decided, the fact is said*, not the computer: "₮21,000, the
    amount the bank shows, is kept on both; yours was ₮17,000", "…the amount
    reconciled on 2026.10.05…".
  - *Assigned as a person says it*: "Groceries in October", or "for the pay
    period starting …"; an amount moved between two categories while the
    other changed one of them names both in one sentence.
  - *A locked row in the window*: on a row whose amount is reconciled or the
    bank's, the buttons change only the payee, memo and categories, and the
    card says "The amount is the one reconciled on 2026.10.05 and stays." (or
    "…the one the bank shows and stays.").
  - *Three or more computers*: a row changed two ways is asked in the window
    before anything comes in, as before step 4 (Not now, Save my choices, the
    red line in Settings), since the rule is exact for two.

### Two computers: asked before, after all (2026-10-20)

Testing step 4 on the two Mac accounts, the owner met the asking window
instead of the popup: the folder still held change files from three earlier
test installs, so the app counted more than two computers and asked. They
chose it over sketch A ("I actually like how that showed me"; "Yes, let's
reverse it"). This reverses "Two computers, step 4: told after, not asked
before" above.

- **A row changed two ways is asked before anything comes in, with two
  computers as with more**: the window with both versions, the three buttons
  on each card, **Not now** and **Save my choices**, and the red line in
  Settings while it waits. Until then this computer's changes and the phones'
  entries stay out of the folder, as the window says. Answered on one
  computer, the other takes the answer in and is not asked again (seen in the
  real app, and in `two_computers_test.dart`).
- **The window's first sentence goes**: "Three or more computers share this
  ledger, so BetterBudget asks rather than settling it by itself." It opens on
  "Choose which to keep for each.", in Mongolian too, so no new Mongolian.
- **"the other computer" inside a sentence is lowercase**: "Keep the other
  computer’s" (it was "Keep The other computer’s").
- What else step 4 built stays: the change files, what each computer had
  applied, shared ids, the locks on reconciled and bank-matched money, the
  title that names the payee.
- The settling rule, the popup that stays and the window opened as a thing
  already done are removed (0.41.1, #218), with their sentences. The popup's
  setting a 0.41.0 ledger may hold is cleared at launch. A folder file from a
  build before change files with anything changed on both (a row, a setting,
  a payee or account, one deleted on one and used on the other) now gets the
  whole-ledger question: step 4 had settled it, and there is no window to ask
  from a whole file.
- Rejected: sketch A, told after (2026-10-17), now that the owner has seen
  both.

### Two computers: a Restore and an erase reach the others (2026-11-19)

The owner chose step 5's second part as worded: "a Restore and an 'Erase
everything' each reach the other computers as ordinary changes" (ADR 0005,
"step 5, second part"). Warn, don't block: each dialog says so before the
click, in a line of its own, only while the ledger is shared in a folder.

- **Restore this backup?** under its note, in ink: "The other computers and
  phones that share My Drive/BetterBudget get this backup too. What they
  changed since it was made, and this computer has already brought in, goes
  back to how the backup has it." Only for a backup of
  this ledger; another ledger's file is still put in whole, and the other
  computers are asked about it.
- **Erase everything and start over?** under "You start with no accounts and
  no money in the app.", in ink and bold: "The other computers and phones that
  share My Drive/BetterBudget are erased too. What they changed and haven’t
  sent yet comes in afterwards."
- The popups on the other computers are the ordinary ones for another
  computer's changes, with no Undo (only what the person at that computer did
  or decided); what was there is in Backups. The Undo on the computer that
  restored or erased is that person's own: it takes back only the rows the
  restore or erase changed, on every computer, and leaves what another
  computer or phone added since.
- This replaces "putting a copy back takes back nothing another computer
  did": the copy Backups keeps before another computer's changes come in, put
  back, takes those changes out everywhere, as the dialog says.

## Where a row came from: a Source column (2026-10-13)

Owner, watching the first run on two Mac accounts, after the popup went away before
they looked: "Let's add a small transaction that shows the original source of the
transaction", chosen as A, "Each new transaction records which computer made it, and
whether it was typed, imported from a bank file, or came from the phone", "this is
optional. We should be able to turn off this column", and "we should also be able to
list a given phone as a source".

- **A column between Category and Amount**, headed Source, one line per row: "Entered
  locally", "Entered on Mac mini", "Imported on …", "From Pixel", "Scheduled", "Opening balance",
  "Reconcile adjustment". On, and Settings → Register → "Show where each transaction
  came from" turns it off (the owner asked for a column they could turn off, and
  first saw none because it had been built off). The entry row keeps the column's
  place empty so the others line up. A row whose payee already says it (Opening
  balance, Reconcile adjustment) says nothing in it. At the smallest window (1360 ×
  760) it takes about 144 px from the payee, which then shortens; if that bites,
  the answer is to hide the column on a narrow window, not to shrink it further.
  It bit (the Ledger's comb, 2026-10-23: "Номин супер…", "To Khan Savi…", a
  scheduled row's "Zaisan … · next o…"): under 1440 wide the column is left
  out, whatever the setting.
- **A phone is named in the same panel**, one box per phone that has sent a row.
- Rows from before this say nothing in the column; it isn't guessed.
- Rejected: an Edit-only line (the owner asked for a column), a mark on the row.
- Wording and the Mongolian are a draft ([mongolian-review.csv](../mongolian-review.csv)).
- **Words, settled the same day:** a row made on the computer reading it says
  "Entered locally" (first "Typed here", which the owner found confusing: "Why not
  Entered locally or something"; "typed" became "Entered" throughout); and a name is kept against the id, so
  renaming a computer or a phone in Settings shows on every row ("We should have a
  rename. The name should be associated with a primary key").
- **The same Mac reads "Entered locally" under both of its accounts** (owner,
  2026-10-13: "since it's the same computer, it's local on both accounts").


## One receipt over several categories: the split card (2026-10-17)

Owner, 2026-10-12: "I go to Walmart and buy clothing and groceries under one receipt.
I'll need to be able to handle that." Shown three sketches on 2026-10-17 (one
Nomin receipt of ₮135,500: ₮98,000 groceries, ₮37,500 clothing), they chose **C, a
card for the receipt**, and that **Add waits** while some of the total has no category.

- **"Split over categories…" sits under Category's list**, below a line, so it isn't
  scrolled past in a long list of categories. Picking it opens a card under the row:
  "Nomin, ₮135,500.00" at the top, with what's left to place on the right
  ("₮37,500.00 left", "₮2,000.00 too much", nothing when it adds up), a Category and
  an Amount on each line, ✕ to take a line off (while there's more than one), "+
  Another category", Cancel and Done. The first line takes the category Category
  named, if it named one; amounts are never filled in for them.
- **Done** closes the card and Category reads "2 categories"; a click on it opens the
  card again. Empty lines go. One line left that takes the whole amount makes the row
  an ordinary one in that category. With Amount empty, Done puts the lines' sum in it.
  **Cancel** or Esc puts the lines back as they were when the card opened.
- **Add waits** until the lines add up: the popup says "Place the last ₮37,500.00"
  and the card opens on the line to fix. Rejected: saving the rest as Not
  categorized.
- Enter in a line's amount goes on to the next line still missing its category or
  amount, then opens a new line while some is left, otherwise it is Done. Line
  amounts take the calculator, as Amount does. A line the other way from the row (a
  return on the same receipt) is typed with a minus, and the register shows it with
  its sign ("Clothing +₮5,000" on money out).
- The option is offered whatever Category says, and the first line starts from the
  category named there. Category reads the count of lines while the card is open,
  then the categories they name.
- A split whose lines are all Income is money in, as a row filed under Income is.
- **Editing a split**: double-click its category and the card opens on its lines.
  A reconciled split keeps its date and total, and its lines can still move between
  categories (only the bank's side is on a statement); undo moves them back.
- A split saved with its lines and total untouched (a new memo) leaves its entries
  alone, so a deleted category on one of its lines doesn't stop the save.
- Lines take existing categories in the row's currency (a tugrik and a dollar
  Groceries can both exist; the database refuses the wrong one); a name no category
  has is offered as "+ New category “Toys”" on its line too (see below). Two lines for one category are
  saved as one. Not categorized isn't offered on a line: a split never shows in the
  Not categorized tab, so money put there would be forgotten.
- **A split names each category once** (owner, 2026-10-17, trying it: "It lets me
  choose the same category twice in the same split. Can't think of a time that
  would be useful"). A line's list leaves out the categories other lines have; one
  typed anyway gets "“Groceries” is already on another line" on Add. A split saved
  before with a category twice (after a merge) opens with those lines as one.
- A split brought down to one category in its card is saved as an ordinary row in
  that category, reconciled or not.
- **From the reviews, decided** (2026-10-17, issue #197):
  - A line's category list offers "+ New category “Toys”", as the row's own list
    does, in the row's currency; picked, the category is made when the row is
    added, and the undo of the add takes it away with the row. Only picked: a name
    typed and left gets "There's no category “Toys”" on Add, so a typo doesn't
    quietly become a category.
  - A split is found as the bill already in when an ordinary row with the same
    payee, dates and total would be. A plan's bill confirmed as a split stays that
    bill while one of its lines is in the bill's category; once none is, it no
    longer counts as that bill (the next bill and "already in" see it so; the tie
    stays on the row, so a line moved back makes it the bill again). A split with a
    line in the bill's category is tied to the plan when "Already in" picks it.
  - Merging a category into another where one receipt has lines in both makes them
    one line, the amounts added; the merge's undo puts the two lines back as they
    were. Two that cancel out (a return of what was bought) leave no line when the
    receipt has another.
  - Search finds a split by any of its lines' categories.
  - The row's second line shows the breakdown, then the memo ("Groceries ₮98,000 ·
    Clothing ₮37,500 · birthday"), cut at the end as before; each share as money
    shows elsewhere, unrounded ($45.99 stays $45.99).
  - With Amount empty and lines typed, the card says "The total is money out." (or
    in) under its heading, with "Change to money in" beside it: money out is the
    default, not a question. Done or Add puts the total in Amount that way.
  - An even exchange on one receipt (a ₮37,500 shirt returned for ₮37,500 of
    groceries) is a split of 0 when its lines go both ways; the card says "The
    lines even out, so the account's balance doesn't change." It is stored as any
    split, the account's side at 0 (no schema change). Lines one way can't come to
    0.
- Rejected: A, lines straight under the row; B, a total that adds itself up and
  is never checked against the receipt.
- Not yet on the phone.
- **On the phone** (owner, 2026-10-17: "It needs to be able to split"), chosen from
  two sketches as **A, a split page**: "Split over categories…" sits at the foot of
  the phone's Category list beside "+ New category"; it opens a page with the total
  and what's left, a line for each category (the one already chosen first), "+ Another
  category", and the amount pad, which types into the chosen line; tapping a chosen
  line again changes its category. Done goes back to the entry screen, where Category
  reads "2 categories" and each share shows under the amount. Save waits until the
  lines add up, and each category is on one line, as on the computer. The toast says
  what's left in each category, a line each. Rejected: B, the lines inside the entry
  screen, which crowded it and shrank the pad. How it travels: ADR 0005.
  From the reviews (decided along those lines): the split page offers only categories
  in the receipt's currency; it says "₮37,500 to place", not "left", which on the
  phone is what a budget has; Save that finds the lines don't add up, or a line whose
  category has gone, opens the split page; a category tapped on Budget while a split is
  being typed joins its lines instead of replacing them; deleting a category made on
  the phone says the whole amount of a split that uses it, since the split goes whole;
  and a waiting split shows its shares, or says "A category in it was deleted on your
  computer. Delete this and enter it again." A line the other way from the receipt (a
  return) is marked **Returned** on the split page (ADR 0005, "From the reviews of the
  phone split").

## The phone's categories: a dropdown on the entry screen (2026-10-17)

Owner, after splits came to the phone: "I don't like how you have to switch to the
budgets page to pick stuff. Let's have users just choose from a dropdown on the same
screen with Split (and a split icon next to it) at the top." The Category list was a
page of its own in front of the entry screen, with every category as a card and what's
left in it: it read as the Budget page.

- **The Category row opens a dropdown under it**, as wide as the row: **Split** with
  the split icon first, then Income (money in only), each category with what's left
  in it, those waiting for a bill under Bills, the accounts money can be moved to under
  "Move to an account", and "+ New category" last, which asks for the name in a box.
  A split's Category row opens its split page, as before.
- **On the split page**, "+ Another category" and a chosen line open the same dropdown
  (no Split in it; only the receipt's currency; no category another line has).
- Gone with the page: the box that narrowed the list as a name was typed, "ATM" or an
  account's name finding the accounts, and Income found by its Mongolian name. The
  dropdown lists everything; a long one scrolls.
- **On the computer too** (owner, 2026-10-17, after trying the phone: "On the computer,
  I want it similar. The split icon next to 'Split' at the top of the category
  dropdown"): the entry row's Category list opens with **Split** and its icon at the
  top, over a line, then the categories. It was "Split over categories…" at the foot.
  Typing still narrows the list and Split stays at its top; the keys start on the first
  category, so "Gro" and Enter picks Groceries, and Up from it reaches Split.

## No overflow stripe: amounts shrink, names end in "…" (2026-10-20)

Owner, 2026-10-14: "that yellow and black overflow appears in both the phone app and the
computer app. We need to constrain things so the user doesn't see that." It showed in an
account's header, where a working balance of more than a hundred million tugrik, with
cents, ran past its box (issue #127).

- **An amount or a date is drawn smaller until it fits** (`Shrink` in `theme.dart`),
  never cut, never wrapped onto a second line: a cut amount reads as a different
  number. Every `Money` does this by itself; where it fits it is drawn exactly as
  before. So do the header's Working line, the forecast's "Lowest … on …" and its bills
  line, Budget's three sums and Net worth in the sidebar.
- **A name ends in "…"**: an account, category or payee in a row, a button or a list.
  The words the app writes wrap.
- **A sentence with an amount in it wraps**, so the amount is whole (from the
  reviews): the phone's "… left after this" and a split's shares over the pad, the
  forecast's "runs out on … · … short", the reconcile hint. One exception: a row's
  memo line in the register, which holds a split's shares, stays one line and ends in
  "…"; the row opens to every share whole. (Replaced on 2026-11-02: it wraps; see "A row's memo is whole".)
- **Two names that start the same may read the same once cut**, and that stays (owner,
  2026-10-20, on the review's offer of a hover or a cut in the middle: "Life is
  rough. This isn't an issue, this is just the nature of space on the screen").
- **New account's Type buttons** fit in one row in Mongolian: the card is 600 wide (was
  560), and a font that draws them wider puts the third on a line of its own.
- `test/overflow_test.dart` lays out every page, panel and phone screen with balances
  past a billion tugrik, with cents, and names some fifty letters longer, in English
  and Mongolian, at the smallest window and a large one (the phone at 390 and 320
  wide). It fails on any overflow, on text cut off without "…", on an amount that
  wraps, on an amount cut with "…", and on one drawn below 60% of its size.

## New category: one window with everything (2026-10-22)

Owner, 2026-10-22 (#237): "when they select add category, I want to have a pop up
window with all the options, and an option to add another." Add category (and ⌘N on
Budget) opens a **New category** window holding the category's Edit form as it is:
name, currency (with accounts in two), "Is there a due date?" and its answers, Paid
from, and the row as it will read. Nothing new to learn: the same questions and words
as Edit. Buttons: **Cancel**, **Add another** (⌘↩, Ctrl+Enter), **Add** (Enter). This
replaces the name-only box whose Edit opened under the new row (2026-10-05): everything
is set before it's made, so nothing opens after Add.

- Sketched three ways (design committee): **A, Edit's form in a window (chosen)**;
  B, the form on the left and the row on the right (rejected: a second layout, wider);
  C, a list of several new categories added with one button (rejected: one category,
  the usual case, gets harder, and Cancel throws away all of them).
- **Add another** adds this one and empties the form, cursor in the name. Only the
  currency stays: a Yes kept from Rent would make Food a bill unseen. "Added: Mobicom ·
  Taxi" under the title is the sign they went in.
- Each Add is its own undo, the category with its accounts and plan together.
- A name already in use says so as it's typed: a category ("Groceries is already a
  category. Add opens it.": Add closes the window and opens its Edit), an archived one
  ("… is archived. Add brings it back.", with what the window set), or a bank account
  ("An account is already called TDB Checking. Give the category another name.": one
  list of names holds both, so this one stops Add). No name: "Enter a name".
- Esc, Cancel or a click outside close it; what was added stays.
- A bill's Set aside each month shows the amount alone, here and in Edit (owner:
  "Remove 'worked out from the date'").
- **The entry row's "+ New category"** (in Category and on a split's line) opens the
  same window (owner, 2026-10-22). It's always in the list: **New category**, with a
  plus, at the top beside Split, opens it with no name; a name typed that isn't a
  category yet shows "+ New category “Toys”" in its place (owner, on the first build:
  "I don't see a 'new category' option in the category dropdown"; it was there only
  after typing). Either opens it with the name typed, in the row's currency (no
  choice of another: the row couldn't take it), and no Add another: a row takes one
  category. Add makes the category, its own undo, and puts it in the row, cursor in
  the amount; the row's ⌘Z is a second one. A name that's already a category says
  "Groceries is already a category. Add puts it in this row." Cancel leaves the name
  typed: saving the row then makes it bare, as before. A new name typed and saved
  with Enter, without picking "+ New category", still makes it bare with the row, in
  one undo, so typing a row isn't stopped by a window it didn't ask for.
- **The phone's "+ New category"** (on Budget and in an entry's Category list) opens
  the same questions on one page (owner, 2026-10-22, the pick of three sketches): **A,
  one scrolling page (chosen)**, Cancel at the top, Add another and Add at the bottom;
  B, a box over the screen (rejected: cramped, the keyboard covers half); C, one
  question per screen with Next (rejected: more taps, unlike the computer). Same order
  and words as the computer's window: name, currency (from Budget, with accounts in
  two), "Is there a due date?", then what that needs, Paid from, Set aside, and the row
  as it will read on the computer's Budget page. A choice opens a list from the bottom;
  Custom… opens its own page. From an entry it's in the entry's currency with no Add
  another, and a name that's already a category says "… Add puts it in this row."; on
  Budget that name stops Add, as an account's name does. The category waits with the
  phone's entries and comes in on the computer with its plan and Paid from, its bill
  scheduled; the take's undo takes the bill too. A pay or account gone on the computer
  meanwhile is left out (a plan on a gone pay: the category comes in bare). A name the
  computer already has (made there meanwhile, or archived where the phone can't see
  it) takes the phone's bill when it has no plan, and an archived one comes back; one
  with a plan keeps the computer's, and its own Paid from either way (budget review).
  A due date can be a day gone by, as on the computer ("A date stays where it's
  typed", below). A
  computer on an older version takes the category in bare.
- **A phone's category still waiting can be changed** (#243, budget review): tapped on
  the phone's Waiting list, it opens on the same page filled in, titled "Edit
  Mobicom", with **Save** in place of Add and no Add another. Its entries stay in it,
  under the same id. Its currency is offered only while no entry is filed in it (an
  entry's money is in its account's currency). The keyboard doesn't come up: it opens
  on what it says. Its row on the Waiting list says what it will take to the
  computer, "new category · ₮45,000 due 10.15", so a fix shows without opening it
  again. If the computer took it in while the page was open, Save says so ("…
  Change it on the computer's Budget page.") and keeps nothing. Delete on the same
  line is unchanged.
- **Changed on the phone after the computer took it in** (code and budget reviews):
  the phone hears that the computer has it only when the computer's ledger reaches
  the folder, so a Save can come in between. The computer remembers each phone
  category as it read it; one that's changed later isn't applied (the computer may
  have assigned money to it since, and what this computer has stays this person's
  to change) but said once in the popup: "Mobicom was changed on the phone after it
  came in, to ₮45,000 due 10.15; this computer's stays as it was", with **Edit
  Mobicom**. The phone's file is now written again whenever anything in it changes,
  not only when an id does: before, a waiting entry fixed on the phone (its amount,
  payee or date) never reached the folder either.
- **The computer's popup says what a phone's category brought** (#244, budget
  review): under "1 new category from your phone", first what needs doing, with the
  phone's figures: "Mobicom came in without its ₮45,000 bill: the payday it was set
  on was deleted on this computer", or "Mobicom was here already, so the phone's
  ₮45,000 bill for it wasn't used" (it had its own plan, or another currency), and
  the late change above; then each bill that came: "Mobicom · ₮45,000 due 10.15" (the
  next due date), "…, already passed" for a once-only bill whose day went by before
  the computer took it in, or "Mobicom · ₮45,000 paid" when an entry taken in with it
  paid it. "amount" in place of "bill" for one with no due date. Two lines at most;
  past two, the first and "2 more: see the Budget page". **Edit Mobicom** stays the
  popup's button when one category is concerned, a left-out one included. When
  nothing came in but such a line, that line alone is the popup, with no Undo
  (nothing changed to undo). A category archived on the computer comes back only
  when the phone's bill does.


## Move money between categories (2026-10-23)

Rule 26 said "money can be moved in from another category any time"; until now that
meant typing two Assigned amounts (#99). The owner picked **A of three** from sketches
("I like both A's", both directions of it):

- **Click a category's Left.** A box opens under it (above it when the window has
  more room there) with **From**, **To** and **Amount**, Cancel and **Move** (Enter);
  Esc or a click away closes it. One side is the category clicked, as plain text; the
  other is a list, empty until chosen ("Choose a category"), each choice with what it
  has: "₮18,500 left", or "₮32,000 overspent" in coral.
- **With money in it, the money goes out** (From is this category). **At zero or
  below, money comes in** (To is this category), and Amount starts at what it's short:
  the one figure the screen already shows, not a guess.
- **Not assigned** is first in the list, apart: in To always, in From only while it
  holds money, with its amount alone (no "left"). Then every other category in the
  same currency (rule 28); a category in another currency isn't offered, and nothing
  says so. With nothing to trade with, Left is plain, not a button.
- **More than it has still moves** (warn, don't block), said in plain ink with the
  real numbers: "Groceries has ₮18,500 left. After this, it will be ₮13,500
  overspent." From Not assigned: "Only ₮420,000 is not assigned. After this, you will
  have assigned ₮30,000 too much."
- A move lowers one Assigned and raises the other in the period on screen, one undo
  and redo; nothing new is stored, so no schema change. Unlike typing an amount it
  has a toast, since it changes two lines: "Moved ₮32,000 from Groceries to Dining
  out", "Assigned ₮32,000 more to Dining out", "Moved ₮32,000 from Groceries back to
  not assigned". A plan's "assign ₮X" offer comes back on the line money left, as it
  would after typing a lower amount, for the rest of the period (owner, asked
  2026-10-23: "Yes").
- Words by the UX writer: "Cover" (other apps' word) and "Transfer" (in the ledger,
  money between accounts) were left out.
- Rejected: **B**, drag a Left onto another category (quick, but nothing on the page
  says it can be done); **C**, a "Move money…" button on the top line opening a window
  (easy to find, but both sides must be picked, even from the line that's short).
- **Bills and the safety net stand apart in the list** (budget review): categories
  waiting for a bill under **Bills**, the safety net under **Saved**, as on the phone
  and the Budget page, so neither reads as money to spend.
- **A category budgeted by a pay, seen by month, takes the whole move in one of its
  own pay periods**: the one today is in, or the last one in the month (both reviews).
  Spread over every pay in the month, part landed on a pay already over and Left moved
  by less than the toast said.
- **Found by pointing at a row** (owner, 2026-10-23: "Looks good, but it's a hidden
  feature. How would people know that's how they do it?"). With the pointer anywhere
  on a row, its Left is outlined with **Move money** beside the amount ("it should
  say 'Move money'", not "Move"); at rest the page is as before. The Left column is
  wider for it, and a plan's note under a name wraps instead of being cut. The design
  committee's sketches: **2, the row pointed at (chosen)**; 1, "Move money in" under
  every amount that's short (rejected: the same words seven times on a bad month); 3,
  short amounts outlined at all times and "Assigned too much" opening the box
  (rejected: a column of red boxes). The first-time reader would have clicked
  Assigned or the ⋯ first: "Left" reads as a result, not a thing to change.
- **Money coming in lists the categories with most to give first** (first-time
  reader: Groceries was under three lines at ₮0).
- **Either way from any row** (owner, 2026-10-23: "I think they should be able to
  move money in or out regardless"). The box still opens out when there's money and
  in when it's short, and **Swap** beside the fixed side turns it around (the
  ledger's word for turning a transfer around); a choice that can't be on its new
  side (Not assigned with nothing in it, as From) is let go.
- The computer only: the phone records and checks (ADR 0005).

## Uninstall leaves nothing behind (2026-10-23)

The Store app first kept its ledger in the zip download's folder, so an uninstall
wouldn't take it. The owner: "I call it garbage." What an app leaves behind on
uninstall is garbage; the person keeps their recovery key, and uninstall removes the
saved one from the machine. The Store app now keeps everything in its package's
folder, which Windows deletes with it (ADR 0001 "Where the ledger lives on Windows").

## The Ledger's fine-tooth comb: three answers (2026-10-23)

From the comb of the Ledger (#162), three things a household meets that the
app didn't handle, put to the owner.

- **A typed row the bank shows for another amount.** Typed Номин ₮86,400, the
  bank's file has ₮84,600 a day later: the import offers "Same purchase: take
  the bank's ₮84,600" when a typed row and a new bank row are close in date
  and payee. The owner: "Yes, but be careful doing too much. The very fact
  that the one I entered hasn't cleared usually keeps this from causing a
  problem." So it is an offer in the import window, one pair at a time, and
  nothing is changed without the click.
- **Rows typed after a starting balance, dated before it.** "₮1,250,000 in
  TDB today", then last week's receipts counts them twice. A typed row dated
  on or before the account's starting balance offers to move the starting
  balance before it, as import already does. Owner: "Okay, yes".
- **Changing the amount of a row an older reconcile locked.** Payee, category
  and memo already change on any reconciled row; the row says so instead of
  only "date and amount locked". For the amount, the owner chose B ("B makes
  more sense to me"): the locked amount has a **Change…** button, and before
  saving the row says which reconciles saving takes back ("Saving takes back
  3 reconciles: 09.30, 10.31 and 11.30, and you reconcile each statement
  again"). The take-back and the edit are one action, with undo; Esc or
  Cancel before saving changes nothing. Rejected: taking the difference off
  that statement's reconcile adjustment (the budget expert's choice, which
  keeps later statements reconciled), and a correction row dated today (the
  bank never shows it, so the next reconcile is off by it).

Settled while building them (reviews, 2026-10-24):

- **Same purchase** is offered only for a typed row of one category (never a
  transfer or an exchange, whose other side is another account's, maybe
  reconciled), still uncleared; the same name first, then the nearest
  amount, then the nearest day; by amount alone only within three days, so
  two coffees a week apart aren't offered as one. The typed row it offers
  isn't also listed among the rows the file didn't have.
- **The opening balance**: the day it was true for is kept with the
  balance's own row (`opening.asOf.<account>` = row and day), so a balance
  moved or entered again by hand is judged by its own date. On a card the
  popup says "₮640,200 owed", as the card's page does. The offer lives in
  the popup only: a missed one leaves the account off from the bank by that
  row, which the owner kept as a known issue (2026-10-24, #259).
- **Change the amount…**, not "Change…": the button sits under the amount.
  Its line is an instruction: "Saving takes back the reconcile of 09.10.
  Then reconcile that statement again." Plain rows only for now (#262).

Settled in the comb's follow-ups (2026-10-24):

- **Both sides of a transfer.** A transfer dated on or before the other
  account's opening balance is offered too: one button, "Take it out of both
  opening balances" when both hold it, each account named in the popup, one
  undo (#261).
- **A row changed to a transfer** later, a bank file's or a typed one, gets the
  same offer for the account it now goes to ("Okay", 2026-12-26, #890): cash
  taken out before the cash was counted was in Cash twice. Its own account was
  asked about when the row came in, and so was a bank row there that it joined,
  so neither is asked again.
- **Putting it back.** The rows taken out of an opening balance are kept
  with it, each with the amount taken out (`opening.taken.<account>`, by the
  balance's row; an import's rows too), so a popup missed on the way doesn't
  leave it off. Deleting one offers "Opening balance back to ₮1,000,000"; a
  new amount offers "Make the opening balance ₮1,080,000": the figure it
  comes to, since "take out ₮80,000" reads the wrong way round on spending.
  A row moved to another account counts as gone. When the remember offer
  has the popup's button, the popup still says the row was taken out. A
  row whose offer was turned down is never offered back (#260). An import's
  Same purchase on such a row moves the balance with it, said in its popup.
- **Change the amount… on a split and a transfer.** A split's new total
  opens its lines, which must add up to it as when typing; a transfer
  changes on both sides. Not offered for a transfer reconciled in both
  accounts: one Change… can't take back two accounts' statements (#262).
- **Tab.** The register's tabs, a chosen row's buttons and the sidebar's
  accounts and sections are reached with Tab and pressed with Enter or
  Space, drawn as under the pointer while they have focus. Rows are not
  Tab stops: ↑ ↓ choose them. The sidebar is one group, then the page.
- **The popup and the wheel.** The mouse wheel over the popup scrolls the
  list under it.
- **Cents on a lit row.** On a row under the pointer or chosen, the cents
  are a step darker (`ink2`), so they read at 4.5:1 on its tint in every
  scheme; `schemes_test.dart` checks the stripe, hover and chosen tints.
- **The forecast's bill list** writes money out with its minus, as the
  register does.
- **Reconcile's adjustment** says which way, as the bank shows it: "Add
  ₮1,000 to the balance and lock", "Take ₮30,000 off the balance and lock";
  on a card, in the panel's own words, "Add ₮30,000 to what you owe and
  lock" (a Mongolian card app's үлдэгдэл is the credit left).
- **Remembering a payee for another category** says what it was, before
  the count, since the rows filed were in Not categorized: "Dining out
  remembered for next time · it was Groceries before · 2 more rows filed".
- **Confirming a bill** looks for a row already in among every account's
  rows, not only those a filter shows. A second fast click on Delete does
  nothing (a guard on the screen; the database still deletes a row deleted
  already, which another computer's change can need). An open row scrolled
  far out of sight keeps what was typed (it already did; now tested).
- Left as they are: a bank row with no word in common with its bill's
  payee, not categorized and for another amount, isn't taken as the bill;
  once it is given the bill's category, it pays it (owner, 2026-10-21). The
  "file N more rows" offer counts the payee's rows in Not categorized from
  every period, as the Payees page does.
- **A transfer on All accounts keeps its minus.** Asked whether "To Khan
  Savings −₮500,000" read as spending there (#264), the owner: "It is
  'minus-ing' from one account to another. The minus is fine." Rejected:
  showing it unsigned in quieter ink with both accounts named.

## The Budget page's fine-tooth comb: three answers (2026-10-24)

From the comb of the Budget page (#163), three ways money was counted or
shown that the owner decided.

- **Overspent categories don't add to Not assigned.** Each overspent
  category's minus was added back into Not assigned, so it could show more
  than there is (₮16,390,691 with ₮16,095,600 really free) and Assigned too
  much never came. The owner chose A ("yes, it should always have been this
  way"): In categories counts what categories with money hold, a red line
  under it says "Overspent ₮295,090.50" (money already gone from the bank,
  so not taken off again), and Not assigned is Cash & bank less In
  categories. A category still carries its own minus into the next period
  (rule 26); assigning to cover it moves nothing out of Not assigned, since
  that money was spent from it already. Rejected: keeping the figures and showing Assigned too much only when
  the categories hold more than Cash & bank.
- **A bill is asked for out of the pay before it.** Rent due 11.01 was asked
  for only in November, after the 10.25 paycheck that has to pay it. The
  owner chose A: a bill due before the next payday is asked for in the pay
  period before it. Rejected: leaving the timing and naming the coming bills
  in Assign what's planned.
- **A new budget's first rows say why they don't add up.** Before the first
  amount, a row reads Assigned ₮0 · Spent ₮276,650.50 · Left ₮0 (rule 26).
  The owner chose A: while nothing is assigned, the top card says "This
  month's spending counts against a category once you assign money to it",
  gone with the first amount. Rejected: Left showing −₮276,650.50 as if the
  budget had begun on the 1st.

Living within their means (owner, 2026-10-24: "If they have 5,000,000 USD in
their account, it doesn't matter. What I care about is how much money they
make") is #234, to be worked out with sketches.

Settled while building them (2026-10-24):

- **Each currency begins on its own.** Dollars assigned first don't start the
  tugrik budget: tugrik keeps `budget.began`, another currency
  `budget.began.<code>`, and without one it falls back to `budget.began`,
  so a ledger from before counts as it did.
- **An amount put in a period before the budget began moves the start back
  there**, and the popup says so ("the budget now begins 09.01, so spending
  from then on counts against its categories"), with undo. Before, it showed
  that period's spending as covered and gave the category the money again.
- **A period that holds the day the budget began** says so in the top card:
  Spent shows the period's spending, Left only what came after.
- **The Income tab's "received"** counts every row filed under a pay's
  category, typed or imported, not only paydays the app scheduled, so it
  matches the Income line beside it.
- **An amount typed with more than 15 whole digits isn't an amount**, typed
  or worked out: it had turned into a minus.

The Budget page by keys and mouse (comb, 2026-10-24):

- **Every menu opened from the keys puts focus on its first item**
  (`focusFirstOnKeys`), so ↑ ↓, Enter and Esc work in it: a category's ⋯,
  Edit's dropdowns, the period's, and the Ledger's Categorize and Move to.
  Opened with the mouse, focus stays where it was.
- **Focus comes back where it was**: to the Assigned amount after Enter or
  Esc, to the row's ⋯ after Edit closes.
- **Edit is a focus scope**, as the Move box is: Tab goes round its fields
  and buttons. A date's calendar is for the mouse and is out of Tab.
- **On the Income tab** the hidden Spending rows are out of Tab.
- **An open Edit stays open** across ‹ ›, Back to today and ⌘N (New category
  opens over it), with what was typed, and across a visit to another page
  (0.48.3): coming back to Budget finds it open as it was.
- **Shift+Tab in Assigned** keeps the amount and goes to the row before, as
  Tab goes to the row after.
- **Move box**: Enter moves wherever focus is in it; Esc closes the list
  first; ↑ ↓ walk the list; Move with nothing chosen says "Choose a
  category", as a missing amount says "Enter an amount"; with nothing to
  move from, the list says so; an archived category with money can be
  moved from.
- **Deleting a category with rows** starts with Not categorized chosen, when
  there is one: a default, not a required choice.
- **A new category named like an archived one** brings it back with its own
  name, as one Add and one undo.
- **Edit's preview** draws "Assign ₮X" in quiet ink: it does nothing until
  saved.
- **The top card** narrows its figure columns with many currencies (four fit
  at 1360 × 760), and says "As of today" while another period is on screen.

The Budget page's words (comb, 2026-10-24), through the UX writer:

- **Mongolian endings** no longer sit on an amount, date or name (glossary,
  "Word forms"): "Хүнс ангилалд", "огноо: 9-р сарын 30", "дууссан өдөр: …".
- **Money set aside in a category** is хуваарилах in Mongolian, as Assigned
  is, not хуримтлуулах (the Savings page's word). A bill is confirmed with
  бүртгэх, not the cleared word.
- **"still to put in"** is "still to assign"; **"doesn't carry over"** is
  "goes back to not assigned", which says where the money goes; a currency
  change "sends the ₮X assigned to it back to not assigned".
- **One word for the cap**: the field is **Up to**, as the row's note says.
- **Paid from's notes** are whole sentences that say what to do next: "Enter
  the date and the bill shows in TDB Checking's forecast", "3 accounts are
  checked, so this bill isn't in any forecast. Leave one checked to see it
  there."
- **An empty amount** is said once, by the note beside it ("you choose each
  month how much to assign"), not also by a hint in the field.
- **Add category's tooltip** is its shortcut, ⌘N, not its own label again.

## Green on the Budget page: money to give out, to spend, and come in (owner, 2026-10-28, #327)

The owner: "Need more color coding on the budget page. Still to spend is green,
overspent should be red, income should be green, not assigned should be green."

- **Not assigned** is green while there is money left to give out, ordinary ink at
  ₮0, and **Assigned too much** stays coral on its own row. The label stays ink: only
  the figure takes the color.
- **Overspent** was already coral, label and figure.
- **Income**: on the Income tab the amount in "Income: ₮2,500,000.00" is green once
  something has come in, each currency by itself (one that is zero or below is ink);
  on the "Living on the income" card the Income figure is green by the same rule,
  ink while all of it is still to come. The mark where income ends on the bar stays
  ink, so it shows over every part.
- **Still to spend** is green on that card, the figure and its part of the bar. That
  part was pale blue. When the plans take more than the income the figure is ink:
  the coral amount in the heading speaks, and money past the income isn't there.
  **Saved**, which had that green, is a paler green beside it; Spent so far stays
  blue. A hair of the bar's track shows between parts, so two of the same lightness
  are still two. *Rejected:* gold for Saved (the owner, 2026-10-09: "Gold is
  an accent color. Don't overuse it"; `schemes_test.dart` holds that line).

This widens green's job on this page: it is money that is there to use, as a
category's Left already was (the section below). Money out stays ordinary ink with
its minus, and coral stays a shortfall.

**The phone follows** (owner, 2026-11-12: "the phone should be the same"). Its Budget
has none of those four lines, only each category's amount left, so that amount takes
the computer's rule from #326: green with money, gray at ₮0, coral when short, and a
bill's in the lighter weight (it was gray). The Category list on the entry screen
shows the same amounts the same way.

## A category with money shows green (owner, 2026-11-02, #326)

The owner: "I would like a better visual when the categories are populated with money.
Something should be green." **Left is green above zero (option A)**, on the computer's
Budget page: the column reads coral for short, gray at ₮0, green for money there, and a
bill's Left keeps its lighter weight. The ring keeps its job, so a nearly used category
can show a coral ring beside a green Left. *Rejected:* B, the ring's unused part green
(it changes the ring chosen below, and it's a small mark); C, a green tint on the row
(it competes with the stripes and the hover).

## How used up a category is: a ring before the name (2026-10-26)

The owner asked for it on 2026-10-22 (#241) and again on 2026-10-26: "can we put
some kind of visual indicator on each category that helps the user to see, at a
glance, how close to used up that category is?" Three sketches were drawn on
October's demo rows (<https://claude.ai/artifact/QPVk4yeHEZLBJwtzhVm1pv>): **A**, a
line under each Left with a tick for today (recommended); **B**, the Spent cell
filling between the two dotted lines; **C**, a ring before the name. The budget
review of the same day settled what it measures. The owner chose **C**: "I like the
rings, but let's go from green progressively to red."

- **What it measures.** What the category spent this period that counted, over
  what it had: what's left plus that spending. Built around Left, so it agrees with
  Left in every case: money from before (Vacation, ₮2,000,000 from before and
  nothing assigned this month), nothing assigned, a category budgeted by a pay seen
  by month, and the month the budget began in (Spent shows the whole month's
  spending, Left counts only what came after). For a category that doesn't carry
  over, seen by a longer period than its own, what went back to not assigned
  inside the period is out of both (code review: Groceries ₮450,000 each pay, seen
  by month, reads "₮600,000 of ₮1,300,000 used", not of ₮1,350,000). Full at zero
  or below. `EnvelopeLine.usedShare`, `had`, `used`, `counted`.
- **Colour.** The ring slides from green through gold to coral as it fills, the one
  place a shade between the money colours is drawn (`usedColor`): green with nothing
  used, gold halfway, red at used up or over. The owner's words set it; red is
  otherwise kept for a shortfall. A mark for today was A's; a ring has nowhere
  honest for one, so it has none (asked, the owner left it to the recommendation,
  "we can roll it back").
- **Which rows.** Everyday categories (no due date). Not a category saving for a
  bill: its own line says due, short or paid. Not the safety net under Saved: it
  fills rather than empties, and how far along is the Savings page's job (#103).
  Not a row with nothing assigned, nothing carried in and nothing spent: a ring at
  nothing on six idle rows is noise. A row without a ring keeps the space, so names
  line up.
- **Words.** The ring's tooltip says it the way a person would: "₮612,300 of
  ₮900,000 used"; on a full red ring with nothing assigned, "₮8,000 overspent,
  with nothing assigned" (budget review: the loudest rings had no words). The
  review's other option, no ring until something was had, was passed over: a
  category spent from with nothing assigned is over, and red is what over looks
  like everywhere on the row.
- **Rejected:** A (for the tick, and for sitting under the number it pictures); B
  (no new room in the row, but a fill behind a number that is also a button). The
  phone's ring comes next (ADR 0005).

From the same review ("Does it have all necessary features?"), the two gaps the
owner had fixed:

- **Bills under their own heading** (#274). The computer's list drew only a Saved
  heading, so Rent read "Left ₮1,800,000" in the same bold ink as Groceries, the
  reading the owner corrected on the phone (2026-10-07). Categories with a due date
  now sit under **Bills**, below the everyday ones and above Saved, their Left in
  quieter ink, as the phone and the Move money list already had them.
- **A paid bill says so.** Once the bill that counts in this period is paid, its
  line ends "paid 10.20" (the day of the last payment tied to the bill), in the
  plain ink of "on track"; "₮X short" still comes first, since it's about the next
  one. The bill's date places it, as Spent counts it: rent for 11.01 paid on 10.30
  is November's, and says "paid 10.30" there (budget review). A card's or loan's
  payment, tied to its category's bill, says so on the day it was paid, as its
  spending counts (code review). Not gold: gold is for
  the reconciled diamond and the saved popup, and five bills paid after payday
  would glow five times.
- **The period's totals** (#273). Under the everyday categories and the bills, a
  **Total** row adds up this period's Assigned and Spent, one row per currency,
  only with two or more rows to add, set a little apart so it reads as the list's
  foot and not the bills' own total. Left's total is the key card's In categories,
  so that column stays empty. Its Spent opens the period's rows, as a category's
  does (every row in the period, income and archived categories' rows too: the
  register's period filter, so the rows can add to more than the figure). This is the figure living within their means (#234) needs beside the
  month's Income.

## The Savings page's fine-tooth comb: three answers (2026-10-26)

From the comb of the Savings page (#164), three ways money was counted or shown
that the owner decided.

- **Each category says whether it counts in a month of expenses.** A card's
  payment category and the purchases on the card both counted in "A month of
  expenses, from your budget" (₮900,000 of groceries on the Visa and a Visa
  payment planned at ₮900,000 made the month ₮900,000 too high). The owner,
  offered three ways (leave out cards paid in full; leave out every card and
  loan payment; keep both): "An option on each category where if checked, it
  counts towards the 1 month expense total", and the person can still type
  their own month on Savings (Type your own month, already there). Each
  category's Edit on the Budget page ends with **In a month of expenses? No /
  Yes**, Yes by default, so a ledger from before keeps its month; the note
  beside No names the card's payment as the example. Not on the Safety net's
  Edit: it is never in the month. Kept as `ready.out.<category id>` ("yes"
  when left out), so no schema change; the average leaves its rows out too.
  Saved with Edit's one undo; the computer only.
- **Step 1 keeps its check when the budget is short, and says so.** The safety
  net is its category's Left (way A stands), so it could read "₮2,000,000 of
  ₮2,000,000" with a check while the Budget page had assigned more than there is
  (the hospital bill filed under Medical, the money taken out of Khan Savings).
  The owner chose to keep the check and add a line under it: "Your budget has
  assigned ₮500,000 more than you have." in coral, the shortfall colour.
  Rejected: losing the check while it's short; saying nothing.
- **Saving for retirement counts the pension taken from pay.** Asked whether the
  social insurance pension every wage pays counts as "I am", the owner: yes. The
  question stays as it is. Rejected: asking about saving beyond it.
- **From the reviews** (decided along the lines above):
  - Savings counts in the Safety net category's currency, not the one most
    accounts are in, so opening dollar accounts no longer moves the page, and
    a Safety net in dollars is counted.
  - A card marked paid in full every month is said to carry a balance only when
    what it owed five weeks ago hasn't been paid since; one used daily and paid
    each statement never reads ₮0 and was flagged wrongly. An unmarked card that
    pays off what it owed is said to look paid in full ("If you pay it in full
    every month, mark it…") and is left out of "pay only the minimums", which
    would start interest on it.
  - A month from the budget counts, for a category with no plan, the more of
    this month's and last month's assigned, so it doesn't fall on the 1st
    before payday's assigning. A typed month that the budget has outgrown by
    more than a tenth says "Your budget now holds ₮2,350,000 a month." and
    stays as typed.
  - The Assign offer leaves this month's bills what they still ask for, and
    isn't offered while a month isn't known. Step 3, while it's the current
    step, offers the same.
  - The rate warning starts above 15% a month, not 8%: pawnshops and non-bank
    lenders charge up to about 10%. A rate over 1000% isn't taken.
  - "Keeping it in a savings account?…" shows only with two bank accounts (a
    wallet isn't one), and not under a finished step 1.

### The Savings page by keys and mouse (2026-10-26)

From the same comb, along the lines the owner gave for Budget (#163):

- The month of expenses has a **Cancel** beside Save, as the rate does. Either
  field closes on a click away when nothing was changed, and stays open when
  something was. A click on its own switch or buttons keeps the cursor in the
  field, so Enter and Esc still work; Esc also works wherever the last click
  left focus.
- What's typed in either is kept by the screen, so another page or ⌘N doesn't
  lose it. Closing a field puts focus back on the button or link that opened
  it; an answer, a role or a setting leaves focus on what was pressed.
- A step's ⋯ and a debt's menu work with the arrow keys and Enter.
- A wrong amount or rate is said in words under the field ("Type an amount,
  like 2,000,000."), gone with the next key. The ⓘ's words show in the open
  rate field, for the keyboard, which can't hover.
- Esc closes Add account after a click on its Type, currency or switch.

### The Savings page's words (2026-10-26)

From the same comb, along the owner's lines (the plain word, the app's own words,
whole sentences, Mongolian that isn't glued):

- A step put off reads **Skipped for now** ("Skip this step for now"; rule 25's
  "set aside" is the word for money). The mortgage's third answer is **Not paying
  extra yet**, since "Not yet" answered "Do you have a mortgage?" as no.
- Step 1 names the Safety net by its name on Budget, which can be changed. Its
  button is its own message ("Assign ₮600,000 to Safety net"; in Mongolian the
  verbal noun, not the past tense), and its undo says what was added, not the
  month's new total.
- "Change the amount", "Type your own amount"; the retirement line is a whole
  question; "isn't assigned to a category yet"; a chosen "Not yet" is blue, as
  the mortgage's answers are; the figure not assigned is in whole units.
- A debt's long name stops short of its amount, with the whole name on hover;
  the amount has room for a billion with cents.
- Mongolian: «Хүү оруулах», no «хэдэн төгрөгийн» for a dollar debt, no
  case endings glued onto a quoted button, «дахиад … хэрэгтэй» and «Үлдэх өр» in
  place of other pages' words, «болон» in a list of two. The glossary has
  «аюулгүйн нөөц».

## The Payees page's fine-tooth comb: three answers (2026-10-26)

From the comb of the Payees page (#165), three ways money is filed that the owner
decided.

- **Only remembered payees are filed.** With no line on the Payees page, an
  import and the entry row filled a payee's category from where its last row
  went (a kettle under Household sent the next six Nomin grocery rows there,
  unseen). The owner chose to fill only payees the person remembered: everything
  else waits in Not categorized, and the box under a row is how a payee is
  remembered. Rejected: keeping the fill from the last row.
- **"File the N still in Not categorized" files this period's rows only**, the ones
  the Not categorized tab shows; older ones stay, and the Edit's count line says
  "1 more in Not categorized stays there". Rejected: every row with the dates and
  the amount said; every row as before.
- **The phone fills a remembered payee's category** on the account being entered
  in (a phone change, with its own Play build). Rejected: the phone empty until
  chosen.
- **From the reviews** (decided along the lines above):
  - A pay's line is for money in only, everywhere: a Unitel bill isn't Unitel's
    paycheck. On a typed row, where whether money comes in isn't known as the
    payee is typed, a pay's line doesn't fill.
  - A line's category is one every account's currency takes; an import or File
    never puts a dollar row in a tugrik category. Unticking an account lets go
    of a pay or category that no longer fits.
  - Remember on one account's row doesn't change a line shared with other
    accounts: this account is taken off it and gets its own line (one undo). A
    line made by Remember has the same id on every computer, so two make one;
    Save on a line takes in a twin another computer made.
  - File and the row's offer file only rows the line would win (a longer line
    keeps its own), only rows still in Not categorized when clicked.
  - A line whose category is archived says so; an account all of whose accounts
    are deleted reads "No account"; accounts are named, never "All accounts"
    (which read as taking in accounts opened later); an archived account a line
    holds on is listed so it can be unticked.

### The Payees page by keys and mouse (2026-10-26)

From the same comb, along the lines given for Budget and Savings:

- A payee's Edit is kept by the screen (`_PayeeKeep`): another page and back
  finds it open as typed. ⌘N, Add a payee or a click on another line don't throw
  typing away; the popup says to save or cancel first.
- Save with nothing changed just closes: no popup, no empty undo. An undo or redo
  on a payee closes an Edit open on it, which would hold what was undone.
- Esc, Cancel or Save put focus back on the payee's line (Add a payee for a new
  one); Delete on the next line.
- In the Accounts and Category lists, Enter picks the item; a click away from an
  open list closes the list, not the Edit. Opening an Edit closes the popup and
  scrolls the Edit into view.
- A line is one Tab stop: its category chip is part of it, without the ▾ (it
  opens the Edit, not a list).

### The Payees page's words (2026-10-26)

From the same comb, along the owner's lines:

- One sentence over the list says what a line does: "A payee here fills its
  category when a row is typed with it, and files rows of it brought in from a bank
  file. Rows already in the ledger stay where they are."
- Delete is quiet, not red: red is for a shortfall, and a page of red buttons reads
  as one. Undo puts a payee back.
- "Where to look"; "Anywhere in the payee or memo" (Mongolian: the row's own
  Тэмдэглэл); "{n} have it elsewhere in the payee or memo"; "already in the list,
  with Groceries"; Delete's popup: "Groceries no longer remembered for next time";
  "Rows like this will read"; a new payee's chip says "Pick a category", not the
  label beside it; what's missing is said once, in the red line.
- The empty page points at the box under a row, not a popup.
- Mongolian: toasts in the past tense, «мөр» not «гүйлгээ», one sentence where two
  were glued, no «уу» on the prompts, no ending glued onto a quoted label.
- The preview's chip is a picture of the row: no Tab stop, no pointer, no ▾. Two
  lines with the same words keep their order on reload.

## Report a problem: at the foot of the sidebar, and on the phone (2026-10-26)

Bug reports and ideas go through lls.mn's contact form (ROADMAP B). The app opens it
in the browser with its version, the platform and the system's version in the link,
and nothing from the ledger; the form shows the person what goes with their message
(the website's README, "BetterBudget reports"; `PRIVACY.md` section 5).

Three places were drawn. **Chosen (owner): the bottom of the sidebar**, on every page
and during setup too, since setup can go wrong before there is a Settings. Built first
as a row like Settings just above it, it pushed Budget out of sight in the smallest
window (1360 × 760), so the owner chose (2026-10-27) **a quiet line, Report a
problem…, under Net worth**, over keeping the row and letting the sidebar scroll, or
an icon beside Settings whose words show only on hover. Even the line costs about 25
pixels: in that window Budget, like Savings and Payees before it, is a scroll away. Rejected: a button in
Settings beside the version (recommended, as one place on Mac and Windows beside the
number it sends), and Help → Report a problem… in the Mac's menu bar with the Settings
button on Windows, which has no menu bar in this app.

**The phone has it too** (owner, against a recommendation to leave it for later): the
last line of Budget, after the bills, in quieter ink than New category. If the browser
doesn't open, a popup says where the form is (lls.mn/en/contact, or /mn/ in
Mongolian). The page opens in the app's language.

**And where the ledger won't open** (#292, owner, 2026-10-27, from the budget-app
review): the failed-start screen on the computer has the same quiet line under Try
again, and so do the phone's problem screens (no ledger in the folder, a key that
doesn't open it, a file it can't read, and choosing the folder), after their buttons.
The key's own screen hasn't it: typing the key isn't a problem yet. The computer's
failed screen has no popup, so if the browser doesn't open, the address is written
under the line.

**Copy beside Details** (#293, owner, 2026-10-27, from the same review): once a
failure's Details are open, on the popup or the failed-start screen, a quiet **Copy**
puts the line the person saw and the technical reason on the clipboard, to paste into
the form themselves. It reads Copied for two seconds; no popup, since popups are for
saved changes. Nothing goes into the link, so `PRIVACY.md` is unchanged. The reason
can hold a file path with the user's name; they see it before they paste it.

**Recent problems** (#294, owner, 2026-10-27: "Should we log them somewhere we can
access for troubleshooting?"). Chosen: a **Recent problems** card in Settings, after
Start over and above the version, only while it holds something: the newest five, each
with when and the version, the line the person saw and the reason, "N earlier problems
are in Copy all", and **Copy all** for the form. Copy all takes the newest that fit in
3,500 characters, since the form's message box takes 5,000 and the person needs room to
say what they were doing. The phone too (owner, against a
recommendation to start with the computer): a line above Report a problem… at the foot
of Budget opens a page with all of them. Kept on the device in a plain file,
`problems`, beside the app's others, so it can be read when the ledger won't open; the
newest 100 within 90 days; never sent. What goes in: on the computer every failure
popup that has Details (a refusal or a nudge without a reason is the person's own
doing) and the failed-start screen; on the phone what its problem screens show, and its
entries failing to save on the phone, once per run of failures. Not a failed write to
the folder: with no signal that is the phone working as it should, and Budget already
says what waits for the computer (budget review). **No amounts go in** (owner): Undo
and Redo, whose lines name the change ("Assign ₮150,000 to Groceries"), keep "Couldn’t
undo a change" instead (code review); a reason is kept by its error's type, the system's errors and the
database's with their words (the database's without the statement and values after
it, and unwrapped from the database's background runner first), every other as its
type's name alone, since the app's own can name an amount
("Off by …", a plan's text, a bank file's line). `PRIVACY.md` section 3 says so, and
section 5 names Copy and Copy all. Rejected: a plain file with Show the file (the form
takes no attachments); no record at all.


## More controls on a budget line (2026-10-27)

#100 listed what the owner wanted on a budget line (2026-10-02): order or groups, a
one-period change or pause for a plan, a note, a cap, clearing a period. The cap was
already in (**Up to**, rule 27). For the other three the owner was asked, with
sketches, and took each recommendation:

- **Groups the person names.** Edit has a **Group** dropdown: **New group…** first
  (a field for its name; a name already there, in any case, is that group), then
  **No group**, then the groups there are. On Budget each group is a heading, A to Z,
  under the everyday categories in no group; inside a group, rows go by name. Bills
  and Saved keep their own headings, so a category with a due date, or the Safety
  net, isn't offered a group. A group is only a name on its categories
  (`Accounts.budgetGroup`, v22): it goes when nothing is in it. Rejected: dragging
  rows into an order of their own (a handle on the hovered row, ⌥↑/⌥↓), and both.
- **One month of its own, in Edit.** Under **Set aside each month** (or each pay
  period), **Just for September** takes an amount for the set amount's own period
  around the one on screen, and **Skip September** beside it puts 0. Beside it, with
  the real amounts: "Back to ₮50,000 in October." or "Nothing is asked for in
  September. Back to ₮50,000 in October." The plan asks that amount that period,
  Assign what's planned uses it, a cap still holds, and the line under the name
  says it: "₮80,000 in September only, then ₮50,000 a month", "Skipped in
  September, then ₮50,000 a month". The next period goes back to the plan by
  itself. Kept in the plan, by the day the period starts (`CategoryPlan.once`,
  `CategoryPlans.once`, v22), so it saves and undoes with the plan; a plan moved to
  another pay's periods drops them. A bill has none: its part is worked out from
  the date, and a missed part already spreads over the rest. Rejected: asking "just
  for September or change the plan?" when an Assigned different from the plan is
  typed (it would ask on every part-payment of a month).
- **Clear September's Assigned.** On the key card's **In categories** row, beside
  Assign what's planned, while anything is assigned this period: "Clear September's
  Assigned · ₮150,000". A window says what goes back, from how many categories, and
  lists the ones that would end the month short, each with its shortfall in red
  (six, then "and 3 more"); **Clear** and **Cancel**, Enter and Esc, and a click
  away. What carried over from earlier stays; only this period's amounts go. One
  undo. Not the Safety net's: it is kept apart, and clearing a month's budget isn't
  emptying the safety net. Rejected: every Left back to Not assigned, carried-over
  money included, and a choice between the two each time.
- **A note.** Edit's last row, **Note**: what they want to remember about the
  category. Under the name on Budget, after the plan's line, in the quietest ink,
  one line, the whole of it when pointed at; and in "The row will read"
  (`Accounts.note`, v22).

Settled in the two reviews:

- **Clear says where the money really goes.** Not assigned counts only what
  categories hold above zero, so an overspent category's Assigned was covering what
  it spent and doesn't come back. The window works the period out without the
  amounts and says both: "₮150,000.00 comes out of 3 categories. Not assigned goes
  up ₮50,000.00; ₮100,000.00 was covering what was already spent." A category
  already short reads "−₮176,650.50 → −₮276,650.50". It names bills due before the
  period ends that lose what was set aside for them, says "The Safety net keeps its
  ₮200,000." while it has some this period, and on an earlier period says what
  carried into today's goes too ("its categories end October with ₮900,000 less").
  Only categories with money put in are cleared: one that Move money took from (its
  Assigned below zero) is left, or clearing would quietly undo the move. The button
  is "Clear September's Assigned", with the currency's code at the end when there
  are two ("… in USD"); the amount is in the window.
- **One month of its own, seen by a pay**, reads as it does on its month's page
  ("₮80,000 in September only, then ₮50,000 a month"), and a skipped month asks
  nothing there either. Edit's row says when **Up to** holds the month down ("Up to
  ₮100,000 holds February to ₮40,000."), has **Use ₮50,000** to go back to the
  plan's amount by the mouse, and says nothing about "back to" when the next period
  has its own amount too. "Skip it" became **Skip this pay period**; "Nothing is
  asked for" became "Nothing set aside in September".
- **Kept:** a single pay period's amount is keyed by the day the period starts, so
  changing that pay's days leaves it matching nothing and the plan asks its usual
  amount again. Rare; a plan moved to another pay drops them the same way.
- Groups that differ only in capitals ("Food", "food", from two computers) are one
  heading, spelt as first written. Bringing an archived category back through New
  category keeps its note and group unless the window gave new ones. **New group…**
  has a Cancel back to the dropdown.
- **The phone** (owner, 2026-10-27, "Yes"): its Budget has the same group headings,
  after the categories in no group and before Bills, and under a name the one-month
  line and the note.

## Living on the income (owner, 2026-10-27, #234)

The owner: "we need to help them live within their means, meaning, their bills
shouldn't exceed their income", and wider: "If they have 5,000,000 USD in their
account, it doesn't matter. What I care about is how much money they make." Not
assigned comes from Cash & bank, so a household with a big balance always looked
fine. Three were sketched; the owner picked B.

- **A card of its own under the key card**, one block per currency. A heading says
  it: "October's plans take ₮350,000 more than its income", the amount in coral; or
  "… fit in its income, with ₮150,000 to spare"; or "… take exactly its income"
  ("This pay period's", or "That pay period's" for another). Under it a bar:
  **Spent so far**, **Still to spend** and **Saved** (the word the Safety net sits
  under on this page) end to end, a mark where **Income** ends, and coral past the
  mark. Under the bar each part with its amount, and Income with what's still to
  come. The categories keep 240 px under the two cards; on a short window the cards
  scroll. While a category's Edit is open the card steps aside, so Edit has the
  room it had before (it would otherwise scroll under the card), and comes back
  with what was saved.
- **The income is the period's own** (owner: "Show the real income for any given
  month"): what was filed under Income in the period, plus the pay its schedules
  still expect, so the figure doesn't turn coral on the 10th because the 25th's
  half hasn't come. No average of past months, so a bonus month counts as it is.
  Without pay set up, only what came in.
- **Pay still to come** is worked out payday by payday from today: a payday gone
  by without its pay isn't counted on, a month gone by expects nothing, and pay
  that came early (tied to its schedule, or filed under Income into the pay's
  account, as typed or imported pay is) isn't counted twice. A gift into another
  account adds to the month.
- **Coral only for a real shortfall**: with no pay set up in that currency, more
  may still come, so until the period ends the heading and the bar past the mark
  are plain. A currency with no income and no pay gets no block, unless nothing
  else has one.
- **What the period takes** is each category's plan for the period (a yearly
  bill's share), or with no plan what's assigned; and what it spends past what it
  held from before, when that's more. So school fees saved since February and paid
  in September count September's share, not all of it again, and money already in
  the bank assigned past a plan isn't this month's. Money out still without a
  category counts; money in waiting there takes nothing off it. Archived
  categories' spending counts.
- **Everything that leaves cash and bank counts** (owner, 2026-10-27, correcting a
  review call that left out a loan paid by plain transfer: "Anything that leaves
  the checking account should be tracked and budgeted for, though"). A payment from
  cash or bank into a mortgage or student loan with no category counts as spent; a
  bill's row counts in its category; paying a card doesn't count, its purchases
  already did.
- **Money put aside counts against the income** (owner, correcting a sketch that
  left the Safety net and goals out: "of course money set aside should count …
  since we want it to egress the checking account. The checking account is a
  dangerous place for money. It tends to get spent. Put it in the savings where
  it's safe"). It has its own part of the bar so it can be seen.
- Rejected: A, rows of their own in the key card (Income, Planned to spend, Put
  aside, then More than income or Left from income); C, one coral line in the key
  card only when over, with the detail on the Income tab.

## The open questions, sorted (owner, 2026-10-27)

Fifteen "Question:" issues from 2026-10-02 to 10-24, gone through against the app as it
is now. The owner's answers:

- **Closed as settled:** the test payee (#178; no bank statement here has that line), the
  offer to take rows out of the opening balance (#259; stays in the popup only, the known
  issue of 10-24), and collapsing the header on scroll (#186; only an idea, not asked for).
- **Built as recommended, in one fix:** the note beside Add says what to do, "Type an
  amount", "Choose a category", "2 more to fill in", in place of "needs amount" (#181);
  the refund note for money in on a new category, cut off in the 156-pixel column by Add,
  is a gold line of its own under the row, "Money in counts as a refund to Returns. For
  pay, pick Income.", and only "new category" stays beside Add. The phone's line is "1
  entry isn't in your ledger yet", its list headed "Not in your ledger yet" (#185;
  *rejected:* "1 entry will be added when BetterBudget is next open on your computer").
  A late scheduled row says what it means for the balance, "due 22 days ago · not in
  Working yet", on the register's row only: the forecast's bill list keeps "due 22 days
  ago", since the forecast counts it as today (#188). An import off from the bank leads
  with the gap, "₮3,298,850.00 apart from the bank." (#188). A Filed under popup's second
  line says which row, "09.15 · −₮200 · IB-INTERBANK…", date and amount alone when the
  row has no payee (#177); the "Always filed" popup keeps the payee alone, since it is
  about the payee, and Added and Edited already name the row in their first line.
- **A category's default account** (#180): "They should specify this when they setup the
  given category. Any account with the same currency can use the category, but the
  default account is the one specified at category creation." This replaces defaulting a
  new bill's Paid from to the account pay lands in.
- **Money set aside in an account** (#183): "They should be able to say a given amount of
  the account is only for emergency fund. It should be free to budget." The rest of the
  account is free to budget, as built.
- **The forecast takes out what's budgeted** (#179): "Yes." Groceries, transport and the
  rest come out of the forecast too, not only dated bills.
- **Pay saved on the phone takes a payday's place** (#187): "Yes, but she would have to
  specify which income it was for if it was for a paycheck, no?" ~~With more than one pay
  set up, the phone asks which pay it is.~~ Corrected 2026-10-28: "No, I say all sources
  of income should be named if they're being forecast." As built (0.66.0): for money in,
  the phone's Category list has Income, then each pay the forecast expects by its name,
  as the computer's dropdown names it ("Income · Loveland Solutions"), even when there is
  only one. A pay fills Paid into with the account it goes into, the only one it can come
  into. Plain Income stays for money in that isn't a pay (a gift). The computer takes
  such an entry in as that pay's paycheck, as a pay picked from a row's dropdown is: the
  payday it stands for stops being expected, and the popup's Undo brings it back. A pay
  stopped or moved to another account meanwhile comes in as Income. *Rejected:* one
  "Income" with the phone asking which pay only when there are two or more.

## One account a category is paid from; the forecast takes out the budget (owner, 2026-10-27, #180, #179)

The owner's words: "They should specify this when they setup the given category. Any
account with the same currency can use the category, but the default account is the one
specified at category creation" (#180); asked whether ticking accounts off then goes, "Yes";
and on the forecast, "Yes" to taking out what's budgeted for groceries, transport and the
rest, "If the view is only showing two weeks, then you'd pro-rate it, right?" (#179).

- **Paid from is one account.** Edit and New category, on the computer and the phone,
  ask for one account in the category's currency, each with its balance, in place of the
  list of accounts to tick. Any account in the currency can still pay it; nothing is
  said about one that did. A new one waits to be chosen ("Choose an account"; Save says
  "Choose the account it's paid from…" in coral and opens the list), unless it's made
  from a row, where it starts as the row's account, or its currency has one account.
  Add another keeps it for the next. A name typed in a row and saved bare, a goal, a
  phone's category with none said, take the account pay goes into, else the currency's
  first. *Rejected:* keeping the ticks beside it (the owner's "Yes").
- **What it drives.** A dated bill is scheduled from it, so a bill is in a forecast from
  the start. Its forecast spending comes out of it. The warning that an account holds
  less than is set aside in it ("₮1,100,000 left in 2 categories kept in Khan Savings,
  which holds ₮1,000,000") compares only categories that keep money: a bill, a goal, a
  set amount that carries over, the Safety net; one spent down within its month (groceries)
  or with no plan isn't. Savings says where the Safety net sits from its Paid from. The
  line "₮10,000,000 of what's in Khan Savings is for Emergency fund. The other ₮2,600,000
  there can still be assigned to any category." stays, for a category that keeps money
  (#183: "say a given amount of the account is only for emergency fund. It should be
  free to budget"), now less what every category paid from that account has left, and
  only while that's above zero. Gone: "only from Khan Savings" under a name (every line would say
  one), and "paid from an account this category doesn't use". A Budget line's notes
  wrap rather than cut off, since they carry amounts. A category whose Paid from account
  is archived says so on its line ("Paid from Golomt Visa, which is archived: pick
  another to see it in a forecast"). Made on two computers with a different Paid from
  on each, one of the two is kept, the same on both; changed on both later, it's
  asked, as a plan is.
- **The upgrade (v23).** Every spending category gets one, never an account it had
  unticked: its bill's account; else the one account it still used; else, of those it
  used, the account pay goes into, else the first cash or bank one, else the first. An
  untouched Safety net gets none, so Savings doesn't claim where it is; Edit asks for
  one only for a new category or a change of currency, so it still saves its note. A bill that
  was in no forecast (two or more accounts ticked) is then scheduled. Nothing else
  changes; the old ticks stay in the file, unread.
- **The forecast takes out the budget, a day at a time.** For each category spent down
  within its period and paid from the account: each period at its plan's pace, by the
  day, so two weeks take two weeks' worth. In the period today is in, only the days
  left, and never more than it still has (its Left once anything is assigned, else the
  plan less what's spent): the first of the month, before assigning, still counts the
  month, and an underspent one doesn't pile its Left onto the last days. A row already
  scheduled in it (typed with a later date) comes on its own date and is taken off
  what's spread. Nothing before the plan begins. Bills come on their
  dates as before; a category that builds up isn't spent by the day. The line slopes
  through it; the dots and the bill list are the rows only, and the line under the
  headline adds "· ₮560,000 of spending from the budget". Beside Paid from, for such a
  category: "What's left of it comes out of TDB Checking's forecast a day at a time."
  *Rejected:* all of a month at its first day (the owner's pro-rating).

### Cash and cards in the forecast (owner, 2026-10-28)

Asked whether a wallet the budget's spending would empty should say how much to take out,
not that it runs out, and whether the bank's forecast should count it: "Yeah, I'll take
your recommendation."

- **Cash is filled from the bank.** A cash account whose forecast goes below zero says
  "You'll need to take out about ₮350,000 by 10.24" in ordinary ink, its line and low
  point not coral, and no dot in the sidebar: it isn't a shortfall.
- **The bank counts it.** The account pay goes into (else the currency's first bank
  account) takes, on each day, what would take the wallet below zero, after what's
  scheduled in the wallet (a withdrawal already typed fills it first). It also takes a
  card's budget spending when nothing dated pays the card; a card paid by a dated bill
  is counted through that bill, not twice. A shortfall there is a real one, in coral.

### "Always file" stays in the popup only (owner, 2026-10-28, #176)

Asked whether the popup's "Remember this for next time" should also sit at the foot of a
row's category dropdown ("Nomin is always filed here · Delete" once set), with the
recommendation not to: "Your recommendation is spot on." The popup offers it, and the
Payees page adds one when the popup went too soon. *Rejected:* a second place for the
same offer in a list opened all the time.

## Three answers on income and the phone (owner, 2026-10-28)

- **A payday on the day balances are typed** (#175, its first part): "The future is only
  for forecasting. It shouldn't count on the balance unless it comes with the import." As
  built: a scheduled payday is only in the forecast, and comes into the balance when it's
  confirmed or comes in an import. Nothing changes.
- **Money in still in Not categorized** (#182): "Of course, yes." Under the Income tab's
  income for the period: "₮2,500,000 more came in and is still in Not categorized: file
  it under Income to count it here.", one amount per currency; a click shows those rows.
  Income itself still counts only what's filed under it.
- **Balances in the phone's Paid from list** (#184): "Yes." Each account shows what it
  holds now, entries still waiting on the phone counted; a card "Owed ₮640,200.00".

### The pay form: no set day, and every pay named (owner, 2026-10-28, #175)

- **No set day.** Asked whether someone paid irregularly should have "No set day" under
  When, doing what "I don't have regular pay" does: "Sure." It sits after Every few
  weeks on a new pay; picked, the day and weekend rows go, the line under the form says
  "With no set day, the forecast doesn't expect it. When pay comes, file it under
  Income.", and Save pay keeps no schedule, as "I don't have regular pay" does.
- **Every pay has a name.** Asked whether Name should show only from "Add other pay" on:
  "No, they should name every paycheck." Name stays first and is needed: with it empty
  the line under the form says "Give this pay a name, like Jenny or Jeff's job." and Save
  waits; "(optional)" is gone from its hint. *Rejected:* hiding it until a second pay.

## Income isn't always pay: regular income (owner, 2026-10-28, #329)

On the Income tab, under "Salary from Loveland Solutions": "You're assuming all income
is salary. What about social security, child support, etc. Let's just call it planned or
regular income." The word is **regular income**, already the word on "I don't have
regular income": the form's title is **Add your regular income** and **Your regular
income**, setup's step is **Income**, the main button **Save**, the Budget note
**Regular income: ₮5,973,750 …**. The employer field is **Who it's from (optional)**,
the name's example **Jenny's job, or Child support**, and an amount that varies is "the
same each time" or "a different amount each time", not each paycheck. In Mongolian
"цалин" (salary) is gone: тогтмол орлого, and a payday or pay period is орлого орох
өдөр and орлогын үе. In English **payday** and **pay period** stay, as people say them of
a pension or a benefit too. "Pay a bill", the debt steps' "pay off", and the retirement
step's "from your pay" and employer match, which are about a job, stay. *Rejected:*
"planned income" (the app's word, not the one people say).

## The amount's hint is one sentence (owner, 2026-11-11, #325)

Under the pay form's amount: "The amount that lands in the account, not the amount before
tax. A loan payment the bank takes afterwards is a bill." The owner: the second sentence
"is nonsensical". It answered a case most people don't have in the app's own word, "bill",
which a newcomer hasn't learned. The hint is now only the first sentence, in both
languages. (The 0.15.0 note above records why the line exists.) The same day: the line
under a form with no name said "Give it a name, like Jenny's job or Child support.", which
repeated the Name field's own hint, so it is **Enter a name.**

## Setup's Pay step has a card beside the form (owner, 2026-11-11, #323)

The owner: setting up the first income "should be a teaching moment". Offered three
sketches, they chose **A**: a card to the right of the form, in setup only, filled in as
the amount is typed and shown only once there is one. It says what the forecast does
("Shows ₮2,100,000 coming in on 10.23, and on every payday after.") and what Budget does
("Counts ₮2,100,000 a month as your income."), in their figures; under **It varies** both
say "at least". Their corrections on seeing it: the line under the form ("Next payday …")
is dropped on this page, since the card says it; the card's first wording ("Your plans
are checked against it", a title "What BetterBudget does with this") "is kind of
worthless and in AI-speak", so there is no title and the lines say plain facts. Not on
Budget's window (too narrow), not on the phone (it has no setup). *Rejected:* a line
under each field (B), teaching only after Save (C). The Mongolian waits on Tanan (#90).
The button on Budget's Income tab says **Add regular income**, not "Add other…" (owner:
"What is 'other regular income'?"); its place is #436.

## Income repeats as many ways as a category (owner, 2026-11-11, #438)

The owner: "The recurrence for the paychecks should have as many options as the recurrence
for the budget categories", and chose option A of two, **the same dropdown as a
category**: **How often** (Every week, Every 2 weeks, Every month, Every 3 months, Every
year, Twice a month, On dates, Custom…, and **No set day** for a new income), then the
**First payday** (or the two days, or the dates), the weekend rule, Custom…'s pattern
(every N days, weeks, months or years; chosen weekdays; "the 2nd Tuesday") and **Ends**
(never, on a date, after N times). It is one widget, `_HowOftenRows`, shown by a category's
Edit and by the income form, so the two cannot drift apart. The weekend rule is the
category's words (Before a weekend · After a weekend · On the day). A new income starts
as it always did, every month from the next 25th. *Rejected:* keeping today's four buttons
and adding "Other…" (B: the list would still be short, and a second place to keep in step).
How it is kept: the three shapes an income already had (monthly, twice a month, every N
weeks without an end) keep their own rule and columns, so no income already saved changes
by a day; anything else is `PayRule.custom`, dated by the same code a category's bills use
(schema v26 adds nine empty columns; `asPlan` and `shapeOf` convert). An income that
ends has no payday after its last: it stops being scheduled and the forecast stops. The
twice-a-month days start empty, as a category's do.

## The pay form explains each field, and its words (owner, 2026-11-12, #325)

The owner on setting up a first income: "Some of the text in the adding a source of income
screen could be a little more human-friendly." The words went past the UX writer, then the
first-time reader and the budget reviewer. The reader found that the form seemed to ask the
same question twice (**About the same each time** and **The same amount each time**), that
**Paid into** reads as "who pays me", that "file it under Income" sounds like saving a paper,
and that "the low end" does not say the low end of what. The owner's answer: "we'll probably
need a tool tip beside most if not all of these to explain what is expected", and then, on
seeing the draft words for each, "Perfect. do it."

So each field of the pay form has an **ⓘ right after its label** (Name, Paid into, From,
The amount is, the amount, How often, First payday, the weekend rule, Ends; and, once No set
day is picked, the one beside How often explains that). It opens on hover, on a click and when
Tab reaches it, so the mouse alone and the keyboard alone both get it, and each tip is one
or two whole sentences in its own string in both `.arb` files. The labels stay as the owner
settled them; the tips say what each one expects, which answers the reader's confusions
without renaming anything. The amount's tip is the one place that says to type what arrives
after tax, in the account's currency, and, for an amount that varies, to type the least the
person can count on and to leave out extras (a bonus can be its own regular income).

**Two changes after the last review** (owner, 2026-11-12). The reviewer feared someone would
quote their pay before tax and never open the ⓘ, now that the visible line was gone. The
owner: "would it be better to say something about how we want the amount that actually gets
deposited into the account." So one line under the amount, **Type what is actually deposited
into the account, after tax.**, sits under the amount for a bank account. (Built first to go
once an amount was typed; it pulled the rows below it up under the pointer on the first digit,
so it stays, as the old "arrives" line did.) And the two choices under twice a month, which
read as the same question as "About the same each time / It varies", now name the paydays:
**Both paydays bring the same amount · The two paydays bring different amounts** ("I'll
follow your recommendation"). *Rejected:* "after tax" in the label itself (the label column is
120 wide and the date's calendar is placed against it).

**The lines the tips replaced** (the owner chose replace over keep both): the hint under
"It varies", "The forecast counts on this, so the low end is safer", and "The amount that
lands in the account, not the amount before tax". **Lines that stay on the page**, since each
carries the person's own figures or says what will happen: your last paychecks and the
higher-than-usual warning, the paydays-a-year line, the days-meet line, the Next payday line, the
card beside the form, and, when No set day is picked, "With no set day, the forecast doesn't
expect it. When it comes, mark it as Income." (it says what Save will do, which the tip
before choosing it cannot).

**Wording changed** (old, then new): "Your last 3" → "Your last 3 paychecks"; "Higher than 2
of the last 3 times it came: the forecast may look better than it'll be" → "Higher than 2 of
your last 3 paychecks: the forecast may show more than comes in"; "At least, on the 10th" →
"At least on the 10th"; "The same each time" → "Both paydays bring the same amount" (and its partner "The two paydays bring different amounts"); "Enter a
name." and the planner's "Enter a name" → "Type a name"; "Which two days of the month?" →
"Say which two days of the month."; "Two different days of the month" → "Use two different
days of the month."; "26 paydays a year: two months a year have three" → "26 paydays a year, so
some months count an extra one" (the old line was false for every week and every 10 days);
"Stop scheduling this income" → **Stop counting on this income** (the title, the toasts and
"(stopped)" follow: "Not counting on this income any more · past paydays stay"; "(stopped,
past paydays kept)"); the stop window's "budgeted per this income" → "set by this income's pay
periods", "From now, budget them" → "From now, budget them by:", and "A bill every payday
comes every month…" → "Bills that came every payday will come every month, starting on their
next payday". Custom…'s weekday hint says "first payday's weekday" on the income form, not
"due date"; a double space in "On the {first}  and the {second}" is gone. *Rejected:* "beats"
for "is better than" (read as slang), "Stop expecting" (reads as a feeling, not an action),
a wider label column (it moved the date's calendar over Save), and tips on a category's own
Edit (not asked; the same widget can take them). The Mongolian is a draft until Tanan checks
it (#90).

## The phone says what hasn't reached the computer (owner, 2026-10-30)

On "1 entry isn't in your ledger yet" under the phone's Save: "ledger isn't a common
word, second the language is confusing. Just say what has happened if you must in plain
language." It also contradicted the screen: the entry is right there in the phone's
Ledger tab. What hasn't happened is the computer taking it in, and the phone already
says "From your computer today 9:40", so the line is **1 entry isn't on your computer
yet** ("… new category isn't …", "1 entry and 1 new category aren't …"), and the list it
opens is headed **Not on your computer yet**; in Mongolian компьютерт хараахан ороогүй.
The line stays, since it is what opens the list to fix a waiting entry. The setup
screens' "Where is your ledger?" and the recovery key's "to read your ledger" are left:
they name the file the computer made, before the phone has a Ledger tab to confuse it
with. *Rejected:* "1 entry will be added when BetterBudget is next open on your
computer" (already turned down on 10-27, #185: longer, and a promise of when).

## The phone's feedback beside Accounts, and Send feedback… (owner, 2026-10-30)

"There is no feedback method in the phone app." There was one, Report a problem…, as
the last line of Budget under every bill, where it went unseen. Asked where it should
be, the owner chose **a speech-bubble button beside Accounts** at the top of Budget, in
sight whenever Budget is open; the line at the foot goes, and Recent problems, while
there are any, is the last line instead, its page with **Send feedback…** beside Copy
all. Asked what it should say, they chose **Send feedback…**, on the phone and the
computer alike (Санал хүсэлт илгээх…), since the form takes an idea or a question as
well as a fault. The problem screens at the phone's start keep their line, with the new
words. *Rejected:* a line under Save on the Ledger tab (that screen was just fitted to
a 360 × 780 phone), both places, and keeping "Report a problem…".

## A row's memo is whole (owner, 2026-11-02, #340)

On the ledger page: "I don't know how to show the memo. I want to be able to show the
memo on this screen." A memo was already the gray line under the payee, but one line, cut
with "…" at the end of the Payee column, and only Edit showed the rest. Offered three
ways, the owner chose **wrapping under the payee**: the gray line takes as many lines as
it needs, with no click and no setting, and a row is 52 tall until a memo needs more. A
split's shares and an exchange's note are on that line, so they wrap too. The date,
amount and balance stay level with the payee, at the top of a taller row. From the budget
review: a "not cleared" note follows the memo's last word rather than sitting beside it,
where it had squeezed a long memo to a few letters a line, and a split's share keeps its
amount on the same line as its name. A row with no gray line has no memo: when the bank
gives one description it goes in Payee, which still ends in "…". *Rejected:*
a Memo column in Settings, like Source (it takes room from Payee on every row and still
cuts long ones), and the whole memo only once a row is clicked.

## A date stays where it's typed (owner, 2026-11-02, #342)

On 11.02 the owner put a monthly bill on 11.01 and the app moved it to 12.01 ("If I say
11/01 and it's in the past, I still want it there").

- **In the form.** A due date is never moved on. With no year it's this year's, unless
  that is more than nine months back, the rule a row's date already follows: `01.05`
  typed on 12.28 is next week. Rejected: moving a monthly bill to its next time round,
  and a once-only one to next year, which is what the form did. So `01.15` typed in
  September is last January's, and the row says so; a coming January is typed with
  its year. The phone's calendar can pick a day gone by too.
- **On Budget.** A plan's first bill, or one on or after the day it was made, stays in the
  plan's first period, whichever pay came before it. The 2026-10-24 rule stays for the rest: a bill counts in the month
  of the last payday on or before it. Without this, a bill was skipped when that payday
  came before the plan's first month, including one still ahead this month.
- **A month's amount stays what a month sets aside.** With a pay on the 25th, a bill typed
  for 11.01 has November find two bills, since November's pay also covers 12.01. **Assign
  what's planned** asks for both, and **Set aside each month** still says one.
- **In the forecast.** The bill is scheduled on the date typed, already overdue, with the
  next one beside it, as for any bill not yet confirmed, and Undo takes both. Only saving
  does this, where the date is known to be typed: the bill sweep never makes a bill from
  a day gone by, and a plan's start stays the day it was made. Rejected, by the code
  review: starting the plan on that date and having the sweep infer it, which brought back
  paid bills and made stale ones. A date kept through a new amount wasn't typed, so nothing
  from before it is asked for; an overdue bill a new amount replaces stays on its date, at
  the new amount.
- A bill dated in a month before this one is scheduled on its date, overdue, and only that
  bill: nothing between it and the next. That month's page doesn't ask for it, since the
  plan begins this month, and this month asks for the next bill. Once it's paid there, a
  repeating bill's minus is added to the bill after it; a once-only one is asked for once.
- **On these dates** keeps a date gone by this month; one from an earlier month is next
  year's, or a list typed in November would schedule May's.
- The row says all its last period has to find. (**Set aside each month**, which said the
  usual, went on 2026-12-24.)

## A bill twice a month (owner, 2026-11-02, #351)

The owner asked why a payday could come twice a month when a bill couldn't. There was no
good reason: this ADR said "On these dates: 01, 15" covered it, but that field needs a
month and a day, and its dates come once a year, so the only way was to type 24 dates.

- **How often has Twice a month**, between Every 2 weeks and Every month, on the computer
  and the phone. Chosen over fixing On these dates: a thing people do every month
  shouldn't be typed as a list.
- **Two boxes in the words pay already uses**: "On the [1] and the [15]", in place of the
  date, empty until typed. The phone asks **First day** and **Second day**. Either order;
  the same day twice, or a number that isn't a day of a month, isn't a bill twice a month,
  so Save asks again.
- **Amount due is each bill's.** ₮500,000 on the 1st and the 15th is ₮1,000,000 a month.
- **A day a short month doesn't have** lands on its last day, and two that meet there are
  one bill that month, as with pay.
- **Its first bill is the first of the days this month**, so a day gone by stays there,
  overdue (see "A date stays where it's typed"), and with both gone by both do: made on
  the 20th, the 1st and the 15th are each scheduled. Opened again with the same days, it
  keeps that first date and the day it was made. Other days typed on a bill already twice
  a month come from today on, since this month's bills were the old days'.
- **A row names the bill still to pay.** With the 1st paid and the 15th not, it reads
  "due 11.15", with no "paid"; "paid" comes when both are. Any period holding several bills
  reads this way, a weekly bill's too, and so does the phone's Bills list.
- **A bill paid well ahead is recognised.** The bills are close, so nearest-date matching
  stops about a week out. Once the bill before is settled, a row in the category since then
  is this one's (the owner's rule of 2026-10-21), so paying the 15th on the 5th's payday is
  asked about as usual. Twice a month only, so other bills match as they always have.
- **The weekend rule and Ends** work as for Every month.
- **One payment for both still asks for both.** ₮1,000,000 paid on the 1st and taken as two
  bills is ₮1,000,000 out of October, so October asks for ₮1,000,000 and the row says paid.
  It asked for ₮500,000, and assigning that left Left at −₮500,000 (owner, 2026-11-02:
  "let's fix it"). A bill paid ahead inside the period stays in the period's ask, for any
  repeat; "No bill this time" still leaves it. Nothing new is saved: a row taken as a
  bill paid already lists the bills that went with it ([billPaidKey]), so marks already in
  a ledger read the same way. A bill paid ahead into a later period is as it was.
- Two a weekend rule brings together are one bill too.
- **It can start later** (owner, 2026-11-02: "We should be able to set a start date",
  #356; built 0.88.0). A **Starts** row under the two days, on the computer and the
  phone, says **This month** while empty, and empty keeps the rule above. A date typed
  there makes the first bill the first of the two days on or after it: made on 11.20
  with the 1st and the 15th and Starts 12.01, November has neither bill, nothing is
  overdue, and November saves toward 12.01's as it would for a monthly bill due then. A day between the two (12.03) starts at the next (12.15), and the
  date saved is that bill, so the row opened again shows 12.15, and beside Starts a line
  says "First bill 12.15" before Save. Opened again, Starts shows the first bill; left
  as it is with other days, they come from that bill or today, whichever is later;
  emptied while that bill is still ahead, it starts this month, as the field says. A
  bill whose first date has gone by keeps it. A date typed for Every month carries over
  as the start when Twice a month is picked, unless it has gone by (an old bill's first
  date would bring back months of overdue bills); Starts is a field of its own, so a
  look at Twice a month leaves the other repeats' date as it was.
- **Warn, don't block, for bills before today** (budget review): while a new or changed
  start puts bills before today, Starts says so with real numbers: "2 bills, 11.01 to
  11.15, are before today, so they show as overdue: ₮1,000,000 in all." Empty on the
  20th says it too, since this month's two have gone by. Nothing is said on a bill
  opened again whose first date was already there: those bills were seen to.
  Regular income's twice a month has no Starts: its paydays start with its days.
  Nothing new is saved: the start is the bill's first date, which it always had.
- Schema v24 adds `month_days`, empty on every plan already there. A computer not yet
  updated writes rows without a column added since; those are read as empty, for any
  column, so it can't look as if both computers changed a row (code review).


## A paycheck filed elsewhere stops being one (2026-11-03, #358)

Owner, 2026-11-02: "After I initially choose a category, I can't later choose new category
for that transaction." Filing a row under a pay ties the row to that pay, and the row reads
by the pay's name while it's tied. Nothing untied it, so a new category was saved, the
popup said so, and the row still read "Income · Loveland Solutions".

- **Any category picked for a paycheck lets the pay go**, by the row's Category list, the
  bar's Categorize or Edit, reconciled or not. Plain Income counts: it's the same category
  and a different row. One undo for all of it.
- **A payday the row stood for that's still ahead is expected again**, or the forecast
  would stay a paycheck short. One gone by stays gone: it's what Undo is for, and nothing
  waits on it.
- A payday still scheduled stays its pay's: it is the pay, and letting go would schedule a
  second one.
- A choice that fails now says so. It used to fail without a word.

### New category in a row's own list (owner, 2026-11-03, #358)

"I can change the category, but I can't create a new category from the dropdown." The rule
from 2026-10-22, that **New category** is always at the top of the list, reached the entry
row and not the list on a row already in. It's there now, in the row's Category list and
the bar's Categorize, over a line, with a plus. It opens the same window as from the entry
row, with the row's currency and Paid from the row's account, and Add files the row in it.
The category and the filing are one undo each, as from the entry row. The keys start on the
first choice under it. Move to's list has none. Split stays out of these lists: a row
becomes a split in Edit.

## Skip a bill from the Budget page (owner, 2026-11-03, #357)

Owner, 2026-11-02: "I need to be able to skip a bill if needed." The only way was **No bill
this time** on a bill's scheduled row in the ledger: nothing on the Budget page, and a bill
further ahead has no row to click. Of three sketches the owner picked the first, and any
bill ahead, on the computer only.

- **Skip this bill on the bill's Budget line**, on the row the pointer is on, as a row says
  Move money beside its Left. It's a repeating bill's, while this period's isn't paid and
  the period on screen isn't over. Rejected: a button in the bill's Edit (a click further,
  though nothing new on the page), and each line of the forecast's bill list (only on an
  account's page, away from the budget).
- **Any bill ahead, by the period arrows.** Go to January and skip January's. A bill that far
  off has no row, so its date is kept as a setting (`bill.skipped.day.<category>.<date>`), and
  scheduling, the forecast and Budget all pass over it. Rejected: only the bill due next.
- **The month says so, and it can be undone later:** "No bill on 11.20 · Bring it back" on a
  line of its own under the plan, so a twice-a-month bill can have two. Undo goes when the
  app closes and a skip may be months away, so this lasts. A bill brought back comes on its
  own date: overdue if that has passed, beside a later bill if one has taken its place. It
  also shows for one skipped in the ledger.
- **The popup says only what's there.** "Its ₮41,500 stays for the one due 12.15" takes what
  the category has left; with nothing set aside, or further ahead, "No Mobicom bill on 11.15.
  The next one is due 12.15."
- **The phone stays as it is:** it records and checks, and shows the new date once the
  computer has saved it.
- **A skipped month asks nothing** (owner, 2026-11-03, asked after the budget review: "You
  skip November's ₮20,000 Netflix… Should November ask for nothing instead?" Yes). The next
  bill is saved for from the period after the skipped one, so it asks its usual amount and
  isn't "short"; what was already set aside still counts toward it. Rejected: November and
  December each asking half, as a new bill spreads, which freed only half of the tight month.
  On that month the line says no "on track": there's nothing to be on track with.

Settled in the two reviews:

- **Skipped, then paid after all:** a payment in the bill's category nearest a skipped bill,
  tied to no bill, is that bill, and the skip is over (the owner's rule that any payment in
  a bill's category pays it). Otherwise the next bill counted the money that had left.
- **Money waiting for a bill not yet paid is that bill's**, not the next one's: skipping
  December while November's bill is still to pay doesn't make January look covered.
- **Skip this bill is offered only on the bill's own period**, so it can't be clicked twice
  into skipping the next one too, and a bill due later is skipped from its page.
- **Bring it back schedules the bill anew**, at the plan's amount and account as they are
  now, rather than bringing back a row that may hold old ones.
- Skip finds the bill's row by the bill it was scheduled for, so a row whose date was moved
  is still that bill, and the setting keeps the bill's own date. A later bill confirmed
  early, across a skipped one, is the later one. "Did this pay 2 bills?" names the bills it
  really pays. The ledger's No bill this time says money stays only when some is there.

Leftovers settled (#363, no new question to the owner):

- **A skipped bill isn't the bill after.** A payment made past a skipped date is still the
  overdue bill's, so "Paid on 10.13?" finds it; and a phone's new bill names the next date
  that isn't skipped.
- **A bill still waiting from a month that's over can be skipped on that month's page**, while
  its row is in the ledger. A month with nothing waiting offers nothing to skip.
- **A card's or loan's payment says the balance is still owed:** "No payment on 11.20. The
  balance is still owed" on the line, and "No Visa card payment on 11.20. The balance is still
  owed. The next one is due 12.20." in the popup, which doesn't say what stays set aside.
  The Mongolian waits on Tanan (#90).
- **Two computers combining** (#363's last two): a bill skipped on one before it had a row,
  while the other scheduled its row, ends skipped on both: the skip is the person's decision,
  so the row is put away as a skip of a row does it. A category made on both under two ids (one a
  phone made, taken in by both) keeps its skipped bills, which name the category by id.
  Nothing new is asked or said (`_skipScheduled`, `_skipNames` in `domain/combine.dart`).

## Amounts group in thousands as they're typed (owner, 2026-10-28, #324)

Owner: "There are big numbers when you're working with tugriks. We need automatic commas
every three digits." Amounts shown were grouped and the phone's pad grouped as it was
typed, but a salary typed on the computer read `2500000` until it was saved.

- **Every money field groups as it's typed** (`GroupedAmount`): a row's amount and its
  split lines and other currency, Assigned, Move money, a category's plan, setup's opening
  balance, regular income, a new account's balance, reconcile, import's balance, a goal,
  savings' month and a debt's payment, and the phone's New category. Not a rate, a day or
  a count, which aren't money.
- **Commas only, as the app shows amounts**, for every currency and in both languages.
  Digits after the point aren't grouped. A sum is grouped number by number:
  `12,000+8,500`.
- **The caret stays after the digit it was after.** Backspace on a comma takes the digit
  before it and Delete the one after, since a comma alone would only come back.
- **A paste is read as import reads a bank's cell:** `1.250.000`, `1 250,50` and
  `(64,210.50)` come in as the amount they say. A paste against digits already there is
  part of that number, and a sum is left for the field to work out.
- A comma typed by hand anywhere else goes: `12,5` reads as 125, as it always has, and
  now the field shows it (#382).

Settled in the two reviews:

- **A pasted `+` stays:** it makes a row money in, so `+125,000.00 ₮` from a bank's app is
  a refund, not a second purchase.
- **One point and three digits pasted is a point**, as it would be typed: `12.345` in
  dollars isn't twelve thousand. Import's rule reads it as thousands, which suits a column
  of bank cells, not a single paste. Two points (`1.250.000`) are still thousands.
- **A row opened to fix it shows its amount grouped** (`editableAmount`), so a key and
  Backspace leave it unchanged and a click away still closes it.
- A paste after a sign already typed is part of that number; `төгрөг` after a pasted
  amount is read as `төг` was.


## Import beside Add (owner, 2026-11-07, #384)

Owner: "Import should be a prominent button on the same row as the 'Add +' transaction
button." A bank file is the other way rows come in, so it stands next to typing one.

- **Import transactions… sits in the register's tab row, beside Add**, a filled button
  with a file icon. Add stays last: it's the first action of the two.
- **It's blue, not Add's green** (owner, on seeing it drawn as Add is: "Let's make it a
  different positive color and make it say 'Import Transactions…'"). Blue is already
  the color of what's still to come in — a scheduled bill's Confirm, the chosen tab —
  and gold is kept for what's done. The label follows the app's sentence case:
  **Import transactions…**; in Mongolian **Гүйлгээ оруулах…** (was "Файлаас
  оруулах…"), for Tanan's pass (#90).
- **The balance header's Import… is gone**: one button, one place. Reconcile stays in
  the header, by the reconciled line it checks.
- **A cash account still has no Import** (no bank file), and **All accounts has none**:
  a file is imported into one account (offer a thing only while there's something
  for it).
- **The row settled as tabs · Import transactions… · Manually add a transaction ·
  search** (owner, 2026-11-07, on seeing the buttons: "Let's move the search field to
  the very right, and let's rename the 'Add' button to 'Manually Add a Transaction'").
  Add says what it does now that it stands beside Import; in Mongolian **Гүйлгээ
  гараар нэмэх**, for Tanan's pass (#90). The search box keeps its place in the tab
  row, beside what it narrows (2026-09-30), just at the row's end.

## The filters are buttons, each in its own color (owner, 2026-11-07, #390)

Owner, on the register's tab row: "Let's make this section more intuitive. Maybe change
them into buttons of different colors." The design committee (layout, words, flow, and a
first-time reader) was run on the row and agreed the trouble was not which colors the
filters were, but that they were not drawn as controls at all: `Mid.ink3`, the palette's
quietest ink — the same gray as the empty-register sentence — with no box and no border,
28 points tall beside two filled 36-point buttons. The first-time reader: "in this app I
have just learned that a thing you press is filled solid. So at first I did not think I
could click them at all." The chosen tab's `blueWash` is blue at 10% alpha, about 4% off
the page by day.

Three ways were drawn (https://claude.ai/artifact/BT5swwqerQAtmDzRg4pFYb): **A**, the
app's own `_Segmented` from a category's Edit, one outline around the set; **B**, the
same switch with the chosen position lifted; **C**, four colors. The owner chose **C**,
having been shown that every hue in the palette already has a job.

- **Each filter is a button in its own color**, always boxed: 32 tall, radius 8, 1px
  border, the label and the count in that color. **All** takes the page's quieter ink,
  **Uncleared** blue, **Scheduled** gold, **Not categorized** coral (`_Tab.hue` in
  `ui/register.dart`).
- **The one you're on fills deeper** (0.22 against 0.10), outlines in full color and
  sets its label in 600. Hover is 0.16. Color alone never says which is chosen, so the
  fill and the outline do it too.
- **This narrows "Gold is an accent" (2026-10-09) rather than undoing it.** A scheduled
  *row* is still gray dashes with a blue Confirm, and the reconciled diamond keeps gold.
  What changed is that the Scheduled *filter* now wears gold. `schemes_test.dart`'s list
  of files allowed to use `Mid.gold` gains `register.dart`.
- **The closable Cleared and Reconciled tab keeps the plain ink chip** and leads with its
  own `StatusGlyph`, so gold still says "done" on the diamond while Scheduled wears gold
  beside it. Decided along the owner's lines, not asked.
- **Known, and told to the owner:** by day gold is `#866100`, so the Scheduled button
  reads brown-olive — the cast the owner objected to in October. At night it is the
  coins' `#F2BD4B`. The owner's own Mac is on the night colors.
- **The words are unchanged.** English "Uncleared" against Mongolian `Хүлээгдэж буй`
  ("pending", the banks' own word) was put to the owner with "Not cleared" and "Pending"
  as alternatives; the owner kept **Uncleared**.
- **Not built here, built later (0.83.2, #389):** a row added while a filter tab won't
  list it (Cleared and Reconciled always; Scheduled unless dated ahead; the others when
  it's dated ahead, and Not categorized unless it lands there) says "not in this view"
  in its toast, as a search does.

## The forecast's chart does the talking (owner, 2026-11-08, #392)

Owner, on the Forecast card: "What can we do to make this nicer to look at and more
intuitive to understand?" Then, on the first mockups: "Less is more. Too much
information gives the user target confusion"; "The little 1 pixel forecast line is
wimpy, can we get something that looks nicer?"; and the one that settled it: **"I don't
need you to use language so much. Use the chart to explain."**

The card was not merely plain, it contradicted itself. On the owner's own ledger the
balance ran ₮5,418,682 → ₮4,292,432, ending about where it started, while the picture
read as a long high flat line finishing strong: the ₮5,600,000 of bills due on the last
day were drawn in the final pixel column, beneath a green rule sitting on the chart's
own border. The first-time reader took that drop for the edge of the box, expected to
finish near ₮9,892,432, and said so: "a short drop at the very right edge, right on the
border line, with no number on it; I took it for the edge of the box, not money
leaving." They also read `₮0`, which sat in the right gutter beside the line's end, as
"you end with nothing", and could not place `₮7,100,000` against the picture at all.

Twelve cards were drawn over five passes
(https://claude.ai/artifact/WE2sCAsfJXvxUrvCuzs8N5). **A** fixed the chart and left
every word alone. **B** added a sentence for a headline ("Down to ₮3,918,682 on 11.16,
then back up"), **C** unfolded the bill list inside the card. **D** and **E** cut marks
and thickened the line. The owner rejected the sentence headline outright — the card is
not to narrate what it can draw — and the third pass (**F**, **G**) dropped it, giving
the space to the chart and setting the figures at their own points. **J**, **K** and
**L** then drew the same data three ways; the owner chose **K**.

- **The chart is framed on the money that moves.** The floor is the low and the ceiling
  the high; `_ChartGeometry._lo` no longer clamps to zero. **₮0 and its coral fill are
  drawn only when ₮0 falls inside that band**, and never pull the band toward
  themselves. A **minimum band of a quarter of the high** keeps a month whose money
  barely moves from being drawn as a canyon. A credit account keeps its ₮0 line always:
  there it is the paid-off mark, not a cliff, and it is never coral (rule 2 stands).
  What keeps the two states one chart is that the shape rule never changes — the dip
  always touches the floor, the peak the ceiling, in the same blue at the same weight.
- **The time axis runs 8% past the end date**, at least one day, so the last day's step
  is drawn in full with a short flat run after it, and the end date's label sits under
  the 92% mark.
- **Events that land on the same day are spread over a few pixels.** The dip to
  ₮3,918,682 and the income that followed it the same day were a zero-width spike with
  a dot stuck on it; as a notch it can be seen and aimed at, and it is truer — they
  happened in some order during that day.
- **The events come off the line onto a rail beneath the plot**: one tick for each bill
  in the app's quiet ink, the income's in green above the rail. The chart stops being a
  wire with dots stuck to it and becomes two layers, the shape above and its causes
  below.
- **The line is 2.5px**, step corners rounded, in the palette's blue over a soft glow
  of the same blue, and a wash beneath that carries weight near the line and fades out.
  The owner on the old one: "wimpy". (This line first claimed a light-to-deep gradient
  along the stroke; the code set two stops of one colour, so there never was one. Hard
  hexes would take the stroke out of the palette, so the claim went rather than the
  code, 0.78.1.)
- **No headline sentence.** The low is drawn large at the dip itself, and the **end
  balance is named where you land** — the figure the card never said, and the one whose
  absence frightened the first-time reader.
- **Cut from the chart:** the start ring's amount (it is the Working balance, an inch to
  its left), the low's second tag (the big figure at the dip is the only one), the `₮0`
  label whenever ₮0 is out of band, and **both green vertical rules** — the one at the
  right edge sat on the chart's own border and read as a frame, not a fact.
- **The range is a segmented control, not a dropdown** (owner: "Let's also make the
  forecast time range a little more standard. I don't think a dropdown makes sense
  here"): **To income · 30 days · 90 days · 1 year**, the one you are on filled. **No
  colors**: these are lengths of time, not kinds of thing, so a color each would be
  noise — this does not reach into the filters' colors above. The owner chose the
  four-button row over one keeping all six ranges, so **60 days and 6 months go**.
- **"Until your income on 12.01" is gone with it.** The filled button says which range
  and the chart's end date says where it stops; the sentence said both again and made
  12.01 look like a second income competing with the green step at 11.16.
- **A tooltip on an ⓘ beside the word Forecast**, on hover and on focus, the owner's own
  words after three passes: "The forecast shows your financial short-term future if the
  budget is followed. It puts scheduled bills and income on a timeline." / "It starts
  with today's working balance. You can change how far ahead it looks with the buttons
  above." Each sentence is its own string in both `.arb` files. This is the only place
  on the card where language lives, which is what lets the rest stay quiet. Rejected on
  the way: a longer version naming the budget's daily spending and the bills expected
  before they are entered — "if the budget is followed" carries both in five words.
- **"Timeframe" was asked about and not used** (owner: "Can you think of a better word
  than timeframe?"). The plain phrase is **how far ahead**, which the span's own tooltip
  already used; it names no control, so nothing has to be kept in sync. **Range** is the
  noun if one is ever needed. Not "period" (it collides with pay period) or "span" (a
  code word).
- **The line under the chart is the key to the rail:** `4 bills −₮7,100,000 · 1 income
  +₮5,973,750`. The owner, on seeing five ticks: "'4 bills' isn't correct when one of
  them is income." One umbrella count was rejected — **transactions** is the app's word
  for rows that have happened ("Manually add a transaction"), and a single count of five
  would have to carry either the bills-only total or a net figure nobody says aloud.
  **Scheduled**, the register's own filter name, would fight the existing "N of them
  expected" tail, since some of those rows are the budget's expectation and not
  scheduled at all. If one word is ever wanted, it is **coming up**.
- **The forecast's income tag moved off the chart** onto that line, so one fewer label
  floats over the plot.
- **Not built, and filed instead:** forecast dots that land close together cannot all be
  clicked, only the one laid out last (#393); the bills line is not reachable by Tab and
  opening it takes focus from the register (#394); and this ADR's older line that the
  dots do nothing during a reconcile, against the app's coral "Finish reconciling first"
  (#395).

### What the reviews found afterwards (0.78.1)

The two review passes came back after the merge, so these are corrections to the section
above rather than part of its first draft.

- **The chart takes the width the balances don't** (owner, 2026-11-08: "I want the chart
  to dynamically take up the rest of the header space to the right of the Cleared,
  Uncleared, working figures"). It was pinned at 440 with the balances given everything
  else, so a wide window bought the chart nothing and left dead space in the middle. The
  balances now take what their own figures need and the chart takes the rest.
- **₮0 is forced into the frame whenever the account is short.** Framing on the money
  that moves means an account under water the whole time has no ₮0 in its own range, so
  the zero line, the coral fill and the coral half of the stroke all went: a drowning
  account drew exactly like a healthy one. A golden holds that state now.
- **A balance that lands on exactly ₮0 is coral.** `buildForecast` has counted zero as
  short since 2026-10-05; the painter was colouring by "below zero", so the card said
  you were fine on the day you ran out.
- **The dip's date always shows**, and the figure can no longer be dropped. The date was
  suppressed within 52px of either end — which in **To income** is where the dip usually
  is — and the figure drew nothing at all when no spot fitted. With no sentence left to
  carry them, those two are the whole answer, so the ends of the date band give way to
  the dip instead.
- **Same-day spreading is never wider than a day.** At a year a day is about a pixel, so
  a fixed spread moved an event two days sideways, the line doubled back and the wash
  folded over itself.
- **The dip's figure, ring and date are found by date, not by amount.** The same balance
  can come round twice, and since #179 the low is often one of the budget's spending
  steps, which aren't spread.
- **A length is always filled.** With no payday ahead — every card, wallet and savings
  account, and a new ledger — the pay-period button is dropped and the forecast falls
  back to 30 days, so that is the one shown as chosen.
- **The ⓘ is a focus stop** and carries its sentences as its own label: a `WidgetSpan`
  tooltip reaches a screen reader as one placeholder character.
- Smaller: ₮0 was printed at both ends of a paid-off card; the ₮0 label could paint
  above the plot onto the bills line; the late note began with a dangling "·" left from
  when it trailed the title; a scheduled row of exactly ₮0 made the key line empty.

## Money In, Money Out, Transfer (owner, 2026-11-09, #400)

The forecast's key line sorted every row by its sign alone, so a standing ₮500,000 into
the household's own savings was counted among the bills, and taking some of it back out
again was counted as money in. The first-time reader on the old wording: "I would count
four bills and start looking for which bill is ₮500,000" — when nobody is owed it and
the money is still theirs. The reverse month is worse: ₮400,000 drawn out of Khan
Savings read as `1 income +₮400,000`, and "I would think my pay arrived small... Really
I am poorer, not richer."

The owner first proposed **credit and debit** for the two sides. Both experts advised
against it, and the deciding reason was Mongolian: **кредит is a loan**, so
`1 кредит +₮5,973,750` reads as one loan of ₮5.97m, the opposite of money you own. In
English the first-time reader takes "debit" from their debit card, so "4 debits" reads
as four card payments already made, and "credit" reads as borrowing: "the signs do the
work; the words fight them". Their bank app shows **зарлага** and **орлого**, which is
what the Mongolian uses now. It also collided with the sidebar's **Credit** heading over
the card accounts — "two opposite meanings of one word on one screen" — and it would not
have fixed anything, since one word would still have covered a salary, a drawdown and a
refund. **In / out** alone was rejected too: "no In/Out columns" is the first recorded
owner correction.

What both experts recommended instead, and what the owner then chose: don't rename the
pair, **split the bucket**.

- **The line is `Money out −₮7,100,000 · Transfer −₮2,000,000 · Money in +₮5,973,750`**,
  each part shown only while there is something for it. Most months there is no
  scheduled transfer and the line is two parts, as before.
- **The sign says the direction**, as everywhere else in the app, so one word does both
  ways of a transfer.
- **Transfer** is the word the register already prints on that row and the word the
  unfolded list shows beside the other account's name: the key names what you will read
  when you click it.
- **Paying a card off is Money out, not a Transfer** (owner, 2026-11-09). It is money
  gone, settling what the bank is owed, and a household looks for it among its bills;
  moving money to savings is different because you still have it. A transfer row knows
  only the other account's name, so `buildForecast` takes `owedAccounts`, the names of
  the accounts that are owed, which the ledger screen already has.
- **A card's own forecast does not split at all.** Every side of a card is a transfer,
  so splitting there would have emptied the charges and payments the card already says.
- **The split reaches `billTotal` and `billCount`**, not just the key line, so the
  no-chart sentences (`planBillsBefore`) cannot keep calling a savings transfer a bill
  and disagree with the line above them.
- **No counts on the line.** "4 money out" is not English, and the rail's ticks are
  countable where they stand. Reversible if the owner wants them back.
- Still open, not built: whether a transfer's tick should be drawn apart from the others
  — a hollow tick against the filled ones is the cheapest honest move, no new colour.

## Custom…, the day the forecast runs to (owner, 2026-11-08, #397)

Owner, with the row of buttons: "Let's make it a genuine line chart with preset choices
and a custom option with a date picker"; "I want them to be able to choose a date."

The row of lengths ends with **Custom…**, which opens the app's own calendar. A day
clicked redraws the forecast to that day.

- **It is the fifth button, not a sixth preset.** The presets answer a month, a quarter,
  a year. What they cannot answer is a date a household already has in mind: the Tsagaan
  Sar savings decided in the autumn, a term's school fees, the winter coal bought in
  summer. A preset at 120 or 180 days would still be someone else's guess at those.
- **The chosen day's button says the date**, `2027.03.14`, and Custom… goes until the
  day is changed. The filled button has to name the range drawn, and that is the range.
  The date is the YYYY.MM.DD every row already uses: a month spelled out is a different
  length in each language and would push the row off the card.
- **The calendar is the register's**, not a second one written for the card. It gained
  a first and a last day a caller can offer, and a switch for the line about scheduling
  a transaction, which means nothing here.
- **Tomorrow at the earliest, two years at the latest.** Today has nothing ahead left in
  it. Past two years, the paydays and bills a forecast projects run out before the end
  does, and the line would flatten into a lie. Days outside that are dimmed, as days
  after today already are on a statement date.
- **A day that has gone by reads as none picked** — the day itself still draws, since it
  is the day the whole choice was made for — and the forecast falls back to 30
  days with that button filled — the same fallback a pay period with no payday ahead
  gets. A date chosen in November is still stored in March; redrawing backwards, or
  silently clearing what the person chose, are both worse than falling back.
- **The day is one choice for every account**, kept beside `forecast.span` as
  `forecast.customEnd`, and like it, it is this computer's own: a view, not money, so
  two computers that each picked a day keep their own and nobody is asked.
- **The coral line above the chart never jumps to a picked day.** "Runs out on 11.20"
  picks the shortest *length* that reaches the trouble; landing on a date someone chose
  in another month would not be the shortest anything.
- **A dated button that isn't the one drawn goes back to its day in one click.** Pick a
  day, then click 30 days: the fifth button still says the date. Clicking it used to
  reopen the calendar and ask the person to find the same day again, while its four
  neighbours all select in one click. It selects now; only the button already drawn
  reopens the calendar.
- **The bill list carries the year once the range crosses one.** At more than a year the
  list has two 02.16s in it, telling apart only by the balance beside them, so each date
  there (and the "Through …" header) says its year. Under a year nothing changes.
- **The chart's dots are keyed by the whole date**, not `MM.DD`: two children of one
  layout can't share a key, and a range longer than a year gives a monthly bill the same
  month-day twice.
- **The calendar hangs off the whole row, not off the button.** The row shrinks to fit
  when Mongolian's longer words need it, and a popup anchored inside that shrink is
  drawn scaled down with it.
- Not addressed here: at a year the rail is already a comb, and #393 (dots that land
  close together cannot all be clicked) covers a custom range the same way. Also filed
  from the two reviews: #408 (nothing says where the projection stops being knowledge),
  #409 (the two-year limit), #410 (money in on the chosen last day is counted as
  landed), #411 (the forecast is worked out on every rebuild) and #412 (the calendar
  pages one month per click).

## The chart has one hover owner and one focus stop (2026-11-09, #393, #394, #395)

Three findings from the flow review of #392, decided along the lines the owner has
already given rather than asked back.

- **The nearest event owns the space around it.** A hover target each meant that on a
  90-day or year span two bills a day or two apart overlapped, and only the one laid
  out last could be reached: the earlier ones weren't fiddly, they were unhittable. One
  owner now covers the plot and the rail and snaps to the nearest event by x. Nearest
  wins rather than paint order, there is no cut-off — every point across the chart
  belongs to some event — and the strip past the last one belongs to the payday sitting
  in the right gutter.
- **The card is placed once, and stays inside the chart.** Each event used to anchor its
  own card and guess; the last day's sat at x = w and hung off the end. The owner places
  it and clamps it to the chart's own width, so it stays over the thing it describes
  instead of across the register's search box. A thin line from the top of the plot down
  to the event's tick says which event the card speaks for: clamped, the card can sit
  well away from it, and at a year the ticks are about a pixel apart.
- **One focus stop for the whole chart, not one per event.** The number of events
  changes with the range, so a stop each would move the Tab order under the person.
  Tab lands on the first event — the card is the focus state — and ← → walk them, Enter
  opens the one it is on, Esc puts the card away without leaving the chart.
- **The bill count line is a focus stop too.** It was a bare `GestureDetector`, so half
  the card was mouse-only. Once it is a real stop, Esc after opening the list from the
  keyboard comes back to the line and Esc after opening it with the mouse goes back to
  the register, because what held focus at the moment it opened is already the right
  answer — the behaviour ADR 0004 asked for, which was unreachable before.
- **While a reconcile is open the forecast offers no clicks at all.** It used to show a
  coral failure card saying "Finish or cancel the reconcile first". Coral is for
  something wrong, and nothing is wrong — the person clicked a thing that has no job
  right now, because the register hides scheduled rows while reconciling. So the pointer
  cursor, the row opening and the bill lines' clicks are all withheld, while the chart
  still reads, its cards still show and the bill list still unfolds. Nothing is taken
  away that there was anything for, so nothing needs reporting, and the string is gone.
  This replaces the earlier note here that the dots simply "do nothing" while
  reconciling: they did something, and it was a failure message.
- Still open from these reviews: #398 (the card says nothing about what the budget plans
  to spend), #408, #409, #411, #412 and #413. #410 is answered and built: see "Money due
  on a day picked with Custom… hasn't arrived" below.

## Money due on a day picked with Custom… hasn't arrived (owner, 2026-11-09, #410)

Owner, answering the question from the budget-app review of #397: "leave it out, the way
a pay period already does. Money due on the day picked with Custom… is not counted as
arrived, so the balance the chart names for that day is the cautious one — what the
household would have if the money hasn't landed yet. Extending the range by a day shows
it arriving."

A pay period has always held back money in on its last day: the paycheck that ends it
may land after the bills do. A fixed length did not, and did not need to — nobody reads
day 30 of a 30-day look as a deadline. A day the person picked is different, and the
reason it was picked is the reason: something has to be paid that day. A salary due the
same morning was counted as received, so the balance the chart named for the day could
be a whole paycheck higher than what the household would actually have when it paid.

- **A chosen last day is held back; a fixed length is not.** `buildForecast` takes
  `untilChosen` beside `until`, true only when Custom… has a day picked (with no day
  picked it looks 30 days ahead, and that end is nobody's deadline). Money in dated that
  last day — a salary, a projected paycheck, a refund — drops out, exactly as on a pay
  period's last day. Bills on it count, as they always have.
- **A transfer on that day still counts**, on both sides. It is the household's own
  money moving, not money owed to it by somebody else, which is the rule the forecast
  already applies to late transfers.
- **Everything held back is named, past the end** (`Forecast.heldBack`). The bill list
  already closed with the paycheck a pay period stops at, below a rule and outside the
  balance; every row held back now closes it the same way, and they share one tick in
  the chart's right-hand gutter. The first try named only the next *scheduled* paycheck,
  which both reviews caught: the paychecks after the next are projected rows that exist
  nowhere else in the app, so a salary on the day someone picked three months out
  vanished from the chart, the rail and the list, and ₮2,500,000 simply stopped
  existing on that screen. A household acts on that figure — breaks a term deposit,
  moves the Tsagaan Sar savings — so money the forecast decides not to count has to
  still be money the person can see.
- **A line at the rule says why.** "Not counted: it may arrive after the bills go out."
  The list's header already names the last day ("Through 10.10"), so without it the same
  date carries two balances, told apart by a hairline — right arithmetic that still
  confuses. The chart itself stays wordless: this is in the list, which opens on a
  click, and it is the app's own reason, said once, where it is fixed.
- **The day's own bills can now leave the account short**, and that is the point: the
  shortfall says what the household would face if the salary is late on the day the fees
  are due. This is the cautious answer the owner asked for, not a new warning.
- **A card holds nothing back.** The span is one choice for every account, so a credit
  account gets the picked day too, and holding a payment back there would say the
  household owes more than it does. Owing is never a warning, so money arriving late on
  a card only ever helps — the rule the forecast already followed for a late payment.
- **A pay period that ends *at* its payday now holds that whole day back**, not just the
  paycheck. The old rule held back last-day money in only when the forecast ran on past
  the payday; ending on it, a refund dated that day still lifted the line. The budget-app
  review found it while checking the precedent this decision leans on. The app's own
  30-day fallback, when no payday is known at all, holds back nothing: like a length, it
  is nobody's deadline.

## Groceries reach the forecast, and the chart shows them (owner, 2026-11-10, #404, #398)

Owner, 2026-11-09: "We also need a way to visualize things on the ledger's forecast that
aren't bills per se. Things like groceries or things we'll spend over the month (gas,
household, etc). We need to make sure that the ledger understands the different
categories to be able to show that on the forecast, and if it can't, we make a new
budget type."

Two things were wrong, and they had to be fixed in order.

**The ledger didn't know which categories are spent.** `projectSpending` (#179) has
always taken a set amount out of its account a day at a time, but it counted a category
only when **What's left at month's end** was **Goes back to not assigned**. **Stays here**
is the default answer for every category, so ₮1,200,000 a month of groceries changed the
line by nothing. That question is about what *wasn't* spent; it says nothing about
whether the money goes out at all. Using it as the gate was the bug.

**Stays here** carries two unlike things. Groceries, gas and household are spent every
month and their leftovers merely carry; car repairs and the new fridge are built up over
months and deliberately not spent. The forecast must take the first and leave the second,
and nothing stored told them apart. Three ways were drawn for the owner — a third kind of
plan, one more question in the Edit, or going by what the category usually spends — and
they chose the second.

- **"This money is · Spent each month | Built up for something later"**, in a category's
  Edit under the amount, above the carry-over question (`CategoryPlan.spentEach`, schema
  v25). It defaults to spent each month, which most categories are. By pay period it
  reads "Spent each period". The two kinds of plan stay as they are and the Budget page
  is unchanged.
- **The forecast reads that answer and nothing else.** Carry-over no longer decides it.
- **The upgrade works the answer out from what's stored**, once, when the column appears:
  spent each period, except a category with a cap to stop at (**Up to** — money being
  built up by definition) and the Safety net, which are built up for later. Every plan
  keeps its amount, its dates, its carry-over answer and its cap. Nothing else about the
  owner's rows changes. Rejected: defaulting every category to spent each month, which
  would have had the Safety net draining the line the first time the app opened.
- **Beside Paid from, one line says what the answer does there**: what's left of it comes
  out of that account's forecast a day at a time, or it sits in the account until a bill
  or a row spends it. The line was already there for a spent-down category; now it says
  either thing, for either answer.
- **The phone doesn't ask.** Its New category page is unchanged, and a category it makes
  is spent each period, which is the right answer for nearly all of them; the computer
  can change it. A phone that doesn't send the answer is read the same way.

**The card then had to say so.** With the categories reaching it, the card's own
arithmetic stopped tying: ₮5,418,682 − ₮7,100,000 + ₮5,973,750 = ₮4,292,432 is what the
key line read, while the line ended near ₮2,442,432 with the groceries and transport in
it, and nothing on the card accounted for the difference. Custom… multiplied it — over a
year the unnamed part is twelve months of groceries. Two ways were drawn (a figure in the
key line, or a row per period in the bill list) and the owner picked a third that was
open on the issue: draw it, and name it.

- **A band on the chart.** Budgeted spending is spread over every day, so there is no one
  place on the line to point at — the gentle slope between bills *is* the spending, and
  nothing named it. The chart now draws, dashed, where the line would run if only the
  dated rows happened, and shades the gap between the two. The gap is the whole of what
  the budget plans to spend, and it widens as the month goes on, which is what spending
  a day at a time looks like. The frame grows to hold the dashed line, so it is never
  clipped. Either line can be the upper one — on a credit account the steps are what's
  owed, so budgeted spending takes the line *up* and the dated-rows-only line runs below
  it — so the band is what the two paths don't share, not one cut from the other.
- **Named inside itself, where it is widest**, so it cannot be read as a second scenario.
  A dashed line over shading is the shape every chart uses for "it might land anywhere in
  here", and the top edge is a balance the household will never have: it is where they buy
  no food all month. The label sits between the two lines (`₮1,219,355 to spend`), clear of
  the last stretch where the end balance already is, and is left out where the band is too
  thin to hold it — there the key line carries the figure alone.
- **Ordinary ink, no colour of its own.** Money out is ordinary ink with a minus (rule 2),
  and the logo's colours each already have a job on the chart: blue the line, coral a
  shortfall, green money in. Dashed says the thing no colour could: nothing up there is
  scheduled.
- **Its own whole part of the key line**: `Money out −₮2,790,200 · To spend −₮948,387 ·
  Money in +₮2,500,000`. No count, and no tick on the rail, because it has no date — the
  rail is the key to what happened on a day. `spendingTotal` was glued onto the bills line
  before #392 and removed there because gluing breaks Mongolian word order; it comes back
  as a message of its own. **Budgeted** was tried and dropped: it is a column header
  borrowed from other apps, and it isn't what the figure is — what's budgeted is ₮1,200,000
  a month, while ₮948,387 is the part of it falling inside this window. **To spend** says
  the thing hasn't happened yet, which is the whole difference between it and the two
  figures beside it. A card's line is a sentence rather than a key, so there the band's own
  label carries the figure.
- **The figures tie on paper.** `formatRounded` cut the part under a whole tugrik off
  instead of rounding, so the card's own sum could land ₮1 from the sum a person adds up —
  right arithmetic that still confuses, on the one card made for them to check. It rounds
  now.
- **A category's own period caps what the forecast takes.** A category that carries over
  holds what earlier periods left in it, and that money isn't this period's to spend: a
  household who had already spent all of October's groceries still had another month's
  worth taken off the line, out of what September left behind.
- **The ⓘ gains a sentence**, said only while there is a band to see: the shaded band is
  what your budget plans to spend, which has no date of its own.

**The bill list's Balance after ties too** (0.83.3, #398; a refinement of the owner's
call, not a new one): the budget's spending is a quiet line of its own between the bills
(**Day-to-day −₮480,000**, the date it runs to, the balance it leaves, nothing to open),
one for each stretch of it between two bills. Every balance in the list now follows from
the one above, and the last ties to the end balance. Rejected: showing balances from the
dated rows alone, which would have left the list's last balance short of the header's.
The chart's hover card for a bill still shows the balance with spending before it counted.

## The header stands forward: Working first, a live chart (owner, 2026-11-10, #421)

Owner: "The forecast. It's getting closer, but I don't love it. I want the entire top
header to be very intuitive to the user." The design committee read the header as it
stood. Nothing tied the chart's start to the Working figure beside it (the line began
40 px above it, past a rule; the first-time reader learned it from the ⓘ). The key line
sat above the plot, keyed the ticks below it, and read as a link sentence. "To spend
−₮948,387" and the band above the line were read as spare money, the opposite of what
they are. "2 not cleared yet" repeated the Uncleared (2) button under it.

Three sketches moved the same pieces about (A the small fix, B Working first with the
key under the rail, C the range buttons at the foot). The owner: **"These all look the
same. Can you make it pop? Look professional, amazing, interactive, sexy?"** Two live
sketches followed on the same canvas (https://claude.ai/artifact/DWYjNqVenxznVNXKt3cthe):
**D, Spotlight**, and **E, Three numbers** (the chart the full width of the card under
three large figures, about 100 px taller). The owner chose **D**, tried it in the app,
and kept it.

- **Working is first and largest** (42 px, 600), its name above it, with Cleared and
  Uncleared hung under it and Reconcile on the card's foot. The rule under the sum and
  the receipt order are gone: the answer no longer comes third.
- **"2 not cleared yet" is gone.** The Uncleared (2) button holds the count.
- **No rule between the halves**, and the line begins at a lit dot beside the Working
  figure, so the two are seen to be one number.
- **The card is lit from its top-left corner and lifted off the page** with a shadow. It
  is the page's one answer and the only card that stands forward.
- **The key is chips, each with a sample of its mark**: a tick, a shaded square with a
  ruled top, a green tick. **Pointing at a chip lights its part of the chart** (its ticks
  stand taller and the other side steps back; the band darkens). A click still opens the
  bill list. The resting underline went with the sentence.
- **"Everyday spending"** replaces "To spend" in the key, the owner's own phrase for it
  ("things we'll spend over the month"). "To spend" is how English says *available*.
  The band is **no longer labelled on the chart**: the chip carries its sample, its name
  and its figure. This undoes "named inside itself" and the same day's "always named".
- **The chips keep "Money out" and "Money in"** (owner, 2026-11-09). The sketch said
  "Bills" and "Income"; the owner's own words stayed.
- **"Lowest" is written before the dip's figure**, and the end balance is 15 px, 600, in
  full ink. With three figures on the line a first reader couldn't tell which was which.
  This narrows "words only for what the chart cannot show" by one word.
- **Any day can be read.** Moving over the chart draws a hairline, a dot on the line and
  that day's date and balance. Within 24 px of an event its card shows as before, so
  two bills a day apart are both still reachable; between events the pointer is reading
  a day, not a bill. This narrows "every point across the chart belongs to some event"
  (#393). A click still opens the nearest event from anywhere.
- **The range you're on is filled blue**, the colour of what you click. This narrows "no
  colors" on that row: still none per length, one for the choice.
- **The chart takes all the width the balances don't.** The balances sat in a `Flexible`
  beside the chart's `Expanded`, so each was offered half the card and the half the
  balances didn't use went to nobody.
- **The header is the height it was**: the card's padding gave back what the chips took,
  so the register loses no row.
- **Left as they were:** clicking Cleared, Uncleared or Last reconciled still filters the
  register. The committee found nobody guesses it; it is the only way to the closable
  Cleared and Reconciled tabs, and the owner hasn't been heard on it.
- **Rejected:** A, B and C ("all look the same"); E (taller by two register rows); the
  range buttons on one row with the chips (they don't fit at 1360).

### What the reviews found (same PR)

- **A click opens only the bill whose card is showing**, and the pointing hand shows only
  then. A click while reading a plain day had opened the nearest bill, which could be
  weeks away.
- **A card gets no day reading and keeps the band's name on its chart.** A bare figure
  there doesn't say owed or in credit, as every other figure on a card's forecast does;
  and a card's key is a sentence of charges and payments with no chip to name the band.
- **The day under the pointer is worked out by the calendar**, as the forecast builds its
  days, not by adding hours.
- **A chip that goes away under the pointer no longer leaves its part lit.**
- Not fixed, on #423: tests for the day reading and the chips, "Lowest" as one message,
  the first day under ₮0 has no date, what "Everyday spending" counts, and the rest.


## The four kinds of category have names (owner, 2026-11-11)

Decided in conversation. Built so far: the forecast’s chip says "Day-to-day" (0.83.1, #426). A category's kind came out of its answers in
Edit and had no name; "Everyday spending" in the forecast's key named one of them and
counted things that aren't everyday.

- **Day-to-day**: an amount each month, spent as the month goes (groceries, gas). The
  forecast's band counts this kind, so its chip takes the name.
- **Fund**: an amount each month, built up with no date and used when needed (car
  repairs).
- **Bill**: an amount owed to someone on a date, paid in one payment (rent, insurance).
- **Goal**: an amount wanted ready by a date and then spent by the household itself,
  once or repeating (Christmas, a laptop). Repeating doesn't make it a bill.
  **This is a new direction** (owner: "this is a new direction we'll be going"): as
  built, only a date that happens once can be marked a goal, so a yearly Christmas is
  held as a bill. A goal will be able to repeat, at any length; #429 and #425 build it.
- Income and Safety net keep their names. A category with no amount set is a
  Day-to-day one whose amount is left empty, not a fifth kind.
- **Rejected for Day-to-day:** "Spending" ("I'm not sold on 'Spending'": a bill is
  spending too); "Allowance" ("sometimes we actually budget an allowance for
  ourselves"); "Living costs" (rent is one); "Budgeted spending", "Spending from the
  budget", "Between the bills".
- **A button says the whole act** (same day: "claude has been writing in a type of
  shorthand in this app, and it's confusing"). "Done for this year" became "I'm done
  spending on Christmas this year", and a click that moves money first says where it
  will go, with the amounts. The design it belongs to is #425.
- Also decided the same day: one scheduled payment's amount is changed in a table of
  scheduled payments (#424), not by per-date amounts typed in Edit ("you're kind of
  asking them to know a lot of features about the app"); a loan to someone or money
  paid back needs no kind of its own; weekly amounts and income with no set day are
  not being built.

## New category opens on four type cards (owner, 2026-11-13, #429)

The owner (2026-11-11): "I want to overhaul the create budget page. It's too busy. I
want it to be more fun, maybe with graphics that help them understand the
differences." The window asked every category every question, twelve for a car
repair fund, and three of them ("Is there a due date?", "This money is", "Show on
Savings as a goal?") were the category's type asked in pieces.

- **Chosen, sketch A: four cards on top.** "How will this money be spent?" over
  four cards, **Day-to-day**, **Fund**, **Bill**, **Goal**, each with its name, one
  sentence ("You pay it to someone all at once, on a set date."), examples, and a
  small chart of its money over the same stretch of time, so the shapes tell them
  apart: spent down each month; up a step a month with a dip; built up and paid out
  on a date to someone else's door; ready by a flagged date, then spent in a few
  purchases. The picked card is lit, and only its questions show: Day-to-day, Set
  aside each month and What's left at month's end; Fund, Set aside each month and
  **Most it holds** (was "Up to"); Bill, Amount due, How often, Due; Goal, **Amount
  to have ready**, How often, **Ready by**. Paid from for all four.
- One window, not a wizard (the owner's earlier call): the cards stay, and changing
  type is one click that keeps what's typed. Day-to-day is lit when it opens: a
  category with only a name is one. A new bill's How often starts on Every month, a
  goal's on Once, until How often is picked.
- A fund can be made with no amount ("whatever's left goes to car repairs"; warn,
  don't block, budget review): with no plan to say its money is built up, the setting
  `budget.fund.<id>` keeps it on the Fund card. It changes no figure.
- **Edit has the same cards**, under the name, so a category's type can be changed
  there, with the warnings Edit already gives. The Safety net has none: it's built
  in as money put by.
- **A goal can repeat** (the new direction of 2026-11-11): Christmas every year is a
  Goal. Savings shows a repeating goal by what was put toward its next date, as a
  once-only goal's is counted, so presents bought early don't make it look behind
  (owner, 2026-11-13: "Yes"); what it does once that date has passed, or once its
  repeats have ended, is #425. As a once-only goal's is, its part each month counts on the income bar as put
  aside, not spent. Nothing in a ledger changed: only a once-only line could be marked
  a goal before, and Edit cleared the mark from any line it made repeat.
- **No type is stored**: it comes from the answers a category already has, so no
  ledger is upgraded and a category opens on the card its plan already is.
- The window keeps to what makes the type: Group, Note and "In a month of
  expenses?" are in Edit. Its buttons say the whole act: **Add to the budget**, and
  **Add, then start another**.
- **Rejected:** B, the form beside a large live chart of the category's year (the
  window a third wider, as #237's rejected second layout was); C, Add category
  opening four cards and then a window for that type alone (a step before every
  category, and the pictures gone while the form is filled in); a sentence to fill
  in ("Rent is money we pay to someone on a date"), dropped before drawing, since
  Mongolian puts the verb last and the fields would have to be placed per language.
- **A goal is never marked paid** (owner, 2026-11-13: "A bill should really only be
  paid once per period"): a goal is spent in several purchases, so none of them
  marks its date "paid 10.20" as a bill's payment does. A bill keeps its one mark a
  period.
- **The phone's New category opens on the same cards** (owner, 2026-11-13: "Yes"),
  two to a row, with the same questions under each. The phone's file says the type
  picked (a `category_types` table, 0.89.0), for what a plan can't: a Goal, or a
  Fund with no amount yet; a computer before 0.89.0 reads neither and makes the
  category as before.

## Budget's Spending and Income are folder tabs; Add regular income sits with the incomes (owner, 2026-11-14, #435, #436)

Owner (2026-11-11): "I also need these to stand out more as maybe different tabs.
They're kind of hidden as they are." and "I don't think that green button should be
up there. It should be down where the incomes are shown." The chosen tab was a faint
blue chip and the other gray text with no outline, so neither read as a thing to click
or as two places.

Three ways were drawn, live (https://claude.ai/artifact/74Mw749J9rPuEoxjo7DeHE): **A**,
two boxed buttons each in its color, as the register's filters (recommended); **B**,
folder tabs joined to the page; **C**, one switch with the chosen side solid blue. The
owner chose **B**.

- **The two tabs sit on the panel's top edge.** The one you're on is the panel's own
  color, a little taller, with a 3-point bar of its color across the top, and covers the
  panel's edge so tab and panel are one piece. The other is lowered, on the raised gray,
  with the panel's edge running under it. Spending's bar is the blue of what you click;
  Income's is the green of money in. The blue dot on Income, when pay wants attention,
  stays (`_PageTab`, `_TabShape` in `ui/budget.dart`).
- **The column heads (Assigned, Spent, Left) stay inside the panel** as the first row of
  Spending's list; Income has none.
- **Add regular income moved to the Income tab**, a green button under the incomes it
  adds to ("Add your regular income" while there is none). The page's top-right button is
  Add category on Spending and nothing on Income.
- **Rejected:** A (the register's look; the owner wanted the tabs to read as places, not
  as filters) and C (a mode switch, and a solid blue block beside the green main button).
- The panel is about 24 points shorter than before, the tabs sitting above it.

## A store listing leads with building wealth (owner, 2026-11-03)

The first Mac App Store listing was drafted from the Microsoft Store's, which opens on
privacy: no account, no internet, encrypted. The owner: "That is a feature, but it's not
the main thing. The wealth building is."

- **Every store listing opens with building wealth**, in the Play listing's words:
  "Most budgets help you get through the month. BetterBudget helps you build wealth for a
  better life." The four savings steps come next, then privacy, then the ledger and the
  budget.
- **The Mac's App Store page** (2026-11-03): subtitle "Build wealth for a better life";
  promotional text "Most budgets help you get through the month. BetterBudget helps you
  build wealth: a safety net, debts paid off, savings for the years ahead. Private, on
  your own Mac."; keywords end with "wealth".
- **No line about the phone app** while only Android has one: Apple refuses a listing
  that points to another platform. It returns when the iPhone app joins the listing.
- **Rejected:** the Microsoft Store's opening, "BetterBudget is a budget you keep on your
  own computer…", as the first line. The Microsoft Store and Play listings follow when
  next changed (#377).

## Bills on the Budget page: one line each (owner, 2026-11-03, built 2026-11-14, #365)

Owner, on the sentence or two under every bill: "This looks like garbage. It's messy. Too
much text." and "I don't know that everything in the world needs to be constantly written on
the screen." Of the design committee's sketches, "B, cut down".

- **A bill is one line, as tall as an everyday category:** its name, the bill's amount, one
  spot that says something only when it matters (₮… short, paid 10.13, Late, Skipped, Paid
  from archived; "on track" is no longer said), and **Assign ₮…** only while this period's part
  isn't in.
- **The plan's whole sentence is the amount's tooltip**; clicking the amount opens Edit at the
  plan, as the sentence did. The tooltip of Paid from archived names the account.
- **Skipping a bill moves into the category's Edit** (owner: "Yes, it's all right. I changed
  my mind", reversing #357's choice of the row): under Bills in this period, a switch for each
  of the period's bills, saved with Save. Skip this bill and Bring it back leave the row.
  Switching one off skips it, on brings it back, each as before with its popup and Undo.
- **Rejected:** the date tile before the name ("what's the point of the dates on the left?"),
  a track of months to the date, switches on the row, chips, a month lane.

## Budget: Add category on the tabs' row, the income as a sum, bars as long as the money (owner, 2026-11-14, #460)

Owner, on the Budget page: "I think it's a little ugly." Three things:

- "I don't like where the 'Add Category' button is. I think it should be moved down on the
  same row as the spending and income tabs." **Add category sits at the right end of the
  tabs' row**, its right edge on the panel's, on Spending only (Income's button stays under
  the incomes, #436). Not beside the tabs, where it would read as a third one.
- "I don't like the bar graph area. It's hard to understand. I don't mind some kind of
  visualization, but I don't like the colors, and I don't understand what that bar is
  trying to tell me." Once spending passed the income, everything past the income's mark
  was painted coral: the blue stopped at the income and not at what was spent, and the
  key's green Still to spend was nowhere on the bar.
- "The little circle visualization to the left of each budget. It's too small to be
  helpful. We need some other way of visualizing this and making it pleasant to look at."
  With nothing assigned, eleven rows carried the same full coral ring.

The design committee's reports were drawn as three ways each, live, on a month like the
owner's and an ordinary one (<https://claude.ai/artifact/6PuasDby67XdpnhSWDBeye>). The
owner chose **C** of both.

**The income card is a sum, with no picture** (C: "I like 'C' the best"):
Income − Spent − Still to spend − Saved = the result, each a figure under its name.

- The result's name says which way it went, **More than November's income** or **Left of
  November's income** ("this pay period's", "that pay period's"), on a tint of its color:
  coral when over, green when something is left, plain at exactly zero, and plain when over
  with no regular income set up, since more may still come (the rule from #234).
- Income is green once some has come in, with "₮2,100,000 still to come" beside its name.
  The terms are ordinary ink: they are money out. A term at zero is left out. **This
  replaces the green Still to spend of 2026-10-28** ("Green on the Budget page", #327) on
  this card: the sketch the owner picked drew it in ink, and green here is now the
  income and what is left of it.
- With no regular income set up and the period still open, the result is named **More
  than November's income so far** (budget review).
- The heading sentence ("November's plans take ₮… more than its income") went: the sum
  says it. **Spent** replaces "Spent so far", which was false on a month gone by.
- What the figures count is unchanged (#234, "Living on the income").
- *Rejected:* **A**, two bars on one scale, Income over Spending, solid for what has
  happened and an outline for what hasn't (the committee's recommendation); **B**, the
  month as a line, spending climbing day by day against the income.

**A bar after each name, as long as the money** (C: "I like 'C' here the best also"),
where the ring was (this replaces "How used up a category is: a ring before the name" on
the computer):

- **Its length is what the category had this period**, on one scale down the list in each
  currency: the longest bar is the category that had, or spent, the most. Groceries is
  long; Bank fees is a sliver, never thinner than 4 points.
- **The colored part is what's left of it**, from the left, sliding green through gold to
  coral as it's used (`usedColor`, the ring's own slide, so the owner's "green
  progressively to red" stands); the rest is the track. It empties where the ring filled.
- **Past it, hatched coral: what was spent with nothing behind it.** A category spent
  from with nothing assigned is only that; one that had money and ran over is an emptied
  track and then the hatched part. So the two no longer look alike, and in a month with
  nothing assigned the bars show where the money went.
- Every bar starts at the same place: names keep a column, and a bar is at most 520
  points long. The same rows as the ring: not a bill, not under Saved, not a row with
  nothing had and nothing spent. With the ring gone, names start at the row's edge.
- The words are the ring's, as the bar's tooltip ("₮612,300 of ₮900,000 used").
- A refund that leaves more than the category had makes the bar as long as its Left, and
  a category holding only a refund gets a bar too (budget review).
- *Rejected:* **A**, a short level before the name that drains (the committee's
  recommendation); **B**, the ring at twice the size around the name's emoji.
- **The phone keeps its ring**: asked, the owner didn't say, and its rows have no room
  for a bar on one scale.

**The key card's notes are stacked** (owner, the same day, on Assign what's planned, "That's
₮… more than you have" and Clear November's Assigned in one line: "I don't like how those
three are horizontally next to each other. It seems like they should be stacked"). They sit
beside the figures one under another: Assign what's planned level with In categories,
then Clear. "As of today" keeps its place beside the
first row. The line over Not assigned now runs under the figures only, as a sum's line.
With three currencies or more the notes still go under their row.

**The Assign what's planned warning is inside the button** (owner, the same day, on "That's
₮4,500,000 more than you have" under the button: "what does this number mean??", then,
offered other words for the same line, "How would the user know what that text is
referring to?"). A line beside or under a button is tied to it by nothing but nearness.

- The warning is the button's own second line, coral, inside its outline: "Assign what's
  planned · ₮5,300,000 in 5 categories" over **"Only ₮800,000 is not assigned"**.
- It names the figure the card shows as Not assigned, not the difference: the shortfall
  was on the page nowhere else, and "you have" could as well have meant Bank. Both of the
  button's amounts can now be checked on the card before the click; after it, the coral
  Assigned too much row says by how much. The same sentence opens Move money's warning.
- *Rejected:* "₮4,500,000 more than is not assigned" (the unverifiable figure again);
  the line left outside the button with clearer words.

**The balance is off the Budget page** (owner, the same day: "Some of these numbers aren't
necessarily related, so they're confusing. Your balance isn't related to how much you
overspent", then "I don't think the balance belongs on the budget page. It confuses the
issue. It's on the ledger page"). The top card had drawn Cash & bank, In categories and
Overspent one under another over a line and Not assigned, which read as one sum; Overspent
took no part in it.

- **The top card holds Not assigned**, large and green, and beside it Assign what's
  planned and Clear, stacked; under it Assigned too much when there is any, and the notes
  about a budget's start as before. "As of today", for another period, is the first line
  beside it.
- **Cash & bank went**, and with it **In categories**, which was only there to come off
  it, and the **Overspent** total: each overspent category says its own in coral under
  Left, and the hatched bars show them. This replaces "The top pane: the key" (2026-10-05)
  and the red Overspent line of 2026-10-24 (#163).
- **Not assigned is counted as before**: cash and bank money not in any category; an
  overspent category's minus still isn't added back. Only the working left the page.
- The page now asks two things, each a card: what there is to give out, and whether the
  period's income is enough (the sum under it).

**On the income sum, green is income and red is expense** (owner, the same day: "Let's make
the colors do the work, though. Green is income, red is expense"). Spent and Still to
spend are coral, Income green; Saved stays ink, being money kept. The result keeps its
tinted box, which is what sets "More than November's income" apart from the coral terms
beside it. This narrows "money out is ordinary ink" (2026-10-09) to the Ledger's register,
where the owner set it and where it stays; on this card it replaces the ink terms above.

**Still to spend is yellow, and Clear sits at the card's right end** (owner, the same day,
on the two cards as built: "This looks good. Let's make still to spend yellow, and move
'Clear November's Assigned' to the right. It looks out of place there").

- On the income sum: Income green, Spent coral, **Still to spend gold** (it hasn't gone
  yet), Saved ink. This is gold's one use for money not yet spent; "gold is an accent"
  otherwise stands.
- On the top card: Assign what's planned stays beside Not assigned; **Clear is at the
  right end of the card**, apart from the figure it isn't about. This replaces Clear under
  Assign in the stack above.

**Every figure of the sum is in its own box** (owner, the same day, of the tinted box the
result had: "Love the box on the end. Let's put a box around each of them"). Income, Spent,
Still to spend, Saved and the result each sit in a box tinted with their own color, name
and figure in that color; one with no color of its own (Saved, or an income with nothing
come in yet) is in a faint tint of the ink. The result's figure stays a size larger.

**Not assigned steps aside for Assigned too much** (owner, the same day, on "Not assigned
₮0.00" over "Assigned too much ₮2,500,000": "Does 'Not Assigned' need to be visible when
'Assigned too much' is there?"). It doesn't: the ₮0.00 says what the row under it already
says. When every currency is over, the top card shows Assigned too much alone; with two
currencies and one of them over, both rows stay and the over one's Not assigned cell is
empty. This narrows "Assigned too much: no minus beside Not assigned" (2026-10-06), which
kept the zero.

## The sidebar says in words when an account will run out (owner, 2026-11-14, #461)

The owner had asked on 2026-10-05 for the sidebar to say, from anywhere in the app, that
an account's forecast goes below zero; it was built as a 7-point coral dot beside the
account's name with its words in a tooltip. On 2026-11-14 they asked for it again, not
having seen it: "We should probably put some kind of an alert letting them know that one
of their accounts will dip below zero. Maybe on the left sidebar? A badge or something
letting me know that my MNT is forecast to dip below zero within 60 days?" A mark that has
to be hovered to be read isn't an alert.

Three ways were offered: **A**, the words under the account's balance (recommended);
**B**, a coral badge with the date beside the name; **C**, one line above Net worth for
all accounts. The owner chose **A**.

- **A third line on the account, in coral: "Runs out on 12.01"**, under its balance, always
  there, no hover. Its tooltip adds how much short ("Runs out on 12.01 · ₮357,750 short").
  The dot is gone. An account already below zero still shows its balance in coral
  instead.
- **When the day is today it says "Runs out today"**, not today's date: a late bill is
  counted as due today, so an account holding less than its late bills runs out today
  (seen on the owner's ledger the first time it ran: "Runs out on 11.14", on 11.14).
- **It looks 60 days ahead, every account alike** (the owner's "within 60 days"). Before,
  an account income goes into was looked at a year of income ahead, so a dip ten months
  off lit the dot.
- **The line above an account's own forecast is unchanged**: "After 11.10: runs out on
  11.20 · ₮… short" still looks a year of income ahead for the account income goes into,
  since there the person is looking at that account. So that line can speak of a dip the
  sidebar doesn't yet.
- **Computer only**: asked whether the phone's Accounts list should say it too, the owner
  didn't say.
- *Rejected:* B (a bare date in a pill has to be decoded, the dot's fault again); C (the
  loudest, and away from the account it is about).
- This is the Ledger's side of "Budget counts income against outflow, not the bank"
  (#461): what will happen to a bank account is said on the account, not on Budget.

## The budget counts income against outflow, not the bank (owner, 2026-11-14, #461)

With the balance off the Budget page, "Assigned too much ₮2,500,000" stood beside a row
of boxes that measured against the month's income, and the owner asked: "How does assigned
too much correlate with the other numbers?" It didn't: Not assigned was cash and bank less
what the categories held, and the boxes were income less plans. Two yardsticks, two
unrelated "too much" figures. The owner:

> Really, a budget shouldn't care how much they have in the bank. We should care how much
> they're getting in vs what they're spending. That being said, we want to protect the
> user, so we want to let them know when they're running into danger. It's the ledger
> screen's job to tell them what's going to happen to their bank account. The problem with
> trying to warn them about their bank account on the budget page is that we could
> potentially be dealing with many bank accounts.

With several accounts, one pooled figure calls everything fine while the account that
pays the bills runs dry. Each account's forecast already takes out its own bills and
day-to-day spending (every category has one Paid from), and the sidebar says when an
account will run out (the section above).

**The count.** Not assigned starts at ₮0 the day the budget began: income in, less what
was given to categories or went out with nothing behind it, through the end of the period
on screen (`BudgetPool`, `Budget.of`). No stored row changes; the same rows are read
differently. The budget expert worked the cases; the owner decided three:

- **Income still to come counts from the period's first day.** On 11.01, with ₮1,000,000
  due the 10th and ₮1,500,000 the 25th, Not assigned reads ₮2,500,000. "Yes. The
  inconvenience of the situation shouldn't change how a budget should work."
- **What a period leaves carries into the next, short or spare.** ₮500,000 of October's
  income left unassigned is Not assigned in November ("yes, the remaining 500,000 would be
  not assigned"). And a shortfall carries too: the expert recommended each period start
  clean, and the owner refused: "It has to carry forward. The money can't just disappear.
  … If you overspend, you have to make up for it. Otherwise, what is the point of a
  budget??" Nothing is reset at a period's end.
- **Money in the bank before any income is not income.** Someone with ₮2,000,000 in an
  account and nothing come in has ₮0 to assign; they may assign anyway, and the page says
  Assigned too much. "Blech. I see the problem, but I stand by what I said. They should be
  allowed to do it, but they still need to know that they're spending more than they're
  bringing in."

Decided along those lines:

- **Overspending comes off Not assigned**: it is money out with nothing behind it.
  Covering it later moves nothing (Assigned up, Overspent down by the same).
- **Money out with no category comes off too**, as a figure of its own: still Not
  categorized, a long loan paid by a plain transfer, a row in a currency its category
  isn't in, a row from before its category counted, spending in a category since deleted.
  Money in waiting in Not categorized isn't income until it's filed.
- A card purchase is its category's spending and moves nothing else; counted from the
  bank, it used to raise Not assigned until the card was paid.
- Funds, bills, goals and the Safety net count when assigned; spending from them never
  moves Not assigned. A day-to-day category's leftover going back raises it, as before.
- Each currency counts alone, from its own first day. Money exchanged between two is to
  count as gone from one and come in to the other; not built yet.
- Before any amount is assigned, the count is the period's own income, and no spending
  counts yet, in a category or out of one (budget review: imported rows had opened a new
  budget on Assigned too much).
- Savings reads Not assigned for the period the Budget page is on today, a pay period
  when one is set, and assigns into that period (code review: it read the calendar
  month's, which under pay periods was another figure).

**One card, one sum** (the owner, shown the expert's merged row: "I like it. Let's see
it"). The top card and the income card became one row of boxes for each currency:

```
[Income] + [From October] − [Assigned] − [Saved] − [Overspent] − [Not categorized] = [Not assigned]
```

- Each figure is in its own box in its own color: Income green (with "₮… still to come"
  beside its name), From October green, Assigned gold (given out, not gone yet, as Still
  to spend was), Saved ink, Overspent coral. A figure at zero is left out.
- A period that left short is "− Short from October" in coral, in From October's place.
- The result is **Not assigned** (green; ink at zero) or, in its place, **Assigned too
  much** (coral): never a minus, never a ₮0 beside it.
- Assigned and Overspent can be checked against the list: the Total row, and the coral
  Left amounts. So Saved holds only what sits under Saved in the list (a goal among the
  bills is in Assigned), and money out with no category has its own box, **Not
  categorized**, and isn't folded into Overspent (budget review). **Spent**, **Still to spend** and "Left of / More than November's income"
  left the top: Spent is a column of the list, and the plans still to assign are on Assign
  what's planned.
- Under the sum: Assign what's planned, its warning inside it, and Clear at the right
  end. The warning's check now leaves out the part of an assignment that covers
  overspending; it had said assigning would overdraw by ₮4,500,000 when it overdrew by
  ₮2,500,000. Move money's warning leaves it out the same way.
- Gone from the page with the bank: "As of today"; the line under a category when its
  Paid from account held less than its categories had Left (`EnvelopeLine.backing` is
  still worked out, and no longer shown); "more than you have" in the popup after another
  computer's changes and on Savings (now "assigned too much"); "and can be assigned" in a
  category's Edit note about its account.
- This replaces "The top pane: the key" (2026-10-05), the red Overspent line of
  2026-10-24, "Living on the income" (#234) as a card of its own, and today's earlier
  sections on the income sum's terms.
- *Rejected:* each period starting clean (the expert's recommendation); keeping the bank
  as the yardstick with the balance said inside one sentence.

## A category's plan line doesn't repeat its Assigned (owner, 2026-11-14, #467)

The owner, looking at Groceries on the Budget page, "₮1,000,000 a month" under its name
and ₮1,000,000.00 under Assigned (stand-in figures): "Why does groceries list how much
per month in both assigned and in the subtext. I think the subtext here is redundant at
best, confusing at worst."

- When this period's Assigned is what the plan puts in, the line leaves that part out.
  A plan with nothing more to say has no line at all; one that says more keeps only
  that ("what's left goes back to not assigned"). A dated plan keeps its goal ("₮600,000
  by 12.31") and drops its month's part the same way.
- While Assigned differs, the part is named as the plan: **Planned ₮1,000,000 a month**,
  with **Assign ₮400,000** after it when less is in. So Assigned is the figure that
  counts, and the line says what the plan would make it. Assign what's planned at the
  top is unchanged.
- A fund holding its cap ("up to"), a period given its own amount, and a bill's one line
  (#365) are as they were. Edit's preview still says the whole plan.
- Rejected: the plan only in a tooltip or Edit. A row short of its plan would show
  "Assign ₮400,000" with nothing to say what it's toward.
- Seen by another period than its own (a monthly plan in a paycheck view, or Jeff's pay
  seen by Jenny's), the line is as it was: there Assigned is that period's, not the
  plan's.

## A month's money split by paycheck; the Spending tab in sections by type (owner, 2026-11-15, #468, #469)

The owner, switching the Budget page between this month and this paycheck: "when I switch
views between this month and this paycheck, the assigned amount doesn't change." The
month view stored a whole month on the 1st, so the paycheck holding the 1st showed all of
it (and could read Assigned too much while the month was fine), and the next showed ₮0.
Asked how a paycheck should show it: "That's why we need to show the budgets by type.
Obviously, the day-to-day budgets are going to show differently. That being said, you
can ask the experts how to view this." From the budget expert's three options they
picked:

- **Split by paycheck (#468).** Assigning on the month view stores each paycheck's part
  where that paycheck is, as assigning on the paycheck view already does: Day-to-day and
  Funds by days, Bills and Goals by their plan's paycheck parts. Both views then sum the
  same rows, so every figure stays an exact sum (the 2026-10-05 call stands). It follows
  the paycheck view last picked, or the one pay; with no pay, the month as before.
  Months already assigned stay as they are.
- **Sections by type (#469).** Day-to-day, Funds, Bills (soonest due first), Goals, then
  Saved, each heading saying once what its Left means. Their own groups stay inside
  Day-to-day.
- Rejected: keeping the month on the 1st and saying so on the row (a paycheck holding
  the 1st still reads Assigned too much), and reading a month's row by days only in a
  paycheck view (it overturns 2026-10-05 and leaves Bills, Funds and Goals on the 1st).

## What a paycheck asks of a monthly plan (owner, 2026-11-15, #468)

The owner, seeing a paycheck from the 30th to the 15th ask more for Groceries than the
month view did: "why is it that only on the paycheck view does it say that I need to
add" it; then "get the experts to talk about this." The paycheck held the last two days
of a month left unassigned, and "all of a period's rest in view" asked that month's
whole plan again ("about ₮900,000 this pay period" for a ₮600,000-a-month plan,
stand-ins). The budget expert, budget app reviewer, first-time reader and UX writer
agreed it was the ended month asked again, and that the Assign link would have written
into it. Decided:

- Day-to-day and Funds: a paycheck asks its days' share of each month still running;
  money in ahead counts toward the next; never more than a month's amount. A month that
  has ended asks nothing; what it overspent carries as "from before".
- A skipped paycheck: the next asks only its own share (owner's pick; rejected: making up
  the first half too, a near-whole month out of half a month's pay).
- Bills and Goals catch up, only toward a date still ahead.
- A finished month only shows what happened: no Assign links or Assign what's planned
  (owner's pick; rejected: offering them as before). Typing an amount still works.
- The line names the month a part is for, and the top button says the result when the
  money isn't there ("so this makes ₮300,000 assigned too much"), and still runs.
- Built (0.93.0). From the reviews: a month retyped or money moved on the month's page
  keeps the rows already there and puts only the difference into the paychecks still
  running; a bill or goal fills its paychecks in order, each what it asks; the month is
  stored with the same ₮100 rounding a paycheck asks by (a dollar share rounds to $1); a
  pay period that has ended counts as asking what it was given; a deleted pay splits
  nothing; ⌘Z of a view switch puts back which pay the month is split by; the line names
  only the months whose part isn't in yet.
- Months already assigned (owner, 2026-11-15, asked again after "20000 is assigned to bank
  fees whether i view it by month or by pay period": "Split November and later now"): at
  the first launch with it, every category's Assigned from the current month on that is
  still all on its month's 1st is kept by paycheck. Totals don't change; finished months
  stay. A copy (`before-paycheck-split-…`) is kept in Backups first and a popup says so;
  no Undo, as the app did it. Rejected: a button to click, and leaving them.
- The top button's words when nothing is left to assign are "Everything is assigned, so
  this makes ₮300,000 assigned too much", not the decided "Nothing is not assigned, …"
  (a double negative); told to the owner.
- Spent ahead (owner, 2026-11-16, picked over "Red, as it is"): by a paycheck, a Day-to-day
  or Fund category spent past its part while its month still has money for it isn't red.
  Left is plain ink, with "₮100,000 past this pay period's part, which November's money
  still covers" under it, and no hatching on its bar; red only once the month's money is
  used up. The phone says the same after Save and on the amount screen. On the top card
  it counts with Assigned, not Overspent (owner, 2026-11-16: "the day-to-day budget must
  get treated differently. It is not overspent if it stays within the limits of the
  assignment"): money the paycheck took early from its month's next part; the result is
  the same.

## Month or paycheck is chosen at setup and in Settings (owner, 2026-11-16, #474)

After the paycheck split (#468): "We shouldn't be able to switch back and forth so easily
between month view and paycheck view. That should only be done at initial setup and in
the settings screen. That ways, these types of issues will be avoided." This replaces the
dropdown beside the Budget page's period (owner's call, 2026-10-05).

- The Budget page's period title is plain words; the arrows still walk the periods.
- Setup's pay step, once a pay is set up: "Do you budget by month or by paycheck?", **By
  month** picked to begin with (a default, not a required choice), **By paycheck**, or
  with more than one pay **By Jenny's paychecks** for each.
- Settings has a **Budget** card with the same choice while there's pay, saying what
  changes: "By paycheck, the Budget page shows one paycheck at a time, and each month's
  money is shared out over the paychecks it pays for." ⌘Z puts a change back.
- A month's Assigned is split by the chosen pay, or by the month view by the pay last
  chosen (#468).- By month the period beside the arrows is the month and year, "November 2026" (owner,
  2026-11-16: "Just write November 2026"), and so is the register's chip for it; a pay
  period keeps "This pay period · 10.30–11.15", which needs its dates.


## The top card's result names what made it short (2026-11-16, #470)

The first-time reader, on Income ₮1,000,000 − Assigned ₮900,000 − Overspent ₮1,200,000
(stand-ins) = **Assigned too much ₮1,100,000**: "I assigned less than my income. The
problem is spending, not assigning, so the label reads as blaming the wrong thing." The
boxes stay as the owner chose them (#461); only the result's words change, through the
UX writer, then the two reviews.

The shortfall is split by the card's own boxes, in this order. This period's income pays
off what the period before left short first; what it can't is still short from before.
Then what was given out (Assigned and Saved; spent ahead, by a paycheck, counts with
Assigned) past what is left is assigned too much. The rest is spending the money not
assigned couldn't cover, which covers overspent categories first, so what stays
uncovered is Not categorized before Overspent (filing a row is its fix).

- One cause, named by its box: **Assigned too much**; **Overspent, not covered** (the
  part of Overspent with nothing behind it, not "Spent more than you have": often less
  was spent than came in); **Not categorized, not covered**; **Still short from
  October** (by paycheck, "from the pay period before"). The box beside it already says
  the amount's source, so no line under it.
- More than one: **Short**, with each part under the figure by its box's name: "₮300,000
  assigned too much · ₮800,000 overspent".
- Inside Assign what's planned, when the result is already short: "Nothing is left to
  assign, so this assigns ₮X too much", true whatever made it.
- The popup after another computer's changes names one cause the same ways, with "now";
  more than one, or only what was short from before, "The budget is ₮X short now". It
  counts spent ahead as the page does (`spentAhead`), so they never name different
  causes.
- Rejected: **Short** alone with no parts (says no cause, which is what the reader
  asked for); **Assigned too much and overspent** (the first draft; it couldn't name
  Not categorized or what was short from before); naming the bank or the month's
  income (#461 took those off).
- Known: covering an overspent category by typing its Assigned while the result is
  short turns "Overspent, not covered" into "Assigned too much" with the same figure.
  Both are true; only moving money or more income makes it smaller.

## The Spending tab in sections by type (2026-11-16, #469)

The owner (2026-11-15), on how a paycheck view should show each category: "That's why we
need to show the budgets by type. Obviously, the day-to-day budgets are going to show
differently." Asked, they picked **sections by type**.

- The Spending tab's list is in sections: **Day-to-day**, **Funds**, **Bills**, **Goals**,
  then **Saved** (the safety net), each heading in the same bold style. A section with no
  categories has no heading, and with only one section there are no headings at all (a
  lone "Day-to-day" says nothing). The type is `typeOf` in `domain/budget.dart`, the one
  Edit's type cards open on; the Safety net with no plan counts as built up.
- Under Funds, Bills and Goals, one quiet line says what Left is there, so no row has to:
  "Left is what's in each fund now.", "Left is what's put aside for each bill's next
  payment.", "Left is what's in each goal now." Day-to-day and Saved have none: Left
  already reads as it should there (UX writer). "Now" rather than "built up" or "saved so
  far", as those read wrong after a big repair or once a goal is bought (budget review).
- The person's own groups ("Food") are subheadings inside Day-to-day only. A fund, bill
  or goal put in a group goes to its type's section, and Edit offers Group only for a
  day-to-day category; its group is kept, and shows again if it becomes day-to-day.
- Bills and Goals: one behind first, then by the day the period saves for, soonest first,
  then paid, reached or ended ones last (half of #466); ties by name. The others by name.
- The columns and the Total row are the same as before; Move money's list groups by the
  same sections.
- The phone stays as it is: its category list is for entering receipts, and it has no
  type for a category the computer made.
- Considered and left: Bills before Funds (the budget reviewer's idea, as bills have a date
  and a consequence). The order follows the type cards'.

## Budget: no pane round the sum, bars all one length, three colors (owner, 2026-11-16, #464, #465)

The owner (2026-11-14), after using the page #460 and #461 made:

- Of the top card: "The top pane looks like it's missing a label or something. Also, the
  button on the right creates a space that looks weird. It should be on the same row as
  the others."
- Of the bars: "The colored bars of the budgets don't make sense. One is yellow, but it's
  like a blue-green. Why are the red overspent bars short or long? They should all be the
  same length, right?" And: "there should really only be three colors: Red, Amber, Green.
  Green is newly assigned, Red is over, yellow is in progress".

The design committee's reports were drawn as three ways each, live, with month arrows that
work (<https://claude.ai/artifact/Q1PwuqSn65besXNxqQfsXK>). The owner chose **C** for the
card and **1** for the bars ("Let's to C and bars 1").

**The sum's boxes sit on the page, with no pane round them** (C):

- A frame round framed boxes read as a titled group with its title left off (the layout
  reviewer). Without it the boxes sit under "Budget ‹ November 2026 ›", which names them.
  No heading and no new words.
- **Clear November's Assigned is on the boxes' row, at its right end**, one for each
  currency's sum. This ends the row of its own it had from "move 'Clear November's
  Assigned' to the right" (2026-11-14); it is still apart from the figures.
- Assign what's planned stays under the boxes, its warning inside it. The lines about a
  budget not begun, or begun inside the period, are plain text under them.
- The first-period offer ("Start the budget on 10.01 instead"), a question, is a pane of
  its own under the boxes: it was a strip inside the card.
- **The result's box has an edge in its own color**, a point and a half wide, and a
  little more room; the terms' boxes have none (owner, once the pane was gone: "I need it
  to look slightly different since it's the equals card").
- **Below zero from spending, the result is named "Over budget"** (owner, of "Overspent,
  not covered": "I don't understand the title of the card. Can we pick something
  better?"; picked over **Short** and **To make up**). It is the name whether the
  spending is overspent categories, money out with no category, or both, and with both
  the parts stay under the figure. This replaces "Overspent, not covered" and "Not
  categorized, not covered" of #470; "Assigned too much", "Still short from October" and
  "Short" for a mix with those stand. The popup after another computer's changes says
  "The budget is ₮300,000 over now", adding "from money spent with no category" when
  that alone made it. Known (budget review): with only uncategorized spending, filing the
  rows clears it and nothing needs cutting; the Not categorized box beside it says so.
- *Rejected:* **A**, the result first and larger, the sum after it (the layout reviewer's
  recommendation); **B**, the first box named "November's income" (the UX writer's). The
  flow reviewer's idea, a button on the result for the one step that fixes it ("Take
  ₮300,000 back from a category…"), wasn't drawn: it is a new action, not a presentation.

**Every bar is the same length, in three colors** (1, the owner's own idea; this replaces
"A bar after each name, as long as the money", their pick C of 2026-11-14):

- **Each bar shows its own money.** It is 180 points long, shorter only when the window
  leaves no room. The colored part is how much of what the category had this period is
  left, from the left.
- **Green**, whole: nothing spent from it yet. **Gold**, and shorter as it's spent: in
  progress. At exactly zero the bar is the bare track. **Coral**, whole: more is spent
  than it had. No shade between the three, no hatching, and no length for how far over:
  the Left figure says that. The colors are the app's own green, gold and coral.
- **A category that had nothing this period has no bar**, spent from or not (owner, on
  seeing a whole coral bar on each: "If nothing is assigned for that category, the bars
  have no job and should not be there"). Its coral Left says it is over. One with money
  from before and nothing assigned this period keeps its bar: it has money to picture.
  `EnvelopeLine.usedShare` is null for it, and the phone's `usedShareNow`. A category
  holding only a refund, which had a bar since #460's budget review, has none either, on
  the computer as on the phone (code review: one rule).
- **A slim pill, not a slab.** The first build drew flat 14-point blocks with square
  ends on a gray track (owner: "The bars look terrible. Is that the best you could come
  up with??"). The bar is 8 points thick with round ends; its track is a faint tint of
  its own color, so an emptied bar still says which of the three it is; on a dark page
  the colored part has a soft glow of its color; it glides when the money changes
  (`UsedBar` in `theme.dart`, drawn in `used_bar.png`).
- **A capsule, not a flat pill** (owner, 2026-11-17, #491: "They're just too flat. I
  don't know. They don't look nice."). Four styles were drawn beside the pill on Budget
  rows, dark and light; the owner picked **D, Capsule**: a 14-point tube outlined in its
  own color over a faint tint of it, the colored part filled 3 points inside with round
  ends, a touch lighter along its top, glowing on a dark page. The phone's ring follows
  it: an outlined circle with a slice filled inside. *Rejected:* A, Raised (a lit rod in
  a sunken groove); B, Bead (a fading line ending in a round bead: it reads as a slider
  to drag, and a bar does nothing when clicked); C, Segments (ten blocks, like a
  battery).
- Spent ahead by a paycheck (#468) isn't over: the bare track, not coral.
- How big a category is, which the bar's length used to say, is the Assigned column's to
  say. Known and accepted: ₮400 over is as red as ₮120,000 over.
- **A bar does nothing when clicked** (the flow reviewer suggested it open Move money, as
  Left does; owner: "no, the bars are just there. They don't need to do anything magical
  when you click on them").
- Its tooltip, one whole message each, with "spent", the column's word, where it said
  "used": "Nothing spent of ₮150,000 yet"; "₮300,000 of ₮900,000 spent"; "Overspent by
  ₮30,000: ₮230,000 spent of ₮200,000". No word on the row for the state (UX writer): the
  three columns already say it. No tooltip where it would contradict the row (the two
  reviews): in the period the budget began in, when Spent shows more than counts against
  the category, and when a paycheck is spent ahead, where the line under Left says the
  month covers it. With a refund in an untouched category, the figure is what it has now,
  as Left says. The length glides when the money changes, the color changes at once, and
  neither moves when the computer is set to reduce motion.
- **The phone's ring is the same** (owner: "yes, the phone app should be the same"): the
  three colors, and its colored part is what's left, so it is whole and green untouched,
  gold and shorter as it's spent, bare at zero, whole and coral when over, drawn as the
  bar is (tinted track, round ends), and none where nothing was had. It filled as money
  was used before; with that, an untouched category could never have shown green.
  This ends "let's go from green progressively to red" (2026-10-26) everywhere.
- *Rejected:* **2**, the bar as long as the money, in the three colors; **3**, no bar, the
  Left figure in a box of the state's color.

## Budget rows are one height: no line under Left (owner, 2026-11-16, #471)

*Its first bullet left a row that carried money in unable to add up, and was answered on
2026-11-26 by "Budget: a From October column before Assigned" (#672); one height
stands.*

The first-time reader, on a row with "−₮50,000 from before" under Left in November:
"Before what?" The line was first reworded to name the month, "−₮50,000 from October".
The owner, seeing that in the app: "These subtitles are not really helping. I want each
row to be the same height. Kill the text. Each row should be same height."

- **No line under a category's Left.** What a category carried in from the period
  before is in its Left and is not said again; `planFromBefore` and its rewording are
  gone. This replaces "₮X from before" wherever it is written above. The sum's box at
  the top still says "From October" for the budget as a whole.
- **Spent ahead by a paycheck** (#468, "Say it's ahead, not red") keeps its plain ink
  and loses its line for the same reason: the sentence is the first line of the tooltip
  on Left, above the Move money tip.
- A row that carried money in is as tall as one that didn't (40 points).
- Not changed here, and still able to make a row taller: the plan's line under a name
  ("Planned ₮1,000,000 a month", with its Assign link), the note the person wrote for
  the category, and a warning line (its Paid from account put away; rows in another
  currency). At the window's smallest width there is no room beside the bar for them, so
  where they go is a question for the owner, not settled here.

## Budget: section names in the margin (owner, 2026-11-16, #482)

*Its first bullet, the margin, was replaced the same day by "Budget: section names above
their rows" (#489); the rest stands.*

The owner, on the Spending tab's sections (#469), whose headings were a bold word half a
point bigger than a row's name: "Have your design people look at this. Bill and
Day-to-Day should look more like headers. Instead they look almost the same size." The
first-time reader had taken "Bills" for "a line someone forgot to fill in". The design
committee drew three, live (https://claude.ai/artifact/Bo9VJgqJc2ZuUrboKfCRWT, private to
the owner), and the owner picked **C**.

- **C, built: each section's name is in a margin on the left** (148 points, 15-point
  bold), beside its first row, and the rows start at the margin's right edge. A thin
  line across the panel, with room above it, parts one section from the next
  (`MarginSection` in `margin_section.dart`, now `HeadedSection` in
  `headed_section.dart`).
- **The name stays at the top of the list while its rows scroll**, and leaves with its
  section's last row, so the next name pushes it away and two are never stuck at once
  (flow reviewer: deep in Bills, nothing said which section the rows were in). Every
  row stays built, so an open Edit keeps what was typed in it. A name does nothing when
  clicked: no collapsing (five more targets, and a chevron promises a toggle) and no
  totals on it (a section can hold two currencies; the Total row adds up).
- **Assigned, Spent and Left stay over the list.** They were the list's first line and
  scrolled off with the first row.
- **No line under Funds, Bills or Goals saying what Left is there** ("Left is what's put
  aside for each bill's next payment."): a subtitle, of the kind the owner sent back the
  same day (#471), and for funds and goals it restated the column. This replaces the
  second bullet of "The Spending tab in sections by type". The bill's sentence is kept
  where it is asked: the first line of the tooltip on a bill's Left while it holds
  money, "Put aside for this bill's next payment."
- **Stripes restart at each section and group**, first row plain. They counted down the
  whole list, so the row under a heading was banded in some sections and not in others.
- **The person's own groups** ("Food") are small gray capitals (11.5-point), so section,
  group and row each look different.
- **The bar** is as long as before in a wide window and about 100 points in the smallest
  (`_barNameMin` 170): the margin takes its room from the name's column first. Edit
  opens as wide as the rows, 148 points narrower than before.
- With one section there are no names (as before) and no margin.
- *Rejected:* **A**, the heading bigger (18-point) with most of a row of space above it,
  the committee's recommendation; **B**, a band across the panel holding the section's
  name and the three column titles.

## Budget rows are one line: one spot after the name (owner, 2026-11-16, #483)

After the line under Left went (#471), three lines under a category's name could still
make its row taller: the plan's line with its Assign link, the note the person wrote
(#100), and a warning. Asked whether those should come off the row too, the owner:
"Then let's find another way of putting them on the row without impacting the height."
Three sketches at the window's smallest width (the same canvas as the section names);
the owner picked **1**, which the layout, flow and words reviewers had each recommended.

- **1, built: one spot after the name** (`_NameAndSpot` in `budget.dart`), where the bar
  is. It holds a warning if there is one, otherwise "Late", otherwise the Assign link,
  otherwise any other word the plan has ("₮200,000 short", "Skipped", "paid 10.13"),
  and the bar when there is room left for it whole. At the smallest window that is one
  thing; in a wide one the bar comes back beside it. A bar is its full length or not
  there. This is the bill's row (#365) given to every row; a bill's own amount is the
  first to give way.
- **Every row is 40 points**, whatever it has to say. A long name is cut with "…" and
  never wraps; pointed at, it says the whole name.
- **The plan's sentence** ("Planned ₮900,000 a month", "₮900,000 a month · about
  ₮232,300 of October's this pay period") is not on the row. It is the first line of the
  tooltip on the Assign link or the state word, or on the name when the row shows
  neither, and Edit says it in full. This undoes #467's "the line stays, so Assign has
  something to say what it's toward": the link's tooltip carries it, then where the
  money comes from, "Assigns ₮232,300 more from not assigned, which makes Assigned
  ₮412,300." The plan's words are no longer a click target (double-click and ⋯ open
  Edit).
- **"Assign ₮100,000 more"** once some is assigned, so the link can't read as replacing
  what is there (UX writer).
- **The note** is a small mark after the name; pointed at, it shows the note, nothing
  added.
- **A warning** is a few words that are never cut, in ink, 600 weight: "Its account is
  archived", "$120 not counted". The whole sentence shows when pointed at and the click
  is what it was (Edit; the rows). A bill's "Paid from archived" is the same warning
  now.
- Known and accepted: at the smallest window a row has no bar while it asks or warns,
  and someone who means to assign less than the plan sees the link, not the bar, there.
- Edit's "The row will read" still draws the plan's sentence under the name, wrapped,
  which the row no longer does (#483's leftover).
- *Rejected:* **2**, the bar always, and Assign only on the row under the pointer, as
  Move money is; **3**, every row two lines, the name over the bar and the words (54
  points each).

## Budget: section names above their rows (owner, 2026-11-16, #489)

The owner, on the margin of "Budget: section names in the margin": "they're wasting a lot
of space. Wasting some space vertically is okay, but wasting it horizontally is a no-no.
… I know I agreed on it, but I don't like all that dead space. Let's move those headers
above." **Horizontal room is what the page is short of; a little height can be given up
for it, width can't.** A heading goes above what it heads, never in a side column.

- **Each section's name is a line of its own above its rows** (15-point bold, as in the
  margin), and the rows take the panel's whole width, so names and the bar get the 148
  points the margin held. The line between sections stays, with a little less room
  round it (16 above, 8 below).
- **The name still stays at the top of the list while its rows scroll**, and the next
  section's name pushes it away, as #482 gave. It's drawn on the panel's own color, so
  the rows going under it don't show through, and a click on it is the name's, not the
  row's under it. It does nothing when clicked, as before.
- A field typed in inside a section, asked to be scrolled into view, is brought down by
  the name's height too, so it doesn't end up under the name (`showOnScreen` in
  `RenderHeadedSection`).
- Assigned, Spent and Left stay fixed over the list.

## A category's emoji, picked on its Budget row (owner, 2026-11-17, #486)

The owner (2026-11-16): "I want to make an optional emoticon chooser for the first part of
the budget category." Offered three sketches, they chose **C**, and that the phone picks
one too. Shown a short list of 48, they asked for more (2026-11-17): "I want to be able to
use every emoji. There should be a search funciton".

- **On the Budget page, before each category's name, a spot for its emoji.** A row with
  none shows a + there while the pointer is on it; a click opens the list, and the pick
  renames the category, with undo and redo. A click on an emoji there opens the list to
  change it. The spot is kept on every row, emoji or not, so names line up.
- **Edit and the New category window have a square before the name** that opens the same
  list. An emoji typed at the start of the name (the Mac's or Windows' emoji panel) moves
  into the square: it's the one picked, never a second.
- **The list is every emoji, with a box to find one.** The box finds by English or
  Mongolian words ("мах" and "meat" both find meat), a word that is just what was typed
  first, and Enter takes the first. First in the list, **For a budget**: 48 for what a
  household spends on (Tsagaan Sar's buuz, school fees, money sent home among them, from
  the budget review); then Unicode's groups, each with a button above the list that jumps
  to it. No emoji, at its foot, shows only while there's one to take off. Esc or a click
  away closes it as it was. It opens under the spot, or over it, kept inside the window.
- **The words come from Unicode** (emoji-test.txt and CLDR's English and Mongolian names),
  built into the app by `tool/gen_emoji.py`; nothing is fetched. Left out: skin tones and
  other variants of one emoji, and emoji newer than Emoji 13.1, which an older Windows or
  Android draws as an empty box. The emoji are drawn by the system's own font, so a Mac,
  Windows and Android draw them a little differently. CLDR's Mongolian names are a draft
  for Tanan's check like the app's own (#90).
- **The phone's New category page has the square too**, opening the same list from the
  bottom of the screen, its box waiting for a tap so the keyboard doesn't cover the list;
  an emoji typed from the phone's keyboard moves into the square the same way.
- **The emoji is the first thing in the name**, nothing stored apart, so it shows wherever
  the name does (the ledger's Category column, the menus, the phone) and the file needs no
  upgrade. Sorting and finding go by the words: 🛒 Groceries sorts under G, typing "gro"
  finds it first, and typing "Groceries" picks it rather than making another category.
- *Rejected:* **A**, the square in Edit and New category only, with no spot on the row
  (recommended: no width taken from every row); **B**, every emoji with an English-only
  search, in place of the short list. What was built takes B's every emoji, searched in
  both languages, with the short list first.

## Money counted once; exchanges, Had before the budget, and pay into another account (owner, 2026-11-17, #461)

From the leftovers of "The budget counts income against outflow, not the bank".

- **Money out is counted once, when it's spent** (owner's pick of two). Since the budget
  counts income against outflow, a credit card with a payment category counted twice:
  ₮500,000 of groceries on the Visa came off Groceries, and paying the Visa came off its
  payment category, so income was set against ₮1,000,000 for ₮500,000 that left. Now
  what is bought on a card or loan since the budget began counts in its category when
  bought, and paying the card counts in its payment category only for what the card
  already owed when the budget began, the first payments paying that off; a card's or
  loan's opening balance counts as owed then, whatever day setup dated it. A card paid in
  full each month needs no payment category; what was given to one stays in it, to move
  back. *Rejected:* counting it when paid, with a card's purchases kept in their
  category's Spent but off Not assigned (Groceries would show spending its money didn't
  pay for). This refines "A credit card or loan's payment is budgeted as a category,
  like rent" (2026-10-05): that is now for a balance carried in.
- **Money exchanged is gone from one currency and come into the other** (owner: "transfers
  won't be clean between cards of different currencies"). The sum has an **Exchanged**
  box, + in the currency it came into, − in the one it left, only while there is some.
  Past what there was, it is named under **Short** as "₮1,000,000 exchanged", not as
  short from October.
- **Had before the budget** (the owner's words, asked: "sure"). Money already in hand
  when the budget began isn't income, so assigning it read Assigned too much for ever.
  Settings' Budget card has a box for it per currency, saved with undo; it counts as
  income on the day the budget began, a **Had before the budget** box in that period and
  part of From October after. Empty, it counts nothing, as before. The first-time
  walkthrough (#475) is where a newcomer will meet it.
- **Pay filed under its category into another account is pay that came** (the owner asked
  whether it was counted but not added; it was added twice until its payday: in Income,
  and still expected). Now a row with its pay picked counts as that pay come, into any
  account in its currency. A plain Income row into another account is still not the pay:
  every pay files under the one Income category, so it can't be told from a gift, and "a
  gift into another account adds to the month" stands (budget review).
- **The Not categorized tab starts where the budget began** (owner: "yes"), refining
  2026-10-06's "this budget period's rows": every row still waiting since then changes
  From October, so each is listed.
- **Not changed:** unfiled pay lowering Income until filed ("I don't really think that
  needs to be fixed"); a first screen with no income reading ₮0, for the walkthrough
  (#475); Assigned below zero when money from before was moved out of a category in a
  period (owner: "it will just roll over to November"); no way out of Assigned too much
  on the card itself (owner: "Just leave it how it is"). *Rejected:* naming the box **Taken back** when more went back to Not assigned
  than was assigned in a period ("I hate the taken back idea").
- **Removed:** `IncomeFit`, `EnvelopeLine.backing` and `BudgetPool.money`, worked out
  and tested since #461 with nothing drawing them.

## The Savings step on the Budget page (owner, 2026-11-17, #487)

The owner, starting the Savings page's comb: "This is really important. I want the
budget screen to encourage them to feed money into these categories and track their
progress. I think there should be something on the budget page that shows what step
the user is on." Five reports (budget expert, layout, flow, words, a first-time user)
agreed on what was wrong: on payday nothing on Budget leads to savings. A newcomer
assigns to rent and bills until Not assigned reads ₮0 and stops; the Safety net is the
last row, under "Saved", which reads as money already kept. This lifts "no savings
suggestions yet" (2026-09) for the step they're on.

Of three sketches (A, a band under the sum; B, the step as the list's first section,
the Safety net moved up into it; C, four marks at the end of the title row and the
progress in the Safety net's own row), the owner picked **A** ("A is beautiful").

- **The band** sits under the sum and Assign what's planned, over the tabs: the step's
  picture (48), the four numbered marks as Savings draws them (done, the one they're
  on, skipped, to come), the step's name, a thin line of progress and its figures in
  Savings' own words ("₮600,000 of ₮1,800,000 · ₮1,200,000 to go"; "₮9,800,000 owed"
  or "1 of 3 debts paid off · ₮9,800,000 to go"), and one button, Savings' own
  **Assign ₮150,000 to Safety net**. The name opens Savings; the picture does nothing.
  The other steps, the guidance and Skip stay on Savings.
- **The offer is what's really spare**, never more than fills the step. From Not
  assigned it keeps back what is spoken for: what every other category's plan still
  asks in the period (bills and everyday amounts, counted as Assign what's planned
  counts them); for a category with no plan, what it was given in the same period a
  month before and hasn't been yet (so rent with no plan still has its money on
  payday); and the month's payment on a card or loan that no category pays (paid by
  transfer, it never comes off Not assigned). And it is never pay that hasn't come:
  Not assigned counts the 25th's pay on the 14th, and the safety net must be money
  that is there, so the offer keeps back the more of what is spoken for and what is
  still to come (the pay to come can cover the plans). Savings' button uses the same
  rule now; it held back only dated bills. Short of filling the step it is in whole
  units. A net that is overspent is offered what covers the hole as well, and isn't
  called full short of that (budget and code reviews).
- **When it speaks:** the button only in the period today is in (the step counts what
  the net holds today), only once the budget has begun (with nothing assigned no plan
  has spoken for rent), and only while something is spare. A later period shows the
  step and progress alone; a period that's over shows no band; under the first-period
  offer it waits (one thing asked at a time). All four done: no band. A month of
  expenses not known yet: the name and "It's a month of your expenses, kept apart."
  Step 4 has no figure (owner: "If they're at step 4, then yay").
- **One click, one undo, quiet**, as a typed Assigned is, except when the click fills
  the step: "Safety net is full: ₮1,800,000, a month of expenses." A fact, not praise
  (the writer's line: encourage with a fact, a figure and what this click changes).
- **A full step stays done until it is a tenth short** (owner: "I'll follow your
  recommendation"). A month of expenses comes from the budget, so raising Groceries by
  ₮100,000 left a full net ₮100,000 short and would send the band from step 2 back to
  step 1. When the app sees a fund step covered it notes the most the step has aimed
  for (`ready.reached.<step>`, no schema change, written by the app with no undo and
  nothing said). While the net still holds that much, the step is done until what it
  asks now is more than a tenth above the net. Money taken out of the net is different:
  it no longer holds what it was built to, so the step is the current one again at
  once. The note is raised, never taken away: whether a step is done then follows
  only from what ⌘Z puts back (code review: a mistyped amount that sent the month up
  cleared it, and undo left the band a step back). Two computers that each noted it
  keep the larger, unasked. Savings says a step done this way without "to go", and
  offers its Assign on the next fund step, not on both.
- **The band, Savings and the Safety net's row read one period**: the one the Budget
  page is on today, a paycheck when the budget goes by paycheck. Savings took the net's
  Left and the bills from the calendar month and Not assigned from the pay period.
- *Rejected:* B (rows would change section each time a step completes; a debt paid by
  transfer has no row and step 4 none; it reverses "Saved sits last"); C (no picture,
  and the row that feeds step 1 is below the fold in a small window, so the page tells
  without encouraging); a guided order that opens each Assigned box in turn (a mode to
  learn, and a proposed figure in a field); praise, percentages, "behind"; a button
  before the bills are covered.
- **Left as it is, for the owner to see in use** (budget review): a month with one
  big cost (a ₮400,000 repair, Tsagaan Sar, September's tuition) raises a month of
  expenses by more than a tenth, so a full net reads short that month and the next,
  then full again with nothing added; a card still in use and not marked "Paid in
  full every month" moves the band between steps 2 and 3 as it is bought on and paid;
  the band shows a level, not what went in this paycheck or when it fills at this
  pace.
- **Step 2: the band offers the month's extra** (the owner, asked whether Budget
  should ask for it: "I don't know. What do all you super smart people think?"; the
  reports said yes). While Eliminate debt is the step, an extra is typed on Savings,
  and the debt extra goes to first has a category its payments come out of, the band's
  button is **Assign ₮300,000 to Khan card payment**: what that category still wants
  this calendar month (its payment, from its plan or else typed on Savings, and the
  extra on top, no more than is owed), as far as money is really spare. One click,
  one undo, into the period today is in. When that debt is paid off the button names
  the next one's category. No extra typed, no category paying the debt, or no payment
  known: the step and what is owed, and no button.
  - **The row's own ask is unchanged.** The sketch's question had "Khan card payment"
    itself ask ₮250,000 instead of ₮150,000, so Assign what's planned would take the
    extra too. That changes what a category asks everywhere it is read (the paycheck
    split, a bill's paid mark, the forecast, the phone, a month of expenses, which
    would grow by the extra and reopen step 1), so the band asks and the row doesn't.
    For the owner to see in use.
- **The phone's Budget** (2026-11-18) opens its list with the same band: the picture
  (44), the four marks, the step's name, the bar the whole width and its figures under
  it, wrapping rather than cut. No button and no link: the phone records and checks
  (ADR 0005), there is no Savings page on it, and the Safety net's row is a tap away.
  It is worked out on the phone from the ledger the computer last wrote, for the
  period that copy was made in (the one the rows read), and it counts what the phone
  has recorded in the Safety net since, as the net's row does. A debt paid from the
  phone moves step 2 once the computer has it. Before the budget has begun the phone
  shows it too: the computer holds it back there so as to ask one thing at a time,
  and the phone asks nothing. The preview's made-up figures have no band.

## Counting a cash account (owner, 2026-11-18, #119)

The owner asked for #119 to be done (in September: "not yet"). The interaction designer
and the budget expert worked it out; three sketches, live
(<https://claude.ai/artifact/4vzCMSNxGPDQ2rgksBpVYA>): A, Count in the header where
Reconcile sits on a bank account, the difference following late receipts; B, the count
as a row typed into the register's Balance column, ticking rows and fixing the
difference; C, the count only a check, the person adding the row. The owner: "A".
Rejected: B (a late receipt for a day already counted is spent twice until the next
count, and the ticks and a fixed difference protect nobody: nothing checks cash but the
count) and C (the budget doesn't see the gap until it is typed, and every count is one
more chore).

- **On the phone too** (owner: "Both"): the owner's wife carries cash and enters
  receipts on the phone.
- **As many cash accounts as people want** (owner: "Let them make multiple if they
  want"): one per wallet, or one for the wallet and the jar; the app doesn't say which.
- What A was drawn with, to build: **Count the cash…** where Reconcile is; the day
  (today) and "In the wallet" (empty, the cursor in it); a sentence with real numbers,
  "The rows say ₮117,000. You counted ₮100,000. ₮17,000 less than the rows."; the
  difference to Not categorized unless a category is picked (no guess; Balance
  adjustments is never spending, and cash that went is); the button says the act and
  the amount. The count keeps the counted figure, and the difference row is always it
  less every other row dated up to the count, so a receipt for an earlier day that
  arrives later makes it smaller by itself, said on that row's popup. Nothing is
  locked; Undo this count stays. No tick or clock on a cash row: a row above the last
  count is counted. The header: "Counted on 11.18 ₮151,500 · Since then −₮34,500 · 4
  rows" over what should be in the wallet now. No row already in the ledger changes.
- **Separate wallets** (owner, 2026-11-18: "This is the benefit of allowing for
  multiple cash accounts. You can have Jim's wallet and Linda's wallet so they can
  track them separately in the same app").
- **The difference is saved once, as on a bank account** (owner, 2026-11-18, of the
  count's difference following late receipts, which made it ask whether a count was
  of the end of its day or of the moment: "The count thing is weird. Why are we doing
  it that way? Just treat it the same way we treat the other accounts"). What sketch
  A drew as the difference following the rows is gone: the count is measured against
  what the rows hold through its day when it is saved, and its row is an ordinary row
  from then on. A receipt for an earlier day that comes in later changes the balance,
  as on TDB Checking, not the count; nothing changes by itself, and there is no popup
  for it. The two reviews' points about the moving difference (a count that loops
  when its row becomes a transfer, the popup's wording, a morning count holding the
  day's lunch) went with it.
- **A first count makes the opening balance** (owner, 2026-11-18, of a new wallet's
  first count going to Not categorized as money in: "this should be opening
  balance"). A cash account with no opening balance that holds more than its rows
  say gets the extra as its opening balance, dated at its first row (or the count's
  day when it has none), and the count's own row is ₮0. That takes in a wallet
  started at ₮0 with receipts typed since, which is missing its opening balance
  too. Less than the rows is still missing money to a category: a wallet doesn't
  start below nothing. The panel: "₮105,000 more than the rows: with no opening
  balance yet, this becomes it", and "Make ₮105,000 the opening balance and save
  the count"; one Undo takes both rows.
- **Built** (0.107.0, schema v28), the computer's half:
  - **A count is its difference row**, which keeps what was counted
    (`transactions.counted_minor`): no table of its own, so it goes to the other
    computer, into Undo and through the folder as any row does. Its payee reads
    "Cash count" and its memo "counted ₮40,000". A count that matched is a row of ₮0,
    kept in the register so it can be found and deleted.
  - **On a cash account**: no tick or clock on rows, no Uncleared tab (a filter by
    cleared state carried over from a bank account shows everything), cash rows not in
    All accounts' Uncleared, and the header is the balance, "Counted on 09.16
    ₮40,000" (the newest count), and Count the cash… where Reconcile is. Nothing
    before the first count.
  - **The panel**: Counted on (today; no day ahead), Cash counted (empty, the cursor
    in it), "The rows say ₮86,500. You counted ₮40,000.", "₮46,500 less than the
    rows" (or more, or "Matches the rows" in green), The difference (Not categorized
    first, then the categories and Income), Cancel and "Put −₮46,500 in Not
    categorized and save the count" (or "Save the count"). Enter saves, Esc closes
    the list then the panel. With nothing typed: "Type how much cash you counted".
    Saved: "Cash wallet counted · −₮46,500 to Not categorized", one Undo.
  - **The upgrade adds one empty column**: no row is a count, nothing is shown or
    counted differently, and a phone needs a build at or after it to read the folder.
- **On the phone** (0.108.0, the owner's "Both"): Accounts has **Count the cash**
  under a cash account's balance. Its page is the panel phone-sized: the account,
  Cash counted on the amount pad (empty until counted), the same sentence and
  result, The difference (Not categorized first, then Income and the categories in
  the account's currency; no New category: it would only hold a count), and one
  Save that says the act and the amount. The day is today: a count is of the cash
  in hand. Saved, the page closes with "Cash wallet counted · −₮36,000 to
  Groceries" and Undo; the wallet's balance is then what was counted, plus what is
  typed after. The count waits with the phone's entries ("Cash wallet counted",
  its amount and day, Delete) and counts in "1 entry isn’t on your computer yet".
  - **The computer saves it as its own Count**, against what its rows hold through
    the count's day when it takes it in, so a row the phone hadn't seen yet is in
    the difference it saves. When the phone's copy is from an earlier day, the page
    says how old it is and that the computer works the difference out again.
    Every phone's entries and counts come in in one order: before a count, what was
    typed before it or is dated before its day, from any phone; then the count. So
    lunch typed after a morning count, on either phone, isn't counted as missing
    money, and a forgotten purchase from the day before isn't counted twice. A
    category deleted since, or in another currency, gives Not categorized. The popup
    says it in the computer's words ("Cash wallet counted · −₮30,000 to Not
    categorized"), and its Undo takes the count's rows out with the rest.
  - **The phone measures as the computer does** (0.108.1; owner, 2026-11-19, of a
    phone whose "The rows say" took in a row dated after today: "The phone should be
    the same as the computer"). Its "The rows say" is what the rows hold through the
    count's day, with what waits on the phone dated through it; a row dated ahead
    isn't in the wallet yet, so it isn't in the count.
  - **What is typed after a count waits for it** (the code review: an older
    computer took the lunch typed after a count and not the count, and a newer one
    then counted the lunch as missing). The phone sends a cash account's first
    waiting count, and the entries touching that account made before it or dated
    before its day; the rest stay on the phone, in its waiting list, until the
    computer has taken the count. A computer before 0.108.0 never takes a count, so
    behind one it waits for a newer computer.
  - **The phone's balance keeps what the count found**: each waiting count carries
    what the phone showed when it was saved, and the balance is off from the
    computer's copy by counted less that, so a newer copy doesn't undo it.
  - **A count that can't go in says so**: its account deleted, archived or not cash
    on the computer, the waiting row reads "This account isn’t a cash account on
    your computer now, so this count can’t go in", with Delete, and holds nothing
    back.
  - A second count waiting behind a first is an ordinary count: the first makes the
    opening balance or finds one, so the second never offers to.

## The register on the phone (owner, 2026-11-20, #527)

Three sketches at phone size: **A** a tap on a row opens a sheet of actions, with the
register one tap in from Accounts; **B** swipe right to mark cleared and left to
delete, a tap opens the entry screen filled in; **C** the Ledger tab is the register,
a chip narrows it to one account, Add opens the pad, and a tapped row opens where it
is. The owner chose **C**. A (recommended) and B are not built.

- **Ledger is the register** (0.118.0, first piece): the phone's first tab shows every
  account's rows, newest first, each with its cleared mark, payee, category (and
  account, while All accounts is shown) and a signed amount in the computer's words.
  The chip at the top (All accounts, or one) narrows it; the filter tabs are the
  computer's (All, Uncleared, Scheduled, Not categorized with its count) and each is
  offered only while there is something for it; a search looks in payee, memo,
  category and amount. Day headings are Today or the date.
- **Add a transaction** opens the amount pad on its own page with a back arrow; the
  Budget page's categories open it too. Everything the pad did stays.
- **A tapped row opens where it is** (0.119.0, second piece), as its fields: Payee,
  Amount with the pad's +/− button, Category (a list of the ledger's categories in the
  row's currency), Date and Memo, then Save and Cancel; a second tap on the row closes
  it. Save writes into the phone's own ledger, as a change the computers see, and says
  "Name edited" with Undo in the bottom bar. A refusal is said in the ledger's own words
  under the fields. A reconciled row's date and amount are locked and say so. A split, a
  transfer or an opening balance shows its Date and Memo only. Still to come in #527:
  a ⋯ with Mark cleared, Move to another account and Delete, a split's lines, Confirm
  on a scheduled row, a bill's "Paid on…?", the payee's category remembered (#403).
- **A split's lines** (owner, 2026-11-20, 0.121.0; picked A of three): an open split row's
  Category box reads "Split · 3 categories" and opens the entry's own split page on the
  row's lines, with the total fixed at the row's; Done returns to the row, and Save says
  what is left or too much before writing anything. The lines go to the ledger with the
  row, one change, one Undo. A reconciled split keeps its total and date locked; its
  lines' categories can change. Rejected: lines as fields inline (crowded past three
  lines) and a bottom sheet (a pattern nothing else on the phone uses).
- **Confirming a scheduled row** (owner, 2026-11-20, 0.122.0; picked A of three): a
  scheduled row opens in place like any row, dated today, and its button says **Confirm**
  in place of Save; its ⋯ has **No bill this time** in place of Delete when it is a
  category's bill. Confirm is the computer's: the row becomes real, and a payday's or a
  plan's next one is scheduled, in one Undo that takes both back; a date after today is
  refused in the ledger's words. No bill this time skips the bill and keeps its money for
  the next, with Undo. Rejected: a Confirm button on every scheduled row's face (a bill
  that varies is confirmed at the wrong figure until fixed) and a swipe (hidden, with no
  visible control).
- **A bill asked about on the phone** (owner, 2026-11-20, 0.123.0; picked A of three): a
  row already in that may have paid a scheduled bill is asked about in the register, as the
  computer's "Paid on 10.13?": a line under the bill's row, and "Did this pay the Rent
  bill?" under the row that may have paid it, each with Yes and No. Yes on a row near its
  bill pays it (the bill goes and the plan's next is scheduled); a payment far less, part,
  far more or two or three bills' worth opens a page with the computer's answers as
  full-width buttons. No keeps the bill and stops it asking about that row. A row taken as
  a bill paid has **Not this bill** in its ⋯. Each is one Undo. Rejected: a sheet right
  after Save (it interrupts saving, and closing it leaves the question unanswered) and
  asking only in the Scheduled tab (a person who never opens it is never asked).
- **Money that came short, and remembering a category, on the phone** (0.124.0; the
  first the computer's own rule, the second the owner's pick of A of three). Confirming a
  scheduled payday or other money in for less than planned says "₮… less than planned:"
  in the open row, with **Still owed, due 12.01** or **Paid in full**; Still owed is
  chosen when more than a tenth is missing, as on the computer, and leaves the rest
  scheduled, in the same Undo. A bill that came in lower owes nothing more. A row with a
  payee and a category not yet remembered for it has a box, **Remember this category for
  this payee**, off until ticked, under its Category in the open row and at the foot of the
  amount screen's fields; it saves with the row, and the row's Undo forgets it too. It
  reaches the computers as the payee's rule, a change like any other. Rejected: a button
  on the saved row's bar (a missed bar is a missed chance) and remembering on its own (a
  guess filled in, which one wrong one-off shop would carry to every later row).
- **Budget on the phone** (owner, 2026-11-20, #528; picked A of three): the sum at the
  top, then the categories as rows showing the name, Left and the bar; a tap opens the
  row where it is, as the register's rows do, with Assigned, Spent and Left, an
  Assigned field, **Assign what's planned**, **Move money**, **Edit**, **Add a
  transaction** (what a tap does today), and a ⋯ with Skip this bill, Archive and
  Delete. Rejected: a page for each category (every change a page from the list) and
  the computer's two tabs with a bottom sheet (a pattern nothing else on the phone
  uses). Cut into pieces, each its own change: the sum at the top (the computer's terms,
  all of them, so it adds up: its model is lifted out of `ui/budget.dart` first), the row
  opening in place with its figures, Assigned and Assign what's planned and Clear
  (`_beganBy` and `_budgetRows` lifted out of `ui/ledger_screen.dart` so the phone writes
  amounts as the computer does), Move money, Edit with the four type cards, skipping a
  bill, groups, archive and delete, the Income tab. The Savings step band stays.
  Assigned's piece (0.127.0): the open row's Assigned is a field that takes what is
  typed (kept on Done or on leaving the field, once), **Assign what's planned · ₮…**
  shows while the plan asks for more than is assigned and sets Assigned to the plan's
  amount, and **Clear Assigned** shows while there is something to clear; each is one
  change the computers see, with a snack bar and Undo, and a category made on the
  phone and not in the ledger yet has none of them. The row's own, not the whole
  page's: the computer's page-wide Assign what's planned and Clear stay on the
  computer for now.
  Move money's piece (0.128.0): the open row's **Move money** opens a page, the
  computer's box phone-sized: this category on one side, a list of the other (Not
  assigned first, then the categories in its currency, each with what it has left),
  Swap, an amount (what it is short, when it is), and Move. What would be overspent is
  said in coral before Move, which goes ahead anyway; one change with Undo. The page
  has no section headings in its list (the computer's groups by type): a phone's list
  is short enough, and it is cheap to add.
  Edit's piece (0.129.0): the open row's **Edit** opens the phone's New category page
  filled in from the category's plan and type (the four cards, two to a row, its
  Paid from, name with its emoji); **Save** writes the name, plan, type and Paid from as
  the computer's Edit does, in one change with a snack bar's Undo, and the page offers no
  currency for a category already in the ledger (the computer's change of currency takes
  Assigned back and removes the plan; it stays on the computer for now). A name another
  category has is refused on the page as it is for a new one, not merged. The group,
  note, Archive and Delete are the next piece (In a month of expenses? stays).
  Skipping a bill (0.130.0): as on the computer (owner, 2026-11-03: skipping is the
  category's Edit's, saved with Save), a bill category's Edit has, under its plan, "Bills
  in this period" (Payments for a card or loan) with a switch for each bill that can be
  skipped and each already skipped ("Bill on 10.11"); a flipped switch is acted on by
  **Save**, in the same one change and Undo as the rest of the Edit. No sketch was drawn:
  the owner's computer design is carried over unchanged, in the page's own card.
  Group, note, Archive and Delete… (0.131.0): under the bills, a card with **Group**
  (a list from the bottom: No group, New group…, the groups there are; only for a
  Day-to-day category that isn't the Safety net, as on the computer) and **Note**, both
  saved by Save in the Edit's one change and Undo; then a card with **Archive** and
  **Delete…** (neither for the Safety net). Archive asks nothing and says the computer's
  sentence, with Undo. Delete with rows filed under it asks where they move, **Not
  categorized** to start with (a default, not a required choice) and the computer's
  sentences, then goes ahead; with none it just goes; each has a snack bar's Undo. No
  sketch: the computer's design carried over, as the owner's skipping bills was. Left for
  later: In a month of expenses?, which stays on the computer for now. After the two
  review passes (owner, 2026-11-20): Delete asks whenever there are rows to move or money
  to go back, and the dialog says that money ("₮… assigned to X goes back to not
  assigned") before anything is done, not only afterwards; while the page holds changes
  Save would keep, a line under Archive and Delete says they aren't kept (said, not
  stopped); **Show archived (n)** on Budget, above Recent problems, opens the archived
  categories, each with **Show in menus** and a snack bar's Undo, as the computer's
  Budget has it.
- **Figures made up** (the demo key Play's review uses, the preview) have no rows to
  show, so they still open on the pad.

## The Income page on the phone (owner, 2026-11-20, #528)

Three sketches at phone size for the computer's Income tab: **A** Spending and Income
tabs as on the computer, an income opening in place with its days, account and what came
(the recommendation); **B** no tab, an INCOME section at the top of the Budget list;
**C** the sum's Income line opens a page of the period's paydays by date. The owner
chose **C** ("I like C the best"). A and B are not built.

Built (0.132.0): the **Income** line of the sum at the top of the phone's Budget has a
chevron and opens **Income in November** (**Income until 10.14** when the budget runs
by pay periods). It holds, for each currency, the sum's own figure and "₮… received ·
₮… still to come" (the same words as the computer's Income tab, so the two agree), then
**Paydays**: one row for every payday of the period, by date, with the pay's name (what
the person called it, else who pays it, else Income, as `payTitle` says), the account it
goes into, the amount and one word, **came**, **still to come** or **didn't come** (the
day went by without its pay, which the sum doesn't count on, #234). Under it, as on the
computer, "₮… more came in and is still in Not categorized". With no regular income it
says "Regular income not set up", or that they said they don't have any. The paydays
come from `paydaysIn` in `domain/budget.dart`, which shares `periodPay`'s reading of
what came (`_payTied`), so a payday's word matches the sum; a pay that came is spent on
a schedule's paydays in date order. It only reads: regular income's **Edit** and **Add
regular income**, the pay form's own sketches at phone size, are the next piece. The
computer has no list of paydays by date; this is the phone's own way of answering "when
does money arrive", the owner's pick. The Mongolian is a draft until Tanan checks it
(#90).

## Regular income on the phone: Edit and Add, one page (owner, 2026-11-20, #528)

Three sketches at phone size for the computer's pay form: **A** the form on one page,
the computer's fields carried over, with Cancel and Save pinned at the foot; **B** three
short steps (who and where, how much, how often); **C** one sentence whose underlined
parts are tapped. The owner chose **A**, after the design committee (layout, words, flow,
first-time reader): three of four picked A and none C. C can't be put into Mongolian (the
verb comes last and every part takes a case), and its parts are small and not seen to
be tappable; B costs three screens to change one amount after a raise, and its amount
step was never drawn.

Built (0.133.0): under the paydays, **Your regular income** lists each income with its
amount, days and account and an **Edit**, then **Add your regular income** (**Add regular
income** once there is one) and, while there are none, **I don't have regular income**
(**Ask me again** after it). The page both open is the computer's pay form on one
scroll: Name, From, Paid into; **How often** with its days or dates, **First payday**,
**On a weekend**, and **Ends**; then **The amount is** (About the same each time · It
varies), for twice a month **Both paydays bring the same amount · The two paydays bring
different amounts**, and the amount, with "Type what is actually deposited into the
account, after tax." under it. How often is the answers a category asks (`PlanAnswers`,
the Custom… page), without Once or Every payday, which are a category's. The two
questions about the amount stay separate: *It varies* means the least that is counted
on, which twice a month needs as much as any other. Cancel and Save are pinned above the
keyboard; above them the next payday, or what is missing. **Save is never greyed out**
(warn, don't block): with something missing it says so in coral and a missing name takes
the cursor. Leaving a form with changes asks **Leave without saving?** (Keep editing ·
Leave); an untouched one just closes. A new income opens on its name with the keyboard;
an Edit opens with none. **Stop counting on this income** (the computer's words) is last,
away from Save, and asks first with this income's own figures ("Jenny's job stops. ₮… still
to come on 11.25 won't be expected. Paydays that came stay."), saying which categories are
set by its pay periods and that they go by the month; then it goes ahead. Save, Stop and "I
don't have regular income" each reach the computers as ordinary changes and have an Undo in
a snack bar. The computer's explaining card and its last-paychecks line are not on the
phone. Rejected: B and C as above; dropping *It varies* for twice a month (it would lose
a pay that varies). One line was added over the sketch: "Each payday above comes from one
of these." under the list's heading, since the reader took the list as the paydays entered
twice. The Mongolian is a draft until Tanan checks it (#90).

## Accounts on the phone: the header on the Ledger tab (owner, 2026-11-21, #529)

Three sketches at phone size for the computer's account header, forecast, Net worth and
account menu: **A** an account opens in place on the Accounts list, its forecast a page of
its own; **B** an account is its own page (header, forecast, then its rows); **C** the
Ledger tab carries the header when one account is chosen, the forecast opening there, and
the Accounts page is only for Net worth and managing accounts. The owner chose **C**
("Let's use C"). A and B are not built. The reason it won: the register already narrows to
one account, so B would list the same rows twice, and the header is where Reconcile (#530)
belongs.

Built (0.134.0): **Accounts** (the button beside Budget's title) has **Net worth**, each
currency on its own line with what archived accounts hold under it, then **Bank**, **Cash**
and **Credit** with each balance and, in coral under it, "Runs out on 12.01" when it goes
below zero within sixty days (the sidebar's rule, `shortSoon`), then **Add account**. A tap on
an account opens the Ledger narrowed to it. With one account chosen the Ledger's rows start
with a card: **Working** (**Owed** on a card), **Cleared** and **Uncleared**, "Last
reconciled on 10.31" or "Never reconciled" (none of the three on a cash account), and the
forecast's own headline in the computer's words ("Runs out on 12.01 · up to ₮500,000 short",
"Lowest ₮… on …", what a card will owe), coral when it runs short, with **Forecast**
beside it. That opens the range (To income while there is pay · 30 days · 90 days · 1 year ·
Custom…, the one choice for every account, kept in the ledger as on the computer and a
quiet view with no Undo), a small chart (a step at each bill or money in, coral below zero, its
lowest day marked), the detail line and the first eight bills with their dates. The card and
the tabs under it scroll with the rows, so a long forecast can't push them off a small
screen. `forecastOf`, `shortSoon` and `forecastSays` are the computer's, lifted out of its
screen (`domain/forecast.dart`, `ui/forecast_words.dart`) so the two say the same thing.

**Add account** is the computer's page on one scroll with Cancel and Add account pinned: Name
(empty is "New account"), Type (Bank account · Cash · Credit card or loan, each with its hint),
Currency (can't be changed later), for a card or loan its interest rate with a month or a year
(a rate that looks typed under the wrong period is said with its numbers and kept as typed),
and what it starts with and on which day, which the computer asks on the next screen. A
number that can't be read is said, not stopped at. The ⋯ beside the account chosen has
**Rename**, **Change to bank account / credit card or loan**, **Payments come out of** (a card or
loan), **Archive…** and **Delete…**; the last two say exactly what they leave behind first
(`archiveWarnings`, `deleteWarnings`, lifted out of the computer's accounts page into
`ui/account_words.dart`) and then go ahead. Each has an Undo in a snack bar (the computer's
Delete has none on its toast; the phone has no ⌘Z, so it gets one) and reaches the
computers as an ordinary change. Left for #530: Reconcile and Count the cash in this
header. The Mongolian is a draft until Tanan checks it (#90).

After the two review passes (owner, 2026-11-21; decided by me, along the owner's rules):
Add account's write is one change (the account, its rate and what it starts with, so a
failure leaves none of them) and its Undo is all or nothing: a row entered in the account
since leaves it and its opening balance as they are and says "couldn't save" instead of
removing only the opening balance. Rename and Change to… on an account another computer
deleted say so. **Archived accounts** are listed at the foot of Accounts ("Archived
accounts", each with what it holds and **Show again**, with Undo), the way back the
computer has in Settings; they still count in Net worth. The Accounts page's "Runs out" and the
header share one worked-out spending per ledger, as the computer's do. A card's header
reads as the computer's does: what is owed, positive, never coral. Owner, on the review's questions: Delete on the phone keeps its Undo in the snack bar
("You can't undo a delete on the phone?"), and the computer's Delete gets one on its toast
too ("We should probably have an undo button on the computer then"; it had only ⌘Z), and what an account starts with is asked as on the
computer, with no warning about its date ("whatever the desktop app has"). Left on the board
(#589): Change to… runs at once as on the computer (its warning is in the toast), and Count
the cash and Reconcile belong in this header with #530.

**An account's ⋯ is Edit…, Archive…, Delete…** (owner, 2026-11-21: "Yes, 'Edit...' is what's
expected in a program"), on the computer (beside the account's name and on a right-click in
the sidebar) and on the phone. Rename, Change to… and Payments come out of went into **Edit**:
Name, Type (Bank account or Cash, as it was made · Credit card or loan), for a card or loan its
Interest rate (a month or a year) and Payments come out of, then Cancel and Save, all saved
as one change with Undo (`editAccount` in `data/account_edit.dart`, which both apps call).
A changed Type says what it does before Save, with the real numbers (owner: "there should
probably be a warning here"): "Khan Bank becomes a credit card or loan. Its starting balance
of ₮400,000 becomes ₮400,000 owed, so Net worth goes from ₮3,120,000 to ₮2,320,000.", or that
its rows keep their amounts and Net worth stays the same when nothing turns round
(`openingThatFlips`, `accountKindSays`). Save is never held back. A click on the account's
name on the computer still renames it in place. *Rejected:* "Change to…" as its own item,
which ran at once with its warning only in the toast afterwards.

## Reconcile on the phone: in the account's header (owner, 2026-11-21, #530)

Two sketches at phone size, both live
(<https://claude.ai/artifact/J9thSQjtzk9ceErQrtC2jD>): **A**, the header's card becomes the
reconcile as on the computer, the rows under it cleared by a tap; **B**, a page of its own
like the phone's Count the cash, the bank's number first, the rows only behind "Show the 7
rows not reconciled" when it doesn't match. The owner: "Let's go with A." *Rejected:* B. On
the phone most rows are still uncleared when a reconcile starts (nothing imports there yet),
so going down the list is the work, and B put the list behind a tap.

Built (0.135.0), the computer's reconcile with its words, sums and hint (`clearedThrough`,
`reconcileHint`, `db.reconcile`), no new words:

- **Reconcile** is an outlined button beside "Last reconciled on 10.31" in the account's
  header on the Ledger tab; not on a cash account.
- The card turns gold-edged: **Statement date** (today; the picker stops at the last
  statement and at today), **Bank balance** ("Bank says you owe" on a card), empty with the
  cursor in it and "Not the “available” balance" until something is typed, **Cleared
  here**, and **Off by**: "Matches" in green, or the amount in coral with "Bank is lower"
  or "Bank is higher" and the computer's one-row hint, else "Clear the rows your bank shows".
  The card stays put while the rows scroll under it.
- The rows are those not yet reconciled through the statement's date, under "Not
  reconciled, through 10.07" and "Cleared balance". **A row's symbol is the button**: a tap
  clears it or takes that back, with no snack bar (the symbol changing says it); the rest of
  the row still opens it to fix an amount. A cleared row says the cleared balance after it.
  No tabs, search or bill questions while it is open; **Manually add a transaction** stays
  over the rows, as the computer keeps Add, for a row the bank shows and the ledger lacks.
- **Cancel** and the gold **Lock 3 transactions** (dimmed until it matches; "Mark
  reconciled" when nothing is left to lock) take the place of the Ledger and Budget tabs.
  While it is off, the button is outlined and names the way out with its amount: "Take
  ₮8,000 off the balance and lock". Back on Android leaves the reconcile, not the app.
  Cancel keeps the rows as they were ticked, as on the computer.
- Locked: "TDB Checking reconciled through 10.07 · 3 locked" (and "· ₮5,000 adjustment
  added") with Undo.
- **Undo this reconcile** is in an opened locked row of the account's newest reconcile,
  under "Reconciled on 10.07 · date and amount locked", whenever it was done; its snack bar
  says "Reconcile of 10.07 undone · 3 rows back to cleared", with Undo.
- **A cash account's header** has "Counted on 10.05" over what was counted, and **Count
  the cash** where Reconcile is, opening the count page the phone already has. Count the
  cash stays under the account on Accounts too.
- A reconcile and its undo reach the computers as ordinary changes (`PhoneReconcile`,
  `PhoneUndoReconcile`, `actOnReconcile` in `data/phone_sync.dart`).

After the two review passes (decided by me, along the owner's rules):

- **The adjustment says what it does first while rows are still uncleared** (warn, don't
  block): on a phone nearly every row starts uncleared, so the bank's number typed against
  thirty unticked rows offered "Take ₮310,000 off the balance and lock" as the only lit
  button. With rows through the date still uncleared it asks first: "30 transactions through
  10.07 aren’t cleared, and stay that way." and "Working will be ₮390,000." ("Owed will
  be…" on a card), then Cancel or the same button again. With none left it is one tap, the
  case nobody can find.
- **No adjustment is offered while the number is being typed**: every digit on the way is
  a difference. The dimmed Lock shows until the keyboard is put away, which a tap anywhere
  else or a drag of the rows does (an iPhone's number pad has no Done). A minus can be
  typed, for an overdrawn account.
- **The adjustment is only ever the amount on the button**: a row cleared since (a tap not
  yet drawn) and it is refused with "The cleared rows changed · check the difference
  again" (`db.reconcile(adjustBy:)`). A second tap on a symbol waits for the first.
- **The folder isn't looked at while a reconcile is open**, as on the computer (ADR 0005),
  and is the moment it is locked or left.
- **Undo this reconcile leaves its adjustment row in the account**, as the computer's does
  (owner, 2026-11-21, asked whether the later undo should take a "Take ₮8,000 off the
  balance and lock" row out with it: "parity with the machine"). The Undo on the message
  right after locking removes it, on both.
- Left on the board (#591): a row's cleared balance doesn't match the bank's line until
  every older row is ticked; a snack bar covers Cancel and Lock for its six seconds; a
  tick's symbol waits for its save.

## Import on the phone: the file's table, as on the computer (owner, 2026-11-21, #531)

Three sketches at 390 points, each for the first file into an account, when the columns
have to be checked ([canvas](https://claude.ai/artifact/46oxg9YbZFyjcFqrPX33Eg)). The
owner: "Let's go with A".

- **A, the file's own table scrolled sideways (chosen).** The computer's import window as
  a page: "Import into TDB Checking" with the file's name, "Choose what each column
  holds…", the file's first rows in their own columns with a choice over each and the
  file's name for the column under it, the table running off the right edge. Then the two
  counts, what needs saying, and Cancel and Import pinned at the bottom.
- *Rejected, B:* the file's columns as lines down the page, one row's values beside them
  and arrows to step to another row (what I recommended: no sideways scrolling).
- *Rejected, C:* two rows of the file drawn as the ledger would show them, the columns
  opened only by "Not right? Change columns". It asks less than the computer does.

The same in every sketch, and built with A:

- **Import transactions…** is in the account's header card, filled blue, beside Reconcile,
  under "Last reconciled on 10.31": at phone width there is no room for it beside the
  green "Manually add a transaction", and both are about matching the bank. A cash account
  has none, and All accounts has no header.
- The phone's own file picker offers every file: a bank's file comes out of Drive or a
  mail app under whatever type that app gives it, and the app tells the kinds apart by
  what is in them. One it can't read, or one with no dated rows, is said in a bar in the
  computer's words.
- Columns set on the computer come to the phone with the ledger (they are a setting in
  it), so a file shaped like the last one opens on "Read with the columns you set for
  this account last time." and **Change columns**.
- The counts and every line under them are the computer's, from the same sums
  (`data/import_figures.dart`): rows the opening balance already counts with the choice
  to move it, another currency, rows with no amount, a balance that doesn't add up, the
  cleared balance against the bank's, an overlap with **Leave the new rows out**,
  **Same purchase: take the bank's ₮…**, typed rows the file lacks.
- After Import the person is back on the account's rows with the computer's sentence
  ("Imported 3 rows · 2 typed rows now cleared · 1 in “Not categorized”") and **Undo**.
  A row a remembered payee files in a bill's category pays the bill, in the same undo.
  The import reaches the computers as ordinary changes (`PhoneImport`, `actOnImport` in
  `data/phone_sync.dart`).
- Nothing of the file is kept but the rows. A phone's picker hands the app a copy of the
  file in the app's own storage (an iPhone's in its temporary folder, Android's in a
  folder inside the app's cache), which is deleted once read, and never a file anywhere
  else (`data/picked_copy.dart`). `PRIVACY.md`'s line ("the App reads it on your device.
  The file is never sent anywhere") holds and is unchanged.

After the two review passes (decided by me, along the owner's rules):

- **The folder isn't looked at while a file is picked and its page is open**, as the
  computer holds it under its import window: the counts are of the ledger as it stood.
  It is looked at the moment the page closes. Should the ledger still change under the
  page (a look already under way), what each row would do is worked out again, and after
  an Import the ledger refuses.
- **While the rows are being written the page can't be left** (Cancel is dimmed and Back
  waits): left then, the rows would be in with nothing said and no Undo.
- **The bar after an import stays 15 seconds**, not the 6 of an entry's: it is a whole
  file's rows in a sentence of several parts, and its Undo is the phone's one way back.
  An Undo the ledger refuses says so.
- **A column's choice is on two lines** where it needs them, so "Amount (+ in, − out)"
  keeps its signs at 150 points; the page's title takes a long account name on two lines,
  and the file's name is whole under it.
- A row that can't be tied to its bill is left to be asked about and the rest go on, as
  on the computer.
- Left on the board: the same days imported on two devices before they have seen each
  other, where one cleared a typed receipt and the other brought the bank's row in as
  new, ends in the whole-ledger question (#594).

**"Or import a file from your bank" on the phone's Add account** (0.137.0), as on the
computer's new account (owner, 2026-10-06): an outlined blue button under the balance,
for a bank account or a card, offered only while no balance is typed (with one typed,
there is nothing for the file to answer). It adds the account with no balance and opens
the picker over its rows. Any import into an account with no rows yet is the computer's
new-account import, from the same sums (`importStart` in `data/import_figures.dart`): the
rows come in from the budget period's first day when the file reaches back before it,
**Start from** a tap away from the phone's day picker, "N earlier rows left out" with
**Whole file**, and the green line "This file starts at … and ends at …"; a file with no
balance asks what is in the account today, in a field under the question. The opening
balance it writes is in the import's one Undo. The Added bar's Undo is the account's;
the import's bar replaces it.

**A file sent to BetterBudget from another app** (0.139.0): Share or Open with from the
bank's app, Files or mail, on Android and iPhone, as #531 set it out. The page "Which
account is this file for?" has the file's name under it, then its days ("Rows from 11.01
to 11.30", read with the columns guessed: a statement is known by its days more than by a
name like `statement.xls`), and each bank account and card as
a line under the Accounts page's headings (Bank, Credit), cash left out. Nothing is
picked; a tap is the answer and the import page opens for that account; the close button
leaves the file. With one bank account or card it isn't asked; with none, the bar says
to add one on Accounts first. A file that can't be read, or has no dated rows, is said
before anything is asked. A file sent while an import or a reconcile is open waits until
it ends. After its rows are in, the Ledger shows that account. The file is read into
memory and nothing of it is written: on Android a small activity reads it while the
sending app's permission holds and brings the app's own window forward (so no second
copy of the app opens inside the other app); an iPhone deletes the copy iOS puts in the
app's Inbox once read. `PRIVACY.md`'s line holds.

**A statement locked with a password** (0.139.0, computer and phone): an Excel file saved
with a password says "statement.xlsx is locked. Open it in Excel or Numbers (type its
password if it asks for one), save a copy without a password, and import that copy."
instead of "the file may be damaged", which sent the person back to the bank for the
same locked file. Not Google Sheets, which refuses such files; and "if it asks", since an
old .xls that is only protected is encrypted with Excel's built-in password and opens
without asking. The app doesn't ask for the password: it would have to decrypt Excel's
formats itself, for a case the person can get past in the app that made the file.

**Show on the phone's import bar** (0.139.0), as the computer's popup has: when a row
may have paid a bill, or a transfer may be the same money twice, the bar's words have
**Show** under them (Undo stays the bar's own button). It opens that row where it is, on
its account's Ledger, scrolled to it, with the bill's question under it. The bar stays
up with its Undo: whoever checks a row may find they want the whole import back.

After the two review passes on these (decided by me, along the owner's rules): Show
does nothing while a reconcile is open, so it never ends one; it opens the earliest row
to check; a sent file is refused before the account is asked only when it can't be read
(whether it has dated rows waits for the account's saved columns), and its days are left
out when they read two ways (03.04); a file sent while a reconcile or an import is open
waits; Android's receiving activity reads a file once even if the phone turns, and
leaves whatever is open over the app; an iPhone opened from Files while the app wasn't
running also finds the file in its Inbox, in case the scene's first call doesn't reach
the app's code, and deletes Inbox copies left by an earlier run. Android offers the app
for files typed only `application/octet-stream`, since mail apps give OFX files that
type; such a file that isn't a bank's says "Couldn't read". Not `text/plain`, which
would offer the app for every shared note.

## An import pays a bill waiting for Confirm (owner, 2026-11-21, #597)

The owner's case: Tithing's bill was due on the 16th, waiting for Confirm; the bank paid
it on the 20th, the same amount, and the import brought the bank's row in beside the
bill, in Not categorized, the bill still waiting ("the bank didn't mark it as cleared").
An import matched only typed rows; a scheduled one was left for the owner to call
(the budget's "Left for later"). Three choices drawn as the import window and the rows
after; the owner: **pay the bill**.

- **Chosen: the bank's row pays it.** A bank row with no typed match, of exactly a bill's
  amount, on the bill's account, from 3 days before the bill's date to 10 days after
  (the typed-row window), is that bill: confirmed, dated the bank's day, cleared, keeping
  its payee and category, with no second row. A typed row of the amount wins. The
  window counts it with the rows it clears and says "Tithing, due 11.16, is paid by the
  bank's row on 11.20: it's confirmed and cleared, with no second row." (a category's
  bill is named by its category; several are counted); the sentence after says "1 bill
  paid." The next bill is scheduled as Confirm does it, and one Undo puts the bill back
  waiting and takes the next one out. Paydays aren't matched.
- *Rejected:* bringing the bank's row in as now and asking under it, "This may be
  Tithing, due 11.16. Pay the bill with it?"; and paying exact amounts while asking
  about near ones (an electricity bill that came in higher).

After the two review passes (decided by me, along the owner's call):

- **A category's bill only.** A bill scheduled by hand keeps its question under the row
  ("Paid on 09.14? …"); a row typed ahead and a scheduled transfer are never taken for a
  bill (a stranger's payment of the same sum would put money in Savings that never came).
- **What the person said goes first:** a bank row whose payee is remembered for
  something else (an ATM withdrawal remembered as money moved to Cash) comes in as the
  payee says, and pays no bill.
- **A payment already typed** for the bill, in its category within ten days of its date
  at any amount, keeps the bill from being paid twice; the typed row keeps Same purchase.
- **The oldest bill already due is paid first**, then the nearest one ahead, so a weekly
  bill left past its date isn't skipped for next week's.
- **Each paid bill is its own line in the window**, with its amount and the bank's words
  ("Tithing −₮500,000.00, due 11.16, was paid on 11.20 by “POS Purchase”: it's confirmed
  and cleared."), three at most and then how many more; the button says "Clear 1 row",
  not "typed row", when a bill is among them; Undo's name is "1 bill paid". An Undo
  refuses a bill reconciled since.

## Payees on the phone: a page from Accounts (owner, 2026-11-22, #532)

Three sketches of the phone's Payees page, drawn with the same content as the
computer's (the list, the payee's card, Add a payee, Delete, the offer to file what is
still in Not categorized). The owner picked **A**.

- **A, chosen: a page reached from Accounts.** A "Payees" button after Add account on
  the Accounts page; a flat list by name, each line its category (money moved to an
  account written "→ Khan Savings") and how many rows its words find; a tap opens the
  payee's card as a page of its own, Cancel and Save pinned, as Edit account is. The
  card is the computer's: Name, a line per way the bank writes it with contains, starts
  with or is exactly and its own count, Accounts (ticked, several), Category (a
  category, a pay, or money moved to an account), and "The next one from the bank"
  drawn from a row it fits. Delete is in the card's ⋯, with an Undo. A new way is the
  empty line after the last, as on the computer.
- **Filing what waits.** Above the list, while there is something for it (offer a
  thing only while there is something for it): "File the N still in Not categorized",
  this period's rows, by the same test an import makes, with a line per payee saying
  where its rows go and what they come to before the button is pressed ("Tengis Gas
  Station: 2 rows, -₮40,000, to Fuel"); one Undo for all of them. Not after each Save,
  as the computer's popup is: a phone has one snack bar, and the band is live, so what
  a Save makes possible is on the list when the card closes.
- **Showing a payee's name on rows already in** is on that payee's card, as on the
  computer's, while it has such rows and nothing on the card has been changed: rows
  from a bank file only, each keeping the bank's words in its memo, with an Undo. Not a
  band over the whole list, which would stand there for every payee whose old rows were
  left under the bank's words on purpose.
- **Save and Delete take the payee as it stands**, not as the card opened on it: a
  change brought in from another computer meanwhile is what Undo puts back. A Save that
  changed nothing writes nothing.
- **The search box** shows only past seven payees.
- **No "Make a payee from this row"** on a row in Not categorized (proposed by the
  budget-app review, 2026-11-22). Owner: "Don't do that. that's bad." Don't propose it
  again.
- **Rejected:** B, a third tab with a payee opened in place (a rarely used page taking
  a permanent tab, and several ways with their choices don't fit in a row); C, payees
  grouped under their category with a sheet over the list (a long list, and a sheet
  with several text fields and the keyboard is cramped).
- Saving, deleting and filing are `data/payee_acts.dart`, which the computer's page
  calls too; what a payee fits, would file and would name is `domain/payee_offers.dart`.


## Savings on the phone: a third tab, one step at a time (owner, 2026-11-22, #533)

Three sketches of the phone's Savings page, drawn with the computer's content (the four
steps with their pictures, the safety net, paying off debts with Smallest first and
Highest rate first, three to six months, saving for the future, goals). The owner
picked **B** ("go with B").

- **B, chosen: Savings is a third tab**, after Ledger and Budget at the foot of the
  screen. Across its top, five stops: the four steps' pictures, each with its number
  and state under it (✓ Done, Now, Skipped for now), and **Goals** a fifth. One stop
  fills the screen under them; a tap on a stop, or a swipe, goes to the next. It opens
  on the step the household is on. The step band on Budget opens the tab on that step.
- **A step's page is the computer's step**: its title with Now, its progress line and
  bar, its sentences, and its controls, with the step's ⋯ (Skip this step for now).
- **Step 2 on one screen:** each debt as a card (name and what's owed, its rate and
  interest a month, its payment, Pay extra here on the one getting the extra, with its
  bar), then Extra each month, then one line comparing the two ways ("Smallest first:
  all paid off October 2028. Highest rate first: September 2028, about ₮50,000 less
  interest."), with **Compare ›** opening the computer's two cards and the sentence
  under them on a page of their own, where a tap on a card picks that way.
- **Goals** is the fifth stop: the computer's goal cards and its lines over them, Add a
  goal at the foot.
- **Rejected:** A, one page from the band with steps opened where they are (step 2 is
  longer than a screen, and opening it pushes the rest out of sight); C, a list of the
  steps from the band with a page for each (the owner's pick was the tab).
- **Built, 2026-11-22 (0.141.0–0.144.0):** the tab, each step's answers, step 2's
  debts and the two ways, and Goals, every change with Undo in a snack bar. Add a
  goal opens the phone's New category on its Goal card (the computer's panel asks the
  same name, amount and date); a goal made there is left out of a month of expenses,
  as the computer's Add a goal leaves it, and one made from Budget stays in, as there.
- **From the reviews** (decided along the lines above):
  - Savings counts from today, as Budget's rows do, not from the day of the last look
    at the folder: Assign to Safety net writes into today's period, and after a day
    offline it set the new period's Assigned from the old one's.
  - A card, loan or account in another currency is said under the stops, in the
    computer's words ("Not counted here yet: …"), rather than left out silently.
  - Step 2 says what the other way saves under the card of the way followed, not only
    behind Compare; that card has no radio mark, since a tap there picks nothing.
    Compare closes by itself when the two ways stop differing.
  - Move the date is blue words under a late goal's three answers, apart from them,
    since it acts once and isn't a fourth answer.
  - The tab reopens on the step they're on when it's come back to from another tab;
    a tap while a change is being written waits, so a second tap can't put a do-nothing
    Undo in place of the real one; Move the date and its answers are written in one
    transaction; a step's page keeps a field being typed in through a swipe.

## The first-time walkthrough: the next step on the Budget page (owner, 2026-11-22, #475)

The owner (2026-11-16): "we need to have a first time setup walkthrough." Setup had
two steps, Accounts and Pay, and opened the ledger on an empty Budget page with no
categories. The design committee and the budget expert read it as a newcomer would; the
first-time reader's worst three were the empty Budget page after setup, an empty
Category list on the first purchase, and not knowing what assigning does. Three
sketches, each a different kind: **A** setup's window carries on (Money you have,
Bills as a table, Day-to-day, From tomorrow) before the ledger opens; **B** setup
stops after Money you have, and the real Budget page opens with one band naming the
next step; **C** each empty page explains itself (the four type cards on an empty
Spending tab). The owner picked **B** ("let's do B").

- **A new last step in setup, Money you have**, in every shape: since #461 the budget
  counts income from the day it began, never the bank, so what is already in the
  accounts counts only as **Had before the budget**, which setup never asked. A
  newcomer who assigned from it read Assigned too much in every period after.
  - Heading "The money in your accounts today", and under it "Your budget uses the
    income that comes in from today on. To use the money you already have too, add it
    here." **The word is uses** (owner, 2026-11-22, on "counts": "Counts towards
    what?"). Under the answers: "Your budget will use these ₮3,600,000 as well."
  - **All of it** (the cash and bank total of the Accounts step, picked to begin with: a
    default, not a required choice), **Part of it** with an amount, **None of it**
    (all three gone since 2026-12-26: setup always uses all of it, see the end);
    one per currency. Savings included (the budget expert's pick): the saved part is
    then given its job, so Savings step 1 shows real progress from the first day, and
    spending from a savings account later isn't Over budget.
  - While the budget uses some of its own currency's money, "Is any of this money
    kept for emergencies?" with an amount, empty until typed (no guess); the button
    then says where it goes, "Assign ₮2,000,000 to Safety net and finish setup",
    else **Finish setup** ("Open my ledger" went: "ledger" is a word a newcomer may
    not know). More than the budget uses, or Some of it more than the accounts hold,
    is said in coral and let go ahead.
  - Finishing setup writes Had before the budget, the day the budget began (today's
    period, as a first amount would), the Safety net's money, and that setup said
    where the budget starts (so the first-period offer isn't asked), in one write and
    one undo, which opens setup again as it was.
  - What a credit card owes is said beside the total as paid by a category made next,
    not taken off it.
- **B, chosen: the next step on the Budget page.** After setup the app opens on Budget.
  Under the sum, in the Savings band's spot, a band names the steps (Bills, each credit
  card or loan, Day-to-day, Assign) and shows one at a time: a sentence, one button and
  **Not now**. Its button opens the real window (New category on its Bill card, and so
  on). A step is done by what is in the ledger, so a quit comes back to it; Not now is
  the person's own answer, with Undo. Assign can wait for payday: with no income yet it
  says when pay is due, with no button. When the steps are done the Savings band takes
  the spot. The phone's Budget tab gets the same band in the next piece of #475.
- **Rejected:** A (it builds a second way to make a bill, kept in step with New
  category on two platforms, about three times the work, and the person meets the real
  Budget page only at the end; and Assign often can't happen on day one); C (nothing
  puts the steps in order: someone can assign before their bills and never give a
  credit card's payment a category); a checklist on every page (several targets at
  once, and too wide for a phone).
- **Checked, not a problem:** a payday earlier in the period than the balances' date
  isn't counted as still to come (`periodPay` counts paydays from today on), so a
  setup after payday doesn't count that pay twice.
- **Built (0.145.0), the computer:** setup's Money you have step, and the band on
  Budget. Only a ledger that finishes setup from now on is walked (`walk.started`);
  the owner's, set up before, never is.
- **Built (0.146.0), the phone:** the same band on the phone's Budget tab, in the
  Savings band's spot, from the same reckoning as the computer's (`walkOf`), so a step
  passed on one is passed on the other. Phone-sized: the steps as numbered marks with
  only the one on screen named (four names don't fit across a phone), its sentence, the
  button full width, Not now or That's all under it. Each pass is said in a snack bar
  with Undo, the phone's way for every change. Add the bill that pays a card opens New
  category on its Bill card in the card's currency, with no Add another, and the card's
  payments come out of it once the phone's ledger takes it in, in the same Undo. Assign
  what's planned is in a category's open row on the phone, not under the sum, so the
  Assign step says "tap one, then Assign what's planned". A phone sees the band only on
  a ledger set up on a computer since 0.145.0, until the phone has its own setup (#534).
- **From the phone's reviews:** more assigned than there is, at the Assign step, is said as
  that on both platforms ("You've assigned more than you have…"), not as waiting for pay;
  a phone-made bill keeps the card it pays through an edit before it's taken in.
- **From the reviews** (decided along the lines above):
  - Not now on a credit card or loan passes that one only, and the next is asked: a
    household may have a salary loan, a card and лизинг at once.
  - The bills step's examples take in a Storepay instalment, which is seldom an
    account; "Credit card and loan payments come next" only while that step is
    coming.
  - "Part of it" is **Some of it**; the day-to-day step's way past, once there's one,
    is **That's all my everyday spending**, as the bills' is That's all my bills.
  - A finished step's mark is green, as Savings' are; gold stays for what is saved.
  - Add the bill that pays a card ties the card's payments to it in the same undo, and
    its popup's Undo takes back both.
  - Kept as decided: what a card owes isn't taken off All of it (the card's bill
    holds the payment); Assign what's planned stays the one button, above, and the
    band points to it.

## A phone with no ledger: how it starts (owner, 2026-11-22, #534)

The owner wants someone with only a phone to use BetterBudget ("Yes", 2026-11-19; ADR
0005 "A phone on its own"). Until now a phone with no key opened on "Enter your
recovery key" and then the folder, so it could only join a ledger made on a computer.
Three sketches at 390 points, each a different kind: **A** the computer's three rows,
"How do you want to start?" with Start fresh, Restore from backup and Open ledger;
**B** Start fresh as the one big button, with "Already use BetterBudget?" and the
other two as links under it; **C** "Have you used BetterBudget before?", Yes or No,
then the ways. The owner picked **A** ("let's do a").

- **The computer's words:** its title, its three names, and Start fresh's note ("My
  household is new to BetterBudget."). The other two notes are the computer's in the
  phone's form: "This phone gets its own copy", "This phone shares it", and Open
  ledger's says "on a computer or another phone".
- Start fresh is the filled row, as in the sketch: it is the way most people with only
  a phone take. Restore from backup and Open ledger open where they are tapped, with
  the recovery key's box, its hint, and the button that picks (Choose the backup…,
  Choose the folder…), as on the computer; a tap on the open one's name closes it.
  The demo key works in either box (#303).
- **Start fresh shows the new key once**, as the computer does: what it is, the key,
  where to keep it ("off this phone"), Copy, and in coral while it isn't copied what
  is lost without it. **Continue goes on either way** (warn, don't block). The
  sketch's "type the last five characters" was dropped for that reason. **Cancel**
  goes back with nothing kept. The phone has no Save… for the key, since a phone has
  no file to save it to that is off the phone; a password manager is named instead.
- **A phone on its own** keeps its ledger on the phone and looks at no folder. It
  shows no "From your computer…" line and nothing as waiting for a computer, and it
  has no pull to refresh.
- **Rejected:** B (the other two ways become links, and someone whose household
  already uses it reads past them); C (a screen for everyone before any way is
  offered).
- **Built (0.147.0), the first piece:** the first screen, Start fresh with its key,
  Restore from backup (the computer's checks, in its words, under the row), and Open
  ledger, which takes the key and then the folder as before. A ledger started here
  opens empty, with no accounts yet; the setup steps come next (ADR 0005, "How #534 is
  cut"), and no build goes to the stores before them.
- **From the code review** (decided along the lines above): a problem screen reached
  under Open ledger before any key is kept has **Other ways to start**, back to the
  first screen, forgetting the folder picked on the way; a phone on its own whose
  ledger won't open says "The ledger on this phone couldn't be opened", with Try
  again and Send feedback… and no folder to choose; Try again after a key the phone
  couldn't keep keeps the same key, since it may be written down.

## Setup on the phone (owner, 2026-11-22, #534)

A ledger started on the phone opened with no accounts and a blank Ledger tab, and the
owner: "well, we should fix that." The phone's setup is the computer's first-time setup
in the phone's form (ADR 0005, "A phone on its own"), as the sketch shown with the
first screen drew it ("After Start fresh"): the same steps, words and order, one at a
time.

- **When:** a ledger that has never had an account opens on setup instead of the tabs,
  as on the computer (`inSetup`). Setup's date is kept the moment it opens, so the
  first account added doesn't end it. When setup ends, Budget opens, where the
  walkthrough's band says what's next.
- **The steps across the top:** Accounts › Income › Money you have (named only while
  there's money to ask about), the one on screen underlined, each tappable once it can
  be reached. An arrow before them goes back a step, and so does the phone's own back.
  The way on is one full-width button in the bar at the foot (Continue, Finish setup,
  or "Assign ₮300,000 to Safety net and finish setup"), where a snack bar's Undo rises
  above it instead of covering it. Back was beside it at first, and the finish's long
  words wrapped to three lines.
- **Accounts:** Balances as of (one day for every balance, picked from a calendar;
  changing it moves the balances, with Undo), the accounts in a card with each one's
  kind, balance or what's owed and ×, the total per currency, and the three kinds as
  buttons (Bank account filled while there are none). Each opens the phone's own Add
  account on that kind, with no day of its own and no bank file. "How do you pay for
  everyday things?" and the no-Cash warning with Add a Cash account, as on the computer.
- **Income:** the phone's own regular-income page from **Add your regular income**,
  **I don't have regular income** under it, the pays listed with a tap to edit, and,
  once there's pay, "Do you budget by month or by paycheck?" (with Undo).
- **Money you have:** the computer's step stacked down the page: what's in the
  accounts, then All of it, Some of it (with its amount) or None of it per currency, and
  the emergency question while the budget uses some of its own currency's money. More
  than there is is said in coral and let go ahead.
- **Finishing** is the computer's own write, now in one place both call
  (`data/setup_finish.dart`), with Undo, which brings setup back on the step it was on.
- **Undo:** adding or removing an account, the balances' day, budget by, no regular
  income and the finish are each said with an Undo. The answers on the page (how you pay
  for everyday things, All, Some or None) are picked again to change them, as on the
  computer.
- **From the reviews** (decided along the lines above):
  - While Balances as of isn't today, Add account says the day over its balance ("What
    was in it on 10.01?"), so what the bank app shows today isn't typed as that day's.
  - Money you have's line stopped at "Your budget will use this ₮1,000,000 as well." while
    the phone had no Settings; since piece 5 it says the computer's whole line, naming
    Had before the budget in Settings. "No regular income" is one sentence on the phone
    and names where it changes ("Tap Income on Budget"); the computer's dotted toast
    doesn't fit the phone, whose Budget has no Income tab.
  - A total under the accounts, and on Money you have, only over two or more accounts in a
    currency: over one it repeats it. What a card owes is ordinary ink, not coral (a
    card's balance isn't a shortfall).
  - Some of it with nothing typed says "Type how much of it your budget uses."; an amount
    is kept when its field is left; a step's change closes the last step's Undo bar,
    which would cover its questions; a Cash account left unnamed is called Cash.
  - Finish holds from the first tap, so a second can't finish a finished setup and
    leave an Undo that puts back "done".

## Money you have: the currency saved in, an overdrawn start, and balances from before (owner, 2026-11-23, #616, #617, #618)

Three questions from the budget review of setup on the phone, about how setup counts
money on both platforms.

- **The currency saved in (#616).** The budget's own currency was the one most
  accounts are in, so a household with its salary in Khan (tugrik) and two dollar
  accounts got a dollar budget and a dollar Safety net. The owner: "They'll need to
  decide which currency they'll save in in savings if there are multiple currencies."
  While the bank and cash accounts hold more than one currency, Money you have asks
  **Which currency do you save in?**, one answer per currency, the one most accounts are
  in picked to begin with (a default, not a required choice). The emergency question
  asks in it, the Safety net is made in it, and finishing setup fixes it as the
  budget's own currency, with Undo. Picking another clears an emergency amount typed in
  the first, which means nothing in the second.
- **An overdrawn start (#617).** Money you have was asked only above ₮0, so someone
  ₮400,000 overdrawn started at ₮0 and their next salary all looked free. The owner:
  "Yes", it starts short. Below zero, the step says "Your accounts are ₮400,000
  overdrawn, so your budget starts ₮400,000 short." in coral in place of All, Some or
  None, and the budget's sum starts that much short.
- **Balances from before the budget began (#618).** The budget begins with this
  period; balances as of an earlier day left whatever came and went before the 1st
  counted nowhere. The owner asked the committee and followed its recommendation (the
  budget expert's and the budget-app reviewer's; the first-time user expected the budget
  to begin in the month picked, but what confused them was the wording): **the budget
  keeps beginning with this period, and All of it follows the accounts.** What the
  household had is what the bank and cash accounts held at the end of the later of the
  balances' day and the day before the budget began, worked out from the rows each time
  the budget is shown, so October's salary typed in a week later counts in it, as it
  does in the bank's balance. While the balances are from before the budget's first day,
  All of it says "Your budget uses what was in your accounts on 11.01. Rows you add from
  10.08 to 10.31 change it." Money you have's heading names the day when it isn't today.
  Some of it stays the amount typed (it was the person's own choice); a figure typed in
  Settings' Had before the budget takes the place of the one that follows, with Undo.
  An overdrawn start follows the accounts too.
- **Rejected:** the budget beginning in the month the balances are from (#618's (a)):
  October would open as a month nobody planned, its spending in categories given
  nothing, red the person can do nothing about, and by paycheck several such periods.
- **From the code review** (decided along the lines above): All of it follows the
  accounts only while the balances are from before the budget's first day, the case the
  "Rows you add … change it" line names; (replaced by #881, "The budget uses all
  the money in the accounts" at the end) balances from inside the first period are kept
  as an amount, as before, since a row typed later counts in the period itself and
  following it too counted it twice. An overdrawn start is its own box in the sum on both
  platforms, coral, "− Overdrawn when the budget began", and when it leaves the result
  short the result says so ("Overdrawn when the budget began"), not "Still short from
  October" in a budget's first month. Settings' Had before the budget box saves only what
  was typed in it, and shows the figure with its sign and cents. The currency saved in to
  begin with is one of the answers offered (the one most bank and cash accounts are in),
  and picking one always makes it the budget's own currency.

## Backups on the phone (owner, 2026-11-23, #534)

A phone on its own keeps the only copy of its ledger (ADR 0005, "How #534 is cut",
piece 3), so it needs the computer's backups. Two sketches at 390 points, of different
kinds, each with a **Backups** row at the foot of Accounts: **A** the computer's way,
Back up to… through the phone's own Save to, with "No backup yet" under Net worth until
it has worked and "Last backup 41 days ago" past a month; **B** a Google Drive folder
picked once, which each day's copy also goes to. The owner picked **A** ("a").

- **The computer's Backups card in the phone's form**, its words: Daily copy ("Today
  08:10 · on this phone"), Kept, Backed up ("Not yet · Back up to… saves a copy off
  this phone"), the note that the daily copies won't help if the phone is lost (naming
  Google Drive or iCloud Drive where the computer names another drive or a USB stick),
  then **Back up to…** and **Restore from…**. A failing daily copy is said in coral, on
  the page and under Net worth, as on the computer.
- **Under Net worth** only what this phone did, in the button's own word: "No backup
  yet" from the first day (a phone on its own has no other copy anywhere), nothing once
  Back up to… has worked, and "Last backup 41 days ago" after 30 days. Back up to… sits
  beside the line.
- **Back up to…** opens Android's and iPhone's own Save to, offering the computer's name
  ("BetterBudget 2026.11.23.betterbudget"). A copy saved says "Backed up"; one not
  saved says nothing; one that couldn't be written says "Couldn't back up · try again".
- **Restore from…** is the computer's: the phone's file picker, the computer's checks
  and words for a file it refuses, then "Restore this backup?" as a sheet (Backup
  from, It holds, Here now, the note, Cancel and Restore), and a snack bar "Restored
  the copy from … · what you had is saved" with Undo.
- **Only on a phone on its own**: a phone on a folder shows neither, since its
  computers keep the copies. The demo key shows neither.
- **The reminder stays** (owner, 2026-11-23). Asked whether the line was needed when
  the phone copies by itself ("Why would we remind them to backup if it's doing it
  automatically?"), and told that the daily copies stay on the phone and are lost with
  it, the owner kept it as built: "No backup yet" until one copy is off the phone,
  then quiet for 30 days, as on the computer.
- **Rejected:** B (a second kind of folder on the phone beside piece 4's, where the
  phone's ledger itself moves into a folder and so is copied off the phone anyway).
- **From the reviews** (decided along the lines above): the copies kept on the phone,
  daily ones and the one saved before a restore, are listed under Restore from… as
  **Copies on this phone**, each with Restore, since the phone's file picker can't reach
  them; a copy Back up to… saved on the phone itself (Downloads, its own storage, a card
  in it; told apart on Android) says "Saved on this phone · it won't help if the phone
  is lost. Back up to Google Drive instead." and isn't counted as a backup; the note
  names the platform's own cloud and says a backup opens only with the recovery key;
  Back up to… does nothing more while its Save to is open.
- **Left for later:** a backup made under another ledger's recovery key is refused with
  the computer's words ("can't be opened with this ledger's key"); the computer asks for
  that backup's key there, and the phone doesn't yet.

## Another phone or computer: the phone's ledger to a folder (owner, 2026-11-23, #534)

A phone on its own keeps the only copy of its ledger (ADR 0005, "How #534 is cut",
piece 4). For a second phone or a computer to use it, it moves to a folder the OS
syncs, and each of the others opens it from there with Open ledger. Two sketches at
390 points, of different kinds: **A** the computer's Settings card, "Stored in · This
phone" with **Move my ledger to a folder…**, at the foot of the phone's Backups page;
**B** a row at the foot of Accounts, **Use it on another phone or computer** ("Only this
phone has your ledger"), opening a page of two steps: **1 On this phone**, Move my
ledger to a folder…, and **2 On the other phone or computer**, install BetterBudget, tap
Open ledger, type your recovery key, choose the same folder. The owner picked **B**
("Let's go with B").

- **Why B:** someone with only a phone wants it on a second phone or a computer, and
  doesn't think of moving a ledger to a folder; the page starts from that, and step 2
  says the other half of the job, which nothing on screen said.
- **The computer's words** for the move: **Move my ledger to a folder…**, "Your ledger
  was moved to My Drive/BetterBudget" with Undo, and **Move it back to this phone**, whose
  toast says the file in the folder stays there.
- **After the move** step 1 is ticked with "Stored in My Drive/BetterBudget"; step 2
  says nothing has opened it yet, and names each phone or computer that has.
- **Rejected:** A (a setting where it's stored, which a person with only a phone has no
  reason to look for).
- **From the reviews** (decided along the lines above): **Move it back to this phone**
  while another phone or computer has opened it asks first, saying who stops getting
  this phone's changes and that each will have its own ledger from then on (warn, don't
  block), and takes a last look before it stops; a move back and then again, the
  toast's Undo too, finds its own file in the folder and goes on, and says so when it
  can't. Step 1 says the folder must be one the other can open (the same account, or
  shared with theirs; on an iPhone, Google Drive for an Android phone or a Windows
  computer); step 2 says a computer needs Google Drive or iCloud Drive installed, and
  keeps the recovery key's note after the move, when the other person reads it. The
  intro no longer names Google Drive twice. Replace says the ledger saved on the phone
  opens only with its own key. Who has opened it is kept on the phone between launches.
  A folder on the phone itself isn't counted as a backup (Android).
- **The recovery key isn't shown again** (owner, 2026-11-23: "It's irreversibly
  encrypted"). Asked whether a phone should show the key again after its own unlock so a
  spouse could type it, the owner said no: the phone keeps only the data key worked out
  from it, one way (`deriveDataKey`), so there is nothing to show. Step 2's note stays:
  the other person needs the key that was kept off the phone.

## Each currency written as its people write it (2026-11-23, #621)

A user in Indonesia wrote through the contact form: "Indonesia uses decimal instead of
comma and a comma for cents. Example: 1.000.000,95". The app wrote and read every
currency as `1,234.95`: `50.000` typed in rupiah was refused, and `1000000,95` was saved
as a hundred times the amount. The owner: "Fix it."

- **The marks follow the currency**: each is written as in the country with the most
  people that pays in it (CLDR). The rupiah `Rp 1.000.000,95`, the euro `€1.234,95`
  (Germany), the ruble `₽1 234,95`, the Swiss franc `Fr. 1'234.95`. The tugrik and the
  dollar are unchanged. Amounts, typing, the phone's pad (its point key reads `,` in
  rupiah) and a paste all follow it.
- **Cents only when there are some** for the 15 currencies whose people don't write
  them (the rupiah, the forint): `Rp 1.000.000`, not `Rp 1.000.000,00`. Nothing stored
  changes.
- **The point key is the point** in the currencies that put a point between thousands:
  `12.50` typed in euros is `12,50`, as a number pad or a phone's decimal key types it;
  with three digits after it, it's between thousands (`50.000` in rupiah). Tugrik and
  dollars type as before. Read back, a number with both marks has its cents after the
  last.
- **Rejected:** the computer's region setting (the user's app was in English; his
  Windows region may be the United States, and the same ledger would read differently
  on two computers and the phone); a choice in Settings (a question before the person
  has seen a wrong amount, where a default does).
- **From the reviews:** the rand keeps a point before its cents (`R 1 234.56`), as
  statements there print it; a bank file's figures in the import table stay as the
  file has them.
- **Known:** a euro reads `1.234,95` in Ireland too; three digits typed after the point
  in a euro or rupiah amount read as thousands. Lakhs and non-Latin digits aren't
  done.


## Settings on the phone (owner, 2026-11-23, #534)

The last piece of a phone on its own (ADR 0005, "How #534 is cut", piece 5). Three
sketches at 390 points, of different kinds: **A** the computer's Settings in the phone's
form, one scroll of the computer's cards in the computer's order, opened by a gear beside
Send feedback… and Accounts on Budget; **B** a list of headings, each with what it's set
to, each opening a page of its own; **C** each thing where it's about: Archived accounts,
Check my recovery key… and Start over at the foot of Accounts, By month or By paycheck
and Had before the budget on the Income page, and a Settings page holding only the
phone's own look, language, name and Recent problems. The owner picked **A** ("Let's go
with A").

- **Why A:** the app's words already send people to Settings (setup's Money you have
  points to Had before the budget there), and the phone has been built as the computer's
  pages in the phone's form; one page in one order keeps both true.
- **Its cards, in order:** Appearance with Colors, Language, Budget (By month or By
  paycheck, Had before the budget), This phone (its name, shown on a computer beside what
  it entered), Security (Check my recovery key…), Archived accounts, Recent problems,
  Start over, and the version at the foot. Backups and Another phone or computer stay on
  Accounts, where they already are.
- **The phone's turn at the colors** (put off on 2026-10-09, "Let's start with just the
  computer"): Appearance and Colors are the computer's. A phone already in use keeps what
  it showed, dark Blue eclipse, until someone changes it there, so nothing changes under
  a person mid-use; a phone started fresh begins as the computer does, in the app's own
  colors and the phone's light or dark.
- **From the reviews** (decided along the lines above):
  - Start over on a ledger moved from this phone to a folder says, as the computer's
    does, that the others sharing it are erased too. A phone that joined someone else's
    folder has no Start over: it keeps no Backups to put it back from.
  - The copy saved before Start over is listed on the phone's Backups page ("saved
    before Start over"), so Restore from… reaches it once the toast's Undo is gone.
  - Had before the budget's toast says what it made of Not assigned ("· Not assigned is
    now ₮2,500,000"), so a mistyped figure shows at once; with two currencies each box
    names its own. Its hint says the budget **uses** income and the money had that day
    (both platforms), not "counts" (the owner's correction in setup's Money you have).
  - A figure or name typed and left with Back is saved, with nothing said, since the
    page is gone; the computer's boxes save the same way when Settings is left.
  - The look file is written on a phone's first launch either way, so only a phone from
    before Settings starts in dark Blue eclipse; a fresh phone keeps its own look once
    setup has made its key.
- **Rejected:** B (a tap more for every change, and its headings name nothing the
  computer's Settings calls them); C (things a person looks for in one place scattered over
  three pages, and the words that say "in Settings" would point nowhere).

## The Category box's list (owner, 2026-11-19 and 2026-11-20, #548, #555)

The owner: "Sometimes I click it and nothing happens. Sometimes I click it, and nothing
is in it … When I type a category, it should try to autocomplete. When I click off the
dropdown, it should collapse." And: "I want to be able to click the drop down, begin
typing and have the list filtered by what I typed."

- A click on Category opens the whole list every time: on a box built empty, on a box
  that already has focus, and on one holding a chosen name (not only that name).
- The name a Category box holds is selected by the click, so the first key typed
  replaces it; typing narrows the list, the categories that start with what's typed
  first and the first one lit. Enter or Tab takes it. Nothing is lit or filled before
  a key is typed.
- A click anywhere off the box and its list closes the list, even on the row's own
  empty space. Esc closes the list first; a second Esc cancels the row.
- The same on a split part's Category box. A payee box keeps the caret where it is
  clicked and Tab never takes a payee, since what's typed may be a new one.
- The phone's Category list is a menu opened by a tap, built whole each time; it had
  none of this.
- The cause: Flutter's autocomplete works its list out only when the text changes, so
  the box now owns its list (`_Autocomplete` in `ui/entry_row.dart`).

## A split's parts in the row: one Add, a fill button, a figure that holds still (owner, 2026-11-23, #545, #543, #542)

The owner, 2026-11-19: "It lets you click 'Done' but not 'Add' … We shouldn't have both.
Split should expand the existing dialog, not add another. They shouldn't have to click
two buttons to add a transaction." And: "I hate how, in a split category the amount left
updates as I'm typing. It should update when I leave a field." And: "We might consider
adding an 'Assign remaining amount' button next to the split category amount." Shown two
live sketches on 2026-11-23, they chose **A, the parts in the row's own columns**. This
replaces the card's Cancel and Done from "One receipt over several categories" above;
the rest of that section stands.

- **The parts are in the row.** Picking Split puts a part's category under the row's
  Category and its amount under Amount, one line each, ✕ beside the amount; "+ Another
  category" and, with Amount empty, which way the total goes sit under the categories;
  what's left ("₮37,500.00 left", "₮2,000.00 too much") under the amounts. The row only
  grows down. Category reads "Split" (a count read "1 category" over two parts); a click
  on it goes to the first part.
- **One Add saves it all**, checked as before ("Place the last ₮37,500.00", the part to fix
  focused). With Amount empty, Add puts the parts' sum there, money out unless switched,
  and Amount isn't asked for. One part that takes the whole amount is saved as an
  ordinary row. Enter in the last part's amount, with nothing left to place, adds the row,
  as Enter does in any field. Esc and the row's Cancel cancel the row, as for any row.
- **A part with an amount and no category** gets the warning edge and "Which category is
  ₮37,500.00 for?" under it as soon as both its boxes are left, before Add.
- **An Add that fails** (no payee, say) leaves Amount empty: the parts' sum is used, not
  written, so the way can still be switched and nothing is checked against a total the
  person never typed.
- **The left figure holds still while an amount is typed**, counting that part as it was
  when the box was entered, and catches up when it's left (Tab, Enter, a click). Add
  checks what is typed, not the figure.
- **Put ₮37,500 here** sits inside each empty part's amount box while something is left
  to place, and puts the rest there (the total less what the other parts hold as typed);
  a part with no category yet gets the cursor next, else the amount put, selected. It
  waits while another part's amount is being typed, so its figure doesn't move, and it
  leaves the box's left end free: a click there types. The owner's words were "Assign
  remaining amount"; **Assigned** is the budget's word, so the button says the act.
- **On the phone** the split stays a page: the number pad fills the entry screen, so there
  is no room for the parts in it, and its Done only goes back to the entry screen, which
  Save still saves. The page offers **Put ₮37,500 on Clothing** under what's left to
  place, for the line the pad is on while it's empty (not on a line marked returned,
  which goes the other way). The figure there still changes as
  the pad is pressed: the pad has no box to leave, so a held figure would stay wrong.
- **Rejected:** B, the parts in a block under the row with one button under them naming
  where the rest goes: the block starts at the Category column, leaving the width under
  Date and Payee empty.

## A small bank before the cleared mark: the bank's file has this row (owner, 2026-11-23, #557)

Owner, 2026-11-20: "We need some kind of a nice icon to show in the very left ledger
column when we import a transaction from the bank that matches what is in the ledger."
Three sketches were drawn; the owner picked **B**.

- **Chosen (B):** a small bank in blue, the color of **Import transactions…**, stands
  before the cleared mark on every row a bank's file has: a row typed here (or on a
  phone) that an import matched, and a row brought in from the file. The cleared mark
  keeps its own job and is unchanged; the bank never leaves the row, so a reconciled
  month still shows which rows the bank had. Pointing at it says "Brought in from the
  bank's file." or "The bank's file has this row, dated 09.15." (the bank's day, from
  the row's import key, said only when it isn't the row's own; a bank that names rows
  by its own id gives no day). A row brought in before v21 has no word for how it was
  made, so it reads "The bank's file has this row." rather than "Brought in". The bank does nothing on a click. The left column grows by
  20 points, taken from Payee. The phone's Ledger tab shows the same bank before the
  mark.
- Which rows: the owner asked for matched rows; rows brought in were added so the bank
  always means "the bank has this row", and a check without it is cleared on the
  person's word alone.
- Nothing new is stored: the mark reads the import key a match already saves on the
  row's side (`entries.import_key`), so Undo of the import takes the mark off with it.
  The file's name isn't kept, so the line doesn't name it.
- Refined after the reviews: an amount changed after the match
  is said with the bank's ("The bank's file has this row as −₮45,200, dated 09.15.");
  a row moved to another account loses the bank there, since that account's bank
  never had it (the key names the account it was made for); the phone keeps the bank
  beside the tick while reconciling; All accounts keeps the bank on a transfer whose
  other side its file has. A matched row marked uncleared by hand keeps both
  marks: both are true.
- **Rejected (A):** the check itself turning into a blue disc for a row the bank
  cleared, the diamond taking over once reconciled. **Rejected (C):** a blue dot at the
  corner of whatever mark the row has.

## A row just added lights up gold, then fades (owner, 2026-11-19, #546)

Owner, 2026-11-19: "I need visual validation when I add a transaction. When I enter a
value, I'd like it to go in as Amber and quickly fade to the regular color to highlight
that the entry was entered." On the phone: "Yes if the real estate reasonably allows
for it."

- A row the person adds, saves from Edit or confirms lands with the toast's coin gold
  behind it, holds a moment, and fades quickly to its ordinary look, 0.9 seconds in
  all. (First built at 1.2 seconds with the gold held through most of it: "that
  lights up for too long. I was thinking for one second or less, then it fades back
  to it's regular color", owner, 2026-11-24.) Gold's job is what was saved, so this is that job, not a new one.
  The gold is behind the row: its stripe, hover, chip and words stay on top and
  readable, light and dark.
- The register scrolls just far enough to show the row where it went, if it's not in
  sight; a row the tab or search in force won't list is still said by the toast
  ("Not in this view").
- Only what the person at this computer did: rows another computer or a phone sent
  in, an import, Undo and Redo never light.
- The phone's Ledger tab does the same, the card itself turning gold: a row saved or
  confirmed where it opened, and, back from the amount pad, every row this phone made
  there (not rows another phone or a computer sent in meanwhile). The pad covers the
  register while it is open, so the gold plays when the person comes back to it.
  It costs no room, so the phone has it whole.
- Refined after the reviews: the fade starts when the row is first drawn, not at the
  save, so a slow reload or the pad's page sliding away never eats its bright moment;
  a row far down the list is scrolled to (the register steps down until it is
  built); a row already in sight never moves, on the phone too; Undo or Redo within
  the second puts the gold out; the difference row Count the cash saves lights too
  (the reconcile's adjustment doesn't: the reconcile closes onto a different view);
  the phone waits for its pad's entries to be taken into its ledger before it looks
  for them. The fade plays under reduced motion as well: it is the confirmation,
  and a color fading doesn't move anything. Dark mode's gold is a little stronger
  (40%) so it reads as amber, not brown.

## Sums in an amount box show their answer (owner, 2026-11-19, #547)

Owner, 2026-11-19, on typing `22+2` in Amount and clicking Add: "That's a no-no."
Asked whether sums should stay: "it's not very intuitive unless you love Microsoft
Excel. What do you think?" Then: "Okay, then let's make it work for add, subtract,
multiply and divide."

- Sums stay. When the person leaves an amount box (Tab, a click elsewhere, Enter), a
  sum that works out turns into its answer, so what's in the box is what's saved:
  `22+2` becomes `24`, `12,000+8,500` becomes `20,500`. A `+` in front, which makes a
  row money in, stays in front. One that doesn't work out (`5/0`, `12+`) stays as
  typed, with the box's usual problem. Every box that groups an amount in thousands
  does this, on the computer and the phone, without each one asking
  (`SumAnswers` in `ui/amount_input.dart`).
- The boxes take `+ - * / ×`, and also the signs people type or paste: `÷`, `x` or `X`
  between two numbers, and the app's own minus `−`. Times and divide come before add
  and take away; a division rounds to the currency's smallest unit.
- The phone's pad has a fourth column, `÷ × − +`, the keys as tall as before (they fit
  on the smallest phone the tests check, 360 × 780, about 74 points wide each). The big
  figure is always what's saved: a sum shows what it comes to there, and the sum as
  pressed ("10,000 + 2,500") sits on the line above it, where Clear is. A sum that
  divides by 0 or comes to less than zero says so under it, and is no amount to save
  (the pad's ± is how money goes in or out, not the sum). The Count the cash page and
  a split's page show the sum the same way.
- Refined after the reviews: the answer written into the box is the same amount, so
  it never clears a problem Add has just shown (a sum in Amount and the payee
  missing still says "Enter a payee"). `+5000-8000`, money in that comes to less
  than zero, isn't saved as money in of the difference: Add says it isn't an amount.
  The Cyrillic `х` a Mongolian keyboard types between numbers is times too. On the
  phone, a sum that doesn't work out says why: divided by 0, less than zero, or too
  big, on the line under it and in Save's message instead of "Enter an amount"; a
  split's Done goes to a line whose sum doesn't work out rather than drop it with
  its category; a long sum keeps its newest numbers in sight, its start going off
  the left edge; while a waiting entry is being fixed, the line that says so stays,
  one line, with the sum under it. Switching to another app counts as leaving the
  box, as it already does for the boxes that save when left.

## A row's quick Category list is its editor's list (owner, 2026-11-25, #654)

The list on a row's category (Not categorized, or any category) and under
**Categorize** was built apart from the Category list in the row's editor, so it had no
**Split** and no accounts ("→ Khan Savings"). Owner, seeing it: "Those two lists should
be the same! Why are they different??"

- Both come from one piece of code (`categoryLines` in `ui/category_lines.dart`): the
  same lines in the same order. **New category** and **Split** sit at the top, with
  their icons; then, for money out, the spending categories, Income and the pays, and
  for money in the pays and Income first; then the accounts, after every category
  and never the row's own. Only categories in the row's currency, and the one the row
  is filed under now.
- In the quick list, **Split** or an account opens the row in its editor with that
  already chosen (the parts open, or "→ Khan Savings" in Category), since either takes
  more than one click. A tick in **Remember this category for this payee** goes with an
  account into the editor's box.
- **Typing narrows it** (owner, the same day: "when I click in the dropdown and type,
  it should autocomplete"). The quick list opens with the cursor in a box at its top,
  "Category"; typing keeps the lines that hold the words, the one named exactly and
  those starting with them first, as the editor's list does, and Enter files the row
  under the first line left (lit). Down goes from the box to the lines; the box is
  empty each time the list opens. New category, Split and the box to remember stay
  above while typing.
- Opening the editor from the quick list never throws away typing in another row's
  open editor: it says "Save or cancel the open row first", as clicking that row
  would (code review). What was picked is put in once.
- What still differs, on purpose: the quick list's box to remember is in the list,
  and the editor's is under the row. A
  pay ("Paycheck from …") is in the quick list on a row of money in, and not in an
  editor opened on a row already in, which can't save a paycheck yet.
- A payee's list on the Payees page keeps its accounts at the top (#516).
- **The box holds the cursor however the list was opened** (owner, 2026-12-01: "Why
  is autocomplete still not working when I click on a category?? I click and type
  and nothing happens. I have to scroll and click"). Three things were wrong, none of
  which the first test met, since it opened the list from **Categorize** and typed
  without moving the pointer. A row's line is shut out of the keys so Tab passes over
  it, and the list opened from the category on the line was shut out with it: its
  box never had the cursor. Only the category's cell is let back in, and the
  category itself is still no Tab stop. The pointer crossing a line took the keys
  to that line, and the list opens right under the pointer: now a line under the
  pointer lights up and the cursor stays in the box. And ↓ from the box went to the
  page behind, not to the list's lines. A letter typed while a line holds the keys
  (after ↓) goes into the box. The currency list's box keeps its cursor under the
  pointer the same way.
- **Every list of categories on the computer takes typing** (the same day, mine, on
  the owner's line): a payee's Category list, the category for a cash count's
  difference, and the category a deleted one's rows move to open with the same box.
  The lists of accounts (Move to, a pay's accounts) don't: they are a few lines.

## A row made a transfer in its editor takes the other account's own copy (owner, 2026-11-25, #655)

The budget review of #654 found that a row made a transfer in its editor (now one
click from the quick list) could count the money twice: when the other account's
bank file had brought the same money in already, still in Not categorized, the edit
made a second copy there. Import and the Payees page's File already joined such a row;
the editor didn't. Owner: "655, do it".

- On Save, when the row was an ordinary row and is now a transfer to an account in
  its own currency, and exactly one row of that amount, a few days either side, waits
  in Not categorized on that account from its bank file, that row becomes this
  transfer's other side: the side takes its bank's mark and cleared state, its words
  go into the memo, and the copy goes. Two of one amount aren't guessed between: the
  transfer is made apart, as before.
- The popup says it: "Changes saved · It's the other side of the row Khan Savings
  already had". One undo puts both rows back as they were, the bank's mark on its own
  row; redo joins them again.
- **Edited back off it (#659, from the code review of #655).** A joined transfer
  edited to a category, or to a third account, leaves the other account's bank row
  where it is: the row its file brought comes back as it was (its own words, in Not
  categorized), cleared and with the bank's mark, so the account keeps what its bank
  shows and its file isn't taken as already in. A row typed and matched by the bank
  has nothing to come back to: it is made again in that budget's Not categorized.
  Undo leaves a kept row a statement holds since. The popup says it: "Khan Savings's row
  from its bank file stays there, in Not categorized". One undo puts the transfer back
  as it was.
- **Two accounts with one name (#656, from the budget review of #654).** "Cash" in
  tugrik and in dollars both read "→ Cash" in Category. The editor keeps the account
  picked (in its list, from the quick list, or the one an existing transfer opened
  with) while Category still names it, so a save no longer sends the money to the
  first account of that name. Both Category lists, and the box, add the currency's
  code to an account while another one offered has its name: "→ Cash · MNT" and
  "→ Cash · USD" (owner, 2026-12-02: "add the currency code"). Two of one name in one
  currency still read alike.

## What was spent this period, under Budget's sum (owner, 2026-11-26, #668)

Owner: "I'd like to easily know how much I spent this month/pay period", pointing at
the sum at the top of Budget. The figure was only in the Total row at the list's foot.

- **Picked: a line under the sum**, outside it: "Spent in November: ₮3,100,000" (by
  paycheck, "Spent this pay period", and a pay period gone by, "Spent in that pay
  period"). No "so far" (owner, on seeing it: "I don't think 'so far' is
  necessary"): the month's name says which month, and a month still running is
  plainly not over. It isn't a box: Spent isn't a term
  of Income − Assigned − Overspent, and a fourth box would read as one. A click opens
  the period's rows, as the Total row's Spent does. One line per currency, under its
  own sum; nothing spent, no line. Rejected: the Total row pinned to the window's foot;
  each section's spent on its name.
- **What it counts** (owner's answers to the budget review, same day): everything that
  went out in the period, every category's Spent, Saved's too (the Safety net paying a
  hospital bill is money gone), and money with no category yet, which the sentence
  names while there is any: "Spent in November: ₮3,300,000, ₮200,000 of it not yet in a
  category". So it can be more than the Total row's Spent, which leaves those
  out. Worked out in `BudgetSum.spent`, so the phone can show the same figure.
- **Not set against Assigned.** The sketch read "… of ₮4,000,000 assigned"; dropped
  (owner's pick of the review's options): a month spending a fund saved before, Tsagaan
  Sar in February, would read as far past its Assigned with nothing overspent, and the
  Assigned box above already says it. Rejected too: "of ₮4,600,000 there was to spend".
- **On the phone too** (owner: "then add it"): the line ends the phone's sum card, under
  the result, in the same words from one function (`spentWords`); the phone shows
  today's period only, and its line opens nothing (0.159.0).

## The figures of Budget's sum can be highlighted (owner, 2026-12-01)

Owner, of the boxes at the top of Budget (Income, Assigned, the result): "I want to
be able to highlight these figures."

- The figure in each box of the sum takes the mouse: drag over it to highlight it,
  ⌘C copies it as it is written, a right click offers Copy. Each box's figure is its
  own; the names and the signs between the boxes are not part of it.
- A click anywhere else lets go of it, and Tab passes over it: it is no control.
- The line under the sum ("Spent in November: …") stays a link to the period's rows;
  a click on it opens them, so it isn't also for highlighting.
- The computer only. On the phone a long press on a figure does nothing new.

## Budget: a From October column before Assigned (owner, 2026-11-26, #672)

A category whose Assigned and Spent were equal showed a short Left in coral, and a coral
bar, because it had come into the month short from the month before. With the line under
Left gone (#471), nothing on the row said so. The owner: "This math doesn't make sense
to any living human."

Three were offered: the shortfall in words in the spot after the name ("₮X short from
October", recommended: no width, no height), **a column of its own**, and a tooltip on
Left. The owner picked **the column**.

- **A column before Assigned**, headed with the top card's own words for the same thing:
  **From October** by month, **From the pay period before** by paycheck. Each row now
  reads as a sum: From October + Assigned − Spent = Left.
- **Only while some category brought something in.** The period the budget began in has
  no column. A row that brought nothing in leaves its cell blank, not ₮0.00.
- **Short coming in is coral while the row is still short**, as its Left is. Made up
  since, or spent ahead by a paycheck (#468), it's ordinary ink with a minus. Money
  brought in is ordinary ink.
- No total for it on the Total row, as Left has none there; the top card's From October
  is the budget's whole.
- Rejected: the words after the name (the owner's pick was the arithmetic, not a
  sentence) and the tooltip (a warning that must be hovered isn't one).
- **On the phone**, an opened category's figures start with the same line, **From
  October** over Assigned, when it brought something in: coral while it's still short
  (#672).

## Several budgets in one ledger (owner, 2026-11-29, #675)

**Taken out 2026-12-26:** see "One budget" at the end.

The owner wants to track a business's expenses in BetterBudget beside the household's, as
a separate budget, each account belonging to one of them. Already decided when asked: no
combined view of the budgets ("I don't need this").

Two were sketched: **one ledger with a budget for each account** (recommended) and a
separate ledger file for each budget, with its own recovery key, folder and phones. The
owner picked **one ledger**.

- **A Budget switcher at the top of the sidebar** (Household ▾): the sidebar's accounts,
  Net worth, the Budget page and Payees are the open budget's. One recovery key, one
  folder, one set of backups, the same phones.
- **A new account goes into the budget that's open** (owner: "you should assume that if
  I'm adding an account it should be added to the budget I'm currently in"). Add account
  has no Budget field; that was sketched and sent back. A new category goes into the open
  budget too, and its Paid from offers that budget's accounts.
- **Every phone shows every budget** (owner's pick over each phone choosing its own), with
  the same switcher.
- **Savings is the household's only** (owner's pick): the first budget keeps the Savings
  steps, the Safety net and goals; another budget has no Savings section.
- **Paying yourself from the business counts in both** (owner's pick of three): money
  moved from a Business account to a Household account is spent in Business, under a
  category picked for it (Owner's pay, say), and Income in Household, as a paycheck is.
  Rejected: Income in Household only, and counting it in neither.
- **The ledger already there becomes the first budget, Household**, every row kept; the
  upgrade has its test, and the file is copied beside itself first, as every upgrade is.
- **The switcher shows with one budget too** (owner, 2026-12-01, 0.165.1: "I can't
  find where to make a new budget"; picked over leaving it in Settings): the top of the
  sidebar always says **Budget: Household ▾**, and its menu has **New budget…**; only a
  new ledger's own setup leaves it out. The phone's still shows from two budgets on,
  since a phone doesn't make budgets. It first showed only from two budgets on
  (0.161.0): with one there's nothing to switch to, and **New budget…** is also on
  Settings' **Budgets** card, above the Budget card
  ("Budgets" right under "Budget" read as a slip). There each budget's name is typed in
  place, as a computer's is, and Open opens another. A budget made opens at once, with no
  toast, as a new account's doesn't; ⌘Z takes it back out.
- **Which budget is open is each computer's own**, as which account is: one computer
  can have Business open while another has Household. The sidebar's accounts, Net worth
  and All accounts are the open budget's; a transfer can go to any budget's account.
  A row's Category list offers its budget's categories and Income, and import's and a
  count's Not categorized is the account's budget's own.
- **Each budget's Budget page is its own** (0.162.0, piece 3): its sum counts only its
  own accounts and categories. Income is what came into its own accounts under Income;
  Had before the budget, the day it began, its currency, the pay it runs by (By month
  or By paycheck) and "I don't have regular income" are each budget's own, so the
  household's stay exactly as they were. Settings' Budget card holds the open budget's,
  titled "Budget: Business" while there is more than one.
- **A new budget opens on its own setup**: Your accounts, Income and Money you have, as
  a new ledger's, with the switcher above it as the way back. It asks nothing about
  emergencies or which currency is saved in, since the Safety net and Savings are the
  first budget's; finishing it opens the budget's Budget page with its own first steps.
  Savings is in the sidebar, and its step band on Budget, only while the first budget
  is open.
- **Paying yourself counts in both** (0.163.0, piece 4): money moved from one budget's
  account into another's stays one plain transfer, and each budget counts its own side.
  In the budget it leaves it is spent: the row's Category column there is a chip,
  **Not categorized** (in red, as an imported row waiting is) until a category of that
  budget, in the money's currency, is picked from it, with Undo; until then it counts
  with the period's money not yet in a category. In the budget it goes into, the
  Category column says **Income**, and it counts as Income, as a paycheck does. Either
  way round: the household putting money into the business is spent in the household
  and Income in the business. The category is kept as a setting on the row, so the
  ledger's form is unchanged and a phone reads it as before; a category later deleted, or
  of another currency, drops back to no category yet. Considered: storing it
  as two more sides on the row (spent and Income), rejected because every place that
  knows a transfer by its two sides would have to learn a third and fourth.
- **The phone has the same switcher** (0.164.0, piece 5): with two budgets or more, a
  **Budget** line above the phone's tabs (Ledger, Budget) names the open one, and a tap
  lists them all; Accounts has it at its top, and a budget's setup above its steps, as
  the way back. Which budget is open is the phone's own, as each computer's is. The
  open budget's accounts, categories, sum, pay and settings are what the phone shows,
  and what it makes (an account, a category, an entry's Not categorized, setup's
  answers, Settings' Budget card, titled "Budget: Business") goes into it. The Savings
  tab shows only while the first budget is open; opening another from it goes to
  Budget. Budgets are made and named in a computer's Settings, and a transfer's
  category in another budget (piece 4) is picked on a computer; the phone says it.
- **Delete a budget asks each time** (0.165.0, piece 6, the owner's pick of three, over
  always moving its accounts into the first budget and always deleting them): Delete…
  on a budget's row in Settings' Budgets card (not the first's, whose Savings it is)
  opens a window that names its accounts and what they hold, counts its categories and
  rows, and offers **Move its accounts and categories into Household** (the default:
  every row stays, a category of a name Household has too is said, two of each to
  merge) or **Delete them too** (its accounts go as Delete on an account takes them,
  with the rows only theirs, reconciled ones too; a transfer with another budget stays
  on that side; a category still holding another budget's row moves instead of going).
  Its own settings go with it, and a computer or phone that had it open opens the
  first. One Undo puts it all back.
- **Delete from the budget menu, after typing its name** (0.183.0, #788; owner,
  2026-12-15: "I couldn't find it on the computer. Put it on the dropdown where you
  choose the budgets. Should just be a trash icon. Make sure, though, that there is a
  strong verification message similar to deleting a github repo."): the sidebar's
  budget menu has a trash icon beside each budget but the first, and it opens the same
  window as Settings' Delete…. That window, from either place, now asks "To confirm,
  type “Business” in the box below." and its coral Delete button works only once the
  name is typed letter for letter (spaces at the ends aside); Enter in the box deletes
  then. The coral border and title match Erase and Delete on an account. Rejected: a
  Delete item in words at the menu's foot (the owner asked for the icon), and leaving
  the menu without it (the owner looked there and not in Settings).
  The window's words then went twice (owner, same day): **Delete them too** ("Both
  options should be understandable when read by themselves. 'Delete them too' requires
  too much of the reader"), then every "its" ("Using the word 'its' is a problem. They
  should be standalone! It should be: 'Move Loveland Solutions accounts...' Not: 'Move
  its accounts...'"). Each line now names the budget: **Move Side Work accounts and
  categories into Household**, **Delete Side Work accounts, categories and rows** ("All
  12 rows in Side Work accounts are deleted, reconciled ones included."), "Side Work has
  1 category and no rows.", "Undo brings Side Work back with everything in it." No line
  leans on another with it, its, them or too.
  The phone too (0.184.0, owner the same day: "Add the trash icon to the phone too"):
  the budget picker that opens from the switcher has a trash icon beside each budget
  but Household, and it opens the same window, scrolling on a short screen; Undo is on
  the bar that says the budget was deleted.
- **After both reviews** (0.165.0): the phone's Assign and Move money, and the
  computer's Assigned split by paychecks, use the open budget's pay, not the first's;
  two computers' categories of one name are one only within one budget; the category
  a transfer is spent under follows a category merged in sync; setup's step and
  emergency answer are the open budget's; Start over leaves one budget; a category's
  rows, and Income's, list the transfers between budgets counted there, and the
  register's Not categorized tab counts one still without a category; an import files
  a row only under a category of its account's budget.
- **The owner's answers to the budget review** (2026-12-01): an account can move to
  another budget, with **Move to budget…** in its ⋯ ("Sure. That would be a nice
  feature"; #685, on the board). A business expense paid from a household account is
  not offered the business's categories ("No", #686): a row files under its account's
  budget's categories only. A loan or a pay-back between budgets is not set apart from
  paying yourself ("No, just leave it", #687): money moved between budgets is spent in
  one and Income in the other, whatever it is for.
- **Move an account to another budget** (owner, 2026-12-03, #685: "All of them move",
  the recommended one of three): **Move to budget…** in an account's ⋯, from two
  budgets on, opens a window that says first what it will do: how many rows go with
  it, which of their categories the other budget has already ("In Business they go
  under its own Fuel") and which it gets made for them, and which of the budget it
  leaves' categories the account paid and which account pays them from now on (one
  sentence per account, scrolling when long). Every row, past months too, moves:
  each line in the old budget's category goes under the other budget's of the same
  name in the same currency, made when it has none, Not categorized under its own
  Not categorized; Income stays. What was assigned stays where it was, so the old
  budget's past months show more left. Its transfers with the old budget's accounts
  become money between budgets (spent in one, Income in the other). One Undo puts
  it all back; redo brings back the very categories it made. With three budgets or
  more the window asks which, the next one picked. Rejected: only rows from today on
  (the account would read as two budgets' at once) and every row waiting in Not
  categorized to be filed again.
- **After both reviews, the owner's three answers** (2026-12-03):
  - **A card's payment category stays** ("Stays in Household"): Household keeps
    "Visa payment", and a payment from its accounts into the card, now another
    budget's, is spent under it when no other category was picked for that row
    (`spentAsOf`), past and future alike; Business counts it as money in.
    Rejected: moving it with the card, leaving each payment in Not categorized.
  - **Recurring payments: asked in the window** ("Ask in the window"): each one the
    account pays has a box, **Move Internet's recurring payment to Business too,
    still paid from Visa**. Ticked, the plan goes to Business's category of the
    same name (made if missing), its bills with it; unticked, it stays and the
    budget's first account in its currency pays it (as a new category's Paid
    from), its coming bills moved there. Rejected: always staying, always moving.
  - **Rows from before the other budget began** ("Say it, let me choose"): the
    window says how many and what they moved, which count in neither budget, with
    a box **Start Business on September 3 instead, so they count there**, the
    oldest row's day. Rejected: only saying it; keeping them in Household.
  - What the reviews added, decided along those lines: every category in the window
    carries what the rows spent there ("Fuel (₮120,000)"); the Income the account
    received and the money moved between it and the old budget's accounts are said
    with counts and amounts; a deleted row only goes into a category the other
    budget has (none is made for it), so the window and the move agree; an archived
    category of the same name isn't used; a budget deleted meanwhile is refused.
  - **Paychecks into the account: the window warns** (owner, 2026-12-04, #719,
    the recommended one of three): a paycheck counts in its account's budget, so
    one set up to come into the account goes with it. The window says so ("The
    paycheck set up to come into TDB Checking goes with it: from now on it is
    Business's income, not Household's"), that the budget it leaves has no
    paychecks left to budget by when that is so, and which of its recurring
    payments are set to come on that payday; the move goes ahead as before, with
    Undo, and the person changes the pay themselves. Rejected: a box to keep the
    paychecks counting in the old budget; paychecks always staying where they were
    set up.
  - The rest of the reviews' leftovers, decided along these lines (0.171.2–0.171.3):
    a row typed on a phone or another computer before it heard of a move is filed
    under the account's budget's category of the same name, else its Not
    categorized, when it comes in; a category the move makes takes its original's
    group, note, fund pick and a plan without a due date; money sent to a third
    budget keeps its category, the other budget's of the same name; the window says
    what Had before the budget does in each budget; redo brings back the very bills.
  - **What was already paid stays paid** (#826, 0.194.3). With a recurring payment's
    box ticked, the ones made before, skipped or paid in part go with it: Business has
    Internet's next payment to come, and what is left of one paid in part, not the ones
    Household made. Before, the payment's very first date came back as due, however old,
    a part payment's rest came back as the whole, and a savings goal arrived as a payment
    to make. With the box not ticked, Household's payments stay paid and its next one
    comes from the account that takes over; a row that had been taken as Household's
    payment can pay one of Business's. One confirmed on its own row stays Household's
    payment, as only that row says it was paid. What a phone that hadn't heard of the
    move sends in later is treated the same way, and a payment it scheduled for a day
    Business has already goes. Not covered yet: #828.
- **The Budget page names the open budget** (#692): while there are two budgets or
  more its heading is **Budget: Business**, in the words of the sidebar's switcher and
  Settings' Budget card; with one it is **Budget**.
- **The phone makes and names budgets too** (owner, 2026-12-03, #691: "Yes, like the
  computer"): the phone's Settings get the Budgets card (each budget's name typed in
  place, Open, **New budget…**, which opens the new one on its own setup), the
  account's ⋯ has **Move to budget…** with the computer's words and boxes, and money
  leaving for another budget's account has a Category field on the opened row, saved
  at once with Undo. This replaces "a phone doesn't make budgets" above.

## A bank file that ends before the opening balance's day (owner, 2026-12-01, #700)

The owner typed an account's balance for today, then imported a file that started at
nothing but ended a month before today. The window took the file's rows as ones the
opening balance already counted, moved the balance before them at a negative figure
(today's balance less everything the file adds up to), and said "Rows from before this
file, or ones not cleared, can make the difference". The missing rows were after the
file, so both the figure and the reason were wrong ("help me understand this. The
opening balance should be zero").

Asked how to help a person when this happens, the owner picked **A** ("A, build it"):

- When the file's last day (or an OFX file's balance day) is before the opening
  balance's day and the file's balance isn't the one the account would have, the
  warning says so with the days and amounts: "This file ends on …, before this
  account's opening balance (… on …). The file ends at …, so rows worth … from between
  those days aren't in it."
- Two choices: **Start the account at … on …, as the file says** (the default: the
  bank's own figure, the day before the file's rows) or **Keep … for … (start at …)**,
  the move as before. There's no "Leave it" here, since nothing would count twice.
  Under them: "Next, export from your bank through … and import that too."
- Started where the file starts, the opening balance holds nothing after its own day,
  and the balance given is kept (`opening.stated.<account>`). Until the cleared
  balance on that day agrees with it, the account's page says "… apart from this
  account's balance on …. Rows after … aren't here yet.", with **Import
  transactions…** and **Stop showing this** (undo). The phone's account card says the
  same, under Never reconciled, with Stop showing this; its Import button is just
  below.

Rejected: **B**, better words only (the negative opening balance would still happen
and be fixed by hand), and **C**, asking before the window whether to export again
(it asks every time someone means to import an older file).

After both reviews: where the account starts, and what's missing, are worked out
from the file alone (its own balances), with the balance given for the day (the
opening balance with any rows taken out of it put back) and the rows already here
between the file's end and that day. So an older file imported after a newer one
isn't taken as ending early, and cleared rows elsewhere don't shift the start. A
card's file that writes what's owed as a positive figure is read as owed. The line
on the account's page names both figures ("You gave … for …, and the rows here come
to … by then"), counts rows typed by hand as here, says the balance given may be off
once the bank's rows reach that day, and goes once a reconcile reaches it. Keep says
where the account would start ("the account would start at …").

## The Reports page: what was spent (owner, 2026-12-02, #704)

The owner (2026-12-01): "at some point, I also want to see some pie charts or
something. I want to be able to see what I spent my money on over the past month (or a
time period I select) or how much I spent on a given category specifically over the
past month or a time period I select."

Three were sketched, each on the computer and the phone, each with both views (every
category, and one category): **ranked bars** (recommended), **a donut with its list**,
and **month by month** with a row of category chips. The owner: "I kind of like all of
them. Can we do that?" So the page has all three, built one at a time: Bars first, then
Donut, then Months, with a switch at the top once there is more than one (offered only
while there's something for it). The view picked last is remembered on each computer
and phone; the page first opens on Bars.

- **A page of its own, Reports** (Тайлан), in the sidebar under Payees. It was built
  as "Spending"; the owner asked for "Reports or some name like that", since Budget
  has a Spending tab. The words reviewer picked Reports (Mongolians say "сарын
  тайлан"); a first-time reader expected something formal to print behind it, which
  the page answers at once: it opens on "Spent in November 2026" and the bars. The
  owner chose **Reports**. Rejected: Spending (the tab's name), Spending report (still
  starts with Spending), Where it went (a question among nouns, long in Mongolian),
  Spent, Insights (app-speak). On the phone it opens from Accounts (under Payees) and
  from the "Spent in November" line under Budget's sum, which opened nothing before.
- **The figures are Budget's own.** A span is counted by the Budget page's own
  counting over its days (`spendingOf` in `domain/spending.dart`, from `Budget.of`), so
  a month here is the "Spent in November" line to the tugrik: every category's Spent,
  Saved's too, and **Not yet in a category** for money out with no category (still in
  Not categorized, in a category since deleted). Spent reads as Budget's Spent column
  does: no sign, a plus where more came back than went. It follows the open budget.
- **The span**: Month, 3 months (the three ending with the month shown), Year, or
  Custom… (two days, typed or picked). The arrows move it by its own length; Later stops
  at the span today is in, since nothing after today is spent. Custom… starts from the
  span on screen.
- **Bars**: every category that spent, most first, a bar as long as its share of the
  largest, then its amount and its share of the whole ("<1%" for a share too small to
  round to 1%). The bars are one color, the blue of what is clicked: their length is
  all they say, and the Budget page's three colors (what's left) would mean something
  else here. A click on a category shows it alone; on the money with no category, its
  rows.
- **One category**: what it spent in the span, what was assigned to it in the span
  when anything was, a column for each week (a month or less: 1–7, 8–14, … from the
  span's first day) or each month (longer), each with its figure over it, and **Where
  it went**: its payees, most first, a card's payments counted in it named by the card.
  **Show the 31 rows** opens All accounts on them, filtered by the category and the
  span (a span that isn't a month says its two dates on the filter's chip). **All
  spending** or Esc goes back. The phone opens it on a page of its own; its rows aren't
  offered there yet, as the phone's Ledger has no category filter.
- The page keeps its span and category while the person looks at the rows and comes
  back.
- **What the reviews changed** (both passes, 2026-12-02):
  - **A span starts no earlier than the budget's first day.** Before it, Budget counts
    money out unevenly (money with no category isn't counted; a card's payment is
    counted whole beside what was bought on the card), so Year or a long Custom… would
    be too low in one place and too high in another. The page says so under the span:
    "The budget began on 2026.10.05. Spending before then isn't counted here."
  - **An archived category's spending counts**, on Reports and in Budget's "Spent in
    November" line alike: it went out all the same. Before, the line left it out.
  - **Not yet in a category** opens its rows only while its figure is all money out
    still in Not categorized; rows in a deleted category or in a category's other
    currency aren't on that tab to show.
  - A category paid by more than one card or loan names their payments together,
    **Payments on cards and loans**, not under the first card's name.
  - On the phone, by paycheck, the line under Budget's sum opens Reports on the pay
    period's days (as Custom…), the figure it says.
  - A Custom… day that can't be read is marked and the span stays as it was; days are
    counted on the calendar, so a clock change for summer time doesn't shift a span.
  - The figures are worked out once per ledger read, not on every redraw.
- **The owner's answers to the budget review's questions** (2026-12-02):
  - **A bill paid early counts in the month the money went** ("It's a report. It shows
    reality."): rent for 12.01 paid on 11.30 is November's on Reports, as Budget's
    Spent column already counts it.
  - **Money shows in the currency it left the bank in** ("It should show in whatever
    currency it cleared the bank with"): a won purchase filed under the tugrik
    Groceries is Groceries in the won list, not money with no category; opened, it
    shows those rows alone, with nothing assigned. Money exchanged from one currency
    to another is still not spending.
  - **Spending out of savings is set apart** ("If it's budgeted from savings, use it;
    otherwise, it's set apart"): read as a Fund or Goal being budgeted spending,
    among the bars, and what is spent straight from the Safety net (what Budget lists
    under Saved) going under **Spent from savings**, below them and on its own scale,
    so a hospital bill doesn't shrink the groceries. It still counts in the total.
- **Pie** (0.168.0, the second view): **Bars | Pie** beside the page's name (on the
  phone, over the span), the one shown last kept by each computer and phone as its own
  setting (`sync.reportsView`, as the open budget is), nothing to undo. The five biggest
  categories are a slice each, biggest first from the top, clockwise; the rest are one
  slice, **Everything else: 3 more**, whose line opens out into each of them; the money
  with no category is a pale slice; **Spent from savings** is listed under the pie with
  no slice, set apart as on Bars. A click on a slice or its line opens the category,
  which in Pie is a pie of its payees (Where it went), the five biggest and **Everyone
  else**. A sixth slice when only one is left past the five. **The slices' colors**: first drawn in
  the logo's blue and green, full then lighter, to keep gold for done and safe and coral
  for a shortfall; the owner, seeing it: "You can break the rules in the chart screen.
  We need colors." So the six are blue, green, gold, coral, and a violet and a teal that
  are the charts' alone, each with a day and a night shade (`donutColors` in
  `ui/spending_donut.dart`, allowed gold by `schemes_test`). On a chart a color names a
  category, nothing more.
- **Over time** (0.169.0, the third view, sketch C): the switch is **Bars | Pie | Over
  time**. Named Over time rather than Months: on a month's span its columns are
  weeks. Over the bars list, a column for each week (a month or less) or month
  (longer), each with its figure over it and its name under it, to today and no
  further; what came straight out of the Safety net is stacked on top of a column,
  lighter, so a hospital bill reads as savings and not as a month of everyday
  spending; under the columns, "₮… a month on average" (or a week), the stretch today
  is in counted as far as it has gone. A category opens on its own columns, as from
  Bars. Sketch C's row of category chips was left out: a click on a category in the
  list shows its columns already.

## Bills are Recurring payments (owner, 2026-12-02)

Owner: "Let's change 'Bills' to 'Recurring Payments'", and asked whether only the names
or every sentence: **everywhere**. The type card is **Recurring payment**, the Budget
section and the first steps say **Recurring payments** (the app's sentence case), and
every sentence about one payment coming due says payment: "Was this the Rent
payment?", "Rent paid. Next due 01.01", "No payment this time", "2 payments · ₮… through
12.20" in the forecast, "No, it's all paid". The Mongolian already said төлбөр and is
unchanged. The window asking about a part payment is wider, so its three answers fit
on one line.

## Recurring payments grouped by how often they come (owner, 2026-12-02)

Owner: "The bills should be subcategories in the budget screen of when they'll next be
paid … something like Section: Recurring Bills – Monthly: 1st Tithing, 1st Fast
Offering; Semi-Monthly …", and "get a committee together". The committee (layout,
words, flow, a first-time user, the budget expert) drew two: **A, by how often** (the
owner's note) and **B, by paycheck** ("Before your 12.10 paycheck", "Later"), which the
budget expert backed for a household budgeting by paycheck. The first-time user found
A says how much and B says when, and wanted a total either way. The owner picked **A,
with the total on the heading**.

- Under **Recurring payments**, a small heading over each group, in the words How often's
  menu gave it: Every month first (the owner's note), then Twice a month, every so many
  weeks or days, Every payday, every so many months, Every year, so many dates a year,
  and **Once** last (a dated payment that doesn't repeat). Group headings only with two
  groups or more, as sections are.
- The date the row waits on, **MM.DD**, before its name ("1st" can't say a yearly date,
  and Mongolian would need a case ending); quieter ink once paid or skipped. A late one
  keeps its missed date, in ordinary ink, and its spot says Late.
- **Rows stay put** all month (the flow member): by the day of the month for every
  month and twice a month, else by the date this period waits on; a payment's state is
  in its spot (paid 12.01, Late, Assign), not in where it sits. Before, a short one went
  first and a paid one last, moving the row just assigned.
- Beside the heading, what this period's recurring payments still ask to be assigned:
  "₮150,000 still to set aside before your 12.10 paycheck" (by month, "… in
  December"); nothing when nothing is. The phone's Budget has the same groups and line.
- Mongolian: the section is «Тогтмол төлбөрүүд», what banks call standing payments
  (the words member), the type card staying «Төлбөр».
- The budget expert's questions about how money is counted (Tithing as a share of each
  paycheck; a credit card's payment asking again for what Groceries set aside; a card
  whose payment changes each month) are for the owner, asked next.

## Money set aside in a category and then exchanged (owner, 2026-12-05, #497)

Since #461 an exchange counts as gone from one currency (**Exchanged** in the sum) and
come into the other. The budget review found that money given to a "Trip" or "Dollars"
category and then changed into dollars counted twice: Exchanged took it off Not assigned
while the category still held it, so the sum read "Assigned too much" by that amount.

Two ways were offered: **A**, the exchange row names the category the money came out
of, as money moved into another budget's account already does (#675); **B**, nothing on
the row, and a line beside Exchanged offering to take the amount from a category's
Assigned, with Undo. The owner picked **A**. B was rejected: it guesses the category and
asks again for each exchange.

- On the side the money leaves, the exchange row's Category is a chip, **Transfer**
  until a category is picked, listing that budget's spending categories in the money's
  currency. Picked, the chip shows the category and the toast says "Filed under Trip",
  with Undo; the list then starts with **Not from a category**, which puts it back
  ("Counted as Exchanged"). An exchange with none isn't waiting for a category: it
  isn't in Not categorized's count and its chip isn't coral.
- Picked, that side counts as spent from the category, not as Exchanged: Trip's Left
  goes down and the sum adds up. The other currency still counts what came in as
  Exchanged. The category's rows and totals list the exchange, and **Reports shows it
  as spent from Trip** (the trade drawn with A).
- Filed under a **Recurring payment**, it pays that payment (#725, 0.194.1), as any row
  filed there does (owner, 2026-10-21): near its amount at once, with its own Undo and
  "Sent abroad paid. Next due 10.18."; otherwise the window asks. The same for money
  moved to another budget (#675). Until then the payment stayed scheduled and the
  forecast took the money out twice. On the phone the payment's row asks.
  Filed under another category afterwards, the payment it had made is to pay again, and
  the toast says so: "Filed under Tuition · Not the Office fee payment. It's still due
  11.12."
- The same setting as money between budgets (`transfer.spentAs.<row>`), so it reaches
  the other computers and phones as one already does. The phone's open row has the
  same choice.

## A memo on the phone's entry screen (owner, 2026-12-05, #386)

Owner, 2026-11-07: "there's no memo field on the mobile app. That's bad." A receipt's
detail ("АИ-92", "QPay") is written down where the spending happens.

- **Memo is a row on the entry screen's card**, tapped to type in a box as Payee is
  (the owner's pick of two). An entry saves it as its row's memo on every computer; a
  split's too, a transfer's too; opened again to fix, it is there; Clear empties it.
  A memo typed and then emptied is none. Rejected: Memo as a second line in the box
  Payee opens (no new row, but out of sight until Payee is tapped, and a transfer,
  which has no Payee row, could have none).
- **Date and Memo share the row**, Date on the left half and Memo on the right (the
  owner's pick, once told what a full row costs). A full Memo row made the rows above
  the pad scroll on her Galaxy (2 points at ordinary text, 20 with her text turned up),
  where nothing scrolls today, and about 43 points on an iPhone SE or small Android.
  Rejected: the full row, scrolling. On its half a long memo is cut short (the whole
  of it is in the box), and a date this year shows as `12.04`, another year's in full.
- A computer on a build from before takes such an entry in without its memo, and
  the row is then the same on every computer, so the memo is gone for that entry;
  the phone and computers are updated together, so this is only while one lags.
- The waiting list's line under an entry ends with its memo, after the date: it is
  what tells two alike apart (from the budget review).

## Restore this backup? says what it takes back (owner, 2026-12-10, #451)

The owner picked sketch A of three: **sentences, device by device**. For a backup
of this ledger, "Here now" gives way to a card, "Since this backup was made", with
one whole sentence a line, and nothing the restore puts back left unsaid:

- "6 transactions added on Pixel go away." One line for each place rows were
  added, most first, the device by the name it was given; this computer is "this
  computer", and on the phone this phone is "this phone". Devices with no name
  are one line each kind, "a phone" or "another computer". A row typed with a
  later date counts; a payday or bill the app still expects, an opening balance
  and a reconcile's adjustment come and go with what made them.
- "1 transaction changed since goes back to how it was.", "1 payday or bill
  confirmed since is no longer confirmed.", "The cleared marks of 3 transactions
  go back to how they were." and "2 transactions deleted since come back."
  Without a device: the ledger keeps who made a row, not who changed it.
- "Assigned in 4 categories goes back to how it was."
- "Holiday fund, added since, goes away." and "Old wallet, deleted since, comes
  back." (two or more: "3 accounts and categories added since go away.")
- "Other settings changed since go back too." for a plan, a pay, a payee's
  settings, a budget, an account's name or Type, or a setting ("Settings changed
  since go back to how they were." when it is the only line). The devices' names
  and the app's records of them aren't settings.
- Beside an open lock, under a rule: "Khan Bank was reconciled on 12.08. The
  restore takes that reconcile out on every device. Its difference of ₮2,500 goes
  too. The 40 transactions it locked can be changed again." ("on every device"
  only while the ledger is shared; the difference only when one was saved.) A
  transaction the reconcile only marked is said here, not again.
- Nothing since: "Nothing has changed since this backup was made."
- The line for a shared ledger names the devices and keeps what the 2026-11-19
  line promised: "Pixel and Mac mini get this backup too, through My
  Drive/BetterBudget. What they’ve entered and haven’t sent yet comes in
  afterwards." (three or more: two named and "and 2 more"). While any of them
  has no name, or none has been read yet, the line is the one from 2026-11-19.
- The phone's Restore sheet says the same, larger, with the shared line when its
  ledger is in a folder. Both scroll when the card is long.
- Another ledger's file, or one that doesn't say which ledger it is, keeps "Here
  now", since "since" means nothing for it. A comparison that fails does too; it
  never refuses a good backup.

What the reviews left, settled along those lines (0.174.7, #451):

- Rows from a bank's file have a line of their own, on whatever device they came
  in: "12 transactions imported from bank files since go away." The device lines
  count what was typed.
- A cash count is said as one: "1 cash count since goes away."
- A row the backup holds as deleted and brought back since (an Undo, or an
  import that revived it) isn't "added": "1 transaction deleted before this
  backup and brought back since is deleted again."
- A payee's name given to rows already in (the payee's card) is said by the
  payee, not as rows changed: "8 transactions shown as Little Steps since go
  back to their old payees." Three payees or more are one line for all their
  rows.
- Accounts and categories are counted apart: "2 accounts added since go away.",
  "3 categories added since go away." (and "deleted since come back"); one of
  either is still named.
- The card follows the ledger while the dialog is open: what another computer or
  phone sends in meanwhile is in it.

Rejected: **B, the rows that go**, listed by device with "Show 3 more" (exact, but
long after a few busy days, and a list to read before one click); **C, a
timeline** from the backup to today, a lane a device with a count each day (it
says when, which matters less here than what goes).

## No key deletes a row (owner, 2026-12-13, #750)

Delete and Backspace with a row chosen deleted it at once, with the gold popup and
Undo. Right after an import a stray Backspace took a bank row out unseen, and the
next import treated it as deleted on purpose, so the account stayed one row off and
the cause took a look at the ledger's history to find. Offered three ways (ask in
the row on the first press, delete but leave the row struck through with Undo, or
the key only opening the bar), the owner chose none of them: "backspace should not
delete a row. that's terrible. they should be able to right-click delete or click
the delete buttton, but not backspace."

- Neither key does anything to a row, on the computer (Delete on Windows too).
- A row is deleted with **Delete** on its bar, as before, or from a new
  **right-click menu** on the row: **Edit**, **Mark cleared** or **Mark uncleared**,
  and **Delete** (coral, under a rule), the bar's own words, opened where the click
  was. A reconciled row's menu has Edit only; a transfer locked on its other side
  has Edit and the cleared mark, as its bar does. Esc or a click away closes it.
- Deleting from either still shows the popup with Undo, and ⌘Z undoes it.

Rejected: asking in the row on the first press (still a key that deletes), leaving
a deleted row struck through (a stray key still deletes), and the key opening the
bar (a key that leads to deleting).

## Right-click a regular income for Edit… and Delete (owner, 2026-11-02, #339)

On Budget's Income tab: "I want to be able to right-click things in this list to
bring up a quick-edit menu with things like Edit... and delete."

- A regular income's line opens a menu where it was right-clicked, lit while it is
  open, as a category's does: **Edit…** opens its form, **Delete** (coral) is the
  form's Stop counting on this income, in the owner's word. Esc or a click away
  closes it; Esc now closes every right-click menu (a category's, an account's,
  a row's), which before stayed open after a right-click until a click away.
- When categories are budgeted per that income, the label is **Delete…** and the
  form's popup asks first where they go; with none, it goes ahead at once. Paydays
  that came stay, and Undo or ⌘Z puts it all back.
- The toast after a stop, from the menu or the form, names the income and the money
  no longer expected ("Jenny stopped. ₮1,200,000 still to come on 10.10 won't be
  expected. Paydays that came stay."), and on its second line where its categories
  went and, when its pay periods were what Budget ran by, "The budget now goes by
  month." (budget review: two salaries in a household, and a page that switched to
  months unsaid).

## Clear September's Assigned is hidden for now (owner, 2026-12-13, #762)

Looking at the Budget page's top (#753): "The \"Clear September's\" button takes up a
ton of space and is in the wrong space anyway. We need to put it in a better space,
but for now, mark it as a todo, and remove it."

- The button at the right end of the sum's row (and, for a currency with no sum, the
  end of the Assign what's planned row) is gone (`_offerClearAssigned` off).
- Its window, the write with its undo and redo, and its test (skipped) stay, so it
  comes back by turning the switch on once #762 gives it a place, decided with the
  rest of the page's top (#753). Until then a month's Assigned is cleared category by
  category.

## The Budget page's top: the sum on end, beside where the money can go (owner, 2026-12-13, #753, #762)

Of the top as it was, a row of boxes per currency, a Spent line, Assign what's planned
and a band, each under the one before: "this is an ugly, incomprehensible mess, and a
huge waste of real estate." Then: "The real estate there is important … I want to
understand what is happening at a glance. So, throw out what's there, and I want to
hear some ideas." The design committee and the budget expert agreed what the top is
for: to say, before a category is read, whether the period's income is all given out,
and if not, how much is waiting or how far short it is and why; then to offer where
that money can go.

Three sketches that differ in kind, live, each shown as five months (money to give
out, all assigned, short, two currencies, a finished month):

- **A, one reading.** One box, its name changing with the month, the reason beside it,
  the sum behind "Show the sum". The shortest. Not picked.
- **B, the sum on end, beside where the money can go.** The owner's pick: "Let's go
  with B".
- **C, no top.** The reading in the title's row, and buttons on the tabs' row that
  narrow the list to the rows that need a hand. Not picked.

Two lines the budget expert asked for, days left beside day-to-day money left and what
a short month does to the next, were offered and refused: "no, I don't want either of
those lines. This is a 'show, don't tell' section of the page." **The top of Budget
shows figures and offers buttons; it doesn't explain or advise in sentences.**

What B is:

- **The sum stands on end**, as a receipt does: each term a line, its name on the left
  and its figure on the right in the term's color (Income green, Assigned gold,
  Overspent coral), its sign in quiet ink before it, a rule, then the result in its
  edged box, named as before (Not assigned, Assigned too much, Over budget, Still
  short from November, Short). It can't wrap, whatever the terms. The boxes round the
  terms (2026-11-14) are gone; the result keeps its.
- **A second currency is a second column of figures** under the same names, blank
  where it has no such term, and its own result box beside the first.
- **No line of parts under a short result**: the lines above it are the parts.
- **"still to come" stays, as a quiet note under Income's name**
  ("₮2,100,000 still to come"), one per currency that has any: that much of the
  figure isn't in an account yet, and the sum would mislead without it. It is a
  fact about a figure, not one of the refused lines of advice.
- **The card beside the sum** takes the rest of the width and holds the places Not
  assigned can go: Assign what's planned (its warning still inside it), then, under a
  line, the one question or step of the moment: the first period's "Start the budget
  on … instead", else the walkthrough's step (the card's edge blue), else the Savings
  step, its picture and marks, how far it is, its bar and its one Assign.
- **What was spent**: the sentence "Spent in December: …" under the sum while the card
  has something to offer. When it has nothing (a period that's over; every plan filled
  and no step), the card holds it instead: "Spent in December" with "Show these
  transactions" beside that heading, and the figure under them, smaller than the
  result's (the answer is the box beside it; budget review). The link is beside the
  heading because under "₮… of it not yet in a category" it read as opening only
  those rows. Nothing spent and nothing to offer: no card.
- **Cents all the way down a column, or not at all** (budget review): when one line
  of a currency has cents, every line of it shows them, so the digits line up and the
  column adds by eye. The result's box shows cents only when it has them, as before.
- **Side by side**, so the top is as tall as the taller of the two; the card goes
  under the sum only where it would be left narrower than 380 points.
- **Clear December's Assigned…** is back (#762), on each currency's Total row at the
  list's foot, beside the Assigned total it empties, as a link. The row says which
  currency, so the words name none. With one category there is no Total row and no
  Clear: its Assigned is the field on its row.

Raised and dropped: a strip as long as the month's income with the amounts written on
its pieces (in a short month the pieces are longer than the strip, where the bar of
2026-11-14 failed).

The phone's sum was already lines with their signs (#528) and is unchanged.

**Other income into the pay's account isn't the pay (owner, 2026-12-14, #766).** The
owner, on the new top: "Why is the 'still to come' value so high?" It was too low. A
regular income of ₮1,500,000 on the 1st and the 16th; the 1st's pay came; on the 2nd
₮900,000 from someone else went into the same account under Income ("it was
separate"). The app took any Income into the pay's
own account for the pay arriving, so on the 14th it said "₮600,000 still to come" where
₮1,500,000 was. Now such a row counts as the pay only when it is tied to it, or its
payee (the bank's words for it, or its memo) names the pay's own payer. A row with no
payee, and a pay with no payer set, can't be told apart and count as before
(`_fromItsPayer` in `domain/budget.dart`).

Code review, fixed before merging: the columns are measured over the page's own text
style (a bare style leaves out its spacing, and a name wrapped); the left side is no
wider than the sum, so a long Spent sentence wraps under it; the Total row's Clear
link and the Savings step's button give way with an ellipsis before they overflow.

## The phone says when it's behind (owner, 2026-12-14, #765)

The owner's Pixel took nothing in from the other phone and the Mac for two weeks.
All the while the phone's Budget and Accounts said "From your computer 2026.11.28
09:16" in small gold type, and the Ledger page, where they look, said nothing.
The owner asked for a line saying the phone is behind.

- When the phone hasn't finished a look at the folder for more than a day (a look
  with nothing new still finishes, so a quiet household never sees it), the line
  says: "This phone hasn't been able to bring in changes from your other phones and
  computers since 11.28. Its amounts may leave some out." In ordinary ink at 14
  points, semi-bold: gold is for what is done and safe. On Budget and Accounts it
  takes the date line's place; on Ledger it stands above the rows, whichever
  account is open, and only while it lasts.
- Under a day, the date line stays as it was ("From your computer today 08:10"),
  in gray instead of gold.
- Rejected: the first draft, "Nothing has come in from your other phones and
  computers since 11.28" (the budget-app review: it reads as "nobody entered
  anything", and says nothing of what it does to the amounts). Rejected too: a
  shorter wait than a day, for now. A look that fails for an hour may only be no
  signal.


## A Budget row says when its payment is ready, and asks for money on the row (owner, 2026-12-14, #764)

The owner: "The Budget page isn't user friendly. It isn't readily apparent when
something (like rent spanning three months) is fully funded. Moving the money isn't
intuitive." The design committee's reports were folded into three sketches. The
owner picked **A** ("I like A").

- **How much is ready, on the row.** A payment with a date (rent every three
  months, a monthly bill, an amount by a date) has a bar of the whole payment and
  the words "₮500,000 of ₮1,500,000 ready"; when it is all there, "All ₮1,500,000
  ready" with a green tick and a full bar. The word is **ready**, not "fully
  funded". A recurring payment's ready is never more than the row's Left: money
  spent from the category isn't there for the payment (the two reviews). A row
  that is paid, skipped, ended or not begun says that instead, with no bar.
- **This period's part, in words.** When this month's share is assigned the row
  says "December's part is in" (by pay: "This pay period's part is in"). Sketch A
  drew that as a white mark across the bar and the owner asked "What are those
  little vertical white lines for, though?": a mark that has to be explained is
  said in words instead, and the bar carries no mark.
- **Bars line up.** Every row's bar starts at the same place and is short
  (110 to 180 points), so the words after it have room. Left's column gave up the
  idle 116 points it kept for the "Move money" label; that label, shown when the
  pointer is on a row, sits at the end of the row's words.
- **A row that needs money asks on the row.** While Not assigned covers it:
  "Assign ₮500,000", one click, as before, now also on a row that is overspent
  (overspending has already come off Not assigned, so covering it takes nothing
  more from it). When Not assigned can't cover it: "Move ₮8,000 here…", which
  opens the list.
- **Moving money is a list under the row, not a floating box.** It opens from the
  row's link, from Left, or from "Move money". Two buttons say the way, "Into
  Dining out" and "Out of Dining out" ("Swap" is gone: the first-time reader took
  it for trading two categories). An amount, filled in with what the row needs;
  then one line per place the money can come from or go to, each with what it has
  and what it will have ("then ₮92,000 left", "then ₮5,000 overspent"). One click
  on a line moves the money. Going out, the categories that need money come first
  under "Needs money", and a click on one with no amount typed gives it what it
  needs. More than the row has is said with the numbers and still goes through
  (warn, don't block). Esc, Cancel, a click away or a second click on Left closes
  it. One Undo puts both sides back.
- **From the two reviews.** Taking money from a payment says what that does to
  it: its line in the list reads "then ₮1,492,000 of ₮1,500,000 ready", and out of
  the payment's own row the same is said under the amount ("After this, Rent will
  have ₮1,492,000 of ₮1,500,000 ready."); the move still goes through. "Move
  ₮8,000 here…" shows only while some category, or Not assigned, has money to
  give; with none anywhere the row keeps Assign. What a need takes from Not
  assigned is the need less what the row is already overspent. The Assign link
  on an overspent row says, when pointed at, that Not assigned stays the same.
  Going out with no amount typed, a category that needs more than the row has
  says how much a click moves ("needs ₮8,000, a click moves ₮5,000"). Enter in
  the amount goes to the first line, and Enter there moves the money. Pointing
  at a row never takes away its link to make room for "Move money". A goal's
  bar starts where every other bar does.
- **Three answers from the owner** (2026-12-14: "go with your recommendation
  on all three"), to questions the budget app review raised:
  - *The Not assigned line when it doesn't change.* Covering an overspent row
    from Not assigned leaves Not assigned where it was, and "₮1,200,000 … then
    ₮1,200,000 not assigned" read as broken, or as free money. The line says
    why: "stays ₮1,200,000: this ₮8,000 came off when it was spent"; with more
    typed than the row is overspent, "then ₮1,188,000 not assigned: ₮8,000 of
    it came off when it was spent". Rejected: leaving the two figures.
  - *A category that money was moved out of.* Entertainment, planned and
    assigned ₮100,000, gives ₮8,000 to Dining out; it then asked for it back
    in blue all month and sat under "Needs money" in every list. A category
    that isn't a payment, with money already in its part, says "₮8,000 under
    plan" in gray, with no link, and isn't under "Needs money". A part with
    nothing in it yet (a new month, or the next month's days in a paycheck)
    still offers Assign. The blue links stay for overspending and for
    payments. Rejected: remembering each move so the row wouldn't ask (a
    change to what the file holds, for a quieter row). Assign what's planned
    at the top still counts it.
  - *A payment whose date passed with no row entered.* Rent due 11.20, not
    typed in yet: December's row had moved on to "02.20 Rent · ₮0 of
    ₮1,500,000 ready" beside a Left of ₮1,500,000. While the earlier payment
    has no row and its money is still in the category, the row stays on it:
    its date, how much of it is ready from what the category holds, "not paid
    yet" once the date is past, and no tick beside a past date. The next
    payment is still asked for, by its date: "Assign ₮500,000 for 02.20".
    Entering the row, or "No bill this time", moves the row on. A payment due
    in the period on screen, past its date and not paid, also says "not paid
    yet" and has no tick. Rejected: keeping the row on the next payment with
    the words "11.20's ₮1,500,000 not paid yet". What is counted didn't
    change: the budget already kept an unpaid payment's money apart (#357).
- Rejected: **B** (a Payment column at the end of each row for how much of the
  payment is ready, and a Move money button that turns the page's own rows into
  the picker: click the Left it comes from, then the Left it goes to) and **C**
  (a card at the top of the page listing what still needs money, away from the
  rows). Rejected too: "Put in ₮500,000" on the sketch's button, a slip; the word
  is **Assign**.

## Deleting rows: a lock, buttons at the right, Bulk actions (owner, 2026-12-15, #776)

"I can't delete an entry on the ledger page. We need to make an intuitive way for
people to do that." Delete was on the row's bar and its right-click menu (#750),
but not on a reconciled row, and nothing said why: "It wasn't apparent to me why I
couldn't delete the reconciled rows. I know the gold marker tells me it's
reconciled, but that isn't very intuitive."

- **A reconciled row's mark is a gold padlock**, in the cleared column and beside
  "Last reconciled on …". Gold keeps its job (what's done). The lock still holds:
  a reconciled row has no Delete anywhere, enforced in the database.
- **The buttons under a clicked row sit at its right end** ("I expect to see
  buttons on the bottom right corner. They are on the bottom left."): Edit,
  Categorize, Mark cleared, Move to, Delete, then ✕ a little apart. A locked row
  says what's locked first, then its buttons.
- **The editor has Delete**, coral, in its bottom right corner under Save (on the
  remember line when there is one). It shows exactly when the bar's Delete does:
  not on a reconciled row, a transfer locked on its other side, a category's
  bill (which has No bill this time) or a bill being confirmed. Deleting drops
  the editor's unsaved changes; Undo brings the row back as it was.
- **Bulk actions, the way other programs do it** ("You often reinvent the wheel.
  Just do what other applications do. There should be a 'bulk actions' option at
  the top."). A box at the left of every posted row, one in the column header
  that ticks every row shown, or with any ticked unticks them (a slip shouldn't
  tick 200 rows), and Shift-click ticks from the last box clicked. Esc unticks. A ticked row is washed blue; ticking doesn't open its
  bar. **Bulk actions** follows the filter tabs, dim until a box is ticked, then
  "Bulk actions (3)". Its menu offers only what a ticked row can take, each with
  its count: Mark 2 transactions cleared, Mark 1 transaction uncleared,
  Categorize 3 transactions… (the category list), Move 3 transactions to… (the
  accounts in their currency), and Delete 3 transactions in coral under a rule.
  Reconciled rows aren't counted for Delete, clearing or Move, splits and
  transfers not for Categorize. A row taken out of an opening balance (#260) is
  kept out of a bulk Delete and said ("taken out of an opening balance kept:
  delete it on its own"), since its own Delete offers to put it back; a bulk
  Move says "uncleared there" as one row's does. Each action is one undo, with a toast that says what it left:
  "3 transactions deleted · 1 reconciled transaction kept". Ticks belong to what
  was on screen: another account, All accounts, another tab or a change to the
  search starts with none, and an action acts only on ticked rows on screen. No boxes while reconciling or in
  the Scheduled tab. Computer only; the phone records and checks.
- The column costs 26 pixels of width, taken from the payee. Rejected: boxes
  only on hover, ⌘-click and Shift-click with no boxes (keyboard only), and a
  Choose rows button that turns the boxes on (one more button on the page).

## Delete… on a reconciled row takes back its reconciles (owner, 2026-12-15, #778)

A reconciled row had no Delete, and nothing said how to get rid of one that was
wrong: the reconciles had to be taken back one by one, newest first, from rows of
the newest. Offered a line saying the way out (A) or a Delete… that does it (B),
the owner chose B: "Go with the Delete… that takes back the reconciles."

- A reconciled row has a coral **Delete…** on its bar, in its right-click menu
  and in its editor, wherever Change the amount… could take back its reconciles
  (not an opening balance, nor a row another account's statement locks, nor a
  transfer reconciled in both).
- It opens a warning in plain English (owner's correction: "I know you know
  basic English"; reconcile is a verb, the thing is a reconciliation): "UB Cab
  is part of the statement you reconciled on 09.10. Deleting it undoes the
  reconciliations of 09.10, 10.10, 11.10, since each later one builds on it,
  and you'll need to reconcile those 3 statements again." Its button says the
  whole act: **Delete and undo 3 reconciliations**; Cancel or Esc leaves it.
- The reconciliations are undone and the row deleted in one write and one undo:
  "UB Cab deleted · 1 reconciliation undone". Undo brings the row back, chosen,
  and locks every statement again. The bar's button is **Undo this
  reconciliation**.
- Bulk actions still leave reconciled rows out and say so: taking back
  statements is a choice made one row at a time, with its warning.
- Rejected: A, a line on the bar saying to undo the reconciles first (it
  explains the way out without taking it).


## Money out | Money in, in words, on the computer and the phone (owner, 2026-12-15, #781)

Someone in the household couldn't find how to record a refund. On the computer the
only way was a `+` typed before the amount, with no hint (rule 7); on the phone, the
small grey **+/−** button beside the amount, while the keypad's own + and − only do
sums. Offered three ways, the owner took the recommended one, which reverses the
2026-10-08 choice of the +/− button:

- **A two-part switch, Money out | Money in** (Гарсан | Орсон; not the bank
  app's Зарлага | Орлого, because Орлого is the Income category's name, first in
  the list while an entry is money in, so a refund would be filed as income: from
  the budget-app review). Money out is chosen to begin with, and each new entry starts there again.
  Money in is green while chosen, as the amount is.
- **Phone:** where the +/− button was, to the left of the amount, as two stacked
  buttons, Money out over Money in; the amount scales down to the rest of the
  line. Not a row of its own as sketched: above the amount, the toast after Save
  covers it for six seconds, just when a return is often recorded; below it, the
  rows above the pad scrolled on her Galaxy and an iPhone SE (32 points), which
  the memo's decision ruled out (#386). Nothing is there on a transfer, which is
  neither. The phone's Edit page for a waiting row has it, side by side, under
  Amount.
- **Computer:** under the Amount box, level with the memo line, while the row is in
  use. It puts the `+` in or takes it out, and the cursor stays where it was; `+`
  typed still works. Not on a transfer (its line under the row has Swap) or an
  amount that is locked. Money out with Income chosen empties Category, as on the
  phone. A split with Amount empty: the switch and the card's "Change to money
  in" are one choice, each showing the other (the review found Add could follow
  the one not shown). It sits under Amount rather than at the start of the row as sketched: the
  row's columns line up with the register's, and horizontal space is the one kept.
- Rejected: a labelled ↩ Refund button beside the amount (pay would still be found
  only through Income); keeping the +/− button with words on it ("− Money out" /
  "+ Money in") and making the keypad's + start money in.


## The forecast's worst case, behind the Day-to-day chip (owner, 2026-12-15, #760)

"What if we spent all of our grocery money at once? I want the forecast to show worst
case scenario." The forecast took the budget's day-to-day spending out a day at a time
(#179, "you'd pro-rate it"), and only at the even pace, so its lowest point assumed the
money went slowly, and halfway through an unspent month it expected half the money to
go. Funds, Goals and the Safety net it left in the account until a row spent them. Asked
whether to replace the line, add one, or switch, the owner chose a switch, "but how we
present that switch matters", and a separate switch for the money built up for later.
The design committee drew three; the owner took A, then "I'll follow your
recommendations" on the words, the band's name and how the Funds count:

- **The Day-to-day chip in the key is the switch.** A click opens two checkboxes
  under it (a tune mark on the chip says it opens something); each tick redraws the
  chart behind them at once; Esc or a click away closes. The rest of the key line
  still opens the bill list.
- **Spend what's left today.** Everything left in each day-to-day category goes
  out today, and each later month's (or pay period's) whole amount on its first
  day, drawn as a drop, not a slope; not capped at the days' share. Under the box,
  the categories by name and what goes today.
- **Spend the Funds today too.** What's in each Fund and Goal paid from the account
  now goes out today (not the Safety net; see the reviews below). Only what's there now: a later month's
  set-aside stays in the account, so a year's range doesn't spend the same Fund
  twelve times. Offered only while one has money in it (or to untick). Its own
  chip, **Funds −₮…, all at once**, and its own line in the bill list.
- **"Worst case" is not on the screen.** A first-time reader took it for a disaster
  (losing a job, a hospital bill), not spending the grocery money early: each box
  says what happens instead. While the first is on, the chip reads **Day-to-day
  −₮…, all at once**, so a switch left on can't hide.
- **Both start off**, one choice for every account, kept in the ledger like the
  range and shared with the phone, where the open Forecast's day-to-day line opens
  the same boxes on a sheet. A view: no undo, no toast.
- **A shortfall only the switches make says so**: in coral above the card, "Short
  ₮… on … if you spend it all today."; the sidebar's Runs out adds "if spent now"
  (see the reviews below); the phone's headline the same.
- **The band is named on the chart, Day-to-day,** in its own ink: inside it where it
  fits, never across a drop, else just over or under it. A first-time reader could
  not tell what it was. Pointing at it lights it and the chip, and a card lists what
  it holds, each category (and wallet or card it fills) with its amount.
- **From the reviews:** a new period's money all at once goes after its
  payday's pay, and none on the payday a forecast stops at (on a paycheck budget
  every payday read as short); a late row is counted once, today; a Fund paid from
  the wallet or a card reaches the bank, as day-to-day spending does; the Safety
  net stays out of the Funds box (it is what covers a shortfall); a shortfall that
  comes anyway is said plainly, and the switches' one only when they alone make
  it, or make it sooner; the sidebar's and the phone's line says **Runs out on …
  if spent now** for theirs; with only the Funds ticked the card says **if the
  Funds are spent today**; the chip shows only on an account that pays day-to-day
  spending, never "Day-to-day −₮0".
- Rejected: B, a Worst case button beside the range (one more target on a card
  already cut down); C, both switches always under the chart (two targets every
  visit, a row of height off the register); naming the dashed line instead of the
  band; dropping the dashed line.

## Next paycheck and Two paychecks, in place of To income (owner, 2026-12-15)

"Why am I seeing January 1, when my next pay period is tomorrow." The range button
said **To income**, but since 2026-09-30 that range had run past the next paycheck to
the one after it, and left that second paycheck off the chart. The owner: "now we have
other views that we can use. We can even put in another button for next two paychecks
or something, but the buttons we have should tell the truth." Option A of two:

- **Next paycheck** (Дараагийн цалин) runs to the next payday and draws its pay
  arriving. The day before payday, that is one day: true, and the reason a
  forecast starts on Two paychecks.
- **Two paychecks** (Хоёр цалин) is the old range, the one a ledger already on To
  income keeps, and it now draws the second paycheck arriving too, after that day's
  bills, so the low before it still shows. All at once, the new month's day-to-day
  money then goes out after it.
- Not "Two pays" (the owner: it "sounds like it's written by a non-native English
  speaker"). Rejected: B, one button running only to the next payday.
- The end figure sits left of a last day's move, on the side away from the line
  before it: the step up on the last payday ran through it.

## Income's green is more vivid (owner, 2026-12-13, #759)

"The income needs to be a more noticeable green." At night the green was a pale mint,
and on the forecast's small marks it read as the gray of money out.

- The app's one green for money in is more vivid everywhere it is used, on the computer
  and the phone, in every color scheme: `#45E6A0` at night, `#007F56` by day. At night
  it is as light as the mint was, so it stays as far from coral as before for someone
  who can't tell red from green; by day a little less far, where the plus and the minus
  still do the work. The filled buttons keep their deeper green.
- On the forecast, the mark for money in is wider and taller than a bill's (4 by 11
  against 2.8 by 8), and the key's Money in carries the same mark.
- Seven of the phone's buttons (Save, Add account, Add regular income and the like)
  were white words on this green, hard to read at night and worse once it was more
  vivid. They are the main buttons' colors now, as on the computer (#632).

## The phone's Budget rows say what's ready, and money moves from a sheet (owner, 2026-12-15, #774)

The computer's rows (#764) on the phone. Two sketches at phone size: the owner
picked **A** ("Go with the bars on each row and the move sheet").

- **A payment's row** has the computer's bar and words, "₮500,000 of ₮1,500,000
  ready" or "All ₮60,000 ready" with a tick, on a line of their own under the name
  and Left, so the words don't wrap beside the amount; "October's part is in" under
  them. The figures are worked out by the same code as the computer's
  (`domain/row_ready.dart`), so the two never disagree.
- **A row that needs money asks on the row**: "Assign ₮90,000" while Not assigned
  covers it, one tap (a plan's part sets Assigned; overspending is covered from Not
  assigned, as the computer's Assign does), or "Move ₮8,000 here…" when it can't,
  which opens the sheet. A category under its plan with money already in says "₮8,000
  under plan" in gray.
- **Move money is a sheet over Budget**, from the row's ask or from Move money in an
  opened row: Into or Out of the category, the amount filled in with what the row
  needs, then a line for each place the money can come from or go to, each saying
  what it will have after ("then ₮32,000 left", "then ₮492,000 of ₮1,500,000 ready").
  One tap on a line moves the money, with Undo. It replaces the page with Swap and a
  Move button. No new words: the sheet uses the computer's.
- **From the two reviews:** a payment past its date with nothing paid says "Due
  11.20 · not paid yet" with that payment's date, as the computer's row does; Assign
  says "more" once some is in; the sheet's heading says what a tap does, "Tap where
  the ₮8,000 comes from" ("a tap", not the computer's "a click"); Not assigned below
  zero is "assigned too much" in the sheet, never overspent; Not assigned is offered
  to cover an overspent row even at nothing, since covering costs it nothing; a
  quick double tap on Assign can't cover a row twice.
- Rejected: **B**, the list as it was with the ring showing how much is ready, and
  the bar, words and asks only in a row tapped open.

## The kinds are Costs that come up and Savings goal, and the phone has the sections (owner, 2026-12-15, #426)

The owner, shown the computer's four sections for the phone: "phone should be the same,
but I don't like the four names you've chosen. Let's workshop them." The names were
Day-to-day, Fund, Recurring payment, Goal.

- **The names now: Day-to-day, Costs that come up, Recurring payment(s), Savings
  goal(s).** On the second, the owner: "For medical and vehicle maintenance, it's just a
  guess. It's unexpected, but likely expenses." Three of the committee's four came to
  "comes up" on their own. The first-time reader had read "Fund" as an investment or a
  charity, and "Goal" as football or a life's ambition; Day-to-day and Recurring
  payments they understood best, so those two stay.
- **The same words everywhere**: the type cards, the computer's Budget, the phone's, the
  Savings page's heading. Only the phone's small stop on Savings says "Goals": the two
  words don't fit its 65 points.
- **The forecast's second worst-case box** covers two kinds (costs that come up and
  savings goals), so it names neither: "Count the money put aside as spent today", and
  on the chart's key "Money put aside −₮300,000, all at once". The categories it takes
  are still named under the box.
- **The phone's Budget page has the computer's sections**, replacing "The phone stays as
  it is" (#469): Day-to-day with the person's own groups in it, Costs that come up,
  Recurring payments with its how-often groups and what's still to set aside, Savings
  goals by date, then Saved. Section names are larger and in full ink, a group's name
  inside one smaller and gray. + New category ends Day-to-day. The entry screen's
  Category list gives dated savings goals their own heading, no longer under Recurring
  payments.
- Rejected: **Planned purchases** for the fourth ("doesn't really describe christmas");
  "Save for when it's needed"; a set of verb phrases (Spend as you go, Save for what
  comes up, Pay on a set date, Save up for a set date): as headings they read as orders,
  they don't fit the forecast's chip, and "a date" was read as going out with someone;
  Everyday spending, Unexpected costs (sounds like the safety net), Regular payments.
- The Mongolian («Гарч болзошгүй зардал», «Хуримтлалын зорилго») is for Tanan (#90).

## A repeating goal after its date: what's left from this one, what's saved for the next (owner, 2026-12-16, #425)

How it counts was decided with the owner on 2026-11-11 (#425: Christmas, ₮7,000,000 by
11.01 every year). How it shows: two sketches, the owner picked **A** ("a").

- **A line under the row** while money is left from the date gone by: "₮500,000 left to
  spend on Christmas this year", with the button **I'm done spending on Christmas this
  year** beside it. The bar says what's saved for the next one: "₮0 of ₮7,000,000
  ready for Christmas next year", or, where the row has no room, "… ready for next
  year" (the name is beside it). The line goes once that money is spent or moved, or
  the next date comes. This is the one row that takes a second line; "every row is one
  height" (#471, #483) holds for every other.
- **The button opens a message**: "Move what's left from Christmas this year to
  Christmas next year?", what Christmas next year will then have, and "Christmas next
  year will need ₮541,667 a month instead of ₮583,334." Buttons: Cancel, **Move ₮500,000
  to Christmas next year** (Enter). A toast with Undo; ⌘Z and ⌘Y. No money moves between
  categories: the leftover counts toward the next date.
- **Spending past this one's money** in the month it runs out comes out of the next
  one's: "Christmas this year ran ₮800,000 over, so ₮800,000 came out of Christmas next
  year." and, that month only, "₮650,000 a month · was ₮583,400", in ordinary ink.
  Spending in later months is buying early for the next one, which isn't falling
  behind (owner, 2026-11-13).
- **Names of the two**: "this year" and "next year" while the date gone by is in this
  calendar year; from New Year the years ("Christmas 2026", "Christmas 2027"); a goal
  that repeats on another schedule names its dates ("Trip for 06.30").
- Moved out with Move money, the leftover goes first. Savings' goal card and the phone's
  Budget card say the same lines; the phone's button opens the message as a sheet.
- Rejected: **B**, everything on the one row, Left over "to spend this year", and the
  button in the row's ··· menu: no row taller, but the button out of sight.
- Words through the UX writer; the Mongolian is for Tanan (#90).

## A program on this computer changes the budget through a file the app takes in (owner, 2026-12-18, #801)

The owner asked for Claude, on the same Mac, to be able to make changes they described
("I need you to be able to modify this via api if I give you the encryption key"), after
typing in a new recurring payment and a skipped bill by hand from a table.

**Picked:** a program writes a small file, encrypted with the ledger's key as the phone's
is, into the `Programs` folder beside the ledger. The open app takes it in through the
code its own buttons run (New category's Add, a category's Edit, Just for, a bill's Skip
switch, Assigned) and shows **Changes from Claude are in.**, with the program's own
sentence under it and one Undo for all of it. If one change can't be made, the ones before
it are taken back, and the answer file says which change failed and why. The app stays the
only thing that writes the ledger, so the change log, the copying to the phone and the
other computer, and Undo and Redo all work as for a click. The form of a request, and the
tool that writes one, are in [programs.md](../programs.md).

**Picked:** every copy has it, **off** until **Settings → Programs on this computer → Take
in changes from programs on this computer** is ticked, each computer for itself. The card
shows only where the ledger is encrypted. PRIVACY.md and the website's copy say so before
it ships.

**Rejected:** a command-line tool writing the ledger itself (the open app would have no
Undo for it, might not show it until reloaded, and the copying to other devices would need
its own care), and a server on localhost (it needs the network entitlement, which release
builds don't declare). Also rejected: the change only in the owner's own build.

My calls along the way: the program's file is answered (done, or which change and why,
never an amount or a name) so a program knows the outcome; ids may be written as strings
of digits, since they're 64-bit and some programs' JSON rounds them; a request comes in
only while nothing else is under way (no restore, reconcile or setup, no message showing),
as the phone's entries do.

## Zoom in on the forecast by dragging across it (owner, 2026-12-18, #805)

The owner asked: "i want to be able to highlight and zoom in on the forecast by clicking
and dragging on a section".

**Built:** pressing on the Ledger's forecast chart and dragging sideways washes the days
picked in blue, with the first and last of them under the wash where the chart's own
dates go. Letting go shows only those days, framed on their own high and low: the
**Lowest** figure, the shortfall's coral and the end figure are the ones in view, the
line starts with its own figure (it isn't today's Working balance), and the band of
day-to-day spending keeps the width it had on the first day shown, so it reads as the
same chart, closer. The chips above it (Money out, Money in, Day-to-day) and the list
they open count the same days the line draws. Beside them, at the right, the days shown
("09.21–10.02") and **Zoom out**, which goes back to the whole forecast; Esc does too,
after it has put away a bill's card (one thing at a time). Picking another range, or
another account, drops the zoom. The ⓘ says "Drag across the chart to look closer at
those days."

My calls, several from the two reviews: a drag narrower than 8 points is a click that
wobbled and still opens the bill under it; a pick inside a single day does nothing (a day
can't be drawn as a stretch); a zoom can be zoomed again, and Zoom out goes all the way
back; Zoom out and the dates sit on the chips' row, not over the plot, where the line's
high end runs; the range button stays lit while zoomed, since the zoom is inside that
range.

**The phone too** (owner, 2026-12-19: "add zoom to the phone's forecast too", #807): with
Forecast open on an account's card, a sideways drag across the chart picks days (washed
in blue, the dates under the chart turning blue to say which); letting go shows only
those days, and the dates, the day-to-day line and the bills under the chart follow. The
line at the top of the card stays the whole forecast's. **Zoom out** sits between the two
dates under the chart; the phone has no Esc, so it, another range or another account goes
back. The page scrolls up and down, so a sideways drag doesn't fight it.

## The money you have now, and what comes in after it (owner, 2026-12-19, #803)

The owner, 2026-12-18: "we need to put something on the forecast that clearly shows when
we're going into the future and when we're spending money that we have right now." The
one line hid it: a line that ends a year out a little above zero can still mean every
tugrik in the account today is gone within weeks, with the rest carried by pay.

**Picked: sketch C, the fill under the line in two colors** (canvas
https://claude.ai/artifact/7U13792nqfTHxm6xQwrg8e). Under the Ledger's forecast line,
gray is what's left of the money in the account today and blue, above it, is money that
comes in after today. The gray thins as money goes out; on the day the money the account
has today is all spent, a gold dot sits on the line, led by "Today's money spent" and its
date. Each part is named inside itself where it has room (**Money you have today**,
**Money in after today**), and pointing at a day where the balance holds both adds two
lines under it: "₮… of what you have today" and "₮… of what comes in after today".
**Rejected:** A, a gold line on the run-out day with the days after it washed blue (says
when, not how much pay carries); B, a second line for the account with no more pay (shows
the most, but over a year it falls so far below zero that the real line is squashed
flat).

How it counts (my calls, said to the owner with the sketches, and from the two reviews):
money going out (bills, the budget's day-to-day spending, money moved to another account)
comes from the money the account has today; nothing coming in adds to it, not pay, a
refund or money moved in from another account, except that what goes out on a day with
money in comes from that day's money in first, so a move to savings on payday doesn't
spend today's money. The worst-case boxes under Day-to-day move the day earlier as they
move the line. A card or loan has none of this (its line is what's owed, and keeps its
blue wash), and an account with nothing in it today is all blue above zero. The gray's
top is on the chart's own scale like every figure on it, so where ₮0 is below the frame
the gray leaves the bottom before the day, which the dot says. No dot where that day is
already at ₮0 or under (the shortfall's coral says it) or on a wallet (its day to take
cash out says it). A zoomed chart carries what was left on its first day. The words are
tied to today, not to the day pointed at: the sketch's "Pay still to come" became "Money
in after today" (not all income is pay, the owner's correction on "Pay" and "Employer"),
and a line that would only repeat the balance isn't shown. The dot is gold as the owner
picked it, the one gold on the Ledger's chart.

Money moved in from one of the person's own accounts (a transfer from savings) is money
that comes in after today, blue, like pay (owner, 2026-12-19, #810: "blue"). **Rejected:**
counting it as money the account has today, gray, though it sits in the other account
already.

The phone's forecast has it too (owner, 2026-12-19, #811: "yes, add it to the phone's
chart too", 0.194.0): the same gray and blue under its line and the gold dot, counted
by the same code. The phone's chart has no room for the names inside it and no pointer
to point with, so a key under its dates names the parts it shows: a gray square,
**Money you have today**; a blue square, **Money in after today**, once some has come
in; a gold dot, **Today's money spent 11.03**, where the chart has the dot. No key on
a card, or an account with nothing in it today. Left out: the two lines the computer
shows when a day is pointed at.

## Warn under an amount: the line turns amber (owner, 2026-12-19, #407)

**Removed, 2026-12-26**: "Warn under is removed", at the end.

The owner, 2026-11-09: "Maybe have an amber warning when we hit a certain amount." The
forecast only spoke at ₮0, and a balance that ends a month at ₮11,000 is not fine.

**Picked: sketch A, the line turns amber** (canvas
https://claude.ai/artifact/BLEFvXG6y7Fb2gcMu5kKc3), "on phone and computer". Each bank
account can have an amount, **Warn under ₮500,000**, set from a chip at the right end of
the forecast's chips row (on the phone, a row in the opened forecast): a box asks "Warn
me before TDB Checking goes under:", with the amount, **Turn off the warning** while one
is set, Cancel and Save; a toast with Undo. Below the amount the line is amber, below ₮0
coral, with the amount as a dashed amber line and its figure at the left; the lowest
figure is amber under it. The sidebar (the phone's Accounts page) says "Under ₮500,000
on 09.25" in amber within 60 days, unless "Runs out" is said there; past the chart's
view an amber line above it says "After 10.16: under ₮500,000 on 11.03" and a click looks
that far. An account already under it shows its balance amber instead of a date.
**Rejected:** B, a faint amber zone from ₮0 up to the amount with the line left blue
(quieter, but the line itself doesn't warn); C, a gray dashed line and a plain mark
(keeps gold for the dot alone, but isn't the amber warning asked for).

My calls: one amount per account (a tugrik and a dollar account need different ones),
kept in the ledger's preferences (`forecast.floor.<account>`) so the phone and every
computer warn alike; none on a card or loan (its line is what's owed) or a cash wallet
(filled from the bank); set nothing and the app is as it was. The amber is the same
gold as the "Today's money spent" dot: the owner's own green, amber, red scale for the
Budget bars, chosen with the two golds on one chart drawn in front of them.

## Five answers on counting and importing (owner, 2026-12-19)

Asked one by one from the board's open questions; each is now an issue to build.

- **A safety net changed into dollars is still the safety net** (#726, A). Dollars that
  came from the Safety net by an exchange count in it at the tugrik they were exchanged
  for: ₮3,000,000 exchanged for $860 still counts ₮3,000,000, the Savings step stays done
  and Budget isn't short. **Rejected:** B, counting the dollars at today's rate typed in
  by hand (the figure moves whenever the rate is updated); C, counting ₮0 with a warning
  on the exchange row.
- **A loan or installment plan started after the budget began counts each repayment**
  (#496, B; the owner: "Why would I do A? that doesn't make any sense."). A ₮30,000,000
  car on a loan is an account owing ₮30,000,000, and each ₮900,000 payment counts in its
  payment category when paid; Storepay and LendMN the same. **Rejected:** counting the
  purchase when made, as for a credit card, which left the month short for years.
- **A PDF statement:** BetterBudget is not offered when a PDF is shared; the phone's
  import page says once, under its button, that it takes Excel, CSV or OFX from the bank
  and a PDF statement won't work (#599, B). **Rejected:** A, being offered for every PDF
  only to say no; C, saying nothing.
- **"Which account is this file for?" ends with Add an account for this file**, which
  opens Add account with the file kept, and the page shows even with one account (#600,
  A). **Rejected:** B, the line but the page still skipped with one account; C, nothing.
- **An import warns when a file's account number isn't the account's last one** (#601,
  A): the last four digits a bank file's header carries are kept per account, in the
  ledger, and the import page says "This file is for account …4821. TDB Checking's last
  file was for …1193." with Import still there (warn, don't block). **Rejected:** B,
  keeping nothing.

## A savings goal in the forecast: all of it on the Ready by date (owner, 2026-12-19, #418)

A Savings goal is spent by the household itself, in several purchases (Tsagaan Sar, a
trip). It had been scheduled like a recurring payment: one row for the whole amount on
the date, waiting for Confirm, which nobody would ever press, and after the date the
forecast expected nothing.

**Picked: sketch A, "all of it on the Ready by date"** (canvas
https://claude.ai/artifact/M1zAsypG9Rkt1zbK7hhfyG). Nothing new to fill in. No row is
scheduled for a goal; the forecast of its Paid from account expects the amount on the
Ready by date, drawn as a dashed step with a hollow ring (no row is behind it), named
on the chart where the step is tall enough, with its own chip in the key, **Savings
goals −₮2,000,000**. The list of what's coming says "Tsagaan Sar · savings goal, to
spend from 01.28" ("still to spend" once the date has gone by), with no Confirm and no
click. In the goal's Edit, beside Ready by: "The day you start spending on Tsagaan
Sar."; beside Paid from: "TDB Checking’s forecast takes ₮2,000,000 out on 01.28, less
each purchase you enter in Tsagaan Sar." (one sentence that stands alone and stays true
after a purchase, the budget review; on a card, "adds ₮2,000,000 to what is owed"). The
phone's forecast counts
the same, with a "Savings goals" line and the note under the goal's name. Costs that
come up are as they were. **Rejected:** B, a day at a time from Ready by until a
second date, Spent by (truer for a long trip, but one more date to fill in, and a
forecast that shows the money leaving later than it may).

My calls, the counting question having gone unanswered: before the date the forecast
expects the amount to have ready less what was already bought for it, not what has been
put aside so far (a skipped month must not brighten the line); a date gone by in the
budget period today is in counts the same figure today, as a late bill does; after
that period it is what the Budget row says is left to spend (for a goal that happens
once, what its category still holds), today, until it is spent or "I'm done spending"
moves it; a repeating goal's later dates come whole. A purchase typed with a later date
comes on its own date and is taken off. With "Count the money put aside as spent
today" on, what the goal holds goes today and only the rest on the date. A payment an
earlier version scheduled for a goal is removed the next time the app opens the
ledger, and is not counted meanwhile.

After the two reviews (0.193.1): the goal's own dates decide whether a date has come,
not the Budget row, which counts a date in the period of the payday before it (with
pay on the 25th, a goal dated the 10th had left the forecast on the 1st); a purchase
past what was put aside makes the amount smaller too; a goal paid from the wallet or
a card nothing scheduled pays reaches the forecast of the account pay goes into, as a
wallet's other spending does; a card's key names the goal beside its sentence, and the
dashed step is drawn on a card, where what's owed goes up.

**After the date's period: the whole amount less what was bought (owner, 2026-12-19,
#819, "Go with your recommendation").** Asked with an example: Tsagaan Sar,
₮2,000,000, Ready by 01.28, ₮500,000 put aside and ₮300,000 of gifts bought. The
forecast had taken ₮1,700,000 out through January and only ₮200,000 from 02.01, what
the Budget row says is left, so the line's lowest point rose by ₮1,500,000 overnight
with nothing done. Picked: keep expecting ₮2,000,000 less what was bought until it is
all bought or the person says they are done; the forecast never brightens on its own.
**Rejected:** expecting only what the Budget row says is left, from the Ready by date
itself; leaving it as it was. The trade the owner took with it: behind on the goal,
the forecast shows money leaving that was never put aside.

How it is built (0.194.0). A repeating goal's date gone by stays in the forecast,
counted today, until its purchases reach the amount or "I'm done spending on Tsagaan
Sar this year" is pressed; while it is counted, purchases count for it first and the
date after stays whole. So that it can always be ended, the Budget row's line and
button stay once nothing of that date is left in the category: "TDB Checking’s
forecast still expects you to spend ₮1,500,000 more on Tsagaan Sar this year." with
the same button, on the computer and the phone. Pressed there, nothing moves, so no
window opens: the toast says "TDB Checking’s forecast stopped expecting you to spend
₮1,500,000 more on Tsagaan Sar this year", with Undo. Where spending also ran over,
the sentence follows the one about running over. With money still left from the date,
the row is as it was ("₮200,000 left to spend on Tsagaan Sar this year" and the
button, whose window moves what is left). A goal that happens once is counted the
same way, from what was bought since its plan began, and ends with "It's done" on the
Savings page. My calls: a repeating goal whose repeats have ended (Ends) still counts
only what its category holds, since its row has no button; a date no budget period
ever saved for is not expected; the words are the UX writer's ("more", so the figure
is not read as the year's whole; "stopped expecting", which reads right after
"Undone ·").

## Money put aside for later, said under the forecast (owner, 2026-12-21, #417)

The forecast's line counts money built up for later (the Safety net, car repairs) as
there, which is true of the account and wrong about what can be spent. The owner took
#417's first way, a sentence, over a floor drawn on the chart. The words are mine: "₮… of
this is built up for later", as the issue had it, left a first-time reader asking "of
what?".

- Under the chart, on the computer and the phone: "₮1,000,000 of the money in this
  forecast is put aside for later: Car repairs."
- It counts what the Safety net, Costs that come up, Savings goals and dated costs being
  saved for hold today, less what the line takes out of them by the last day drawn, a
  zoomed stretch's own last day included. What is still to be put aside isn't in it.
- The account is each category's Paid from. Money for what a card or a wallet pays is
  said on the bank account that fills them, past what the wallet has in it.
- More than the account holds is said as that, with where to change it. A new Safety net
  has no Paid from: with one bank account its money is counted there; with several, the
  account pay goes into says the amount and asks for Paid from.
- None on a card.

## The header's balances are a sum on paper (owner, 2026-12-22)

The owner, on the Ledger's account header: "I want it to show like regular math gets us
to working balance… I want it show like a regular math problem", with Account Balance,
plus or minus Uncleared Transactions, a line, and Working balance under it. And:
"uncleared balance won't always be negative."

Two mockups (<https://claude.ai/artifact/8t59biup5iJ4cEy1jB3Aj2>): **A**, all three
amounts one size, every digit under the one above; **B**, the same sum with the answer
much larger, its digits out of line. The owner chose **A**. This undoes "Working is first
and largest" of 2026-11-10 (#421) on the computer, and its "the rule under the sum is
gone".

- **The words are the owner's**: Account Balance, Uncleared Transactions, Working
  Balance. A credit card's or loan's total is still **Owed**. The register's tabs and
  marks keep Cleared and Uncleared.
- **The sign stands by itself** in front of the uncleared amount: − when more is waiting
  to go out, + when more is waiting to come in, none at zero, where the line stays so
  the sum keeps its shape.
- **Too wide for the column, all three get smaller together**, never one alone. The bold
  total's characters are given the plain ones' widths, so it stays in the columns.
- Working Balance is still coral below zero and amber under the amount to be warned
  under. A click on either line still shows those rows in the register.
- **A cash account has no sum**, so its balance stays the one large number.
- The phone's account page is as it was.
- The Mongolian (Дансны үлдэгдэл, Хүлээгдэж буй гүйлгээ, Үлдэгдэл) is a draft
  until Tanan checks it (#90).

**The answer stands on blue (owner, the same day: "Make this look less plain").** Three
mockups on the same canvas: **1**, Working Balance on a solid blue block right under the
line, the check mark green and the clock blue, each on a small square of its color;
**2**, a block per line with round − and = where they meet, the answer on green; **3**, a
cream receipt with a torn edge. The owner chose **1**. The block is the sidebar's blue,
lit, in every color scheme and dark in light mode too, so a balance below zero or under
the amount to be warned under takes the colors made for dark.

**In a box (owner, trying it in the app: "now it's just kind of floating there. I need
some boundaries").** The whole left side is one outlined box, as tall as the card's
inside: the two amounts, the blue answer from edge to edge, and "Last reconciled on"
with Reconcile at its right end along the bottom.

**The sum fills the box (owner, on their own account, where the forecast makes the card
taller: "too much empty space, and those two little buttons are in the middle of
nowhere").** Three mockups at that height: **1**, Reconcile right under Account Balance;
**2**, Reconcile in a strip across the top; **3**, larger amounts, the sum taking all the
height, and Reconcile in a slim strip right under the blue. The owner chose **3**. The
amounts were 24 px (26 in the pane below) and the box about 35 px wider, taken from the chart.

**No box: the sum is a pane of the card (owner, 2026-12-22: "We're getting somewhere.,
but it just looks bad").** The design committee's reading: the blue block cut the box in
two and looked like a button, stretched rows looked like a table, and there were boxes in
boxes. Two mockups: **1**, the whole sum on a blue card of its own; **2**, no box, the
sum on the card's left part with one rule before the forecast, only the line and Working
Balance blue. The owner chose **2**, "but we need an icon next to working balance because
the other two have icons". This replaces the block, the box and the squares above.

- **The line is under the sign and figures only**, as on paper.
- **Working Balance is the blue of the forecast's line**, which starts at that figure.
  Still coral below zero and amber under the amount to be warned under.
- **Its icon is a wallet**; what's owed on a card or loan has a bill.
- **Extra height goes to the sum only until its rows would read as a table**; past that,
  evenly above and below.
- **Pointed at is a fill, chosen is a bar at the line's edge.** They shared one fill, so
  two lines were lit at once.
- Working Balance in Mongolian is Үлдэгдэл, the glossary's word; the first draft said
  "available balance".

**Account Balance shows every row in its amount (owner, 2026-12-22, #836: "yes, show
reconciled rows too and rename the tab").** A click on it lists the cleared rows and the
reconciled ones; it used to leave the reconciled ones out, so right after a reconcile the
list was empty. Pointing at it lights both. Its tab was **Cleared** and is **In Account
Balance**. That tab, and **Reconciled** from "Last reconciled on", are on a line of their
own under the buttons: beside the other tabs, the longer name drew all of them too small
to read.

**The words around it (owner, 2026-12-25 and 26, #837).** The first two and the lock were
picked from the page drawn before and after ("this looks good"); the rest were built
without asking, then listed for the owner and approved ("approved. build it."). Ask first.

- **A late scheduled row says "not in your balance yet"**, not "not in Working yet": the
  header's word is now Working Balance, and a card's page has none. It is true of every
  balance on the page. Rejected: "not in Working Balance yet".
- **A card or loan paid past what was owed says "Bank owes you ₮50,000"** in the sum and
  the sidebar, not "Owed −₮50,000". The phone says the same on the account's page and in
  its Accounts list, which said "in credit". Rejected: "Overpaid", since a refund can
  leave the bank owing with nothing overpaid; "Owed to you", which would also fit a
  lender that isn't a bank (cards and loans are one type).
- **No minus stands above "Bank owes you"** once the account balance itself is past what
  was owed: the lines are then the bank's debt to you. While the payment that overpays is
  uncleared, they stay ₮640,200 − ₮690,200. Cleared and Uncleared on the phone's account
  page follow the same rule (owner, 2026-12-26: "Yes, do it.").
- **"Never reconciled" has no lock and isn't clickable**: nothing is locked and there are
  no rows to list.
- **A click on a row's mark lets go of the highlight** that pointing at it lit; it used to
  stay after the mouse had gone.
- Reconcile's note says "Working Balance will be ₮390,000."

## Only budget what you have, and keep what's to come apart (owner, 2026-12-22, #830)

After using the budget for a while, the owner: it is "lulling me into a false sense of
security and making me think I have more money than I do", by "not telling me the
difference between what money I have and what money I will have". It lets someone paid
every two weeks budget a full month of groceries that the money there can't cover. The
rule: "we should go back to the rule of only budget what you have, but then add the rule
of like it's okay to show a forecast as long as you delineate between the two."

**Built for the Budget page in 0.200.0** ("The top of Budget: the pay period, one number, one button", below); the forecast is still #830. It reverses "Income still to come counts from the period's first day" and
"not the bank" (2026-11-14, "The budget counts income against outflow, not the bank").
How Budget will show it wasn't discussed: the owner is on the Ledger page's forecast
first. The open question there is theirs: a set amount on a date is easy to draw, money
spent over time isn't, "unless you assume that they're going to spend it evenly over
time, but people don't always do that".

*Rejected* for the Ledger's top right ("I don't like any of those options"; no reason
given yet), both cut in two at the next payday:

- **A line for payments with a date, a block for day-to-day money**: the block stands on
  today, the line starts under it as if that money were already spent, and what comes
  after payday is dashed.
- **No line**: a bar of day-to-day money that empties, and a list of the dated payments
  with what's in the bank after each.

Two drawings of the Budget page and the account from earlier the same day (a payday line
down both pages; only today's money, with the rest a page away) were set aside with the
Budget page. The owner didn't judge them.

## Three cards: As needed, Recurring payment, Savings goal (owner, 2026-12-24)

The owner looked at the four type cards' pictures again ("I think we can do better than
this"), and then at two of the cards: "What's the difference between these two? Do we
really need two seperate category types? Can't they both serve the same purpose?"
Day-to-day and Costs that come up are counted the same way in the budget: an amount each
period, and what's left stays. The one real difference is the forecast's, which takes
day-to-day money out a bit each day and leaves money built up in the account.

- **One card, As needed**: "For things like groceries, gas and car repairs. Spent as you
  need it." The form asks the difference under the amount, in the words the Safety net's
  Edit already had: **This money is · Spent each month | Built up for something later**.
  It starts on Spent each month: missed, the forecast shows too little money rather than
  too much. The first answer asks what's left at month's end, the second the most it
  holds. Another card and back keeps the answer.
- **One section on Budget**, on the computer and the phone. A category built up says
  **building up** after its name, so what it holds isn't read as this month's to spend.
  It can be in a group, as any As needed category can. Move money's list has the same
  sections and says building up too. An overspent one doesn't say it.
- **A limit typed under Most it holds stays in view** after a change to Spent each
  month, since it still applies.
- **The forecast's chip is Spending**, and so is the band's name. It was first built as
  Spent each month, but the figure adds up the whole range: with Groceries at
  ₮1,200,000 a month it read "Spent each month −₮2,400,000" (the owner chose Spending,
  2026-12-24). The band's name keeps clear of the balances, or it reads as naming the
  figure beside it, and is left out where there is no clear place.
- **Nothing in a ledger changed.** `CategoryType` still has both, worked out from the
  plan as before; only the screens join them (`isAsNeeded`).
- **The pictures are two things the money is spent on**, flat, in ink and the logo's
  green as the Savings pictures are: a grocery bag and a gas pump; a house and a calendar
  with one day marked; a laptop and a present. This replaces the small charts of
  2026-11-13 ("A small chart of its money").
- **Rejected** for the first card: coins going into a shopping bag, a calendar of small
  amounts, a stack going down, stops along a road, a wallet, receipts, payday to payday,
  a shopping cart. A car with a wrench and a first aid kit was drawn for Costs that come
  up and went with it.
- This replaces the names in "The four kinds of category have names" and "The kinds are
  Costs that come up and Savings goal" for these two. The Mongolian words wait for Tanan
  (#90).

## New category: its heading, name, emoji and amount note (owner, 2026-12-24)

The owner, going down the New category form:

- **The heading over the cards is "Choose a budget category type:"** (owner's words), in
  place of "How will this money be spent?", on the computer and the phone.
- **The name has a title, "Category name"** (owner's words), and a box, on the computer and
  the phone: "I don't like how every field has a title except for this one." This replaces
  the name as a large heading with only a hint in it, in Edit too.
- **The name field is 340 points at most.**
  "I don't like that the name field goes across the entire screen. We should have a name
  field with a reasonable limitation." A longer name still fits; it scrolls.
- **The emoji has a row of its own, labelled Category Icon** (owner's words),
  above the name it goes before, with "A small icon to show before the name (optional)."
  (owner's words) beside it until one is picked. "I don't really know what it's for until I click on it. Maybe we should have it on a
  separate row so that we can have a text label on it." This replaces the square before
  the name in Edit and New category (#486), on the computer and the phone.
- **Beside an empty amount: "It's okay if the amount varies. You can update the amount
  later."** (owner's words), for As needed and Recurring payment, on the computer and the
  phone; not for a Savings goal. It replaces "Leave it empty and you choose each month how
  much to assign." Leaving an As needed amount empty still works as before.
- **The amount is labelled "Amount"**, in place of "Set aside each month", "Amount due" and
  "Amount to have ready" ("a better phrase that fits all three category types. Don't be
  clever, be intuitive and efficient"). As needed then became **Amount per month**, next.
- **As needed asks only how much per month.** The owner: "Pay period doesn't really work
  because they might have multiple jobs or sources of income. We may still display in the
  budget by pay period, but let's leave that out. Let's just ask how much per month for
  now. Unless the committee thinks that a mistake." The budget expert, UX writer,
  interaction designer and first-time user all said it isn't one. With nothing left to
  pick, the row under the amount is gone and the label says the month. This replaces, for
  new amounts, the choice of 2026-10-05 (Jeff and Jenny) and starting on the period on
  screen. Seen by paycheck, a monthly amount shows its share by days, as before. Not
  possible any more for a new category: exactly the same amount every paycheck.
- **A category already saved per pay period keeps it.** Its Edit still has the period, as
  **How often you set this money aside**, and saves unchanged unless it's changed there.
- **The account is labelled "Account paid from:"** (owner's words) **and is above Amount** on all three types, on the computer and the phone: "the
  account should be above the amount since the account determines the currency."
- **The account picked sets a new category's currency.** The Currency menu beside the name
  is gone from New category: Account paid from: lists the accounts of every currency, and
  one in another currency empties an amount already typed. From a row, only accounts in
  the row's currency are offered. Edit keeps its Currency menu, so nothing changes a
  category that already exists.
- Edit is the same form, so it has the rest of these.
- **A label for each type replaces "How often"**, on the computer and the phone:
  **How often this payment is due** (Recurring payment) and **How often you need this
  money** (Savings goal). The owner: "the labels should stand alone. 'How often' only
  makes sense if I then go to the drop down." Rejected: "Recurrence" (theirs, withdrawn)
  and one label for all three. The regular income form still says How often.
- **Rollover?**, Yes or No, with an ⓘ that says what it is, is the one question As needed
  asks about a month's leftovers, on the computer and the phone. It replaces "This money
  is · Spent each month | Built up for something later" (that morning's) and "What's left
  at month's end · Stays here | Goes back to not assigned". The owner: "This label doesn't
  standalone. We can maybe just call it 'Rollover?' and put a tooltip explaining what
  rollover is", and of the other, "This seems unnecessary." Offered as a second question
  beside it, "Spent every month?", and turned down. It starts on Yes, as what's left did.
- **The forecast takes an As needed amount out day by day, Yes or No.** With one question it
  can't tell groceries that roll over from money kept for car repairs, so it takes the side
  already chosen: too little money rather than too much. Money kept for something later is a
  Savings goal. A new As needed category isn't asked Most it holds and never says building
  up.
- **A category saved as built up for later stays one**: its Edit shows Rollover? on Yes and
  Most it holds, and saves unchanged. Answered No, it is spent each month like the others.
- **The house on Recurring payment has no chimney.** The owner: "Is this home symbol
  universal or just American?" A plain house with a pointed roof is the home sign on
  phones and maps everywhere; the chimney was the Western part. Weighed against an
  apartment building, nearer to how people live in Ulaanbaatar, which at this size could be
  an office or a bank.
- **Every payday isn't offered** under How often you need this money or How often this
  payment is due, on the computer and the phone (0.199.1). The owner, of a Savings goal's
  menu: "Let's take Payday out of this. That can be confusing." The Recurring payment's
  follows, to keep the two menus the same. A category saved with it keeps it, and its Edit
  still lists it.
- **Ends, On a date, opens the same calendar as Due** (0.199.2; the owner: "The ends field
  should have a date picker like 'due' does"), in the regular income form too; typing still
  works. It opens higher than Due's, so its foot stays off the buttons. The phone already
  picked it from a calendar.
- **On a Mac, a form's text boxes line up with the labels and buttons beside them**
  (0.199.2): Flutter drew them 8 shorter, at the top of their place. The register's own
  row is as it was.
- **No "Set aside each month" on Recurring payment and Savings goal**, on the computer and
  the phone: it "looks like it shouldn't be there". It was a figure among the questions,
  and the line under "The row will read" already says it ("₮2,000,000 due 2027.01.15 ·
  ₮400,000 a month"). "Enter the amount and the date" went with it: Add marks what's
  missing. In a payment's last month the line says all that month has to find, not the
  usual month's part.
- Every date's calendar in the form opens well above its field, so it never covers Cancel
  and Add; opening the account's list closes it.

## No Assign link on a Budget row (owner, 2026-12-24)

The owner, on the New category form's picture: "remove the 'Assign ₮400,000' from this
screen and from the budget screen. It clutters things up."

- **The form's preview** says the plan's line alone: "₮2,000,000 due 2027.01.15 ·
  ₮400,000 a month".
- **No Budget row says "Assign ₮…"**, "Assign ₮… more" or "Assign ₮… for 02.20", on the
  computer or the phone. This takes back that part of #764 and #774. The name's column has
  more room, so a payment's count shows in full more often.
- **What does its job:** **Assign what's planned** at the top fills every row at once;
  Assigned is typed in, and pointed at it says what the plan asks for; a click on Left
  brings in what the row needs. On the phone a row tapped open has Assign
  what's planned.
- **No "Move ₮8,000 here…" either, nor "Move money" at the end of the row pointed at**
  (owner, the same day: "remove the 'move money' function"), on the computer or the phone.
  A click on Left still opens the list that moves money, and on the phone Move money is
  still in a row tapped open. "₮8,000 under plan" in gray stays.

## The top of Budget: the pay period, one number, one button (owner, 2026-12-24)

The owner, of the sum on end and the card beside it: "This is cluttered and confusing, and
there's too much text. We want an intuitive interface." Then, of the sketches: "the
absolute worst think a budget can do is to make them think they have more money than they
do." And of what belongs there: "Showing more information than they need is not helpful."
On the pictures of it: "Build it". Computer only; the phone keeps its card.

- **The top holds the period, one number and one button.** **Left to assign** in green, in
  ordinary ink at ₮0, or **Over-allocated** in coral, whatever made it so. "Not assigned" is
  gone as a name, on the phone too. A currency beside the budget's own has its own number
  and button.
- **Only money that has arrived counts** (this builds "Only budget what you have" above).
  Regular income still to come is no part of the number, on the computer or the phone,
  even once its day has passed, until it is in the ledger. The Income tab still says what's
  to come. This takes back "Income still to come counts from the period's first day"
  (2026-11-14). It is still income, never the bank's balance.
- **Fill categories** gives each category its plan's amount, and stops when the money runs
  out: what's a Must have first (below, #901), and among those alike the payments by their
  date, then As needed, then Savings goals; the Safety net last of all.
  It was **Assign what's planned**, green, beside the number, until the owner saw it: "I
  don't like the 'Assign what's planned' button. Let's think of a better title, and put it
  next to the add category button in a different color." It is blue, left of Add category,
  only while there is money left to assign and a category to give it to; one button for
  every currency. On the phone a category tapped open has **Fill category · ₮400,000**. The
  first amount ever makes earlier spending count, and the button allows for it.
- **Fix over-allocation** takes the same place, in gold, the color of Assigned, while
  it is Over-allocated, and its window has the same name. It was "Take from categories…",
  beside the number, until the owner saw it: "Take what from categories? That's a weird
  thing to say… It has to be a statement that stands on its own. Also, it's still in the
  wrong place." Then "Reduce category amounts", and the owner asked: "What does reduce
  category amounts mean?" The name uses the word already beside the number, and the window
  says what to do: "Choose which categories get less money." The top left holds only the
  number and its label, on one line ("let's not waste vertical space by putting
  'over-allocated' above the number"). Moving money between
  categories wouldn't make the budget less short, so its window only takes: the categories
  with money left, a click on what one has fills in what is still needed, and the line
  under the title says what it still comes to. Payments not made yet are last in the list,
  the soonest at the end. Taking past what one has is said, not
  stopped, and doesn't count toward it. One Undo.
- **What left the top went to where it's fixed.** Overspent is said on the row, in coral.
  How far along the Safety net is is on its own row, "₮700,000 of ₮1,800,000", in today's
  period; assigning to it is on Savings. The Total row has Left, and counts the Safety net,
  so it stands last. Transactions with no category are a count beside **Ledger** in the
  sidebar, and a click lists them. While the budget is short, no Left is green, and its
  total is coral.
- A new budget still gets the start question and the first steps under the number, until
  they're answered.
- **Seen with their own amounts, the first build was sent back** (owner, the same day:
  "This isn't what you showed on the mockup. Things are now disjointed, the 'short' font is
  huge (change 'short' to 'Over-allocated')"). The pictures had ₮350,000; millions with
  hundredths at 44 points ran half as wide again, and the button sat off its line. The
  number is 32 points, in whole tugriks (up while over-allocated, down while some is left,
  so it never reads better than it is). A mockup
  is drawn with amounts as long as real ones, and the built page is put beside it before
  the owner sees it.
- **Money a later period was already given is not left in this one** (2026-12-24, settled
  along the owner's rule, not asked): ₮500,000 of December's given to January leaves
  December ₮500,000 less, below zero too. A month that is over shows only what is still
  there. The phone's sum has a line for it. Figured, never stored.
- **Paying off what a card or loan already owed when the budget began takes it off the
  number** (the same), when no category pays it; paying for what was bought since doesn't,
  since that was counted when it was bought. As for a category that pays a card (#461), the
  first payments pay the old debt. The phone's sum names it "Old card and loan debt paid",
  and Savings keeps back only what is left of the month's payment.

Rejected: A, one number over the old sum; B, a bar, solid for the money here and dashed for
the money to come ("B is confusing"); C, a short sum; D, You have now and Coming in two
boxes; E, only the money now, with Coming beside it. Gone with them: the sum's lines, the
Spent sentence and card (2026-11-26, the Total row says it), and the Savings step's band
(2026-11-17), with the button on it that offered a debt's extra payment.

## Projected Balance: bars beside the balances (owner, 2026-12-25, #405)

"This forecast thing can betray us. I don't think a line graph is a proper way to show it"
(2026-12-25). A page of its own with bars had been built the day before ("I like the bar
graphs. It takes the confusion out of the grocery and gas money, yeah?"); before it
shipped the owner asked whether the Ledger's own room could do it. Of the committee's
five ideas the owner and Jen picked bars on the Ledger, and then: "I don't think we really
need a separate page for forecast anymore. I think that top part does it just fine." It
answers part of #830: what is planned can no longer look like money to spare. The computer
first; the phone's is below.

- **The balances take a third of the card, the bars the rest** (the owner's numbers), in
  smaller type. Reconcile and "Last reconciled on" moved to the end of the account's title.
- **"Projected Balance*"** at the top, "*Based on budgeted spending" a little smaller under
  the bars, with "Runs out on 09.03" at the left: all the owner's words and places.
  Then (2026-12-26, computer and phone): "*Based on budgeted spending. Assumes all “As needed”
  money is spent.", since the bars take all of it out. Rejected: one sentence for both.
- **How far ahead is a dropdown**: 1, 3 or 6 months, 1 year, Custom date… (the
  owner's list). It opens on three months. One choice for every account.
- **Up to three months, a bar is what is left the day before money comes in.** Every date
  money is expected in starts a new one, so within a bar the balance only falls and no dip
  hides behind a later one. Where nothing comes in for longer than a month, bars end with
  the month. **Past three months, a bar is a month at its lowest point**, never its end.
  The last bar is whole, so what falls just past the day picked is in it.
- **A month that is in the view twice says its year, both times** ("Yes, have the years on
  both", the owner, 2026-12-26, #874): "Sep 2026" and "Sep 2027" at the ends of 1 year, on the
  computer and the phone, and in what the mouse and a screen reader are told. The rest are the
  month alone; one beside a year with no room for its name goes without.
- **It errs low, never high** (the owner's rule: "the absolute worst thing a budget can do
  is to make them think they have more money than they do"):
  - everything planned for the stretch is out, whatever day it is spent on; a category takes
    its plan or what was assigned, whichever is more; one with no Paid from counts too;
  - money put aside for later is out from the first bar, and each payday to come puts aside
    what the plan asks (never more than comes in), or a year's bars would climb by all the
    household means to save. It comes back only when its own category is paid, on the day the
    bank pays ("From money put aside: Car repairs"), so nothing is taken twice. Never more
    than the account holds;
  - what a card owes is out today, and what goes on it on its day, less what a scheduled
    payment covers, on that payment's date. Any payment, however small, used to hide all of
    the card's spending;
  - late pay, and money due to be moved in by today, are in no bar until they are here.
- **As needed categories at their worst** (owner, 2026-12-25: "Assume that they spend all
  available money in grocery type budget categories. We want them to be prepared for teh worst
  case scenario", and 2026-12-26: "you assume i spent all my grocery money"). Everything
  Available in a category, rolled-over money included, is spent before any more money comes in,
  and so is the rest of its plan once the period's pay is in. Paid twice a month, all of the
  month is out before the second pay. "You only budget what you have" (the owner): the days of a
  new month before its payday are lived on the money already there, so they take what is
  Available, or those days' share of the plan where less than that is assigned. Rejected: the
  whole month's plan on the 1st, money that hasn't come yet ("Runs out on 10.01" every month for
  a household that breaks even).
- **What the app isn't told is still taken out** (#860, 2026-12-25), on the computer and the
  phone:
  - a Safety net with no Paid from, where there are several bank accounts, is taken out of
    the one with the most room for it before more money comes in, then the next, and the
    bar's sum still asks for its Account paid from. Always taking it from the account pay
    goes into would say "Runs out on" in Checking to everyone whose net is in Savings;
  - a loan with no payment scheduled and no plan comes out each month until nothing is owed,
    on the days it was last paid: as typed on its line on Savings, else as in the middle one
    of the last three months, so one extra payment isn't expected again. What is assigned to
    its category past that still counts as spent;
  - what a second bank account can't pay itself comes out of the account pay goes into, the
    day it is needed; so does what its categories are to put aside past what comes in there;
  - a card or loan comes out of the account that pays it: its category's Paid from, else
    where its scheduled or last payment came from, else the account pay goes into.
  A loan's payment and money for a second bank are said "To Car loan", "To Savings", the
  words a scheduled transfer has. Each budget's accounts pay only for its own. Not known, so
  not taken out: a loan in another currency.
- **A card or a loan** (#905, 2026-12-26, the owner's yes to fixing it before the release):
  both are added as "Credit card or loan", and the bars took a whole car loan out today. A
  debt nothing was bought on, with a payment that is planned, repeats, is typed on Savings or
  was made in two months, is a loan: only its payments come out. (One payment made can be a
  card's, whose purchases weren't entered.) Any other is a card, and all it
  owes that no payment covers is out today; so is a debt with neither, which can't be told
  apart. Its kind on Savings, where the person said, comes first. Rejected: a question when
  the account is added, since how it is used answers it.
- **What Budget still asks for stays out** (#924, 2026-12-26, the owner: "That's frightening
  that this isn't already happening"):
  - a recurring payment confirmed and its row then deleted is out again, due today, as long
    as Budget says it isn't paid yet; before, the bars forgot it, since only the next one is
    scheduled. Nothing is written to the ledger and Scheduled stays as it is, so the bank's
    own row, filed in the category, is not a second payment. What was typed in the category
    near its date is taken off it. No bill this time still takes it out for good;
  - a savings goal's part for the period stays out once the period's pay is in, never more
    than is left to assign: money with another job is taken out as that. It comes out of
    the account pay goes into, once, however many banks there are;
  - a goal due just after a month starts is split over the pays before it, as Budget splits
    it: due 02.01, nothing is left for February's pay.
- **A click on a bar shows its sum** in place of the transactions: what there was, each
  thing in and out, what is left. The same bar again, Back to transactions or Esc brings
  the list back with its filter, search and place. A row half typed is saved or discarded
  first. What the sum can't count (late pay, a bill only that day's pay can cover) is said
  under it. Warn under (#407) was at its top until it was removed.
- Exactly ₮0 left with money still put aside isn't running out: a household that gives every
  tugrik a job would be warned each month. Below ₮0 it is.
- "Runs out on" looks a year ahead, in every view, and is a click to the sum of those days;
  under the account in the sidebar it opens the account with it. On the other pages, where
  the accounts are folded away, it is beside Ledger.
- Blue is expected, coral short, gold under the amount to be warned under. Nothing is green:
  none of it is here yet. Where amounts don't fit, the first short bar, the lowest and the
  thinnest are said, and the mouse on any other says its own.

It replaces, for a bank account: the forecast in the Ledger's header (rule 2), today's
money in gray and the gold dot (#803), the zoom (#805), the range buttons and the worst
case's switches (#760), which the bars ignore. A card's forecast, what will be owed, and a
wallet's stay beside their balances as they were (settled for now; the owner hasn't said
whether they use the card's).

Rejected: a page of its own; the balances' sum carried on to payday; the list of
transactions carried on into the days to come; three piles (paid by today's money, waiting
for pay, not covered); the pay as a box filled by what it must cover; a range of "5
paydays"; the ranges as a row of buttons; a list of what comes and goes, and a calendar.

## Projected Balance on the phone (owner, 2026-12-25, #873)

The phone kept the line when the computer got its bars, so the two could disagree. Three
sketches at phone size: **A** the computer's standing bars, where only half the amounts fit;
**B** a line for each payday, its bar lying down with the whole amount beside it; **C** one
line, "Runs out on 09.03", that opens. The owner took B and C together: "They should be able
to collapse the forecast if they want to. Real estate matters on the phone." Then: "they
should also be able to collapse the top section with the balance, etc."

- **The same figures as the computer's**, from the same code (`forecastBars`), with its
  title, small print, warnings and dropdown. How far ahead is one choice for every account
  and for the computer too, as the old range was.
- **A bar is a line**: the day before the payday (or the month) at the left, the bar, the
  amount at the right. A shortfall's bar runs left from the ₮0 line, in coral.
- **A tap on a line opens its sum under it**, where the computer puts it in place of the
  transactions; one is open at a time. A dated thing in it opens its scheduled row. Warn
  under… is at the sum's end. A tap on "Runs out on" opens the sum of those days, under the
  warning when they are past the last line drawn.
- **Two parts collapse, each by itself**: a tap on the balance puts away Cleared, Uncleared,
  Last reconciled, Import transactions… and Reconcile (Count the cash on a wallet); a tap on
  Projected Balance puts away the bars. The balance and the warning stay in sight. Both start
  open, and each phone keeps its own (`sync.balanceShut`, `sync.projectedShut`), for every
  account.
- **After seeing it built** (owner, 2026-12-25): the collapse chevron "should line up with the
  chevron in the section above", so it is at the right edge, not beside the title, and the
  dropdown is beside the title. The dropdown lost its "ahead" ("We can all assume a forecast
  will show the future"): 1 month, 3 months, 6 months, 1 year, on the computer too, where the
  words are the same ones.
- Accounts says "Runs out on" for a bank account as the bars do, a year ahead; it looked
  sixty days ahead along the old line.
- A whole ledger taken in from the folder leaves what this device has collapsed as it was
  (`SyncKeys.shown`).

A bank account on the phone no longer has the line, its ranges, the zoom (#807), today's
money in gray (#811) or the worst case's boxes (#760). A card's and a wallet's keep them, as
on the computer.

## Budget rows: how much is left (owner, 2026-12-25, #856)

The owner: "I don't know that those colored bars are doing what I want them to, so we need
a way to provide information to the person that's very easy to understand at a glance, both
on the phone and on the computer, of how much they have left to spend before the next
payday." Fifteen rounds of pictures, with the design committee on four of them, then
"Yeah, let's do." Built without bars at first; the owner tried it with Jen, who uses the
bar, and it came back with one plain meaning, on As needed only (below).

- **A bar empties as the money is spent, from left to right**, so what's left stands at the
  right end. The owner: "when it's full, should be green, meaning I have like all $100 of my
  allocated groceries that I haven't spent… Green means go. The yellow means it's in
  progress… when it's at 0 or below, it should be red", then "We should see an empty bar
  when it's red" and "it should empty from left to right". The amount left takes the bar's
  color. On the computer it stands between what's left and Assigned, on the phone under the
  name. Zero is red too, whether it was spent as planned or never assigned.
- **Beside the bar a row says amounts, and nothing else.** On the computer: the name,
  what's left, Assigned, Spent. The old bars, the ring on the phone, "₮500,000 of ₮1,500,000 ready", its
  tick, "September's part is in", "₮8,000 under plan" and "building up" are gone from
  Budget's rows. This takes back the bars of #241, #460 and #465 and the words of #764 and
  #774. "Late", "Skipped", "paid 12.05" and "not paid yet" stay: no amount says them.
- **Each section names its amount**: **Available** ("Left to spend before 10.01" at first;
  the owner, 2026-12-25: "let's change 'Left to spend...' to 'Available'", and "Assigned
  this pay period" to **Assigned** too; a month's page and a
  period that is over say the same, and so does the phone's opened row), **Set aside so far** for Recurring payments, **Saved so far** for Savings
  goals and the Safety net. On the phone the title is at the right of the section's name,
  and the page is titled Budget.
- **Assigned says what this period was to assign**: "₮100,000 of ₮217,700" (the owner: "I
  can't see the amount I was supposed to assign from this screen, so I need help").
- **In Assigned, and in what's set aside or saved, green has the proper amount in and gold is
  short of it.** The set-aside and saved amounts take the same green and gold ("It also
  means that you've set aside the proper amount of money"). A row assigned in full stays
  green there when it's overspent: "There is nothing wrong with this. Only with the
  overspent".
- **A savings goal says only what's saved**, never the whole goal ("You're showing the
  entire goal here. I'm not sure that's useful"): Savings has the whole. A payment keeps
  it, since it has to be paid in full.
- **A gold amount says what puts it right.** Pointed at, either one says "Assign an
  additional ₮60,000 to be on track", in the gap beside it. The committee's first-time user
  would never find a hover, so a click opens Assigned with the same sentence and an
  **Assign ₮60,000** button; on the phone both are in the row tapped open. The amount is
  the difference, not the whole part. Green says nothing.
- **What came from the period before has no column** ("I don't think this column is
  necessary", undoing 2026-11-26's): it's said when Left is pointed at, "Includes ₮300,000
  from before 09.16", and in the phone's opened row.
- **A category that began the period overspent says so** in small gray words by its name,
  "started -₮50,000", on the computer. On the phone it stands across from the assigned amount,
  where a payment has its date, so the row is no taller ("can we afford the real estate on a
  phone?"); under the name, and only in the row tapped open, were not picked. The owner, of a row with nothing left
  though more was assigned than spent: "This is confusing to me… Is this because it's not
  showing what it was at the beginning of the month?" (2026-12-25). Picked over a Started
  with column on every row, and over leaving it to the hover. Money carried in isn't said,
  nor the overspending while Available still says the same amount.
- **The phone's sum is one line**, Left to assign or Over-allocated, that opens to the rest.

Claude's calls, along the owner's rule that a budget never says there is more than there
is:

- Whole tugriks, money that's there rounded down and money gone or asked for up. Other
  currencies keep their cents.
- Amounts assigned, set aside and saved aren't green while the budget is over-allocated.
  An As needed row's bar and what's Available were gray then too, a choice never shown to
  the owner, who took it back (2026-12-25): "Make it green. The red overallocated at the
  top works fine."
- An As needed category with some of its part in is in plain ink and asks nothing more
  (2026-12-14's rule).
- The bar's full length is what the category had: what came from before and what was
  assigned. A category with nothing in it and no plan has no bar. Spent ahead of a paycheck
  but covered by its month (#468), the bar is empty and not red. Recurring payments,
  Savings goals and Saved have none: they fill up, and aren't spent down.
- **The Assign button stops at what's left to assign** (#858; the owner's pick, 2026-12-25).
  A row asking ₮117,700 with ₮54,909 left says "Only ₮54,909 is left to assign" in gold
  under its sentence, and the button is **Assign ₮54,909**; with none left, "Nothing is left
  to assign" and no button. The phone's opened row does the same. Typing a bigger amount
  still works. Rejected: a button that assigns it all and says "Over-allocates by ₮62,791"
  inside. Claude's calls: on an overspent row the button also gives what covers the
  overspending, which already came off what's left, and says "You can assign ₮90,000 of it
  without over-allocating"; money a later month gave that category counts, so the
  click never over-allocates, and Fill categories counts it the same way (#871); before the first amount ever, the page doesn't count what was
  spent and the row says "Only ₮500,000 is left to assign after what was already spent"; Tab from the field goes to the button, then to the next row,
  and Shift+Tab goes back.
- **An overspent row with nothing left to assign has only the Assign button** (#871; the
  owner, 2026-12-26, of "Assign an additional ₮50,000 to be on track" beside "₮30,000
  overspent": "why does this one say 50000?"). On the computer and the phone, in place of both
  sentences: **Assign ₮30,000**, and under it "Covers what was overspent. ₮0 is still left to
  assign." Rejected, each after seeing it: "Change the plan…" ("What the heck is 'change the
  plan'?"), and **Skip** and **Move money from another category…** beside the button ("oof.
  That was a bad idea … we haven't designed a nice mechanism we can use to move money. We
  should, but we don't have that yet").
- What's set aside or saved is never more than the category holds, so a goal partly bought
  says what's left of it. A payment money was spent out of isn't green though its part went
  in; the last payment, not made yet and all there, is.
- Overspent by more than the rest of its part, a row asks for what covers both, so the
  sentence is true once it's done.
- Typing in Assigned takes the button away: it would throw the typed amount away.
- The Total row's first amount reads "₮828,259 left", since it stands under Saved so far.
- Move money is in the row's ⋯ too, since a click on a gold amount assigns.

Rejected: a bar full and red when overspent ("Why are you showing a full bar when it's
red?"); a bar whose spent part is gold beside a green rest; a hover saying what is planned
for the next payday ("the column heading kind of tells us"); B, a row that empties as it's
spent; C, "₮X left of ₮Y"; "On track", "Fully
assigned" and "Needs ₮117,700 more" beside Assigned ("nice, but redundant"); a green check
and other icons ("I don't know what that icon is for"); a note about last period's
overspending on the row; a second sentence in the hover ("nothing is assigned is
confusing"); a figure per day, wrong for clothes or fuel bought once.

## Dates the region's way (2026-12-25, #107)

Jen, used to dates in the United States, read 12.25 on the Ledger. The owner: "If someone
were using this in the United States, the dates wouldn't look like that, right? They would
use United States date regions." and "we definitely need to get that sorted out."

- **Dates follow the region the computer or phone is set to**, not its language (asked of the system itself, `data/system_region.dart`; Flutter only
  knows the language, and Android has one setting for both): 12/25/2026
  in the United States (12/25 where the year is plain), 25/12/2026 where the day comes
  first, 2026.12.25 in Mongolia, wherever else the year comes first, and where the region
  isn't known. Rows, charts, sentences, fields and their examples, on the computer and the
  phone. Numbers keep their two digits (09/16), so a column of dates stays straight.
- **Date format** in Settings, under Language, picks another: Same as this Mac, 2026.12.25,
  12/25/2026 or 25/12/2026, each shown as it writes December 25, whose 25 can only be the
  day. Kept on each computer and phone, like the language; ⌘Z takes it back.
- **A typed date is read in the order dates are written**: 3/4 is March 4 in the United
  States and April 3 day first. Any of . - and / goes between the numbers, 12/25/26 is
  2026 (year first, 26.12.25 is, and 12/05/26 is asked again, since it could be two days),
  and a year of four digits typed first is read in every format. The phone's calendar reads
  a date typed into it the same way. A date sitting in an open
  form when the format changes is written the new way, so it stays the same day.
- **What is stored is as it was.** A backup's file name and the recovery key's file keep
  2026.12.25. Mongolian sentences keep "12-р сарын 25".
- Import's Day first and Month first say the date with its month's name ("March 4, 2026"):
  in numbers, 03/04/2026 and 04/03/2026 looked alike.
- Amounts still follow their currency, not the region (#621).
- **Known:** a computer already set to the United States changes its dates on updating, and
  one set to a day-first country also reads 03.04 as April 3 from then on. A
  region that writes 25.12.2026 or 2026-12-25 gets the same order with our marks.

## Expected paycheck, or extra money? (2026-12-26, #854, #867, #877)

A regular income of ₮2,000,000 on the 25th, and ₮2,000,000 typed by hand for the 24th: is
it that paycheck, or more money? For a day the app worked it out from the date, the amount
and the payer (#854, #867), in rules the owner was never asked about, and each fix made
more of them (#877).

The owner: "We need a mechanism that matches their manually entered paycheck. This should
take the guess work out of it. If they enter anything under income for a given source, they
should be asked if it's extra money or the expected paycheck." And: "If they choose "Extra
money", it could still be a bonus from Altan Gadas, but not a scheduled paycheck." And of
the bonus's category: "This should still say "Income - Altan Gadas" because that's where it
came from. It's just not a scheduled check." The third drawing: "Beautiful. Build it."

- **"Is this your expected paycheck, or extra money?"** shows under a typed row as soon as
  it is money in under Income, into an account a regular income goes into. **Extra money**
  and **Expected paycheck, 09.25** take the place of Add, and of Save on the phone. The
  payday named is the one nearest the date typed, or the next when that one's pay is in.
  Two regular incomes into the account: a button for each, unless Category names one.
- **Expected paycheck**: the typed row takes the payday's place, on the day and at the
  amount typed. One row, counted once, and "This is your 09.25 paycheck" with Undo.
- **Extra money**: both rows stay and both are counted. Where it came from and whether it is
  the paycheck are two things: a bonus picked as "Income · Altan Gadas" keeps that name,
  and plain Income stays plain Income. On Budget's Income tab a bonus is received on top of
  the paycheck, and it is left out of a regular income's last few paychecks.
- **It asks for any day**, past, today or ahead, and also when a row already in is marked as
  Income. Income typed ahead before this is asked about once, on its row in Scheduled.
- **While a question is open, the lower figure is used** (the owner's rule: never make them
  think they have more than they do): income typed ahead isn't counted until it is
  answered, and while a row already in is asked about, the paycheck it may be isn't counted.
- **Late pay is offered as the payday still waiting for it** in Scheduled (asked of the owner,
  2026-12-26): with halves on the 10th and 25th, 09.25's pay in on 10.05 is offered as
  09.25, not 10.09. Pay that comes on a payday is that one's.
- **The rest of a paycheck** left as still owed isn't asked about; it says who it is from.
  What was answered in 0.206 and 0.207 is kept.
- **A payday dated far from its day is still that payday** (#910): November's pay confirmed on
  11.05 was read as October's come late, so November's was expected again. The app's own
  payday keeps its day (`income.payday.<row>`) when the date it is given is nearer another
  one, as a bill does (#344). Pay confirmed before this isn't changed.
- **Income in a bank file is asked about too** (owner, 2026-12-26, #900: "Ask, yes."): it goes
  in under Income with the question open on its row, a payee remembered as a regular income
  included, and Show on the import's message opens the first one. Before, a remembered
  bonus was taken for the paycheck without a word.
- **A wrong answer can be changed on the phone** (owner, 2026-12-26, #900): tap the row, pick
  its category again and Save, and it is asked again, as on the computer. The paycheck it
  stood for waits again if its day hasn't gone by. No text says so.
- **The first payday is the date typed** (owner, 2026-12-26, #923): monthly pay with First
  payday 12.25, set up on 11.10, was saved as 11.25, a paycheck that wasn't coming.
  Nothing is expected before the date typed. Changing the amount later keeps it.
- **A pay with a name shows its name in Scheduled** (owner, 2026-12-26, #911), not "Income".
- **Money between the person's own accounts isn't income** (owner, 2026-12-26, #928): the
  Income tab's "more came in and is still in Not categorized" leaves out money into a card
  or loan, and money that left one of their accounts and came into another.
- **On a phone with full storage** the message ends "then try again." (owner, 2026-12-26, #900):
  the question's two buttons can stand where Save was.
- **The answer is kept with the row**: a setting for the payday it is (`income.payday.<row>`),
  that it is extra and from whom (`income.extra.<row>`), or that it is still to be asked
  (`income.ask.<row>`). No column, and nothing in a ledger changes by itself.
- **Rejected:** guessing, in either form it had (rows deleted when a regular income was
  saved; a typed row counted as the payday when near enough, with a popup to correct it);
  a bonus shown as plain Income (the second drawing).

## How important is it? (owner, 2026-12-26, #901)

"Dining out, clothing, that kind of thing. When I'm short money, those are the first places
I take money from. It would be nice if we could prioritize the categories so that the budget
could be smarter about where to pull it from."

- **Each category is Must have, Important or Can wait**, answered in New category and in
  Edit, on the computer and the phone. The owner picked this over one list of every category
  dragged into order: "I like A best. Let's not over complicate it."
- **Every category is Must have until it's changed** (owner), those already there too, so
  nothing in a ledger changes by itself. Must have is stored as nothing at all
  (`budget.importance.<id>`), so no schema upgrade is needed.
- **Fix over-allocation opens filled in**, from what can wait and then what's important, as
  far as is needed, under a heading for each level. A Must have is never filled in, nor a
  payment still due this period: both are the person's to pick with a click. With every
  category a Must have, the window is as it was. Nothing moves until **Reduce by** is clicked.
- **Fill categories gives to the most important first.** The Safety net is still last.
- Changed on two computers at once, the more important answer stands on both. It moves no
  money, so nobody is asked.
- Not done here: a nicer way to move money between categories (#898).

## A phone with full storage says the entry wasn't saved (2026-12-25, #298)

With the phone's storage full, Save said "Saved · UB Cab −₮8,000.00" and emptied the
screen, while the entry was only in memory: closing the app lost it, and only Recent
problems had a line about it.

- **Written on the phone before the screen says Saved.** An entry, a cash count, or a
  category still waiting for the computer that can't be written isn't in the app either,
  so it is never counted and then gone. Undo and Delete of what waits are the same: when
  they can't be written they say so and the entry stays, or it would be back at the next
  launch.
- **Said over Save, where it was typed**, in a box with the coral edge and mark a failure
  has: "This transaction wasn’t saved because the phone’s storage is full. Keep the
  app open, free up some space, then tap Save again." (What was typed is only in the open
  app: a full phone has nowhere to write it.) A count and a category say their own name. Any other reason
  says the phone couldn't store it. What was typed stays, and the same Save tries again.
  Recent problems keeps the same sentence.
- **A fix to an entry already in the phone's ledger is written before the old one is taken
  out**, so there is no moment with neither. What is written says which one it corrects, and the
  ledger takes the one out and the other in as one step, so an app closed halfway comes
  back with the corrected one only (the owner picked "Fix it first", 2026-12-25).
- **An entry reconciled on the phone before a computer has it can't be corrected from the
  list of what waits** (owner, 2026-12-26: "agreed"). It is locked, so it stays, the
  correction isn't saved, and the phone says "Reconciled · the date and amount match a bank
  statement" over Save. Before, both were kept and counted.
- **On a computer** nothing was lost silently: "Couldn’t save that change", in the popup,
  with the row still filled in. A test with SQLite's own full disk now holds that.

## Warn under is removed (owner, 2026-12-26, #874)

Shown "Under ₮3,500,000 on 09.21" beside "Runs out on 02.03" under the bars, the owner: "I
don't think I asked for this "Under" figure." Of three choices (never beside "Runs out on";
both; removed) they picked **remove it completely**: the setting, the amber bars and
balances, and the "Under …" lines, on the computer and the phone. One warning is left, the
day the account runs out. An amount set before stays in the ledger's preferences, unread,
so nothing in anyone's file changes.

## Late pay is said in every bar (owner, 2026-12-26, #874)

Pay that was due and isn't confirmed is in no bar, so every bar is lower by it, but only the
first bar's sum said so: someone who opened a red bar further on wasn't told what was
missing. Shown both on the real page, the owner picked **in every bar** ("yep, go ahead.
Make sure it's on windows also"). The words are as they were, a click on them still opens
the row, and they go once it is confirmed. On the computer (Mac and Windows) and the phone.
**Rejected:** only in the first bar, as it was.

## Words cut off with room beside them (owner, 2026-12-26, #883)

Built before the owner was asked, then listed and approved ("approved. build it.").

- **The phone's Ledger title is whole** at 360 wide: the account's name takes what is left
  beside it, and is the one cut when it is long. A blank gap had been taking half the room.
- **The search box says "Payee, memo, amount"**, not "Search payee, memo, amo…": the
  magnifying glass already says search, as the Mongolian hint does without the word. A
  wider box would have made the tabs beside it smaller.
- **"Add interest rate" fits** on Savings: its column is a little wider.

## The budget uses all the money in the accounts (2026-12-25 and 26, #881)

Setup on 11.03 with ₮800,000 in the bank kept Had before the budget at ₮800,000. The
bank's file for 11.01 to 11.03 (₮500,000 in, ₮100,000 out) moved the opening balance
back to ₮400,000, and Left to assign read ₮1,200,000: the same money as Had before and
as Income. **The owner decided:**

- **A budget already counting twice is corrected without asking.** They first picked a
  message with a button, then, told it was the app's bug: "Oof, then don't ask. Just fix
  it."
- **What it says is Left to assign**, not Had before the budget: "A mistake in
  BetterBudget counted ₮400,000 twice. You have ₮800,000 left to assign, not
  ₮1,200,000."
- **Setup always budgets all of the money.** All of it, Some of it and None of it (#475)
  are gone from Money you have. On money that isn't theirs or is already promised: "Then
  you would put that money in a category to keep it safe", and on budgeting only new
  pay: "Every dollar has a job. If they don't want it in some category, then they should
  move it to savings."
- **Had before the budget is gone from Settings, and an account added after setup brings
  its money into Left to assign** ("yes, do both"). A figure typed there left money out
  with nothing saying so, or was counted again after an import; but it was also the only
  way to budget the money in an account added later. This replaces keeping the amount
  picked for Some of it on show, picked a day earlier.

How it works (`BudgetKeys.hadAll`, `hadOf`, `hadInAccounts`):

- What the budget had is what the bank and cash accounts held the day before it began,
  and the opening balances dated from then to setup's day. No other row from the first
  day on is in it, for those count in the period. So a row that comes out of an opening
  balance (an import, or Take it out of the opening balance) leaves it as it enters
  Income, undo and redo included.
- An account added later counts on the day of its opening balance, below zero when it is
  overdrawn; a credit card or loan doesn't.
- A new budget given its first money by another budget on its first day counts that money
  once, as what came in that day (#693).
- Money moved between two accounts and taken out of only one's opening balance isn't
  counted twice. A card or loan paid from it owed that much more before.
- What was moved out of an account deleted since is still in the others, so it stays.
- The budget begins when setup ends with nothing in the accounts too; one from before
  that never began does so at the same first launch, or money that came later was left
  out until something was assigned.
- A ledger made on a phone and moved to a folder is put right by that phone, for there
  may be no computer.
- A budget from before is changed once, at the first launch, whatever it had: setup's
  amount, a typed figure, or nothing. The popup says the mistake where the difference is
  money counted twice, else "Your budget now uses all the money in your accounts. You
  have ₮800,000 left to assign, not ₮500,000." No Undo, for the app did it. After a
  restore it is done with the restore and nothing is said.

The owner said "it looks good. build it." (2026-12-26) to the drawing below, asked
together with the words of that second popup, the phone's sum line "Accounts you added",
and the silence after a restore.

### The emergency money is Budget's first step

With All, Some and None gone, setup's Money you have only asked what is kept for
emergencies: "Let's not ask this question here. This is what the budget screen is for.
Does the committee disagree? This feels out of place here." The committee agreed. The
owner picked **First step on Budget** over leaving it out of the first steps:

- **Setup is Accounts, then Income**, whose button is Finish setup. Money you have is
  gone, on both platforms (this replaces it in "The first-time walkthrough", "Setup on
  the phone" and the section on #616 to #618).
- **Budget's band starts with Emergency money**: "Is any of this money kept for
  emergencies?", "It goes in Safety net, so you don’t spend it by mistake.", an amount,
  Not now, and **Assign ₮2,000,000 to Safety net**, which is there once an amount is. The
  money and the step are one undo.
- **Which currency do you save in?** (#616), the overdrawn line (#617) and "Rows you add
  … change it" (#618) are on Accounts, under the totals. The currency on show there is
  the one used, picked or not.
- **More than is left to assign** is said in the rows' own words ("Only ₮3,600,000 is
  left to assign") and let go ahead. (The words were reused, not asked.)
- Asked only when setup ended with money in the budget's currency, in the first budget,
  and until the Safety net has some. A budget whose setup asked it isn't asked again
  (`WalkKeys.asksEmergency`); one left part way on Money you have opens on Income, and
  the amount typed there is in the step's field.
- **The Safety net is made when setup ends**, amount or not. A phone with no computer
  only got one when an amount was typed; one set up before gets it when it opens
  (`ensureSafetyNet`).

## What people using the app found, before the release (owner, 2026-12-26, #896)

Agents used the whole app as different people, on made-up money. The owner's pick of what
to fix first: "Fix them, and payments already waiting".

- **A debt's first payment goes into the debt (#904).** The payment added in the first
  steps, on the computer or the phone, was scheduled before the card was tied to its
  category, so confirming it left the debt whole. Tying a category to a card or loan now
  points its waiting payments at the debt, and changing or clearing "Payments come out
  of" points them back, as part of the same Undo.
- **Payments already waiting are corrected** the next time the ledger opens, with nothing
  said and no Undo, as the person didn't do it. One already confirmed stays as it is, and
  so does one the person split. A waiting payment filed back under the category by hand
  goes to the debt again: while the card is tied, its payments go there.
  Rejected: fixing only payments made from now on.
- **A month of expenses never counts two months of one bill (#906).** With two rent days
  before the next pay, Budget asks this month for both, and Savings counted both. Savings
  counts a bill that comes monthly once, and a weekly or twice-a-month one as many times
  as a month has.
- **Undo on another page is that page's (#907).** With the empty next row left open on
  Ledger, ⌘Z in a field elsewhere deleted the last transaction.

## The second round of people using the app (owner, 2026-12-26, #922, #929, #908, #911, #369)

The owner answered one list of questions. What they said yes to, and how it's built:

- **A payment stays on Budget until it's paid or skipped (#922).** Rent due 12.05, before
  December's pay, was November's to set aside; if November didn't, December's page showed
  only 01.05. The row now stays on 12.05 and December asks for what it lacks, as well as
  its own part. Paid from somewhere else, what it lacked is still asked for, since the
  category is overspent by it.
- **Fill categories gives this month first (#929).** Among categories as important as each
  other, what the period needs comes before payments due after it ends. ₮800,000 fills
  December's rent and food before January's rent. A Can wait category still comes after
  every Must have.
- **A card that's paid off gives its money back (#925): a yes, not built yet.** A first
  try, worked out from the day the card reached ₮0, was taken out after the reviews: with
  interest left off, a loan reads ₮0 while the bank is still owed, and a card used again
  the same month took back what was assigned for it.
- **Rent asking for two months says why (#911):** "₮600,000 for December and ₮600,000 for
  January" before the Assigned figure, or "₮600,000 Dec + ₮600,000 Jan" where there is
  less room, only while something is still to set aside.
- **Reconcile says what isn't cleared (#908):** "₮990,000 of your transactions aren’t
  cleared yet. If the bank shows them, mark them cleared first.", in the place of "Clear
  the rows your bank shows", when no one transaction explains the difference.
  Money in and money out are added up as amounts, so the figure is never ₮0 or less than
  what waits.
- **A deleted account is said to be deleted**, not archived, and the window that asks
  before deleting names the pay and categories that use it.
- **The phone's add button goes while a transaction is open for editing.** While
  reconciling it stays: it's how something the bank shows and the ledger lacks is added.
- **"Android phones can’t open iCloud Drive."** is in Settings while the ledger is in a
  folder there.
- *Rejected by the owner:* a line about the monthly amount beside a changed plan ("make
  sure it's very apparent in the title at the top that they're seeing their pay period,
  not the month"), explanations under a bar's sum, "Due today" on the phone, asking about
  loans in every currency, and money moved between currencies ("We don't do conversions").

## Money moves only within one currency (owner, 2026-12-26, #926)

The app let ₮350,000 leave a tugrik account and arrive as $100, as one transfer. The
owner: "We are not in the business of doing exchanges", and "We don't link those
transactions. If something goes from one currency to another, then it's just an outflow
in one account, and an unrelated inflow in another. We don't mess with conversions."

- A row's Category offers only the accounts in the row's currency, in the editor and in
  the quick list, and typing another one's name doesn't find it. The phone, Move to,
  payees and imports already worked this way. So a dollar card isn't paid from a tugrik
  account either.
- **One already scheduled becomes two** (the owner's pick): the ₮350,000 out and the
  $100 in, not categorized and unrelated, each with the other account's name as its
  payee. Money out that already had a category or payment keeps it. Every device makes
  the same two rows (`unlinkScheduledExchanges`).
- **Ones that have happened stay as they are**, with both amounts, their rate and
  **Exchanged** on Budget, so old months don't change. They can be edited and deleted,
  and a bank's file is matched to them instead of adding the money again (#926).
- *Rejected:* splitting the past ones too (past months' figures would change until each
  was categorized), and leaving scheduled ones linked.

## A deleted card's purchases still count as spent (2026-12-26, #890)

₮800,000 in the bank, ₮300,000 of food bought on Visa, Visa paid off, then deleted: the
bank held ₮500,000 and the budget ₮800,000, as Left to assign or in Food. Asked whether
what was bought should still count as spent, **the owner said yes**. **Rejected:** taking
the payment off Left to assign and giving Food its money back.

- Food, Left to assign, Reports and a payment category stay as they were before the card
  was deleted (`LedgerData.paidOffCards`). Its rows show nowhere, as before.
- Only a card with something bought on it that a bank or cash account still here paid
  off. One deleted as a mistake (a second copy, or a bank account set up as a card)
  counts nowhere, and so does one whose bank was deleted too, for what that held left the
  budget. A row deleted by itself before the card stays deleted: a card and its rows are
  marked at one moment.
- The total over a category's rows on Ledger adds up the rows it shows.
- Budgets where such a card was deleted earlier change when the new version opens. The
  question said so.

## Left to assign follows a reconcile adjustment (2026-12-26, #902)

The account said ₮1,000,000, the bank ₮800,000, and "Take ₮200,000 off the balance and
lock" left ₮1,000,000 to assign. The owner: "agreed" that it says ₮800,000. **Turned
down:** a loan's money going straight into a category, so that stays as it was.

- It is neither spent nor income, so Reports leaves it out. The phone's sum has a line
  for it, in the word the row already has: Balance adjustments.
- On a credit card, one that owes more counts as if bought. One that owes less takes off
  the debt from before the budget first, which was never counted, then gives money back.
  A long loan's changes nothing.
- One dated before the budget began was already in what the accounts held then.
- A ledger with adjustments since its budget began reads a new Left to assign when this
  version opens.

## One budget (owner, 2026-12-26, #933)

The owner: "I want to remove the option for multiple budgets. That was a bad idea." For
extra budgets people already have, they picked **asking each person when the app opens**,
and "Build it as drawn".

- **The question.** "Move Business into Household?", with a row for each account and its
  balance, **Move into Household** and **Delete Business…**. It has to be answered: no Not
  now, no Esc. Delete… asks for the budget's name typed, and Cancel or Esc goes back to
  the question. A copy is saved in Backups first; without one nothing changes, and it is
  asked again at the next opening. Undo brings the question back.
- **One question for each extra budget, in turn**, on the computer and the phone alike.
  Whichever device is answered first answers for all, and the question closes on the
  others. A ledger with one budget is asked nothing. A budget that an older version makes
  later, or that a restored backup brings back, is asked about too.
- **Gone:** the Budget box in the sidebar and its phone twin, Settings' Budgets card, New
  budget…, and Move to budget….
- **After a move** money sent between the two is a plain transfer: no longer Income, nor
  spent. What was assigned for it is taken back on the same day, so its category keeps
  what it had left and Left to assign is the two budgets' added up. What a budget spent
  before the other began is settled the same way. The Budget page keeps the first
  budget's periods. Two categories of one name both stay.
- **After a delete** the first budget's figures stay what they were: money it sent is
  still spent, money that came is still Income.
- The `budgets` table and `budget_id` stay, so devices on an older version still sync.
- *Rejected:* moving every extra budget in without asking, and keeping several budgets
  only for the people who have them.

## A time on every transaction (2026-12-26, #909)

A purchase typed on the day the opening balance was typed may or may not be in that
balance, and the app couldn't know. The owner: "If the purchase was made after the balance
was established, yes. If not, no", then "Well, then we need to have date and time", then
"Yes, on every transaction". Of two drawings they picked **A**: a field while adding or
editing. **Rejected:** B, the time in the Ledger list too; asking on setup day only; and
using the moment a row was typed, which is not when the money moved.

- Computer: a field under Date, level with Memo. A new row starts at the time now and is
  empty for another day; one typed stays whatever the date becomes. Tab comes to it last,
  so Date still goes to Payee. Phone: beside the date, each with its own picker; a small
  clock stands there while there is none.
- A bank file's time is kept with its row. One time on every row of a file is the bank's
  way of writing none.
- Rows from before have none, and none is made up for them.
- An opening balance keeps when it was typed (`openingTypedKey`). On its own day a row
  with a later time isn't in it: no offer to take it out, and an import adds it on top.
  With an earlier time, the same minute or none, it is as before, and so is a new row whose
  time was left as offered: that is when it was typed, and the lunch before the balance
  may be typed after it. Correcting a row's time to the other side of it offers to take
  the row out, or to put it back.
- Two computers that both corrected one opening balance keep the later time, unasked.
- Matching with a bank file stays day and amount. Of two typed rows that both fit, the one
  nearest in time is taken.

## Move money is gone for now (2026-12-26, #898)

The owner: "For now, until I build it, just completely remove the move money feature so
that I can manually do it." This takes out everything "Move money between categories"
and #764, #774 and #856 added for it: the list under a row, the click on Available that
opened it, Move money in a row's menu, and the phone's sheet.

- Nothing takes its place. Available is only read; what's said when it's pointed at (a
  payment's money, what came from before) stays.
- By hand: type a smaller Assigned on one category and a bigger one on the other.
- A move only ever wrote the two categories' Assigned, so moves already made stay as
  they are, and a device on an older version still syncs.
- "Done spending", which moves what's left of a repeating goal to its next date, is a
  different thing and stays.

## Money spent on the last date isn't saved for the next (owner, 2026-12-26, #965)

The owner, asked whether to fix a yearly payment that asked too little because money
already spent on this year's counted as saved for next year's: "yes".

- **A Recurring payment:** a purchase in its category counts for whichever of its dates is
  nearer, as a payment taken as paying it already does. Firewood due 06.01, bought in
  November: last June's, so what is assigned to cover it isn't saved for the next. Bought
  in March: early for the coming June, and it still counts toward it.
- What was held for the date gone by pays for it first; only what ran past that is left
  out of the next one's.
- **A Savings goal** keeps its own rule (#425): in the pay period after its date, spending
  is that date's; later it is buying early. The rule now also holds when the goal was made
  or changed in that very period.
