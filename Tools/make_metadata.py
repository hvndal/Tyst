#!/usr/bin/env python3
"""Writes Store/ from Tools/store_copy.py and checks Apple's limits: name and
subtitle 30 characters, keywords 100 BYTES, promotional text 170, description
4000, in-app purchase name 30 and description 45."""
import pathlib, re, shutil, sys, unicodedata

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from store_copy import LOCALES, PAGES  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
BANNED = r"\b(therapeutic|therapy|cure|relief|treat\w*|heal\w*)\b"


def words(text):
    text = unicodedata.normalize("NFC", text).lower()
    return [w for w in re.split(r"[\s,:&!?.]+", text) if len(w) > 1]


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(value.rstrip() + "\n")


def main():
    bad = []

    def limit(locale, field, value, maximum, size=len):
        if size(value) > maximum:
            bad.append(f"{locale} {field}: {size(value)}/{maximum}")

    for old in ("metadata", "custom-pages", "in-app-purchases"):
        shutil.rmtree(ROOT / "Store" / old, ignore_errors=True)

    for locale, (copy, _, _) in LOCALES.items():
        name, subtitle = copy["name"], copy["subtitle"]
        repeated = set(words(name)) & set(words(subtitle))
        if repeated:
            bad.append(f"{locale}: repeated in name and subtitle: {repeated}")
        listed = [k for group in copy["keywords"].values() for k in group.split(",")]
        visible = set(words(name)) | set(words(subtitle))
        for k in listed:
            if listed.count(k) > 1 or k.lower() in visible:
                bad.append(f"{locale} keyword repeated: {k}")
        keywords = ",".join(listed)
        limit(locale, "name", name, 30)
        limit(locale, "subtitle", subtitle, 30)
        limit(locale, "keywords (bytes)", keywords, 100, lambda s: len(s.encode()))
        limit(locale, "description", copy["description"], 4000)
        for page, text in copy["promo"].items():
            limit(locale, f"promo {page}", text, 170)
        for page, (slots, _) in PAGES.items():
            for _, caption in slots:
                if caption not in copy["captions"]:
                    bad.append(f"{locale}: no caption {caption} for {page}")
            if page not in copy["promo"] or (page != "default" and page not in copy["keywords"]):
                bad.append(f"{locale}: no promo or keywords for {page}")
        for product, (title, detail) in copy["iap"].items():
            limit(locale, f"{product} name", title, 30)
            limit(locale, f"{product} description", detail, 45)

        folder = ROOT / "Store/metadata" / locale
        for file, value in (("name", name), ("subtitle", subtitle), ("keywords", keywords),
                            ("promotional_text", copy["promo"]["default"]), ("description", copy["description"])):
            write(folder / f"{file}.txt", value)
            if re.search(BANNED, value, re.I):
                bad.append(f"{locale} {file}: banned wording")

        for page, (slots, link) in PAGES.items():
            if page == "default":
                continue
            folder = ROOT / "Store/custom-pages" / page / locale
            write(folder / "promotional_text.txt", copy["promo"][page])
            write(folder / "keywords.txt", copy["keywords"][page])
            write(folder / "captions.txt", "\n".join(copy["captions"][c] for _, c in slots))
            write(folder / "deep_link.txt", link)

        write(ROOT / "Store/in-app-purchases" / f"{locale}.txt",
              "\n".join(f"com.hvndal.tyst.{product} | {title} | {detail}"
                        for product, (title, detail) in copy["iap"].items()))
        print(f"{locale:6} name {len(name):2}/30  subtitle {len(subtitle):2}/30  "
              f"keywords {len(keywords.encode()):3}/100 bytes  {name}")

    for b in bad:
        print("PROBLEM", b)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
