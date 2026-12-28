#!/usr/bin/env python3
"""Compliance checks: wellness wording, plain English on consumer screens, and
all colours coming from ThemeTokens.swift."""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHIPPED = ["App", "Shared", "Widgets", "Config", "Packages", "Store/metadata"]
TEXT = {".swift", ".c", ".h", ".plist", ".txt", ".storekit", ".xcprivacy", ".entitlements"}

FORBIDDEN = [
    r"\btreat(s|ed|ing|ment|ments)?\b", r"\btherap(y|ies|eutic|ist)\b", r"\bcur(e|es|ed|ing)\b",
    r"\bheal(s|ed|ing)?\b", r"\bfix(es|ed|ing)?\b", r"\beliminat\w*", r"\bstop(s|ping)?\s+(the\s+|your\s+)?ringing\b",
    r"\bsilenc(e|es|ing)\s+(your\s+)?tinnitus\b", r"clinically[\s-]proven", r"\bFDA\b", r"\bdiagnos\w*",
    r"(?<!Apple )\bhearing test\b", r"tinnitus mask\w*",
]
# Terms that must never reach consumer screens.
JARGON = r"\b(dB|dBFS|dB SL|kHz|Hz|Chebyshev|Band-?Stop|FFT|[Oo]ctave|[Mm]asking|[Rr]esidual [Ii]nhibition)\b"
STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
COLOUR = re.compile(r"#[0-9A-Fa-f]{6}\b|\b0x[0-9A-Fa-f]{6}\b|Color\(\s*(red:|\.sRGB|hue:|white:)|"
                    r"\bColor\.(black|white|gray|red|blue|green|yellow|orange|purple)\b|"
                    r"(foregroundStyle|background|fill|stroke|tint)\(\.(black|white|gray|red|blue|green)\b")

# The same wellness rule in every language we ship.
LOCAL_FORBIDDEN = {
    "es": r"tratamiento|terapi|\bcura[rs]?\b|\bsanar\b|eliminar? el (pitido|zumbido|tinnitus)|diagn[oó]stic|prueba de audici|cl[ií]nicamente|enmascarad",
    "fr": r"traitement|th[ée]rapi|gu[ée]ri|\bsoign|[ée]limin|diagnosti|test auditif|cliniquement|masqueur",
    "de": r"behandlung|behandel|therapi|\bheil(en|t|ung)\b|beseitig|diagnos|h[öo]rtest|klinisch (erprobt|belegt|bewiesen)|masker",
    "it": r"trattament|terapi|\bcura(re)?\b|guari|elimina|diagnos|test dell.udito|clinicamente|mascherat",
    "nl": r"behandel|therapie|genez|elimin|diagnos|gehoortest|klinisch bewezen|tinnitusmasker",
    "sv": r"behandl|terapi|\bbota[rs]?\b|elimin|diagnos|h[öo]rseltest|kliniskt bevis",
    "pt": r"tratamento|terapi|\bcura[rs]?\b|elimina|diagn[oó]stic|teste auditivo|exame de audi|clinicamente|mascarad",
    "ja": r"治療|療法|治[すしる]|完治|診断|聴力検査|臨床的に|臨床試験|耳鳴りを(消|止め)",
    "ko": r"치료|요법|완치|낫게|진단|청력 ?검사|임상 ?(적으로|시험|검증|입증)|이명(을|를)? ?(제거|없애|멈)",
}

def localized_problems():
    problems = []
    for key, entry in json.loads((ROOT / "Shared/Localizable.xcstrings").read_text())["strings"].items():
        english = " ".join([key] + [v["stringUnit"]["value"] for l, v in entry["localizations"].items() if l.startswith("en")])
        if any(re.search(p, english, re.IGNORECASE) for p in FORBIDDEN):
            problems.append(f"Localizable.xcstrings: English wording: {key[:60]}")
    for catalog in ("Shared/Localizable.xcstrings", "App/InfoPlist.xcstrings", "App/AppShortcuts.xcstrings"):
        for key, entry in json.loads((ROOT / catalog).read_text())["strings"].items():
            for language, value in entry["localizations"].items():
                pattern = LOCAL_FORBIDDEN.get(language.split("-")[0])
                if pattern and re.search(pattern, json.dumps(value, ensure_ascii=False), re.IGNORECASE):
                    problems.append(f"{catalog}: {language}: wording: {key[:60]}")
    for path in sorted((ROOT / "Store").rglob("*.txt")):
        parts = [p.split("-")[0] for p in path.relative_to(ROOT).parts]
        for language, pattern in LOCAL_FORBIDDEN.items():
            if language in parts and re.search(pattern, path.read_text(), re.IGNORECASE):
                problems.append(f"{path.relative_to(ROOT)}: wording")
    return problems

