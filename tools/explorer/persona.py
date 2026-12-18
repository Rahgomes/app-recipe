#!/usr/bin/env python3
"""Reads one persona's settings for an engine from personas.json.

  persona.py <web|android|ios> <id>   # prints key=value lines (shell-friendly)
  persona.py list                     # id and who, one per line

Locales: 'base' = EXPLORER_LOCALE (default en-US); 'other' = EXPLORER_OTHER_LOCALE
(default es-ES, or en-US when the base locale is not English).
"""
import json
import os
import sys
from pathlib import Path

FILE = Path(__file__).resolve().parent / "personas.json"


def all_personas():
    return json.loads(FILE.read_text())["personas"]


def locale(value):
    base = os.environ.get("EXPLORER_LOCALE", "en-US")
    if value == "base":
        return base
    if value == "other":
        return os.environ.get("EXPLORER_OTHER_LOCALE", "es-ES" if base.startswith("en") else "en-US")
    return value


def settings(engine, pid):
    for p in all_personas():
        if p["id"] == pid:
            s = dict(p[engine])
            s["locale"] = locale(s.get("locale", "base"))
            return s
    ids = ", ".join(p["id"] for p in all_personas())
    sys.exit(f"Unknown persona: {pid} (known: {ids})")


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "list":
        for p in all_personas():
            print(f"{p['id']}: {p['who']}")
        return
    if len(sys.argv) != 3 or sys.argv[1] not in ("web", "android", "ios"):
        sys.exit(__doc__)
    for k, v in settings(sys.argv[1], sys.argv[2]).items():
        v = str(v).lower() if isinstance(v, bool) else v
        print(f"{k}={v}")


if __name__ == "__main__":
    main()
