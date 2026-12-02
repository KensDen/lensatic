import Foundation

/// Every transformation the web build applies to content, done the same way from the same data (tools/build_web.py):
/// department tokens, dates, first sentences, plain URLs in notes, status badges, the door meta line, the latest
/// check date, the verification counts, and the first-use rule for abbreviations with its department, well-known,
/// not-an-abbreviation, prefix, plural and bracket cases. This is the one type that holds them; each has a test.
struct Rules: Sendable {
    // MARK: tokens

    static let tokenPattern = try! NSRegularExpression(pattern: #"\{\{\s*dow(?:\.([A-Za-z]+))?\s*\}\}"#)

    /// `{{dow}}` renders the abbreviation and `{{dow.<field>}}` the field; an unknown field renders empty, as the web does.
    static func resolveTokens(_ s: String, department: [String: String]) -> String {
        let ns = s as NSString
        var out = "", pos = 0
        for m in tokenPattern.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: pos, length: m.range.location - pos))
            let field = m.range(at: 1)
            out += field.location == NSNotFound ? (department["abbr"] ?? "") : (department[ns.substring(with: field)] ?? "")
            pos = m.range.location + m.range.length
        }
        return out + ns.substring(from: pos)
    }

    /// The content with every token resolved, once, at load: the JSON tree's strings are resolved and the tree decodes
    /// again, strictly. Returns the resolved tree too, for the walks below.
    static func resolved(_ data: Data, department: [String: String]) throws -> (Content, Any) {
        func walk(_ node: Any) -> Any {
            if let s = node as? String { return resolveTokens(s, department: department) }
            if let a = node as? [Any] { return a.map(walk) }
            if let d = node as? [String: Any] { return d.mapValues(walk) }
            return node
        }
        var tree = walk(try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]))
        // in the app, the app is Lensatic: where the shared content names the website's map section, the app says
        // its own name. What only the website shows (its pages, the changelog, the section's own labels) is kept.
        let root = tree as? [String: Any]
        if let to = (root?["meta"] as? [String: Any])?["name"] as? String,
           let from = ((root?["ui"] as? [String: Any])?["labels"] as? [String: Any])?["mapName"] as? String {
            tree = renamed(tree, from: from, to: to, keeping: [["pages"], ["meta", "changelog"], ["ui", "labels", "mapName"],
                                                               ["ui", "labels", "mapEyebrow"], ["ui", "labels", "pagesContentVersion"]])
        }
        let again = try JSONSerialization.data(withJSONObject: tree, options: [.sortedKeys])
        return (try Strict.decode(Content.self, from: again), tree)
    }

    /// A JSON tree with one name replaced by another in every string, except under the paths kept (Round 8, Ken's
    /// ruling of 1 December 2026: in the app, the app is Lensatic. The website's map section is named Framework Maps,
    /// and the content the two share says so where it means the map; the app says Lensatic there).
    static func renamed(_ node: Any, from: String, to: String, keeping: [[String]] = [], path: [String] = []) -> Any {
        guard !from.isEmpty, from != to, !keeping.contains(path) else { return node }
        if let s = node as? String { return s.replacingOccurrences(of: from, with: to) }
        if let a = node as? [Any] { return a.map { renamed($0, from: from, to: to, keeping: keeping, path: path) } }
        if let d = node as? [String: Any] {
            return Dictionary(uniqueKeysWithValues: d.map { ($0.key, renamed($0.value, from: from, to: to, keeping: keeping, path: path + [$0.key])) })
        }
        return node
    }

    /// The same for a file of its own (the guide and the playbook, which the library reads).
    static func renamed(_ data: Data, from: String, to: String) throws -> Data {
        guard !from.isEmpty, from != to else { return data }
        return try JSONSerialization.data(withJSONObject: renamed(try JSONSerialization.jsonObject(with: data), from: from, to: to), options: [.sortedKeys])
    }

    // MARK: source formatting

    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private static let datePattern = try! NSRegularExpression(pattern: #"^(\d{4})(?:-(\d{2})(?:-(\d{2}))?)?$"#)

    /// 2026 stays 2026, 2026-09 is Sep 2026, 2026-09-09 is 9 Sep 2026; anything else is shown as it is.
    /// A day for a row's trailing value (content release 1.0.1, the Library's What Changed): "7 Nov", with the year only
    /// when it is not this year.
    static func shortDate(_ iso: String, today: Date = Date(), calendar: Calendar = .lensatic) -> String {
        guard let c = PathPlan.day(iso), let month = c.month, let day = c.day, (1...12).contains(month) else { return formatDate(iso) }
        let year = c.year == calendar.component(.year, from: today) ? "" : " \(c.year ?? 0)"
        return "\(day) \(months[month - 1])\(year)"
    }

    static func formatDate(_ iso: String?) -> String {
        let s = iso ?? ""
        let ns = s as NSString
        guard let m = datePattern.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return s }
        var out = ns.substring(with: m.range(at: 1))
        if m.range(at: 2).location != NSNotFound, let month = Int(ns.substring(with: m.range(at: 2))), (1...12).contains(month) {
            out = "\(months[month - 1]) \(out)"
        }
        if m.range(at: 3).location != NSNotFound, let day = Int(ns.substring(with: m.range(at: 3))) {
            out = "\(day) \(out)"
        }
        return out
    }

    private static let sentencePattern = try! NSRegularExpression(pattern: #"^(.*?[.!?])(\s|$)"#)

    /// The first sentence and the rest, split where the web splits: at the first `.`, `!` or `?` followed by a space or the end.
    static func firstSentence(_ s: String) -> (first: String, rest: String) {
        let ns = s as NSString
        guard let m = sentencePattern.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return (s, "") }
        let first = ns.substring(with: m.range(at: 1))
        return (first, ns.substring(from: m.range(at: 1).length).trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static let urlPattern = try! NSRegularExpression(pattern: #"https?://[^\s<>"]+"#)

    /// Note text with its plain URLs made into links, trailing prose punctuation left outside the link.
    static func linkify(_ s: String, style: SpanStyle = .plain) -> [Span] {
        let ns = s as NSString
        var out: [Span] = [], pos = 0
        for m in urlPattern.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            var url = ns.substring(with: m.range)
            var tail = ""
            while let last = url.last, ".,;:)".contains(last) {
                tail = String(last) + tail
                url.removeLast()
            }
            let lead = ns.substring(with: NSRange(location: pos, length: m.range.location - pos))
            if !lead.isEmpty { out.append(Span(lead, style: style)) }
            if let target = URL(string: url) {
                out.append(Span(url, role: .hard, style: .url, link: .external(target)))
            } else {
                out.append(Span(url, style: style))
            }
            if !tail.isEmpty { out.append(Span(tail, style: style)) }
            pos = m.range.location + m.range.length
        }
        if pos < ns.length { out.append(Span(ns.substring(from: pos), style: style)) }
        return out
    }

    static let monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
                             "November", "December"]

    /// True where an edition is only a date, the same one the date field gives: "November 2024" beside 2024-11.
    static func editionRepeatsDate(_ edition: String, _ date: String?) -> Bool {
        let months = (monthNames + Rules.months).joined(separator: "|")
        let ed = edition as NSString, d = (date ?? "") as NSString
        guard let m = try! NSRegularExpression(pattern: "^(?:(\\d{1,2}) )?(\(months)) (\\d{4})$").firstMatch(in: edition, range: NSRange(location: 0, length: ed.length)),
              let n = try! NSRegularExpression(pattern: #"^(\d{4})-(\d{2})(?:-(\d{2}))?$"#).firstMatch(in: d as String, range: NSRange(location: 0, length: d.length))
        else { return false }
        func group(_ r: NSTextCheckingResult, _ s: NSString, _ i: Int) -> String? {
            r.range(at: i).location == NSNotFound ? nil : s.substring(with: r.range(at: i))
        }
        let name = group(m, ed, 2) ?? ""
        let month = (monthNames.firstIndex(of: name) ?? Rules.months.firstIndex(of: name) ?? -1) + 1
        let day = group(m, ed, 1).flatMap { Int($0) }
        return Int(group(m, ed, 3) ?? "") == Int(group(n, d, 1) ?? "") && month == Int(group(n, d, 2) ?? "")
            && day == group(n, d, 3).flatMap { Int($0) }
    }

    /// A descriptive edition, as opposed to a designation such as "Version 1.0", "Revision 5" or "Executive Order 14028":
    /// its first word is an ordinary capitalized word, the word after it is a lower-case word, and the phrase up to the
    /// first comma, semicolon, colon or parenthesis holds no other capitalized word (a month name aside) and no designation.
    static func descriptiveEdition(_ edition: String) -> Bool {
        let opening = edition.split(maxSplits: 1, omittingEmptySubsequences: false, whereSeparator: { ",;:(".contains($0) }).first.map(String.init) ?? ""
        let head = opening.split(whereSeparator: \.isWhitespace).map(String.init)
        func whole(_ s: String, _ pattern: String) -> Bool { s.range(of: "^(?:\(pattern))$", options: .regularExpression) != nil }
        guard let first = head.first, whole(first, "[A-Z][a-z]+") else { return false }
        if head.count > 1 && !whole(head[1], "[a-z]+") { return false }
        return head.dropFirst().allSatisfy { whole($0, "[a-z]+|[0-9]+") || monthNames.contains($0) }
    }

    /// The edition as a citation line gives it (session 11): left out where the title already carries it or where it only
    /// repeats the date; a descriptive edition's first letter lowered, since the line runs it in after a comma. The
    /// Edition field keeps the value as it is. The web build's cite_edition, rule for rule.
    static func citeEdition(title: String, edition: String, date: String?) -> String? {
        guard !edition.isEmpty else { return nil }
        let inTitle = "(?<![A-Za-z0-9])\(NSRegularExpression.escapedPattern(for: edition))(?![A-Za-z0-9])"
        if title.range(of: inTitle, options: .regularExpression) != nil { return nil }
        if editionRepeatsDate(edition, date) { return nil }
        return descriptiveEdition(edition) ? edition.prefix(1).lowercased() + edition.dropFirst() : edition
    }

    /// A status badge's words: the status, the date it was checked (verified only) and the recheck date if any.
    static func badgeText(_ v: Verification, ui: UIText) -> String {
        var txt = ui.status[v.status.rawValue] ?? v.status.rawValue
        if v.status == .verified, let on = v.verifiedOn {
            txt += ", \(ui.labels["verifiedOn"] ?? "") \(formatDate(on))"
        }
        if let after = v.recheckAfter {
            txt += ", \(ui.labels["recheckAfter"] ?? "") \(formatDate(after))"
        }
        return txt
    }

    /// The door card's meta line: the step count and the layers its steps touch; for a door with no steps, the first
    /// sentence of its paragraph (which then leaves the body).
    static func doorMeta(_ door: Door, layerOrder: [String: Int], labels L: [String: String]) -> String {
        guard !door.steps.isEmpty else { return firstSentence(door.paragraph.value ?? "").first }
        let layers = Set(door.steps.compactMap { layerOrder[$0.layerId] }).sorted()
        let count = door.steps.count == 1 ? (L["doorMetaStep"] ?? "") : (L["doorMetaSteps"] ?? "").replacingOccurrences(of: "{n}", with: String(door.steps.count))
        let list = layers.map(String.init).joined(separator: L["listSeparator"] ?? ", ")
        let which = (layers.count == 1 ? (L["doorMetaLayer"] ?? "") : (L["doorMetaLayers"] ?? "")).replacingOccurrences(of: "{list}", with: list)
        return count + (L["metaSeparator"] ?? " · ") + which
    }

    /// The newest date any source was checked, over the stack's own records (the glossary's spelling checks are not source checks).
    static func latestCheck(_ tree: Any) -> String {
        var dates: [String] = []
        let iso = try! NSRegularExpression(pattern: #"^\d{4}-\d{2}-\d{2}$"#)
        func walk(_ n: Any) {
            if let a = n as? [Any] { a.forEach(walk) }
            if let d = n as? [String: Any] {
                for (k, v) in d {
                    if k == "verifiedOn", let s = v as? String, iso.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil {
                        dates.append(s)
                    }
                    walk(v)
                }
            }
        }
        if let top = tree as? [String: Any] { walk(top.filter { $0.key != "glossary" }) }
        return dates.max() ?? ""
    }

    /// How many verification records carry each status, over the whole content.
    static func verificationCounts(_ tree: Any) -> [Verification.Status: Int] {
        var counts: [Verification.Status: Int] = [.verified: 0, .authored: 0, .unverified: 0, .conflict: 0]
        func walk(_ n: Any) {
            if let a = n as? [Any] { a.forEach(walk) }
            if let d = n as? [String: Any] {
                for (k, v) in d {
                    if k == "verification", let rec = v as? [String: Any], let s = rec["status"] as? String, let st = Verification.Status(rawValue: s) {
                        counts[st, default: 0] += 1
                    }
                    walk(v)
                }
            }
        }
        walk(tree)
        return counts
    }

    static func slug(_ term: String) -> String {
        let lowered = term.lowercased()
        var out = "", dash = false
        for ch in lowered.unicodeScalars {
            if ("a"..."z").contains(ch) || ("0"..."9").contains(ch) {
                if dash && !out.isEmpty { out += "-" }
                out.unicodeScalars.append(ch)
                dash = false
            } else {
                dash = true
            }
        }
        return out
    }

    // MARK: glossary and the first-use rule

    struct Term: Sendable {
        let term: String
        let slug: String
        let expansion: String?
        let forms: [String]
        let prefix: Bool
        let notAbbreviation: Bool
        let wellKnown: Bool
        let nameFirst: Bool

        /// Whether the app ever spells this entry out: not a name, and not a term every reader knows.
        var spells: Bool { !(expansion ?? "").isEmpty && !notAbbreviation && !wellKnown }
    }

    /// The glossary as the web lists it: tokens resolved, sorted by term. `rawTerms` are the terms before resolution;
    /// the entry whose term is the department token is spelled out name first.
    static func terms(_ glossary: [GlossaryEntry], rawTerms: [String]) -> [Term] {
        zip(glossary, rawTerms).map { g, raw in
            Term(term: g.term, slug: slug(g.term), expansion: g.expansion.value, forms: g.forms, prefix: g.prefix ?? false,
                 notAbbreviation: g.notAbbreviation ?? false, wellKnown: g.wellKnown ?? false,
                 nameFirst: raw.range(of: #"^\{\{\s*dow\s*\}\}$"#, options: .regularExpression) != nil)
        }.sorted { $0.term.lowercased() < $1.term.lowercased() }
    }

    let byForm: [String: Term]
    let pattern: NSRegularExpression?
    /// The forms that count as each term's spelled-out name, by term: its expansion, and the expansion with a well-known
    /// term's expansion written as that term (session 11): "AI Risk Management Framework" for AI RMF.
    let spelled: [String: [String]]
    static let designation = try! NSRegularExpression(pattern: #"(?:/([A-Z][A-Za-z]+))?\s?\d+(?:[-/:]\d+)*"#)

    /// The first-use rule over these glossary entries: those with forms and either an expansion or the
    /// not-an-abbreviation mark, as the web build selects them.
    init(terms: [Term]) {
        var byForm: [String: Term] = [:]
        var plain: [String] = [], prefix: [String] = []
        for t in terms where !t.forms.isEmpty && (t.expansion != nil || t.notAbbreviation) {
            for f in t.forms {
                byForm[f] = t
                if t.prefix { prefix.append(f) } else { plain.append(f) }
            }
        }
        func formPattern(_ forms: [String], prefix: Bool) -> String {
            // a form followed by a hyphen and a digit is a control identifier, not the term (SI-02(07)), as on the web
            let after = prefix ? "(?![A-Za-z])" : "(?![A-Za-z0-9]|-\\d)"
            let alts = forms.sorted { $0.count > $1.count }.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
            return "(?<![A-Za-z0-9.])(?:\(alts))\(after)"
        }
        var pats: [String] = []
        if !plain.isEmpty { pats.append(formPattern(plain, prefix: false)) }
        if !prefix.isEmpty { pats.append(formPattern(prefix, prefix: true)) }
        self.byForm = byForm
        pattern = pats.isEmpty ? nil : try! NSRegularExpression(pattern: pats.joined(separator: "|"))
        let wellKnown = terms.filter { $0.wellKnown && !$0.forms.isEmpty && $0.expansion != nil }
        var spelled: [String: [String]] = [:]
        for t in terms where !t.forms.isEmpty && (t.expansion != nil || t.notAbbreviation) {
            guard let exp = t.expansion else { continue }
            var out = [exp]
            for w in wellKnown {
                for f in w.forms {
                    let v = exp.replacingOccurrences(of: w.expansion ?? "", with: f, options: .caseInsensitive)
                    if v != exp && !out.contains(v) { out.append(v) }
                }
            }
            spelled[t.term] = out
        }
        self.spelled = spelled
    }

    /// Whether the text so far already spells the term out, in its expansion or a variant of it.
    func spelledBefore(_ t: Term, _ before: String) -> Bool {
        let low = before.lowercased()
        return (spelled[t.term] ?? [t.expansion ?? ""]).contains { !$0.isEmpty && low.contains($0.lowercased()) }
    }

    /// True where a form sits in parentheses right after its own name: the words before the parenthesis end with the
    /// expansion's last words (up to three), as in DoD Cyber Defense Command (DCDC).
    static func namesItself(before: String, after: String, expansion: String) -> Bool {
        guard before.hasSuffix("("), after.hasPrefix(")") else { return false }
        let want = Array(expansion.lowercased().split(whereSeparator: \.isWhitespace).map(String.init).suffix(3))
        let words = try! NSRegularExpression(pattern: "[a-z0-9'-]+")
        let head = String(before.dropLast()).lowercased()
        let found = words.matches(in: head, range: NSRange(location: 0, length: (head as NSString).length)).map { (head as NSString).substring(with: $0.range) }
        return Array(found.suffix(want.count)) == want
    }

    /// The running state of one screen: which terms have had their first use, and the text read so far.
    struct Scope {
        var handled: Set<String> = []
        var seen = ""
    }

    /// Spell out each abbreviation at its first use in running text on one screen. In running text, the first match
    /// of each glossary form gets its expansion after it unless the expansion already appeared on the screen; where
    /// links are allowed the form links to its glossary entry. A label never takes an expansion and never counts as a
    /// first use: its forms link to the glossary, or, inside a control or a link, describe it. Names are linked at their
    /// first use and never spelled out. A well-known term (AI) is never spelled out and links to its entry only at its
    /// first use in running text on the AI column screen (linksWellKnown; session 17), plain everywhere else, labels
    /// included, as on the web. The department is spelled out name first.
    func apply(_ prose: inout Prose, linksWellKnown: Bool = false) {
        var scope = Scope()
        for i in prose.runs.indices {
            let interactive = prose.interactive[i]
            var run = prose.runs[i]
            var segments: [Segment] = []
            var described: [String] = []
            var linkDescribed: [Target: [String]] = [:]
            for span in run.spans {
                let nolink = interactive || span.link != nil
                switch span.role {
                case .hard:
                    scope.seen += span.text
                    segments.append(.text(span.text, span.style, span.link))
                case .glossaryTerm:
                    if let t = byForm[span.text.trimmingCharacters(in: .whitespaces)] { scope.handled.insert(t.term) }
                    scope.seen += span.text
                    segments.append(.text(span.text, span.style, span.link))
                case .label, .describedLabel:
                    var own: [String] = []
                    segments += label(span, nolink: nolink || span.role == .describedLabel, described: &own)
                    described += own
                    // a label that is itself a link (an entry's name in a list of links) describes that link
                    if let link = span.link, !own.isEmpty {
                        var list = linkDescribed[link] ?? []
                        for x in own where !list.contains(x) { list.append(x) }
                        linkDescribed[link] = list
                    }
                case .running:
                    segments += running(span, nolink: nolink, linksWellKnown: linksWellKnown, scope: &scope)
                }
            }
            run.segments = segments
            var once = Set<String>()
            run.described = described.filter { once.insert($0).inserted }
            run.linkDescribed = linkDescribed
            prose.runs[i] = run
        }
    }

    private func matches(_ s: String) -> [NSTextCheckingResult] {
        guard let pattern else { return [] }
        return pattern.matches(in: s, range: NSRange(location: 0, length: (s as NSString).length))
    }

    private func designationEnd(_ ns: NSString, at end: Int) -> (end: Int, inner: Term?)? {
        guard let des = Rules.designation.firstMatch(in: ns as String, options: [.anchored], range: NSRange(location: end, length: ns.length - end)) else { return nil }
        let g = des.range(at: 1)
        let inner = g.location == NSNotFound ? nil : byForm[ns.substring(with: g)]
        return (des.range.location + des.range.length, inner)
    }

    private func label(_ span: Span, nolink: Bool, described: inout [String]) -> [Segment] {
        let ns = span.text as NSString
        var out: [Segment] = [], pos = 0
        func text(_ a: Int, _ b: Int) { if b > a { out.append(.text(ns.substring(with: NSRange(location: a, length: b - a)), span.style, span.link)) } }
        for m in matches(span.text) {
            guard m.range.location >= pos, let t = byForm[ns.substring(with: m.range)] else { continue }
            var end = m.range.location + m.range.length
            var found = [t]
            if t.prefix, let des = designationEnd(ns, at: end) {
                if let inner = des.inner { found.append(inner) }
                end = des.end
            }
            let exps = found.filter(\.spells).compactMap(\.expansion)
            described += exps
            if nolink || t.wellKnown {  // a term every reader knows is plain in a label (session 17)
                text(pos, end)
            } else {
                text(pos, m.range.location)
                out.append(.term(ns.substring(with: m.range), slug: t.slug, span.style))
                text(m.range.location + m.range.length, end)
            }
            pos = end
        }
        text(pos, ns.length)
        return out
    }

    private func running(_ span: Span, nolink: Bool, linksWellKnown: Bool, scope: inout Scope) -> [Segment] {
        let ns = span.text as NSString
        var out: [Segment] = [], pos = 0
        func sub(_ a: Int, _ b: Int) -> String { b > a ? ns.substring(with: NSRange(location: a, length: b - a)) : "" }
        func text(_ s: String) { if !s.isEmpty { out.append(.text(s, span.style, span.link)) } }
        for m in matches(span.text) {
            let start = m.range.location, formEnd = m.range.location + m.range.length
            guard start >= pos else { continue }  // inside a designation already taken, as IEC in ISO/IEC 27001
            let form = ns.substring(with: m.range)
            guard let t = byForm[form], !scope.handled.contains(t.term) else { continue }
            scope.handled.insert(t.term)
            if t.notAbbreviation || t.wellKnown {
                if !nolink && (linksWellKnown || !t.wellKnown) {
                    text(sub(pos, start))
                    out.append(.term(form, slug: t.slug, span.style))
                    scope.seen += sub(pos, formEnd)
                    pos = formEnd
                }
                continue
            }
            guard let expansion = t.expansion else { continue }
            let before = scope.seen + sub(0, start)
            if spelledBefore(t, before) { continue }
            if Rules.namesItself(before: before, after: sub(formEnd, ns.length), expansion: expansion) { continue }
            var end = formEnd
            var expansions = [expansion]
            if t.prefix, let des = designationEnd(ns, at: formEnd) {
                end = des.end
                if let inner = des.inner, !scope.handled.contains(inner.term), inner.spells, let innerExp = inner.expansion {
                    scope.handled.insert(inner.term)
                    if !spelledBefore(inner, before) { expansions.append(innerExp) }
                }
            }
            if form.hasSuffix("s") && !t.term.hasSuffix("s") && !expansions[0].hasSuffix("s") { expansions[0] += "s" }
            let opened = sub(0, start)
            let (o, c) = opened.filter { $0 == "(" }.count > opened.filter { $0 == ")" }.count ? ("[", "]") : ("(", ")")
            let spelled = expansions.joined(separator: " and ")
            let token = sub(start, end)
            let linked: Segment = nolink ? .text(token, span.style, span.link) : .term(token, slug: t.slug, span.style)
            text(sub(pos, start))
            if t.nameFirst {
                out += [.expansion("\(spelled) \(o)", span.style, span.link), linked, .expansion(c, span.style, span.link)]
                scope.seen += sub(pos, start) + "\(spelled) \(o)\(token)\(c)"
            } else {
                out += [linked, .expansion(" \(o)\(spelled)\(c)", span.style, span.link)]
                scope.seen += sub(pos, end) + " \(o)\(spelled)\(c)"
            }
            pos = end
        }
        text(sub(pos, ns.length))
        scope.seen += sub(pos, ns.length)
        return out
    }
}
