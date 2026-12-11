import Foundation

/// The Library's two sections (the redesign, R2), drawn natively: the Zero Trust guide and the Agentic SecOps plays, as
/// tools/build_library.py generates them into each section's own tree (guides/zero-trust/app/guide.json,
/// playbook/app/plays.json), and the umbrella's names for them from hub/site.json. All three are resources by reference,
/// never copies. Nothing here is counted by hand: weeks, groups and plays are counted from these files.
final class Library: Sendable {
    let guide: Guide
    let plays: Plays
    let site: SiteNames

    enum LoadError: Error { case missing(String) }

    static func bundled(_ bundle: Bundle = .main) throws -> Library {
        func data(_ name: String) throws -> Data {
            guard let url = bundle.url(forResource: name, withExtension: "json") else { throw LoadError.missing("\(name).json") }
            return try Data(contentsOf: url)
        }
        return try Library(guide: data("guide"), plays: data("plays"), site: data("site"))
    }

    init(guide: Data, plays: Data, site: Data) throws {
        let decoder = JSONDecoder()
        let names = try decoder.decode(SiteNames.self, from: site)
        // in the app, the app is Lensatic (Round 8): where the guide or a play names the website's map section, the
        // app says its own name
        let said = names.section("maps")?.name ?? ""
        self.guide = try decoder.decode(Guide.self, from: Rules.renamed(guide, from: said, to: names.name))
        self.plays = try decoder.decode(Plays.self, from: Rules.renamed(plays, from: said, to: names.name))
        self.site = names
    }

    // MARK: the guide

    /// The guide's track for a trailhead: the department's and the civilian agencies' have their own; a contractor and
    /// the other two take the private-sector track, which the guide writes for companies, state and local governments and
    /// universities.
    func track(for door: Door.ID) -> Guide.Track? {
        let id: String
        switch door {
        case .dow: id = "dow"
        case .federalCivilian: id = "federal-civilian"
        case .defenseContractor, .cloudProvider, .stateLocal, .industryAcademia: id = "private-sector"
        }
        return guide.tracks.first { $0.id == id } ?? guide.tracks.first
    }

    /// The reader's weeks: the shared core's, then their track's, in order.
    func weeks(for door: Door.ID) -> [Guide.Week] { guide.core + (track(for: door)?.weeks ?? []) }

    /// The key a week's check is kept under: the core's are shared by every track, a track's are its own.
    func weekKey(_ week: Guide.Week, door: Door.ID) -> String {
        guide.core.contains(where: { $0.week == week.week }) ? "core" : (track(for: door)?.id ?? "core")
    }

    // MARK: the plays

    func play(_ id: String) -> Plays.Play? { plays.plays.first { $0.id == id } }

    /// The playbook's actions: the cards of its Action Plan, which gathers every play's actions (87 in v5.4).
    var actionCount: Int { play("actionplan")?.blocks.reduce(0) { $0 + $1.cards.count } ?? 0 }

    func group(of id: String) -> Plays.Group? { plays.groups.first { $0.playIds.contains(id) } }

    func plays(in group: Plays.Group) -> [Plays.Play] { group.playIds.compactMap(play) }
}

/// One block of a guide chapter or a play, in the generator's few kinds.
struct LibraryBlock: Decodable, Sendable {
    enum Kind: String, Decodable, Sendable { case heading, text, callout, list, cards, table, stats, links, figure }

    /// One of the playbook's diagrams (R3): its accessible name, its description for VoiceOver (R4), and either its PNG
    /// in the bundle's figures folder (dark, and light under light/) with its size, or, for the six small ones the app
    /// draws itself (R4), the website's caption shown under it.
    struct Figure: Sendable {
        let id: String
        let alt: String
        let description: String
        let native: Bool
        let caption: String?
        /// A native figure's own words, in drawing order, each from the playbook's source.
        let parts: [String]
        let width: Int
        let height: Int
    }

