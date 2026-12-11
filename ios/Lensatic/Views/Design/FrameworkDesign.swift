import SwiftUI

// The framework navigator's own pieces (Lensatic 2.0, Round 1; the direction called Bearing), on the design pass's one
// system (Round 7): a framework's symbol on a glyph tile, the three card facts, the stack glyph that shows where it
// sits, and the countdown, drawn as a bearing on the compass. A framework is told apart by its symbol and its name;
// its colour from the content is no longer drawn (19 of them down one list read as a rainbow).

/// A framework's symbol on a glyph tile.
struct FrameworkTile: View {
    let framework: Framework
    var base: CGFloat = 32

    var body: some View { IconTile(symbol: framework.symbol, base: base) }
}

/// Where a framework sits, as a glyph: the stack's five layers as bars, top to bottom, with the ones it sits on in the
/// text colour, and the columns beside them (the AI column, and the adversary column for the knowledge bases). The words are
/// in the card's accessibility label and on the detail screen.
struct StackGlyph: View {
    @Environment(AppModel.self) private var model
    let framework: Framework
    var width: CGFloat = 30
    @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1

    var body: some View {
        let layers = model.store.content.layers.filter { !$0.isColumn }.sorted { $0.order < $1.order }
        let on = Set(framework.sits.layers)
        let inColumn = model.store.content.layers.contains { $0.isColumn && on.contains($0.id) } || !framework.compliance
        let w = width * min(scale, 1.6), bar = w * 0.13, gap = w * 0.07
        HStack(alignment: .center, spacing: gap) {
            VStack(spacing: gap) {
                ForEach(layers, id: \.id) { layer in
                    RoundedRectangle(cornerRadius: bar / 2, style: .continuous)
                        .fill(on.contains(layer.id) ? Palette.fg : Palette.lineStrong.opacity(0.55))
                        .frame(width: w * 0.72, height: bar)
                }
            }
            RoundedRectangle(cornerRadius: bar / 2, style: .continuous)
                .fill(inColumn ? Palette.fg : Palette.lineStrong.opacity(0.55))
                .frame(width: bar, height: bar * CGFloat(layers.count) + gap * CGFloat(max(layers.count - 1, 0)))
        }
        .accessibilityHidden(true)
    }
}

extension AppModel {
    /// Where a framework sits, in words: "Layer 4, Controls", "Layers 1, 4 and 5", "AI column", "Adversary column".
    func sitsLabel(_ f: Framework) -> String {
        let all = store.content.layers
        let on = f.sits.layers.compactMap { id in all.first { $0.id == id } }.sorted { $0.order < $1.order }
        let rows = on.filter { !$0.isColumn }, columns = on.filter(\.isColumn)
        var parts: [String] = []
        if rows.count == 1, let l = rows.first {
            parts.append("\(store.label("layer")) \(l.order), \(l.shortName)")
        } else if rows.count > 1 {
            let n = rows.map { String($0.order) }
            parts.append("\(frameworks.label("layers")) \(n.dropLast().joined(separator: ", ")) and \(n.last ?? "")")
        }
        parts += columns.map(\.name)
        if !f.compliance { parts.append(frameworks.label("adversaryColumn")) }
        // a place's name, in Title Case wherever it shows (Round 9): the card, the fact row, a comparison
        return TitleCase.apply(parts.joined(separator: ", "))
    }

    /// The short form for a chip: "L4", "L1 · L4 · L5", "AI", "ADV".
    func sitsShort(_ f: Framework) -> String {
        let all = store.content.layers
        let on = f.sits.layers.compactMap { id in all.first { $0.id == id } }.sorted { $0.order < $1.order }
        var parts = on.filter { !$0.isColumn }.map { "L\($0.order)" }
        if on.contains(where: \.isColumn) { parts.append(frameworks.label("aiShort")) }
        if !f.compliance { parts.append(frameworks.label("adversaryShort")) }
        return parts.joined(separator: " ")
    }
}

/// The countdown as a bearing: the days left on a compass dial whose arc, in the accent, runs down as the day comes.
/// On Home, on a framework's screen and, in its one-line form, on a card.
struct CountdownDial: View {
    let days: Int
    var base: CGFloat = 60
    @ScaledMetric(relativeTo: .title2) private var scale: CGFloat = 1

