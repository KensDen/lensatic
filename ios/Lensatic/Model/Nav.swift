import Foundation

/// The tabs (build 6, Ken's pick of 10 November 2026): Home, My Path, Explore, Search. Home is the first tab and where
/// the app opens; it holds the three doors and what the Library tab held (Saved, Reference, About). Lensatic 2.0 adds
/// Frameworks as the second tab: every framework as a card, with Browse and Compare.
enum AppTab: String, CaseIterable, Hashable, Sendable {
    case home, frameworks, path, explore, search

    var title: String {
        switch self {
        case .home: return "Home"
        case .frameworks: return "Frameworks"
        case .path: return "My Path"
        case .explore: return "Explore"
        case .search: return "Search"
        }
    }

    var icon: IconName {
        switch self {
        case .home: return .home
        case .frameworks: return .cards
        case .path: return .compass
        case .explore: return .layers
        case .search: return .search
        }
    }
}

/// One screen pushed inside a tab (the redesign, R2): an entry's card, a layer, a cell of the matrix, Home's
/// reference screens, the guide and its chapters, the plays and one play, the saved list.
enum Nav: Hashable, Sendable {
    case entity(String)
    case layer(String)
    case cell(PillarView, String, FunctionID)
    case glossary
    case sources
    case about
    case saved
    case guide
    case chapter(String)
    case plays
    case play(String)
    /// The framework navigator (Lensatic 2.0): a framework, one node of its structure, one of its baselines, a
    /// comparison, a readiness check and an answer to where another standard lands.
    case framework(String)
    case node(String, String)
    case baseline(String, String)
    case compare(String)
    case check(String)
    case landing(String)
    /// Round 2: any two cards side by side, and a group of cards opened from Explore (the adversary column).
    case pair(String, String)
    case group(String)
    /// Round 3: the plays that touch a framework.
    case playsOn(String)

    /// The screen as the parts of an address (Target.url), and back.
    var pathParts: [String] {
        switch self {
        case .entity(let id): return ["entity", id]
        case .layer(let id): return ["layer", id]
        case .cell(let v, let p, let f): return ["cell", v.rawValue, p, f.rawValue]
        case .glossary: return ["glossary-list"]
        case .sources: return ["sources"]
        case .about: return ["about"]
        case .saved: return ["saved"]
        case .guide: return ["guide"]
        case .chapter(let id): return ["chapter", id]
        case .plays: return ["plays"]
        case .play(let id): return ["play", id]
        case .framework(let id): return ["framework", id]
        case .node(let f, let n): return ["node", f, n]
        case .baseline(let f, let s): return ["baseline", f, s]
        case .compare(let id): return ["compare", id]
        case .check(let id): return ["check", id]
        case .landing(let id): return ["landing", id]
        case .pair(let a, let b): return ["pair", a, b]
        case .group(let id): return ["group", id]
        case .playsOn(let id): return ["plays-on", id]
        }
    }

    init?(pathParts parts: [String]) {
        switch (parts.first, parts.count) {
        case ("entity", 2): self = .entity(parts[1])
        case ("layer", 2): self = .layer(parts[1])
        case ("cell", 4):
            guard let v = PillarView(rawValue: parts[1]), let f = FunctionID(rawValue: parts[3]) else { return nil }
            self = .cell(v, parts[2], f)
        case ("glossary-list", 1): self = .glossary
        case ("sources", 1): self = .sources
        case ("about", 1): self = .about
        case ("saved", 1): self = .saved
        case ("guide", 1): self = .guide
        case ("chapter", 2): self = .chapter(parts[1])
        case ("plays", 1): self = .plays
        case ("play", 2): self = .play(parts[1])
        // What Changed left the app in Round 9 (Ken's ruling of 7 December 2026): an address that named it opens All
        // Sources, where each source carries its last-verified date
        case ("changes", 1): self = .sources
        case ("framework", 2): self = .framework(parts[1])
        case ("node", 3): self = .node(parts[1], parts[2])
        case ("baseline", 3): self = .baseline(parts[1], parts[2])
        case ("compare", 2): self = .compare(parts[1])
        case ("check", 2): self = .check(parts[1])
        case ("landing", 2): self = .landing(parts[1])
        case ("pair", 3): self = .pair(parts[1], parts[2])
        case ("group", 2): self = .group(parts[1])
        case ("plays-on", 2): self = .playsOn(parts[1])
        default: return nil
        }
    }

    /// The framework a navigator screen belongs to, where it belongs to one (Round 7: the iPad's sidebar keeps its mark
    /// only while the detail pane is inside the picked framework's own tree).
    var frameworkId: String? {
        switch self {
        case .framework(let id), .playsOn(let id): return id
        case .node(let f, _), .baseline(let f, _): return f
        default: return nil
        }
    }

    /// The tab a screen lives under when it is opened from elsewhere (iOS search, a saved item, a link).
    var home: AppTab {
        switch self {
        case .entity, .layer, .cell: return .explore
        case .glossary, .sources, .about, .saved, .guide, .chapter, .plays, .play: return .home
        case .framework, .node, .baseline, .compare, .check, .landing, .pair, .group, .playsOn: return .frameworks
        }
    }
}

/// The Frameworks tab's three views (Lensatic 2.0): every card, two frameworks side by side, and the self-checks.
enum FrameworksMode: String, CaseIterable, Hashable, Sendable {
    case browse, compare, checks
}

/// Explore's three views of the map.
enum ExploreMode: String, CaseIterable, Hashable, Sendable {
    case stack, matrix, functions
}
