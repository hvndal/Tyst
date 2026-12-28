#!/usr/bin/env python3
"""capture.py <device> <out.png>: screenshots the simulator once the screen has
finished drawing. A fixed wait caught slow runners mid-launch."""
import subprocess, sys, time

def ink(image):
    """How much of the middle of the screen stands out from its background."""
    w, h = image.size
    middle = image.convert("L").crop((0, int(h * 0.15), w, int(h * 0.85))).resize((150, 300))
    pixels = list(middle.getdata())
    common = max(set(pixels), key=pixels.count)
    return sum(abs(p - common) > 40 for p in pixels) / len(pixels)

BLANK = 0.012  # blank captures score under 0.003, the dimmest screen 0.024

def main():
    from PIL import Image
    device, out = sys.argv[1], sys.argv[2]
    previous = current = 0.0
    time.sleep(3)
    for _ in range(20):
        subprocess.run(["xcrun", "simctl", "io", device, "screenshot", out], check=True,
                       capture_output=True, stdin=subprocess.DEVNULL)
        current = ink(Image.open(out))
        # Drawn, and no longer filling in.
        if current > BLANK and current <= previous * 1.05:
            return
        previous = current
        time.sleep(2)
    if current <= BLANK:
        print(f"::error title=blank screen::{out} never drew (ink {current:.4f})")

if __name__ == "__main__":
    main()
