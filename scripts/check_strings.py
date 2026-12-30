#!/usr/bin/env python3
"""Fails when a string used in the app has no Arabic translation."""
import json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
catalog = json.loads((root / "ScanCV/Localization/Localizable.xcstrings").read_text())["strings"]
# Finds tr("…"), label: "…", label("…") and the title cases of enums.
pattern = re.compile(r'(?:\btr\(|\blabel(?:: |\()|^        case \.\w+: (?="[A-Z]))"((?:[^"\\]|\\.)+)"', re.M)
used = set()
for path in (root / "ScanCV").rglob("*.swift"):
    used |= {m.replace('\\"', '"').replace("\\n", "\n") for m in pattern.findall(path.read_text())}
missing = sorted(k for k in used if not catalog.get(k, {}).get("localizations", {}).get("ar"))
for key in missing:
    print(f"::error::Missing Arabic translation: {key!r}")
print(f"{len(used)} strings used, {len(missing)} missing")
sys.exit(1 if missing else 0)
