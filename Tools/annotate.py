#!/usr/bin/env python3
"""Turns a build log into one GitHub annotation, readable through the API."""
import re, sys

def escape(s): return s.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")

level, title, path = sys.argv[1], sys.argv[2], sys.argv[3]
mode = sys.argv[4] if len(sys.argv) > 4 else ""
lines = open(path, errors="ignore").read().splitlines()
if mode == "--warnings":
    picked = sorted({l for l in lines if re.search(r"\.(swift|c|h):\d+:\d+: warning:", l)})
    if not picked: sys.exit(0)
elif mode == "--summary":
    picked = [l for l in lines if re.search(r"Test run with|Executed \d+ test|TEST .*SUCCEEDED|✘", l)]
else:
    picked = []
    for i, l in enumerate(lines):
        if re.search(r"error:|✘|recorded an issue|Undefined symbol|ld: |\*\* .* FAILED|Testing failed|lint:|Crash", l):
            picked += lines[i:i + 3]
    picked = list(dict.fromkeys(picked)) or lines[-80:]
text = "\n".join(l[-400:] for l in picked)[:60000]
print(f"::{level} title={title}::{escape(text)}")
