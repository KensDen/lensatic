import SwiftUI

// The plays tied into the navigator (Lensatic 2.0, Round 3): on a play, the frameworks it touches and the elements in
// each; on a framework and on an element, the plays that touch it; and Home's lead story. Every link and every word
// comes from content/frameworks/play-links.json, which says on screen whose reading the links are: Lensatic's own, since
// no publisher prints a crosswalk from the plays to these frameworks.

/// A play's way into the navigator: one card for each framework it touches, with the line that says why and the count
/// of elements. A card with elements opens to list them, each a way to that element; a card without opens the framework.
struct PlayLinksSection: View {
    @Environment(AppModel.self) private var model
    let playId: String
    @State private var open: Set<String> = []

    var body: some View {
        let L = model.frameworks
        let links = L.links(forPlay: playId)
        if !links.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel(text: L.label("playsIn"))
                    Text(wholeAfterComma(L.linkLine(forPlay: playId)))
                        .font(DS.caption).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("play-links-count")
                }
                .sectionInset()
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // whose judgment the links are, said before the first of them (the fresh-eyes review, P5-3)
                if let basis = L.playLinks?.basis {
                    Text(basis).font(DS.caption).foregroundStyle(Palette.fg2).fixedSize(horizontal: false, vertical: true)
                        .sectionInset()
                        .accessibilityIdentifier("play-links-basis")
                }
                ForEach(links) { link in
                    if let f = L.byId[link.frameworkId], let graph = L.graphs[link.frameworkId] {
                        PlayLinkCard(framework: f, graph: graph, link: link, isOpen: open.contains(link.frameworkId)) {
                            if open.contains(link.frameworkId) { open.remove(link.frameworkId) } else { open.insert(link.frameworkId) }
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("play-links")
            #if DEBUG
            // -LensaticLinksOpen opens the first framework's elements, for the captures
            .onAppear { if CommandLine.arguments.contains("-LensaticLinksOpen"), let first = links.first(where: { !$0.nodeIds.isEmpty }) { open.insert(first.frameworkId) } }
            #endif
        }
    }
}

/// The row near a play's top that goes to its framework links, which follow the play's own text (Round 8): the
/// section's name, its count, and an arrow down. Nothing where the play has no links.
struct PlayLinksJump: View {
    static let anchor = "play-links"
    @Environment(AppModel.self) private var model
    @Environment(\.scrollProxy) private var proxy
    let playId: String

