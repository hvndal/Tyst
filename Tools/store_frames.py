#!/usr/bin/env python3
"""Puts each language's caption over its screenshot, at App Store size.
  store_frames.py --list [locale...]  what store_shots.sh has to capture
  store_frames.py [locale...]         shots/store-raw -> shots/store/<locale>/<page>/N.png"""
import pathlib, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from store_copy import LOCALES, PAGES, SCREENS  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
SIZE = (1320, 2868)  # 6.9" iPhone
BACKGROUND, TEXT = (11, 16, 32), (244, 241, 234)  # Theme.Colors background, textPrimary
FONTS = {
    "latin": [str(ROOT / "App/Resources/Fonts/SourceSerif4-SemiBold.ttf")],
    "ja": ["/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"],
    "ko": ["/System/Library/Fonts/AppleSDGothicNeo.ttc"],
}

def font_for(language, size):
    from PIL import ImageFont
    for path in FONTS.get(language, FONTS["latin"]):
        if pathlib.Path(path).exists():
            # AppleSDGothicNeo's index 6 is Bold.
            return ImageFont.truetype(path, size, index=6 if language == "ko" else 0)
    raise SystemExit(f"no caption font for {language}: {FONTS.get(language, FONTS['latin'])}")

def wrap(draw, text, font, width, by_character):
    units = list(text) if by_character else text.split(" ")
    joiner = "" if by_character else " "
    lines = [""]
    for unit in units:
        candidate = (lines[-1] + joiner + unit) if lines[-1] else unit
        if draw.textlength(candidate, font=font) <= width or not lines[-1]:
            lines[-1] = candidate
        else:
            lines.append(unit)
    return lines

def balance(draw, text, font, width):
    """Japanese has no spaces: break after a particle, as evenly as possible."""
    if draw.textlength(text, font=font) <= width:
        return [text]
    fits = [i for i in range(1, len(text))
            if draw.textlength(text[:i], font=font) <= width and draw.textlength(text[i:], font=font) <= width]
    if not fits:
        return wrap(draw, text, font, width, True)
    fits = [i for i in fits if text[i] not in "、。"] or fits
    natural = [i for i in fits if text[i - 1] in "、。のにをはたてで"]
    cut = min(natural or fits, key=lambda i: abs(len(text) - 2 * i))
    return [text[:cut], text[cut:]]

def frame(shot, caption, language):
    from PIL import Image, ImageDraw
    canvas = Image.new("RGB", SIZE, BACKGROUND)
    draw = ImageDraw.Draw(canvas)
    size = 104
    while True:
        font = font_for(language, size)
        if language == "ja":
            lines = balance(draw, caption, font, SIZE[0] - 160)
        else:
            lines = wrap(draw, caption, font, SIZE[0] - 160, False)
        if len(lines) <= 2 or size <= 64:
            break
        size -= 8
    y = 190
    for line in lines:
        draw.text(((SIZE[0] - draw.textlength(line, font=font)) / 2, y), line, font=font, fill=TEXT)
        y += int(size * 1.3)
    top = 560
    scale = min((SIZE[1] - top - 80) / shot.height, (SIZE[0] - 140) / shot.width)
    phone = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    mask = Image.new("L", phone.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *phone.size), radius=90, fill=255)
    canvas.paste(phone, ((SIZE[0] - phone.width) // 2, top), mask)
    return canvas

def main():
    wanted = [a for a in sys.argv[1:] if a != "--list"] or list(LOCALES)
    chosen = {locale: LOCALES[locale] for locale in wanted}
    if "--list" in sys.argv:
        for locale, (_, language, region) in chosen.items():
            print(locale, language, region, " ".join(SCREENS))
        return
    from PIL import Image
    made = 0
    for locale, (copy, language, _) in chosen.items():
        for page, (slots, _) in PAGES.items():
            folder = ROOT / "shots/store" / locale / page
            folder.mkdir(parents=True, exist_ok=True)
            for number, (screen, caption) in enumerate(slots, 1):
                shot = Image.open(ROOT / "shots/store-raw" / locale / f"{screen}.png").convert("RGB")
                frame(shot, copy["captions"][caption], language.split("-")[0]).save(folder / f"{number}.png")
                made += 1
    print(f"{made} store screenshots")

if __name__ == "__main__":
    main()
