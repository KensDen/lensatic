import SwiftUI

/// The app's type (Round 7, the design pass; handoffs/20261128-v2-r7, the design note): IBM Plex Sans for words and
/// IBM Plex Mono for labels and identifiers, and no other face. Every size is relative to a system text style, so it
/// scales with Dynamic Type to the largest accessibility size. The scale: Display 34, Title 24, Hero 22, Title 3 20,
/// Headline 17, Body 17, Callout 16, Subtitle 15, Footnote 13, and the mono labels at 13, 12 and 11. The 11-point labels
/// scale with the caption style, not caption 2, which stops shrinking at the small sizes and so scales only in part.
enum DS {
    static func font(_ face: String, _ size: CGFloat, _ style: Font.TextStyle) -> Font { Typo.font(face, size, style) }

    // Display: a tab's title, and the trailhead question's
    static let largeTitle = font(Typo.sansBold, 34, .largeTitle)
    static let welcomeTitle = font(Typo.sansBold, 32, .largeTitle)
    // Title: a pushed screen's title; Hero: the hero card's title
    static let cardTitle = font(Typo.sansBold, 24, .title2)
    static let countdown = font(Typo.sansBold, 24, .title2)
    static let hero = font(Typo.sansBold, 22, .title2)
    // Title 3
    static let sheetTitle = font(Typo.sansBold, 20, .title3)
    static let heroStep = font(Typo.sansBold, 20, .title3)
    static let readerHeading = font(Typo.sansBold, 20, .title3)
    // Headline and Body
    static let summary = font(Typo.sans, 17, .body)
    static let rowTitle = font(Typo.sansSemi, 17, .headline)
    static let button = font(Typo.sansSemi, 17, .headline)
    static let sheetButton = font(Typo.sansSemi, 17, .headline)
    static let ring = font(Typo.sansBold, 17, .headline)
    static let searchField = font(Typo.sans, 17, .body)
    // Callout
    static let lede = font(Typo.sans, 16, .callout)
    static let answer = font(Typo.sans, 16, .callout)
    static let nextTitle = font(Typo.sansSemi, 16, .callout)
    static let libraryTitle = font(Typo.sansSemi, 16, .callout)
    static let readerBody = font(Typo.sans, 16, .callout)
    static let readerLead = font(Typo.sansSemi, 16, .callout)
    // Subtitle
    static let step = font(Typo.sans, 15, .subheadline)
    static let stepStrong = font(Typo.sansSemi, 15, .subheadline)
    static let link = font(Typo.sans, 15, .subheadline)
    static let value = font(Typo.sans, 15, .subheadline)
    static let chip = font(Typo.sans, 15, .subheadline)
    static let note = font(Typo.sans, 15, .subheadline)
    static let tileValue = font(Typo.sansSemi, 15, .subheadline)
    static let segment = font(Typo.sansSemi, 15, .subheadline)
    static let layerTitle = font(Typo.sansSemi, 15, .subheadline)
    // Footnote
    static let caption = font(Typo.sans, 13, .footnote)
    static let keyLabel = font(Typo.sans, 13, .footnote)
    static let layerNames = font(Typo.sans, 13, .footnote)
    // Label: mono caps
    static let eyebrow = font(Typo.monoMedium, 12, .caption)
    static let eyebrowSmall = font(Typo.monoMedium, 11, .caption)
    static let sectionLabel = font(Typo.monoMedium, 12, .caption)
    static let tileLabel = font(Typo.monoMedium, 11, .caption)
    static let monoText = font(Typo.mono, 15, .subheadline)
}

/// The corners (Round 7). A card takes the corner the system gives a grouped list's section on the running iOS (26
/// points from iOS 26, where the list also clips its rows to it; 14 before), so a card on a plain page and a section of
/// a system list are one shape. Anything inside a card, and every control, takes the inset corner.
enum Radius {
    static var card: CGFloat {
        if #available(iOS 26.0, *) { return 26 }
        return 14
    }
    static let inset: CGFloat = 12
}

/// The chevron of a row or a card that opens something: one mark, one size, one colour, everywhere.
struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Palette.fg2.opacity(0.7))
            .accessibilityHidden(true)
    }
}

/// The mark of a row that opens here, in place (Round 9: a right chevron goes somewhere, a down chevron opens here).
/// It points down while the row is closed and up while it is open. Drawn as `Chevron` is, so the two read as one family.
struct Disclosure: View {
    let open: Bool

    var body: some View {
        Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Palette.fg2.opacity(0.7))
            .rotationEffect(.degrees(open ? 180 : 0))
            .accessibilityHidden(true)
    }
}

/// A line of short parts (a count, a date, who it binds), in the one subtitle style: on one line with a dot between
/// the parts where they all fit, otherwise broken between parts, each part whole, and no line ever starts or ends with
/// a dot (Round 7: Home's countdown read "· DoW components" on a line of its own). The dot is drawn, not typed, so the
/// layout can leave it out where a line breaks; the parts are plain text, which scales and wraps as text does. VoiceOver
/// reads the parts with commas.
struct MetaLine: View {
    let parts: [String]
    /// The content's separator; kept for the call sites, which pass it. The dot between parts is drawn.
    let separator: String
    var font: Font = DS.style(.subheadline)
    var color: Color = Palette.fg2
    /// Letter spacing, and capitals, for a mono caps label set as a line of parts (an eyebrow): drawn in capitals, read
    /// as written.
    var tracking: CGFloat = 0
    var caps = false
    @ScaledMetric(relativeTo: .subheadline) private var dot: CGFloat = 2.5
    @ScaledMetric(relativeTo: .subheadline) private var gap: CGFloat = 5

    var body: some View {
        DotFlow(gap: gap, dot: dot) {
            ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                // a shape with no size of its own: the layout gives it the dot's size, or none at a line break
                if i > 0 { Circle().fill(color).accessibilityHidden(true) }
                Text(caps ? part.uppercased() : part).font(font).kerning(tracking).foregroundStyle(color)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(part)
            }
        }
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }
}

