#!/usr/bin/env python3
"""Battery checks for the App Store listing (session 9, section 4.2).

store/app-store.json holds every field the owner pastes into App Store Connect, and nothing secret; store/app-store.md
is its copy sheet, generated from it by this tool; ios/store/screenshots.json lists the store screenshots, which
tools/ios_shots.sh --store takes and which stay out of the repository.

The checks: every field is present and no other; the length limits (name 30, subtitle 30, promotional text 170,
keywords 100, description, review notes and what's new 4,000), counted in UTF-16 units, so a character outside the
basic plane counts as two, the stricter count; the store name, the subtitle and the description's opening
paragraph are the settled text, and so are the tagline, the pitch and the wayfinder line in content/stack.json; the promotional text and the
description equal fresh builds from the content; the keywords are drawn from the settled candidates, separated by
commas with no space after them, share no word with the name or subtitle and each appear in the content's text, not
only inside an address; the listing
rules, checked case-insensitively on the listing's own fields only (the content legitimately says "leadership
funds"): category Reference, never Education, no training, course, lesson, certification-prep or leadership
language, no lenses framing and never "multi-lensatic", no promise words, no other app or product named, and the
maker named only in the copyright line; no emoji in any field (App Store Connect rejected the compass, 24 October
2026); the three addresses are the site's own pages and their files exist in docs/; the secondary category is none
and the availability is the United States only, on iPhone and iPad (the owner's decisions of 29 September 2026); the
version, the devices, the encryption answer and the privacy answer agree with the app; the README's tagline and
wayfinder lines equal the content fields;
2.0 is the first version (Ken's ruling of 23 November 2026: 2.0 is the app's first public release), so What's New is
empty and no customer-facing field reads as new in a version or compares the app with an earlier one; the review notes
carry the withdrawn submission's sentence; the copy sheet equals a fresh generation; the screenshot list names eight screens per device, in the settled order, at
Apple's sizes, no two alike in their files or below their status bars; and no em dash, forbidden word or email address
in ios/store/.
The sweep covers ios/store/ in validate.py (as part of ios/).

Usage: python3 tools/check_listing.py [--write]
  --write  rebuild the promotional text and the description in store/app-store.json from content/stack.json, then
           store/app-store.md from store/app-store.json
"""
from __future__ import annotations

import argparse
import json
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import build_web as B  # noqa: E402  (the department tokens, as the page renders them)
import validate as V  # noqa: E402  (the forbidden word, the report format)
from typography import curl  # noqa: E402  (R6: curly quotes)

STORE = ROOT / "ios" / "store"  # the App Store listing moved under ios/ in the Lensatic 2.0 cleanup (18 October 2026)
LISTING = STORE / "app-store.json"
SHEET = STORE / "app-store.md"
SHOTS = STORE / "screenshots.json"
STACK = ROOT / "content" / "stack.json"
README = ROOT / "README.md"
DOCS = ROOT / "docs"
INFO = ROOT / "ios" / "Lensatic" / "Info.plist"
PRIVACY = ROOT / "ios" / "Lensatic" / "Resources" / "PrivacyInfo.xcprivacy"
PROJECT_YML = ROOT / "ios" / "project.yml"
SITE_JSON = ROOT / "hub" / "site.json"
PLAYS = ROOT / "playbook" / "app" / "plays.json"

# the settled wording (the owner's decisions of 27 and 28 September 2026, and of 18 October 2026 for "public sector" in the
# tagline, the pitch and the description's opening), verbatim. Only the App Store says "Lensatic Cyber"; everywhere else says "Lensatic".
STORE_NAME = "Lensatic Cyber"
SUBTITLE = "Framework navigator, ZT, plays"  # Ken's ruling, 16 November 2026 (2.0, Round 4): option A; "zero trust" stays a keyword
TAGLINE = "Public sector cyber frameworks are thick woods. Lensatic is the compass."
# 5 November 2026: on zero trust; 7 November 2026, Ken's pick of a shorter close ("take your next bearing"), since the
# ruled wording ran to 179 characters, over the promotional text's 170
PITCH = ("Public sector cyber frameworks are thick woods. Lensatic is the compass: find where you stand on zero trust, see which "
         "framework applies, and take your next bearing.")
WAYFINDER = ("Framework Maps is a wayfinder, not a crosswalk. It guides you, showing which framework answers which question and how "
             "the trails converge, so you know your bearing before you step into a control catalog or navigate the cyber "
             "assurance terrain.")
# the description's second paragraph (Ken's ruling, 5 November 2026: zero trust first; Ken's ruling, 23 November 2026: the
# frameworks the app maps, with zero trust as its sharpest route). Round 9 (Ken's ruling, 7 December 2026: the store
# description says the app's name, not the website's map section's): the wayfinder line is folded in here, said once, so
# the description has no paragraph that opens on "Framework Maps"; content keeps meta.wayfinder for About and the site
OPENING = ("Lensatic Cyber maps the U.S. public sector cyber frameworks, from CSF 2.0, SP 800-53, the RMF, FedRAMP and CMMC to "
           "the NIST AI frameworks, with zero trust as its sharpest route: SP 800-207 and the DoD and CISA maturity models. It "
           "is a wayfinder, not a crosswalk: it shows how they connect, so you know which document answers which question "
           "before you open a control catalog.")
