#!/usr/bin/env python3
"""Prints the newest simulator crash report as one annotation, or says that
none was written (the process left without crashing)."""
import json, pathlib, sys, time

title = sys.argv[1]
reports = pathlib.Path.home() / "Library/Logs/DiagnosticReports"
found = []
for _ in range(10):  # the report is written a few seconds after the crash
    found = sorted((p for p in reports.glob("Tyst*.ips") if time.time() - p.stat().st_mtime < 180),
                   key=lambda p: p.stat().st_mtime)
    if found:
        break
    time.sleep(3)
if not found:
    print(f"::error title={title}::no crash report was written")
    sys.exit(0)
head, body = found[-1].read_text(errors="ignore").split("\n", 1)
report = json.loads(body)
images = report.get("usedImages", [])
thread = report["threads"][report.get("faultingThread", 0)]
lines = [json.dumps(report.get("exception", {})), json.dumps(report.get("termination", {}))[:300],
         json.dumps(report.get("asi", {}))[:600]]
for frame in thread.get("frames", [])[:25]:
    image = images[frame["imageIndex"]].get("name", "?") if images else "?"
    where = f" {pathlib.Path(frame['sourceFile']).name}:{frame.get('sourceLine')}" if "sourceFile" in frame else ""
    lines.append(f"{image} {frame.get('symbol', frame.get('imageOffset'))}{where}")
text = "\n".join(lines)[:3800]
print(f"::error title={title}::" + text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A"))