/// Lays out parts and the dots between them (part, dot, part, dot, part): left to right on one line while they fit, a
/// part that does not fit starting the next line with no dot before it. A part wider than the whole line wraps inside
/// its own width. Dots sit at the middle of their line.
struct DotFlow: Layout {
    var gap: CGFloat = 6
    var dot: CGFloat = 3

    private struct Placed { var rect: CGRect; var shown: Bool }

    private func place(_ width: CGFloat, _ subviews: Subviews) -> [Placed] {
        var out = Array(repeating: Placed(rect: .zero, shown: false), count: subviews.count)
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        var i = 0
        while i < subviews.count {
            // even indices are parts; the odd index before a part is its dot
            var size = subviews[i].sizeThatFits(.unspecified)
            let dotSize = i > 0 ? CGSize(width: dot, height: dot) : .zero
            let lead = i > 0 ? gap + dotSize.width + gap : 0
            if i > 0, x + lead + size.width > width {
                // the part starts the next line, and its dot is left out
                x = 0; y += line; line = 0
            } else if i > 0 {
                out[i - 1] = Placed(rect: CGRect(x: x + gap, y: y, width: dotSize.width, height: dotSize.height), shown: true)
                x += lead
            }
            if size.width > width {
                size = subviews[i].sizeThatFits(ProposedViewSize(width: width, height: nil))
                size.width = min(size.width, width)
            }
            out[i] = Placed(rect: CGRect(x: x, y: y, width: size.width, height: size.height), shown: true)
            x += size.width
            line = max(line, size.height)
            i += 2
        }
        // centre each shown dot on its part's first line (the part after it, which shares its line)
        for d in stride(from: 1, to: subviews.count, by: 2) where out[d].shown && d + 1 < subviews.count {
            let one = subviews[d + 1].sizeThatFits(.unspecified).height
            out[d].rect.origin.y = out[d + 1].rect.minY + (min(one, out[d + 1].rect.height) - out[d].rect.height) / 2
        }
        return out
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let placed = place(proposal.width ?? .infinity, subviews)
        return CGSize(width: placed.filter(\.shown).map(\.rect.maxX).max() ?? 0, height: placed.filter(\.shown).map(\.rect.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (sv, p) in zip(subviews, place(bounds.width, subviews)) {
            // a dot at a line break takes no room and draws nothing
            sv.place(at: CGPoint(x: bounds.minX + p.rect.minX, y: bounds.minY + p.rect.minY), proposal: p.shown ? ProposedViewSize(p.rect.size) : .zero)
        }
    }
}

/// A mono caps label: the screen's eyebrow (CHOOSE A TRAILHEAD, the trailhead's name, LAYER 3) and a card's kicker.
/// Round 7: in the secondary text colour unless it is the one label a screen sets in the accent (the eyebrow over a
/// screen's title, the hero card's label, the Next mark).
struct Eyebrow: View {
    let text: String
    var color: Color = Palette.fg2
    var small = false
    /// Letter-spaced, as most eyebrows are; the stack's layer cards set theirs untracked, as Explore.dc.html does.
    var tracked = true
    // the mockups' 0.12em and 0.08em letter spacing, scaled with the text so it stays in proportion at every size
    @ScaledMetric(relativeTo: .caption) private var spacing: CGFloat = 1.44
    @ScaledMetric(relativeTo: .caption) private var spacingSmall: CGFloat = 0.88

    var body: some View {
        // a label of parts ("PLAYBOOK · AGENTIC SECOPS") breaks between its parts when it has to, and never starts a
        // line with the dot (Round 7): the parts are those the content's dot separates
        let parts = text.components(separatedBy: "\u{00B7}").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if parts.count > 1 {
            MetaLine(parts: parts, separator: " \u{00B7} ", font: small ? DS.eyebrowSmall : DS.eyebrow, color: color,
                     tracking: tracked ? (small ? spacingSmall : spacing) : 0, caps: true)
        } else {
            // drawn in capitals, read as written: VoiceOver gets the words in their own case
            Text(text.uppercased())
                .font(small ? DS.eyebrowSmall : DS.eyebrow)
                .kerning(tracked ? (small ? spacingSmall : spacing) : 0)
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(text)
        }
    }
}

/// A mono caps label over a group (YOUR STEPS, ANSWERS, GOES WITH): the one section header, on a plain page and,
/// as ListHeader, on a system list.
struct SectionLabel: View {
    let text: String
    var tracked = true
    @ScaledMetric(relativeTo: .caption) private var spacing: CGFloat = 0.96

    /// The longest header set in mono capitals. A label of a few words reads in capitals; a long one does not ("FAMILY
    /// AC, ACCESS CONTROL: 43 CONTROLS AND ENHANCEMENTS", the fresh-eyes review), so a longer header is set in the
    /// subtitle style, in Title Case like every other title (Round 9, Ken's nit 1: Title Case whatever the length).
    static let capsLimit = 28

    var body: some View {
        if text.count > SectionLabel.capsLimit {
            Text(TitleCase.apply(text)).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        } else {
            Text(text.uppercased())
                .font(DS.sectionLabel)
                .kerning(tracked ? spacing : 0)
                .foregroundStyle(Palette.fg2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(text)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

extension View {
    /// A section's label or note on a plain page, inset to its cards' text edge, where a system list sets its own
    /// section headers (Round 7, the fresh-eyes review: plain pages had them on the cards' outer edge instead).
    func sectionInset() -> some View { padding(.horizontal, 16) }
}

/// A short text with the whole text one tap down, under the one Read More rule (ReadMore.worthIt, content release 1.0.1):
/// where the rule fails, the whole text shows and there is no control. Every such control in the app is this view.
struct ExpandableText: View {
    let short: String?
    let full: String
    var font: Font = DS.summary
    var color: Color = Palette.fg
    var lineSpacing: CGFloat = 4
    /// The control's label: Read More, or a name for what it opens (Full note, 6.15).
    var moreLabel = "Read More"
    let identifier: String
    @State private var open = false

    var body: some View {
        let collapsible = short.map { ReadMore.worthIt(shown: $0, full: full) } ?? false
        VStack(alignment: .leading, spacing: 0) {
            // the short text keeps its last two words together, so it never ends on a one-word line (Round 7)
            Text(collapsible && !open ? noOrphan(keepWhole(short ?? full)) : full).font(font).foregroundStyle(color).lineSpacing(lineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
            if collapsible {
                Button { open.toggle() } label: {
                    Text(open ? "Show Less" : moreLabel).font(DS.link).foregroundStyle(Palette.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(identifier)-more")
            }
        }
    }
}

/// A card (Round 7: the one secondary card): the card fill, a 1-point hairline and the card corner. A small tile or a
/// block inside a card passes the inset corner.
extension View {
    func card(radius: CGFloat = Radius.card, fill: Color = Palette.bg2, stroke: Color = Palette.line) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(stroke, lineWidth: 1))
    }
}

/// One stat tile: a small caps label over a one-line value (BINDS, DUE, TYPE).
struct StatTile: View {
    let label: String
    let value: String
    /// The tile opens something (build 6: the Type tile's meaning): a small mark beside its label says so.
    var opens = false
    /// What it opens is showing: the mark turns up, as every mark of a thing that opens here does.
    var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(label.uppercased()).font(DS.tileLabel).foregroundStyle(Palette.fg2)
                // Round 9: the mark of a thing that opens here (the down chevron), in place of an info glyph
                if opens { Image(systemName: "chevron.down").font(DS.tileLabel.weight(.semibold)).foregroundStyle(Palette.fg2)
                    .rotationEffect(.degrees(open ? 180 : 0)).accessibilityHidden(true) }
            }
            // one line by the row's arrangement (StatTileRow), never by a line limit, so the value scales in full
            Text(value).font(DS.tileValue).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Radius.inset)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("stat-tile-\(label.lowercased())")
    }
}

/// A row of stat tiles that sizes to its content (the nit list's rule 3): the tiles share the row by weight (the first
/// one wider, 1.6 to 1 to 1, as on the canvas) when every value then fits on one line; when they do not, each tile
/// takes at least its own width and the rest is shared; when even that is too wide, the first tile takes its own row
/// and the others share the next, and at the largest text sizes every tile takes a row. A value never wraps or truncates.
struct StatTileRow: Layout {
    var weights: [CGFloat] = [1.6, 1, 1]
    var spacing: CGFloat = 8

    private enum Arrangement { case row([CGFloat]), firstAlone, stacked }

    private func arrange(_ width: CGFloat, _ ideals: [CGFloat]) -> Arrangement {
        let n = ideals.count
        guard n > 0 else { return .stacked }
        let avail = width - spacing * CGFloat(n - 1)
        let w = (0..<n).map { weights[min($0, weights.count - 1)] }
        let total = w.reduce(0, +)
        let byWeight = w.map { avail * $0 / total }
        if zip(byWeight, ideals).allSatisfy({ $0 >= $1 - 0.5 }) { return .row(byWeight) }
        let sum = ideals.reduce(0, +)
        if sum <= avail {
            let extra = (avail - sum) / CGFloat(n)
            return .row(ideals.map { $0 + extra })
        }
        if n > 1, ideals[0] <= width, ideals.dropFirst().reduce(0, +) + spacing * CGFloat(n - 2) <= width { return .firstAlone }
        return .stacked
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +)
        let ideals = subviews.map { $0.sizeThatFits(.unspecified).width }
        return CGSize(width: width, height: frames(width, ideals, subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let ideals = subviews.map { $0.sizeThatFits(.unspecified).width }
        for (sv, f) in zip(subviews, frames(bounds.width, ideals, subviews)) {
            sv.place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }

    private func frames(_ width: CGFloat, _ ideals: [CGFloat], _ subviews: Subviews) -> [CGRect] {
        func height(_ i: Int, _ w: CGFloat) -> CGFloat { subviews[i].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
        switch arrange(width, ideals) {
        case .row(let widths):
            let h = (0..<subviews.count).map { height($0, widths[$0]) }.max() ?? 0
            var x: CGFloat = 0
            return widths.map { w in defer { x += w + spacing }; return CGRect(x: x, y: 0, width: w, height: h) }
        case .firstAlone:
            let h0 = height(0, width)
            let rest = subviews.count - 1
            let w = (width - spacing * CGFloat(rest - 1)) / CGFloat(rest)
            let h1 = (1..<subviews.count).map { height($0, w) }.max() ?? 0
            return [CGRect(x: 0, y: 0, width: width, height: h0)]
                + (0..<rest).map { CGRect(x: CGFloat($0) * (w + spacing), y: h0 + spacing, width: w, height: h1) }
        case .stacked:
            var y: CGFloat = 0
            return (0..<subviews.count).map { i in
                let h = height(i, width)
                defer { y += h + spacing }
                return CGRect(x: 0, y: y, width: width, height: h)
            }
        }
    }
}

/// A pill: a short name that opens what it names (GOES WITH, a step's entries).
struct Pill: View {
    let text: String

    var body: some View {
        // drawn at the mockup's height, tapped across 44 points: the target reaches past the drawn capsule
        Text(text)
            .font(DS.chip)
            .foregroundStyle(Palette.fg)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.bg3, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.line, lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// A row of chips that scrolls sideways (Round 7, rule 5: anything cut off shows that it scrolls). No chip is ever
/// cut or faded across its own name (Round 7b, Ken's ruling): the row shows the chips that fit whole. A chip the row
/// cannot show whole is told so (its builder's second argument) and draws nothing, neither its words nor its outline
/// nor its fill (Round 8, Ken's ruling of 1 December 2026: an outline with no words read as a chip that had not
/// loaded), and takes no tap until it has come into view, when it fades in; VoiceOver still reaches it by its label.
/// So between the last whole chip and the row's end there is the ground and nothing else. The row comes to rest on a
/// chip's leading edge, so that holds at every resting place. A row may end in a chip that does not scroll (Home's
/// "All 19"), the plain way to the rest and the sign that the row is a part of more. The row keeps to its container's
/// inset: let out past it with a negative padding, or under a mask, the scroll view no longer scrolled to a chip that
/// a UI test asked for. (A drawn mark at the edge was tried and read as a stray bracket: the fresh-eyes review.)
struct ChipRow<Item: Identifiable, Chip: View, End: View>: View {
    /// The colour under the row: the card's fill, or the page's.
    var ground: Color = Palette.bg2
    /// The scrolling row's accessibility identifier. It is set here, on the scroll view: set on the whole row from
    /// outside, it replaced the identifier of the chip at the row's end.
    var name: String?
    let items: [Item]
    /// A chip, and whether it shows: false while the row cannot show the chip whole.
    @ViewBuilder var chip: (Item, Bool) -> Chip
    /// A chip pinned at the row's end, clear of the scrolling ones.
    @ViewBuilder var end: End
    /// Each chip's frame in the row's content, by its place in the row.
    @State private var frames: [Int: CGRect] = [:]
    @State private var room: CGFloat = 0
    @State private var offset: CGFloat = 0
    @State private var lead: Item.ID?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Between two chips.
    private let gap: CGFloat = 8
    /// The row's own edge, kept clear of a whole chip while more follow, so the fade never touches one.
    private let edge: CGFloat = 12

    var body: some View {
        // at the accessibility sizes one chip can be wider than the row: the chips wrap onto lines instead, all in view
        if typeSize.isAccessibilitySize {
            FlowLayout(spacing: gap) { ForEach(items) { chip($0, true) }; end }
        } else {
            HStack(spacing: gap) {
                row
                end
            }
        }
    }

    /// The last chip the row shows whole at this place in its scroll: the last one that ends inside the row, clear of
    /// the row's edge unless it is the last chip of all. Nil until the row is measured, or when no chip ends in it.
    private var lastWhole: Int? {
        guard room > 0, frames.count == items.count, !items.isEmpty else { return nil }
        let final = items.count - 1
        return (0...final).last { i in
            guard let f = frames[i] else { return false }
            return f.maxX <= offset + room - (i == final ? 0 : edge) + 0.5
        }
    }

    /// The room after the last chip that lets the row rest with a chip on its leading edge at its far end too: the
    /// content ends one row's width after the first chip from which all the rest fit.
    private var tail: CGFloat {
        guard let far = stops.last, let end = frames[items.count - 1]?.maxX, end - far <= room + 0.5 else { return 0 }
        return max(0, far + room - end)
    }

    /// Where the row may rest: each chip's leading edge, up to the first chip from which all the rest fit.
    private var stops: [CGFloat] {
        guard room > 0, frames.count == items.count, let end = frames[items.count - 1]?.maxX else { return [] }
        let all = (0..<items.count).compactMap { frames[$0]?.minX }
        guard let far = all.first(where: { end - $0 <= room + 0.5 }) else { return all }
        return all.filter { $0 <= far }
    }

    private var row: some View {
        let last = lastWhole
        // chips follow the last whole one: the row's edge is soft
        let cut: CGFloat? = last.flatMap { $0 < items.count - 1 ? frames[$0]?.maxX : nil }
        // until the row is measured no chip is drawn, so none shows for a moment and then goes; once it is, a chip
        // shows if the row holds it whole (or if no chip fits, when the first one wraps inside the row)
        let measured = room > 0 && frames.count == items.count
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: gap) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                    chip(item, measured && (last.map { i <= $0 } ?? true))
                        // a chip wider than the row wraps its words; it is never cut
                        .frame(maxWidth: room > 0 ? room : nil, alignment: .leading)
                        .allowsHitTesting(last.map { i <= $0 } ?? true)
                        .background(GeometryReader { g in Color.clear.preference(key: ChipFrames.self, value: [i: g.frame(in: .named(ChipFrames.space))]) })
                }
            }
            .scrollTargetLayout()
            .coordinateSpace(name: ChipFrames.space)
            // a chip fades in as it comes whole into view, and out as it leaves
            .animation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.15), value: measured ? last : -1)
        }
        .accessibilityIdentifier(name ?? "")
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.trailing, tail, for: .scrollContent)
        .onPreferenceChange(ChipFrames.self) { frames = $0 }
        .background(GeometryReader { g in Color.clear.onAppear { room = g.size.width }.onChange(of: g.size.width) { _, w in room = w } })
        .trackingOffset($offset, lead: $lead, stops: stops) { id in items.firstIndex { $0.id == id }.flatMap { frames[$0]?.minX } }
        .overlay(alignment: .trailing) {
            if cut != nil {
                // the row's own edge, soft while more chips follow: a chip on its way out fades under it
                LinearGradient(colors: [ground.opacity(0), ground], startPoint: .leading, endPoint: .trailing).frame(width: edge)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// The view, or its room alone: a chip's words while the row cannot show the chip whole. What is not shown is
    /// not drawn, so nothing reads it as text.
    @ViewBuilder func shown(_ on: Bool) -> some View {
        if on { self } else { hidden() }
    }
}

private struct ChipFrames: PreferenceKey {
    static let space = "chip-row"
    static let defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) { value.merge(nextValue()) { $1 } }
}

private extension View {
    /// How far a sideways scroll view has scrolled. From iOS 18 the scroll view says so itself; before that it is the
    /// leading edge of the chip the row rests on.
    @ViewBuilder func trackingOffset<ID: Hashable>(_ offset: Binding<CGFloat>, lead: Binding<ID?>, stops: [CGFloat], minX: @escaping (ID) -> CGFloat?) -> some View {
        if #available(iOS 18.0, *) {
            modifier(ChipScroll(offset: offset, stops: stops))
        } else {
            scrollPosition(id: lead).onChange(of: lead.wrappedValue) { _, id in offset.wrappedValue = id.flatMap(minX) ?? 0 }
        }
    }
}

/// Reads how far the chip row has scrolled, and settles it. A finger's scroll already comes to rest on a chip's
/// leading edge. A scroll that something else made (VoiceOver bringing a chip into view, a test) can stop anywhere,
/// so once it is still the row moves on to the next resting place: the chip that was brought into view stays in view,
/// and no chip is left cut by the row's leading edge.
@available(iOS 18.0, *)
private struct ChipScroll: ViewModifier {
    @Binding var offset: CGFloat
    let stops: [CGFloat]
    @State private var position = ScrollPosition(edge: .leading)

    func body(content: _ViewModifier_Content<ChipScroll>) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: CGFloat.self) { g in (g.contentOffset.x * 2).rounded() / 2 } action: { _, x in offset = x }
            .onScrollPhaseChange { _, phase in
                guard phase == .idle, let far = stops.last else { return }
                let rest = stops.first { $0 >= offset - 1 } ?? far
                guard abs(rest - offset) > 1 else { return }
                withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.2)) { position.scrollTo(x: rest) }
            }
    }
}

