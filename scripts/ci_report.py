#!/usr/bin/env python3
"""Turns compiler errors and failed tests from an xcodebuild log into GitHub annotations."""
import pathlib, re, sys

log = pathlib.Path(sys.argv[1]).read_text(errors="replace")
seen = []
for path, line, message in re.findall(r"^(/\S[^:\n]*):(\d+):(?:\d+:)? error: (.+)$", log, re.M):
    entry = f"::error file={path.split('/scan_cv/')[-1]},line={line}::{message}"
    if entry not in seen:
        seen.append(entry)
if "** TEST SUCCEEDED **" not in log and not seen:
    seen.append("::error::" + "%0A".join(log.splitlines()[-40:]))
print("\n".join(seen[:40]))
print("\n".join(re.findall(r"^\s*Executed \d+ tests.*$", log, re.M)))
