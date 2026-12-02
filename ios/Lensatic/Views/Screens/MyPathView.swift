import SwiftUI

/// My Path (the redesign, R1; MyPath.dc.html): the trailhead's progress ring and either the countdown to the next
/// dated deadline on the path or, where none lies ahead, the next step; then every step in order, checked off on the
/// device, the next one called out. A step opens in place to its full text and the entries it names. Under the steps,
/// What Changed (R3, MyPath.dc.html) lists what the content releases changed since the reader last cleared it. A
/// check-off taps lightly and finishing the path gives the success pattern (the system's haptics, so its setting holds).
/// With every step checked (build 6) the card says the path is done and keeps the deadline where the trailhead has
/// one, the next useful things follow (the Field Guide, the playbook, another trailhead, What Changed), and the
/// checked steps wait behind Show Completed Steps. Where no dated deadline lies ahead the card says so and names the
/// next step by its number, so it does not repeat the next step's row beneath it.
struct MyPathView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var expanded: Set<Int> = []
    /// The contract cases opened to their whole text (R5: three lines, the rest one tap down).
    @State private var openCases: Set<String> = []
    @State private var now = Date()
    /// A finished path's checked steps, shown again (build 6).
    @State private var showDone = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if let door = model.door {
                content(door, model.plan(door))
            } else {
                // before a trailhead is picked (build 6: the app opens on Home, so this tab can be reached first)
                NoTrailheadView()
            }
        }
        .background(Palette.bg)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: phase) { if phase == .active { now = Date() } }
    }

    private func content(_ door: Door, _ plan: PathPlan) -> some View {
        let checked = model.progress.checked(door.id)
        let next = plan.next(checked)
        let complete = plan.progress(checked).isComplete
        return ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(eyebrow: door.shortTitle, title: "My Path") {
                    Button { model.changingDoor = true } label: {
                        Text("Change Path").font(DS.link).foregroundStyle(Palette.accent).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("change-door")
                }
                hero(door, plan, checked)
                // Round 2: the self-check that goes with this trailhead
                ForEach(model.frameworks.checks(for: door.id)) { check in
                    if let f = model.frameworks.byId[check.frameworkId] {
                        let result = check.result(model.progress.answers(check.id))
                        Button { model.push(.check(check.id)) } label: {
                            HStack(spacing: 12) {
                                FrameworkTile(framework: f)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(check.title).font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                                    MetaLine(parts: [model.frameworks.label("selfCheck"),
                                                     model.frameworks.label("answered").replacingOccurrences(of: "{n}", with: "\(result.answered)").replacingOccurrences(of: "{m}", with: "\(result.total)")],
                                             separator: model.store.label("metaSeparator"))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .multilineTextAlignment(.leading)
                                Chevron()
                            }
                            .lxCard()
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isButton)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("path-check-\(check.id)")
                    }
                }
                if plan.steps.isEmpty {
                    noPath(door)
                } else {
                    // a finished path: what to do next, then the checked steps one tap down (build 6)
                    if complete { whereNext(door) }
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Your steps").sectionInset()
                        if complete {
                            Button { showDone.toggle() } label: {
                                ResultRow(title: model.store.label(showDone ? "pathHideDone" : "pathShowDone"),
                                          line: "\(plan.steps.count) of \(plan.steps.count) done", trailing: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityValue(showDone ? "Expanded" : "Collapsed")
                            .accessibilityIdentifier("path-show-done")
                        }
                        ForEach(complete && !showDone ? [] : plan.steps, id: \.order) { step in
                            StepRow(door: door.id, step: step, isDone: checked.contains(step.order), isNext: step.order == next?.order,
                                    // the layer by what it is, not its number, which My Path never explains (Round 4):
                                    // "Next · Verification", not "Next · Layer 5"
                                    layer: layerName(step.layerId), names: names(step.entityIds),
                                    expanded: expanded.contains(step.order),
                                    toggle: { model.progress.toggle(door.id, step.order) },
                                    expand: { toggleExpanded(step.order) },
                                    open: { model.push(.entity($0)) })
                            .id("step-row-\(step.order)")
                        }
                    }
                    // who should start at another trailhead (content release 1.0.1, 6.8): after the steps, as on the website
                    if let elsewhere = door.notYours {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: model.store.label("notYours")).sectionInset()
                            Text(keepWhole(elsewhere)).font(DS.step).foregroundStyle(Palette.fg2).lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .lxCard()
                                .accessibilityIdentifier("not-yours")
                        }
                    }
                    // Industry and Academia's two contract cases (R5), under the steps
                    if let landings = door.landings, !landings.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "If a contract applies").sectionInset()
                            self.landings(landings)
                        }
                    }
                }
                let changes = model.newChanges
                if !changes.isEmpty { WhatChanged(items: changes, door: door) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
            // as every plain page: a column of at most 720 points, centred on the iPad (Round 7)
            .frame(maxWidth: LxListSurface.page, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("my-path")
        .hardTopEdge()
        .sensoryFeedback(trigger: checked) { old, new in
            switch PathHaptic.after(old, new, plan: plan) {
            case .check?: return .impact(weight: .light)
            case .finish?: return .success
            case nil: return nil
            }
        }
        // a step opened from Search, a saved item or iOS search: open it in place and bring it into view
        .onAppear { focus(proxy) }
        .onChange(of: model.pathFocus) { focus(proxy) }
        }
    }

    private func focus(_ proxy: ScrollViewProxy) {
        guard let order = model.pathFocus else { return }
        model.pathFocus = nil
        // a step on a finished path sits behind Show Completed Steps
        showDone = true
        expanded.insert(order)
        DispatchQueue.main.async { proxy.scrollTo("step-row-\(order)", anchor: .top) }
    }

    /// A step's layer by what it is ("Verification"), for the next step's eyebrow.
    private func layerName(_ id: String?) -> String? {
        guard let id, let layer = model.store.layers[id] else { return nil }
        return TitleCase.apply(layer.name)
    }

    private func names(_ ids: [String]) -> [(id: String, name: String)] {
        ids.compactMap { id in model.store.entities[id].map { (id, $0.shortName) } }
    }

    private func toggleExpanded(_ order: Int) {
        if expanded.contains(order) { expanded.remove(order) } else { expanded.insert(order) }
    }

    /// The card at the top: the ring and the countdown, or the ring and the next step, or the path complete.
    @ViewBuilder private func hero(_ door: Door, _ plan: PathPlan, _ checked: Set<Int>) -> some View {
        let progress = plan.progress(checked)
        let upcoming = plan.upcoming(today: now)
        let next = plan.next(checked)
        let sep = model.store.label("metaSeparator")
        Button {
            if let upcoming { model.push(.entity(upcoming.sourceId)) } else if let next { expanded.insert(next.order) }
        } label: {
            // at the accessibility sizes the ring sits above the words, so they keep the card's width
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))) {
                if progress.total > 0 { ProgressRing(done: progress.done, total: progress.total) }
                VStack(alignment: .leading, spacing: 4) {
                    if progress.isComplete {
                        // done comes first (build 6): the ring is full, so the card says so, and the deadline, which still
                        // matters, stays as one line under it
                        Eyebrow(text: "Path complete", color: Palette.accent, small: true)
                        Text(progress.total == 1 ? "The step is done" : "All \(progress.total) steps done").font(DS.hero).foregroundStyle(Palette.fg)
                        if let upcoming, let days = PathPlan.days(from: now, to: upcoming.day) {
                            MetaLine(parts: ["\(upcoming.due.label) due", Countdown.text(days: days)] + upcoming.due.stated(separator: sep).components(separatedBy: sep), separator: sep)
                                .accessibilityIdentifier("path-done-deadline")
                        }
                    } else if let upcoming, let days = PathPlan.days(from: now, to: upcoming.day) {
                        Eyebrow(text: "\(upcoming.due.label) due", color: Palette.accent, small: true)
                        Text(Countdown.text(days: days)).font(DS.hero).foregroundStyle(Palette.fg)
                        MetaLine(parts: upcoming.due.stated(separator: sep).components(separatedBy: sep), separator: sep)
                    } else if let next {
                        // no dated deadline ahead (build 6): the card says so and names the next step by its number; the
                        // step's own row, right below, carries its title, so the card no longer repeats it
                        Eyebrow(text: model.store.label("pathNoDeadline"), color: Palette.accent, small: true)
                        Text(model.store.label("pathStepNext").replacingOccurrences(of: "{n}", with: "\(next.order)")
                            .replacingOccurrences(of: "{total}", with: "\(progress.total)")).font(DS.hero).foregroundStyle(Palette.fg)
                    } else {
                        Eyebrow(text: "No required path", color: Palette.accent, small: true)
                        Text(Rules.firstSentence(door.paragraph.value ?? door.whoYouAre).first).font(DS.style(.subheadline)).foregroundStyle(Palette.fg)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .lxCard(hero: true)
        }
        .buttonStyle(.plain)
        .disabled(upcoming == nil && next == nil)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("path-hero")
    }

    /// A finished path's next useful things (build 6): the Field Guide and the playbook with their status lines,
    /// another trailhead, and What Changed, as rows in one card.
    @ViewBuilder private func whereNext(_ door: Door) -> some View {
        let site = model.library.site
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: model.store.label("pathNext")).sectionInset()
            VStack(spacing: 0) {
                nextRow(TileRow(icon: RowIcon.guide, title: site.guideTitle, subtitle: model.guideStatus.line), "path-next-guide") {
                    model.push(.guide)
                }
                Divider().overlay(Palette.line).padding(.leading, 44)
                nextRow(TileRow(icon: RowIcon.playbook, title: site.playsTitle, subtitle: model.playsStatus.line), "path-next-plays") {
                    model.push(.plays)
                }
                Divider().overlay(Palette.line).padding(.leading, 44)
                nextRow(TileRow(icon: RowIcon.maps, title: model.store.label("pathAnother")), "path-next-trailhead") {
                    model.changingDoor = true
                }
                Divider().overlay(Palette.line).padding(.leading, 44)
                nextRow(TileRow(icon: RowIcon.changes, title: "What Changed", subtitle: Rules.shortDate(model.store.content.meta.builtOn)),
                        "path-next-changes") {
                    model.push(.changes)
                }
            }
            .padding(.vertical, -8)
            .lxCard()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("path-next")
    }

    private func nextRow(_ row: TileRow, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                row
                Chevron()
            }
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// A trailhead with no ordered steps (Everyone Else until content 1.2.21; none since): the rest of its paragraph and
    /// its cases.
    @ViewBuilder private func noPath(_ door: Door) -> some View {
        let rest = Rules.firstSentence(door.paragraph.value ?? "").rest
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Where to start").sectionInset()
            if !rest.isEmpty {
                Text(rest).font(DS.step).foregroundStyle(Palette.fg).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .lxCard()
            }
            landings(door.landings ?? [])
        }
    }

    /// A trailhead's labeled cases for readers its steps do not cover, each with the entries it names: three lines of
    /// its text, and the rest one tap down (the brief's short text, R5).
    @ViewBuilder private func landings(_ landings: [Door.Landing]) -> some View {
        ForEach(landings, id: \.id) { landing in
            VStack(alignment: .leading, spacing: 6) {
                Text(TitleCase.apply(landing.label)).font(DS.nextTitle).foregroundStyle(Palette.fg)
                let open = openCases.contains(landing.id)
                Text(keepWhole(landing.text)).font(DS.step).foregroundStyle(Palette.fg2).lineSpacing(2)
                    .lineLimit(open ? nil : 3)
                Button {
                    if open { openCases.remove(landing.id) } else { openCases.insert(landing.id) }
                } label: {
                    Text(open ? "Show Less" : "Read More").font(DS.link).foregroundStyle(Palette.accent)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("case-more-\(landing.id)")
                FlowLayout {
                    ForEach(names(landing.entityIds), id: \.id) { e in
                        Button { model.push(.entity(e.id)) } label: { Pill(text: e.name) }.buttonStyle(.plain)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .lxCard()
        }
    }
}

/// One step: the check (its own 44-point control), the title, and, opened, the full step and the entries it names.
/// The next step is called out on the second surface with the section's outline, its layer and what it applies to.
struct StepRow: View {
    @Environment(AppModel.self) private var model
    let door: Door.ID
    let step: Door.Step
    let isDone: Bool
    let isNext: Bool
    let layer: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The line under the next step's title: when it applies, or the entries it names. Where the title already names
    /// every one of them ("Start with EO 14028" over "EO 14028"), there is no line (build 6).
    private var nextLine: String? {
        if let when = step.when { return when }
        let title = step.title.lowercased()
        guard names.contains(where: { !title.contains($0.name.lowercased()) }) else { return nil }
        return names.map(\.name).joined(separator: model.store.label("listSeparator"))
    }

    /// The row as VoiceOver reads it: the title, and on the next step its layer and the line under the title.
    private var spokenTitle: String {
        guard isNext else { return step.title }
        let place: String = layer.map { ", " + $0 } ?? ""
        return "Next step\(place). \(step.title)." + (nextLine.map { " " + $0 } ?? "")
    }
    let names: [(id: String, name: String)]
    let expanded: Bool
    let toggle: () -> Void
    let expand: () -> Void
    let open: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: toggle) {
                    Group {
                        if isDone {
                            DoneMark()
                        } else {
                            Icon(.circle, size: 24, color: isNext ? Palette.accent : Palette.fg2)  // the check's edge at 3:1 or more in both themes (R4)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // the 44-point target reaches into the row's inset at the standard sizes; at the accessibility sizes the mark
                // itself fills the target, so it stays inside the inset and clear of the row's edge (build 6)
                .padding(typeSize.isAccessibilitySize ? 0 : -10)
                .accessibilityLabel("Step \(step.order): \(step.title)")
                .accessibilityValue(isDone ? "Done" : "Not done")
                .accessibilityAddTraits(.isToggle)
                .accessibilityIdentifier("step-check-\(step.order)")

                Button(action: expand) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            if isNext {
                                Eyebrow(text: "Next" + (layer.map { model.store.label("metaSeparator") + $0 } ?? ""), color: Palette.accent, small: true)
                            }
                            Text(keepDesignations(step.title))
                                .font(isNext ? DS.style(.headline) : DS.style(.body))
                                .foregroundStyle(isDone ? Palette.fg2 : Palette.fg)
                                .strikethrough(isDone, color: Palette.fg2)
                            if isNext, let nextLine {
                                Text(nextLine).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        // the mockup marks only the next step with a chevron; every row still opens in place
                        if isNext || expanded {
                            Chevron().rotationEffect(.degrees(expanded ? 90 : 0))
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // VoiceOver reads what the row shows: on the next step, its layer and the line under the title too (R4)
                .accessibilityLabel(spokenTitle)
                .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                .accessibilityHint("Shows the step in full")
                .accessibilityIdentifier("step-\(step.order)")
            }
            if expanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(step.text).font(DS.style(.subheadline)).foregroundStyle(Palette.fg).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 8) {
                        FlowLayout {
                            ForEach(names, id: \.id) { e in
                                Button { open(e.id) } label: { Pill(text: e.name) }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("step-\(step.order)-entity-\(e.id)")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        ShareButton(subject: .step(door, step.order), compact: true)
                        BookmarkButton(item: .step(door, step.order), compact: true)
                    }
                }
                .padding(.leading, 36)
            }
        }
        .padding(.horizontal, 16)
        // at the accessibility sizes a title runs past the 44-point control, so the row keeps its own inset (build 6:
        // the checked rows' text touched the row's edges at the largest sizes)
        .padding(.vertical, isNext ? 14 : typeSize.isAccessibilitySize ? 10 : 4)
        // the next step: its Next label and ring in the accent under a firmer edge, on the card fill (on paper the inset
        // fill read as a row switched off); the accent outline is the hero card's alone
        .card(stroke: isNext ? Palette.lineStrong : Palette.line)
    }
}

/// What Changed (R3; MyPath.dc.html; simplified in R5, item 19): the news newer than the reader's last visit to the
/// list, at most three, newest first, then the way to the whole list, whose visit marks them seen. Each opens its entry's
/// card.
struct WhatChanged: View {
    @Environment(AppModel.self) private var model
    let items: [Changes.Item]
    let door: Door
    static let shown = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "What changed").sectionInset()
            ForEach(items.prefix(WhatChanged.shown)) { item in ChangeRow(item: item, isNew: true) }
            Button { model.push(.changes) } label: { ResultRow(title: "See All Changes", trailing: true) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("changes-all")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("what-changed")
    }
}

/// One change: what changed and, on one line for every row, what kind of change, its day and its entry. A change that
/// came after the reader's last visit carries the accent dot and the word New; a seen one carries neither.
struct ChangeRow: View {
    @Environment(AppModel.self) private var model
    let item: Changes.Item
    var isNew = false
    /// A row of the What Changed list (build 6: the section 7 rule), in the system's type with the list's chevron; My
    /// Path keeps the card.
    var inList = false

    var body: some View {
        if inList, let action = item.action {
            // one of Lensatic's own headlines (Round 3): the row runs its action, and looks like the rows around it
            Button { model.run(action) } label: {
                // the chevron at the row's middle, where the list's own sits on the rows beside it (Round 8)
                HStack(spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if isNew { Circle().fill(Palette.accent).frame(width: 8, height: 8).accessibilityHidden(true) }
                        VStack(alignment: .leading, spacing: 2) {
                            if isNew, !kindSaysNew { Text("New").font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.accent) }
                            Text(keepWhole(item.title)).font(DS.style(.body)).foregroundStyle(Palette.fg)
                            metaLine(DS.style(.footnote))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Chevron()
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("change-\(item.id)")
        } else if inList {
            // a pushed row with the same chevron as the headlines' rows above it (Round 8: the list's own was dimmer)
            Button { model.push(item.opens) } label: {
                HStack(spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if isNew { Circle().fill(Palette.accent).frame(width: 8, height: 8).accessibilityHidden(true) }
                        VStack(alignment: .leading, spacing: 2) {
                            if isNew, !kindSaysNew { Text("New").font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.accent) }
                            Text(keepWhole(item.title)).font(DS.style(.body)).foregroundStyle(Palette.fg)
                            metaLine(DS.style(.footnote))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Chevron()
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("change-\(item.id)")
        } else {
            card
        }
    }

    private var card: some View {
        Button { if let action = item.action { model.run(action) } else { model.push(item.opens) } } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if isNew { Circle().fill(Palette.accent).frame(width: 8, height: 8).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 2) {
                    if isNew { Text("New").font(DS.style(.footnote, .semibold)).foregroundStyle(Palette.accent) }
                    Text(keepWhole(item.title)).font(DS.style(.body)).foregroundStyle(Palette.fg)
                    metaLine(DS.style(.subheadline))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .card()
            .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("change-\(item.id)")
    }

    /// Whether the kind's own words begin with New ("New in Lensatic", "New link"), so an unread row needs no second New.
    private var kindSaysNew: Bool { item.kind.label.hasPrefix("New") }

    /// The line under the title: its parts kept whole, on one line where they fit and otherwise broken between parts,
    /// with no dot at the start of a line (Round 7).
    private func metaLine(_ font: Font) -> MetaLine {
        let sep = model.store.label("metaSeparator")
        // Round 8: in the What Changed list a row is under its day's header and its title names its entry, so the
        // line is the kind of change and nothing more. An unread row's kind is in the accent ("New in Lensatic",
        // "New link"): it is the row's New, said once.
        if inList {
            let marked = isNew && kindSaysNew
            return MetaLine(parts: [item.kind.label], separator: sep, font: marked ? DS.style(.footnote, .semibold) : font, color: marked ? Palette.accent : Palette.fg2)
        }
        return MetaLine(parts: Changes.line(item, store: model.store).components(separatedBy: sep), separator: sep, font: font)
    }
}

/// Every change the content carries, by the day each is about, newest first (Home, Reference). The news shows; the
/// source checks join it when the reader turns on Show Source Checks. Leaving the list marks everything in it seen. A
/// system inset-grouped list (build 6: the section 7 rule), one section per day.
struct ChangesListView: View {
    @Environment(AppModel.self) private var model
    @State private var showChecks = false
    /// What was new when the list opened: it keeps its mark while the reader is here.
    @State private var viewedAtOpen: ProgressStore.State.ChangesViewed??

    var body: some View {
        let changes = model.changes
        let viewed = viewedAtOpen ?? model.progress.state.changesViewed
        let shown = showChecks ? changes.items : changes.news
        ListScreen(title: "What Changed", identifier: "changes-screen", firstHasHeader: true) {
            SwiftUI.Section {
                // one control VoiceOver reads as a named switch: the system Toggle exposes its inner switch without a name (R5)
                Button { showChecks.toggle() } label: {
                    HStack {
                        Text("Show Source Checks").font(DS.style(.body)).foregroundStyle(Palette.fg)
                            .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                        SwitchGlyph(isOn: showChecks)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Show Source Checks")
                .accessibilityValue(showChecks ? "On" : "Off")
                .accessibilityAddTraits(.isToggle)
                .accessibilityIdentifier("changes-checks")
            } header: {
                // a sentence, not a label: the note style, not the mono caps of a section header
                ListNote("What moved in the frameworks, newest first.").accessibilityIdentifier("changes-intro")
            }
            ForEach(Changes.byDay(shown), id: \.day) { group in
                SwiftUI.Section {
                    ForEach(group.items) { item in ChangeRow(item: item, isNew: !item.kind.isCheck && Changes.isNew(item, since: viewed), inList: true) }
                } header: {
                    ListHeader(Rules.formatDate(group.day))
                }
            }
        }
        .onAppear {
            if viewedAtOpen == nil { viewedAtOpen = .some(model.progress.state.changesViewed) }
            #if DEBUG
            // -LensaticSourceChecks opens the list with the checks shown, for the screenshots
            if CommandLine.arguments.contains("-LensaticSourceChecks") { showChecks = true }
            #endif
        }
        .onDisappear { model.markChangesSeen() }
    }
}

/// A switch drawn in the section's colours: the track in the Framework Maps accent when on, the strong line when off.
/// It does not animate, so Reduce Motion has nothing to hold back.
struct SwitchGlyph: View {
    let isOn: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? Palette.accent : Palette.lineStrong)
            .frame(width: 51, height: 31)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle().fill(Palette.bg2).frame(width: 27, height: 27).padding(2).shadow(color: .black.opacity(0.15), radius: 1, y: 1)
            }
            .accessibilityHidden(true)
    }
}