# the compass story leads the description (R5, nits v0.5 item 17): two plain sentences in the maker's own words, the
# second word for word from the content's Why the name; the settled opening follows it
STORY = ("I learned land navigation with a lensatic compass in the Army, and more than 20 years later it still points north. "
         "That’s the idea behind this app: when the noise gets loud, go back to the fundamentals that hold.")
STORY_FROM = "That’s the idea behind this app: when the noise gets loud, go back to the fundamentals that hold."
WHATS_INSIDE = "What’s Inside"  # a heading, in Title Case (R4)
KEYWORD_CANDIDATES = ("zero trust", "NIST", "CSF", "800-53", "800-207", "800-171", "CMMC", "RMF", "FedRAMP", "CISA", "compliance",
                      "cybersecurity", "federal", "framework", "controls", "reference", "governance")

# Ken's ruling, 7 November 2026: "Zero Trust" stays the first keyword though the subtitle names zero trust too; since 16 November
# 2026 the subtitle abbreviates it ("ZT"), so the keyword is what lets search find the words spelled out
KEYWORD_SUBTITLE_OVERLAP = ("zero trust",)

SITE = "https://kensden.github.io/lensatic/"
URLS = {"supportUrl": (SITE + "support.html", "support.html"), "marketingUrl": (SITE, "index.html"),
        "privacyPolicyUrl": (SITE + "privacy.html", "privacy.html")}
# the fields, in the order App Store Connect shows them to the owner, with their limits; None has no length limit
FIELDS = {"name": 30, "subtitle": 30, "promotionalText": 170, "description": 4000, "keywords": 100, "supportUrl": None,
          "marketingUrl": None, "privacyPolicyUrl": None, "copyright": None, "primaryCategory": None, "secondaryCategory": None,
          "price": None, "availability": None, "ageRating": None, "privacyNutrition": None, "exportCompliance": None,
          "reviewNotes": 4000, "version": None, "whatsNew": 4000}
# the owner's decisions of 29 September 2026: no secondary category; the United States only; iPhone and iPad at launch
PINNED = {"name": STORE_NAME, "subtitle": SUBTITLE, "copyright": "2026 Ken Connell", "primaryCategory": "Reference",
          "secondaryCategory": None, "price": "Free", "privacyNutrition": "Data Not Collected",
          "availability": {"countriesOrRegions": ["United States"], "devices": ["iPhone", "iPad"],
                           "appleSiliconMacAvailability": "cleared", "appleVisionProAvailability": "cleared"},
          "ageRating": {"contentCategories": "None", "unrestrictedWebAccess": False, "userGeneratedContent": False,
                        "messagingAndChat": False, "advertising": False, "socialMedia": False, "parentalControls": "None",
                        "ageAssurance": "None", "medicalOrWellness": "None", "rating": "4+"}}
# the review notes carry the support route (session 11, Q22)
REVIEW_SUPPORT = ("Support is through the public issues page linked from the support page, where the app goes by Lensatic, "
                  "its name outside the App Store; the app collects no data.")
FAMILY = {"1": "iPhone", "2": "iPad"}  # TARGETED_DEVICE_FAMILY's numbers
MAKER_SURNAME = "Connell"  # the maker is named in the copyright line only
NULLABLE = ("secondaryCategory", "whatsNew")  # null: no secondary category, and not used for a first version
# Ken's ruling of 23 November 2026: 1.0.1 (build 6) does not launch, and 2.0 is Lensatic's first public release. A first
# version has no What's New field in App Store Connect, so nothing in the listing may read as new in 2.0 or compare the
# app with an earlier one; the review notes say what became of the earlier submission, in one sentence
FIRST_VERSION = "2.0"
REVIEW_WITHDRAWN = ("Version 1.0.1 (build 6) was approved on 24 November 2026 and never released; this build, version 2.0, "
                    "replaces it as the app’s first public release.")
# the first release's rules, matched case-insensitively on the fields a customer reads and on the review notes (bar the
# withdrawn submission's sentence)
FIRST_RELEASE_FIELDS = ("subtitle", "promotionalText", "description", "reviewNotes")
NOT_FIRST = (
    ("a version named as new (\"version 2.0 adds\")", r"\bversion\s+\d"),
    ("new in a version", r"\bnew\s+(in|to)\s+(this|the|version|\d)"),
    ("an addition to an earlier app", r"\b(adds|added|now\s+(has|links|shows|opens|holds|leads|follows|lists))\b"),
    ("an earlier version or release", r"\b(earlier|previous|prior|last|older)\s+(version|release|build|update)s?\b"),
    ("a change from an earlier app", r"\b(no longer|updated|redesigned|rebuilt app|improved)\b"),
)

