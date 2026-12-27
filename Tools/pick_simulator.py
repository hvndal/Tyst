#!/usr/bin/env python3
"""Prints the id of the newest available iPhone simulator."""
import json, re, subprocess

data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
def version(runtime): return tuple(int(n) for n in re.findall(r"\d+", runtime.split("SimRuntime.")[-1]))
runtimes = sorted((r for r in data["devices"] if ".iOS-" in r), key=version, reverse=True)
for runtime in runtimes:
    phones = [d for d in data["devices"][runtime] if d["name"].startswith("iPhone")]
    if phones:
        phones.sort(key=lambda d: ("Pro Max" in d["name"], "Pro" not in d["name"], d["name"]))
        print(phones[0]["udid"])
        break
