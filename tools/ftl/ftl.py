#!/usr/bin/env python3
"""Firebase Test Lab runner for motionZ (PLAN.md §3.2, ADR-0012).

  ftl.py run <matrix> [--note TEXT] [--priority N]   run now, or queue whatever exceeds today's budget
  ftl.py drain                                       run queued entries while budget remains
  ftl.py status                                      today's usage and the queue

Builds must already exist (tools/ftl/build.sh). Quota days follow Pacific time, when Test Lab resets.
"""
import argparse
import datetime as dt
import json
import os
import pathlib
import re
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
from zoneinfo import ZoneInfo

ROOT = pathlib.Path(__file__).resolve().parents[2]
HERE = ROOT / "tools" / "ftl"
REPORTS = ROOT / "test-reports"
LEDGER = REPORTS / "ftl-ledger.jsonl"
QUEUE = HERE / "queue.jsonl"
APP_APK = ROOT / "app/build/app/outputs/apk/debug/app-debug.apk"
TEST_APK = ROOT / "app/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
PACKAGE = "app.motionz"
# Spark allows 10 virtual + 5 physical per day; keep one of each in reserve for re-runs.
BUDGET = {"VIRTUAL": 9, "PHYSICAL": 4}
# A device that has not started the test by then is treated as unavailable today: the matrix is
# cancelled (no quota is used) and the run moves to a stand-in from matrices.json "_standins".
START_LIMIT_S = 20 * 60
# Days a queued device is retried before only its stand-ins run.
MAX_TRIES = 3
API = "https://testing.googleapis.com/v1/projects/motionz-01/testMatrices/"


def today() -> str:
    return dt.datetime.now(ZoneInfo("America/Los_Angeles")).date().isoformat()


def read_jsonl(path: pathlib.Path) -> list:
    if not path.exists():
        return []
    return [json.loads(line) for line in path.read_text().splitlines() if line.strip()]


def write_jsonl(path: pathlib.Path, rows: list) -> None:
    path.write_text("".join(json.dumps(r, sort_keys=True) + "\n" for r in rows))


def device_forms() -> dict:
    cache = HERE / ".models-cache.json"
    if cache.exists() and cache.stat().st_mtime > dt.datetime.now().timestamp() - 7 * 86400:
        return json.loads(cache.read_text())
    out = subprocess.run(
        ["gcloud", "firebase", "test", "android", "models", "list", "--format=json(id,form)"],
        check=True, capture_output=True, text=True).stdout
    forms = {m["id"]: m["form"] for m in json.loads(out)}
    cache.write_text(json.dumps(forms))
    return forms


def used_today() -> dict:
    used = {"VIRTUAL": 0, "PHYSICAL": 0}
    for row in read_jsonl(LEDGER):
        if row["day"] == today():
            used[row["form"]] += 1
    return used


def matrix(name: str) -> list:
    data = json.loads((HERE / "matrices.json").read_text())
    if name not in data or name.startswith("_"):
        sys.exit(f"unknown matrix {name!r}; have {[k for k in data if not k.startswith('_')]}")
    return data[name]


def run_devices(devices: list, label: str, note: str) -> dict:
    for apk in (APP_APK, TEST_APK):
        if not apk.exists():
            sys.exit(f"missing {apk}; run tools/ftl/build.sh first")
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%d-%H%M%S")
    results_dir = f"motionz/{stamp}-{label}"
    cmd = ["gcloud", "firebase", "test", "android", "run", "--type=instrumentation",
           f"--app={APP_APK}", f"--test={TEST_APK}", "--timeout=30m", "--num-flaky-test-attempts=0",
           f"--results-dir={results_dir}", f"--directories-to-pull=/sdcard/Android/data/{PACKAGE}/files/ftl",
           "--environment-variables=clearPackageData=true", "--format=json"]
    for d in devices:
        cmd.append(f"--device=model={d['model']},version={d['version']},locale=en,orientation=portrait")
    print("$", " ".join(cmd[:6]), "...", flush=True)
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    err = []
    reader = threading.Thread(target=lambda: err.extend(proc.stderr), daemon=True)
    reader.start()
    start, not_started = time.monotonic(), []
    while proc.poll() is None:
        time.sleep(30)
        m = re.search(r"\[(matrix-[a-z0-9]+)\]", "".join(err))
        if m and time.monotonic() - start > START_LIMIT_S and not not_started:
            try:
                states = execution_states(api("GET", m.group(1)))
            except (urllib.error.URLError, TimeoutError) as e:
                # A network blip must not kill the run: gcloud is still watching the matrix.
                print(f"status check failed ({e}); trying again in 30 s", flush=True)
                continue
            if stalled(states):
                not_started = [d["model"] for d in devices]
                print(f"no device started within {START_LIMIT_S // 60} min: cancelling {m.group(1)}", flush=True)
                api("POST", m.group(1) + ":cancel")
    stdout = proc.stdout.read()
    reader.join(5)
    stderr = "".join(err)
    sys.stderr.write(stderr[-4000:])
    outcomes = []
    try:
        outcomes = json.loads(stdout or "[]")
    except json.JSONDecodeError:
        pass
    m = (re.search(r"gs://([^/\s]+)/" + re.escape(results_dir), stderr)
         or re.search(r"storage/browser/([^/\s]+)/" + re.escape(results_dir), stderr))
    return {"results_dir": results_dir, "bucket": m.group(1) if m else None, "outcomes": outcomes,
            "exit": proc.returncode, "stderr_tail": stderr[-1500:], "note": note, "not_started": not_started}


