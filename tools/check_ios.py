#!/usr/bin/env python3
"""Battery checks for the iOS app (session 8, section 4.5).

On every machine: the colour sets, the Library's guide.json and plays.json and What Changed's content/changes.json equal fresh
generations; nothing under ios/ names a forbidden API (web views, networking, stored defaults or scene state, file writes but the
progress store's one, third-party modules, analytics or crash reporting, or anything the privacy manifest would have to declare;
Safari's viewer only in the in-app reader, R3); the only outside addresses in the Swift sources are the policy, support and source
links; the app and its widget share exactly one App Group, the one the progress store names; every font call scales with Dynamic Type; the six TrueType faces and
their OFL.txt are the pinned files and every face is registered; the app carries no copy of content/stack.json or
web/src/about-photo.jpg and references both by path; the privacy manifest and Info.plist hold exactly their values;
the icon is an Icon Composer document whose one layer is web/src/mark.svg's drawing, in Light, Dark and Tinted; the mark is
web/src/mark.svg byte for byte; no em dash, no
forbidden word and no email address in the app's text files.

Where Xcode works (xcodebuild -version succeeds): the committed project equals a fresh XcodeGen generation from
ios/project.yml, and the app builds and passes its unit and UI tests on the newest iPhone simulator. Elsewhere that
stage prints one SKIP line with the reason, so the battery still runs without Xcode.

Usage: python3 tools/check_ios.py [--no-xcode]
"""
from __future__ import annotations

import argparse
import filecmp
import hashlib
import json
import plistlib
import re
import shutil
import struct
import subprocess
import time
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import validate as V  # noqa: E402  (the forbidden word, the report format)

IOS = ROOT / "ios"
APP = IOS / "Lensatic"
PROJECT_YML = IOS / "project.yml"
XCODEPROJ = IOS / "Lensatic.xcodeproj"
INFO = APP / "Info.plist"
PRIVACY = APP / "Resources" / "PrivacyInfo.xcprivacy"
ASSETS = APP / "Resources" / "Assets.xcassets"
FONTS = APP / "Resources" / "Fonts"
# the app icon (R5, item 15): an Icon Composer document, the mark in three looks (Light, Dark, Tinted) with the system glass
ICON = APP / "Resources" / "AppIcon.icon"
MARK = ASSETS / "Mark.imageset" / "mark.svg"
TMP = ROOT / ".tmp" / "ios-check"
XCODEGEN = ROOT / ".tmp" / "xcodegen" / "bin" / "xcodegen"
BATTERY_DERIVED = ROOT / ".tmp" / "DerivedData-battery"
# seconds: a failing test must turn the battery red, never hang it. Lensatic 2.0, Round 2: the test stage is split. The
# app is built once for testing, then the tests run in parts, each a run of its own with this limit: the unit tests, the
# UI audits, the navigator's UI tests, and every other UI test. Round 1 had raised one limit to 3600 for the whole
# stage; each part now fits inside the 1800 the stage had before, with room.
PART_TIMEOUT = 1800
UITESTS = IOS / "LensaticUITests"
UI_CLASS = "LensaticUITests/LensaticUITests"
# the parts of the UI suite. A test named in no part runs in the last one, so a new test is never left out; the static
# check holds every name below to a test that exists
UI_AUDITS = ["testEveryScreenPassesTheAuditAtTheLargestTextSize", "testEveryScreensControlsHaveSpokenLabels", "testMyPathsVoiceOverOrder",
             "testTheWidgetsInBothAppearancesReadAsOneElement", "testWelcomeFitsWithoutScrolling",
             "testSweep01Stack", "testSweep02Matrix", "testSweep03Functions", "testSweep04AIColumn", "testSweep05Sources",
             "testSweep06Glossary", "testSweep07About", "testSweep08Chapter"]


def ui_tests(path: Path) -> list[str]:
    """The test methods a UI test file declares."""
    return re.findall(r"^\s*func (test\w+)\(\)", path.read_text(encoding="utf-8"), re.M) if path.exists() else []


def test_parts() -> list[tuple[str, list[str]]]:
    """The test stage's parts, each as a name and its xcodebuild selectors. Together they run every test once."""
    navigator = ui_tests(UITESTS / "FrameworksUITests.swift")
    named = UI_AUDITS + navigator
    return [("unit tests", ["-only-testing:LensaticTests"]),
            ("UI tests: the audits", [f"-only-testing:{UI_CLASS}/{t}" for t in UI_AUDITS]),
            ("UI tests: the navigator", [f"-only-testing:{UI_CLASS}/{t}" for t in navigator]),
            ("UI tests: the rest", ["-only-testing:LensaticUITests"] + [f"-skip-testing:{UI_CLASS}/{t}" for t in named])]

