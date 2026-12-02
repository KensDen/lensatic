import SwiftUI

/// A pushed screen as the redesign draws them (R2): a round back button and any trailing controls on one row, an
/// eyebrow over the title, then the content, on the ground colour, scrolling. The system bar steps aside, as on the card.
struct DetailScreen<Trailing: View, Content: View>: View {
    var eyebrow: String?
    let title: String
    var identifier: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button { dismiss() } label: { CircleIconLabel(icon: .chevronLeft) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Back")
                        .accessibilityIdentifier("back")
                    Spacer()
                    trailing
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let eyebrow { Eyebrow(text: eyebrow, small: true) }
                    Text(keepWhole(title)).font(DS.cardTitle).foregroundStyle(Palette.fg)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("screen-title")
                }
                content
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: LxListSurface.page, alignment: .leading)
            .frame(maxWidth: .infinity)
            .environment(\.scrollProxy, proxy)
        }
        // a screen scrolled under the status bar meets a hard edge in the page colour, never the clock over text
        .hardTopEdge()
        #if DEBUG
        .task {
            if let target = AppModel.debugScrollTo {
                try? await Task.sleep(for: .milliseconds(600))
                proxy.scrollTo(target, anchor: .top)
            }
        }
        #endif
        }
        .background(Palette.bg)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

/// A pushed screen as a system inset-grouped list (content release 1.0.1, section 7: the screens Explore owns): the
/// detail screen's header, the way back, the section eyebrow and the title, then the screen's own sections, on the
/// app's own surfaces (lxListSurface).
struct ListScreen<Body: View>: View {
    var eyebrow: String?
    let title: String
    /// The title as VoiceOver says it, where that is more than what is drawn (an element's identifier with its level).
    var spoken: String?
    var identifier: String
    /// Whether the screen's first section has a header of its own (Round 8): the header then stands in the gap the
    /// list leaves above a section, and no more is added after the title's clearance.
    var firstHasHeader = false
    /// What the bookmark beside the way back saves (Lensatic 2.0, Round 2: a framework's screen); none on most screens.
    var saves: SavedItem?
    @ViewBuilder var sections: Body
    @Environment(\.dismiss) private var dismiss
    /// The first screen of the iPad's detail pane (Round 3): there is nothing to go back to, so no way back is drawn.
    @Environment(\.paneRoot) private var paneRoot
    /// How far the title's last line stands above the header row's lower edge (Round 8), and the gap left under the row.
    static var cornerClear: CGFloat { 18 }
    static var afterHeader: CGFloat { 17 }