    struct Card: Decodable, Sendable {
        let eyebrow: String?
        let title: String
        let text: String?
        let bullets: [String]?
        /// Each bullet's run-in label, or "" (R3).
        let leads: [String]?
        let meta: String?
        let url: String?
        /// The play an Action Plan card comes from (R3), which it opens.
        let play: String?
    }

    struct Stat: Decodable, Sendable { let value, label, source: String }
    struct Link: Decodable, Sendable { let label, url: String }
    struct Row: Decodable, Sendable {
        let cells: [String]
        let url: String?
    }

    let kind: Kind
    let heading: String?
    /// A run-in label set bold before the text ("What it is."), kept apart by the generator (R3).
    let lead: String?
    let text: String?
    let label: String?
    let level: Int?
    let ordered: Bool
    let url: String?
    let columns: [String]
    let rows: [Row]
    let lines: [String]
    /// Each list item's run-in label, or "" (R3).
    let leads: [String]
    let cards: [Card]
    let stats: [Stat]
    let links: [Link]
    let figure: Figure?

    private enum CodingKeys: String, CodingKey { case type, heading, lead, text, label, level, ordered, url, columns, rows, items, leads, figure, alt, description, native, caption, parts, width, height }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(Kind.self, forKey: .type)
        heading = try c.decodeIfPresent(String.self, forKey: .heading)
        lead = try c.decodeIfPresent(String.self, forKey: .lead)
        text = try c.decodeIfPresent(String.self, forKey: .text)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        level = try c.decodeIfPresent(Int.self, forKey: .level)
        ordered = try c.decodeIfPresent(Bool.self, forKey: .ordered) ?? false
        url = try c.decodeIfPresent(String.self, forKey: .url)
        columns = try c.decodeIfPresent([String].self, forKey: .columns) ?? []
        rows = try c.decodeIfPresent([Row].self, forKey: .rows) ?? []
        lines = kind == .list ? try c.decode([String].self, forKey: .items) : []
        leads = try c.decodeIfPresent([String].self, forKey: .leads) ?? []
        cards = kind == .cards ? try c.decode([Card].self, forKey: .items) : []
        stats = kind == .stats ? try c.decode([Stat].self, forKey: .items) : []
        links = kind == .links ? try c.decode([Link].self, forKey: .items) : []
        if kind == .figure {
            let native = try c.decodeIfPresent(Bool.self, forKey: .native) ?? false
            figure = Figure(id: try c.decode(String.self, forKey: .figure), alt: try c.decode(String.self, forKey: .alt),
                            description: try c.decode(String.self, forKey: .description), native: native,
                            caption: native ? try c.decode(String.self, forKey: .caption) : nil,
                            parts: native ? try c.decode([String].self, forKey: .parts) : [],
                            width: native ? 0 : try c.decode(Int.self, forKey: .width), height: native ? 0 : try c.decode(Int.self, forKey: .height))
        } else {
            figure = nil
        }
    }

    /// Every word the block shows, for search.
    /// The block's running text alone: headings, paragraphs, lists and cards, without table cells, links, stats or
    /// figures (Search's excerpts, R5).
    var proseText: String {
        var out = [heading, lead, text, label].compactMap { $0 } + leads + lines
        for c in cards { out += [c.title, c.text].compactMap { $0 } + (c.leads ?? []) + (c.bullets ?? []) }
        // one line each (Round 4): a heading is not a sentence, so Search's excerpt must not run it into the next one
        return out.joined(separator: "\n")
    }

    var searchText: String {
        var out = [heading, lead, text, label].compactMap { $0 } + columns + rows.flatMap(\.cells) + leads + lines
        for c in cards { out += [c.eyebrow, c.title, c.text, c.meta].compactMap { $0 } + (c.leads ?? []) + (c.bullets ?? []) }
        out += stats.flatMap { [$0.value, $0.label] } + links.map(\.label) + [figure?.alt, figure?.caption].compactMap { $0 }
        return out.joined(separator: " ")
    }
}

struct Guide: Decodable, Sendable {
    struct Week: Decodable, Sendable, Hashable {
        let week: Int
        let read: String
        let apply: String
        let check: String
    }

