#!/usr/bin/env python3
"""Keeps the path an explorer agent took on a device and turns it into a Maestro flow.

The engines call it; the agent only runs `flow` at the end.

  trace.py screen <state> <width> <height>            # stdin: elements JSON from the last capture
  trace.py log <state> <out> <action> [args...]       # one line per action in <out>/trace.jsonl
  trace.py flow <out>/trace.jsonl --app-id ID --platform android|ios [-o flow.yaml]

A tap is kept with the name of the element under the finger, so the flow still finds it when the
layout moves. It falls back to a screen percentage when the element has no name, its name is on
the screen twice, or the element list is older than the last action. Text typed after tapping a
field named like a password becomes ${PASSWORD}; pass it to Maestro with -e PASSWORD=...
"""
import argparse
import json
import re
import sys
from pathlib import Path

SECRET = re.compile(r"pass|senha|contrase|pin\b|token|secret", re.I)


def state_file(state, name):
    return Path(state) / name


def load(path, default):
    try:
        return json.loads(Path(path).read_text())
    except (OSError, ValueError):
        return default


def cmd_screen(state, width, height):
    elements = json.loads(sys.stdin.read() or "[]")
    n = load(state_file(state, "trace-n.json"), {"n": 0})["n"]
    state_file(state, "screen.json").write_text(json.dumps(
        {"w": float(width), "h": float(height), "after": n, "elements": elements}))


def target_at(screen, x, y):
    if not screen:
        return None, "no element list"
    hits = [e for e in screen["elements"]
            if e["x1"] <= x <= e["x2"] and e["y1"] <= y <= e["y2"]]
    if not hits:
        return None, "nothing under the finger"
    e = min(hits, key=lambda e: (e["x2"] - e["x1"]) * (e["y2"] - e["y1"]))
    name = (e.get("name") or "").strip()
    if not name:
        return None, "element without a name"
    if sum(1 for o in screen["elements"] if (o.get("name") or "").strip() == name) > 1:
        return None, f'"{name}" appears twice'
    return e, ""


def pct(v, total):
    return f"{max(0, min(100, round(100 * float(v) / total)))}%"


def cmd_log(state, out, action, args):
    counter = state_file(state, "trace-n.json")
    n = load(counter, {"n": 0})["n"] + 1
    counter.write_text(json.dumps({"n": n}))
    screen = load(state_file(state, "screen.json"), None)
    step = {"n": n, "action": action, "args": args}
    if screen:
        step["size"] = [screen["w"], screen["h"]]
    if action == "tap":
        x, y = float(args[0]), float(args[1])
        fresh = screen and screen.get("after") == n - 1
        e, why = target_at(screen, x, y) if fresh else (None, "element list older than the last action")
        if e:
            step["target"] = e["name"]
            step["field"] = bool(e.get("field"))
        else:
            step["why_point"] = why
        last = state_file(state, "last-tap.json")
        last.write_text(json.dumps({"name": e["name"] if e else ""}))
    if action == "type":
        last = load(state_file(state, "last-tap.json"), {"name": ""})
        if SECRET.search(last.get("name", "")):
            step["args"] = ["${PASSWORD}"]
    Path(out).mkdir(parents=True, exist_ok=True)
    with open(Path(out) / "trace.jsonl", "a") as f:
        f.write(json.dumps(step, ensure_ascii=False) + "\n")


def quote(text):
    # Maestro reads text selectors as regular expressions
    escaped = re.sub(r"([.^$*+?()\[\]{}|\\])", r"\\\1", text)
    return json.dumps(escaped, ensure_ascii=False)


def steps_to_yaml(steps, platform):
    lines = ["- launchApp"]
    for s in steps:
        a, args, size = s["action"], s["args"], s.get("size")
        if a == "tap":
            if s.get("target"):
                lines.append(f"- tapOn: {quote(s['target'])}")
            elif size:
                lines.append(f"- tapOn:\n    point: \"{pct(args[0], size[0])},{pct(args[1], size[1])}\""
                             f"  # {s.get('why_point', '')}")
            else:
                lines.append(f"# tap at {args[0]},{args[1]}: no screen size known, step left out")
        elif a == "type":
            lines.append(f"- inputText: {json.dumps(args[0], ensure_ascii=False)}")
        elif a == "swipe" and size:
            lines.append(f"- swipe:\n    start: \"{pct(args[0], size[0])},{pct(args[1], size[1])}\"\n"
                         f"    end: \"{pct(args[2], size[0])},{pct(args[3], size[1])}\"")
        elif a == "scroll":
            lines.append("- scroll" if (args or ["down"])[0] == "down" else "- swipe:\n    direction: DOWN")
        elif a == "key":
            key = (args or [""])[0]
            if key == "enter":
                lines.append("- pressKey: Enter")
            elif key == "delete":
                lines.append("- eraseText: 1")
            elif key == "back":
                a = "back"
            else:
                lines.append(f"# key {key}: no Maestro equivalent, step left out")
        if a == "back":
            lines.append("- back" if platform == "android" else
                         "- swipe:\n    start: \"1%,50%\"\n    end: \"80%,50%\"")
        elif a == "relaunch":
            lines += ["- stopApp", "- launchApp"]
        elif a == "background":
            lines += ["- pressKey: Home", "- launchApp"]
        elif a == "open":
            lines.append("- launchApp")
        elif a == "network":
            lines.append(f"# network {(args or [''])[0]}: set it by hand or with setAirplaneMode (Android)")
    return lines


def cmd_flow(trace, app_id, platform, out):
    steps = [json.loads(line) for line in Path(trace).read_text().splitlines() if line.strip()]
    body = steps_to_yaml(steps, platform)
    named = sum(1 for s in steps if s.get("target"))
    taps = sum(1 for s in steps if s["action"] == "tap")
    text = "\n".join([
        f"# Path recorded by the explorer tester ({platform}), {len(steps)} actions,",
        f"# {named} of {taps} taps found by name. Add assertVisible/assertNotVisible where the",
        "# persona saw the bug: the flow fails while the bug is there and passes once it is fixed.",
        f"appId: {app_id}", "---", *body, ""])
    Path(out).write_text(text)
    print(f"flow: {out} ({len(steps)} actions, {named}/{taps} taps by name)")


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        sys.exit(__doc__)
    cmd = sys.argv[1]
    if cmd == "screen":
        cmd_screen(*sys.argv[2:5])
    elif cmd == "log":
        cmd_log(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5:])
    elif cmd == "flow":
        ap = argparse.ArgumentParser()
        ap.add_argument("trace")
        ap.add_argument("--app-id", required=True)
        ap.add_argument("--platform", choices=["android", "ios"], required=True)
        ap.add_argument("-o", "--out")
        a = ap.parse_args(sys.argv[2:])
        cmd_flow(a.trace, a.app_id, a.platform, a.out or str(Path(a.trace).with_name("flow.yaml")))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
