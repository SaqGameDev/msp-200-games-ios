#!/usr/bin/env python3
"""Emit GitHub Actions matrix JSON for selected games.
Modes: pilot (neonbrickbreaker), all, range (1-20), list (slug,slug).
Reads pricing.csv for catalogue order. Prints {"include":[...]} to stdout,
and writes matrix=... to $GITHUB_OUTPUT when set."""
import csv, json, os, sys

mode = os.environ.get("MODE", "pilot")
arg = os.environ.get("ARG", "").strip()
rows = list(csv.DictReader(open("pricing.csv")))
by_slug = {r["slug"]: r for r in rows}

if mode == "pilot":
    sel = [by_slug["neonbrickbreaker"]]
elif mode == "all":
    sel = rows
elif mode == "range":
    a, b = arg.split("-")
    sel = [r for r in rows if int(a) <= int(r["n"]) <= int(b)]
elif mode == "list":
    sel = [by_slug[s.strip()] for s in arg.split(",") if s.strip()]
else:
    sys.exit(f"unknown mode {mode}")

matrix = {"include": [{"slug": r["slug"], "name": r["game"],
                       "bundle_id": r["bundle_id"], "orientation": r["orientation"]}
                      for r in sel]}
out = json.dumps(matrix)
print(out)
if os.environ.get("GITHUB_OUTPUT"):
    with open(os.environ["GITHUB_OUTPUT"], "a") as f:
        f.write(f"matrix={out}\ncount={len(sel)}\n")