    var body: some View {
        let L = model.frameworks
        if !L.links(forPlay: playId).isEmpty {
            Button {
                withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut) { proxy?.scrollTo(PlayLinksJump.anchor, anchor: .top) }
            } label: {
                // the Outline row's anatomy just above it: the name, its count, and a chevron, here turned down
                HStack {
                    Text(L.label("playsIn")).font(DS.stepStrong).foregroundStyle(Palette.fg)
                    // the count of frameworks, as the Outline's count of sections ("8 frameworks"); the full line is
                    // the section's own head, below
                    Text("\(L.links(forPlay: playId).count) \(L.links(forPlay: playId).count == 1 ? "framework" : "frameworks")").font(DS.caption).foregroundStyle(Palette.fg2)
                    Spacer(minLength: 4)
                    Chevron().rotationEffect(.degrees(90))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
                .padding(.horizontal, 12)
                .card()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(L.label("playsIn")), \(L.linkLine(forPlay: playId))")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Goes to the section")
            .accessibilityIdentifier("play-links-jump")
        }
    }
}

/// One framework a play touches. The head is one control: it opens the elements where the link names some, and the
/// framework where it names none. Opened, each element is a row to its own screen, and the last row is the framework.
struct PlayLinkCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let framework: Framework
    let graph: FrameworkLibrary.Graph
    let link: PlayLinks.Link
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        let L = model.frameworks, f = framework
        let count = L.countLine(link)
        VStack(alignment: .leading, spacing: 0) {
            Button { if link.nodeIds.isEmpty { model.push(.framework(f.id)) } else { toggle() } } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 12) {
                        FrameworkTile(framework: f)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(keepDesignations(f.shortName)).font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                            Eyebrow(text: count ?? f.kind, small: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: link.nodeIds.isEmpty ? "chevron.forward" : "chevron.down")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Palette.fg2)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                            .accessibilityHidden(true)
                    }
                    Text(keepWhole(link.line)).font(DS.step).foregroundStyle(Palette.fg2).lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([f.shortName, count, link.line].compactMap { $0 }.joined(separator: ". "))
            .accessibilityValue(link.nodeIds.isEmpty ? "" : (isOpen ? "Expanded" : "Collapsed"))
            .accessibilityHint(link.nodeIds.isEmpty ? L.label("openIt") : L.label(isOpen ? "hideElements" : "showElements"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("play-link-\(f.id)")
            if isOpen {
                ForEach(link.nodeIds.compactMap { graph.node($0) }) { node in
                    Divider().overlay(Palette.line).padding(.leading, 16)
                    Button { model.push(.node(f.id, node.id)) } label: {
                        (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))) {
                            if graph.identified(node) { NodeBadge(id: node.id) }
                            Text(graph.line(node)).font(DS.step).foregroundStyle(Palette.fg)
                                .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if !typeSize.isAccessibilitySize {
                                Chevron()
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(graph.name(node))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("play-link-\(f.id)-\(node.id)")
                }
                Divider().overlay(Palette.line).padding(.leading, 16)
                Button { model.push(.framework(f.id)) } label: {
                    Text("\(L.label("openIt")): \(f.shortName)").font(DS.link).foregroundStyle(Palette.accent)
                        .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("play-link-\(f.id)-open")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

/// The plays that touch a framework (opened from the framework's screen): each play with the line that says why and the
/// count of this framework's elements it names. A system list on the app's surfaces.
struct PlaysOnFrameworkView: View {
    @Environment(AppModel.self) private var model
    let frameworkId: String

    var body: some View {
        let L = model.frameworks, lib = model.library
        if let f = L.byId[frameworkId] {
            let touching = L.plays(touching: frameworkId)
            ListScreen(eyebrow: f.shortName, title: L.label("playsOn"), identifier: "plays-on-screen") {
                SwiftUI.Section {
                    Text(PlaysOnFrameworkView.countLine(touching.count, of: lib.plays.plays.count, labels: L))
                        .font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                        .accessibilityIdentifier("plays-on-count")
                } footer: {
                    if let basis = L.playLinks?.basis { ListNote(basis).accessibilityIdentifier("plays-on-basis") }
                }
                ForEach(lib.plays.groups, id: \.label) { group in
                    let rows = touching.filter { group.playIds.contains($0.playId) }
                    if !rows.isEmpty {
                        SwiftUI.Section {
                            ForEach(rows, id: \.playId) { row in
                                if let play = lib.play(row.playId) { PlayLinkRow(play: play, line: row.link.line, count: L.countLine(row.link)) }
                            }
                        } header: {
                            ListHeader(group.label)
                        }
                    }
                }
            }
        }
    }

    /// "8 of the 35 plays touch it", "1 of the 35 plays touches it".
    static func countLine(_ n: Int, of m: Int, labels L: FrameworkLibrary) -> String {
        L.label(n == 1 ? "playsOnLineOne" : "playsOnLine").replacingOccurrences(of: "{n}", with: "\(n)").replacingOccurrences(of: "{m}", with: "\(m)")
    }
}

/// A play as a list row in the navigator: its name, and under it why it is here; opens the play.
struct PlayLinkRow: View {
    let play: Plays.Play
    var line: String?
    var count: String?

    var body: some View {
        NavigationLink(value: Nav.play(play.id)) {
            HStack(alignment: .top, spacing: 12) {
                IconTile(symbol: RowIcon.playbook)
                VStack(alignment: .leading, spacing: 2) {
                    Text(noOrphan(keepWhole(play.name))).font(DS.style(.body)).foregroundStyle(Palette.fg)
                    if let count { Text(count).font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.fg) }
                    if let line { Text(line).font(DS.style(.footnote)).foregroundStyle(Palette.fg2) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("play-row-\(play.id)")
    }
}

/// Home's lead story (Lensatic 2.0, Round 3; Round 7: the screen's one hero): agents as the new insiders. The mono
/// label in the accent, the story's title at the hero size and its line, then the plays to start with, each a
/// full-width row of its own, so a play's name is never squeezed into half a card: two rows side by side only where
/// both names fit on one line (the iPad), one under the other everywhere else. The card is the way into the plays, so
/// it carries what that door carried: the section's name, the count of plays read, and the way to all of them.
struct HomeStory: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let story: PlayLinks.Story
    /// The iPad: the story's full line, and room for the status.
    var wide = false
    @ScaledMetric(relativeTo: .footnote) private var badge: CGFloat = 22

    var body: some View {
        let site = model.library.site
        let sep = model.store.label("metaSeparator")
        let plays = story.playIds.compactMap { model.library.play($0) }
        let big = typeSize.isAccessibilitySize
        let status = model.playsStatus.line
        VStack(alignment: .leading, spacing: 0) {
            Button { model.push(.plays) } label: {
                // the chevron shares the label's line, and the title and the line under it have the card's whole width
                // (the fresh-eyes review: beside the chevron the title broke in two one text size up)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 12) {
                        Eyebrow(text: dotted([site.playsName, site.playsTitle], separator: sep), color: Palette.accent, small: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !big { Chevron() }
                    }
                    Text(story.title).font(DS.hero).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                    Text(wide ? story.line : story.short).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                    if wide || big {
                        Text(status).font(DS.style(.footnote)).foregroundStyle(Palette.fg2).padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            // the status is always said, shown or not: "Agents are the new insiders ... 0 of 35 plays read"
            .accessibilityLabel([dotted([site.playsName, site.playsTitle], separator: ", "), story.title, wide ? story.line : story.short, status].joined(separator: ". "))
            .accessibilityHint(model.frameworks.label("storyAll").replacingOccurrences(of: "{count}", with: "\(model.library.plays.plays.count)"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("home-door-playbook")
            Divider().overlay(Palette.line).padding(.top, 12)
            // the plays to start with: side by side only where both names fit on one line, else a row each
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) {
                    ForEach(Array(plays.enumerated()), id: \.element.id) { i, play in start(i, play, oneLine: true) }
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(plays.enumerated()), id: \.element.id) { i, play in
                        if i > 0 { Divider().overlay(Palette.line).padding(.leading, badge + 10) }
                        start(i, play, oneLine: false)
                    }
                }
            }
            // the rows' 44 points reach into the card's own bottom padding, so the card ends close under its words
            .padding(.bottom, -10)
        }
        .lxCard(hero: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-story")
    }

    /// One play to start with: its number on the accent, its name whole, and a chevron; at least 44 points tall.
    private func start(_ i: Int, _ play: Plays.Play, oneLine: Bool) -> some View {
        Button { model.push(.play(play.id)) } label: {
            HStack(spacing: 10) {
                Text("\(i + 1)").font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.onAccent)
                    .frame(width: badge, height: badge).background(Palette.accent, in: Circle())
                    .accessibilityHidden(true)
                Text(play.name).font(DS.style(.headline)).foregroundStyle(Palette.fg)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: oneLine, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Chevron()
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(model.frameworks.label("storyStart")) \(i + 1): \(play.name)")
        .accessibilityIdentifier("home-story-play-\(play.id)")
    }
}
