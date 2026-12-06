#!/usr/bin/env python3
"""Fill the triage checklist page with the current lists.

    python3 .claude/skills/triage/build.py <data.json> <out.html>

data.json: {"title": "...", "groups": [{"name": "...", "mode": "fix" | "keep",
"items": [["id", "title", "description", "tag"], ...]}, ...]}. Ids are short, unique, made of
letters, digits and hyphens, and stay the same for an item between runs.
"""
import json, re, sys
from pathlib import Path

data = json.loads(Path(sys.argv[1]).read_text())
ids = [i[0] for g in data["groups"] for i in g["items"]]
assert len(ids) == len(set(ids)), "duplicate ids"
assert all(re.fullmatch(r"[A-Za-z0-9-]{1,60}", i) for i in ids), "bad id"
assert all(g["mode"] in ("fix", "keep") for g in data["groups"]), "mode must be fix or keep"
page = (Path(__file__).parent / "checklist.html").read_text()
# JSON inside a <script>: escape < so no value can close the tag.
blob = json.dumps(data, ensure_ascii=False).replace("<", "\\u003c")
page = page.replace("__TITLE__", data["title"].replace("&", "&amp;").replace("<", "&lt;")).replace("__DATA__", blob)
Path(sys.argv[2]).write_text(page)
print(f"Wrote {sys.argv[2]}: {len(ids)} items in {len(data['groups'])} groups")