    struct Track: Decodable, Sendable {
        let id: String
        let name: String
        let weeks: [Week]
    }

    struct Chapter: Decodable, Sendable, Identifiable {
        let id: String
        /// A numbered part's number ("Part 1"), kept apart from its title by the generator (R3).
        let part: String?
        let title: String
        let summary: String?
        let outline: [Outline]
        let blocks: [LibraryBlock]

        /// The chapter's title on screen, in Title Case (nit 1).
        var displayTitle: String { TitleCase.apply(title) }
    }

    let edition: String
    let core: [Week]
    let tracks: [Track]
    let chapters: [Chapter]

    func chapter(_ id: String) -> Chapter? { chapters.first { $0.id == id } }
}

/// A section of a chapter or a play (R3): its heading and the block it opens at.
struct Outline: Decodable, Sendable, Hashable {
    let title: String
    let block: Int
    /// The card in the block, for a chapter outlined by its cards.
    let card: Int?

    /// The entry as shown: in Title Case, as the heading it names is shown (Round 9).
    var displayTitle: String { TitleCase.apply(title) }

    /// The place on screen the entry scrolls to.
    var anchor: String { card.map { "block-\(block)-card-\($0)" } ?? "block-\(block)" }
}

struct Plays: Decodable, Sendable {
    struct Group: Decodable, Sendable, Hashable {
        let label: String
        let playIds: [String]
    }

    struct Play: Decodable, Sendable, Identifiable {
        let id: String
        let name: String
        let title: String
        let subtitle: String
        let summary: String?
        let outline: [Outline]
        let blocks: [LibraryBlock]
    }

    /// The day the playbook's text last changed (Round 4), for the plays screen's "as of" line.
    let asOf: String?
    let groups: [Group]
    let plays: [Play]
}

/// The umbrella's names, from hub/site.json: each section's name, the guide's name and shape, and the playbook's title.
struct SiteNames: Decodable, Sendable {
    /// The hub's byline ("By Ken Connell"), which the plays screen's "as of" line opens with (Round 4).
    struct Byline: Decodable, Sendable { let text: String }
    let byline: Byline?
    /// The umbrella's own name, and the app's (Lensatic).
    let name: String
    struct SectionInfo: Decodable, Sendable {
        let key: String
        let name: String
        let line: String
        /// The section's purpose, said on the screen its Library card opens (content release 1.0.1, 4.5); a count in it is
        /// a placeholder ({actions}), filled from the files, never typed.
        let intro: String?
    }

    struct GuideInfo: Decodable, Sendable {
        let key: String
        let name: String
        /// The guide's title wherever it stands alone (6.20: Zero Trust Study Route).
        let title: String
        let line: String
    }

    struct Card: Decodable, Sendable {
        let title: String
        let lede: String
    }

    let sections: [SectionInfo]
    let guides: [GuideInfo]
    /// The word over the hub's About blocks, and over Home's About rows (build 6).
    let aboutLabel: String
    let labels: [String: String]
    let cards: [String: Card]

    func section(_ key: String) -> SectionInfo? { sections.first { $0.key == key } }

    /// The Field Guides section's name, and the playbook section's: read here, never typed in the app.
    var guidesName: String { section("guides")?.name ?? "" }
    var playsName: String { section("playbook")?.name ?? "" }
    /// The playbook's own title (Agentic SecOps).
    var playsTitle: String { cards["playbook"]?.title ?? "" }
    var guideName: String { guides.first?.name ?? "" }
    /// The guide's title wherever it stands alone, on its card and its screen (6.20, Ken's ruling of 7 November 2026: a name
    /// that reads as study, Zero Trust Study Route; the eight weeks stay in the progress line and the prose).
    var guideTitle: String { guides.first?.title ?? guideName }

    /// A section's intro with its counts filled in: {actions}, the playbook's actions, counted from its Action Plan.
    func intro(_ key: String, actions: Int) -> String? {
        section(key)?.intro?.replacingOccurrences(of: "{actions}", with: String(actions))
    }
}