# IBM's own TrueType faces, byte for byte from IBM's release archives for @ibm/plex-sans 1.1.0 and @ibm/plex-mono
# 2.5.0 (session 11: nothing converted, subset or renamed; session 8's conversion is retired), and IBM's licence beside them.
# The redesign (R1, 26 October 2026) adds Sans SemiBold and Mono Medium from the same two archives, for its 600 and 500 weights.
FONT_PINS = {
    "IBMPlexSans-Regular.ttf": "975dcda37d80f038dcd143c22e33ca2d97a0cc5a929aace1c749153b0fe1afa5",
    "IBMPlexSans-SemiBold.ttf": "a20caf8286023a6a7a85e40b1d2a4ae9fc3e3b1f9eda8f4c542dd4986af67bb1",
    "IBMPlexSans-Bold.ttf": "9e6c74a889a700d707613d24548fe4ffa6bc59559a0689d2cf9e133bdcdafb2f",
    "IBMPlexMono-Regular.ttf": "7c6fbddca4b700be918f5f6183d9bd4464fa427fe435f0b480d77fe2bb8c5a43",
    "IBMPlexMono-Medium.ttf": "98fbd727aae340b236955879dabed4d991aac9e8e90b3b2a67ce4a59221cc97c",
    "IBMPlexMono-Bold.ttf": "74e5eedcfa4596497d34e19023cabdabd3a8c852b903007a5654a59591a72ffb",
    "OFL.txt": "7e6b2818edbd8f6a01ae80641cc8f16a51080d08fb4e532be3a0b6f74adb07da",
}
# the icon's three looks (R5): the light tokens' paper and the guides green; today's dark look (the 1024 render the icon was
# until build 2: its near-black ground and its green); and the one-colour mark iOS tints (white on black)
ICON_FILLS = {None: ("#F3F4F1", "#4A5D23"), "dark": ("#050503", "#68E741"), "tinted": ("#000000", "#FFFFFF")}
# the only outside addresses the Swift sources may name (the privacy policy's claim; check_web.py pins the same three)
POLICY_LINKS = ("https://kensden.github.io/lensatic/privacy.html", "https://kensden.github.io/lensatic/support.html",
                "https://github.com/KensDen/lensatic")
# section 3.7, and section 2.4's promise that the privacy manifest has nothing to declare (file timestamps, disk space,
# system boot time, the active keyboards, stored defaults): each pattern is matched in code, never in comments
FORBIDDEN = {
    "a web view": r"WKWebView|SFSafariViewController|UIWebView",
    "networking": r"URLSession|NSURLConnection|\bimport\s+Network\b|CFNetwork|nw_connection",
    "stored defaults or scene state": r"UserDefaults|AppStorage|SceneStorage",
    "a file write (FileManager)": r"FileManager|\.write\s*\(\s*to\s*:|createFile|FileHandle",
    "analytics or crash reporting": r"MXMetricManager|MetricKit|ASIdentifierManager|ATTrackingManager|AdSupport|AppTrackingTransparency",
    "a file timestamp": r"(?i)(creation|modification|contentModification|contentAccess|attributeModification)Date|fileModificationDate|attributesOfItem|getattrlist|\bf?stat\s*\(",
    "disk space": r"(?i)volume(Available|Total)Capacity|systemFreeSize|systemSize",
    "system boot time": r"systemUptime|mach_absolute_time|kern\.boottime",
    "the active keyboards": r"activeInputModes|UITextInputMode",
}
# Core Spotlight (R2) puts the published entries, steps and plays in the on-device iOS search index; UniformTypeIdentifiers
# names their content type
# R3: SafariServices for the in-app reader (Safari's viewer, its own process), WidgetKit for the home screen widget,
# AppIntents for Siri and Shortcuts, ImageIO to draw the playbook's tall figures at the screen's size, and LinkPresentation
# to give the share sheet the card's own preview, so it never fetches a source's address to make one
ALLOWED_IMPORTS = {"Foundation", "SwiftUI", "UIKit", "Observation", "CryptoKit", "XCTest", "CoreSpotlight", "UniformTypeIdentifiers",
                   "SafariServices", "WidgetKit", "AppIntents", "ImageIO", "LinkPresentation"}
