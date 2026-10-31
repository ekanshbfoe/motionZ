#!/usr/bin/env python3
"""Effect text still missing a translation, most-seen first (effects-library plan, E5).

  tools/effects/l10n_todo.py todo <lang> [--min-uses N] > todo.json   # English strings, a JSON list
  tools/effects/l10n_todo.py merge <lang> todo.json done.json         # done.json: same-length list

Gold's own translations (engine/effects/gm/l10n) count as done; ours go to
engine/effects/l10n/<lang>.json (English text -> translation), which the engine reads.
Names, presets and labels are listed; a label or choice seen once is skipped below
--min-uses (default 2), and descriptions are not listed yet.
"""
import collections
import glob
import json
import pathlib
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]
GM = ROOT / "engine/effects/gm"
OURS = ROOT / "engine/effects/l10n"


def strings(min_uses: int) -> list:
    names, labels, options = collections.Counter(), collections.Counter(), collections.Counter()
    for f in sorted(glob.glob(str(GM / "effects*/**/*.xml"), recursive=True)):
        try:
            root = ET.parse(f).getroot()
        except ET.ParseError:
            continue
        if root.tag != "effect" or root.get("internal") == "true":
            continue
        names[root.get("name", "")] += 1
        for p in root.iter():
            label = p.get("label") or (p.get("text") if p.tag in ("section", "tip") else None)
            if label:
                (options if p.tag == "choice" else labels)[label] += 1
    presets = collections.Counter(p["label"] for p in json.loads((GM / "presets/presets.json").read_text()))
    out, seen = [], set()
    for table, floor in ((names, 1), (presets, 1), (labels, min_uses), (options, min_uses)):
        for text, n in table.most_common():
            # "@string/…" is a reference Gold never resolved: nothing to translate.
            if n >= floor and text.strip() and not text.startswith("@") and text not in seen:
                seen.add(text)
                out.append(text)
    return out


def load(path: pathlib.Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def main() -> int:
    if len(sys.argv) >= 3 and sys.argv[1] == "todo":
        lang = sys.argv[2]
        min_uses = int(sys.argv[sys.argv.index("--min-uses") + 1]) if "--min-uses" in sys.argv else 2
        done = load(GM / f"l10n/{lang}.json") | load(OURS / f"{lang}.json")
        todo = [s for s in strings(min_uses) if s not in done]
        json.dump(todo, sys.stdout, ensure_ascii=False, indent=0)
        print(f"{len(todo)} strings for {lang}", file=sys.stderr)
        return 0
    if len(sys.argv) == 5 and sys.argv[1] == "merge":
        lang, todo, done = sys.argv[2], json.loads(pathlib.Path(sys.argv[3]).read_text()), \
            json.loads(pathlib.Path(sys.argv[4]).read_text())
        if len(todo) != len(done):
            print(f"{len(todo)} strings but {len(done)} translations", file=sys.stderr)
            return 1
        path = OURS / f"{lang}.json"
        table = load(path)
        table.update({en: tr.strip() for en, tr in zip(todo, done) if tr.strip() and tr.strip() != en})
        path.write_text(json.dumps(dict(sorted(table.items())), ensure_ascii=False, indent=1) + "\n",
                        encoding="utf-8")
        print(f"{lang}: {len(table)} translations", file=sys.stderr)
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
