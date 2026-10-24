#!/usr/bin/env python3
"""Builds app/assets/fonts/google-fonts.json from Google Fonts' public metadata.

Only open-source families (SIL OFL, Apache, UFL) are listed. Each entry is compact:
  {"f": family, "c": category, "w": [static weights], "i": has italic,
   "v": [min, max] weight axis or absent, "p": popularity rank}
Run: python3 tools/fonts/build_catalog.py [metadata.json]   (downloads when no file is given)
"""
import json
import sys
import urllib.request
from pathlib import Path

URL = "https://fonts.google.com/metadata/fonts"
OUT = Path(__file__).resolve().parents[2] / "app/assets/fonts/google-fonts.json"


def load(argv):
    if len(argv) > 1:
        text = Path(argv[1]).read_text(encoding="utf-8")
    else:
        with urllib.request.urlopen(URL, timeout=60) as r:
            text = r.read().decode("utf-8")
    if text.startswith(")]}'"):
        text = text[4:]
    return json.loads(text)


def main(argv):
    data = load(argv)
    out = []
    for fam in data["familyMetadataList"]:
        if not fam.get("isOpenSource", False):
            continue
        variants = fam.get("fonts", {}).keys()
        weights = sorted({int(v.rstrip("i")) for v in variants if v.rstrip("i").isdigit()})
        if not weights:
            continue
        entry = {
            "f": fam["family"],
            "c": fam.get("category", ""),
            "w": weights,
            "i": any(v.endswith("i") for v in variants),
            "p": fam.get("popularity", 9999),
        }
        for axis in fam.get("axes", []):
            if axis.get("tag") == "wght":
                entry["v"] = [int(axis["min"]), int(axis["max"])]
        out.append(entry)
    out.sort(key=lambda e: e["p"])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, separators=(",", ":"), ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(out)} families -> {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main(sys.argv)