# the in-app reader (R3): every outside address opens in Safari's viewer, which loads the page in Safari's own process; the app
# makes no network call and cannot see the page. This file alone may name SFSafariViewController; WKWebView stays forbidden.
READER = APP / "Views" / "Reader.swift"
READER_ALLOWED = ("SFSafariViewController",)
WIDGET = IOS / "LensaticWidget"
ENTITLEMENTS = {APP / "Lensatic.entitlements": "the app", WIDGET / "LensaticWidget.entitlements": "the widget"}
# the redesign (R1, 26 October 2026): the reader's trailhead and checked steps stay on the device in one JSON file. This
# file alone may name FileManager (for the app's Application Support folder) and write, and only that one file; every
# other forbidden name stays forbidden in it too
PROGRESS_STORE = APP / "Model" / "ProgressStore.swift"
PROGRESS_ALLOWED = ("FileManager", ".write(to:")
EM_DASH_SUFFIXES = {".swift", ".yml", ".plist", ".xcprivacy", ".json"}
PRIVACY_VALUES = {"NSPrivacyTracking": False, "NSPrivacyTrackingDomains": [], "NSPrivacyCollectedDataTypes": [], "NSPrivacyAccessedAPITypes": []}
INFO_VALUES = {
    "CFBundleDisplayName": "Lensatic",
    "CFBundleShortVersionString": "$(MARKETING_VERSION)",
    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
    "ITSAppUsesNonExemptEncryption": False,
    # Round 4: the launch screen is the app's own ground (the bg colour set, light and dark), not a white page
    "UILaunchScreen": {"UIColorName": "bg"},
    "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait", "UIInterfaceOrientationLandscapeLeft",
                                         "UIInterfaceOrientationLandscapeRight"],
    "UISupportedInterfaceOrientations~ipad": ["UIInterfaceOrientationPortrait", "UIInterfaceOrientationPortraitUpsideDown",
                                              "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"],
    "UIAppFonts": [n for n in FONT_PINS if n.endswith(".ttf")],
    # the app's own links (R3): the widget's taps and the open intents, which only move around the app
    "CFBundleURLTypes": [{"CFBundleURLName": "io.github.kensden.lensatic", "CFBundleURLSchemes": ["lensatic"]}],
}
PROJECT_SETTINGS = {"PRODUCT_BUNDLE_IDENTIFIER": "io.github.kensden.lensatic", "MARKETING_VERSION": '"2.0"',
                    # Lensatic 2.0, build 9 (Round 8, 1 December 2026: the fixes from the fresh-eyes review of build 8;
                    # build 7 went to TestFlight on 26 November and was held, build 8 on 28 November). 2.0 is the first
                    # public release, and its build number is above every build uploaded before it (1.0 build 4, 1.0.1
                    # builds 5 and 6, 2.0 builds 7 and 8), so App Store Connect takes it whether it reads build numbers
                    # per version or across the app
                    "CURRENT_PROJECT_VERSION": '"9"', "TARGETED_DEVICE_FAMILY": '"1,2"', "CODE_SIGN_STYLE": "Automatic",
                    # Xcode 27's recommended settings (R5, item 13)
                    "xcodeVersion": '"27.1"', "BuildIndependentTargetsInParallel": "YES", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
                    "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES", "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
                    "REGISTER_APP_GROUPS": "YES", "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES", "DEAD_CODE_STRIPPING": "YES",
                    "GCC_C_LANGUAGE_STANDARD": "gnu17", "CLANG_CXX_LANGUAGE_STANDARD": "gnu++20"}


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def tracked_files(root: Path) -> list[Path]:
    return sorted(p for p in root.rglob("*") if p.is_file() and "xcuserdata" not in p.parts and p.name != ".DS_Store")


def tree_diff(a: Path, b: Path) -> list[str]:
    """Paths that differ between two trees, or exist in only one (xcuserdata and .DS_Store left out)."""
    ra = {p.relative_to(a) for p in tracked_files(a)} if a.is_dir() else set()
    rb = {p.relative_to(b) for p in tracked_files(b)} if b.is_dir() else set()
    out = [f"only in the committed tree: {p}" for p in sorted(ra - rb)] + [f"only in the fresh generation: {p}" for p in sorted(rb - ra)]
    out += [f"differs: {p}" for p in sorted(ra & rb) if not filecmp.cmp(a / p, b / p, shallow=False)]
    return out


def target_block(yml: str, name: str) -> str:
    """One target's lines under targets: in project.yml, up to the next target or top-level key."""
    m = re.search(r"^targets:[ \t]*\n(.*?)(?=^\S|\Z)", yml, re.M | re.S)
    m = re.search(rf"^  {re.escape(name)}:[ \t]*\n(.*?)(?=^  \S|\Z)", m.group(1) if m else "", re.M | re.S)
    return m.group(1) if m else ""


def swift_sources(root: Path = IOS) -> list[Path]:
    return sorted(root.rglob("*.swift"))


def strip_comments(text: str) -> str:
    """Swift source without its comments, so a comment that names an API is not a use of it. String literals are kept
    whole (a // or /* inside a string is not a comment); line breaks are kept, so offsets still map to lines."""
    out, i, n = [], 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i)
            i = n if j < 0 else j
        elif text.startswith("/*", i):
            depth, i = 1, i + 2
            while i < n and depth:
                if text.startswith("/*", i):
                    depth, i = depth + 1, i + 2
                elif text.startswith("*/", i):
                    depth, i = depth - 1, i + 2
                else:
                    out.append("\n" if text[i] == "\n" else "")
                    i += 1
        elif text[i] == '"' or (text[i] == "#" and re.match(r'#+"', text[i:])):
            m = re.match(r'(#*)("""|")', text[i:])
            hashes, quote = m.group(1), m.group(2)
            end = quote + hashes
            j = i + len(m.group(0))
            while j < n and not text.startswith(end, j):
                j += 2 if (text[j] == "\\" and not hashes) else 1
            j = min(n, j + len(end))
            out.append(text[i:j])
            i = j
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def call_args(text: str, start: int) -> str:
    """The argument list of the call whose opening parenthesis is at start."""
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "(":
            depth += 1
        elif text[i] == ")":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    return text[start:]


