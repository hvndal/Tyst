#!/usr/bin/env python3
"""Draws an original illustration for every sound, plus the app icon.
Colours mirror ThemeTokens. Run from the repository root."""
import math, random, re, pathlib
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
FAMILY = {
    "rain": ((62, 92, 134), (27, 42, 72)), "water": ((47, 124, 132), (19, 51, 63)),
    "air": ((110, 127, 168), (42, 51, 85)), "wild": ((79, 122, 85), (28, 51, 41)),
    "cozy": ((168, 99, 63), (61, 35, 32)), "travel": ((107, 91, 149), (37, 32, 71)),
    "noise": ((138, 122, 134), (46, 40, 54)), "music": ((154, 108, 140), (51, 34, 60)),
    "yours": ((90, 100, 128), (34, 40, 56)),
}
S = 480
CREAM = (244, 241, 234)

def sky(top, bottom):
    img = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(img)
    for y in range(S):
        t = y / (S - 1)
        d.line([(0, y), (S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return img

def glow(img, x, y, r, colour, alpha):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse([x - r, y - r, x + r, y + r], fill=colour + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(r * 0.6))
    img.paste(layer, (0, 0), layer)

def shape(img, pts, colour, alpha=255, blur=0):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).polygon(pts, fill=colour + (alpha,))
    if blur:
        layer = layer.filter(ImageFilter.GaussianBlur(blur))
    img.paste(layer, (0, 0), layer)

def ridge(img, base, amp, colour, rng, rough=3, alpha=255):
    phases = [rng.random() * 6.28 for _ in range(rough)]
    pts = [(0, S)]
    for x in range(0, S + 8, 8):
        y = base - sum(amp / (i + 1) * math.sin(x / S * 6.28 * (i + 1) * 1.3 + p) for i, p in enumerate(phases))
        pts.append((x, y))
    pts.append((S, S))
    shape(img, pts, colour, alpha)

def mix(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))

def lines(img, rng, count, length, slant, colour, alpha, width=3):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x, y = rng.randrange(-40, S + 40), rng.randrange(-40, S)
        d.line([(x, y), (x + slant, y + length)], fill=colour + (rng.randrange(alpha // 3, alpha),), width=width)
    img.paste(layer, (0, 0), layer)

def dots(img, rng, count, r0, r1, colour, alpha, ymax=S):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x, y, r = rng.randrange(S), rng.randrange(max(ymax, 1)), rng.uniform(r0, r1)
        d.ellipse([x - r, y - r, x + r, y + r], fill=colour + (rng.randrange(alpha // 3, alpha),))
    img.paste(layer, (0, 0), layer)

def pines(img, rng, base, colour, count, h):
    for _ in range(count):
        x = rng.randrange(-20, S + 20); height = h * rng.uniform(0.6, 1.1); w = height * 0.34
        for k in range(3):
            top = base - height + k * height * 0.24
            shape(img, [(x, top), (x - w * (0.6 + k * 0.2), top + height * 0.46), (x + w * (0.6 + k * 0.2), top + height * 0.46)], colour)

def waves(img, rng, top, rows, colour, deep):
    for i in range(rows):
        ridge(img, top + i * (S - top) / rows, 12, mix(colour, deep, i / rows), rng, 2)

def flame(img, x, base, h):
    for k, c in enumerate([(230, 120, 60), (245, 170, 80), (255, 225, 150)]):
        s = 1 - k * 0.28
        pts = []
        for i in range(0, 41):
            a = i / 40 * 2 * math.pi
            px = math.sin(a) * h * 0.34 * s * (1 - max(0, -math.cos(a)) * 0.75)
            py = math.cos(a) * h * 0.5 * s
            if math.cos(a) < 0: py *= 1.35
            pts.append((x + px, base - h * 0.5 * s + py))
        shape(img, pts, c, 240, 2)

def draw(sound, family):
    rng = random.Random(sound)
    top, bottom = FAMILY[family]
    img = sky(top, bottom)
    dark = mix(bottom, (0, 0, 0), 0.45)
    glow(img, rng.randrange(100, 380), rng.randrange(70, 160), 90, CREAM, 70)
    if family == "rain":
        ridge(img, 360, 40, mix(bottom, top, 0.25), rng); ridge(img, 420, 30, dark, rng)
        n = {"softrain": 80, "downpour": 420}.get(sound, 200)
        lines(img, rng, n, 34, -10, CREAM, 150)
        if sound == "tent":
            shape(img, [(90, 420), (240, 210), (390, 420)], (214, 142, 90)); shape(img, [(240, 210), (200, 420), (280, 420)], dark)
        if sound == "window":
            d = ImageDraw.Draw(img); d.rectangle([60, 60, 420, 420], outline=dark, width=18)
            d.line([(240, 60), (240, 420)], fill=dark, width=12); d.line([(60, 240), (420, 240)], fill=dark, width=12)
            dots(img, rng, 120, 3, 7, CREAM, 170)
        if sound == "thunder":
            shape(img, [(300, 40), (230, 200), (285, 200), (240, 330), (370, 160), (305, 160), (350, 40)], (255, 232, 170))
    elif family == "water":
        ridge(img, 250, 46, mix(bottom, top, 0.35), rng)
        if sound == "cave":
            shape(img, [(0, 0), (480, 0), (480, 480), (380, 480), (400, 250), (240, 90), (90, 250), (100, 480), (0, 480)], dark)
            dots(img, rng, 14, 5, 9, (180, 230, 235), 220)
        elif sound == "underwater":
            for _ in range(7):
                x = rng.randrange(S); shape(img, [(x, 0), (x + 50, 0), (x - 60, S), (x - 160, S)], CREAM, 24, 12)
            dots(img, rng, 70, 3, 12, CREAM, 110)
        else:
            waves(img, rng, 280, 5, (108, 184, 190), dark)
        if sound == "waterfall":
            shape(img, [(200, 110), (290, 110), (320, 380), (170, 380)], CREAM, 200, 4)
            dots(img, rng, 180, 3, 9, CREAM, 150)
        if sound in ("stream", "river"):
            pines(img, rng, 290, dark, 7, 150)
        if sound == "shore":
            ridge(img, 420, 24, (205, 178, 134), rng, 1)
    elif family == "air":
        ridge(img, 300, 80, mix(bottom, top, 0.4), rng); ridge(img, 380, 60, dark, rng)
        d = ImageDraw.Draw(img)
        for i in range(6):
            y = 80 + i * 46; x = rng.randrange(20, 160)
            d.arc([x, y, x + 260, y + 60], 200, 340, fill=CREAM, width=5)
        if sound == "blizzard": dots(img, rng, 420, 2, 6, CREAM, 230)
        if sound == "leaves": dots(img, rng, 90, 4, 11, (222, 180, 90), 240)
    elif family == "wild":
        ridge(img, 300, 50, mix(bottom, top, 0.35), rng)
        pines(img, rng, 380, mix(bottom, top, 0.15), 11, 180); pines(img, rng, 500, dark, 9, 230)
        if sound == "crickets": dots(img, rng, 90, 1, 3, CREAM, 255, 220); glow(img, 360, 100, 34, CREAM, 255)
        if sound == "frogs":
            waves(img, rng, 360, 3, (86, 140, 110), dark)
            for x in (170, 300):
                shape(img, [(x - 46, 400), (x - 28, 360), (x + 28, 360), (x + 46, 400)], (150, 196, 110))
        if sound == "birds":
            d = ImageDraw.Draw(img)
            for _ in range(5):
                x, y = rng.randrange(60, 380), rng.randrange(60, 200)
                d.arc([x, y, x + 30, y + 24], 200, 340, fill=CREAM, width=4)
                d.arc([x + 28, y, x + 58, y + 24], 200, 340, fill=CREAM, width=4)
        if sound == "rainforest": lines(img, rng, 90, 30, -6, CREAM, 110)
    elif family == "cozy":
        ridge(img, 430, 16, dark, rng, 1)
        if sound in ("campfire", "fireplace"):
            glow(img, 240, 340, 150, (255, 170, 80), 150)
            if sound == "fireplace":
                ImageDraw.Draw(img).rectangle([100, 190, 380, 430], outline=dark, width=30)
            else:
                pines(img, rng, 420, dark, 5, 160)
            flame(img, 240, 405, 170 if sound == "campfire" else 130)
            dots(img, rng, 40, 1, 4, (255, 206, 130), 255, 300)
        elif sound == "purr":
            glow(img, 240, 320, 130, (255, 200, 140), 120)
            d = ImageDraw.Draw(img); d.ellipse([120, 260, 360, 440], fill=dark); d.ellipse([130, 200, 260, 320], fill=dark)
            shape(img, [(140, 235), (150, 160), (195, 208)], dark); shape(img, [(250, 235), (238, 160), (196, 208)], dark)
        elif sound in ("chimes", "bowls"):
            d = ImageDraw.Draw(img)
            if sound == "chimes":
                d.line([(130, 120), (350, 120)], fill=CREAM, width=8)
                for i, x in enumerate(range(150, 350, 44)):
                    d.line([(x, 120), (x, 260 + (i % 3) * 40)], fill=(240, 214, 160), width=14)
            else:
                for r in (60, 100, 140): d.arc([240 - r, 250 - r, 240 + r, 250 + r], 200, 340, fill=CREAM, width=4)
                d.pieslice([140, 200, 340, 400], 0, 180, fill=(214, 160, 90))
        elif sound == "aircon":
            d = ImageDraw.Draw(img); d.rounded_rectangle([70, 150, 410, 270], 30, fill=CREAM)
            for y in (215, 238): d.line([(100, y), (380, y)], fill=dark, width=8)
            for x in (140, 240, 340):
                d.arc([x - 30, 290, x + 30, 360], 90, 270, fill=(180, 220, 235), width=8)
                d.arc([x - 30, 355, x + 30, 425], 270, 90, fill=(180, 220, 235), width=8)
        elif sound == "dryer":
            d = ImageDraw.Draw(img); d.rounded_rectangle([110, 110, 370, 420], 26, fill=CREAM)
            d.ellipse([155, 180, 325, 350], fill=dark); d.ellipse([185, 210, 295, 320], fill=(214, 142, 90))
            for x in (145, 180): d.ellipse([x, 130, x + 22, 152], fill=dark)
        else:
            d = ImageDraw.Draw(img); d.ellipse([130, 140, 350, 360], outline=CREAM, width=12)
            for k in range(3):
                a = k * 2.094 + 0.5
                shape(img, [(240, 250), (240 + 100 * math.cos(a), 250 + 100 * math.sin(a)),
                            (240 + 90 * math.cos(a + 0.9), 250 + 90 * math.sin(a + 0.9))], CREAM, 190)
            d.line([(240, 360), (240, 430)], fill=CREAM, width=12)
    elif family == "travel":
        dots(img, rng, 110, 1, 3, CREAM, 255, 300)
        if sound == "space":
            glow(img, 300, 220, 110, (190, 150, 255), 160)
            d = ImageDraw.Draw(img); d.ellipse([230, 150, 370, 290], fill=(150, 126, 200))
            d.arc([180, 190, 420, 250], 0, 360, fill=CREAM, width=6)
        else:
            ridge(img, 390, 30, dark, rng)
            if sound == "plane":
                shape(img, [(90, 250), (330, 225), (400, 232), (330, 250)], CREAM)
                shape(img, [(230, 235), (150, 170), (185, 170), (290, 232)], CREAM)
                shape(img, [(120, 248), (88, 205), (112, 205), (160, 244)], CREAM)
            elif sound == "train":
                d = ImageDraw.Draw(img)
                for i in range(3):
                    x = 60 + i * 130; d.rounded_rectangle([x, 300, x + 118, 370], 14, fill=(72, 60, 112))
                    for w in range(3): d.rectangle([x + 14 + w * 34, 316, x + 36 + w * 34, 340], fill=(255, 220, 150))
            else:
                shape(img, [(200, 480), (232, 300), (248, 300), (280, 480)], (60, 52, 90))
                d = ImageDraw.Draw(img)
                for y in range(320, 480, 40): d.line([(240, y), (240, y + 18)], fill=CREAM, width=5)
    elif family == "noise":
        tone = {"pink": (214, 150, 170), "brown": (150, 112, 90), "white": (226, 226, 232),
                "green": (130, 170, 130), "deep": (80, 80, 120)}.get(sound, CREAM)
        glow(img, 240, 240, 170, tone, 150)
        for i in range(9):
            ridge(img, 200 + i * 34, 10 + 2 * i, mix(tone, bottom, i / 9), rng, 3, 120)
        dots(img, rng, 700 if sound in ("pink", "white") else 260, 1, 2.5, CREAM, 120)
    else:  # music, yours
        d = ImageDraw.Draw(img)
        for i in range(7):
            ridge(img, 250 + i * 30, 26 - i * 2, mix(top, dark, i / 7), rng, 2, 200)
        if sound == "piano":
            d.rectangle([80, 300, 400, 420], fill=CREAM)
            for x in range(80, 400, 40): d.line([(x, 300), (x, 420)], fill=dark, width=3)
            for x in (108, 148, 228, 268, 308): d.rectangle([x, 300, x + 24, 372], fill=dark)
        elif sound == "harp":
            d.arc([120, 90, 420, 420], 180, 290, fill=(240, 214, 160), width=22)
            d.line([(130, 250), (140, 410)], fill=(240, 214, 160), width=22); d.line([(140, 410), (330, 120)], fill=(240, 214, 160), width=22)
            for i in range(7):
                x = 160 + i * 24; d.line([(x, 160 - i * 3), (x, 370 - i * 38)], fill=CREAM, width=3)
        elif sound == "bellmusic":
            d.pieslice([140, 130, 340, 370], 180, 360, fill=(240, 214, 160)); d.rectangle([140, 250, 340, 340], fill=(240, 214, 160))
            d.rounded_rectangle([110, 330, 370, 362], 16, fill=(240, 214, 160)); d.ellipse([214, 362, 266, 414], fill=CREAM)
        elif sound == "musicbox":
            d.rectangle([110, 270, 370, 400], fill=(168, 110, 72)); d.polygon([(110, 270), (150, 160), (410, 160), (370, 270)], fill=(196, 138, 92))
            d.ellipse([205, 180, 275, 240], fill=CREAM); d.line([(370, 330), (420, 330), (420, 290)], fill=CREAM, width=10)
            for x in range(135, 355, 22): d.line([(x, 300), (x, 372)], fill=CREAM, width=4)
        elif sound == "pads":
            for i, c in enumerate([(240, 214, 160), (224, 170, 196), (170, 190, 230)]):
                pts = [(x, 170 + i * 60 + 34 * math.sin(x / 60 + i * 2)) for x in range(40, 441, 6)]
                d.line(pts, fill=c, width=22, joint="curve")
        else:
            for x, y in ((170, 210), (290, 170)):
                d.ellipse([x - 34, y + 60, x + 6, y + 90], fill=CREAM); d.line([(x + 4, y + 74), (x + 4, y - 30)], fill=CREAM, width=9)
            d.line([(174, 180), (294, 140)], fill=CREAM, width=16)
    return img.filter(ImageFilter.SMOOTH)

def main():
    catalog = (ROOT / "Packages/TystCore/SoundCatalog.swift").read_text()
    sounds = re.findall(r'scape\("(\w+)", "[^"]+", \.(\w+)', catalog)
    sounds += [(i, "music") for i in re.findall(r'music\("(\w+)", ', catalog)]
    sounds.append(("mymusic", "yours"))
    for sound, family in sounds:
        draw(sound, family).save(ROOT / f"App/Resources/Art/art-{sound}.jpg", quality=86)
    # App icon: the sound line with its cut.
    size = 1024
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        d.line([(0, y), (size, y)], fill=mix((27, 36, 64), (11, 16, 32), y / size))
    glow(img, 640, 430, 230, (147, 214, 197), 60)
    pts = []
    for i in range(0, 801):
        x = i / 800
        base = 500 - 90 * math.sin(x * 9.4) * 0.8 - 40 * math.sin(x * 21)
        notch = math.exp(-((x - 0.66) / 0.055) ** 2)
        pts.append((112 + x * 800, base + notch * 250))
    d = ImageDraw.Draw(img)
    for x, y in pts:
        d.ellipse([x - 24, y - 24, x + 24, y + 24], fill=(147, 214, 197))
    img.save(ROOT / "App/Resources/Assets.xcassets/AppIcon.appiconset/icon.png")
    print(len(sounds), "illustrations and the icon written")

if __name__ == "__main__":
    main()
