import CoreSpotlight
import SwiftUI

/// The app (build 6): the four tabs, opening on Home, on first launch and after. The trailhead question comes over the
/// tabs: full screen for the first pick (Home's Framework Maps door, My Path before a pick), as the welcome screen was,
/// and as a sheet for Change Path. A glossary entry and an entry's Sources open as sheets. A tap on one of the app's
/// items in iOS search opens it.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let picked = model.door != nil
        Shell()
        .tint(Palette.accent)
        .sheet(isPresented: Binding(get: { model.changingDoor && picked }, set: { if !$0 { model.changingDoor = false } })) {
            WelcomeView(isChange: true)
                .environment(model)
                .tallOnPad()
        }
        .fullScreenCover(isPresented: Binding(get: { model.changingDoor && !picked }, set: { if !$0 { model.changingDoor = false } })) {
            WelcomeView(isFirst: true)
                .environment(model)
                .tint(Palette.accent)
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String { model.openSpotlight(id) }
        }
        .onOpenURL { model.open(link: $0) }
        .task { model.indexForSpotlight() }
    }
}

extension View {
    /// Links inside text follow the app's own targets; an outside address opens in the in-app reader, never the system
    /// browser (R3).
    func opensLinksInApp(_ model: AppModel) -> some View {
        environment(\.openURL, OpenURLAction { url in
            guard let target = Target(url: url) else { return .discarded }
            model.go(target)
            return .handled
        })
    }
}

/// The five tabs in the system's own tab bar (Round 9, Ken's ruling of 4 December 2026: a SwiftUI TabView in place of
/// the bar the app drew). On iOS 26 and later it is the floating glass bar, with Search apart at its trailing edge; on
/// iOS 17 to 25 the standard bar. The app keeps its five tabs, their labels and its own icons, and the accent on the
/// selected tab. Each tab is its own navigation stack (the screens pushed in each are kept while the reader is
/// elsewhere), and its content scrolls under the bar; the system's safe area keeps every screen's last item clear of
/// it. Tapping the tab already open goes back to its first screen. On the iPad the system places the bar (at the top
/// from iPadOS 18), and the Frameworks tab keeps its two panes under it. Links inside the map's text open in the app;
/// outside addresses open in the in-app reader (R3).
struct Shell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        @Bindable var model = model
        // the tab is read here, in the body, so a change made anywhere (a deep link, Siri, a launch argument) redraws the
        // tab view; tapping the tab already open goes back to its first screen
        let current = model.tab
        let selection = Binding<AppTab>(get: { current }, set: { new in
            if new == current { model.paths[new] = [] }
            model.tab = new
        })
        tabs(selection)
        .background(Palette.bg)
        // the keyboard (Round 3): Command-1 to Command-5 open the tabs, Command-F opens Search and Command-[ goes back.
        // Buttons with no size, so the system lists them while Command is held
        .background {
            Group {
                ForEach(Array(AppTab.allCases.enumerated()), id: \.element) { i, tab in
                    Button(tab.title) { selection.wrappedValue = tab }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
                Button("Find") { model.openSearch() }.keyboardShortcut("f", modifiers: .command)
                Button("Back") { model.back() }.keyboardShortcut("[", modifiers: .command)
            }
            .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
        }
        .opensLinksInApp(model)
        // a slightly darker scrim than the system's behind a sheet (nits v0.3, item 9), so the screen recedes as drawn
        .overlay {
            if model.sourcesFor != nil || model.glossaryEntry != nil {
                Color.black.opacity(0.3).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        // the fade follows Reduce Motion, as every animation in the app does (R4; check_ios holds it)
        .animation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.2), value: model.sourcesFor)
        .animation(UIAccessibility.isReduceMotionEnabled ? nil : .easeOut(duration: 0.2), value: model.glossaryEntry)
        .sheet(isPresented: Binding(get: { model.sourcesFor != nil }, set: { if !$0 { model.sourcesFor = nil } })) {
            if let id = model.sourcesFor { SourcesSheet(id: id).environment(model).tint(Palette.accent).opensLinksInApp(model) }
        }
        .sheet(item: $model.glossaryEntry) { entry in
            GlossarySheetView(slug: entry.slug).environment(model).tint(Palette.accent).opensLinksInApp(model)
        }
    }

    /// Whether the Frameworks tab shows two panes: a regular width (the iPad full screen, or wide in a split) at a
    /// standard text size. At the accessibility sizes one column keeps the width for the words.
    static func twoPanes(_ sizeClass: UserInterfaceSizeClass?, _ typeSize: DynamicTypeSize) -> Bool {
        sizeClass == .regular && !typeSize.isAccessibilitySize
    }

    /// The system's tab view. From iOS 18 each tab is a Tab value, which lets Search take the system's search role (on
    /// iOS 26 it sits apart at the bar's trailing edge) and carries the identifier the UI tests find a tab by; on
    /// iOS 17 the same five tabs are tab items.
    @ViewBuilder private func tabs(_ selection: Binding<AppTab>) -> some View {
        if #available(iOS 18.0, *) {
            TabView(selection: selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Tab(value: tab, role: tab == .search ? .search : nil) {
                        stack(tab)
                    } label: {
                        Label { Text(tab.title) } icon: { TabIcon.image(tab.icon) }
                    }
                    .accessibilityIdentifier("tab-\(tab.rawValue)")
                }
            }
        } else {
            TabView(selection: selection) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    stack(tab)
                        .tabItem { Label { Text(tab.title) } icon: { TabIcon.image(tab.icon) } }
                        .tag(tab)
                }
            }
        }
    }

    /// One tab's content: its own navigation stack, or on the iPad the Frameworks tab's two panes (Round 3), a sidebar
    /// and a detail pane with its own stack.
    @ViewBuilder private func stack(_ tab: AppTab) -> some View {
        if tab == .frameworks, Shell.twoPanes(sizeClass, typeSize) {
            FrameworksSplitView { destination($0) }
        } else {
            NavigationStack(path: Binding(get: { model.paths[tab] ?? [] }, set: { model.paths[tab] = $0 })) {
                root(tab)
                    .navigationDestination(for: Nav.self) { destination($0) }
            }
        }
    }

    @ViewBuilder private func root(_ tab: AppTab) -> some View {
        switch tab {
        case .home: HomeView()
        case .frameworks: FrameworksView()
        case .path: MyPathView()
        case .explore: ExploreView()
        case .search: SearchView()
        }
    }

    @ViewBuilder private func destination(_ nav: Nav) -> some View {
        switch nav {
        case .entity(let id): EntityCardView(id: id)
        case .layer(let id): LayerView(id: id)
        case .cell(let v, let p, let f): CellView(view: v, pillar: p, function: f)
        case .glossary: GlossaryView()
        case .sources: SourcesListView()
        case .about: AboutView()
        case .saved: SavedListView()
        case .guide: GuideView()
        case .chapter(let id): ChapterView(id: id)
        case .plays: PlaysView()
        case .play(let id): PlayView(id: id)
        case .framework(let id): FrameworkDetailView(id: id)
        case .node(let f, let n): NodeView(frameworkId: f, nodeId: n)
        case .baseline(let f, let s): BaselineView(frameworkId: f, setId: s)
        case .compare(let id): CompareView(id: id, in: model.frameworks)
        case .pair(let a, let b): CompareView(a: a, b: b, in: model.frameworks)
        case .group(let id): FrameworkGroupView(id: id)
        case .playsOn(let id): PlaysOnFrameworkView(frameworkId: id)
        case .check(let id): ReadinessView(id: id)
        case .landing(let id): LandingView(id: id)
        }
    }
}