def png_chunks(data: bytes) -> list[tuple[bytes, bytes]]:
    out, i = [], 8
    while i < len(data):
        n = struct.unpack(">I", data[i:i + 4])[0]
        out.append((data[i + 4:i + 8], data[i + 8:i + 8 + n]))
        i += 12 + n
    return out


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


# --------------------------------------------------------------------------- the static checks
def check_static(rep) -> None:
    # generated files equal fresh generations
    shutil.rmtree(TMP, ignore_errors=True)
    TMP.mkdir(parents=True)
    gen = run([sys.executable, str(ROOT / "tools" / "gen_ios_colors.py"), "--out", str(TMP / "Colors")])
    errs = [gen.stderr.strip()[:200]] if gen.returncode else tree_diff(ASSETS / "Colors", TMP / "Colors")
    rep.check("iOS colour sets equal a fresh tools/gen_ios_colors.py run from the styles.css tokens", errs,
              f"{len(list((ASSETS / 'Colors').glob('*.colorset')))} colour sets")
    lib = run([sys.executable, str(ROOT / "tools" / "build_library.py"), "--check"])
    rep.check("the Library's guide.json and plays.json equal a fresh tools/build_library.py run, and every chapter's and play's summary "
              "keeps the short-text rules", [x for x in lib.stdout.splitlines() if x] or ([lib.stderr.strip()[:200]] if lib.returncode else []))
    ch = run([sys.executable, str(ROOT / "tools" / "build_changes.py"), "--check"])
    rep.check("What Changed: content/changes.json equals a fresh tools/build_changes.py run over the content's release history",
              [x for x in ch.stdout.splitlines() if x] or ([ch.stderr.strip()[:200]] if ch.returncode else []))

    # R4: Reduce Motion. Every animation the app and the widget start (withAnimation, .animation, a scroll or a sheet
    # presented animated) names the setting on its own line, so none moves the screen when the reader has turned motion off
    errs = []
    for p in swift_sources():
        if not (p.is_relative_to(APP) or p.is_relative_to(WIDGET)):
            continue
        for n, line in enumerate(strip_comments(p.read_text(encoding="utf-8")).splitlines(), 1):
            if re.search(r"withAnimation\(|\.animation\(|animated:\s*(?!false)", line) and not re.search(r"ReduceMotion|reduceMotion", line):
                errs.append(f"{p.relative_to(ROOT)}:{n}: an animation that does not follow Reduce Motion")
    rep.check("Reduce Motion: every animation in the app and the widget follows the setting", errs)

    # section 3.7: forbidden names, modules, outside addresses
    errs, urls = [], 0
    for p in swift_sources():
        code = strip_comments(p.read_text(encoding="utf-8"))
        rel = p.relative_to(ROOT)
        for what, pattern in FORBIDDEN.items():
            for m in re.finditer(pattern, code):
                if p == PROGRESS_STORE and re.sub(r"\s", "", m.group(0)) in PROGRESS_ALLOWED:
                    continue
                if p == READER and m.group(0) in READER_ALLOWED:
                    continue
                errs.append(f"{rel}:{code.count(chr(10), 0, m.start()) + 1}: {what} ({m.group(0)})")
        for m in re.finditer(r"^\s*(?:@testable\s+)?import\s+([A-Za-z_][A-Za-z0-9_]*)", code, re.M):
            if m.group(1) not in ALLOWED_IMPORTS and m.group(1) != "Lensatic":
                errs.append(f"{rel}: imports {m.group(1)}, which is not one of Apple's frameworks the app uses")
        if p.is_relative_to(APP) or p.is_relative_to(WIDGET):  # the shipped app and widget; the tests' samples never ship
            for m in re.finditer(r"[A-Za-z][A-Za-z0-9+.-]*://[^\s\"'\\)]*", code):
                urls += 1
                if m.group(0) not in POLICY_LINKS:
                    errs.append(f"{rel}: names the address {m.group(0)[:60]}")
    for bad in ("Package.swift", "Package.resolved", "Podfile", "Cartfile"):
        errs += [f"{p.relative_to(ROOT)}: a package manifest" for p in IOS.rglob(bad)]
    yml = PROJECT_YML.read_text(encoding="utf-8") if PROJECT_YML.exists() else ""
    if re.search(r"^\s*packages\s*:", yml, re.M):
        errs.append("ios/project.yml has a packages: entry")
    rep.check("no web view, networking, stored defaults or scene state, FileManager, package, analytics or crash reporting, "
              "and no API the privacy manifest would declare, anywhere under ios/; the app's Swift sources name no outside address "
              "but the policy, support and source links", errs, f"{len(swift_sources())} Swift files, {urls} addresses in the app")

    # the redesign (R1): the one file write is the progress store's, atomic, under data protection, in Application Support
    errs = []
    code = strip_comments(PROGRESS_STORE.read_text(encoding="utf-8")) if PROGRESS_STORE.exists() else ""
    writes = list(re.finditer(r"\.write\s*\(\s*to\s*:", code))
    if not code:
        errs.append("ios/Lensatic/Model/ProgressStore.swift is missing")
    if len(writes) != 1:
        errs.append(f"ProgressStore.swift writes {len(writes)} times, expected once")
    for m in writes:
        args = call_args(code, m.start() + code[m.start():].index("("))
        if ".atomic" not in args or "completeFileProtection" not in args:
            errs.append("ProgressStore.swift's write is not atomic with complete file protection")
    for m in re.finditer(r"FileManager\.default\.urls\s*\(\s*for\s*:\s*\.(\w+)", code):
        if m.group(1) != "applicationSupportDirectory":
            errs.append(f"ProgressStore.swift reaches the {m.group(1)} folder, not Application Support")
    if not re.search(r"\.applicationSupportDirectory", code):
        errs.append("ProgressStore.swift does not keep its file in Application Support")
    group = re.search(r'appGroup\s*=\s*"([^"]+)"', code)
    if not group:
        errs.append("ProgressStore.swift names no App Group")
    for m in re.finditer(r"containerURL\s*\(\s*forSecurityApplicationGroupIdentifier\s*:\s*(\w+)", code):
        if m.group(1) != "appGroup":
            errs.append("ProgressStore.swift opens a group container other than its App Group")
    for ent, who in ENTITLEMENTS.items():
        props = plistlib.loads(ent.read_bytes()) if ent.exists() else None
        want = {"com.apple.security.application-groups": [group.group(1)]} if group else None
        if props != want:
            errs.append(f"{ent.relative_to(ROOT)}: {who}'s entitlements are {props}, expected exactly the progress store's App Group")
    rep.check("progress: the app's one file write is ios/Lensatic/Model/ProgressStore.swift's, once, atomic, under complete file "
              "protection, in the App Group's container that only the app and its widget open (R3; an earlier build's file in the app's "
              "Application Support folder moves there once); the two targets' entitlements hold that one App Group and nothing else; "
              "nothing leaves the device", errs, group.group(1) if group else "")

    # section 3.8: every font scales with Dynamic Type
    errs = []
    for p in swift_sources(APP) + swift_sources(WIDGET):
        code = strip_comments(p.read_text(encoding="utf-8"))
        rel = p.relative_to(ROOT)
        if re.search(r"\.system\s*\(\s*size\s*:", code):
            errs.append(f"{rel}: a fixed system font size")
        for m in re.finditer(r"(?:Font)?\.custom\s*\(", code):
            if "relativeTo:" not in call_args(code, m.end() - 1):
                errs.append(f"{rel}: Font.custom without relativeTo:")
        for m in re.finditer(r"UIFont\s*\(\s*name\s*:", code):
            if "UIFontMetrics" not in code[m.end():m.end() + 200]:
                errs.append(f"{rel}: a UIFont not scaled by UIFontMetrics")
        if re.search(r"UIFont\.(?:systemFont|boldSystemFont|monospacedSystemFont)\s*\(\s*ofSize", code):
            errs.append(f"{rel}: a fixed UIKit font size")
    rep.check("type: no fixed font size; every Font.custom call passes relativeTo:, every UIFont is scaled by UIFontMetrics", errs)

    # section 3.9: the fonts
    errs = []
    present = sorted(p.name for p in FONTS.iterdir() if p.is_file() and p.name != ".DS_Store") if FONTS.is_dir() else []
    if present != sorted(FONT_PINS):
        errs.append(f"ios/Lensatic/Resources/Fonts/ holds {present}, expected {sorted(FONT_PINS)}")
    for name, want in FONT_PINS.items():
        p = FONTS / name
        if p.exists() and sha(p) != want:
            errs.append(f"{name}: SHA-256 {sha(p)[:12]} is not the pinned {want[:12]}")
    if (FONTS / "OFL.txt").exists() and not filecmp.cmp(FONTS / "OFL.txt", ROOT / "web" / "src" / "fonts" / "OFL.txt", shallow=False):
        errs.append("ios/Lensatic/Resources/Fonts/OFL.txt is not web/src/fonts/OFL.txt byte for byte")
    info = plistlib.loads(INFO.read_bytes()) if INFO.exists() else {}
    for name in (n for n in FONT_PINS if n.endswith(".ttf")):
        if name not in info.get("UIAppFonts", []):
            errs.append(f"{name} is not registered under UIAppFonts")
        if name not in yml:
            errs.append(f"{name} is not listed in ios/project.yml")
    rep.check("fonts: the six IBM Plex TrueType faces and OFL.txt are the pinned files by SHA-256, and every face is under UIAppFonts",
              errs, f"{len(FONT_PINS)} files")

    # section 2.5 and 3.6: content and the photo by reference only
    errs = []
    refs = {ROOT / "content" / "stack.json": "../content/stack.json", ROOT / "web" / "src" / "about-photo.jpg": "../web/src/about-photo.jpg"}
    want = {sha(src): src.name for src in refs}
    for p in tracked_files(IOS):
        if p.name in {src.name for src in refs} or sha(p) in want:
            errs.append(f"{p.relative_to(ROOT)}: a copy of {want.get(sha(p), p.name)}")
    app_yml = target_block(yml, "Lensatic")
    for src, path in refs.items():
        if not re.search(r"path:\s*" + re.escape(path) + r"\s*\n\s*buildPhase:\s*resources", app_yml):
            errs.append(f"ios/project.yml does not reference {path} as a resource of the Lensatic target")
    rep.check("no copy of content/stack.json or web/src/about-photo.jpg under ios/; the app target in ios/project.yml references both "
              "by path as resources", errs)

    # sections 2.2 to 2.4: the manifest, Info.plist and the project settings
    errs = []
    privacy = plistlib.loads(PRIVACY.read_bytes()) if PRIVACY.exists() else None
    if privacy != PRIVACY_VALUES:
        errs.append(f"PrivacyInfo.xcprivacy holds {privacy}, expected {PRIVACY_VALUES}")
    for k, v in INFO_VALUES.items():
        if info.get(k) != v:
            errs.append(f"Info.plist {k} is {info.get(k)!r}, expected {v!r}")
    for k in info:
        if k.endswith("UsageDescription") or k in ("NSAppTransportSecurity", "UIRequiresFullScreen"):
            errs.append(f"Info.plist carries {k}")
    for k, v in PROJECT_SETTINGS.items():
        if not re.search(rf"^\s*{k}:\s*{re.escape(v)}\s*$", yml, re.M):
            errs.append(f"ios/project.yml does not set {k}: {v}")
    if not re.search(r'deploymentTarget:\s*\n\s*iOS:\s*"17\.0"', yml):
        errs.append("ios/project.yml does not set the deployment target to iOS 17.0")
    rep.check("PrivacyInfo.xcprivacy holds exactly the section 2.4 values; Info.plist holds the section 2.3 keys and no usage "
              "description, no transport exception, no full-screen requirement; project.yml holds the section 2.2 settings", errs,
              f"{len(info)} Info.plist keys")

    # section 2.6 and 2.8: the icon and the mark
    errs = []
    if (ASSETS / "AppIcon.appiconset").exists():
        errs.append("AppIcon.appiconset is back: the icon is AppIcon.icon alone")
    if not (ICON / "icon.json").is_file():
        errs.append("the icon is missing")
    else:
        doc = json.loads((ICON / "icon.json").read_text(encoding="utf-8"))

        def fills(specs: list) -> dict:
            out = {}
            for x in specs or []:
                m = re.fullmatch(r"srgb:([\d.]+),([\d.]+),([\d.]+),1\.00000", (x.get("value") or {}).get("solid", ""))
                out[x.get("appearance")] = "#%02X%02X%02X" % tuple(round(float(v) * 255) for v in m.groups()) if m else None
            return out
        layers = [ly for g in doc.get("groups", []) for ly in g.get("layers", [])]
        if doc.get("supported-platforms") != {"squares": ["iOS"]}:
            errs.append(f"the icon's platforms are {doc.get('supported-platforms')}")
        if len(layers) != 1 or layers[0].get("image-name") != "compass.svg" or not layers[0].get("glass"):
            errs.append("the icon is not the one glass layer, compass.svg")
        else:
            ground, mark = fills(doc.get("fill-specializations")), fills(layers[0].get("fill-specializations"))
            for look, (g, m) in ICON_FILLS.items():
                if ground.get(look) != g or mark.get(look) != m:
                    errs.append(f"the icon's {look or 'light'} look is {ground.get(look)} under {mark.get(look)}, expected {g} under {m}")
        svg = (ICON / "Assets" / "compass.svg").read_text(encoding="utf-8") if (ICON / "Assets" / "compass.svg").is_file() else ""
        want = re.findall(r'<path[^>]*\bd="([^"]+)"', (ROOT / "web" / "src" / "mark.svg").read_text(encoding="utf-8"))
        if not want or re.findall(r'<path[^>]*\bd="([^"]+)"', svg) != want or "<text" in svg:
            errs.append("the icon's compass.svg is not web/src/mark.svg's drawing, as paths")
        extra = sorted(q.name for q in (ICON / "Assets").iterdir() if q.name != "compass.svg") if (ICON / "Assets").is_dir() else []
        if extra:
            errs.append(f"the icon holds other assets: {extra}")
    if not MARK.exists() or not filecmp.cmp(MARK, ROOT / "web" / "src" / "mark.svg", shallow=False):
        errs.append("the Mark image set is not web/src/mark.svg byte for byte")
    else:
        props = json.loads((MARK.parent / "Contents.json").read_text(encoding="utf-8")).get("properties", {})
        if props != {"preserves-vector-representation": True, "template-rendering-intent": "template"}:
            errs.append(f"the Mark image set's properties are {props}")
    rep.check("icon: AppIcon.icon alone, one glass layer drawn from web/src/mark.svg, in Light, Dark and Tinted; the mark is "
              "web/src/mark.svg, vector, template", errs)

    # the house rules in the app's own text files
    errs = []
    scanned = 0
    for p in tracked_files(IOS):
        if p.suffix.lower() in V.BINARY_SUFFIXES or p.suffix == ".png":
            continue
        text = p.read_text(encoding="utf-8", errors="replace")
        scanned += 1
        rel = p.relative_to(ROOT)
        if p.suffix in EM_DASH_SUFFIXES or p.name.endswith(".pbxproj"):
            errs += [f"{rel}:{ln}: em dash" for ln, line in enumerate(text.splitlines(), 1) if "\u2014" in line]
        if p.name != "OFL.txt":
            errs += [f"{rel}:{ln}: the forbidden word" for ln, line in enumerate(text.splitlines(), 1) if V.FORBIDDEN_WORD in line]
        for m in re.finditer(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}", text):
            errs.append(f"{rel}: an email address")
    rep.check("no em dash in the app's .swift, .yml, .plist, .xcprivacy, .json and project files; no forbidden word and no "
              "email address in any of its text files", sorted(set(errs)), f"{scanned} text files")


