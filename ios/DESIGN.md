# The Lensatic app's design system

Lensatic 2.0, build 8, 28 November 2026. The design system for the iOS app, set in Round 7 of version 2.0 (the design pass) and Ken's rulings on it of the same day. The code that holds it is `Lensatic/Views/Design/DesignSystem.swift` and `Lensatic/Views/Theme.swift`. The website's system is `hub/DESIGN.md`; the app takes its colour tokens from it and adds nothing to it.

New interface uses the pieces named here and no new colour, typeface, corner or card style. A change to the system itself is Ken's ruling.

## Five rules

1. **One hero a screen.** At most one primary card. Everything else is secondary and looks alike.
2. **One accent.** The compass green. Everything else is a neutral. Red means one thing: the sources disagree.
3. **Identity by glyph and label.** A section or a framework is told apart by its symbol and its name, never by a border, a fill or a dot of its own colour.
4. **Text reflows, it never squeezes.** Two things sit side by side only when each fits on one line. Otherwise they stack, full width.
5. **Anything cut off shows that it scrolls, and no name is ever cut.** A row of chips shows whole chips only. Where more follow, the fade comes after the last whole chip, and the row ends in a chip that stays put ("All 19" on Home, a button that opens every group in place on Frameworks).

## Colour

| Role | Light | Dark | Used for |
|---|---|---|---|
| Accent (compass green) | `#4A5D23` | `#9BE15D` | what can be tapped (the primary button, links), what is chosen (the selected tab, a picked answer), what is current (progress, Next, New, Verified), and the hero's label and edge. Never a screen's eyebrow or a heading |
| On accent | `#FFFFFF` | `#04111C` | the label on a primary button |
| Ground | `#F3F4F1` | `#040817` | the page |
| Card | `#FFFFFF` | `#0A1128` | every card and list row |
| Inset | `#E9EBE6` | `#0F1834` | glyph tiles, chips, quiet buttons, a callout inside a card |
| Text | `#0B1220` | `#EAF4FF` | titles and reading text |
| Text 2 | `#4A5568` | `#8FA3C2` | subtitles, labels, meta lines |
| Line, strong line | `#D9DCD4`, `#A9AEA3` | `#1A2645`, `#2B3B62` | hairlines, control edges |
| Conflict | `#B91C1C` | `#EF4444` | a source conflict, nothing else |

In code these are `Palette.accent`, `onAccent`, `bg`, `bg2`, `bg3`, `fg`, `fg2`, `line`, `lineStrong` and `bad`. They are tokens the site already has (the accent is `--sec-guides`), written into the asset catalog by `tools/gen_ios_colors.py`.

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
| Label | Mono Medium 12 or 11, caps, tracked (13 for an identifier) | Caption | eyebrows, section headers of up to 28 characters, identifiers, counts. A longer header is set as written in the Subtitle style |

Labels are `Eyebrow`, `SectionLabel` and `ListHeader`. They are drawn in capitals and read by VoiceOver as written.

## Space

A 4 point grid: 4, 8, 12, 16, 20, 24, 32. Page margin 20 on every screen (`lxListSurface` sets it for system lists), and on the iPad one 720 point column for every single-pane screen. Inside a card 16. Between cards 12. Between sections 24, with 8 from a section's label to its first card. Label to title 4, title to subtitle 2. Every target is 44 points or more.

## Cards

- **Secondary (the default, `.lxCard()`):** card fill, a 1 point hairline, the system's own grouped-list corner (`Radius.card`: 26 points from iOS 26, 14 before), so a card and a system list group look the same. Its anatomy: a glyph tile, a title (Headline), a subtitle, a chevron when it opens something.
- **Primary (the hero, one a screen, `.lxCard(hero: true)`):** the same shape with a light wash of the accent and an accent hairline in dark; on paper it stays white under a 2 point olive edge. A mono label in the accent, its title at Hero size, and the screen's main actions inside it.
- **Inside a card:** inset fill, a 12 point corner (`Radius.inset`) or a capsule. No bordered card inside a card.
- **Grouped rows:** one card, rows split by hairlines that start at the text.

## Icons

SF Symbols, semibold, one colour. A section's or a framework's glyph is Text colour on an Inset tile (`IconTile`, `FrameworkTile`: 32 points, growing to 44). A section that has a tab wears the tab's own icon in its tile. The hero's actions carry the accent. One chevron everywhere (`Chevron`). The app's own line icons (tab bar, back, bookmark, share, the check circle) keep their 2 point stroke.

## Chip rows

`ChipRow` is the one row of chips that scrolls sideways (Home's featured frameworks, the Frameworks tab's groups).

- **Whole chips only.** No chip cuts or fades its own name. The row shows the chips that fit whole, which on a 390 point phone may be one; fewer chips is fine.
- **The fade comes after whole chips.** Where more chips follow, the row fades after the last whole one, over the gap and the next chip's leading edge, and stops where that chip's name would begin. A chip the row cannot show whole does not draw its words and takes no tap until it has come into view. VoiceOver still reaches it by its label, and the row scrolls it in.
- **It rests on a chip.** A scroll comes to rest with a chip on the row's leading edge, at its far end too, so every resting place shows whole chips.
- **The end chip stays put.** It does not scroll and is always in view: the plain way to everything the row holds.
- **At the accessibility sizes** the chips wrap onto lines instead (`FlowLayout`), all in view, and so they do where the card has the room (Home on the iPad).

## At large text sizes

- **Rows:** title and value share a line at the standard sizes; at the accessibility sizes the value goes under the title.
- **Pairs** (the two lead plays, two frameworks compared, stat tiles): side by side only when each fits on one line, else stacked. A name never breaks inside a word and never sits squeezed in half a card.
- **Meta lines** (count, date, who; `MetaLine`): one line when it fits; otherwise broken between parts, and no line starts or ends with a dot.
- **Chips:** as above.
- **The countdown:** the dial holds the number and grows to one and a half times; at the accessibility sizes it sits above the words. The count is in the dial and in the words: the dial is a picture, and the words carry the unit.
- **The tab bar:** labels stop at the largest standard size and show in the large content viewer.

## Home, by these rules

A small masthead (the compass, LENSATIC, the tagline as a subtitle). Then the hero: the lead story, with its two plays as full-width rows. Then four secondary cards in one anatomy: the countdown, Frameworks, My Path, the field guide. All of it on the first screen of a 390 point iPhone at the default size, ending above the tab bar. Saved, Reference and About follow under mono section labels, and the page ends with a clear foot.

A door's title is the thing's own name (My Path, or the trailhead once one is picked; Zero Trust Study Route) and its subtitle is the section and its live status, so each door is two lines and all four fit.

## Left for a later round

Ken's rulings of 28 November 2026: the iPad keeps the bottom tab bar for 2.0, and the matrix's function pills stay capped at the tab bar's largest size so all six fit one row. Both wait for a later round. Identifiers get no fixed-width column.
