import SwiftUI
import UIKit

/// The app's colours (Round 7, the design pass: one accent and neutrals), each a colour set generated from the web's
/// theme tokens (tools/gen_ios_colors.py): paper in light mode, dial in dark mode, following the system appearance.
/// The accent is the compass green of the icon (the web's --sec-guides); every other colour is a neutral, and red
/// means one thing, a conflict between sources. The section colours (teal, purple), the cyan link, the blue accent
/// and the system tints on icon tiles are no longer read by any view.
enum Palette {
    /// The page.
    static let bg = Color("bg")
    /// Every card and list row.
    static let bg2 = Color("bg-2")
    /// The inset surface: glyph tiles, chips, quiet buttons, a callout inside a card.
    static let bg3 = Color("bg-3")
    static let fg = Color("fg")
    /// Subtitles, labels and meta lines.
    static let fg2 = Color("fg-2")
    static let line = Color("line")
    static let lineStrong = Color("line-strong")
    /// The one accent: the selected tab, the primary button, links and tappable words, progress, the hero's label,
    /// the Next and New marks, Verified.
    static let accent = Color("sec-guides")
    /// The label on the accent (a primary button, a numbered mark).
    static let onAccent = Color("on-sec-guides")
    /// A conflict between sources, and nothing else.
    static let bad = Color("bad")
    /// The compass tile (the mark on its own dark ground, in both appearances).
    static let tileBg = Color("tile-bg")
    static let tileFg = Color("tile-fg")

    /// Every colour set the views read, for the test that each one resolves (the playbook's diagrams keep their own
    /// inks, FigureInk).
    static let names = ["bg", "bg-2", "bg-3", "fg", "fg-2", "line", "line-strong", "sec-guides", "on-sec-guides", "bad", "tile-bg", "tile-fg"]
        + ["accent", "link", "sec-playbook"]
}

/// IBM Plex Sans for text and IBM Plex Mono for the label roles the web gives it. Every face is scaled with Dynamic
/// Type: each size is relative to a system text style. The names are the PostScript names in IBM's own TrueType files.
enum Typo {
    static let sans = "IBMPlexSans", sansSemi = "IBMPlexSans-SmBld", sansBold = "IBMPlexSans-Bold"
    static let mono = "IBMPlexMono", monoMedium = "IBMPlexMono-Medm", monoBold = "IBMPlexMono-Bold"
    static let faces = [sans, sansSemi, sansBold, mono, monoMedium, monoBold]

    static func font(_ face: String, _ size: CGFloat, _ style: Font.TextStyle) -> Font {
        Font.custom(face, size: size, relativeTo: style)
    }

    /// The navigation bar's titles in Plex Sans too, scaled with Dynamic Type by UIKit's font metrics.
    static func uiFont(_ face: String, _ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
        let base = UIFont(name: face, size: size) ?? UIFont.preferredFont(forTextStyle: style)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
    }
}

enum Appearance {
    /// A solid bar in the page colour over a hairline, at rest and while scrolling: text never passes under a
    /// translucent bar, where it would lose its contrast with the page.
    @MainActor static func configure() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(named: "bg")
        nav.shadowColor = UIColor(named: "line")
        let fg = UIColor(named: "fg") ?? .label
        nav.titleTextAttributes = [.font: Typo.uiFont(Typo.sansBold, 17, .headline), .foregroundColor: fg]
        nav.largeTitleTextAttributes = [.font: Typo.uiFont(Typo.sansBold, 34, .largeTitle), .foregroundColor: fg]
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = nav
        bar.compactAppearance = nav
        bar.scrollEdgeAppearance = nav
        bar.compactScrollEdgeAppearance = nav
        // the system's segmented control (Explore, Frameworks) in the app's face too (Round 7), scaled by UIKit's metrics
        let segment = UISegmentedControl.appearance()
        let label: [NSAttributedString.Key: Any] = [.font: Typo.uiFont(Typo.sansSemi, 13, .footnote), .foregroundColor: fg]
        segment.setTitleTextAttributes(label, for: .normal)
        segment.setTitleTextAttributes(label, for: .selected)
    }
}

extension View {
    /// The page's top edge is a hard line under the solid bar, not a soft fade of the text beneath it (iOS 26 and later).
    @ViewBuilder func hardTopEdge() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            self
        }
    }
}

// MARK: framework colours (Lensatic 2.0)

extension UIColor {
    /// An sRGB colour from six hex digits (#0B6B5E); black for anything else.
    convenience init(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let v = digits.count == 6 ? UInt32(digits, radix: 16) ?? 0 : 0
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    /// A colour from the content: its light value on paper and its dark value on the dial, following the system
    /// appearance. Each framework's one colour is such a pair, held to 4.5:1 on both of the app's surfaces by the
    /// battery (tools/check_frameworks.py), so it reads as text, in light and dark, at every size.
    init(light: String, dark: String) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension Framework {
    /// The framework's own colour from the content. Round 7: the app's chrome no longer reads it (identity is the
    /// framework's symbol and name); the website's frameworks page still does, and the battery still holds it to 4.5:1.
    var tone: Color { Color(light: color.light, dark: color.dark) }
}
