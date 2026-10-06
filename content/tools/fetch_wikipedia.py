#!/usr/bin/env python3
"""Creates a reading-passage scaffold from a Wikipedia article, with provenance filled in.

    python3 content/tools/fetch_wikipedia.py "Antikythera mechanism" --id rd-030 --topic technology \
        --difficulty 4 --paragraphs 1-2
    python3 content/tools/fetch_wikipedia.py "Coral reef" --lang simple --list     # just show paragraphs

Text is copied verbatim (CC BY-SA requires credit, and that adapted text stays share-alike), with
the article URL and revision id recorded. You still write the title and questions. Wikimedia asks
API clients to identify themselves, hence the User-Agent.
"""
import argparse
import json
import re
import sys
import urllib.parse
import urllib.request
from datetime import date

from common import READING_DIR

USER_AGENT = "OdinContentTool/0.1 (https://github.com/mamlan/odin; mishkatamlan@gmail.com)"


def get(lang, params):
    url = f"https://{lang}.wikipedia.org/w/api.php?" + urllib.parse.urlencode({**params, "format": "json", "redirects": 1})
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": USER_AGENT}), timeout=30) as response:
        return json.load(response)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("title")
    parser.add_argument("--lang", default="en", choices=["en", "simple"])
    parser.add_argument("--id")
    parser.add_argument("--topic")
    parser.add_argument("--difficulty", type=int)
    parser.add_argument("--paragraphs", default="1-2", help="1-based range of paragraphs, e.g. 2-3")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()

    data = get(args.lang, {"action": "query", "prop": "extracts|info|revisions", "explaintext": 1,
                           "exsectionformat": "plain", "inprop": "url", "rvprop": "ids", "titles": args.title})
    page = next(iter(data["query"]["pages"].values()))
    if "extract" not in page:
        sys.exit(f"No article found for '{args.title}'")
    paragraphs = [re.sub(r"\s+", " ", p).strip() for p in page["extract"].split("\n") if len(p.split()) >= 25]

    if args.list or not (args.id and args.topic and args.difficulty):
        for index, text in enumerate(paragraphs, start=1):
            print(f"[{index}] ({len(text.split())} words) {text[:160]}...")
        return

    start, _, end = args.paragraphs.partition("-")
    chosen = paragraphs[int(start) - 1:int(end or start)]
    item = {
        "id": args.id,
        "title": page["title"],
        "topic": args.topic,
        "difficulty": args.difficulty,
        "text": "\n\n".join(chosen),
        "source": {
            "kind": "wikipedia",
            "title": f"{page['title']} (Wikipedia{', Simple English' if args.lang == 'simple' else ''})",
            "author": "Wikipedia contributors",
            "url": page["fullurl"],
            "license": "CC BY-SA 4.0",
            "revisionId": page["revisions"][0]["revid"],
            "retrieved": date.today().isoformat(),
        },
        "questions": [],
    }
    path = READING_DIR / f"{args.id}-{re.sub(r'[^a-z0-9]+', '-', page['title'].lower()).strip('-')}.json"
    path.write_text(json.dumps(item, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {path.name}: {len(' '.join(chosen).split())} words. Now add questions.")


if __name__ == "__main__":
    main()
