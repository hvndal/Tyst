#!/usr/bin/env python3
"""Builds the string catalogs from Tools/strings/. Edit the tables there, not
the generated .xcstrings files."""
import json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TABLES = ROOT / "Tools/strings"
COLUMNS = ["es", "fr", "de", "it", "nl", "sv", "pt-BR", "ja", "ko"]
LANGUAGES = ["en", "en-GB", "en-CA", "en-AU", "es", "es-419", "fr", "fr-CA",
             "de", "it", "nl", "sv", "pt-BR", "pt-PT", "ja", "ko"]

def load(name):
    scope = {}
    exec((TABLES / name).read_text(), scope)
    return scope

def rows():
    table = {}
    for name in ("onboarding.py", "studio.py", "more.py", "sounds.py"):
        for row in load(name)["ROWS"]:
            assert len(row) == 1 + len(COLUMNS), f"{name}: {row[0]!r} has {len(row)} columns"
            values = dict(zip(COLUMNS, row[1:]))
            assert table.setdefault(row[0], values) == values, f"{name}: {row[0]!r} is defined twice"
    return table

def translations():
    """{key: {language: value}} for every language we ship."""
    variants = load("variants.py")
    table = rows()
    result = {}
    for key, values in table.items():
        out = {"en": variants["EN_US"].get(key, key), "en-CA": variants["EN_CA"].get(key, key)}
        out["en-GB"] = out["en-AU"] = variants["EN_GB"].get(key, key)
        out.update(values)
        out["es-419"] = variants["ES_419"].get(key, values["es"])
        # Quebec sets no space before ? ! ;
        out["fr-CA"] = variants["FR_CA"].get(key, re.sub(r" ([?!;])", r"\1", values["fr"]))
        out["pt-PT"] = variants["PT_PT"].get(key, values["pt-BR"])
        result[key] = out
    for name in ("EN_US", "EN_GB", "EN_CA", "ES_419", "FR_CA", "PT_PT"):
        unknown = set(variants[name]) - set(table)
        assert not unknown, f"{name} overrides unknown keys: {unknown}"
    return result

def placeholders(text):
    return sorted(re.findall(r"%(?:lld|@)", text))

def write(path, strings):
    catalog = {"sourceLanguage": "en", "strings": strings, "version": "1.0"}
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, sort_keys=True) + "\n")

def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}

def main():
    variants = load("variants.py")
    table = translations()
    bad = [f"{key!r} {language}: placeholders differ: {value!r}"
           for key, values in table.items() for language, value in values.items()
           if placeholders(value) != placeholders(key if key != "rating.close" else "")]
    if bad:
        print("\n".join(bad)); return 1
    write(ROOT / "Shared/Localizable.xcstrings", {
        key: {"extractionState": "manual", "localizations": {l: unit(v[l]) for l in LANGUAGES}}
        for key, v in table.items()})

    def pick(source, language):
        base = {"es-419": "es", "fr-CA": "fr"}.get(language, language)
        return source.get(base, source["en"])

    phrases = variants["SHORTCUTS"]
    write(ROOT / "App/AppShortcuts.xcstrings", {
        phrases["en"][i]: {"extractionState": "manual", "localizations": {
            l: {"stringSet": {"state": "translated", "values": [pick(phrases, l)[i]]}} for l in LANGUAGES}}
        for i in range(2)})
    write(ROOT / "App/InfoPlist.xcstrings", {"NSHealthShareUsageDescription": {
        "extractionState": "manual",
        "localizations": {l: unit(pick(variants["HEALTH"], l)) for l in LANGUAGES}}})
    print(f"{len(table)} strings x {len(LANGUAGES)} languages")
    return 0

if __name__ == "__main__":
    sys.exit(main())
