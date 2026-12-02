import SwiftUI

/// Home (build 6, Ken's pick of 10 November 2026; redrawn in Round 7, the design pass): the first tab and where the app
/// opens, on first launch and after. A small masthead (the compass tile, the LENSATIC label and the content's tagline),
/// then the one hero, the lead story with its two plays, then four secondary cards in one anatomy (a glyph, a title, a
/// subtitle, a chevron): the countdown, Frameworks, My Path and the field guide. On a 390-point phone at the default
/// text size all of that is on the first screen and ends above the tab bar. Then what the Library tab held, under mono
/// section labels: Saved, Reference and About; and a foot that ends the page. A system inset-grouped list on the app's
/// own surfaces. On the iPad the cards sit side by side. Every count is computed: the steps done on the reader's
/// trailhead, the guide's week, the plays read, the terms and verified sources.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showStory = false
    static let savedShown = 5
    /// The play the playbook door started with in build 6 (Ken's ruling, 10 November 2026): Agentic Insider Risk, by its
    /// id in playbook/app/plays.json. Since Lensatic 2.0, Round 3, Home's lead story names the plays to start with
    /// (content/frameworks/play-links.json), and this one is the first of them; a unit test holds the two together.
    static let startPlay = "insiders"
    /// A card's row in the list: no row chrome, and 12 points between one card and the next.
    private static let cardInsets = EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)

    var body: some View {
        let saved = model.progress.saved.filter { model.describe($0) != nil }
        List {
            Group {
                SwiftUI.Section {
                    masthead
                        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    // Lensatic 2.0, Round 3: the lead story, agents as the new insiders, with its plays to start with. It
                    // is the way into the plays, and (Round 7) the screen's one hero
                    if let story = model.frameworks.playLinks?.story {
                        HomeStory(story: story, wide: sizeClass == .regular && !typeSize.isAccessibilitySize)
                            .listRowInsets(HomeView.cardInsets)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    // the secondary cards: the zero trust countdown, the way into the frameworks, and the doors
                    secondary
                        .listRowInsets(HomeView.cardInsets)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                SwiftUI.Section {
                    if saved.isEmpty {
                        Text("Nothing saved yet. Tap the bookmark on a framework, a step or a play to keep it here.")
                            .font(DS.style(.subheadline)).foregroundStyle(Palette.fg2)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("home-saved-empty")
                    } else {
                        // grouped by type: frameworks and sources, then steps, then plays, each newest first
                        ForEach(HomeView.byType(Array(saved.prefix(HomeView.savedShown))), id: \.key) { item in SavedListRow(item: item) }
                        if saved.count > HomeView.savedShown {
                            NavigationLink(value: Nav.saved) {
                                Text("All \(saved.count) Saved").font(DS.style(.body)).foregroundStyle(Palette.accent)
                            }
                            .accessibilityIdentifier("home-all-saved")
                        }
                    }
                } header: {
                    ListHeader("Saved")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("home-saved")
                #if DEBUG
                .id("home-saved")
                #endif
                SwiftUI.Section {
                    ReferenceRow(icon: RowIcon.glossary, title: model.store.navTitle(.glossary), detail: "\(model.store.terms.count) terms",
                                 nav: .glossary, id: "home-glossary")
                    ReferenceRow(icon: RowIcon.sources, title: "All Sources", detail: "\(model.store.counts[.verified] ?? 0) verified",
                                 nav: .sources, id: "home-sources")
                    ReferenceRow(icon: RowIcon.changes, title: "What Changed", detail: Rules.shortDate(model.store.content.meta.builtOn),
                                 nav: .changes, id: "home-changes")
                    widgetDeadlineRow
                } header: {
                    ListHeader("Reference")
                }
                // About, visible (Ken's ruling, 10 November 2026): the story of the name and the About screen, each a row
                SwiftUI.Section {
                    Button { showStory = true } label: {
                        HStack(spacing: 8) {
                            // one name with About's row and the sheet's title (Round 8); the website's link keeps its question mark
                            TileRow(icon: RowIcon.story, title: model.store.label("whyNameHeading"))
                            Chevron()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the story of the name")
                    .accessibilityIdentifier("home-why")
                    NavigationLink(value: Nav.about) {
                        TileRow(icon: RowIcon.about, title: model.store.label("homeAbout").replacingOccurrences(of: "{name}", with: model.store.content.meta.name))
                    }
                    .accessibilityIdentifier("home-about")
                } header: {
                    ListHeader(model.library.site.aboutLabel)
                }
                // the foot (Round 7): the page ends on the compass, clear of the tab bar, so its last row never reads
                // as cut off
                SwiftUI.Section {
                    VStack(spacing: 6) {
                        Icon(.compass, size: 22, color: Palette.lineStrong, lineWidth: 1.8)
                        Eyebrow(text: model.store.content.meta.name, small: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4).padding(.bottom, 12)
                    .accessibilityHidden(true)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            }
            .lxRows()
        }
        .listStyle(.insetGrouped)
        .lxListSurface()
        // the masthead starts close under the status bar, so the hero and the four cards fit a 390 x 844 phone with no scroll
        .contentMargins(.top, 0, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 44)
        .hardTopEdge()
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("home")
        .sheet(isPresented: $showStory) { StorySheet().environment(model).tint(Palette.accent) }
        #if DEBUG
        .debugScrollTo()
        // -LensaticStory opens the story of the name at launch, for the tests and screenshots
        .onAppear { if CommandLine.arguments.contains("-LensaticStory") { showStory = true } }
        #endif
    }

    /// The widget's countdown (Round 2, ruling 8): Automatic, which is build 6's behaviour (a deadline only where one
    /// binds the reader's trailhead), or a dated deadline from the stack, counted down to whatever the trailhead. One
    /// control, a menu; the choice is kept in the progress file, which the widget reads.
    private var widgetDeadlineRow: some View {
        let L = model.frameworks
        let choices = Glance.choices(store: model.store, today: Date())
        let picked = choices.first { $0.id == model.progress.state.widgetDeadline }
        return Menu {
            Button(L.label("widgetAutomatic")) { model.progress.setWidgetDeadline(nil) }
            ForEach(choices) { c in Button(c.title) { model.progress.setWidgetDeadline(c.id) } }
        } label: {
            // a menu, and marked as one, where its neighbours carry the chevron of a row that opens a screen
            HStack(spacing: 8) {
                TileRow(icon: RowIcon.widget, title: L.label("widgetDeadline"), subtitle: picked == nil ? L.label("widgetAutomaticLine") : nil,
                        value: picked?.label ?? L.label("widgetAutomatic"))
                Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Palette.fg2.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("home-widget-deadline")
    }

    /// The masthead (Round 7): the compass tile (its tap opens the story of the name, as on the trailhead question), the
    /// LENSATIC label in the accent and the content's tagline as a subtitle beside it. Small on purpose: the lead
    /// story below is the screen's one hero, and nothing above it competes with its title.
    private var masthead: some View {
        let big = typeSize.isAccessibilitySize
        return (big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))) {
            Button { showStory = true } label: { MarkTile(side: 44) }
                .buttonStyle(.plain)
                .accessibilityLabel("Why Lensatic")
                .accessibilityHint("Opens the story of the name")
                .accessibilityIdentifier("home-story")
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow(text: model.store.content.meta.name, color: Palette.accent)
                Text(noOrphan(model.store.content.meta.tagline)).font(DS.style(.subheadline)).foregroundStyle(Palette.fg)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(model.store.content.meta.tagline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("home-tagline")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The secondary cards, in one anatomy (a glyph or the dial, a title, a subtitle, a chevron): the countdown to the
    /// next dated zero trust deadline, which opens the framework that sets it; the frameworks card; My Path; the field
    /// guide. On a phone they are one column, compact, so all four share the first screen of the smallest current
    /// iPhone at the default text size with the hero (Ken's ruling 7, 14 November 2026): the frameworks card is its
    /// name and the row of frameworks to open, and Compare and the self-checks are one tap on, in the Frameworks tab.
    /// On the iPad they are two columns of one height (Round 7, the fresh-eyes review: two rows of unequal cards left
    /// half-empty ones): the countdown and the two doors on the left, and on the right the frameworks card with every
    /// featured framework in view and its three ways in (Browse, Compare and the self-checks).
    @ViewBuilder private var secondary: some View {
        let wide = sizeClass == .regular && !typeSize.isAccessibilitySize
        if wide {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 12) {
                    countdown
                    doors(lines: true)
                }
                .frame(maxWidth: .infinity)
                HomeFrameworks(tall: true).frame(maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: 12) {
                countdown
                HomeFrameworks(compact: !typeSize.isAccessibilitySize)
                doors(lines: false)
            }
        }
    }

    @ViewBuilder private var countdown: some View {
        let L = model.frameworks
        let today = Date()
        if let d = model.homeCountdown(today: today), let days = d.days(from: today), let f = L.byId[d.frameworkId] {
            Button { model.show(.framework(f.id)) } label: {
                CountdownCard(deadline: d, days: days, chevron: true, compact: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(L.label("countdownHint"))
            .accessibilityIdentifier("home-countdown")
        }
    }

    /// My Path and the field guide, in the hub's order (Ken's ruling), one under the other. Each is a secondary card:
    /// its glyph, its name, where there is room one line on what it is for, and its live status as the subtitle.
    @ViewBuilder private func doors(lines: Bool) -> some View {
        let site = model.library.site
        // the door, the trailhead question and the tab are one thing with one name, My Path (Lensatic 2.0, Round 4).
        // With a trailhead picked the card is titled by it, as the field guide's is by its route, and My Path
        // leads the status line, so the status stays on one line beside the trailhead's long name (Round 7)
        let path = model.pathStatus
        // each section that has a tab wears the tab's own icon (Round 7, the fresh-eyes review)
        // Round 8: the trailhead question is on its sheet only, so the door is its title and status, on the iPad too
        HomeDoor(icon: AppTab.path.icon, title: path?.first ?? AppTab.path.title, line: nil,
                 status: path.map { [AppTab.path.title] + $0.dropFirst() } ?? [model.store.label("homePickTrailhead")],
                 identifier: "home-door-maps") {
            model.openMaps()
        }
        HomeDoor(symbol: RowIcon.guide, title: site.guideTitle, line: lines ? site.section("guides")?.line : nil,
                 status: [model.store.label("homeFieldGuide"), model.guideStatus.line], identifier: "home-door-guide") {
            model.push(.guide)
        }
        // the plays' door is the lead story above; without a story in the content it stands here, as in build 6
        if model.frameworks.playLinks?.story == nil {
            HomeDoor(symbol: RowIcon.playbook, title: site.playsTitle, line: lines ? model.store.label("homePlaysLine") : nil,
                     status: [site.playsName, model.playsStatus.line], identifier: "home-door-playbook") {
                model.push(.plays)
            }
        }
    }

    /// Saved items grouped by type, in the order frameworks, steps, plays, each group keeping its newest-first order.
    static func byType(_ items: [SavedItem]) -> [SavedItem] {
        func rank(_ i: SavedItem) -> Int {
            switch i { case .entity, .framework, .node: return 0; case .step: return 1; case .play: return 2 }
        }
        return items.enumerated().sorted { a, b in rank(a.element) != rank(b.element) ? rank(a.element) < rank(b.element) : a.offset < b.offset }.map(\.element)
    }
}

/// One of Home's doors (Round 7: a secondary card in the one anatomy): a glyph tile, the door's name as the title, its
/// live status as the subtitle, and a chevron. The whole card opens the section. Where there is room (the iPad) one
/// line on what the section is for sits between the two. At the accessibility sizes the tile sits above the words,
/// which keep the card's width.
struct HomeDoor: View {
    var symbol: String = ""
    /// The tab's own line icon, for a door whose section has a tab.
    var icon: IconName?
    let title: String
    /// What the section is for, shown where there is room for it (the iPad).
    var line: String?
    /// The status line's parts: on one line with a dot between them where they fit, else broken between parts.
    let status: [String]
    let identifier: String
    let open: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        Button(action: open) {
            (stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: line == nil ? .center : .top, spacing: 12))) {
                IconTile(symbol: symbol, icon: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                    if let line {
                        Text(line).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
                    }
                    MetaLine(parts: status, separator: model.store.label("metaSeparator"), font: line == nil ? DS.style(.subheadline) : DS.style(.footnote))
                        .padding(.top, line == nil ? 0 : 2)
                        .accessibilityIdentifier("\(identifier)-status")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                if !stacked { Chevron().padding(.top, line == nil ? 0 : 4) }
            }
            .lxCard(vertical: stacked || line != nil ? 16 : 12)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifier)
    }
}

/// Home's frameworks card (Lensatic 2.0; Round 7: a secondary card): how many frameworks the navigator holds and what
/// to do with them, then the frameworks a first-time reader is most likely to be looking for, each one tap from Home,
/// in a row that scrolls sideways to the card's edge under a fade, so a chip cut by the edge reads as more to come.
/// Where there is room (the iPad, the accessibility sizes) the card also carries Browse, Compare and the self-checks.
struct HomeFrameworks: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var tall = false
    /// A phone at the standard text sizes: the card's name and the row of frameworks, without the buttons.
    var compact = false

    var body: some View {
        let L = model.frameworks
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 12) {
            Button { model.showFrameworks(.browse) } label: {
                (big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))) {
                    IconTile(icon: AppTab.frameworks.icon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.label("homeFrameworksTitle").replacingOccurrences(of: "{count}", with: "\(L.frameworks.count)"))
                            .font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                        Text(L.label("homeFrameworksLine")).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                    if !big { Chevron() }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("home-frameworks")
            // every featured framework in view where the card has the room (the iPad), a row that scrolls on a phone
            // the row ends in a chip that stays put, the way to all of them: it says the row is a part of more, whether
            // or not a chip happens to be cut by the fade
            // (Round 7b: the row shows whole chips only, so on a phone fewer of them, and never half a name)
            let featured = L.catalog.featured.compactMap { L.byId[$0] }
            if tall { FlowLayout(spacing: 8) { ForEach(featured) { chip($0) } } } else { ChipRow(name: "home-featured", items: featured) { chip($0, shown: $1) } end: { allChip } }
            if tall { Spacer(minLength: 0) }
            if !compact {
                // on the iPad the three ways in are a column, which fills the card to the height of the three beside it
                // (in a row they left a hole above them: the fresh-eyes review, second pass)
                (big || tall ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))) {
                    action(L.label("browse"), "home-frameworks-browse") { model.showFrameworks(.browse) }
                    action(L.label("compare"), "home-frameworks-compare") { model.showFrameworks(.compare) }
                    if !L.checks.isEmpty {
                        action(L.label("homeCheck"), "home-frameworks-check") { model.showFrameworks(.checks) }
                    }
                }
            }
        }
        .frame(maxHeight: tall ? .infinity : nil, alignment: .topLeading)
        .lxCard(vertical: compact ? 12 : 16)
    }

    /// "All 19": the chip at the row's end, which opens the Frameworks tab as the card's own head does.
    private var allChip: some View {
        Button { model.showFrameworks(.browse) } label: {
            Text("All \(model.frameworks.frameworks.count)").font(DS.style(.subheadline, .semibold)).foregroundStyle(Palette.accent)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Palette.bg3, in: Capsule())
                .overlay(Capsule().strokeBorder(Palette.line, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("All \(model.frameworks.frameworks.count) frameworks")
        .accessibilityIdentifier("home-frameworks-all")
    }

    /// A featured framework as a chip, one tap from Home.
    private func chip(_ f: Framework, shown: Bool = true) -> some View {
        let L = model.frameworks
        return Button { model.show(.framework(f.id)) } label: {
            // Round 4: a chip may carry one short line from the content (FedRAMP rebuilt in 2026, how
            // ISO/IEC 27001 meets CSF 2.0), for the readers who came for that framework
            VStack(alignment: .leading, spacing: 0) {
                Text(keepDesignations(f.shortName)).font(DS.style(.subheadline, .semibold)).foregroundStyle(Palette.fg)
                if let line = L.catalog.labels["featuredLine.\(f.id)"] {
                    Text(keepDesignations(line)).font(DS.style(.footnote)).foregroundStyle(Palette.fg2)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Palette.bg3, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.line, lineWidth: 1))
            // Round 8 (Ken's ruling): a chip the row holds back draws nothing, its outline and fill included
            .shown(shown)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // the words as the button's own label: a chip the row holds back draws nothing, and VoiceOver still reads
        // them
        .accessibilityLabel([f.shortName, L.catalog.labels["featuredLine.\(f.id)"]].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(f.kind)
        .accessibilityIdentifier("home-framework-\(f.id)")
    }

    /// A quiet button: the text colour on the inset surface under a control's edge, so it reads as a button and never
    /// competes with the hero (the fresh-eyes review).
    private func action(_ title: String, _ id: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).font(DS.style(.subheadline, .semibold)).foregroundStyle(Palette.fg)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Palette.bg3, in: RoundedRectangle(cornerRadius: Radius.inset, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Radius.inset, style: .continuous).strokeBorder(Palette.lineStrong, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// My Path before a trailhead is picked (build 6: the app opens on Home, so the tab can be reached first): one line of
/// its own and the way to the question. The question and its sentence are on the sheet the button opens, and only
/// there (Round 8: the card said both, word for word, one tap before the sheet did).
struct NoTrailheadView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(title: AppTab.path.title)
                VStack(alignment: .leading, spacing: 12) {
                    Text(model.store.label("pathStart")).font(DS.style(.headline)).foregroundStyle(Palette.fg)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("path-start")
                    Button { model.changingDoor = true } label: { Text(model.store.label("homeChoose")) }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("path-choose")
                }
                .lxCard(hero: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: LxListSurface.page, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .hardTopEdge()
        .accessibilityIdentifier("my-path-empty")
    }
}