    /// The arc shows the share of the last two years still to run: full at 730 days or more, empty on the day.
    static func share(_ days: Int) -> Double { min(max(Double(days) / 730, 0), 1) }

    var body: some View {
        let side = base * min(scale, 1.5), line = side * 0.085
        ZStack {
            Circle().stroke(Palette.line, lineWidth: line)
            Circle().trim(from: 0, to: CountdownDial.share(days))
                .stroke(Palette.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // the compass's north and south ticks; east and west are left clear for the number
            ForEach(0..<2, id: \.self) { i in
                Capsule().fill(Palette.lineStrong).frame(width: line * 0.45, height: side * 0.07)
                    .offset(y: -side * 0.5 + line * 1.8).rotationEffect(.degrees(Double(i) * 180))
            }
            Text("\(days)").font(DS.dial).foregroundStyle(Palette.fg).minimumScaleFactor(0.5).lineLimit(1)
                .padding(.horizontal, line * 1.6)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// The countdown card (Round 7: a secondary card in the one anatomy): the dial where a glyph tile would be, what is due
/// as the title, and the count, the day and who it binds as the subtitle, on one line where they fit and otherwise
/// broken between parts with no dot at the start of a line. Who it binds is never dropped, since without it a stranger
/// cannot tell whose deadline this is (Round 3, the fresh-eyes review, P1-1). At the accessibility sizes the dial sits
/// above the words. One control when it opens something.
struct CountdownCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let deadline: DatedDeadline
    let days: Int
    var chevron = false
    /// Fills the height it is given (beside a taller card on the iPad).
    var tall = false
    /// Home on a phone: a smaller dial and a tighter card, so the secondary cards share the first screen.
    var compact = false

    var body: some View {
        let L = model.frameworks
        let stacked = typeSize.isAccessibilitySize
        (stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))) {
            CountdownDial(days: days, base: compact ? 48 : 60)
            VStack(alignment: .leading, spacing: 2) {
                Text(TitleCase.apply(deadline.label)).font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                // Round 8: the dial holds the number, so the line does not say it again: "days to 30 Sep 2027"
                MetaLine(parts: CountdownCard.line(deadline, days: days, labels: L), separator: model.store.label("metaSeparator"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            if chevron, !stacked { Chevron() }
        }
        .frame(maxHeight: tall ? .infinity : nil, alignment: .leading)
        .lxCard(vertical: compact ? 12 : 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CountdownCard.spoken(deadline, days: days, labels: L))
    }

    /// Beside the dial: "days to 30 Sep 2027" (or "day to", or "Due today" and the date), then who it binds.
    static func line(_ d: DatedDeadline, days: Int, labels L: FrameworkLibrary) -> [String] {
        let date = Rules.formatDate(d.date)
        guard days != 0 else { return [L.label("dueToday"), date, d.binds] }
        return [L.label(days == 1 ? "dayTo" : "daysTo").replacingOccurrences(of: "{date}", with: unbroken(date)), d.binds]
    }

    /// "320 days", "1 day", or "Due today".
    static func count(_ days: Int, labels L: FrameworkLibrary) -> String {
        days == 0 ? L.label("dueToday") : "\(days) \(days == 1 ? L.label("day") : L.label("days"))"
    }

    static func spoken(_ d: DatedDeadline, days: Int, labels L: FrameworkLibrary) -> String {
        "\(count(days, labels: L)): \(d.label), \(Rules.formatDate(d.date)), \(d.binds)"
    }
}

/// The countdown in one line, for a card: a small clock in the accent and "320 days · Target Level".
struct CountdownChip: View {
    @Environment(AppModel.self) private var model
    let deadline: DatedDeadline
    let days: Int

    var body: some View {
        let L = model.frameworks
        HStack(spacing: 6) {
            Image(systemName: "timer").font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.accent).accessibilityHidden(true)
            MetaLine(parts: [CountdownCard.count(days, labels: L), deadline.short], separator: model.store.label("metaSeparator"),
                     font: DS.style(.footnote, .semibold), color: Palette.fg)
        }
    }
}

/// A framework as a card (a secondary card): its glyph tile, its short name and kind, what it is for, and the three
/// facts, who it binds, how it is verified and how big it is, with the stack glyph at the corner and the countdown where
/// it has a dated deadline. One control; VoiceOver reads it as one sentence in that order.
struct FrameworkCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let framework: Framework
    var today = Date()

    var body: some View {
        let f = framework, L = model.frameworks
        let deadline = L.upcoming(f, store: model.store, today: today)
        let days = deadline.flatMap { $0.days(from: today) }
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                FrameworkTile(framework: f)
                VStack(alignment: .leading, spacing: 2) {
                    Text(keepDesignations(f.shortName)).font(DS.cardShort).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                    Eyebrow(text: f.kind, small: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !big {
                    VStack(alignment: .trailing, spacing: 4) {
                        StackGlyph(framework: f)
                        Text(model.sitsShort(f)).font(DS.eyebrowSmall).foregroundStyle(Palette.fg2).lineLimit(1)
                    }
                    // Round 9: the card opens the framework's screen, so it shows the chevron every row that opens shows
                    Chevron().padding(.top, 3)
                }
            }
            Text(f.purpose).font(DS.style(.subheadline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
            // the three facts: side by side where each fits on one line, wrapping whole onto a second row where they do
            // not (Round 7: "106 Subcategories" broke in two in a third of the card)
            FlowLayout(spacing: 20, lineSpacing: 8) {
                fact(L.label("binds"), f.binds.short)
                fact(L.label("verified"), f.verifiedBy.short)
                fact(L.label("size"), FrameworkCard.sizeShort(f))
            }
            if big {
                HStack(spacing: 8) {
                    StackGlyph(framework: f)
                    Text(model.sitsLabel(f)).font(DS.style(.footnote)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let deadline, let days { CountdownChip(deadline: deadline, days: days) }
        }
        .multilineTextAlignment(.leading)
        .lxCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FrameworkCard.spoken(f, model: model, deadline: deadline, days: days))
        .accessibilityAddTraits(.isButton)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label.uppercased()).font(DS.factLabel).foregroundStyle(Palette.fg2)
            Text(TitleCase.apply(value)).font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The card's size fact: the last and largest count ("106 Subcategories").
    static func sizeShort(_ f: Framework) -> String {
        // a short value, in Title Case as the card's other values are ("1,014 Controls and Enhancements")
        TitleCase.apply(f.cardSize ?? f.size.last.map { "\(Rules.grouped($0.count)) \($0.unit)" } ?? "")
    }

    static func spoken(_ f: Framework, model: AppModel, deadline: DatedDeadline?, days: Int?) -> String {
        let L = model.frameworks
        var parts = ["\(f.shortName), \(f.kind)", f.purpose,
                     "\(L.label("binds")): \(f.binds.short)", "\(L.label("verified")): \(f.verifiedBy.short)",
                     "\(L.label("size")): " + f.size.map { "\(Rules.grouped($0.count)) \($0.unit)" }.joined(separator: ", "),
                     model.sitsLabel(f)]
        if let deadline, let days { parts.append(CountdownCard.spoken(deadline, days: days, labels: L)) }
        return parts.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }.joined(separator: ". ") + "."
    }
}

extension Rules {
    /// A count with its thousands grouped: 1,014.
    static func grouped(_ n: Int) -> String {
        let digits = String(abs(n))
        var out = ""
        for (i, ch) in digits.reversed().enumerated() {
            if i > 0, i % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return (n < 0 ? "-" : "") + String(out.reversed())
    }
}

extension DS {
    /// A framework card's short name: the designation, large enough to scan a list by (Title 3).
    static let cardShort = font(Typo.sansBold, 20, .title3)
    /// An identifier as its publisher prints it (the largest mono label).
    static let nodeId = font(Typo.monoMedium, 13, .footnote)
    /// A card fact's small caps label.
    static let factLabel = font(Typo.monoMedium, 11, .caption)
    /// The number in the countdown dial.
    static let dial = font(Typo.sansBold, 20, .title3)
}

/// A node's identifier as the publisher prints it, in mono on an inset chip.
struct NodeBadge: View {
    let id: String

    var body: some View {
        Text(id).font(DS.nodeId).foregroundStyle(Palette.fg)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Palette.bg3, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
            .fixedSize()
    }
}
