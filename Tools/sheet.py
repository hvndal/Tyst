#!/usr/bin/env python3
"""Packs the screenshots into one small image, then prints it as a series of
annotations (GitHub keeps 4 KB per annotation and ten per step).
  sheet.py build [png ...] -> shots/sheet.b64 (ten pictures; default: ORDER)
  sheet.py emit <part>     -> chunks part*10 ... part*10+9"""
import base64, io, pathlib, sys

CHUNK, PER_STEP, PARTS = 4000, 10, 4
ORDER = "welcome home tools settings cutout reset night paywall cards review".split()
out = pathlib.Path("shots/sheet.b64")

if sys.argv[1] == "build":
    from PIL import Image
    shots = [Image.open(p).convert("RGB") for p in sys.argv[2:] or [f"shots/{n}.png" for n in ORDER]]
    width = 300
    while True:
        height = round(shots[0].height * width / shots[0].width)
        sheet = Image.new("RGB", (width * 5 + 32, height * 2 + 8), (128, 128, 128))
        for i, shot in enumerate(shots):
            fitted = shot.copy()
            fitted.thumbnail((width, height), Image.LANCZOS)
            sheet.paste(fitted, ((i % 5) * (width + 8), (i // 5) * (height + 8)))
        for quality in (60, 50, 42):
            data = io.BytesIO()
            sheet.save(data, "JPEG", quality=quality, optimize=True)
            text = base64.b64encode(data.getvalue()).decode()
            if len(text) <= CHUNK * PER_STEP * PARTS:
                out.write_text(text)
                print(width, quality, len(text))
                sys.exit(0)
        width -= 20
else:
    part = int(sys.argv[2])
    text = out.read_text()
    for i in range(part * PER_STEP, (part + 1) * PER_STEP):
        piece = text[i * CHUNK:(i + 1) * CHUNK]
        if piece:
            print(f"::notice title=sheet {i:03d}::{piece}")
