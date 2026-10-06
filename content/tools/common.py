"""Shared helpers for the content tools: loading source files, readability, text stats."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent          # content/
READING_DIR = ROOT / "reading"

SKILLS = {"main_idea", "detail", "inference", "vocabulary", "purpose", "tone", "structure"}
TOPICS = {"science", "history", "society", "economics", "technology", "nature",
          "arts", "language", "philosophy", "psychology", "health"}


def load_items(directory=READING_DIR):
    items = []
    for path in sorted(directory.glob("*.json")):
        with open(path, encoding="utf-8") as handle:
            item = json.load(handle)
        item["_file"] = path.name
        items.append(item)
    return items


def words(text):
    return re.findall(r"[A-Za-z][A-Za-z'’-]*", text)


def sentences(text):
    parts = re.split(r"(?<=[.!?])[\"”’')\]]*\s+(?=[\"“‘'(\[A-Z0-9])", text.strip())
    return [p for p in parts if words(p)]


def syllables(word):
    word = re.sub(r"[^a-z]", "", word.lower())
    if not word:
        return 0
    groups = re.findall(r"[aeiouy]+", word)
    count = len(groups)
    if word.endswith("e") and not word.endswith(("le", "ee", "ye")) and count > 1:
        count -= 1
    if word.endswith("es") or word.endswith("ed"):
        if count > 1 and not re.search(r"(t|d)(es|ed)$", word) and not word.endswith(("ses", "zes", "ces", "ges", "xes")):
            count -= 1
    return max(1, count)


def flesch_kincaid_grade(text):
    w = words(text)
    s = sentences(text)
    if not w or not s:
        return 0.0
    syl = sum(syllables(x) for x in w)
    return round(0.39 * (len(w) / len(s)) + 11.8 * (syl / len(w)) - 15.59, 1)


def shingles(text, size=5):
    tokens = [t.lower() for t in words(text)]
    return {" ".join(tokens[i:i + size]) for i in range(max(1, len(tokens) - size + 1))}
