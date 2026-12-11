import SwiftUI

/// Explore (content release 1.0.1, section 7: system components first): the map three ways on the system's segmented
/// control under the large title, each an inset-grouped list. Stack gives the five layers as rows with an icon tile, the
/// AI column as a sixth, tinted row (the iPad keeps it as a side column beside the layers); the layer of the reader's
/// next step says so. Matrix goes function by function through the pillars of the chosen view; Functions gives the six
/// CSF functions. Backgrounds are the system's grouped colours, so light and dark need no colour work of their own.
struct ExploreView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// The matrix's jump row has scrolled out of view (build 6): its pinned copy shows at the top of the screen.
    @State private var jumpAway = false
    /// Where the in-list jump row, the pinned copy and the screen's top edge are, kept outside the view's state so a
    /// change of place redraws nothing.
    @State private var jumpPlace = JumpPlace()
    /// The function the jump row last scrolled to: its code is marked until the reader scrolls the list themselves.
    @State private var jumped: FunctionID?

    var body: some View {
        @Bindable var model = model
        let options = ExploreMode.allCases.map { ($0, model.store.content.ui.nav[$0.rawValue] ?? $0.rawValue.capitalized) }
        // on a phone the matrix carries a row that jumps to a function (build 6); it stays pinned once it scrolls away
        let jumps = model.explore == .matrix && sizeClass == .compact
        ScrollViewReader { proxy in
        List {
            Group {
                SwiftUI.Section {
                    ScreenHeader(title: AppTab.explore.title)
                        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    // the modes: a segmented control under the title, then one line on what the chosen view is (Round 9:
                    // each of the three views says what it is, in the same place)
                    if !typeSize.isAccessibilitySize {
                        ModePicker(options: options, selection: $model.explore, identifier: "explore")
                        modeLine
                            // the line is the section's last row, and a row is clipped to its section's rounded
                            // corner: the space under the line keeps a second line's first letter clear of that corner
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 14, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                // the space under the line is the row's own, so the gap to the view below is the list's less that
                .listSectionSpacing(typeSize.isAccessibilitySize ? 35 : 12)
                // at the accessibility sizes, a section of rows, one per mode, with the line under it
                if typeSize.isAccessibilitySize {
                    SwiftUI.Section { ModePicker(options: options, selection: $model.explore, identifier: "explore") } footer: { modeLine }
                }
                switch model.explore {
                case .stack: StackView()
                case .matrix: MatrixView(jumps: jumps, jumped: jumped, jumpRowPlaced: jumpRowPlaced, jumpRowLeft: jumpRowLeft) { jump($0, proxy) }
                case .functions: FunctionsView()
                }
            }
            .lxRows()
        }
        .listStyle(.insetGrouped)
        .lxListSurface()
        // the title starts where every tab's does, close under the status bar (Round 7)
        .contentMargins(.top, 0, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 44)
        .hardTopEdge()
        .safeAreaInset(edge: .top, spacing: 0) {
            if jumps && jumpAway {
                FunctionJumpRow(functions: model.store.content.functions, current: jumped, identifier: "matrix-jump-pinned") { jump($0, proxy) }
                    .padding(.horizontal, 20).padding(.vertical, 6)
                    .background(Palette.bg)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
                    .background(GeometryReader { g in
                        Color.clear.onChange(of: g.frame(in: .global).maxY, initial: true) { _, y in jumpPlace.pinnedBottom = y }
                    })
            }
        }
        // the screen's own top edge and height, read outside the pinned row's inset
        .background(GeometryReader { g in
            Color.clear.onChange(of: g.safeAreaInsets.top + g.frame(in: .global).minY, initial: true) { _, y in jumpPlace.top = y }
                .onChange(of: g.frame(in: .global).midY, initial: true) { _, y in jumpPlace.middle = y }
        })
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("explore")
        .onChange(of: model.explore) { jumpAway = false; jumped = nil; jumpPlace.rowTop = .greatestFiniteMagnitude }
        .onChange(of: model.matrixView) { jumped = nil }
        // the reader's own scroll takes the mark off: the row no longer knows which function is at the top
        .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { _ in if jumped != nil { jumped = nil } })
        #if DEBUG
        // -LensaticScrollTo matrix-fn-<code> scrolls the matrix to that function, as its jump row does (the screenshots)
        .task {
            if let target = AppModel.debugScrollTo, target.hasPrefix("matrix-fn-"), let fn = FunctionID(rawValue: String(target.dropFirst("matrix-fn-".count))) {
                try? await Task.sleep(for: .milliseconds(600))
                jump(fn, proxy)
            }
        }
        #endif
        }
    }

    /// One line on what the chosen view is, counted from the content: the stack's layers, the matrix's functions, the
    /// six functions' questions.
    private var modeLine: some View {
        func spell(_ n: Int) -> String { NumberFormatter.localizedString(from: NSNumber(value: n), number: .spellOut) }
        let layers = model.store.content.layers.filter { !$0.isColumn }.count, functions = model.store.content.functions.count
        let line: String
        switch model.explore {
        case .stack: line = "\(spell(layers).capitalized) layers, from what leadership funds down to who checks. AI runs alongside."
        case .matrix: line = "Zero trust, pillar by pillar, under the \(spell(functions)) CSF functions. Tap a row for the full text."
        case .functions: line = "The \(spell(functions)) CSF functions: the question each one asks, and where zero trust lands."
        }
        // one intro style for a tab (the fresh review of build 10): the Frameworks tab's, at the page's own edge
        // (at the accessibility sizes it is the section's footnote, so the view itself starts sooner)
        return Text(line).font(typeSize.isAccessibilitySize ? DS.style(.footnote) : DS.step).foregroundStyle(Palette.fg2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("explore-line")
    }

    /// The in-list jump row is on screen at this place. Its pinned copy shows once the row has gone above the top edge,
    /// and goes only when the row is whole below the copy. (Until build 10 the row's appearing and disappearing set
    /// this. The copy is an inset, and adding or removing it can move the list by the copy's height: with the row
    /// within that distance of the top edge, each change undid the other, and the screen redrew without end. Apple's
    /// text size audit found it, with the list scrolled a little and the text size changing.)
    private func jumpRowPlaced(_ frame: CGRect) {
        jumpPlace.rowTop = frame.minY
        if jumpAway {
            if frame.minY >= max(jumpPlace.pinnedBottom, jumpPlace.top) { jumpAway = false }
        } else if frame.maxY < jumpPlace.top {
            jumpAway = true
        }
    }

    /// The list let the in-list jump row go: it is far off screen. Above means the reader scrolled past it; below
    /// (larger text moved it down before the reader reached it) means there is nothing to pin yet.
    private func jumpRowLeft() {
        if jumpPlace.rowTop < jumpPlace.middle { jumpAway = true }
    }

    /// Scroll the matrix to a function's first row, at the top of the list under the pinned row, and mark its code there:
    /// the function's own header is then just above the screen's edge, and the mark says where the reader is. (A list
    /// honours a top or a bottom anchor exactly and centres anything between, so the header cannot be held in view.)
    private func jump(_ function: FunctionID, _ proxy: ScrollViewProxy) {
        let screen = model.screen("matrix-\(model.matrixView.rawValue)") { MatrixScreen(store: model.store, view: model.matrixView) }
        guard let found = screen.functions.first(where: { $0.function.id == function }), let first = found.rows.first else { return }
        Spoken.arrived(found.function.name)
        let target = MatrixView.rowID(function, first.pillar)
        jumped = function
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut) { proxy.scrollTo(target, anchor: .top) }
        // a list places rows it has not made yet by estimate, so the first scroll can stop short; once the rows exist a
        // second one lands exactly (the fresh-eyes review of build 6, finding 26)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { proxy.scrollTo(target, anchor: .top) }
    }
}

