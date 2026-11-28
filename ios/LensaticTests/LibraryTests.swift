import SwiftUI
import XCTest
@testable import Lensatic

/// The redesign's second round (R2): the short texts, search and its ranking, saved items, the Spotlight entries and
/// the Library's guide and plays. Every expected count is read from the bundled files.
@MainActor
final class LibraryTests: XCTestCase {
    static let store = try! ContentStore.bundled()
    static let library = try! Library.bundled()
    var store: ContentStore { Self.store }
    var library: Library { Self.library }
    var entries: [Entity] { store.frameworks + store.sources + store.solutions }

    func tempStore() -> ProgressStore {
        ProgressStore(url: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("lensatic-tests-\(UUID().uuidString)")
            .appendingPathComponent("progress.json"))
    }

    func door(_ id: Door.ID) throws -> Door { try XCTUnwrap(store.content.doors.first { $0.id == id }) }

    // MARK: short text (content 1.2.19)

    /// The rules tools/validate.py holds the short texts to, checked again on what the app decoded: a short summary on
    /// every entry, a short note exactly where the note runs past 160 characters, the limits, the writing rules, and no
    /// number the long text does not state.
    func testShortTextsKeepTheirRules() throws {
        let numbers = try NSRegularExpression(pattern: #"\d+(?:\.\d+)*"#)
        func nums(_ s: String) -> [String] {
            numbers.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { String(s[Range($0.range, in: s)!]) }
        }
        for e in entries {
            XCTAssertLessThanOrEqual(e.shortSummary.count, 140, e.id)
            XCTAssertLessThan(e.shortSummary.count, e.oneLiner.count, "\(e.id): the short summary is not shorter")
            XCTAssertEqual(e.shortNote != nil, (e.note?.count ?? 0) > 160, "\(e.id): a short note only where the note is long")
            for (short, long) in [(e.shortSummary, e.oneLiner), (e.shortNote ?? "", e.note ?? "")] where !short.isEmpty {
                XCTAssertLessThanOrEqual(short.count, 160, e.id)
                XCTAssertFalse(short.contains("\u{2014}") || short.contains("\u{2013}"), "\(e.id): a dash")
                XCTAssertFalse(short.unicodeScalars.contains { $0.properties.isEmojiPresentation }, "\(e.id): an emoji")
                XCTAssertTrue(short.hasSuffix(".") && !short.hasSuffix(".."), "\(e.id): ends in one full stop")
                for n in nums(short) { XCTAssertTrue(nums(long).contains(n), "\(e.id): \(n) is not in the long text") }
            }
        }
    }

    /// How many lines a text takes in the app's own type at a width, laid out by SwiftUI as the screen lays it out.
    func lines(_ text: String, font: Font, spacing: CGFloat, width: CGFloat) -> Int {
        func height(_ s: String) -> CGFloat {
            let view = Text(keepWhole(s)).font(font).lineSpacing(spacing).fixedSize(horizontal: false, vertical: true)
                .frame(width: width, alignment: .leading)
            let host = UIHostingController(rootView: view)
            return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        }
        let one = height("A")
        return Int(((height(text) + spacing) / (one + spacing)).rounded())
    }

    /// On a 390-point phone at the default text size, the card's short summary (350 points wide) takes at most three
    /// lines and the Sources sheet's short note (318 points, the sheet less its margins and the card's padding, in the one
    /// subtitle size since Round 7) at most four, and neither ends on one word: dropping the last word must not take a
    /// line away, unless the screen itself keeps the last two words together (noOrphan, as it does for a short note).
    func testShortTextsFitAPhoneWithNoOneWordLastLine() {
        let cases: [(String, String, Font, CGFloat, CGFloat, Int)] = entries.flatMap { e in
            [(e.id, e.shortSummary, DS.summary, 4, 350, 3)] + (e.shortNote.map { [(e.id + " note", $0, DS.note, 2, 318, 4)] } ?? [])
        }
        // the measure agrees with the card as the simulator draws it: this summary takes three lines across 350 points
        let strategy = store.entities["dod-zt-strategy"]?.shortSummary ?? ""
        XCTAssertEqual(lines(strategy, font: DS.summary, spacing: 4, width: 350), 3)
        XCTAssertEqual(lines(strategy, font: DS.summary, spacing: 4, width: 1000), 1)
        for (id, text, font, spacing, width, most) in cases {
            let n = lines(text, font: font, spacing: spacing, width: width)
            print("SHORT \(id): \(n) lines")
            XCTAssertLessThanOrEqual(n, most, "\(id): \(n) lines")
            if n > 1, !(id.hasSuffix(" note") && noOrphan(text) != text) {
                let shorter = text.split(separator: " ").dropLast().joined(separator: " ")
                XCTAssertEqual(lines(shorter, font: font, spacing: spacing, width: width), n, "\(id) ends on one word")
            }
        }
    }

    // MARK: search

    var index: SearchIndex { SearchIndex(store: store, library: library, door: try? door(.dow), labels: .init()) }

    func testSearchFindsEveryKindAndGroupsThemInOrder() throws {
        let groups = index.search("overlays")
        XCTAssertEqual(groups.first?.kind, .framework)
        XCTAssertEqual(groups.first?.results.first?.id, "entity:dod-zt-overlays", "the entry named for the word comes first")
        XCTAssertTrue(groups.contains { $0.kind == .step }, "the step that names the overlays is on the path")
        XCTAssertEqual(groups.map(\.kind), groups.map(\.kind).sorted(), "groups keep the kinds' order")
        XCTAssertEqual(index.search("containment").first { $0.kind == .play }?.results.first?.id, "play:containment")
        XCTAssertEqual(index.search("CUI").first { $0.kind == .term }?.results.first?.id, "term:cui")
        XCTAssertNotNil(index.search("weekly plan").first { $0.kind == .guide })
        XCTAssertTrue(index.search("   ").isEmpty)
        XCTAssertTrue(index.search("zzqx").isEmpty)
    }

    func testAChapterOrPlayFoundInItsBodySaysWhy() throws {
        // the chapter that mentions the overlays in its prose says so; one that names them only in a table does not (R5)
        let hits = try XCTUnwrap(index.search("overlays").first { $0.kind == .guide }?.results)
        let line = try XCTUnwrap(hits.lazy.compactMap { SearchIndex.excerpt($0, query: "overlays") }.first)
        XCTAssertTrue(line.localizedCaseInsensitiveContains("overlays"), line)
        XCTAssertLessThan(line.count, 200)
        XCTAssertFalse(line.hasPrefix("\u{2026}"), "an excerpt starts at its sentence (build 6): \(line)")
        let titled = try XCTUnwrap(index.search("containment").first { $0.kind == .play }?.results.first)
        XCTAssertNil(SearchIndex.excerpt(titled, query: "containment"), "a title match needs no excerpt")
    }

    /// An excerpt comes from a chapter's or a play's prose, never a source table's row (R5, item 23): the guide's
    /// archived-copy row is found, and says nothing of its address.
    func testAnExcerptIsNeverASourceRow() throws {
        let hit = try XCTUnwrap(index.search("wayback").first { $0.kind == .guide }?.results.first, "the row's words are still searched")
        let line = SearchIndex.excerpt(hit, query: "wayback")
        XCTAssertFalse(line?.contains("web.archive.org") ?? false, line ?? "")
        for group in index.search("archive") {
            for item in group.results {
                XCTAssertFalse(SearchIndex.excerpt(item, query: "archive")?.contains("web.archive.org") ?? false, item.id)
            }
        }
    }

    func testEntryNamesShowInTitleCase() {
        XCTAssertEqual(store.entities["nsa-zt"]?.displayName, "NSA Zero Trust Guidance Series")
        XCTAssertEqual(store.entities["dod-zt-strategy"]?.displayName, store.entities["dod-zt-strategy"]?.name, "a name already in Title Case is kept")
    }

    func testSearchRanksTitleOverBodyAndWholeWordsOverParts() {
        func item(_ id: String, title: String, body: String = "") -> SearchIndex.Item {
            .init(kind: .framework, id: id, title: title, subtitle: "", aliases: [], body: body, opens: .nav(.entity(id)))
        }
        let i = SearchIndex(items: [item("body", title: "Something else", body: "zero trust in the body"),
                                    item("part", title: "Trustworthy systems"),
                                    item("word", title: "Zero Trust Strategy"),
                                    item("exact", title: "Zero trust")])
        XCTAssertEqual(i.search("zero trust").first?.results.map(\.id), ["exact", "word", "body"])
        XCTAssertEqual(i.search("trust").first?.results.map(\.id), ["exact", "word", "part", "body"])
        // every word must match somewhere; case and accents do not matter
        XCTAssertEqual(i.search("ZÉRO strategy").first?.results.map(\.id), ["word"])
        XCTAssertEqual(SearchIndex.fold("SP 800-207, Rev. 1"), "sp 800 207 rev 1")
    }

    func testOnlyTheReadersStepsAreSearched() throws {
        let none = SearchIndex(store: store, library: library, door: nil, labels: .init())
        XCTAssertFalse(none.items.contains { $0.kind == .step })
        let dow = try door(.dow)
        XCTAssertEqual(index.items.filter { $0.kind == .step }.count, dow.steps.count)
        XCTAssertEqual(index.items.filter { $0.kind == .framework }.count, entries.count)
        XCTAssertEqual(index.items.filter { $0.kind == .play }.count, library.plays.plays.count)
        XCTAssertEqual(index.items.filter { $0.kind == .guide }.count, library.guide.chapters.count)
        XCTAssertEqual(index.items.filter { $0.kind == .term }.count, store.terms.count)
    }

    // MARK: saved

    func testSavedItemsKeepTheirOrderAndSurviveARelaunch() throws {
        let p = tempStore()
        let items: [SavedItem] = [.entity("dod-zt-strategy"), .play("containment"), .step(.dow, 5)]
        for i in items { p.toggleSaved(i) }
        XCTAssertEqual(p.saved, items.reversed(), "newest first")
        XCTAssertTrue(p.isSaved(.play("containment")))
        p.toggleSaved(.play("containment"))
        XCTAssertFalse(p.isSaved(.play("containment")))
        let again = ProgressStore(url: try XCTUnwrap(p.url))
        XCTAssertEqual(again.saved, [.step(.dow, 5), .entity("dod-zt-strategy")])
        for i in items { XCTAssertEqual(SavedItem(key: i.key), i) }
        for bad in ["", "entity:", "step:dow", "step:nowhere:1", "step:dow:x", "play", "other:x"] { XCTAssertNil(SavedItem(key: bad), bad) }
    }

    func testAnR1FileReadsWithNothingSaved() {
        let state = ProgressStore.state(from: Data(#"{"door":"dow","checked":{"dow":[1]}}"#.utf8))
        XCTAssertEqual(state, .init(door: "dow", checked: ["dow": [1]]))
        XCTAssertTrue(state.saved.isEmpty)
        XCTAssertTrue(state.weeks.isEmpty)
    }

    func testTheLibraryDescribesEachSavedItemFromTheContent() throws {
        let model = AppModel(store: store, library: library, progress: tempStore())
        let e = try XCTUnwrap(store.entities["dod-zt-strategy"])
        XCTAssertEqual(model.describe(.entity(e.id))?.title, e.displayName)
        XCTAssertEqual(model.describe(.entity(e.id))?.line, "Framework\(store.label("metaSeparator"))\(store.layerTag(e.layerId) ?? "")")
        let play = try XCTUnwrap(library.play("containment"))
        XCTAssertEqual(model.describe(.play("containment"))?.title, play.name)
        XCTAssertTrue(model.describe(.play("containment"))?.line.hasSuffix(library.group(of: "containment")?.label ?? "-") == true)
        XCTAssertEqual(model.describe(.step(.dow, 5))?.title, try door(.dow).steps[4].title)
        XCTAssertNil(model.describe(.entity("nothing")))
        XCTAssertNil(model.describe(.step(.dow, 99)))
    }

    // MARK: Spotlight

    func testSpotlightIndexesEveryEntryTheReadersStepsAndEveryPlay() throws {
        let dow = try door(.dow)
        let all = Spotlight.entries(store: store, library: library, door: dow)
        XCTAssertEqual(all.filter { $0.domain == Spotlight.entities }.count, entries.count)
        XCTAssertEqual(all.filter { $0.domain == Spotlight.steps }.map(\.id), dow.steps.map { SavedItem.step(.dow, $0.order).key })
        XCTAssertEqual(all.filter { $0.domain == Spotlight.plays }.count, library.plays.plays.count)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "identifiers are unique")
        XCTAssertTrue(all.allSatisfy { SavedItem(key: $0.id) != nil }, "every identifier opens as a saved item does")
        XCTAssertFalse(Spotlight.entries(store: store, library: library, door: nil).contains { $0.domain == Spotlight.steps })
        let item = Spotlight.item(try XCTUnwrap(all.first))
        XCTAssertEqual(item.uniqueIdentifier, all.first?.id)
        XCTAssertEqual(item.attributeSet.title, all.first?.title)
    }

    func testASpotlightTapOpensTheItem() throws {
        let p = tempStore()
        p.choose(.dow)
        let model = AppModel(store: store, library: library, progress: p)
        model.openSpotlight("entity:sp800-207")
        XCTAssertEqual(model.tab, .explore)
        XCTAssertEqual(model.paths[.explore], [.entity("sp800-207")])
        model.openSpotlight("play:containment")
        XCTAssertEqual(model.tab, .home)
        XCTAssertEqual(model.paths[.home], [.play("containment")])
        model.openSpotlight("step:dow:4")
        XCTAssertEqual(model.tab, .path)
        XCTAssertEqual(model.pathFocus, 4)
        model.openSpotlight("play:no-such-play")
        XCTAssertEqual(model.tab, .path, "an unknown item changes nothing")
    }

    // MARK: the guide and the plays

    func testTheGuideHasEightWeeksForEveryTrailhead() throws {
        for d in store.content.doors {
            let weeks = library.weeks(for: d.id)
            XCTAssertEqual(weeks.map(\.week), Array(1...weeks.count), d.id.rawValue)
            XCTAssertEqual(weeks.count, 8)
            XCTAssertTrue(weeks.allSatisfy { !$0.read.isEmpty && !$0.apply.isEmpty && !$0.check.isEmpty })
        }
        XCTAssertEqual(library.track(for: .dow)?.id, "dow")
        XCTAssertEqual(library.track(for: .defenseContractor)?.id, "private-sector")
        // the core's weeks are shared: marking week 1 on one trailhead marks it on all
        let w1 = try XCTUnwrap(library.weeks(for: .dow).first)
        XCTAssertEqual(library.weekKey(w1, door: .dow), library.weekKey(w1, door: .federalCivilian))
        let w5 = try XCTUnwrap(library.weeks(for: .dow).first { $0.week == 5 })
        XCTAssertNotEqual(library.weekKey(w5, door: .dow), library.weekKey(w5, door: .federalCivilian))
        XCTAssertFalse(library.guide.chapters.isEmpty)
        XCTAssertTrue(library.guide.chapters.allSatisfy { !$0.blocks.isEmpty })
    }

    func testEveryPlayIsInOneGroupAndNoTextCarriesAnEmojiOrADash() {
        let grouped = library.plays.groups.flatMap(\.playIds)
        XCTAssertEqual(grouped.count, Set(grouped).count)
        XCTAssertEqual(Set(grouped), Set(library.plays.plays.map(\.id)))
        let texts = library.plays.plays.flatMap { [$0.name, $0.title, $0.subtitle] + $0.blocks.map(\.searchText) }
            + library.guide.chapters.flatMap { [$0.title] + $0.blocks.map(\.searchText) } + library.plays.groups.map(\.label)
        for t in texts {
            XCTAssertFalse(t.unicodeScalars.contains { $0.properties.isEmojiPresentation }, String(t.prefix(60)))
            XCTAssertFalse(t.contains("\u{2014}"), String(t.prefix(60)))
        }
        XCTAssertFalse(library.plays.groups.contains { $0.label.contains("&") })
    }

    func testTheSectionNamesComeFromTheSiteFile() {
        let site = library.site
        XCTAssertFalse(site.guidesName.isEmpty)
        XCTAssertFalse(site.playsName.isEmpty)
        XCTAssertFalse(site.playsTitle.isEmpty)
        XCTAssertTrue(site.guideTitle.hasPrefix(site.guideName))
        XCTAssertEqual(TitleCase.apply(site.guideTitle), site.guideTitle)
    }

    // MARK: content release 1.0.1

    /// The one Read More rule (Ken's finding, 7 November 2026), walking the content: wherever a short text stands for a
    /// longer one with a control, the control hides at least 25 words and at least as much as it shows. No card summary
    /// qualifies, so the card shows the one-liner whole; which notes keep their control is computed from the words.
    func testEveryReadMoreHidesEnoughToBeWorthATap() throws {
        var pairs: [(name: String, shown: String, full: String)] = entries.map { ("\($0.id) summary", $0.shortSummary, $0.oneLiner) }
        pairs += entries.compactMap { e in e.shortNote.map { ("\(e.id) note", $0, e.note ?? "") } }
        let ai = Rules.firstSentence(store.content.ai.note)
        pairs.append(("the AI column's note", ai.first, store.content.ai.note))
        var shownControls = 0
        for p in pairs where ReadMore.worthIt(shown: p.shown, full: p.full) {
            shownControls += 1
            let hidden = ReadMore.words(p.full) - ReadMore.words(p.shown)
            XCTAssertGreaterThanOrEqual(hidden, 25, "\(p.name): a Read More that hides fewer than 25 words")
            XCTAssertGreaterThanOrEqual(hidden, ReadMore.words(p.shown), "\(p.name): a Read More that hides less than it shows")
        }
        XCTAssertGreaterThan(shownControls, 0)
        XCTAssertFalse(entries.contains { ReadMore.worthIt(shown: $0.shortSummary, full: $0.oneLiner) }, "no card summary hides enough")
        let kept = Set(entries.filter { e in e.shortNote.map { ReadMore.worthIt(shown: $0, full: e.note ?? "") } ?? false }.map(\.shortName))
        XCTAssertTrue(kept.isSuperset(of: ["CMMC", "CORA", "RMF / ATO", "CSF 2.0", "DoD ZT Strategy"]), "\(kept)")
        XCTAssertTrue(kept.isDisjoint(with: ["SP 1353", "CISA ZTMM", "CoSAI ZT for AI", "SP 800-171", "M-25-21", "SP 800-53"]), "\(kept)")
    }

    /// Search's Start With chips (6.18): defined in the content, eight to ten, each finding something, and together
    /// reaching every kind of result: a framework, a step on the path, a guide chapter, a play and a glossary term.
    func testEveryStarterFindsSomethingAndTheyReachEveryKind() throws {
        let starters = store.content.ui.search.starters
        XCTAssertTrue((8...12).contains(starters.count), "\(starters.count) starters")
        var kinds = Set<SearchIndex.Kind>()
        for q in starters {
            let groups = index.search(q)
            XCTAssertFalse(groups.isEmpty, "\(q) finds nothing")
            kinds.formUnion(groups.map(\.kind))
        }
        // every kind but one: an element is found by its identifier (AC-2), which no starter is
        XCTAssertEqual(kinds, Set(SearchIndex.Kind.allCases).subtracting([.element]), "the starters reach \(kinds)")
    }

    /// Build 6 (Ken, 10 November 2026): the Start With chips read in Title Case, and search ignores case, so each chip
    /// finds exactly what its lower-case form found before, in the same order.
    func testTheStartersAreInTitleCaseAndSearchIgnoresCase() throws {
        XCTAssertEqual(store.content.ui.search.starters,
                       ["Zero Trust", "CMMC", "ISO/IEC 27001", "FedRAMP", "800-53", "800-207", "CISA ZTMM", "AI Agents", "Overlays", "Deadline", "Target Level", "RMF"])
        for q in store.content.ui.search.starters {
            func ids(_ query: String) -> [[String]] { index.search(query).map { $0.results.map(\.id) } }
            XCTAssertEqual(ids(q), ids(q.lowercased()), "\(q) finds what \(q.lowercased()) finds")
            XCTAssertEqual(ids(q), ids(q.uppercased()), q)
        }
    }

    /// Build 6: an excerpt starts where its sentence starts, never mid-sentence behind an ellipsis, and still holds the
    /// word it was found by; only a sentence cut short ends with one.
    func testAnExcerptStartsAtASentence() throws {
        var seen = 0
        for q in store.content.ui.search.starters + ["insider", "identity", "telemetry", "segmentation", "pillar"] {
            for group in index.search(q) where group.kind == .guide || group.kind == .play {
                for item in group.results {
                    guard let line = SearchIndex.excerpt(item, query: q) else { continue }
                    seen += 1
                    XCTAssertFalse(line.hasPrefix("\u{2026}"), "\(item.id): \(line)")
                    let first = try XCTUnwrap(line.unicodeScalars.first)
                    XCTAssertFalse(CharacterSet.lowercaseLetters.contains(first), "\(item.id) starts mid-sentence: \(line)")
                    let word = SearchIndex.fold(q).split(separator: " ").first.map(String.init) ?? q
                    XCTAssertTrue(line.localizedCaseInsensitiveContains(word), "\(item.id): \(line)")
                }
            }
        }
        XCTAssertGreaterThan(seen, 10, "the excerpts were checked")
    }

    /// Build 6: every type a card can show has its one-line meaning in the content, and the card's facts carry it.
    func testEveryTypeHasItsMeaning() throws {
        let ui = store.content.ui
        XCTAssertEqual(Set(ui.natureMeaning.keys), Set(ui.nature.keys))
        for e in store.frameworks + store.sources + store.solutions {
            let facts = EntityFacts(e, store: store)
            XCTAssertEqual(facts.typeMeaning, ui.natureMeaning[e.authority.nature.rawValue], e.id)
            XCTAssertTrue(facts.typeMeaning?.hasSuffix(".") == true, e.id)
        }
    }

    /// The last five searches and the plays read are kept in the progress file, on the device, and read back.
    func testRecentSearchesAndPlaysReadAreKept() {
        let progress = tempStore()
        for q in ["CMMC", "zero trust", "RMF", "cmmc", "800-53", "overlays", "deadline"] { progress.remember(search: q) }
        progress.remember(search: "   ")
        XCTAssertEqual(progress.state.recent, ["deadline", "overlays", "800-53", "cmmc", "RMF"], "newest first, once, five at most")
        progress.markRead(play: "actionplan")
        progress.markRead(play: "actionplan")
        let again = ProgressStore(url: progress.url)
        XCTAssertEqual(again.state.recent.count, ProgressStore.recentLimit)
        XCTAssertEqual(again.state.playsRead, ["actionplan"])
        again.clearRecent()
        XCTAssertTrue(ProgressStore(url: progress.url).state.recent.isEmpty)
    }

    /// The Library's titles and lines (6.19, 6.20): the guide stands alone as Zero Trust Study Route, the guide's and the
    /// playbook's screens open on their intros with the playbook's actions counted from its Action Plan.
    func testTheGuideIsAStudyRouteAndTheIntrosCountTheirActions() {
        let site = library.site
        XCTAssertEqual(site.guideTitle, "Zero Trust Study Route")
        XCTAssertEqual(library.actionCount, 87)
        let intro = site.intro("playbook", actions: library.actionCount) ?? ""
        XCTAssertTrue(intro.contains("the 87 actions"), intro)
        XCTAssertFalse(intro.contains("{"), intro)
        XCTAssertTrue((site.intro("guides", actions: library.actionCount) ?? "").hasPrefix("Guided study routes"))
    }

    /// Home (build 6): the three doors read the hub's own names and lines from hub/site.json, in the hub's order; the
    /// status lines are computed from the progress file; the playbook door starts with a play the file holds; and every
    /// label Home reads is in the content.
    func testHomesDoorsReadTheHubAndCountFromTheFiles() throws {
        let site = library.site
        XCTAssertEqual(site.sections.map(\.key), ["maps", "guides", "playbook"], "the hub's order: Framework Maps, Field Guides, the playbook")
        for key in ["maps", "guides", "playbook"] { XCTAssertFalse(try XCTUnwrap(site.section(key)).line.isEmpty, key) }
        XCTAssertEqual(site.aboutLabel, "About")
        for key in ["homeMapsTitle", "welcomeLede", "homeFieldGuide", "homeStartHere", "homePlaysLine", "homePickTrailhead", "homeChoose", "homeAbout", "whyName"] {
            XCTAssertNotNil(store.content.ui.labels[key], key)
        }
        XCTAssertTrue(store.label("homeStartHere").contains("{play}"))
        // the playbook door's line is the app's own: the hub's line opens with the title the door already shows
        let hubLine = try XCTUnwrap(site.section("playbook")).line
        XCTAssertTrue(hubLine.hasPrefix(site.playsTitle), "the hub keeps its line")
        XCTAssertFalse(store.label("homePlaysLine").contains(site.playsTitle), "the door does not say its title twice")
        XCTAssertTrue(hubLine.lowercased().hasSuffix(store.label("homePlaysLine").lowercased()), "the same words, less the title")
        XCTAssertEqual(try XCTUnwrap(library.play(HomeView.startPlay)).name, "Agentic Insider Risk")
        let progress = tempStore()
        let model = AppModel(store: store, library: library, progress: progress)
        // Lensatic 2.0, Round 3: Home's lead story names the plays to start with, and the first is build 6's start play
        let story = try XCTUnwrap(model.frameworks.playLinks?.story)
        XCTAssertEqual(story.playIds.first, HomeView.startPlay)
        XCTAssertEqual(story.playIds.compactMap { library.play($0)?.name }, ["Agentic Insider Risk", "Agent Containment"])
        XCTAssertFalse(story.title.hasSuffix("."), "a title, not a sentence")
        XCTAssertTrue(story.line.hasSuffix(".") && story.short.hasSuffix("."))
        let weeks = library.guide.core.count + (library.guide.tracks.first?.weeks.count ?? 0)
        XCTAssertEqual(model.guideStatus.line, "\(weeks) weeks", "before a trailhead, the route's length")
        XCTAssertEqual(model.playsStatus.line, "0 of \(library.plays.plays.count) plays read")
        model.choose(.dow)
        XCTAssertEqual(model.guideStatus.line, "Week 1 of \(library.weeks(for: .dow).count)")
        progress.toggle(.dow, 1)
        progress.markRead(play: HomeView.startPlay)
        XCTAssertEqual(try XCTUnwrap(model.pathStatus).last, "1 of \(try door(.dow).steps.count) steps done")
        XCTAssertEqual(model.playsStatus.line, "1 of \(library.plays.plays.count) plays read")
        XCTAssertEqual(HomeView.byType([.play("containment"), .step(.dow, 2), .entity("csf20")]).map(\.key), ["entity:csf20", "step:dow:2", "play:containment"])
    }

    /// The Welcome screen's line (6.14): who the trailhead is for in its own short line, with the step count beside the
    /// name; no framework abbreviations, and not the whoYouAre sentence, which stays for the map and My Path.
    func testTheWelcomeLineSaysWhoTheTrailheadIsFor() throws {
        for id in Door.ID.welcomeOrder {
            let d = try door(id)
            let plan = PathPlan(door: d, entities: store.entities)
            XCTAssertEqual(plan.welcomeLine(), d.welcomeLine)
            XCTAssertNotEqual(plan.welcomeLine(), Rules.firstSentence(d.whoYouAre).first)
            XCTAssertLessThanOrEqual(plan.welcomeLine().count, 36, "one line on a 390-point phone")
            XCTAssertFalse(plan.welcomeLine().hasSuffix("."))
            XCTAssertFalse(plan.welcomeLine().contains(d.cardLine))
            XCTAssertEqual(plan.welcomeCount(labels: store.content.ui.labels), "\(d.steps.count) steps")
        }
    }
}