    var body: some View {
        List {
            Group {
                SwiftUI.Section {
                    VStack(alignment: .leading, spacing: 12) {
                        // the row is kept on the pane's first screen too, empty where it holds no control (Round 7, the
                        // fresh-eyes review): without it the title sat 40 points higher there than on every pushed
                        // screen, and the list's rounded row clipped the eyebrow's first letter at its corner
                        HStack(spacing: 12) {
                            if !paneRoot {
                                Button { dismiss() } label: { CircleIconLabel(icon: .chevronLeft) }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Back")
                                    .accessibilityIdentifier("back")
                                    .lxHover()
                            }
                            Spacer()
                            if let saves { BookmarkButton(item: saves) }
                        }
                        .frame(minHeight: 44)
                        VStack(alignment: .leading, spacing: 4) {
                            // Round 7: one screen header, here and on DetailScreen: the mono eyebrow over the title
                            if let eyebrow { Eyebrow(text: eyebrow, small: true) }
                            Text(keepWhole(title)).font(DS.cardTitle).foregroundStyle(Palette.fg)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(spoken ?? title)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("screen-title")
                        }
                    }
                    // Round 8: the title's last line stands clear of the row's rounded lower corner, which cut the
                    // first letter's foot (the A of About, the F of Framework); the section then sits closer to what
                    // follows, so the screen's first card stays where it was
                    .padding(.bottom, ListScreen.cornerClear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .listSectionSpacing(firstHasHeader ? 0 : ListScreen.afterHeader)
                sections
            }
            .lxRows()
        }
        .listStyle(.insetGrouped)
        #if DEBUG
        // the captures (Round 4): -LensaticScrollTo reaches a list screen's row too, by the row's id
        .debugScrollTo()
        #endif
        .lxListSurface()
        // the back button starts close under the status bar, as on the card and the reading screens: the list's own top
        // margin left an empty band above it (the fresh-eyes review of build 6, finding 16)
        .contentMargins(.top, 0, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 44)
        .hardTopEdge()
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

/// The scroll view a screen's content sits in, so a control inside it can scroll to a place (the outline, R3).
extension EnvironmentValues {
    @Entry var scrollProxy: ScrollViewProxy?
    /// True on the first screen of the iPad's detail pane (Round 3), and only there: a pushed screen sets it back.
    @Entry var paneRoot: Bool = false
}

extension View {
    /// The pointer's highlight on a control (Round 3: the iPad with a trackpad or a mouse); nothing on a touch screen.
    func lxHover() -> some View { hoverEffect(.highlight) }
}

extension DetailScreen where Trailing == EmptyView {
    init(eyebrow: String? = nil, title: String, identifier: String, @ViewBuilder content: () -> Content) {
        self.init(eyebrow: eyebrow, title: title, identifier: identifier, trailing: { EmptyView() }, content: content)
    }
}

/// The bookmark: saves the item to Home's Saved list, or takes it off (Framework.dc.html's filled mark when saved).
struct BookmarkButton: View {
    @Environment(AppModel.self) private var model
    let item: SavedItem
    var compact = false
    // grows with the text as the other round buttons do (R4), from 44 points to at most 60
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44

    var body: some View {
        let saved = model.progress.isSaved(item)
        let d = min(max(side, 44), 60), glyph = 20 * d / 44
        Button { model.progress.toggleSaved(item) } label: {
            ZStack {
                if saved {
                    IconShape(paths: IconName.bookmark.paths).fill(Palette.accent).frame(width: glyph, height: glyph)
                } else {
                    IconShape(paths: IconName.bookmark.paths)
                        .stroke(Palette.fg, style: StrokeStyle(lineWidth: 2 * glyph / 24, lineCap: .round, lineJoin: .round))
                        .frame(width: glyph, height: glyph)
                }
            }
            .accessibilityHidden(true)
            .frame(width: d, height: d)
            .background(compact ? Color.clear : Palette.bg2, in: Circle())
            .overlay(Circle().strokeBorder(compact ? Color.clear : Palette.line, lineWidth: 1))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(saved ? "Saved" : "Save")
        .accessibilityHint(saved ? "Removes it from Saved on Home" : "Adds it to Saved on Home")
        .accessibilityAddTraits(saved ? .isSelected : [])
        .accessibilityIdentifier("bookmark")
        .accessibilityShowsLargeContentViewer()
    }
}

/// A small caps label with a count at its end (SAVED 4).
struct CountedLabel: View {
    let text: String
    let count: Int

    var body: some View {
        // one element that reads as it shows: the label, then the count
        HStack(alignment: .firstTextBaseline) {
            SectionLabel(text: text)
            Spacer()
            Text("\(count)").font(DS.sectionLabel).foregroundStyle(Palette.fg2)
        }
        .sectionInset()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A row in a list of results or saved items: a title and a line under it, an optional colour bar at the lead, on a
/// card. The whole row is one control.
struct ResultRow: View {
    let title: String
    var line: String?
    var bar: Color?
    /// A chevron at the end, for a row that opens a list.
    var trailing = false

    var body: some View {
        HStack(spacing: 12) {
            if let bar {
                RoundedRectangle(cornerRadius: 3).fill(bar).frame(width: 6, height: 28).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(noOrphan(keepWhole(title))).font(DS.style(.body)).foregroundStyle(Palette.fg)
                if let line, !line.isEmpty { Text(noOrphan(keepWhole(line))).font(DS.style(.subheadline)).foregroundStyle(Palette.fg2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            if trailing { Chevron() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 44)
        .card()
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// The app's own surfaces on a system inset-grouped list (Ken's ruling, 7 November 2026, over section 7.6 of the
/// content release prompt): the list keeps its structure, but its grouped background gives way to the page colour
/// (Palette.bg), so Library, Explore and the layer screens match Welcome, Search, My Path and the rest, and the tab bar,
/// in light and dark. The rows take the card fill and the separators the palette's line through lxRows.
extension View {
    func lxListSurface() -> some View { modifier(LxListSurface()) }

    /// Every row inside: the card fill (Palette.bg2, the fill of .card()) and the palette's hairline for the separators.
    /// A row that sets its own background (a header on the page colour, the AI column's tint) keeps it.
    func lxRows() -> some View {
        listRowBackground(Palette.bg2).listRowSeparatorTint(Palette.line).listSectionSeparatorTint(Palette.line)
    }
}

/// A system list on the app's page (Round 7): the page colour under it, and the one column every screen keeps. The
/// margin is 20 points on a phone, a system list's as a plain page's; where the screen is wider than the reading column
/// (the iPad's single-pane screens) the margins grow so the list is the same 720-point column the plain pages are, and
/// a pushed screen's back button does not jump sideways between a list and a page (the fresh-eyes review).
struct LxListSurface: ViewModifier {
    static let column: CGFloat = 720
    /// The same column on a plain page, which carries its own 20-point padding inside its width.
    static let page: CGFloat = column + 40
    @State private var width: CGFloat = 0

    func body(content: _ViewModifier_Content<LxListSurface>) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Palette.bg)
            .contentMargins(.horizontal, max(20, (width - LxListSurface.column) / 2), for: .scrollContent)
            .background(GeometryReader { g in
                Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { _, w in width = w }
            })
    }
}