# Literals that are not shown, or read the same everywhere.
NOT_TRANSLATED = {"Tyst", "iPhone", "MyMusic", ", Pro", "CFBundleShortVersionString", "Tyst-sound-match.pdf",
                  "%.0f dBFS", "nowPlaying", "quietReset", "US", "Tyst: Notch",
                  "support@example.com"}

def literals(source):
    """Every string literal outside comments, with \\(...) kept as one mark."""
    for line in source.splitlines():
        if line.strip().startswith(("//", "import ", "#Preview")):
            continue
        line = re.sub(r'(systemName|systemImage|systemImageName|systemImage|forKey|id|named|kind|forResource|withExtension|region|number):\s*"[^"]*"', "", line)
        i = 0
        while i < len(line):
            if line[i] != '"':
                i += 1
                continue
            text, i = "", i + 1
            while i < len(line) and line[i] != '"':
                if line.startswith("\\(", i):
                    depth, i = 1, i + 2
                    while i < len(line) and depth:
                        depth += {"(": 1, ")": -1}.get(line[i], 0)
                        i += 1
                    text += "\0"
                else:
                    text += line[i]
                    i += 1
            i += 1
            yield text

def untranslated():
    catalog = set(json.loads((ROOT / "Shared/Localizable.xcstrings").read_text())["strings"])
    sources = [p for base in ("App", "Shared", "Widgets") for p in sorted((ROOT / base).rglob("*.swift"))
               if p.name not in ("HelpView.swift", "TystApp.swift")]
    sources += [ROOT / "App/Screens/Settings/HelpView.swift", ROOT / "Packages/TystDesign/Motion.swift",
                ROOT / "Packages/TystAudio/VolumeSlider.swift"]
    problems = []
    for path in sources:
        source = path.read_text().split("#if DEBUG\n/// Launch arguments")[0]
        if path.name == "HelpView.swift":
            source = source.split("struct HelpView")[1]
        for text in literals(source):
            visible = re.sub("\0", "", text)
            # Identifiers, symbol names and formatting are not words on screen.
            if not re.search(r"[^\W\d_]{2}", visible) or re.fullmatch(r"[a-z0-9._\-\0]+", text):
                continue
            if text in NOT_TRANSLATED or re.match(r"(https?|tel|mailto|tyst|com|group)\b[.:]", text) or "\0 Hz" in text:
                continue
            pattern = "".join("%(lld|@)" if part == "\0" else re.escape(part) for part in re.split("(\0)", text))
            if not any(re.fullmatch(pattern, key) for key in catalog):
                problems.append(f"{path.relative_to(ROOT)}: not in the string catalog: {visible[:80]}")
    for title in re.findall(r'(?:scape|music)\("[a-z]+", "([^"]+)"|case \.[a-z]+: "([^"]+)"|title: "([^"]+)"',
                            (ROOT / "Packages/TystCore/SoundCatalog.swift").read_text()):
        name = next(t for t in title if t)
        if name not in catalog:
            problems.append(f"SoundCatalog: not in the string catalog: {name}")
    return problems

def files():
    for base in SHIPPED:
        for path in sorted((ROOT / base).rglob("*")):
            rel = path.relative_to(ROOT).as_posix()
            if path.suffix in TEXT and "/.build/" not in rel and not rel.startswith("Packages/Tests/"):
                yield path, rel

def main():
    problems = []
    for path, rel in files():
        source = path.read_text(errors="ignore")
        for number, line in enumerate(source.splitlines(), 1):
            for pattern in FORBIDDEN:
                if re.search(pattern, line, re.IGNORECASE):
                    problems.append(f"{rel}:{number}: wording: {line.strip()[:100]}")
            if path.suffix == ".swift":
                if not rel.endswith("ThemeTokens.swift") and COLOUR.search(line):
                    problems.append(f"{rel}:{number}: colour outside ThemeTokens: {line.strip()[:100]}")
                consumer = rel.startswith(("App/", "Widgets/", "Shared/")) and "Audiologist" not in path.name
                if consumer and not line.strip().startswith(("//", "import ")):
                    for literal in STRING.findall(line):
                        if re.search(JARGON, literal):
                            problems.append(f"{rel}:{number}: jargon on screen: {literal[:80]}")
    problems += localized_problems() + untranslated()
    for p in problems:
        print(p)
    print(f"lint: {len(problems)} problem(s)")
    return 1 if problems else 0

if __name__ == "__main__":
    sys.exit(main())
