# The Lensatic app's design system

Lensatic 2.0, build 10, 10 December 2026. The design system for the iOS app, set in Round 7 of version 2.0 (the design pass) and Ken's rulings on it of 28 November 2026, with Round 8's (the fresh-eyes review of build 8 and Ken's rulings of 1 December 2026) and Round 9's (the final polish pass: Ken's rulings of 10 December 2026 and the round's own design calls, each listed in its report for Ken to keep or reverse). The code that holds it is `Lensatic/Views/Design/DesignSystem.swift` and `Lensatic/Views/Theme.swift`. The website's system is `hub/DESIGN.md`; the app takes its colour tokens from it and adds nothing to it.

New interface uses the pieces named here and no new colour, typeface, corner or card style. A change to the system itself is Ken's ruling.

## Six rules

1. **One hero a screen.** At most one primary card. Everything else is secondary and looks alike.
2. **One accent.** The compass green. Everything else is a neutral. Red means one thing: the sources disagree.
3. **Identity by glyph and label.** A section or a framework is told apart by its symbol and its name, never by a border, a fill or a dot of its own colour.
4. **Text reflows, it never squeezes.** Two things sit side by side only when each fits on one line. Otherwise they stack, full width.
5. **Anything cut off shows that it scrolls, and no name is ever cut.** A row of chips shows whole chips only. Where more follow, nothing shows after the last whole chip, and the row ends in a chip that stays put ("All 19" on Home, a button that opens every group in place on Frameworks): that chip is the sign that the row is a part of more.
6. **Say it once.** A screen does not repeat the card or the row that opened it, and a card does not say what the sheet it opens says. See "Said once" below.

## Colour

| Role | Light | Dark | Used for |
|---|---|---|---|
| Accent (compass green) | `#4A5D23` | `#9BE15D` | what can be tapped (the primary button, links), what is chosen (the selected tab, the trailhead in use), what is current (progress, Next, New, Verified), and the hero's label and edge. Never a screen's eyebrow or a heading |
| On accent | `#FFFFFF` | `#04111C` | the label on a primary button |
| Ground | `#F3F4F1` | `#040817` | the page |
| Card | `#FFFFFF` | `#0A1128` | every card and list row |
| Inset | `#E9EBE6` | `#0F1834` | glyph tiles, chips, quiet buttons, a callout inside a card |
| Text | `#0B1220` | `#EAF4FF` | titles and reading text |
| Text 2 | `#4A5568` | `#8FA3C2` | subtitles, labels, meta lines |
| Line, strong line | `#D9DCD4`, `#A9AEA3` | `#1A2645`, `#2B3B62` | hairlines, control edges |
| Conflict | `#B91C1C` | `#EF4444` | a source conflict, nothing else |

In code these are `Palette.accent`, `onAccent`, `bg`, `bg2`, `bg3`, `fg`, `fg2`, `line`, `lineStrong` and `bad`. They are tokens the site already has (the accent is `--sec-guides`), written into the asset catalog by `tools/gen_ios_colors.py`.

A picked answer in a self-check is not in the accent (Round 9): it takes the Text colour as its fill and the Ground as its words. The accent is the colour of Verified and of done, and a chosen "Not Yet" in it read as a success.

Not in the app's chrome: the site's teal, purple, cyan link and blue accent, the system tints on icon tiles, and the 19 framework colours as spines, tiles, dots or borders. One exception: the playbook's own diagrams (red, blue and purple teaming) are content, and keep their inks (`FigureInk`).

## Type

IBM Plex Sans for words, IBM Plex Mono for labels and identifiers. No other face. Every size is tied to a Dynamic Type style (`DS.style`) and grows to the largest accessibility size.

| Role | Face, size at default | Scales with | Used for |
|---|---|---|---|
| Display | Sans Bold 34 | Large Title | a tab's title |
| Title | Sans Bold 24 | Title 2 | a pushed screen's title |
| Hero | Sans Bold 22 | Title 2 | the hero card's title |
| Title 3 | Sans Bold 20 | Title 3 | a sheet's title, a framework card's short name |
| Headline | Sans SemiBold 17 | Headline | card and row titles |
| Body | Sans 17 | Body | list rows, reading text |
| Callout | Sans 16 | Callout | long reading text |
| Subtitle | Sans 15 | Subheadline | the line under a title: always regular, always Text 2 |
| Footnote | Sans 13 | Footnote | the second line of a row in a long list, meta lines, footers |
| Label | Mono Medium 12 or 11, caps, tracked (13 for an identifier) | Caption | eyebrows, section headers of up to 28 characters, identifiers, counts. A longer header is set in Title Case in the Subtitle style |

Labels are `Eyebrow`, `SectionLabel` and `ListHeader`. They are drawn in capitals and read by VoiceOver as written.

**Titles and headings are in Title Case, whatever their length** (Ken's ruling of 10 December 2026, which retires the sentence style for long headers): a story's, a card's, a play's, a step's and a section's title, and a fact's short value on a card ("Voluntary", "Self-Assessment"). Where the shared content holds a title in sentence case, `TitleCase.apply` sets it on the way to the screen; the content keeps its own. Sentences stay in sentence case: summaries, body text, and a line that states a count or a status ("19 of 22 answered", "32 of the 35 plays touch it").

## Space

A 4 point grid: 4, 8, 12, 16, 20, 24, 32. Page margin 20 on every screen (`lxListSurface` sets it for system lists), and on the iPad one 720 point column for every single-pane screen. Inside a card 16. Between cards 12. Between sections 24, with 8 from a section's label to its first card. Label to title 4, title to subtitle 2. Every target is 44 points or more.

## Cards

- **Secondary (the default, `.lxCard()`):** card fill, a 1 point hairline, the system's own grouped-list corner (`Radius.card`: 26 points from iOS 26, 14 before), so a card and a system list group look the same. Its anatomy: a glyph tile, a title (Headline), a subtitle, a chevron when it opens something.
- **Primary (the hero, one a screen, `.lxCard(hero: true)`):** the same shape with a light wash of the accent and an accent hairline in dark; on paper it stays white under a 2 point olive edge. A mono label in the accent, its title at Hero size, and the screen's main actions inside it.
- **Inside a card:** inset fill, a 12 point corner (`Radius.inset`) or a capsule. No bordered card inside a card.
- **Grouped rows:** one card, rows split by hairlines that start at the text.

## Icons

SF Symbols, semibold, one colour. A section's or a framework's glyph is Text colour on an Inset tile (`IconTile`, `FrameworkTile`: 32 points, growing to 44). A section that has a tab wears the tab's own icon in its tile. The hero's actions carry the accent. A chevron says what a tap does (Round 9). Pointing right (`Chevron`), the row goes to another screen. Pointing down (`Disclosure`), it opens here, and turns up when open: a path's step, a week of the guide, a layer's questions, By Pillar, a card's Type tile, the Frameworks tab's All chip. A row that chooses (a trailhead) has neither, and the one in use carries a check. A link that leaves the app's own screens carries the up-and-out arrow, on a sheet's primary button too. The app's own line icons (tab bar, back, bookmark, share, the check circle) keep their 2 point stroke.

## Chip rows

`ChipRow` is the one row of chips that scrolls sideways (Home's featured frameworks, the Frameworks tab's groups).

- **Whole chips only.** No chip cuts or fades its own name. The row shows the chips that fit whole. On Home, on a 390 point phone at the default size, that is at least two beside "All 19" (Round 9): the phone's row leads with the content's first framework and then the shorter names, so two fit. The order under "All 19" is the content's.
- **A chip the row holds back draws nothing.** A chip the row cannot show whole draws neither its words nor its outline nor its fill, and takes no tap until it has come whole into view, when it fades in. So between the last whole chip and the end chip there is the card's ground and nothing else (Ken's ruling of 1 December 2026, which amends the rule of 28 November: an outline with no words read as a chip that had not loaded). Only the row's own trailing edge is soft, for a chip on its way out under a finger. VoiceOver still reaches a held-back chip by its label, and the row scrolls it in.
- **It rests on a chip.** A scroll comes to rest with a chip on the row's leading edge, at its far end too, so every resting place shows whole chips.
- **The end chip stays put.** It does not scroll and is always in view: the plain way to everything the row holds.
- **At the accessibility sizes** the chips wrap onto lines instead (`FlowLayout`), all in view, and so they do where the card has the room (Home on the iPad).

## Said once

Round 8, from the fresh-eyes review of build 8 and Ken's rulings of 28 November and 1 December 2026.

- **A screen leads with what its card did not say.** A framework's screen opens on what the framework holds ("Six Functions, 22 Categories and 106 Subcategories..."). The card's own sentence stays on the card. Binds and Assessment are in At a Glance, once.
- **A sheet's words are on the sheet.** My Path before a trailhead is one line of its own and the button; the question and its sentence are on the sheet the button opens. About shows the story of the name as one compact row (a small picture of the compass, the heading, one line, a chevron); the photo is full size only in the sheet, and the story is told only there.
- **A first card is never the title again.** Two frameworks compared open on the written verdict, alone (Round 9: the pair's two names are the title, and the card that opened the screen showed them side by side); where nobody wrote one, there is no first card.
- **One intro to a tab, and it is the chosen section's.** It sits under the section control, so the control does not move when the sentence changes.
- **A caveat is said once on a screen.** A self-check says in its first card that it is not an assessment, and nowhere else.
- **The number in a dial is not said beside it** (the countdown, above).
- **A play opens on its own text.** The frameworks it touches follow the text. Under the summary sits one quiet line of two text actions (Round 9, in place of two capsules): "Outline · 11 sections" opens the outline as a sheet, which closes when a section is picked, its rows in the Text colour; "Frameworks · 8" goes to the links at the play's end.
- **An element with no title is named by its identifier alone** ("PR.AA-01") where the eyebrow above it already says its level; VoiceOver hears the level with it.
- **In the app, the app is Lensatic.** The website's map section is named Framework Maps, and the content the two share says so where it means the map; the app says Lensatic there. The website keeps its section's name.

Round 9, from Ken's rulings of 10 December 2026 and the five fresh reviews of build 9.

- **About, told once.** Home ends with one row to About. About opens with one plain card on what the app does (the wayfinder line and the zero trust line, each said once), then the version lines, then the Why "Lensatic" row. The compass on Home and on the trailhead question is a mark, not a hidden button: the story has one door.
- **Nothing saved, nothing shown.** Home shows Saved only when something is saved. No empty section, no line that says there is nothing.
- **Home's closing group is links only.** The glossary, All Sources, About. A setting lives with what it sets: the widget's countdown is under Settings at the foot of My Path, beside the trailhead it follows. The row is its name and its value, once; the menu's first choice says what Automatic means.
- **No What Changed in the app** (Ken's ruling). All Sources keeps each source's last-verified date; the website keeps its own page of changes.
- **A card's foot says two things, once each.** The button opens the document. The quiet line above it says when the source was verified, and opens the sheet. The sheet does not say the check again: for a verified source its status card is gone and its facts add what it was checked against and when the next check is due.
- **A source's row does not print its title twice.** In All Sources the citation drops the printed title, and the edition, where the row's own name already holds them. The sheet keeps the full citation.
- **A fact is not a row where the sentence above counts it.** A framework's Size row shows only where the lead does not give the counts.
- **A tab's view gets one line.** Explore's three views each say what they are in one short line under the control, and nothing else on the screen says it again. The line is the tab intro's style, at the page's own edge, on every tab that has one.
- **A caveat's place is the first card.** The line that answers stay on the device is in a self-check's first card, not again under Start Over. Start Over asks before it clears.
- **A control that cannot act yet shows why.** Compare's button is a button only once two different frameworks are chosen; until then the line in its place says what to choose.

## Screens and sheets

- **The tab bar is the system's** (Ken's ruling of 10 December 2026): SwiftUI's `TabView`, Liquid Glass from iOS 26 and the standard bar on iOS 17 to 25. Five tabs with their labels and the app's own icons, the accent on the selected one, and Search in the system's search role. Content scrolls under the bar and a screen's last item clears it by the safe area: no screen adds bottom padding for it. A framework's card is a full screen on a phone, so the bar steps aside there. On the iPad the system puts the bar at the top of the window and the Frameworks tab keeps its two panes under it; a card's foot follows its content there and is not pinned.

- **A pushed screen's title stands clear of its row's corner.** On a system list the header is a clear row, and the row's rounded lower corner cut the first letter of a title that sat against it. The title's last line stays 18 points above the row's edge, and the section under it sits closer by as much.
- **An empty state leads on.** Search with no results says so in a line on the page (not in a card shaped like a result) and shows the queries to start with under it. A self-check with no answers yet shows its count in one line, so the first question and its answers are on the first screen.
- **What a tap opens comes into view.** The meaning a card's Type tile opens scrolls to the middle of the screen, clear of the pinned foot.
- **A sheet has one header** (`SheetHeader`): its title and Done on one line; at the accessibility sizes Done sits on a line of its own above the title, so the title has the sheet's width.
- **Sheets on the iPad open tall.** The story of the name and the change of trailhead are page-sized sheets there, and show all their content; the story's photo stops at 420 points wide.
- **A heading keeps a count with its noun.** "SP 800-53 Rev 5.2.0: 14 Informative References" breaks after the edition or not at all. A label that would break across two lines of capitals is shortened ("12 elements" for elements at more than one level).

## At large text sizes

- **Rows:** title and value share a line at the standard sizes; at the accessibility sizes the value goes under the title.
- **Pairs** (the two lead plays, two frameworks compared, stat tiles): side by side only when each fits on one line, else stacked. A name never breaks inside a word and never sits squeezed in half a card.
- **Meta lines** (count, date, who; `MetaLine`): one line when it fits; otherwise broken between parts, and no line starts or ends with a dot.
- **Chips:** as above.
- **The countdown:** the dial holds the number and grows to one and a half times; at the accessibility sizes it sits above the words. The number is in the dial and nowhere else on the card: the line beside it carries the unit and the date ("days to 30 Sep 2027") and then who is bound. VoiceOver reads the card as one sentence with the count in it.
- **The tab bar:** the system's own behaviour: its labels keep their size and show in the large content viewer.

## Home, by these rules

A small masthead (the compass as a mark, LENSATIC, the tagline as a subtitle). Then the hero: the lead story, with its two plays as full-width rows. Then four secondary cards in one anatomy: the countdown, Frameworks, My Path, the field guide. All of it on the first screen of a 390 point iPhone at the default size, ending above the tab bar. Saved follows only when something is saved, then Reference (the glossary, All Sources, About Lensatic), under mono section labels. The page ends on its last group, which the tab bar's safe area clears.

A door's title is the thing's own name (My Path, or the trailhead once one is picked; Zero Trust Study Route) and its subtitle is the section and its live status, so each door is two lines and all four fit.

## Left for a later round

Ken's rulings of 28 November 2026: the matrix's function pills stay capped at the largest standard size so all six fit one row, which waits for a later round; identifiers get no fixed-width column. The other ruling of that day, that the iPad keeps a bottom tab bar for 2.0, was settled in Round 9 by the system tab bar.
