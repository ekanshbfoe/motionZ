#!/usr/bin/env python3
"""Imports Gold Motion effect XMLs into engine/effects/gm/ (ADR-0024).

Reads the effects straight from the APK (never committed), replaces Alight Motion string
references (@am:string/name) with their English text, and writes the translations Alight ships
for our languages to engine/effects/gm/l10n/<lang>.json (English text -> translation).

Usage: tools/effects/gm_convert.py [--apk apk/targets/gold-motion-7.0.2.apk]
                                   [--res analysis/gold-motion-7.0.2/jadx/resources/res]
Deterministic: running it twice gives the same files. Prints a report of what it skipped.
"""
import argparse
import html
import json
import pathlib
import re
import shutil
import sys
import xml.etree.ElementTree as ET
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "engine/effects/gm"
LANGS = {"es": "values-es", "pt": "values-pt", "fr": "values-fr", "de": "values-de",
         "id": "values-in", "hi": "values-hi"}
REF = re.compile(r"@am:string/([A-Za-z0-9_.]+)")

# Fixes for shaders that do not compile as shipped (GLSL errors lenient drivers accept, or bugs
# that break them in Gold too): (file, old, new, why). Applied after string resolution.
PATCHES = [
    ("effects_gm3/gm_velvet_bloom.xml", r"\bmix\b(?!\s*\()", "mixAmount",
     "a uniform named mix hides the mix() built-in"),
    ("effects/Triangle_blur.xml", r"\bmix\b(?!\s*\()", "mixAmount",
     "a uniform named mix hides the mix() built-in"),
    ("effects/s_pixelsort.xml", r"abs\((sortDirection|sortMode) - ", r"abs(float(\1) - ",
     "int minus float"),
    ("effects/fbm_time_displace_fade.xml", r"\(void\)timeB;", "", "C cast is not GLSL"),
    ("effects/gmsnowfall.xml", r"(float flake = [^\n]*\n)",
     r"\1float fall = fract(-t * speed * (0.5 + h2));\n", "fall was never declared"),
    ("effects/gmwatercolor.xml", r"gl_FragColor = vec4\(clamp\(c, 0.0, 1.0\) \* src.a, src.a\);",
     "vec4 src = texture2DCv(inputImg.texture, acScreenNorm);\n"
     "gl_FragColor = vec4(clamp(c, 0.0, 1.0) * src.a, src.a);", "src was never declared"),
]


def strings(res: pathlib.Path, folder: str) -> dict:
    f = res / folder / "strings.xml"
    if not f.exists():
        return {}
    out = {}
    for s in ET.parse(f).getroot().iter("string"):
        text = "".join(s.itertext())
        text = text.replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n").strip()
        if len(text) >= 2 and text[0] == text[-1] == '"':
            text = text[1:-1]
        out[s.get("name")] = text
    return out


LABEL_SPLIT = re.compile(r';(?=(?:[^"]*"[^"]*")*[^"]*$)')
FIELD_SPLIT = re.compile(r',(?=(?:[^"]*"[^"]*")*[^"]*$)')
TIMINGS = {"stretch", "extend", "extend-match", "split", "start", "end"}


def numbers(text: str, kind: str) -> list:
    """A preset value as numbers: colours (#AARRGGBB) become straight RGBA 0..1."""
    text = text.strip()
    if kind == "color":
        v = int(text.lstrip("#"), 16)
        return [round(((v >> sh) & 255) / 255, 6) for sh in (16, 8, 0, 24)]
    if kind == "bool":
        return [1.0 if text == "true" else 0.0]
    return [float(x) for x in text.split(",")]


def easing(text):
    """Alight's serialized easing (`cubicBezier a b c d`, `local …`, `cyclic …`) as ours."""
    if not text:
        return None
    parts = text.split()
    if parts[0] == "local":
        parts = parts[1:]
    name, args = parts[0], [float(x) for x in parts[1:]]
    if name == "linear":
        return None
    if name == "cubicBezier":
        return {"type": "cubicBezier", "x1": args[0], "y1": args[1], "x2": args[2], "y2": args[3]}
    if name == "cyclic":
        # stepLength, sharpness, skew, decay: one cycle per step.
        return {"type": "oscillate", "cycles": round(1 / max(args[0], 0.001), 6),
                "sharpness": args[1], "skew": args[2], "decay": args[3]}
    raise ValueError(f"easing {text}")


