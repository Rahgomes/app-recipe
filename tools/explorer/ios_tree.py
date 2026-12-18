#!/usr/bin/env python3
"""Reads the iOS simulator's accessibility tree (stdin, `axe describe-ui` JSON) and lists the
elements a person can touch or read, with centers in points and warnings.

Usage: axe describe-ui --udid U | python3 ios_tree.py [elements.json]
Prints `width=W height=H` (screen in points) first. With an argument it also writes the elements
with their bounds (for trace.py). Warnings: UNNAMED control, TARGET smaller than 44 pt.
"""
import json
import sys

CONTROLS = ("Button", "Link", "Switch", "Cell", "Tab", "TextField", "SecureTextField", "TextArea",
            "SearchField", "Slider", "CheckBox", "RadioButton", "PopUpButton", "Toggle")


def walk(node, out):
    if isinstance(node, list):
        for child in node:
            walk(child, out)
        return
    if not isinstance(node, dict):
        return
    frame = node.get("frame") or {}
    kind = str(node.get("type") or node.get("role_description") or "").strip()
    label = str(node.get("AXLabel") or node.get("title") or "").strip()
    value = str(node.get("AXValue") or "").strip()
    if frame and (label or value or kind in CONTROLS):
        out.append((kind, label, value, frame))
    walk(node.get("children") or [], out)


try:
    tree = json.loads(sys.stdin.read() or "[]")
except json.JSONDecodeError:
    sys.exit("(unreadable accessibility tree; try again)")
root = tree[0] if isinstance(tree, list) and tree else tree
rf = (root.get("frame") or {}) if isinstance(root, dict) else {}
width, height = round(rf.get("width", 0)), round(rf.get("height", 0))
print(f"width={width} height={height}")
found = []
walk(tree, found)
saved, seen = [], set()
for kind, label, value, f in found:
    if kind in ("Application", "Window", "ScrollBar") or f.get("width", 0) <= 0:
        continue
    x1, y1 = round(f["x"]), round(f["y"])
    x2, y2 = round(f["x"] + f["width"]), round(f["y"] + f["height"])
    cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
    if width and not (0 <= cx <= width and 0 <= cy <= height):
        continue
    if (label, value, cx, cy) in seen:
        continue
    seen.add((label, value, cx, cy))
    field = "Field" in kind or kind == "TextArea"
    control = field or kind in CONTROLS
    role = "field" if field else ("button" if control else "text")
    full = label or value
    name = full[:60]
    warnings = []
    if control and not label:
        warnings.append("UNNAMED")
    if control and (f["width"] < 44 or f["height"] < 44):
        warnings.append(f"TARGET {f['width']:.0f}x{f['height']:.0f}pt")
    extra = f' value "{value[:30]}"' if value and value != label else ""
    al = f"  [{', '.join(warnings)}]" if warnings else ""
    print(f'- {role} "{name}"{extra} @ {cx},{cy}{al}')
    saved.append({"name": full, "field": field, "control": control, "x1": x1, "y1": y1, "x2": x2, "y2": y2})
if not saved:
    print("(no elements on screen)")
if len(sys.argv) > 1:
    with open(sys.argv[1], "w") as fh:
        json.dump(saved, fh, ensure_ascii=False)
