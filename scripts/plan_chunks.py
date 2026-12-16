#!/usr/bin/env python3
"""Chunk matrix: each job builds CHUNK games sequentially on one runner.
Runner acquisition is the bottleneck (macOS capacity shortage), so fewer,
longer jobs beat 200 queued single-game jobs."""
import csv, json, os, sys
mode = os.environ.get("MODE", "all"); arg = os.environ.get("ARG", "").strip()
chunk = int(os.environ.get("CHUNK", "10"))
rows = list(csv.DictReader(open("pricing.csv"))); by_slug = {r["slug"]: r for r in rows}
if mode == "all": sel = rows
elif mode == "range":
    a, b = arg.split("-"); sel = [r for r in rows if int(a) <= int(r["n"]) <= int(b)]
elif mode == "list": sel = [by_slug[s.strip()] for s in arg.split(",") if s.strip()]
else: sys.exit(f"unknown mode {mode}")
include = []
for i in range(0, len(sel), chunk):
    part = sel[i:i+chunk]
    include.append({"chunk": f"{i//chunk+1:02d}",
                    "games": ";".join(f'{r["slug"]}|{r["bundle_id"]}|{r["orientation"]}' for r in part)})
out = json.dumps({"include": include}); print(out)
if os.environ.get("GITHUB_OUTPUT"):
    with open(os.environ["GITHUB_OUTPUT"], "a") as f:
        f.write(f"matrix={out}\ncount={len(sel)}\n")