# --------------------------------------------------------------------------- the Xcode stage
def xcode_available() -> tuple[bool, str]:
    try:
        p = run(["xcodebuild", "-version"])
    except FileNotFoundError:
        return False, "xcodebuild is not on PATH"
    if p.returncode != 0:
        return False, (p.stderr.strip().splitlines() or ["xcodebuild -version failed"])[0][:160]
    return True, " ".join(p.stdout.split()[:2])


def newest_iphone() -> tuple[str, str] | None:
    """The newest iPhone on the newest iOS runtime: the highest model number, its standard size (the shortest name)."""
    p = run(["xcrun", "simctl", "list", "devices", "available", "-j"])
    if p.returncode:
        return None
    devices = json.loads(p.stdout)["devices"]
    runtimes = sorted((r for r in devices if ".iOS-" in r and any(d["name"].startswith("iPhone") for d in devices[r])),
                      key=lambda r: [int(x) for x in re.findall(r"\d+", r.split("iOS-")[1])])
    if not runtimes:
        return None
    phones = [d for d in devices[runtimes[-1]] if d["name"].startswith("iPhone")]
    gen = lambda d: int((re.search(r"iPhone (\d+)", d["name"]) or [0, 0])[1])
    phones.sort(key=lambda d: (-gen(d), len(d["name"]), d["name"]))
    return (phones[0]["name"], phones[0]["udid"]) if phones else None


