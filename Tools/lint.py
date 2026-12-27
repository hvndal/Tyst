#!/usr/bin/env python3
"""Compliance checks: wellness wording, plain English on consumer screens, and
all colours coming from ThemeTokens.swift."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHIPPED = ["App", "Shared", "Widgets", "Config", "Packages", "Store/metadata"]
TEXT = {".swift", ".c", ".h", ".plist", ".xcstrings", ".txt", ".storekit", ".xcprivacy", ".entitlements"}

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
    for p in problems:
        print(p)
    print(f"lint: {len(problems)} problem(s)")
    return 1 if problems else 0

if __name__ == "__main__":
    sys.exit(main())