def presets(z, en: dict, used: set, report: list) -> list:
    """Gold's preset scenes (assets/effects/presets/*.xml) as effect presets, read the way
    VisualEffectKt.loadVisualEffectPresets does: one visible effect per layer, the layer label
    `Name; t: timing, c: code` and the layer's length as the preset's own duration."""
    out = []
    for n in sorted(x for x in z.namelist() if x.startswith("assets/effects/presets/") and x.endswith(".xml")):
        root = ET.fromstring(z.read(n))
        for el in root:
            if el.tag in ("media", "audio", "scene"):
                continue
            effs = [e for e in el.findall("effect") if e.get("hidden") != "true"]
            if len(effs) != 1:
                continue
            label = el.get("label", "")
            parts = LABEL_SPLIT.split(label, 1)
            name, rest = (parts + [None])[:2]
            if rest is None and ":" in name:
                name, rest = None, name
            fields = {}
            for f in FIELD_SPLIT.split(rest or ""):
                if f.strip():
                    k, _, v = f.partition(":")
                    fields[k.strip()] = v.strip()
            slug = re.sub(r"[^A-Za-z0-9_]", "", name.replace(" ", "_").lower()) if name else None
            pid = fields.get("id") or slug
            if not pid:
                report.append(f"preset without id in {n}: {label}")
                continue
            key = f"effectpreset_{slug}"
            if key in en:
                used.add(key)
                text = en[key]
            else:
                text = name.strip() if name else pid
            timing = fields.get("t", "stretch").strip().lower()
            if timing not in TIMINGS:
                report.append(f"preset {pid}: unknown timing {timing}")
                continue
            params = {}
            for prop in effs[0].findall("property"):
                kind = prop.get("type")
                kfs = prop.findall("kf")
                if kfs:
                    keys = []
                    for kf in kfs:
                        k = {"t": float(kf.get("t")), "v": numbers(kf.get("v"), kind)}
                        e = easing(kf.get("e"))
                        if e:
                            k["e"] = e
                        keys.append(k)
                    params[prop.get("name")] = {"type": kind, "keys": sorted(keys, key=lambda k: k["t"])}
                elif prop.get("value") is not None:
                    params[prop.get("name")] = {"type": kind, "value": numbers(prop.get("value"), kind)}
            out.append({
                "id": pid,
                "effect": effs[0].get("id"),
                "label": text,
                "code": fields.get("c", ""),
                "timing": timing,
                "duration": int(el.get("endTime")) - int(el.get("startTime")),
                "source": n[len("assets/effects/presets/"):],
                "params": params,
            })
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apk", default=str(ROOT / "apk/targets/gold-motion-7.0.2.apk"))
    ap.add_argument("--res", default=str(ROOT / "analysis/gold-motion-7.0.2/jadx/resources/res"))
    args = ap.parse_args()
    res = pathlib.Path(args.res)
    en = strings(res, "values")
    tr = {lang: strings(res, folder) for lang, folder in LANGS.items()}
    # known-issues.txt is kept by hand (the sweep test's expectations); everything else is ours.
    issues = OUT / "known-issues.txt"
    kept = issues.read_bytes() if issues.exists() else None
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    if kept is not None:
        issues.write_bytes(kept)
    seen, report, used, images = {}, [], set(), {}
    with zipfile.ZipFile(args.apk) as z:
        all_names = set(z.namelist())
        names = sorted(n for n in z.namelist()
                       if re.match(r"assets/effects[^/]*/.*\.xml$", n))
        for n in names:
            raw = z.read(n).decode("utf-8", "replace")
            try:
                root = ET.fromstring(raw.encode())
            except ET.ParseError as e:
                report.append(f"unparsable {n}: {e}")
                continue
            if root.tag != "effect":
                continue  # preset scenes are imported separately
            eid = root.get("id")
            if eid in seen:
                report.append(f"duplicate id {eid}: kept {seen[eid]}, skipped {n}")
                continue
            seen[eid] = n

            def sub(m):
                key = m.group(1)
                if key not in en:
                    report.append(f"missing string {key} in {n}")
                    return ""
                used.add(key)
                return html.escape(en[key], quote=True)

            text = REF.sub(sub, raw)
            folder = n.split("/")[1]

            def image(m):
                src = m.group(2)
                for cand in (src, f"assets/{src}", f"assets/{folder}/{src}", f"assets/effects/{src}"):
                    if cand in all_names:
                        name = pathlib.PurePosixPath(cand).name
                        images[name] = cand
                        return f'{m.group(1)}src="textures/{name}"'
                report.append(f"missing image {src} in {n}")
                return m.group(0)

            text = re.sub(r'(<texture\b[^>]*?)src="([^"]+)"', image, text)
            text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
            rel = n[len("assets/"):]
            for f, old, new, _why in PATCHES:
                if f == rel:
                    text, k = re.subn(old, new, text)
                    if not k:
                        report.append(f"patch did not apply: {f}: {old}")
            dst = OUT / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_text(text, encoding="utf-8")
        found = presets(z, en, used, report)
        (OUT / "presets").mkdir()
        (OUT / "presets/presets.json").write_text(
            json.dumps(found, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
        textures = OUT / "textures"
        textures.mkdir()
        for name, path in sorted(images.items()):
            (textures / name).write_bytes(z.read(path))
    l10n = OUT / "l10n"
    l10n.mkdir()
    for lang, table in sorted(tr.items()):
        pairs = {en[k]: table[k] for k in sorted(used) if k in table and table[k] != en[k]}
        (l10n / f"{lang}.json").write_text(
            json.dumps(dict(sorted(pairs.items())), ensure_ascii=False, indent=1) + "\n",
            encoding="utf-8")
    (OUT / "README.md").write_text(
        "# Gold Motion effects\n\n"
        "Generated by `tools/effects/gm_convert.py` from Gold Motion 7.0.2 "
        "(`apk/targets/gold-motion-7.0.2.apk`); do not edit by hand. Each file keeps its "
        "original path, which is the effect's `origin` (ADR-0024). Third-party content: see "
        "ADR-0024 for the licensing note.\n\n"
        f"- Effects: {len(seen)}\n"
        f"- Presets: {len(found)} (`presets/presets.json`)\n"
        f"- Translations: {', '.join(f'{k} ({len(json.loads((l10n / (k + '.json')).read_text()))})' for k in sorted(tr))}\n",
        encoding="utf-8")
    for line in report:
        print(line)
    print(f"imported {len(seen)} effects, {len(report)} notes", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
