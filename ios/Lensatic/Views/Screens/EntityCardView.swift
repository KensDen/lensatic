import SwiftUI

/// The Framework card (the redesign, R1; Framework.dc.html), for every framework, source and solution: the layer, the
/// name, the one-line summary, three stat tiles (Binds, Due, Type), what it answers, what it goes with, one Verified
/// line and one primary button. Provenance lives behind the Verified line, in the Sources sheet; the button opens the
/// document (Round 9).
struct EntityCardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// The Type tile's one-line meaning, shown under the tiles (build 6).
    @State private var showType = false
    let id: String

    var body: some View {
        Group {
            if let e = model.store.entities[id] {
                card(e)
            } else {
                Palette.bg
            }
        }
        .background(Palette.bg)
        .toolbar(.hidden, for: .navigationBar)
        // a card is a full screen of its own, as the mockup draws it: on a phone the tab bar steps aside while it is
        // open, so the card's own foot (Verified and its one button) is the only bar at the bottom
        .toolbar(sizeClass == .compact ? .hidden : .automatic, for: .tabBar)
        #if DEBUG
        // -LensaticType opens the Type tile's meaning at launch, for the screenshots
        .onAppear { if CommandLine.arguments.contains("-LensaticType") { showType = true } }
        #endif
    }

    private func card(_ e: Entity) -> some View {
        let facts = EntityFacts(e, store: model.store)
        return ScrollViewReader { proxy in
        ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Button { dismiss() } label: { CircleIconLabel(icon: .chevronLeft) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Back")
                            .accessibilityIdentifier("card-back")
                        Spacer()
                        BookmarkButton(item: .entity(e.id))
                        ShareButton(subject: .entity(e.id))
                    }
                    // at the accessibility sizes the mark sits above the name, so a long word never breaks
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))) {
                        Icon(.shieldCheck, size: 28, color: Palette.fg, lineWidth: 1.8)
                            .frame(width: 52, height: 52)
                            .background(Palette.bg3, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                        VStack(alignment: .leading, spacing: 2) {
                            Eyebrow(text: facts.eyebrow, small: true)
                            Text(e.displayName).font(DS.cardTitle).foregroundStyle(Palette.fg)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("card-title")
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    // the one-liner; the short summary (content 1.2.19) stands for it only where the Read More rule holds,
                    // which no entry meets today (each one-liner adds 4 to 16 words), so the card shows the one-liner whole
                    ExpandableText(short: e.shortSummary, full: e.oneLiner, identifier: "card-summary")
                    // one layer model (Round 2): the same framework's card in the Frameworks tab, with its structure; under the
                    // one-liner, so it is on the card's first screen
                    if let f = model.frameworks.framework(forEntity: e.id) {
                        Button { model.show(.framework(f.id)) } label: {
                            HStack(spacing: 12) {
                                FrameworkTile(framework: f)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(model.frameworks.label("inFrameworks")).font(DS.style(.body)).foregroundStyle(Palette.fg)
                                    Text(f.nodes.isEmpty ? f.kind : FrameworkCard.sizeShort(f)).font(DS.style(.footnote)).foregroundStyle(Palette.fg2)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Chevron()
                            }
                            .frame(minHeight: 44)
                            .padding(.vertical, -8)
                            .lxCard()
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("card-framework")
                    }
                    StatTileRow {
                        StatTile(label: model.store.label("binds"), value: facts.binds)
                        StatTile(label: "Due", value: facts.due)
                        // the Type tile opens what its word means, in one line from the content (build 6)
                        if facts.typeMeaning != nil {
                            Button { showType.toggle() } label: { StatTile(label: "Type", value: facts.type, opens: true, open: showType) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Type, \(facts.type)")
                                .accessibilityValue(showType ? "Expanded" : "Collapsed")
                                .accessibilityHint("Says what this type of document is")
                                .accessibilityIdentifier("type-tile")
                        } else {
                            StatTile(label: "Type", value: facts.type)
                        }
                    }
                    if showType, let meaning = facts.typeMeaning {
                        Text(meaning).font(DS.style(.subheadline)).foregroundStyle(Palette.fg)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, -4)
                            .lxCard()
                            .padding(.top, -8)
                            .accessibilityIdentifier("type-meaning")
                            .id("type-meaning")
                    }
                    // the card's lists (build 6: the section 7 rule): what it answers, and what it goes with, each in the one
                    // card style under a header in the system's type
                    if let answers = facts.answers {
                        // the label over its card, as Goes With is (Round 7)
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: answers.label).padding(.leading, 16)
                            Text(answers.text).font(DS.style(.callout)).foregroundStyle(Palette.fg)
                                .fixedSize(horizontal: false, vertical: true)
                                .lxCard()
                        }
                    }
                    let goes = model.store.goesWith(e.id)
                    if !goes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "Goes With").padding(.leading, 16)
                            // chips, so every entry it goes with is in view above the card's foot (as rows, two showed
                            // where four chips had: the fresh-eyes review of build 6, finding 14), inside the one card
                            FlowLayout {
                                ForEach(goes, id: \.self) { other in
                                    Button { model.push(.entity(other)) } label: { Pill(text: model.store.entities[other]?.shortName ?? other) }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("goes-with-\(other)")
                                }
                            }
                            .padding(.vertical, -8)
                            .lxCard()
                        }
                    }
                    // Round 9: on the iPad the foot follows the content, under the reading column. Pinned, it sat in the
                    // lower corner of a tall screen, far from the card it belongs to
                    if !pinsFoot { footer(e, facts).padding(.horizontal, -20) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 16)
                // as every plain page: a column of at most 720 points, centred on the iPad (Round 7)
                .frame(maxWidth: LxListSurface.page, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .hardTopEdge()
        // the Verified row and the one primary button stay at the foot of the screen, as the mockup places them; at
        // the accessibility sizes they end the scrolling content instead, so they never cover half the screen
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if pinsFoot {
                footer(e, facts)
                    .background(Palette.bg)
                    // a short fade above the foot says the card goes on beneath it
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [Palette.bg.opacity(0), Palette.bg], startPoint: .top, endPoint: .bottom)
                            .frame(height: 24).offset(y: -24).allowsHitTesting(false).accessibilityHidden(true)
                    }
            }
        }
        // a container of its own, so the identifier names the card and the controls in its pinned foot keep theirs
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("entity-card-\(e.id)")
        // Round 8: the Type tile's meaning comes into view when it opens. At the larger text sizes it opened under
        // the pinned foot, so a tap on the tile seemed to do nothing.
        .onChange(of: showType) { _, shown in
            guard shown else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(50))
                withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut) { proxy.scrollTo("type-meaning", anchor: .center) }
            }
        }
        #if DEBUG
        // -LensaticType opens the meaning at launch, before the first layout: the captures scroll to it once it is there
        .task {
            if CommandLine.arguments.contains("-LensaticType") {
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo("type-meaning", anchor: .center)
            }
        }
        #endif
        }
    }

    /// The foot is pinned on a phone at the standard text sizes; at the accessibility sizes and on the iPad it ends
    /// the scrolling content.
    private var pinsFoot: Bool { !typeSize.isAccessibilitySize && sizeClass == .compact }

    /// The card's foot (Round 9: two controls, two places). The status line is a quiet row, not a second card: it says
    /// the check and its date, and opens where the entry comes from. The button does what it says: it opens the
    /// document, in Safari inside the app. (Both opened the sheet, where a second primary button opened the document.)
    private func footer(_ e: Entity, _ facts: EntityFacts) -> some View {
        VStack(spacing: 4) {
            Button { model.sourcesFor = e.id } label: {
                HStack(spacing: 10) {
                    Icon(facts.statusIcon, size: 20, color: facts.statusColor)
                    // the line and its date: on one line where they fit, else the date on the next, with no dot left
                    // hanging at the end of the first (Round 7)
                    MetaLine(parts: facts.verifiedLine.components(separatedBy: model.store.label("metaSeparator")),
                             separator: model.store.label("metaSeparator"), font: DS.note, color: Palette.fg)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Icon(.info, size: 20, color: Palette.fg2)
                }
                .padding(.horizontal, 4)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                // as wide as the button under it, on the same edge
                .frame(maxWidth: PrimaryButtonStyle.widest)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows where this comes from")
            .accessibilityIdentifier("verified-row")
            Button {
                if let url = URL(string: e.url) { Reader.open(url) } else { model.sourcesFor = e.id }
            } label: {
                HStack(spacing: 8) {
                    Text(facts.readLabel)
                    Image(systemName: "arrow.up.forward").font(.footnote.weight(.bold)).accessibilityHidden(true)
                }
            }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityHint(model.store.label("opensInReader"))
                .accessibilityIdentifier("card-read")
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .frame(maxWidth: LxListSurface.page)
        .frame(maxWidth: .infinity)
        .background(Palette.bg)
    }
}

/// What a card and its sheet say about an entry, computed from the content (unit-tested in PathTests).
struct EntityFacts {
    let entity: Entity
    let eyebrow: String
    let binds: String
    let due: String
    let type: String
    /// What the type means, in one line from ui.natureMeaning (build 6).
    let typeMeaning: String?
    let answers: (label: String, text: String)?
    let verifiedLine: String
    let statusIcon: IconName
    let statusColor: Color
    let readLabel: String

    init(_ e: Entity, store: ContentStore) {
        entity = e
        let ui = store.content.ui
        let sep = store.label("metaSeparator")
        let nature = ui.nature[e.authority.nature.rawValue] ?? e.authority.nature.rawValue
        if let layer = e.layerId.flatMap({ store.layers[$0] }) {
            eyebrow = layer.isColumn ? layer.name : "\(store.label("layer")) \(layer.order)\(sep)\(layer.name)"
        } else {
            eyebrow = "Source\(sep)\(nature)"
        }
        binds = TitleCase.apply(e.authority.binds.map { ui.binds[$0.rawValue] ?? $0.rawValue }.joined(separator: store.label("listSeparator")))
        if let deadline = e.authority.deadline.value {
            if let due = deadline.due {
                self.due = due.fiscalYear.map { "FY\($0)" } ?? Rules.formatDate(due.date)
            } else {
                self.due = "Not Dated"
            }
        } else {
            due = TitleCase.apply(store.label("noDeadline"))
        }
        type = TitleCase.apply(nature)
        typeMeaning = ui.natureMeaning[e.authority.nature.rawValue]
        if let q = e.answersQuestion {
            // the label says what is under it (Round 9): a question, the one this entry answers
            answers = ("Question It Answers", q)
        } else if let role = e.role {
            answers = (store.label("role"), role)
        } else {
            answers = nil
        }
        let v = e.verification
        switch v.status {
        case .verified:
            verifiedLine = "Verified against the source" + (v.verifiedOn.map { "\(sep)\(unbroken(Rules.formatDate($0)))" } ?? "")
            statusIcon = .checkCircle
            statusColor = Palette.accent
        case .conflict:
            verifiedLine = "The sources disagree on a detail"
            statusIcon = .info
            statusColor = Palette.bad
        case .unverified, .authored:
            verifiedLine = "Not yet confirmed against the source"
            statusIcon = .info
            statusColor = Palette.fg2
        }
        readLabel = "Read the \(TitleCase.apply(nature))"
    }

    /// The format of the source the button opens: a PDF by its address, otherwise a web page.
    var isPDF: Bool { entity.opensPDF }
}

/// The Sources sheet (Sources.dc.html): where the entry comes from, its check and the next one, the citation, any
/// caveat, and the button that opens the source.
struct SourcesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var documentsOpen = false
    let id: String

    var body: some View {
        if let e = model.store.entities[id] {
            let facts = EntityFacts(e, store: model.store)
            let v = e.verification
            BottomSheet {
                SheetHeader(title: "Where This Comes From", doneId: "sources-done") { model.sourcesFor = nil }
                // the sheet's groups (build 6: the section 7 rule): each a card in the one card style on the page colour, as an
                // inset-grouped list draws its sections, in the system's Dynamic Type styles
                // Round 9 (say it once): the card's own line says an entry is verified, and when. The sheet does not say
                // it again: it adds what the check was against and when the next one is due, as two facts in the list.
                // Any other status keeps its card here, since its note is the detail the card's line points to
                let checked = v.status == .verified && v.verifiedOn != nil
                if !checked {
                    HStack(alignment: .center, spacing: 10) {
                        Icon(facts.statusIcon, size: 22, color: facts.statusColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.store.content.ui.status[v.status.rawValue] ?? v.status.rawValue).font(DS.style(.headline)).foregroundStyle(Palette.fg)
                            Text(checkLine(v)).font(DS.style(.footnote)).foregroundStyle(Palette.fg2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .lxCard()
                    .accessibilityElement(children: .combine)
                }
                VStack(spacing: 0) {
                    fact(model.store.label("publisher"), e.publisher)
                    Divider().overlay(Palette.line)
                    fact(model.store.label("edition"), e.edition)
                    Divider().overlay(Palette.line)
                    fact("Published", Rules.formatDate(e.date))
                    Divider().overlay(Palette.line)
                    fact("Format", facts.isPDF ? "PDF" : "Web Page")
                    if checked {
                        Divider().overlay(Palette.line)
                        fact("Checked Against", "The publisher’s copy")
                        if let next = v.recheckAfter {
                            Divider().overlay(Palette.line)
                            fact("Next Check", Rules.formatDate(next))
                        }
                    }
                }
                .padding(.vertical, -16)
                .lxCard()
                if let note = e.note {
                    // the short note (content 1.2.19), and the whole note one tap down where the Read More rule holds;
                    // its control reads Full note, so it never reads like the card's own (6.15)
                    VStack(alignment: .leading, spacing: 4) {
                        SectionLabel(text: model.store.label("note"))
                        ExpandableText(short: e.shortNote, full: note, font: DS.style(.subheadline), lineSpacing: 2, moreLabel: "Full Note", identifier: "sources-note")
                    }
                    .lxCard()
                }
                if let url = URL(string: e.url) {
                    Button { Reader.open(url) } label: {
                        // the mark of a link that leaves the app's own screens, as on every other outside link (Round 9)
                        HStack(spacing: 8) {
                            Text(facts.isPDF ? "Open the PDF" : "Open the Web Page")
                            Image(systemName: "arrow.up.forward").font(.footnote.weight(.bold)).accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(minHeight: 50, font: DS.sheetButton))
                    .accessibilityIdentifier("sources-open")
                    // web pages first (content release 1.0.1): the publication's PDF, where it has a page too, one link down
                    if let pdf = e.pdf.flatMap(URL.init(string:)) {
                        Button { Reader.open(pdf) } label: {
                            HStack(spacing: 8) {
                                Text("Open the PDF").font(DS.style(.subheadline)).foregroundStyle(Palette.accent)
                                PDFTag()
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens the PDF in Safari, inside the app")
                        .accessibilityIdentifier("sources-open-pdf")
                    }
                    Text(model.store.label("opensInReader")).font(DS.style(.caption)).foregroundStyle(Palette.fg2)
                        .frame(maxWidth: .infinity)
                }
                if let docs = e.documents, !docs.isEmpty { documents(docs) }
            }
        }
    }

    /// The entry's documents (R3), one tap down: each with its edition and date, opening in the reader. Nothing showed
    /// them since R1 replaced the entry screen with the card.
    private func documents(_ docs: [Document]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { documentsOpen.toggle() } label: {
                HStack {
                    Text("Documents").font(DS.style(.body)).foregroundStyle(Palette.fg)
                    Spacer()
                    Text("\(docs.count)").font(DS.style(.body)).foregroundStyle(Palette.fg2)
                    Disclosure(open: documentsOpen)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Documents, \(docs.count)")
            .accessibilityValue(documentsOpen ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("sources-documents")
            if documentsOpen {
                ForEach(Array(docs.enumerated()), id: \.offset) { i, d in
                    Divider().overlay(Palette.line)
                    Button { if let url = URL(string: d.url) { Reader.open(url) } } label: {
                        HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(keepWhole(d.title)).font(DS.style(.subheadline)).foregroundStyle(Palette.accent)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                if d.opensPDF { PDFTag() }
                            }
                            Text("\(d.edition)\(model.store.label("metaSeparator"))\(unbroken(Rules.formatDate(d.date)))").font(DS.style(.footnote))
                                .foregroundStyle(Palette.fg2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "arrow.up.forward").font(.footnote.weight(.semibold)).foregroundStyle(Palette.fg2).accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Opens in Safari, inside the app")
                    .accessibilityIdentifier("sources-document-\(i)")
                    // the document's PDF where its link is a web page (content release 1.0.1), labelled PDF
                    if let pdf = d.pdf.flatMap(URL.init(string:)) {
                        Button { Reader.open(pdf) } label: {
                            HStack(spacing: 8) {
                                Text("Open the PDF").font(DS.style(.footnote)).foregroundStyle(Palette.accent)
                                PDFTag()
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, -8)
                        .accessibilityHint("Opens the PDF in Safari, inside the app")
                        .accessibilityIdentifier("sources-document-\(i)-pdf")
                    }
                }
            }
        }
        .padding(.vertical, -16)
        .lxCard()
    }

    /// The line under a status that is not a dated check: its note.
    private func checkLine(_ v: Verification) -> String { v.note }

    /// A fact as a list row: the label, and its value at the trailing edge; at the accessibility sizes the value goes
    /// under the label, so neither is cut.
    private func fact(_ label: String, _ value: String) -> some View {
        (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))) {
            Text(label).font(DS.style(.body)).foregroundStyle(Palette.fg)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Text(value).font(DS.style(.body)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