# the listing rules, matched case-insensitively on the listing's fields
BANNED = (
    ("education framing (the category is Reference, never Education)", r"\beducation(al)?\b"),
    ("training language", r"\btrain(s|ed|ing|ings|er|ers)?\b"),
    ("course language", r"\bcourses?\b"),
    ("lesson language", r"\blessons?\b"),
    ("certification-prep language", r"\b(certification|cert|exam)[\s\-\u2010-\u2015]*prep\w*"),
    ("leadership language", r"\bleader(s|ship)?\b"),
    ("the lenses framing", r"\blenses\b"),
    ("the phrase multi-lensatic", r"multi[\s\-\u2010-\u2015]*lensatic"),
    ("a promise word (reliable)", r"\breliab\w*"),
    ("a promise word (true north)", r"\btrue[\s\-\u2010-\u2015]*north\b"),
    ("a promise word (authoritative)", r"\bauthoritativ\w*"),
    ("a promise word (official)", r"\bofficial\w*"),
    ("a promise word (endorsed)", r"\bendors\w*"),
    ("a promise word (guaranteed)", r"\bguarant\w*"),
)
# the tools the About credits and the host: products the listing must not name (the content's solutions are added)
OTHER_PRODUCTS = ("Claude", "GitHub")
EMOJI_RE = re.compile("[\U0001F000-\U0001FAFF\u2300-\u23ff\u25fd\u25fe\u2600-\u27bf\u2b00-\u2bff\ufe0f\u200d\u20e3]")
EMAIL_RE = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}")

# the store screenshots (section 5; the redesign's screens from R3): eight screens per device, in this order, at Apple's
# required sizes
# Ken's ruling of 16 November 2026: the Frameworks tab and a play linked into the navigator take the places of Explore's
# stack and the Sources sheet
STORE_SCREENS = ("home", "path", "frameworks", "card", "links", "search", "guide", "play")
# the iPhone slot App Store Connect requires is the 6.3-inch display (24 October 2026); the list names the 6.3-inch copies
DISPLAYS = {"iPhone": ("iPhone 6.3-inch display", 1206, 2622), "iPad": ("iPad 13-inch display", 2064, 2752)}

# the copy sheet's headings: App Store Connect's names for the fields, and a note where the value needs one
HEADINGS = {"name": "Name", "subtitle": "Subtitle", "promotionalText": "Promotional Text", "description": "Description",
            "keywords": "Keywords", "supportUrl": "Support URL", "marketingUrl": "Marketing URL",
            "privacyPolicyUrl": "Privacy Policy URL", "copyright": "Copyright", "primaryCategory": "Primary Category",
            "secondaryCategory": "Secondary Category", "price": "Price", "availability": "Availability",
            "ageRating": "Age Rating", "privacyNutrition": "App Privacy", "exportCompliance": "Export Compliance",
            "reviewNotes": "App Review Notes", "version": "Version", "whatsNew": "What's New in This Version"}
NOTES = {"name": "The App Store name only; everywhere else the app is Lensatic.",
         "secondaryCategory": "None, by the owner's decision: leave it empty.",
         "price": "The price schedule's base price.",
         "availability": "Pricing and Availability: the United States only, by the owner's decision. In Pricing and "
                         "Availability, clear Make this app available under Apple Silicon Mac Availability and Make this app "
                         "available on Apple Vision Pro, so the store offers the app on iPhone and iPad only; each has its eight "
                         "screenshots.",
         "ageRating": "The answers to the age rating questionnaire: every content category None; no unrestricted web "
                      "access; no user-generated content; no messaging and chat, advertising or social media; parental "
                      "controls, age assurance and medical or wellness topics none; giving 4+.",
         "privacyNutrition": "The App Privacy answer: the app collects no data.",
         "exportCompliance": "The app uses no non-exempt encryption; Info.plist says so with ITSAppUsesNonExemptEncryption set to NO.",
         "whatsNew": "Not used: 2.0 is the app's first public release (Ken's ruling, 23 November 2026), and App Store Connect has "
                     "no What's New field for a first version. If the version page shows the field anyway, paste: The first "
                     "public release of Lensatic Cyber."}


def units(s: str) -> int:
    """Length in UTF-16 code units: an emoji outside the basic plane counts as two."""
    return len(s.encode("utf-16-le")) // 2


