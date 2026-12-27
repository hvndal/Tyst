#!/usr/bin/env python3
"""Writes App/Resources/SoundBank/tyst.sf2: five instruments synthesised from
scratch (no third-party samples), so the bank is ours to ship.
Presets: 0 piano, 1 warm pad, 2 soft bells, 3 music box, 4 quiet harp."""
import struct, pathlib
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
RATE = 32000
rng = np.random.default_rng(7)

def hz(midi): return 440.0 * 2 ** ((midi - 69) / 12)

def fade(x, attack=0.004, release=0.05):
    a, r = int(attack * RATE), int(release * RATE)
    x[:a] *= np.linspace(0, 1, a); x[-r:] *= np.linspace(1, 0, r)
    return x

def piano(m):
    t = np.arange(int(3.2 * RATE)) / RATE; f = hz(m); x = np.zeros_like(t)
    for n in range(1, 12):
        fn = f * n * (1 + 0.0004 * n * n) ** 0.5
        if fn > RATE * 0.45: break
        x += (1 / n ** 1.7) * np.sin(2 * np.pi * fn * t + rng.random() * 6.28) * np.exp(-t * (0.7 + 0.45 * n) * (1 + (m - 48) / 60))
    x += 0.02 * rng.standard_normal(len(t)) * np.exp(-t * 90)
    return fade(x, 0.006)

def pad(m):
    # A whole number of cycles so the loop is seamless.
    f = hz(m); cycles = round(f * 2.0); length = int(round(cycles * RATE / f)); f = cycles * RATE / length
    t = np.arange(length) / RATE; x = np.zeros_like(t)
    for n, amp in enumerate([1, 0.35, 0.18, 0.08, 0.04], start=1):
        for offset in (-1, 0, 1):
            k = round(cycles * n) + offset
            x += amp / 3 * np.sin(2 * np.pi * k * RATE / length * t + rng.random() * 6.28)
    return x

def bell(m):
    t = np.arange(int(4.0 * RATE)) / RATE; f = hz(m)
    index = 2.2 * np.exp(-t * 2.5)
    x = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * f * 1.41 * t)) * np.exp(-t * 1.1)
    return fade(x, 0.005, 0.2)

def box(m):
    t = np.arange(int(2.4 * RATE)) / RATE; f = hz(m); x = np.zeros_like(t)
    for ratio, amp, decay in ((1, 1.0, 2.2), (2.01, 0.25, 4), (5.4, 0.12, 9)):
        if f * ratio < RATE * 0.45: x += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t * decay)
    return fade(x, 0.003, 0.1)

def harp(m):
    n = int(3.0 * RATE); period = max(int(round(RATE / hz(m))), 2)
    buf = rng.uniform(-1, 1, period)
    for _ in range(2): buf = 0.5 * (buf + np.roll(buf, 1))
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = 0.996 * 0.5 * (buf[i % period] + buf[(i + 1) % period])
    return fade(out, 0.004, 0.2)

INSTRUMENTS = [("Soft Piano", piano, False, 1.6), ("Warm Pad", pad, True, 3.0), ("Soft Bells", bell, False, 3.0),
               ("Music Box", box, False, 1.6), ("Quiet Harp", harp, False, 1.8)]
ROOTS = list(range(28, 101, 6))

def chunk(tag, data):
    if len(data) % 2: data += b"\0"
    return tag + struct.pack("<I", len(data)) + data

def name(s): return s.encode("ascii")[:19].ljust(20, b"\0")

def timecents(seconds): return int(round(1200 * np.log2(max(seconds, 0.001))))

def main():
    smpl = bytearray(); shdr = []; zones = []
    for label, make, looped, release in INSTRUMENTS:
        instrument = []
        for i, root in enumerate(ROOTS):
            x = make(root)
            x = x / (np.max(np.abs(x)) + 1e-9) * (0.45 if looped else 0.7)
            pcm = (x * 32767).astype("<i2")
            start = len(smpl) // 2
            if looped:
                # loop the whole note, with guard samples either side
                data = np.concatenate([pcm[-8:], pcm, pcm[:8]])
                smpl += data.tobytes(); begin = start + 8; end = start + len(data); loop = (begin, begin + len(pcm))
            else:
                smpl += pcm.tobytes(); begin = start; end = start + len(pcm); loop = (begin + 8, end - 8)
            smpl += b"\0\0" * 46
            low = 0 if i == 0 else root - 2
            high = 127 if i == len(ROOTS) - 1 else root + 3
            instrument.append((low, high, len(shdr), looped, release))
            shdr.append((f"{label[:12]} {root}", begin, end, loop[0], loop[1], root))
        zones.append((label, instrument))

    info = b"INFO" + chunk(b"ifil", struct.pack("<HH", 2, 1)) + chunk(b"isng", b"EMU8000\0") + chunk(b"INAM", b"Tyst Instruments\0")
    sdta = b"sdta" + chunk(b"smpl", bytes(smpl))

    phdr = b""; pbag = b""; pgen = b""; inst = b""; ibag = b""; igen = b""
    igen_count = 0; ibag_count = 0
    for p, (label, instrument) in enumerate(zones):
        phdr += name(label) + struct.pack("<HHHIII", p, 0, p, 0, 0, 0)
        pbag += struct.pack("<HH", p, 0)
        pgen += struct.pack("<HH", 41, p)              # instrument
        inst += name(label) + struct.pack("<H", ibag_count)
        for low, high, sample, looped, release in instrument:
            ibag += struct.pack("<HH", igen_count, 0); ibag_count += 1
            gens = [(43, struct.pack("<BB", low, high))]
            if looped: gens.append((34, struct.pack("<h", timecents(1.4))))   # attack
            gens.append((38, struct.pack("<h", timecents(release))))         # release
            gens.append((54, struct.pack("<H", 1 if looped else 0)))          # loop mode
            gens.append((53, struct.pack("<H", sample)))                      # sample, last
            for op, amount in gens:
                igen += struct.pack("<H", op) + amount; igen_count += 1
    phdr += name("EOP") + struct.pack("<HHHIII", 0, 0, len(zones), 0, 0, 0)
    pbag += struct.pack("<HH", len(zones), 0)
    pgen += struct.pack("<HH", 0, 0)
    inst += name("EOI") + struct.pack("<H", ibag_count)
    ibag += struct.pack("<HH", igen_count, 0)
    igen += struct.pack("<HH", 0, 0)

    headers = b""
    for label, begin, end, ls, le, root in shdr:
        headers += name(label) + struct.pack("<IIIIIBbHH", begin, end, ls, le, RATE, root, 0, 0, 1)
    headers += name("EOS") + struct.pack("<IIIIIBbHH", 0, 0, 0, 0, 0, 0, 0, 0, 0)

    pdta = (b"pdta" + chunk(b"phdr", phdr) + chunk(b"pbag", pbag) + chunk(b"pmod", b"\0" * 10) + chunk(b"pgen", pgen)
            + chunk(b"inst", inst) + chunk(b"ibag", ibag) + chunk(b"imod", b"\0" * 10) + chunk(b"igen", igen) + chunk(b"shdr", headers))
    body = b"sfbk" + chunk(b"LIST", info) + chunk(b"LIST", sdta) + chunk(b"LIST", pdta)
    out = ROOT / "App/Resources/SoundBank/tyst.sf2"
    out.write_bytes(chunk(b"RIFF", body))
    print(out, out.stat().st_size // 1024, "KB")

if __name__ == "__main__":
    main()
