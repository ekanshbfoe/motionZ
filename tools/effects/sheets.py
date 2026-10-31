#!/usr/bin/env python3
"""Contact sheets: each Gold effect as we render it (MZ_SWEEP_PNG output) next to Gold's own
thumbnail from the APK, grouped by category. For eyeballing conversions (ADR-0024).

Usage: tools/effects/sheets.py <png dir> <out dir> [--apk apk/targets/gold-motion-7.0.2.apk]
                              [--only <category,...>] [--per 40]
"""
import argparse
import io
import pathlib
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[2]
GM = ROOT / "engine/effects/gm"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("pngs")
    ap.add_argument("out")
    ap.add_argument("--apk", default=str(ROOT / "apk/targets/gold-motion-7.0.2.apk"))
    ap.add_argument("--only", default="")
    ap.add_argument("--per", type=int, default=40)
    a = ap.parse_args()
    pngs, out = pathlib.Path(a.pngs), pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    only = set(filter(None, a.only.split(",")))
    cats = {}
    for f in sorted(GM.rglob("*.xml")):
        r = ET.parse(f).getroot()
        if r.get("internal") == "true" or r.get("deprecated") == "true":
            continue
        c = r.get("category") or "other"
        if only and c not in only:
            continue
        cats.setdefault(c, []).append((r.get("id"), r.get("name") or r.get("id"), r.get("thumb"),
                                       f.relative_to(GM).parts[0]))
    z = zipfile.ZipFile(a.apk)
    names = set(z.namelist())
    cw, ch = 384, 120
    for c, items in sorted(cats.items()):
        for page in range(0, len(items), a.per):
            chunk = items[page:page + a.per]
            cols = 2
            rows = (len(chunk) + cols - 1) // cols
            sheet = Image.new("RGB", (cols * cw, rows * ch), (24, 24, 28))
            d = ImageDraw.Draw(sheet)
            for i, (eid, name, thumb, folder) in enumerate(chunk):
                x, y = (i % cols) * cw, (i // cols) * ch
                p = pngs / f"{eid}.png"
                if p.exists():
                    sheet.paste(Image.open(p).convert("RGB").resize((192, 108)), (x, y))
                else:
                    d.text((x + 60, y + 50), "no render", fill=(255, 80, 80))
                ref = None
                for cand in (f"assets/{folder}/{thumb}", f"assets/effects/{thumb}"):
                    if thumb and cand in names:
                        ref = cand
                        break
                if ref:
                    try:
                        im = Image.open(io.BytesIO(z.read(ref)))
                        im.seek(0)
                        im = im.convert("RGB")
                        im.thumbnail((180, 108))
                        sheet.paste(im, (x + 196, y))
                    except Exception:
                        pass
                d.text((x + 2, y + 108), name[:44], fill=(230, 230, 230))
            sheet.save(out / f"{re.sub(r'[^A-Za-z0-9]+', '_', c)}-{page // a.per + 1}.png")
    print(f"{sum(len(v) for v in cats.values())} effects in {len(cats)} categories -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