def check_xcode(rep) -> None:
    ok, why = xcode_available()
    if not ok:
        rep.lines.append(f"SKIP  iOS Xcode stage (project generation, build and test): {why}")
        return
    # the committed project equals a fresh XcodeGen generation from project.yml, made in a copy so nothing in ios/ is rewritten
    xcodegen = shutil.which("xcodegen") or (str(XCODEGEN) if XCODEGEN.exists() else None)
    errs, version = [], ""
    if not xcodegen:
        errs.append("XcodeGen is not available: put xcodegen on PATH or unpack the release into .tmp/xcodegen/ (README, iOS app)")
    else:
        version = run([xcodegen, "--version"]).stdout.strip()
        work = TMP / "gen" / ROOT.name  # the same folder name above ios/ as the checkout
        shutil.rmtree(work.parent, ignore_errors=True)
        shutil.copytree(IOS, work / "ios", ignore=shutil.ignore_patterns("Lensatic.xcodeproj", "xcuserdata", "build", ".DS_Store"))
        for rel in ("content/stack.json", "web/src/about-photo.jpg", "tools/validate.py",  # what project.yml references outside ios/
                    "guides/zero-trust/app/guide.json", "playbook/app/plays.json", "hub/site.json", "content/changes.json",
                    "playbook/app/figures", "content/frameworks"):
            (work / rel).parent.mkdir(parents=True, exist_ok=True)
            if (ROOT / rel).is_dir():
                shutil.copytree(ROOT / rel, work / rel)
            else:
                shutil.copy2(ROOT / rel, work / rel)
        g = run([xcodegen, "generate", "--spec", str(work / "ios" / "project.yml"), "--quiet"])
        if g.returncode:
            errs.append(f"xcodegen failed: {(g.stderr or g.stdout).strip()[:200]}")
        else:
            errs += tree_diff(XCODEPROJ, work / "ios" / "Lensatic.xcodeproj")
            if not filecmp.cmp(INFO, work / "ios" / "Lensatic" / "Info.plist", shallow=False):
                errs.append("ios/Lensatic/Info.plist differs from a fresh generation")
    rep.check("ios/Lensatic.xcodeproj and Info.plist equal a fresh XcodeGen generation from ios/project.yml", errs, version)

    # build and test on the newest iPhone simulator, the long step
    phone = newest_iphone()
    if not phone:
        rep.check("the app builds and its unit and UI tests pass on the newest iPhone simulator", ["no iPhone simulator is available"])
        return
    name, udid = phone
    shutil.rmtree(BATTERY_DERIVED, ignore_errors=True)  # a full build every run, so no warning hides in an up-to-date file
    was_booted = udid in run(["xcrun", "simctl", "list", "devices", "booted"]).stdout
    run(["xcrun", "simctl", "boot", udid])
    run(["xcrun", "simctl", "bootstatus", udid, "-b"])
    base = ["xcodebuild", "-project", str(XCODEPROJ), "-scheme", "Lensatic", "-destination", f"platform=iOS Simulator,id={udid}",
            "-derivedDataPath", str(BATTERY_DERIVED)]

    def step(name: str, args: list[str]) -> tuple[str, int | str, float]:
        """One xcodebuild run with the part's limit: its log, its exit code (or why it stopped) and its seconds."""
        started = time.monotonic()
        try:
            p = run(base + args, timeout=PART_TIMEOUT)
            return p.stdout + p.stderr, p.returncode, time.monotonic() - started
        except subprocess.TimeoutExpired as exc:
            run(["pkill", "-f", "xcodebuild -project " + str(XCODEPROJ)])
            out = (exc.stdout or b"").decode("utf-8", "replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
            return out, f"timed out after {PART_TIMEOUT} s", time.monotonic() - started

    # built once, then tested in parts (Round 2): no part waits on the build, and each has the stage's old limit to itself
    log, code, took = step("build", ["build-for-testing"])
    timings = [f"build {took / 60:.0f} min"]
    failed = [] if code == 0 else [f"the build: {code if isinstance(code, str) else f'exit {code}'}"]
    if code == 0:
        for k, (name, selectors) in enumerate(test_parts(), 1):
            bundle = TMP / f"battery-{k}.xcresult"
            shutil.rmtree(bundle, ignore_errors=True)
            out, rc, took = step(name, ["test-without-building", "-resultBundlePath", str(bundle)] + selectors)
            log += f"\n===== {name} =====\n" + out
            timings.append(f"{name} {took / 60:.0f} min")
            if rc != 0:
                failed.append(f"{name}: {rc if isinstance(rc, str) else f'exit {rc}'}")
    code = 0 if not failed else "; ".join(failed)
    if not was_booted:  # a simulator the battery booted is shut down again, so no test process outlives the run
        run(["xcrun", "simctl", "shutdown", udid])
    (TMP / "xcodebuild.log").write_text(log, encoding="utf-8")
    warnings = sorted({l.strip() for l in log.splitlines() if ": warning: " in l and "/ios/Lensatic/" in l})
    # each test bundle's own summary, added up over the parts: the unit tests, then the UI tests
    totals: dict[str, list[int]] = {}
    for b, n, sk, f in re.findall(r"Test Suite '(Lensatic\w*Tests)\.xctest' (?:passed|failed) at [^\n]*\n\s*Executed (\d+) tests?, with "
                                  r"(?:(\d+) tests? skipped and )?(\d+) failures?", log):
        t = totals.setdefault(b, [0, 0, 0])
        t[0] += int(n); t[1] += int(sk or 0); t[2] += int(f)
    summary = "; ".join(f"{b}: {n} tests, {f} failed" + (f", {sk} skipped" if sk else "") for b, (n, sk, f) in totals.items()) or "no test summary"
    summary += " (" + ", ".join(timings) + f"; each part's limit {PART_TIMEOUT // 60} min)"
    # every UI test the sources declare ran in exactly one part
    declared = sum(len(ui_tests(p)) for p in sorted(UITESTS.glob("*.swift")))
    errs = [] if code == 0 else [f"xcodebuild: {code} ({summary}); see .tmp/ios-check/xcodebuild.log"]
    if code == 0 and totals.get("LensaticUITests", [0])[0] != declared:
        errs.append(f"the parts ran {totals.get('LensaticUITests', [0])[0]} UI tests and the sources declare {declared}")
    errs += [f"warning in the app target: {w[:160]}" for w in warnings]
    rep.check("the app builds with no warning in the app target and its unit and UI tests pass on the newest iPhone simulator", errs,
              f"{name}: {summary}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--no-xcode", action="store_true", help="run the static checks only")
    args = ap.parse_args()
    rep = V.Report()
    check_static(rep)
    # the test stage's parts (Round 2): every test a part names exists, and no test is named twice
    declared = [t for p in sorted(UITESTS.glob("*.swift")) for t in ui_tests(p)]
    errs = [f"{t} is named in the audits part and is not a UI test" for t in UI_AUDITS if t not in declared]
    errs += [f"{t} is declared twice" for t in sorted(set(declared)) if declared.count(t) > 1]
    errs += [f"{t} is in two parts" for t in UI_AUDITS if t in ui_tests(UITESTS / "FrameworksUITests.swift")]
    rep.check("the UI suite's parts: every test a part names exists, none is in two parts, and the last part takes every other test", errs,
              f"{len(declared)} UI tests in {len(test_parts()) - 1} parts")
    if args.no_xcode:
        rep.lines.append("SKIP  iOS Xcode stage (project generation, build and test): --no-xcode")
    else:
        check_xcode(rep)
    print("\n".join(rep.lines))
    if rep.failures:
        print(f"iOS RED ({len(rep.failures)} failing check{'s' if len(rep.failures) != 1 else ''})")
        return 1
    print("iOS GREEN")
    return 0


if __name__ == "__main__":
    sys.exit(main())
