#!/usr/bin/env python3
"""Validates the reading passages and builds the files the app downloads.

    python3 content/tools/build.py                 # writes content/dist/
    python3 content/tools/build.py --seed 8        # also refreshes the small bundled starter set

dist/manifest.json lists each pack with its sha256, so the app only re-downloads a pack when it has
actually changed and can reject one that arrived corrupted. Output is deterministic: rebuilding
unchanged content produces byte-identical packs (and so the same hashes).
"""
import argparse
import hashlib
import json
import sys
from datetime import datetime, timezone

from common import ROOT, flesch_kincaid_grade, load_items, words
from validate import validate

SCHEMA_VERSION = 1
REPO_ROOT = ROOT.parent
SEED_PATH = REPO_ROOT / "Sources" / "Resources" / "Content" / "reading-seed.json"


def to_public(item):
    """The shape the app reads: source fields minus authoring-only ones, ids and stats added."""
    text = item["text"]
    return {
        "id": item["id"],
        "title": item["title"],
        "topic": item["topic"],
        "difficulty": item["difficulty"],
        "readingGrade": flesch_kincaid_grade(text),
        "wordCount": len(words(text)),
        "text": text,
        "source": {k: v for k, v in item["source"].items() if v not in (None, "")},
        "questions": [
            {
                "id": f"{item['id']}-q{n}",
                "skill": q["skill"],
                "prompt": q["prompt"],
                "choices": q["choices"],
                "correctIndex": q["correctIndex"],
                "explanation": q["explanation"],
            }
            for n, q in enumerate(item["questions"], start=1)
        ],
    }


def encode(payload):
    return json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")


def pick_seed(items, count):
    """Evenly spaced through easy-to-hard, so the bundled starter set spans every level."""
    ordered = sorted(items, key=lambda i: (i["difficulty"], i["id"]))
    if count >= len(ordered):
        return ordered
    step = len(ordered) / count
    return [ordered[int(n * step + step / 2)] for n in range(count)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(ROOT / "dist"))
    parser.add_argument("--seed", type=int, default=0, help="also write a bundled starter set of N passages")
    args = parser.parse_args()

    items = load_items()
    errors, warnings, _ = validate(items)
    for line in warnings:
        print("warning:", line)
    if errors:
        for line in errors:
            print("ERROR:", line)
        sys.exit("Fix the errors above first; nothing was built.")

    public = [to_public(i) for i in sorted(items, key=lambda i: i["id"])]
    pack = encode({"schemaVersion": SCHEMA_VERSION, "type": "reading", "items": public})

    out = __import__("pathlib").Path(args.out)
    (out / "packs").mkdir(parents=True, exist_ok=True)
    (out / "packs" / "reading.json").write_bytes(pack)
    manifest = {
        "schemaVersion": SCHEMA_VERSION,
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "packs": [{
            "id": "reading",
            "type": "reading",
            "path": "packs/reading.json",
            "sha256": hashlib.sha256(pack).hexdigest(),
            "bytes": len(pack),
            "itemCount": len(public),
        }],
    }
    (out / "manifest.json").write_bytes(json.dumps(manifest, indent=2, sort_keys=True).encode("utf-8") + b"\n")
    print(f"built {len(public)} passages -> {out}  ({len(pack) / 1024:.0f} KB, sha256 {manifest['packs'][0]['sha256'][:12]}...)")

    if args.seed:
        chosen = [to_public(i) for i in pick_seed(items, args.seed)]
        SEED_PATH.parent.mkdir(parents=True, exist_ok=True)
        SEED_PATH.write_bytes(encode({"schemaVersion": SCHEMA_VERSION, "type": "reading", "items": chosen}))
        print(f"bundled starter set: {len(chosen)} passages ({', '.join(c['id'] for c in chosen)}) -> {SEED_PATH.relative_to(REPO_ROOT)}")


if __name__ == "__main__":
    main()