def load(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def resolve(d: dict, s: str) -> str:
    """Department tokens as the page renders them: dow is the abbreviation, dow.<field> the field."""
    dow = d["orgs"]["dow"]
    return B.TOKEN_RE.sub(lambda m: str(dow.get(m.group(1), "")) if m.group(1) else dow["abbr"], s)


def as_store(s: str) -> str:
    """The app's name as the store says it: "Lensatic" (capitalized, a word) becomes "Lensatic Cyber"; the compass
    ("a lensatic compass") keeps its word."""
    return re.sub(r"\bLensatic\b(?! Cyber)", STORE_NAME, s)


def promotional(pitch: str) -> str:
    """The pitch with the store name, with no emoji (App Store Connect rejected the compass, 24 October 2026). With
    "Public sector" (18 October 2026) that form runs to 171 UTF-16 units, over the limit of 170, so the promotional text
    then carries the pitch as the content says it ("Lensatic is the compass"); the store name stays in the name, the
    subtitle and the description."""
    s = as_store(pitch)
    return s if units(s) <= FIELDS["promotionalText"] else pitch


def build_promotional(d: dict) -> str:
    return promotional(d["meta"]["pitch"])


WORDS = {2: "two", 3: "three", 4: "four", 5: "five", 6: "six", 7: "seven", 8: "eight", 9: "nine", 10: "ten"}


def app_facts(d: dict) -> dict:
    """What the app holds, for the description (build 2, R4): the trailheads' names as the app shows them, the stack's
    layers and functions, the guide's and the playbook's titles and the playbook's plays, each read from the content,
    the Library's site file and the generated guide and plays, never typed here."""
    site = load(SITE_JSON)
    plays = load(PLAYS)["plays"]
    doors = [resolve(d, x["shortTitle"]) for x in d["doors"]]
    # Lensatic 2.0: the framework navigator's counts, from its folder (content/frameworks/): the cards, every element
    # listed, the written comparisons, the self-checks, and the story Home leads with
    nav = ROOT / "content" / "frameworks"
    catalog = load(nav / "catalog.json")
    frameworks = [load(nav / f"{i}.json") for i in catalog["frameworks"]]
    story = load(nav / f"{catalog['plays']}.json")["story"]
    return {"doors": doors, "layers": sum(1 for x in d["layers"] if not x.get("isColumn")), "functions": len(d["functions"]),
            "guide": site["guides"][0]["title"],  # the guide's title standing alone (6.20: Zero Trust Study Route)
            "playbook": site["cards"]["playbook"]["title"], "plays": len(plays),
            "frameworks": len(frameworks), "elements": sum(len(f["nodes"]) for f in frameworks),
            "compares": len(catalog["compares"]), "checks": len(catalog["checks"]),
            "story": story["title"], "storyPlays": [next(p["name"] for p in plays if p["id"] == i) for i in story["playIds"]]}


def build_description(d: dict) -> str:
    """The compass story (R5); the settled opening, with the wayfinder line folded in (Round 9); the navigator and the two companions;
    What's inside, the app's own screens and features in Title Case, each with what it does, counts and names from the
    content; the offline line; the not-affiliated sentence. The story leads, so the closing Why the name paragraph went."""
    meta, f = d["meta"], app_facts(d)
    n = lambda k: WORDS.get(k, str(k))
    doors = ", ".join(f["doors"][:-1]) + f", or {f['doors'][-1]}"
    # Round 9 (Ken's rulings of 7 and 10 December 2026): nothing said twice. The paragraphs say what the app holds, once:
    # the navigator's size and the two companions; what each screen does is under What's Inside and nowhere above it.
    # The What Changed bullet went with the screen
    navigator = (f"Its framework navigator holds {f['frameworks']} frameworks as cards, each opened down to its controls, outcomes "
                 f"or techniques by the publisher's own identifiers, {f['elements']:,} elements in all.")
    # the fresh-eyes read of 10 December 2026 (said twice): the plays' links are said here, with the playbook, and not
    # again as a bullet; the guide is "an eight-week field guide", not zero trust twice in six words
    guide = load(ROOT / "guides" / "zero-trust" / "app" / "guide.json")  # the generated guide: its core weeks, then a track's
    weeks = len(guide["core"]) + len(guide["tracks"][0]["weeks"])
    guide_kind = f"{'an' if n(weeks)[0] in 'aeiou' else 'a'} {n(weeks)}-week field guide"
    companions = (f"Beside the map sit two companions to read on your phone: {f['guide']}, {guide_kind}, and "
                  f"{f['playbook']}, a playbook of {f['plays']} plays, each linked to the framework elements it touches.")
    items = [
        ("Frameworks", "what each one is for, who it binds, how it is assessed and where it sits, with its baselines and "
                       "its publisher's terms"),
        ("Compare", f"any two frameworks side by side with no score, {n(f['compares'])} of them written up; an overlap is counted "
                    "only where a publisher prints a crosswalk"),
        ("Self-Checks", f"{n(f['checks'])} short readiness checks, each tied to one framework, ending in what to do next"),
        ("Home", f"the lead story, {f['story']}, with {n(len(f['storyPlays']))} plays to start, and whatever you have saved"),
        ("My Path", f"choose one of {n(len(f['doors']))} trailheads ({doors}) and get the frameworks that apply to you, in order, as "
                    "steps you check off"),
        ("Countdown", "the days to your next deadline, each date taken from its source, in the app and on a Home Screen "
                      "widget in two sizes"),
        ("Explore", f"the stack in {n(f['layers'])} layers beside the AI column, the {n(f['functions'])} functions, and the matrix "
                    "that crosses them with the pillars"),
        ("Search", "one search across everything here, down to an element's identifier, with results in iOS search too"),
        ("Sources", "every source with its publisher, edition and date, a link to the primary that opens inside the app, and "
                    "the date it was last verified"),
        ("iPad", "Frameworks in two panes, with keyboard shortcuts and pointer support"),
        ("Siri and Shortcuts", "ask for your next step, open Search, or open any framework, step or play"),
        ("Share", "a clean card of a framework or a step, with its source link"),
        ("Glossary", "every abbreviation spelled out, with a plain sentence on what it is"),
    ]
    inside = "\n".join([WHATS_INSIDE] + [f"- {k}: {v}" for k, v in items])
    parts = [STORY, OPENING, navigator, companions, inside,
             resolve(d, meta["about"]["offline"]), resolve(d, meta["about"]["notAffiliated"])]
    return curl("\n\n".join(parts))  # curly quotes and apostrophes, as on the site and in the app (R6)


def sheet(listing: dict) -> str:
    """The copy sheet: one heading per field, the text in a code block and its length."""
    out = [f"# {listing.get('name', STORE_NAME)}: App Store Connect copy sheet", "",
           "Generated by `python3 tools/check_listing.py --write` from `ios/store/app-store.json`, the listing's source of "
           "truth; the battery checks that this file equals a fresh generation. Each field's text is in its own block, "
           "ready to copy. Lengths are counted in UTF-16 units, the stricter count.", ""]
    for key in FIELDS:
        value = listing.get(key)
        out.append(f"## {HEADINGS[key]} (`{key}`)")
        out.append("")
        if key in NOTES:
            out += [NOTES[key], ""]
        if value is None:
            out += ["No value.", ""]
            continue
        if isinstance(value, dict):
            show = lambda v: v if isinstance(v, str) else ", ".join(v) if isinstance(v, list) and all(isinstance(x, str) for x in v) else json.dumps(v)  # noqa: E731
            text = "\n".join(f"{k}: {show(v)}" for k, v in value.items())
        else:
            text = str(value)
        out += ["```text", text, "```", ""]
        if isinstance(value, str):
            limit = FIELDS[key]
            out += [f"{units(value)} characters" + (f" (limit {limit:,})" if limit else ""), ""]
    return "\n".join(out).rstrip("\n") + "\n"


def strings(node, path: str = "$"):
    if isinstance(node, dict):
        for k, v in node.items():
            yield from strings(v, f"{path}.{k}")
    elif isinstance(node, list):
        for i, v in enumerate(node):
            yield from strings(v, f"{path}[{i}]")
    elif isinstance(node, str):
        yield path, node


# --------------------------------------------------------------------------- the checks
def check(rep) -> None:
    try:
        d = load(STACK)
        listing = load(LISTING)
    except Exception as exc:  # noqa: BLE001
        rep.check("store/app-store.json and content/stack.json parse", [str(exc)])
        return
    meta = d["meta"]

    # every field, no other, in the settled order
    errs = [f"missing field {k}" for k in FIELDS if k not in listing] + [f"unexpected field {k}" for k in listing if k not in FIELDS]
    if not errs and list(listing) != list(FIELDS):
        errs.append(f"fields out of order: {list(listing)}")
    errs += [f"{k} is empty" for k in FIELDS if k in listing and k not in NULLABLE
             and (listing[k] is None or listing[k] in ([], {}) or (isinstance(listing[k], str) and not listing[k].strip()))]
    rep.check("store/app-store.json holds every App Store Connect field the owner pastes, in order, and no other", errs,
              f"{len(FIELDS)} fields")

    # the length limits
    errs, sizes = [], []
    for k, limit in FIELDS.items():
        v = listing.get(k)
        if limit and isinstance(v, str):
            sizes.append(f"{k} {units(v)}/{limit}")
            if units(v) > limit:
                errs.append(f"{k} is {units(v)} characters, over the limit of {limit}")
    rep.check("length limits: name 30, subtitle 30, promotional text 170, keywords 100, description, review notes and "
              "what's new 4,000 (UTF-16 units)", errs, ", ".join(sizes))

    # the settled text, in the listing and in the content
    errs = []
    for k, want in (("tagline", TAGLINE), ("pitch", PITCH), ("wayfinder", WAYFINDER)):
        if meta.get(k) != want:
            errs.append(f"meta.{k} in content/stack.json is not the settled text")
    for k in ("name", "subtitle"):
        if listing.get(k) != PINNED[k]:
            errs.append(f"{k} is {listing.get(k)!r}, not the settled {PINNED[k]!r}")
    paras = str(listing.get("description", "")).split("\n\n")
    if paras[0] != STORY or len(STORY.split(". ")) != 2:
        errs.append("the description does not open on the compass story, in two sentences")
    if STORY_FROM not in (meta.get("about", {}).get("nameStory") or ["", ""])[1] or not STORY.endswith(STORY_FROM):
        errs.append("the story's second sentence is not Why the name's own words")
    if len(paras) < 2 or paras[1] != OPENING:
        errs.append("the description's second paragraph is not the settled opening")
    if "Framework Maps" in str(listing.get("description", "")):
        errs.append("the description names the website's map section; in the store the app is Lensatic Cyber (Ken's ruling, 7 December 2026)")
    if listing.get("promotionalText") != promotional(PITCH):
        errs.append("the promotional text is not the pitch (with the store name where it fits the limit)")
    if listing.get("promotionalText") != build_promotional(d):
        errs.append("the promotional text is not a fresh build from meta.pitch; run tools/check_listing.py --write")
    if listing.get("description") != build_description(d):
        errs.append("the description is not a fresh build from content/stack.json; run tools/check_listing.py --write")
    rep.check("the settled text: the store name, the subtitle, the compass story and the settled opening that lead the description, and the tagline, pitch "
              "and wayfinder in content; the promotional text and the description are fresh builds from the content", errs,
              f"description {len(paras)} paragraphs")

    # the keywords
    errs = []
    kw = str(listing.get("keywords", ""))
    terms = kw.split(",")
    if ", " in kw or kw != kw.strip() or any(t != t.strip() or not t for t in terms):
        errs.append("keywords must be comma-separated with no space after a comma and no empty term")
    lowered = [t.strip().lower() for t in terms]
    errs += [f"keyword {t!r} is repeated" for t in sorted({t for t in lowered if lowered.count(t) > 1})]
    allowed = {c.lower() for c in KEYWORD_CANDIDATES}
    errs += [f"keyword {t!r} is not one of the settled candidates (no other app's or company's name)" for t in terms if t.strip().lower() not in allowed]
    stem = lambda w: w[:-1] if w.endswith("s") and len(w) > 3 else w  # noqa: E731  (frameworks and framework are one word)
    taken = {stem(w) for w in re.findall(r"[a-z0-9-]+", f"{STORE_NAME} {SUBTITLE}".lower())}
    for t in terms:
        if t.lower() in KEYWORD_SUBTITLE_OVERLAP:
            continue
        for w in re.findall(r"[a-z0-9-]+", t.lower()):
            if stem(w) in taken:
                errs.append(f"keyword {t!r} repeats the word {w!r} from the name or subtitle")
    text = V.URL_RE.sub(" ", STACK.read_text(encoding="utf-8")).lower()  # a keyword inside an address does not count
    errs += [f"keyword {t!r} does not appear in the content's text" for t in terms
             if t.strip() and not re.search(r"(?<![a-z0-9])" + re.escape(t.strip().lower()) + r"(?![a-z0-9])", text)]
    rep.check("keywords: from the settled candidates, comma-separated with no space after a comma, no word of the name or "
              "subtitle, each found in the content's text (addresses left out)", errs, f"{len(terms)} keywords, {units(kw)} characters: {kw}")

    # the listing rules, on the listing's own fields
    errs = []
    fields = list(strings(listing))
    if listing.get("primaryCategory") != "Reference":
        errs.append(f"primaryCategory is {listing.get('primaryCategory')!r}, not Reference")
    sec = listing.get("secondaryCategory")
    if sec is not None and (not isinstance(sec, str) or sec.lower() in ("education", "reference")):
        errs.append(f"secondaryCategory is {sec!r}: a secondary category is never Education or the primary")
    for p, s in fields:
        for why, pattern in BANNED:
            for m in re.finditer(pattern, s, re.I):
                errs.append(f"{p}: {why}: {m.group(0)!r}")
    products = list(OTHER_PRODUCTS) + [x for sol in d.get("solutions", []) for x in (sol.get("name"), sol.get("shortName")) if x]
    for p, s in fields:
        if p.split(".")[-1] in URLS:
            continue  # an address names its host
        for name in products:
            if re.search(r"(?<![A-Za-z0-9])" + re.escape(name) + r"(?![A-Za-z0-9])", s, re.I):
                errs.append(f"{p}: names another product ({name})")
        if p != "$.copyright" and MAKER_SURNAME.lower() in s.lower():
            errs.append(f"{p}: names the maker, who appears only in the copyright line")
    rep.check("listing rules: category Reference, never Education; no training, course, lesson, certification-prep or "
              "leadership language; no lenses framing or multi-lensatic; no promise words; no other product named; the maker "
              "only in the copyright line (case-insensitive, listing fields only)", errs, f"{len(fields)} strings")

    # emoji: none in any field (App Store Connect rejected the compass in the promotional text and description, 24 October 2026)
    errs = []
    for p, s in fields:
        for m in EMOJI_RE.finditer(s):
            errs.append(f"{p}: emoji U+{ord(m.group(0)):04X}")
    rep.check("no emoji in any field (App Store Connect rejects them)", errs)

    # the first release (Ken's ruling, 23 November 2026): nothing reads as new in a version or as a change from an earlier app
    errs = []
    if listing.get("version") == FIRST_VERSION:
        for k in FIRST_RELEASE_FIELDS:
            s = str(listing.get(k) or "").replace(REVIEW_WITHDRAWN, " ")
            for why, pattern in NOT_FIRST:
                errs += [f"{k}: {why}: {m.group(0)!r}" for m in re.finditer(pattern, s, re.I)]
    rep.check(f"a first release: {FIRST_VERSION} has no What's New, and no subtitle, promotional text, description or review "
              "note reads as new in a version or compares the app with an earlier one", errs,
              f"version {listing.get('version')}, {len(FIRST_RELEASE_FIELDS)} fields")

    # the addresses, the version and the app's answers
    errs = []
    avail = listing.get("availability") if isinstance(listing.get("availability"), dict) else {}
    names = lambda v: v if isinstance(v, list) and all(isinstance(x, str) for x in v) else []  # noqa: E731
    for k, (url, file) in URLS.items():
        if listing.get(k) != url:
            errs.append(f"{k} is {listing.get(k)!r}, expected {url!r}")
        if not (DOCS / file).is_file():
            errs.append(f"{k}: docs/{file} does not exist")
    for k in ("copyright", "secondaryCategory", "price", "availability", "privacyNutrition", "ageRating"):
        if listing.get(k) != PINNED[k]:
            errs.append(f"{k} is {listing.get(k)!r}, expected {PINNED[k]!r}")
    try:
        info = plistlib.loads(INFO.read_bytes())
        privacy = plistlib.loads(PRIVACY.read_bytes())
        project = PROJECT_YML.read_text(encoding="utf-8")
        m = re.search(r'^\s*MARKETING_VERSION:\s*"?([^"\s]+)"?\s*$', project, re.M)
        if listing.get("version") != (m.group(1) if m else None):
            errs.append(f"version {listing.get('version')!r} is not the app's MARKETING_VERSION ({m.group(1) if m else 'missing'})")
        # the devices the listing launches on are the devices the app builds for
        fams = re.findall(r'^\s*TARGETED_DEVICE_FAMILY:\s*"?([0-9,]+)"?\s*$', project, re.M)
        builds = [FAMILY.get(n, n) for n in fams[0].split(",")] if len(fams) == 1 else None
        devices = avail.get("devices")
        if builds is None:
            errs.append(f"ios/project.yml sets TARGETED_DEVICE_FAMILY {len(fams)} times, expected once (the app target)")
        elif devices != builds:
            errs.append(f"availability.devices {devices!r} is not what the app builds for (TARGETED_DEVICE_FAMILY {fams[0]}: {builds!r})")
        if listing.get("exportCompliance") != {"usesNonExemptEncryption": info.get("ITSAppUsesNonExemptEncryption")} \
                or info.get("ITSAppUsesNonExemptEncryption") is not False:
            errs.append("exportCompliance does not match ITSAppUsesNonExemptEncryption false in Info.plist")
        if privacy.get("NSPrivacyCollectedDataTypes") != [] or privacy.get("NSPrivacyTracking") is not False:
            errs.append("privacyNutrition says Data Not Collected, but the privacy manifest declares collection or tracking")
    except Exception as exc:  # noqa: BLE001
        errs.append(f"reading the app's settings: {exc}")
    if REVIEW_SUPPORT not in str(listing.get("reviewNotes", "")):
        errs.append("reviewNotes do not carry the support sentence")
    if listing.get("version") == FIRST_VERSION and listing.get("whatsNew") is not None:
        errs.append(f"whatsNew is set for {FIRST_VERSION}, the first version")
    if listing.get("version") != FIRST_VERSION and not listing.get("whatsNew"):
        errs.append(f"whatsNew is empty for version {listing.get('version')}")
    if listing.get("version") == FIRST_VERSION and REVIEW_WITHDRAWN not in str(listing.get("reviewNotes", "")):
        errs.append("reviewNotes do not carry the withdrawn submission's sentence")
    rep.check("the support, marketing and privacy addresses are the site's own pages and exist in docs/; copyright, secondary "
              "category (none), price, availability, age rating and privacy answer as settled; version, devices, encryption "
              "and privacy agree with the app", errs,
              f"version {listing.get('version')}; {', '.join(names(avail.get('countriesOrRegions')))} only, on "
              f"{' and '.join(names(avail.get('devices')))}")

    # the README carries the tagline and the wayfinder line from content
    errs = []
    lines = README.read_text(encoding="utf-8").split("\n")
    if lines[:4] != ["# Lensatic", "", meta.get("tagline"), ""]:
        errs.append("the README does not open with its title and, on its own line under it, meta.tagline")
    if len(lines) < 5 or meta.get("wayfinder", "\0") not in lines[4]:
        errs.append("the README's opening paragraph does not carry meta.wayfinder")
    top = "\n".join(lines[:lines.index("## License")] if "## License" in lines else lines)
    if resolve(d, meta.get("about", {}).get("notAffiliated", "\0")) not in top.split("\n"):
        errs.append("the README's top section does not carry the not-affiliated line, from content, on its own line")
    rep.check("README: the tagline on its own line under the title, the wayfinder line in the opening paragraph and the "
              "not-affiliated line in the top section, from content", errs)

    # the copy sheet
    fresh = sheet(listing)
    have = SHEET.read_text(encoding="utf-8") if SHEET.is_file() else None
    rep.check("store/app-store.md equals a fresh generation from store/app-store.json",
              [] if have == fresh else ["store/app-store.md is missing" if have is None else "store/app-store.md is stale; run tools/check_listing.py --write"],
              f"{len(FIELDS)} headings")

    # the screenshot list
    errs = []
    try:
        shots = load(SHOTS)["screenshots"]
    except FileNotFoundError:
        shots, errs = [], ["ios/store/screenshots.json is missing; run tools/ios_shots.sh --store"]
    except Exception as exc:  # noqa: BLE001
        shots, errs = [], [f"ios/store/screenshots.json: {exc}"]
    by_device: dict[str, list[dict]] = {}
    for s in shots:
        by_device.setdefault(str(s.get("device")), []).append(s)
    kinds = sorted(dev.split("-")[0] for dev in by_device)
    if not errs and kinds != ["iPad", "iPhone"]:
        errs.append(f"devices {sorted(by_device)}: expected one iPhone and one iPad")
    for dev, items in by_device.items():
        kind = dev.split("-")[0]
        display, w, h = DISPLAYS.get(kind, ("?", 0, 0))
        if [s.get("screen") for s in items] != list(STORE_SCREENS) or [s.get("order") for s in items] != list(range(1, 9)):
            errs.append(f"{dev}: screens {[s.get('screen') for s in items]}, expected {list(STORE_SCREENS)} in order 1 to 8")
        for s in items:
            if s.get("file") != f"{s.get('order', 0):02d}_{dev}_{s.get('screen')}.png":
                errs.append(f"{dev}: file {s.get('file')!r} is not <nn>_<device>_<screen>.png")
            if (s.get("display"), s.get("width"), s.get("height")) != (display, w, h):
                errs.append(f"{s.get('file')}: {s.get('display')} {s.get('width')} x {s.get('height')}, expected {display} {w} x {h}")
            for k in ("sha256", "contentSha256"):
                if not re.fullmatch(r"[0-9a-f]{64}", str(s.get(k))):
                    errs.append(f"{s.get('file')}: no {k}")
    # two captures of one screen differ in their files, and can in a status bar icon, but not below the status bar
    for k, what in (("sha256", "file"), ("contentSha256", "content")):
        hashes = [s.get(k) for s in shots]
        errs += [f"two screenshots share the {what} SHA-256 {x[:12]}" for x in sorted({x for x in hashes if x and hashes.count(x) > 1})]
    rep.check("ios/store/screenshots.json: eight screens per device (Home, My Path, the Frameworks tab, a Framework card, "
              "a play linked into the navigator, Search, the Field Guide, a play) at Apple's sizes (iPhone 6.3-inch 1206 x 2622, iPad 13-inch 2064 x 2752), "
              "each with the SHA-256 of its file and of its pixels below the status bar, no two alike", errs, f"{len(shots)} screenshots")

    # the house rules in ios/store/
    errs, scanned = [], 0
    for p in sorted(STORE.rglob("*")) if STORE.is_dir() else []:
        if not p.is_file() or p.name == ".DS_Store":
            continue
        scanned += 1
        text = p.read_text(encoding="utf-8", errors="replace")
        rel = p.relative_to(ROOT)
        errs += [f"{rel}:{ln}: em dash" for ln, line in enumerate(text.splitlines(), 1) if "\u2014" in line]
        errs += [f"{rel}:{ln}: the forbidden word" for ln, line in enumerate(text.splitlines(), 1) if V.FORBIDDEN_WORD in line]
        errs += [f"{rel}: an email address" for _ in EMAIL_RE.finditer(text)]
    rep.check("no em dash, forbidden word or email address in ios/store/", sorted(set(errs)), f"{scanned} files")


def write() -> None:
    d = load(STACK)
    listing = load(LISTING)
    listing["promotionalText"] = build_promotional(d)
    listing["description"] = build_description(d)
    LISTING.write_text(json.dumps(listing, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    SHEET.write_text(sheet(listing), encoding="utf-8")
    print(f"wrote {LISTING.relative_to(ROOT)} (promotional text and description from content) and {SHEET.relative_to(ROOT)}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true", help="rebuild the derived fields and the copy sheet")
    args = ap.parse_args()
    if args.write:
        write()
    rep = V.Report()
    check(rep)
    print("\n".join(rep.lines))
    if rep.failures:
        print(f"LISTING RED ({len(rep.failures)} failing check{'s' if len(rep.failures) != 1 else ''})")
        return 1
    print("LISTING GREEN")
    return 0


if __name__ == "__main__":
    sys.exit(main())