/// Where the matrix's jump row and its pinned copy are on screen. A class, so writing a place redraws nothing.
final class JumpPlace {
    var rowTop: CGFloat = .greatestFiniteMagnitude
    var pinnedBottom: CGFloat = 0
    var top: CGFloat = 0
    var middle: CGFloat = 400
}

/// The matrix's jump row (build 6): the six CSF functions by their codes (GV ID PR DE RS RC), each a control that scrolls
/// the matrix to that function's rows. The codes keep the largest standard text size, as the tab bar's labels do, so all
/// six stay on one row; a long press at the accessibility sizes shows a code in the large content viewer.
struct FunctionJumpRow: View {
    @Environment(AppModel.self) private var model
    let functions: [CSFFunction]
    /// The function the row last jumped to, marked until the reader scrolls on.
    var current: FunctionID?
    var identifier: String
    let jump: (FunctionID) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(functions, id: \.id) { fn in
                Button { jump(fn.id) } label: {
                    Text(fn.id.rawValue).font(DS.style(.subheadline, .semibold))
                        .foregroundStyle(fn.id == current ? Palette.onAccent : Palette.fg)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(fn.id == current ? Palette.accent : Palette.bg3, in: Capsule())
                        .overlay(Capsule().strokeBorder(fn.id == current ? Palette.accent : Palette.line, lineWidth: 1))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(model.store.label("matrixJump")) \(fn.name)")
                .accessibilityAddTraits(fn.id == current ? .isSelected : [])
                .accessibilityIdentifier("\(identifier)-\(fn.id.rawValue)")
                .accessibilityShowsLargeContentViewer { Text("\(fn.id.rawValue) \(fn.name)") }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

/// The system's segmented control; at the accessibility sizes, where a segment's label would be cut, one row per mode
/// with a checkmark on the chosen one, as an inline picker draws it, so the modes still stack one to a line (section 7.7).
struct ModePicker<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var identifier: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            ForEach(options, id: \.0) { value, label in
                Button { selection = value } label: {
                    HStack(spacing: 12) {
                        Text(label).font(DS.style(.body)).foregroundStyle(Palette.fg)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if value == selection {
                            Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Palette.accent).accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(value == selection ? [.isSelected, .isButton] : .isButton)
                .accessibilityIdentifier("\(identifier)-\(value)")
            }
        } else {
            Picker(identifier, selection: $selection) {
                ForEach(options, id: \.0) { value, label in
                    Text(label).tag(value).accessibilityIdentifier("\(identifier)-\(value)")
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("\(identifier)-picker")
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
}

// MARK: Stack

struct StackView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let screen = model.screen("stack") { StackScreen(store: model.store) }
        let onPath = model.pathLayer
        SwiftUI.Section {
            // Round 7: one layout on every width. The iPad drew the layers beside a short AI column tile, which left a
            // hole under the tile (the fresh-eyes review); the column is the row under the layers, as on a phone
            ForEach(screen.layers, id: \.id) { layer in layerLink(layer, onPath: onPath) }
        } footer: {
            ListNote(intro(screen)).font(DS.style(.footnote))
        }
        // the AI column, a sixth row under the layers, tinted as the column and labelled from its content; a section of
        // its own, so its tint never reads as a row left selected
        if let column = screen.column {
            SwiftUI.Section { columnLink(column) }
        }
        // the adversary column (Round 2): the knowledge bases the Frameworks tab places beside the stack, reached from
        // the stack as well, so both tabs draw one map
        let L = model.frameworks
        if !L.adversary.isEmpty, let group = L.adversary.first.flatMap({ L.group($0.group) }) {
            SwiftUI.Section {
                NavigationLink(value: Nav.group(group.id)) {
                    TileRow(icon: RowIcon.adversary, title: TitleCase.apply(L.label("adversaryColumn")), subtitle: L.label("adversaryLine"),
                            detail: L.adversary.count == 1 ? "1 \(L.label("knowledgeBase"))" : "\(L.adversary.count) \(L.label("knowledgeBases"))")
                }
                .accessibilityIdentifier("layer-adversary")
            } footer: {
                ListNote(L.label("stackAgrees"))
            }
        }
    }

    /// The section's footer: how the rows count. What the stack is, is the line under Explore's picker (Round 9).
    private func intro(_ screen: StackScreen) -> String {
        "A framework on more than one layer is counted on each."
    }

    private func layerRow(_ layer: Layer, onPath: String?) -> TileRow {
        // the stack's own frameworks on the layer and the navigator's cards that sit on it, each counted once
        // everything the layer's screen lists, each once: the stack's entries placed on it and the navigator's cards that
        // sit on it and are not one of those entries
        let own = Set(StackScreen.entryIds(layer, store: model.store))
        let n = own.count + model.frameworks.frameworks(onLayer: layer.id).filter { f in f.entityId.map { !own.contains($0) } ?? true }.count
        return TileRow(icon: RowIcon.layer(layer.order), title: TitleCase.apply(layer.name), subtitle: layer.shortQuestion,
                       detail: n == 1 ? "1 framework" : "\(n) frameworks", note: layer.id == onPath ? "On Your Path" : nil)
    }

    private func columnCount(_ column: Layer) -> String {
        let count = StackScreen.entryIds(column, store: model.store).count
        return count == 1 ? "1 entry" : "\(count) entries"
    }

    private func columnRow(_ column: Layer) -> TileRow {
        TileRow(icon: RowIcon.aiColumn, title: TitleCase.apply(column.name), subtitle: column.shortQuestion, detail: columnCount(column))
    }

    private func layerLink(_ layer: Layer, onPath: String?) -> some View {
        NavigationLink(value: Nav.layer(layer.id)) { layerRow(layer, onPath: onPath) }
            .accessibilityHint(layer.question)
            .accessibilityIdentifier("layer-\(layer.id)")
    }

    private func columnLink(_ column: Layer) -> some View {
        let count = StackScreen.entryIds(column, store: model.store).count
        return NavigationLink(value: Nav.layer(column.id)) { columnRow(column) }
            .accessibilityLabel("\(column.name), \(count) entries")
            .accessibilityHint(column.question)
            .accessibilityIdentifier("layer-\(column.id)")
    }
}

// MARK: Matrix

struct MatrixView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    /// On a phone (build 6): the jump row under the model picker, whether it has scrolled away, and the jump itself.
    var jumps = false
    var jumped: FunctionID?
    /// The in-list jump row's place on screen as it moves, and the moment the list lets the row go.
    var jumpRowPlaced: (CGRect) -> Void = { _ in }
    var jumpRowLeft: () -> Void = {}
    var jump: (FunctionID) -> Void = { _ in }

    /// A row's identity in the list: its function and pillar, so every row is its own (a pillar repeats under each
    /// function) and the jump row can scroll to a function's first row before the list has made it.
    static func rowID(_ function: FunctionID, _ pillar: String) -> String { "matrix-\(function.rawValue)-\(pillar)" }

    var body: some View {
        @Bindable var model = model
        let screen = model.screen("matrix-\(model.matrixView.rawValue)") { MatrixScreen(store: model.store, view: model.matrixView) }
        // the view's one line is under Explore's picker (Round 9); the second line that stood here said it again
        SwiftUI.Section {
            ModePicker(options: PillarView.allCases.map { ($0, viewName($0)) }, selection: $model.matrixView, identifier: "pillar-view")
        }
        if jumps {
            // a section of its own, close under the picker, so the picker's card keeps its corners at every text size
            SwiftUI.Section {
                FunctionJumpRow(functions: screen.functions.map(\.function), current: jumped, identifier: "matrix-jump", jump: jump)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    // once this row scrolls away its pinned copy takes over at the top of the screen
                    .background(GeometryReader { g in
                        Color.clear.onChange(of: g.frame(in: .global), initial: true) { _, f in jumpRowPlaced(f) }
                    })
                    .onDisappear { jumpRowLeft() }
            }
            .listSectionSpacing(8)
        }
        ForEach(screen.functions, id: \.function.id) { fn, rows in
            SwiftUI.Section {
                ForEach(rows.map { (id: MatrixView.rowID(fn.id, $0.pillar), row: $0) }, id: \.id) { item in
                    let row = item.row
                    NavigationLink(value: Nav.cell(screen.view, row.pillar, fn.id)) {
                        VStack(alignment: .leading, spacing: 3) {
                            // at the accessibility sizes the capability numbers go under the name, which keeps the width
                            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                                                          : AnyLayout(HStackLayout(alignment: .firstTextBaseline))) {
                                Text(row.crossCutting ? "\(row.name) (\(model.store.label("crossCutting")))" : row.name)
                                    .font(DS.style(.headline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                                if !row.capabilities.isEmpty {
                                    Text("\(model.store.label("capabilities")) \(row.capabilities.joined(separator: " "))")
                                        .font(DS.style(.caption)).foregroundStyle(Palette.fg2)
                                }
                            }
                            ProseText(run: screen.prose[row.line], font: DS.style(.subheadline), color: Palette.fg2, lineSpacing: 2)
                        }
                        .multilineTextAlignment(.leading)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("cell-\(screen.view.rawValue)-\(row.pillar)-\(fn.id.rawValue)")
                }
            } header: {
                ListHeader("\(fn.id.rawValue) \(fn.name)")
            }
        }
    }
}

extension MatrixView {
    /// A view's name for the control: the label before its colon, in Title Case (the counts are in the line above).
    func viewName(_ view: PillarView) -> String {
        let label = model.store.label(view == .dow ? "pillarViewDow" : "pillarViewCisa")
        return TitleCase.apply(String(label.split(separator: ":").first ?? Substring(label)))
    }
}

// MARK: Functions

struct FunctionsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let screen = model.screen("functions") { FunctionsScreen(store: model.store) }
        ForEach(screen.cards, id: \.function.id) { card in
            FunctionSection(card: card, prose: screen.prose)
        }
    }
}

/// One CSF function as a section: its question, where zero trust lands, its categories and, one tap down in the system's
/// disclosure, the pillars.
struct FunctionSection: View {
    @Environment(AppModel.self) private var model
    let card: FunctionsScreen.Card
    let prose: Prose
    @State private var open = false

    var body: some View {
        SwiftUI.Section {
            VStack(alignment: .leading, spacing: 10) {
                ProseText(run: prose[card.question], font: DS.style(.headline), color: Palette.fg)
                VStack(alignment: .leading, spacing: 4) {
                    Text(TitleCase.apply(model.store.label("whereZtLands"))).font(DS.style(.footnote)).foregroundStyle(Palette.fg2)
                    ProseText(run: prose[card.landing], font: DS.style(.subheadline), color: Palette.fg)
                }
                // Round 9: the category codes are identifiers, set as identifiers (the mono face, no capsule). In
                // capsules they had the shape of the app's chips, which open something, and these do not
                FlowLayout(spacing: 12, lineSpacing: 4) {
                    ForEach(card.function.categories, id: \.code) { c in
                        Text(c.code).font(DS.nodeId).foregroundStyle(Palette.fg2)
                            .accessibilityLabel("\(c.code), \(c.name)")
                    }
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("function-\(card.function.id.rawValue)")
            // the pillars one tap down, the row the control (a hidden chevron turns), so nothing in it goes unnamed
            Button { open.toggle() } label: {
                HStack {
                    Text("By Pillar").font(DS.style(.body)).foregroundStyle(Palette.fg)
                        .fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                    Spacer()
                    Disclosure(open: open)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("function-\(card.function.id.rawValue)-pillars")
            if open {
                ForEach(card.pillars, id: \.name) { p in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(DS.style(.subheadline, .semibold)).foregroundStyle(Palette.fg)
                        ProseText(run: prose[p.line], font: DS.style(.subheadline), color: Palette.fg2, lineSpacing: 2)
                    }
                }
            }
        } header: {
            ListHeader("\(card.function.id.rawValue) \(card.function.name)")
        }
    }
}

// MARK: a layer

/// A layer opened from the stack: its question and line, its entries as rows (each opens its card, its short summary
/// beneath), the solutions measured against it and the questions the map answers there. The AI column adds its note and
/// the worked Profile.
struct LayerView: View {
    @Environment(AppModel.self) private var model
    @State private var noteOpen = false
    let id: String

    var body: some View {
        if let screen = model.screen("layer-\(id)", { LayerScreen(store: model.store, id: id) }) {
            let layer = screen.layer
            let p = screen.prose
            ListScreen(eyebrow: layer.isColumn ? nil : "\(model.store.label("layer")) \(layer.order)",
                       title: TitleCase.apply(layer.name), identifier: "layer-screen-\(id)") {
                SwiftUI.Section {
                    VStack(alignment: .leading, spacing: 8) {
                        ProseText(run: p[screen.question], font: DS.style(.headline), color: Palette.fg)
                        ProseText(run: p[screen.oneLiner], font: DS.style(.subheadline), color: Palette.fg2)
                        if let note = screen.note {
                            ProseText(run: p[note], font: DS.style(.subheadline), color: Palette.fg)
                            if let rest = screen.noteRest {
                                if noteOpen { ProseText(run: p[rest], font: DS.style(.subheadline), color: Palette.fg) }
                                Button { noteOpen.toggle() } label: {
                                    Text(noteOpen ? "Show Less" : "Read More").font(DS.style(.subheadline)).foregroundStyle(Palette.accent)
                                        .frame(minHeight: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("layer-note-more")
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                entries(layer.isColumn ? "In the column" : "On this layer", screen.entryIds)
                // one layer model (Round 2): every card of the Frameworks tab that sits here and is not one of the entries above
                let listed = Set(screen.entryIds)
                let more = model.frameworks.frameworks(onLayer: id).filter { f in f.entityId.map { !listed.contains($0) } ?? true }
                if !more.isEmpty {
                    SwiftUI.Section {
                        ForEach(more) { f in FrameworkRow(framework: f, line: f.purpose) }
                    } header: {
                        ListHeader(model.frameworks.label(layer.isColumn ? "alsoInColumn" : "alsoOnLayer"))
                    } footer: {
                        ListNote(model.frameworks.label("alsoOnLayerLine"))
                    }
                }
                if !screen.solutionIds.isEmpty { entries("Validated solutions", screen.solutionIds) }
                if let title = screen.socTitle {
                    SwiftUI.Section {
                        ForEach(Array(screen.soc.enumerated()), id: \.offset) { _, row in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.function).font(DS.style(.headline)).foregroundStyle(Palette.fg)
                                ProseText(run: p[row.outcome], font: DS.style(.subheadline), color: Palette.fg2, lineSpacing: 2)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        ProseText(run: p[title], font: DS.style(.footnote), color: Palette.fg2).accessibilityAddTraits(.isHeader)
                    }
                }
                if !screen.helpers.isEmpty {
                    SwiftUI.Section {
                        ForEach(screen.helpers, id: \.id) { h in HelperRow(helper: h, prose: p) }
                    } header: {
                        ListHeader(model.store.navTitle(.helper))
                    }
                }
            }
        } else {
            Palette.bg
        }
    }

    private func entries(_ title: String, _ ids: [String]) -> some View {
        SwiftUI.Section {
            ForEach(ids, id: \.self) { eid in
                if let e = model.store.entities[eid] {
                    NavigationLink(value: Nav.entity(eid)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.displayName).font(DS.style(.body)).foregroundStyle(Palette.fg)
                            Text(keepWhole(e.shortSummary)).font(DS.style(.footnote)).foregroundStyle(Palette.fg2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 2)
                    }
                    .accessibilityIdentifier("entry-\(eid)")
                }
            }
        } header: {
            ListHeader(title)
        }
    }
}

/// One of the map's questions at a layer, in the system's disclosure: the question opens in place to its answer and the
/// entries it draws on.
struct HelperRow: View {
    @Environment(AppModel.self) private var model
    let helper: LayerScreen.Helper
    let prose: Prose
    @State private var open = false

    var body: some View {
        // the question is the row's control; its answer and entries follow as a row of their own when open
        Button { open.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                ProseText(run: prose[helper.question], font: DS.style(.body), color: Palette.fg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                Disclosure(open: open)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(open ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("helper-\(helper.id)")
        if open {
            VStack(alignment: .leading, spacing: 8) {
                ProseText(run: prose[helper.answer], font: DS.style(.subheadline), color: Palette.fg)
                FlowLayout {
                    ForEach(helper.entityIds, id: \.self) { eid in
                        if let e = model.store.entities[eid] {
                            Button { model.push(.entity(eid)) } label: { Pill(text: e.shortName) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: a cell

struct CellView: View {
    @Environment(AppModel.self) private var model
    let view: PillarView
    let pillar: String
    let function: FunctionID

    var body: some View {
        if let screen = model.screen("cell-\(view.rawValue)-\(pillar)-\(function.rawValue)", {
            CellScreen(store: model.store, view: view, pillar: pillar, function: function)
        }) {
            DetailScreen(eyebrow: "\(screen.function.id.rawValue)\(model.store.label("metaSeparator"))\(screen.function.name)",
                         title: screen.title, identifier: "cell-screen") {
                // Round 7: on the card system, as every other screen (the fresh-eyes review found it bare text on the page)
                ProseText(run: screen.prose[screen.text], font: DS.summary).lxCard()
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: model.store.label("categories")).padding(.leading, 16)
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(screen.categories, id: \.self) { code in
                            let name = screen.function.categories.first { $0.code == code }?.name
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                NodeBadge(id: code)
                                if let name { Text(name).font(DS.style(.subheadline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .lxCard()
                }
                if !screen.capabilities.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: model.store.label(view == .dow ? "capabilities" : "capabilitiesDow")).padding(.leading, 16)
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(screen.capabilities, id: \.self) { c in
                                Text(c).font(DS.style(.subheadline)).foregroundStyle(Palette.fg).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .lxCard()
                    }
                }
            }
        } else {
            Palette.bg
        }
    }
}