def api(method: str, path: str) -> dict:
    token = subprocess.run(["gcloud", "auth", "print-access-token"], check=True, capture_output=True,
                           text=True).stdout.strip()
    req = urllib.request.Request(API + path, method=method, data=b"" if method == "POST" else None,
                                 headers={"Authorization": f"Bearer {token}"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read() or b"{}")


def execution_states(matrix_json: dict) -> list:
    return [e.get("state", "") for e in matrix_json.get("testExecutions", [])]


def stalled(states: list) -> bool:
    """True when no device in the matrix has started (all still queued at Test Lab)."""
    return bool(states) and all(s in ("PENDING", "VALIDATING") for s in states)


def standin(model: str, standins: dict, forms: dict, used: dict, skip: set) -> dict | None:
    """The first stand-in for `model` that is in the catalog, not skipped and within today's budget."""
    for d in standins.get(model, []):
        form = forms.get(d["model"])
        if form and d["model"] not in skip and used[form] < BUDGET[form]:
            return d
    return None


def record(devices: list, forms: dict, label: str, result: dict) -> None:
    rows = read_jsonl(LEDGER)
    for d in devices if not result.get("not_started") else []:
        rows.append({"day": today(), "form": forms[d["model"]], "model": d["model"], "version": d["version"],
                     "matrix": label, "results_dir": result["results_dir"], "exit": result["exit"]})
    write_jsonl(LEDGER, rows)
    report(label, devices, result)


def report(label: str, devices: list, result: dict) -> None:
    lines = [f"# Test Lab run {result['results_dir']}", "",
             f"- Matrix: `{label}`", f"- Note: {result['note'] or '—'}",
             f"- Exit code: {result['exit']}",
             f"- Results: `gs://{result['bucket']}/{result['results_dir']}`" if result["bucket"] else "- Results: (bucket not reported)",
             "", "| Device | Outcome | Details |", "|---|---|---|"]
    if result["outcomes"]:
        for o in result["outcomes"]:
            lines.append(f"| {o.get('axis_value', '?')} | {o.get('outcome', '?')} | {o.get('test_details', '')} |")
    else:
        for d in devices:
            lines.append(f"| {d['model']}-{d['version']} | unknown | see stderr |")
        lines += ["", "```", result["stderr_tail"], "```"]
    pulled = pull_reports(result)
    if pulled:
        lines += ["", "## On-device reports", ""]
        for name, body in pulled:
            lines += [f"### {name}", "", "```json", body.strip(), "```", ""]
    path = REPORTS / f"{result['results_dir'].split('/')[-1]}.md"
    path.write_text("\n".join(lines) + "\n")
    print(f"report: {path.relative_to(ROOT)}")


def pull_reports(result: dict) -> list:
    if not result["bucket"]:
        return []
    base = f"gs://{result['bucket']}/{result['results_dir']}"
    ls = subprocess.run(["gcloud", "storage", "ls", "-r", base], capture_output=True, text=True)
    out = []
    for url in ls.stdout.split():
        if "/artifacts/" in url and url.endswith(".json") and "/ftl/" in url:
            body = subprocess.run(["gcloud", "storage", "cat", url], capture_output=True, text=True).stdout
            device = url[len(base) + 1:].split("/")[0]
            out.append((f"{device}: {url.rsplit('/', 1)[-1]}", body))
    return out


def split_by_budget(devices: list, forms: dict) -> tuple:
    used = used_today()
    now, later = [], []
    for d in devices:
        form = forms.get(d["model"])
        if form is None:
            sys.exit(f"model {d['model']} is not in the Test Lab catalog")
        if used[form] < BUDGET[form]:
            used[form] += 1
            now.append(d)
        else:
            later.append(d)
    return now, later


def cmd_run(args) -> int:
    forms = device_forms()
    devices = matrix(args.matrix)
    now, later = split_by_budget(devices, forms)
    if later:
        queue = read_jsonl(QUEUE)
        entry = {"queued": today(), "matrix": args.matrix, "devices": later, "note": args.note,
                 "priority": args.priority}
        if args.features:
            entry["features"] = args.features
        queue.append(entry)
        write_jsonl(QUEUE, queue)
        print(f"quota: queued {len(later)} device run(s) for the next quota day")
    if not now:
        return 0
    if args.features:
        build(args.features)
    result = run_devices(now, args.matrix, args.note)
    record(now, forms, args.matrix, result)
    return result["exit"]


def build(features: str) -> None:
    """Rebuilds the APKs with extra engine features (MZ_FEATURES, see engine_native)."""
    env = {**os.environ, "MZ_FEATURES": features}
    subprocess.run([str(pathlib.Path(__file__).with_name("build.sh"))], env=env, check=True)


def cmd_drain(_args) -> int:
    forms = device_forms()
    standins = json.loads((HERE / "matrices.json").read_text()).get("_standins", {})
    # Entries needing a special build run last, after one rebuild per feature set.
    queue = sorted(read_jsonl(QUEUE),
                   key=lambda e: (e.get("features", ""), -e.get("priority", 0), e["queued"]))
    remaining, worst = [], 0
    built = ""
    unavailable = set()
    for entry in queue:
        tries = entry.get("tries", 0)
        devices = entry["devices"]
        if tries >= MAX_TRIES:
            # Retried long enough: only stand-ins from now on.
            devices = [standin(d["model"], standins, forms, used_today(), unavailable) or d for d in devices]
        now, later = split_by_budget(devices, forms)
        if now and entry.get("features", "") != built:
            build(entry.get("features", ""))
            built = entry.get("features", "")
        note = f"(from queue {entry['queued']}) {entry.get('note') or ''}"
        while now:
            result = run_devices(now, entry["matrix"], note)
            record(now, forms, entry["matrix"], result)
            worst = max(worst, result["exit"] if not result["not_started"] else 0)
            if not result["not_started"]:
                break
            unavailable.update(result["not_started"])
            tries += 1
            # Keep the phone queued for another day; run the closest stand-in now.
            later += [d for d in now if d["model"] in result["not_started"] and tries < MAX_TRIES]
            subs = [standin(d["model"], standins, forms, used_today(), unavailable) for d in now
                    if d["model"] in result["not_started"]]
            now = [s for s in subs if s]
            for orig, sub in zip(result["not_started"], now):
                print(f"stand-in: {orig} -> {sub['model']}-{sub['version']}", flush=True)
            note = f"{note} [stand-in for {', '.join(result['not_started'])}]"
        if later:
            remaining.append({**entry, "devices": later, "tries": tries})
    write_jsonl(QUEUE, remaining)
    print(f"queue: {len(remaining)} entr(ies) left")
    return worst


def cmd_report(args) -> int:
    """Regenerates a report from a ledger entry (e.g. after a fix to report parsing)."""
    rows = [r for r in read_jsonl(LEDGER) if r["results_dir"] == args.results_dir]
    if not rows:
        sys.exit(f"no ledger rows for {args.results_dir}")
    devices = [{"model": r["model"], "version": r["version"]} for r in rows]
    outcomes = [{"axis_value": f"{d['model']}-{d['version']}", "outcome": "see console", "test_details": ""} for d in devices]
    if args.outcomes:
        outcomes = json.loads(pathlib.Path(args.outcomes).read_text())
    result = {"results_dir": args.results_dir, "bucket": args.bucket, "outcomes": outcomes,
              "exit": rows[0]["exit"], "stderr_tail": "", "note": args.note}
    report(rows[0]["matrix"], devices, result)
    return 0


def cmd_status(_args) -> int:
    used = used_today()
    print(f"day {today()}: virtual {used['VIRTUAL']}/{BUDGET['VIRTUAL']}, physical {used['PHYSICAL']}/{BUDGET['PHYSICAL']}")
    for e in read_jsonl(QUEUE):
        print(f"queued {e['queued']} p{e.get('priority', 0)} {e['matrix']}: {[d['model'] for d in e['devices']]}")
    return 0


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("matrix")
    r.add_argument("--note", default="")
    r.add_argument("--priority", type=int, default=0)
    r.add_argument("--features", default="", help="engine features for a special build (e.g. v8-bench)")
    r.set_defaults(fn=cmd_run)
    sub.add_parser("drain").set_defaults(fn=cmd_drain)
    sub.add_parser("status").set_defaults(fn=cmd_status)
    rp = sub.add_parser("report")
    rp.add_argument("results_dir")
    rp.add_argument("--bucket", required=True)
    rp.add_argument("--note", default="")
    rp.add_argument("--outcomes", help="JSON file with gcloud outcome rows")
    rp.set_defaults(fn=cmd_report)
    args = p.parse_args()
    return args.fn(args)


if __name__ == "__main__":
    sys.exit(main())
