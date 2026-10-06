#!/usr/bin/env python3
"""Browses a Project Gutenberg book and creates a passage scaffold from chosen paragraphs.

    python3 content/tools/fetch_gutenberg.py 575 --find "reading maketh"     # show matches
    python3 content/tools/fetch_gutenberg.py 575 --around 120 --count 6       # list paragraphs 120-125
    python3 content/tools/fetch_gutenberg.py 575 --pick 130-131 --id rd-040 --topic philosophy \
        --difficulty 5 --year 1625

Fetches the book directly from gutenberg.org (the public Gutendex mirror isn't reliable enough to
depend on). Only works published before 1930 are accepted, the cutoff for US public domain.
"""
import argparse
import json
import re
import sys
import urllib.request
from datetime import date

from common import READING_DIR, sentences


def fetch(book_id):
    request = urllib.request.Request(f"https://www.gutenberg.org/cache/epub/{book_id}/pg{book_id}.txt",
                                     headers={"User-Agent": "OdinContentTool/0.1 (mishkatamlan@gmail.com)"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8", errors="replace").replace("\r\n", "\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("book_id", type=int)
    parser.add_argument("--find")
    parser.add_argument("--around", type=int)
    parser.add_argument("--count", type=int, default=5)
    parser.add_argument("--pick", help="paragraph range, e.g. 130-131")
    parser.add_argument("--sentences", help="keep only this 1-based sentence range of the picked text, e.g. 4-12")
    parser.add_argument("--numbered", type=int, help="print one paragraph with numbered sentences, to choose a range")
    parser.add_argument("--id")
    parser.add_argument("--topic")
    parser.add_argument("--difficulty", type=int)
    parser.add_argument("--year", type=int, help="year first published")
    args = parser.parse_args()

    raw = fetch(args.book_id)
    title = (re.search(r"^Title:\s*(.+)$", raw, re.M) or [None, "Unknown"])[1].strip()
    author = (re.search(r"^Author:\s*(.+)$", raw, re.M) or [None, "Unknown"])[1].strip()
    body = raw.split("*** START OF", 1)[-1].split("\n", 1)[-1].split("*** END OF", 1)[0]
    # Gutenberg marks italics with _underscores_; drop the markers, keep the words.
    paragraphs = [re.sub(r"_([^_]+)_", r"\1", re.sub(r"\s+", " ", p)).strip() for p in body.split("\n\n")]
    paragraphs = [p for p in paragraphs if len(p.split()) >= 20]

    def show(index):
        text = paragraphs[index]
        print(f"[{index}] ({len(text.split())}w) {text}\n")

    def split_sentences(text):
        return sentences(text)

    if args.numbered is not None:
        for number, sentence in enumerate(split_sentences(paragraphs[args.numbered]), start=1):
            print(f"{number:>3}. {sentence}")
    elif args.find:
        needle = args.find.lower()
        hits = [i for i, p in enumerate(paragraphs) if needle in p.lower()]
        print(f"{title} - {author}: {len(hits)} match(es)")
        for index in hits[:8]:
            show(index)
    elif args.around is not None:
        for index in range(args.around, min(len(paragraphs), args.around + args.count)):
            show(index)
    elif args.pick:
        if not (args.id and args.topic and args.difficulty and args.year):
            sys.exit("--pick needs --id, --topic, --difficulty and --year")
        if args.year >= 1930:
            sys.exit("Only works published before 1930 are public domain in the US.")
        start, _, end = args.pick.partition("-")
        chosen = paragraphs[int(start):int(end or start) + 1]
        if args.sentences:
            first, _, last = args.sentences.partition("-")
            joined = " ".join(chosen)
            chosen = [" ".join(split_sentences(joined)[int(first) - 1:int(last or first)])]
        item = {
            "id": args.id,
            "title": title if len(chosen) == 0 else args.id,
            "topic": args.topic,
            "difficulty": args.difficulty,
            "text": "\n\n".join(chosen),
            "source": {
                "kind": "public_domain",
                "title": title,
                "author": author,
                "url": f"https://www.gutenberg.org/ebooks/{args.book_id}",
                "license": "Public domain (US)",
                "publicationYear": args.year,
                "retrieved": date.today().isoformat(),
            },
            "questions": [],
        }
        path = READING_DIR / f"{args.id}-gutenberg-{args.book_id}.json"
        path.write_text(json.dumps(item, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"wrote {path.name}: {len(' '.join(chosen).split())} words. Set a title and add questions.")
    else:
        print(f"{title} - {author}: {len(paragraphs)} paragraphs")


if __name__ == "__main__":
    main()