/// Wraps its children onto as many lines as they need, left to right.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// The space between lines; the spacing between items where none is given.
    var lineSpacing: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = layout(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.map(\.maxX).max() ?? 0, height: rows.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (sv, f) in zip(subviews, layout(bounds.width, subviews)) {
            sv.place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }

    private func layout(_ width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var out: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for sv in subviews {
            var s = sv.sizeThatFits(.unspecified)
            s.width = min(s.width, width)
            if x > 0 && x + s.width > width { x = 0; y += line + (lineSpacing ?? spacing); line = 0 }
            if s.width == width { s.height = sv.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
            out.append(CGRect(x: x, y: y, width: s.width, height: s.height))
            x += s.width + spacing
            line = max(line, s.height)
        }
        return out
    }
}

/// The progress ring: a track in the line colour and the done share in the section colour, starting at the top,
/// with the count inside.
struct ProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 64
    var lineWidth: CGFloat = 6
    @ScaledMetric(relativeTo: .headline) private var scale: CGFloat = 1

    var body: some View {
        let side = size * min(scale, 1.6)
        ZStack {
            Circle().stroke(Palette.line, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                .stroke(Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(done)/\(total)").font(DS.ring).foregroundStyle(Palette.fg).minimumScaleFactor(0.6).lineLimit(1)
                .padding(lineWidth)
        }
        .padding(lineWidth / 2)
        .frame(width: side, height: side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) steps done")
    }
}

/// The primary button: the Framework Maps accent with its label colour, 52 points tall at the default size.
struct PrimaryButtonStyle: ButtonStyle {
    static let widest: CGFloat = 440
    var minHeight: CGFloat = 52
    var font: Font = DS.button

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(font)
            .foregroundStyle(Palette.onAccent)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            // the phone's full width, and no wider than a button reads as one in the iPad's column, where it keeps to the
            // text's leading edge
            .frame(maxWidth: PrimaryButtonStyle.widest, minHeight: minHeight)
            .background(Palette.accent, in: RoundedRectangle(cornerRadius: Radius.inset, style: .continuous))
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// A round 44-point control on the surface colour: back, share.
struct CircleIconLabel: View {
    let icon: IconName
    // the symbol grows with the text (R4), and the circle with it from 44 points to at most 60; past that, a long press
    // shows the control in the large content viewer, as the system's bar buttons do
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44

    var body: some View {
        let d = min(max(side, 44), 60)
        let glyph = 20 * d / 44
        IconShape(paths: icon.paths)
            .stroke(Palette.fg, style: StrokeStyle(lineWidth: 2 * glyph / 24, lineCap: .round, lineJoin: .round))
            .frame(width: glyph, height: glyph)
            .accessibilityHidden(true)
            .frame(width: d, height: d)
            .background(Palette.bg2, in: Circle())
            .overlay(Circle().strokeBorder(Palette.line, lineWidth: 1))
            .contentShape(Circle())
            .accessibilityShowsLargeContentViewer()
    }
}

/// The bottom sheet as the Sources mockup draws it: the page colour (build 6, so the cards in it read as an inset-grouped
/// list's sections; the surface colour until then), 22-point top corners, a short handle, sized to
/// its content up to the full height (then it scrolls). The height is measured once, when the sheet opens: a sheet that
/// followed its content as the text size changed would chase its own layout, so a later change scrolls instead.
struct BottomSheet<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 400
    @State private var measured = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Capsule().fill(Palette.lineStrong).frame(width: 40, height: 5).frame(maxWidth: .infinity).padding(.top, 10)
                    .accessibilityHidden(true)
                content
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            // the reading column, centred where a sheet is wider than it (the iPad's page-sized sheets, Round 8)
            .frame(maxWidth: LxListSurface.page, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(GeometryReader { g in Color.clear.preference(key: SheetHeight.self, value: g.size.height) })
        }
        .accessibilityIdentifier("sheet")
        .onPreferenceChange(SheetHeight.self) { h in
            guard !measured, h > 0 else { return }
            height = h
            measured = true
        }
        .presentationDetents([.height(height), .large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(22)
        .presentationBackground(Palette.bg)
    }
}

extension View {
    /// A sheet that opens tall on the iPad too (Round 8): the system's form sheet there is short, and cut the story
    /// of the name after its photo and the trailheads after the fifth. A page-sized sheet shows all of both. On a
    /// phone, and before iOS 18, the sheet is as it was.
    @ViewBuilder func tallOnPad() -> some View {
        if #available(iOS 18.0, *) { presentationSizing(.page) } else { self }
    }
}

/// The measured height of a bottom sheet's content.
private struct SheetHeight: PreferenceKey {
    static let defaultValue: CGFloat = 400
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Short text that never ends on a one-word line (nit 2, R4): its last two words are kept together, when they are short
/// enough to wrap as one (24 characters or fewer).
func noOrphan(_ s: String) -> String {
    guard let last = s.range(of: " ", options: .backwards) else { return s }
    let start = s[..<last.lowerBound].range(of: " ", options: .backwards)?.upperBound ?? s.startIndex
    guard s.distance(from: start, to: s.endIndex) <= 24 else { return s }
    return s.replacingCharacters(in: last, with: "\u{00A0}")
}

/// A short line with what follows its comma kept whole ("47 elements in 8 frameworks, and 1 more as a whole"), so where
/// it wraps it breaks at the comma and never inside the second phrase (Round 8).
func wholeAfterComma(_ s: String) -> String { wholeAfter(", ", s) }

/// The same after any mark: a heading's count kept with its noun after the colon ("Family AC, Access Control: 43 controls").
func wholeAfter(_ mark: String, _ s: String) -> String {
    guard let at = s.range(of: mark, options: .backwards) else { return s }
    return s[..<at.upperBound] + unbroken(String(s[at.upperBound...]))
}

/// A date as one unbreakable run ("9 Sep 2026"), for the lines the app composes: a date never splits across lines.
func unbroken(_ date: String) -> String { date.replacingOccurrences(of: " ", with: "\u{00A0}") }

/// Parts joined by the content's separator (" · "), each part kept whole and each dot kept with the part after it, so a
/// line breaks only before a dot and never ends on one (R5, item 23).
/// Round 4: a part too long for one line (an edition such as "ISO/IEC 27001:2022, edition 3, with Amendment 1:2024")
/// breaks at its spaces, with its designations and dates kept whole, rather than at its slash.
func dotted(_ parts: [String], separator: String) -> String {
    parts.map { $0.count <= 32 ? joinSlashes(unbroken($0)) : keepWhole($0) }
        .joined(separator: " " + separator.trimmingCharacters(in: .whitespaces) + "\u{00A0}")
}

/// A name joined by a slash ("ISO/IEC") never breaks at it (Round 4): a word joiner follows a slash between two
/// capitalized names. It is invisible and VoiceOver passes over it.
func joinSlashes(_ s: String) -> String {
    s.replacingOccurrences(of: #"(?<=[A-Z]{2})/(?=[A-Z]{2})"#, with: "/\u{2060}", options: .regularExpression)
}

/// A short title with each designation kept whole ("SP 800-207", "EO 14028", "CSF 2.0"): the space between a capitalized
/// designation and its number does not break, so a line never ends on "SP".
func keepDesignations(_ s: String) -> String {
    joinSlashes(s.replacingOccurrences(of: #"\b([A-Z]{2,}) (?=\d)"#, with: "$1\u{00A0}", options: .regularExpression))
}

/// Short text as the content's layout check lays it out (tools/validate.py, keep_whole): each designation kept whole
/// with its number, and each date on one line, so the line breaks the check measured are the ones a reader sees.
func keepWhole(_ s: String) -> String {
    keepDesignations(s).replacingOccurrences(of: #"\b(\d{1,2}) (January|February|March|April|May|June|July|August|September|October|November|December) (\d{4})\b"#,
                                             with: "$1\u{00A0}$2\u{00A0}$3", options: .regularExpression)
}

/// The faint grid on the welcome screen's ground, dark theme only (hub/DESIGN.md: --grid).
struct GridGround: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Palette.bg.overlay {
            if scheme == .dark {
                Canvas { ctx, size in
                    var p = Path()
                    stride(from: 0, through: size.width, by: 28).forEach { p.addRect(CGRect(x: $0, y: 0, width: 1, height: size.height)) }
                    stride(from: 0, through: size.height, by: 28).forEach { p.addRect(CGRect(x: 0, y: $0, width: size.width, height: 1)) }
                    ctx.fill(p, with: .color(Palette.accent.opacity(0.05)))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// A list row: an optional leading icon, a title and an optional line under it, and a chevron, on a card; at least 44
/// points tall. The door cards on the welcome screen and the Library's rows are list rows.
struct ListRow: View {
    let title: String
    var subtitle: String?
    var icon: IconName?
    var highlighted = false
    /// What the row's trailing edge shows: the chevron of a row that opens a screen, a check on the one chosen among
    /// rows that choose, or nothing (Round 9: a row that chooses carries no chevron).
    enum Mark { case chevron, chosen, none }
    var mark: Mark = .chevron
    /// A short value beside the title (the Welcome screen's step count, content release 1.0.1).
    var detail: String?
    /// The row's top and bottom inset: the Welcome screen's are tighter since its rows carry who each trailhead is for.
    var verticalPadding: CGFloat = 16
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            // at the accessibility sizes the icon and the chevron share a line above the words, and the value goes under
            // the title, so the title has the card's whole width (build 6: beside the icon and the step count, a
            // trailhead's name broke inside its words on a 390-point phone)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    if let icon { IconTile(icon: icon) }
                    Spacer()
                    trailing
                }
                Text(title).font(DS.rowTitle).foregroundStyle(Palette.fg)
                if let subtitle { Text(subtitle).font(DS.caption).foregroundStyle(Palette.fg2) }
                if let detail { Text(detail).font(DS.caption).foregroundStyle(Palette.fg2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, verticalPadding)
            .card(stroke: highlighted ? Palette.accent : Palette.line)
            .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        } else {
            standard
        }
    }

    @ViewBuilder private var trailing: some View {
        switch mark {
        case .chevron: Chevron()
        case .chosen: Image(systemName: "checkmark").font(.footnote.weight(.semibold)).foregroundStyle(Palette.accent).accessibilityHidden(true)
        case .none: EmptyView()
        }
    }

    private var standard: some View {
        HStack(spacing: 12) {
            if let icon { IconTile(icon: icon) }
            // the title has the row's width to itself, and the value is always the line under the subtitle (Round 7:
            // beside the title it broke "Department of War Component" in two on every phone; joined to the subtitle it
            // sat on that line in some rows and under it in others)
            VStack(alignment: .leading, spacing: 2) {
                Text(noOrphan(title)).font(DS.rowTitle).foregroundStyle(Palette.fg).accessibilityLabel(title)
                if let subtitle { Text(subtitle).font(DS.caption).foregroundStyle(Palette.fg2) }
                if let detail { Text(detail).font(DS.caption).foregroundStyle(Palette.fg2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, verticalPadding)
        .frame(minHeight: 44)
        .card(stroke: highlighted ? Palette.accent : Palette.line)
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// A screen's header: an eyebrow over a large title, with an optional control at the trailing edge (Change).
struct ScreenHeader<Trailing: View>: View {
    var eyebrow: String?
    let title: String
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // the eyebrow has the row's whole width (Round 7: beside the control "DEPARTMENT OF WAR COMPONENT" broke in two
        // with half the row free); at the accessibility sizes the control goes under the title
        VStack(alignment: .leading, spacing: 4) {
            if let eyebrow { Eyebrow(text: eyebrow) }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            layout {
                Text(title).font(DS.largeTitle).foregroundStyle(Palette.fg).accessibilityAddTraits(.isHeader)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 12) }
                trailing
            }
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String) {
        self.init(eyebrow: eyebrow, title: title) { EmptyView() }
    }
}

// MARK: the scale by text style, cards, tiles and rows

extension DS {
    /// The scale by Dynamic Type text style (Round 7): IBM Plex Sans at the system's own size for the style, so a screen
    /// names a role (headline, body, subheadline, footnote) and gets the one face. Until Round 7 this returned the
    /// system's face, and Home set its card titles in one family under a tagline in the other.
    static func style(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        let strong = weight == .semibold || weight == .bold || weight == .heavy
        switch style {
        case .largeTitle: return font(Typo.sansBold, 34, .largeTitle)
        case .title: return font(Typo.sansBold, 28, .title)
        case .title2: return font(Typo.sansBold, 22, .title2)
        case .title3: return font(Typo.sansBold, 20, .title3)
        case .headline: return font(Typo.sansSemi, 17, .headline)
        case .body: return font(strong ? Typo.sansSemi : Typo.sans, 17, .body)
        case .callout: return font(strong ? Typo.sansSemi : Typo.sans, 16, .callout)
        case .subheadline: return font(strong ? Typo.sansSemi : Typo.sans, 15, .subheadline)
        case .footnote: return font(strong ? Typo.sansSemi : Typo.sans, 13, .footnote)
        case .caption: return font(strong ? Typo.sansSemi : Typo.sans, 12, .caption)
        default: return font(strong ? Typo.sansSemi : Typo.sans, 12, .caption)
        }
    }
}

/// The one card style (Round 7): the card fill, a hairline and the card corner, with 16 points inside. The hero, at
/// most one a screen, adds a light wash of the accent and the accent in its hairline. The wash is light enough (7%)
/// that the accent, the secondary text and the text all keep 4.5:1 on it in light and dark, and it is flat, not a
/// gradient: under several lines of small text a gradient gives the accessibility audit a ground of many near-equal
/// shades, and it reported text that measures 7:1 from the simulator's pixels as failing.
struct LxCard: ViewModifier {
    var hero = false
    /// The space inside the card: 16 points, or less up and down where a card is one compact row.
    var vertical: CGFloat = 16
    var radius: CGFloat = Radius.card
    @Environment(\.colorScheme) private var scheme

    // the modifier's content type spelled out: the app's own Content (the content model) shadows the protocol's name
    func body(content: _ViewModifier_Content<LxCard>) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, vertical)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                ZStack {
                    shape.fill(Palette.bg2)
                    if hero {
                        // on the dial the hero takes a light wash of the accent; on paper a wash of the olive greys the
                        // card beside the white ones and it recedes (the fresh-eyes review), so there it stays white
                        // under a firmer edge
                        if scheme == .dark { shape.fill(Palette.accent.opacity(0.07)) }
                        // a whole number of points, so the edge is the same weight on the corners as on the straights
                        shape.strokeBorder(Palette.accent.opacity(scheme == .dark ? 0.45 : 0.6), lineWidth: scheme == .dark ? 1 : 2)
                    } else {
                        shape.strokeBorder(Palette.line, lineWidth: 1)
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    /// The one card style (LxCard): secondary by default, the hero where the screen has one.
    func lxCard(hero: Bool = false, vertical: CGFloat = 16, radius: CGFloat = Radius.card) -> some View {
        modifier(LxCard(hero: hero, vertical: vertical, radius: radius))
    }
}

/// A glyph tile (Round 7): an SF Symbol in the text colour on the inset surface, 32 points and growing with the text to
/// 44. A section, a reference row and a framework are each told apart by the symbol and the name beside it, never by a
/// colour of their own. The hero's tile is the accent.
struct IconTile: View {
    var symbol: String = ""
    /// One of the app's own line icons in the tile instead of an SF Symbol: a section that has a tab wears the tab's
    /// icon, so Home's card and the tab bar show one glyph for one thing (the fresh-eyes review).
    var icon: IconName?
    var prominent = false
    var base: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        let side = min(base * scale, max(44, base))
        Group {
            if let icon {
                IconShape(paths: icon.paths)
                    .stroke(prominent ? Palette.onAccent : Palette.fg, style: StrokeStyle(lineWidth: 2 * side / 32 * 18 / 24, lineCap: .round, lineJoin: .round))
                    .frame(width: side * 18 / 32, height: side * 18 / 32)
            } else {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(prominent ? Palette.onAccent : Palette.fg)
            }
        }
            .frame(width: side, height: side)
            .background(prominent ? Palette.accent : Palette.bg3, in: RoundedRectangle(cornerRadius: side * 0.26, style: .continuous))
            .overlay {
                if !prominent { RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).strokeBorder(Palette.line, lineWidth: 1) }
            }
            .accessibilityHidden(true)
    }
}

/// The SF Symbols of the sections and the reference rows, each on the deployment target (iOS 17).
enum RowIcon {
    static let glossary = "character.book.closed.fill"
    static let sources = "checkmark.seal.fill"
    static let matrix = "square.grid.3x3.fill"
    static let aiColumn = "cpu"
    static let adversary = "exclamationmark.shield.fill"
    static let widget = "timer"
    static let frameworks = "square.stack.3d.up.fill"
    static let maps = "signpost.right.fill"
    static let guide = "map.fill"
    static let playbook = "star.fill"
    static let story = "location.north.circle.fill"
    static let about = "info.circle.fill"

    /// The five layers, top to bottom: outcomes, definition, target state, controls, verification.
    static func layer(_ order: Int) -> String {
        switch order {
        case 1: return "target"
        case 2: return "book.closed.fill"
        case 3: return "chart.bar.fill"
        case 4: return "slider.horizontal.3"
        default: return "checkmark.shield.fill"
        }
    }
}

/// A sheet's header (Round 9): its title and Done. Side by side at the standard sizes; at the accessibility sizes Done
/// takes a line of its own above the title, so the title has the sheet's width ("Where This Comes From" set one word
/// to a line beside Done at the largest size).
struct SheetHeader: View {
    let title: String
    let doneId: String
    let done: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                HStack { Spacer(); button }
                heading
            }
        } else {
            HStack(alignment: .firstTextBaseline) { heading; Spacer(); button }
        }
    }

    private var heading: some View {
        Text(title).font(DS.style(.title3)).foregroundStyle(Palette.fg)
            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    private var button: some View {
        Button(action: done) {
            Text("Done").font(DS.style(.body)).foregroundStyle(Palette.accent).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(doneId)
    }
}

/// A jump says where it went (Round 9). A chip or a text action that scrolls the page moved nothing VoiceOver could
/// hear: the page slid and the focus stayed on the control. The place is announced once the scroll has settled.
@MainActor enum Spoken {
    static func arrived(_ place: String) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { AccessibilityNotification.Announcement(place).post() }
    }
}

/// The PDF tag (content release 1.0.1, Ken's ruling of 5 November 2026): beside every link that opens a PDF, as on the
/// website. The links still open in the in-app viewer (SFSafariViewController).
struct PDFTag: View {
    var body: some View {
        Text("PDF")
            .font(DS.eyebrowSmall)
            .foregroundStyle(Palette.fg2)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Palette.lineStrong, lineWidth: 1))
            .accessibilityLabel("PDF")
    }
}

/// A system list section's header (Round 7): the one mono caps section label, as SectionLabel draws it on a plain page.
/// VoiceOver reads the words as written.
struct ListHeader: View {
    let text: String
    init(_ text: String) { self.text = text }
    @ScaledMetric(relativeTo: .caption) private var spacing: CGFloat = 0.96

    var body: some View {
        // a label in mono capitals; a longer header in Title Case, in the subtitle style (SectionLabel.capsLimit)
        if text.count > SectionLabel.capsLimit {
            Text(TitleCase.apply(text)).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
        } else {
            Text(text.uppercased()).font(DS.sectionLabel).kerning(spacing).foregroundStyle(Palette.fg2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(text)
        }
    }
}

/// A list section's footer, or a note under a header: the footnote style in the secondary text colour (the system's
/// secondary label on the app's ground falls just short of 4.5:1, which the accessibility audit holds to).
struct ListNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View { Text(text).font(DS.style(.footnote)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true) }
}

/// A list row: a glyph tile, the title, an optional line under it, and a value at the trailing edge; at the
/// accessibility sizes the value moves under the title, so a long word never breaks.
struct TileRow: View {
    let icon: String
    let title: String
    /// The one subtitle style under the title: a layer's short question on the stack, a row's status.
    var subtitle: String?
    /// A count or a fact on a line of its own under the subtitle (the stack's "2 frameworks"): where a row's title is
    /// long, a value beside it would squeeze the title into a narrow column, so it goes under instead (Round 7).
    var detail: String?
    /// A short mark under that, in the accent (On your path).
    var note: String?
    /// A short value at the trailing edge, for rows whose titles are short (Glossary, 106 terms). It sits beside the
    /// words only where the title and the subtitle each fit on one line beside it; otherwise it goes under them.
    var value: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // at the accessibility sizes the tile sits above the words, which keep the row's width, so a long word never
        // breaks inside itself (Round 7: "Communicati-on" beside the tile)
        (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))) {
            IconTile(symbol: icon)
            if let value, !typeSize.isAccessibilitySize {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 12) {
                        words(oneLine: true)
                        Spacer(minLength: 0)
                        Text(value).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2).fixedSize()
                    }
                    words(oneLine: false, under: value)
                }
            } else {
                words(oneLine: false, under: value)
            }
        }
    }

    private func words(oneLine: Bool, under: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(DS.style(.body)).foregroundStyle(Palette.fg).fixedSize(horizontal: oneLine, vertical: true)
            if let subtitle {
                Text(subtitle).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2).fixedSize(horizontal: oneLine, vertical: true)
            }
            if let detail { Text(detail).font(DS.style(.footnote)).foregroundStyle(Palette.fg2).fixedSize(horizontal: oneLine, vertical: true) }
            if let note { Text(note).font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.accent).fixedSize(horizontal: oneLine, vertical: true) }
            if let under { Text(under).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: oneLine ? nil : .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }
}
