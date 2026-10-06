#!/usr/bin/env python3
"""Checks every reading passage under content/reading before it can be built or published.

Errors block the build. Warnings are things a person should look at (a likely answer-position or
answer-length bias, a difficulty label that doesn't match the text's reading level).

    python3 content/tools/validate.py
"""
import re
import sys
from collections import Counter

from common import SKILLS, TOPICS, flesch_kincaid_grade, load_items, shingles, words

MIN_WORDS, MAX_WORDS = 110, 460
EXPECTED_GRADE = {1: (0, 8.5), 2: (5, 11), 3: (7, 13.5), 4: (9, 17), 5: (11, 30)}
PUBLIC_DOMAIN_BEFORE = 1930   # US: works published before 1930 are public domain in 2026


def validate(items):
    errors, warnings = [], []
    seen_ids, seen_titles = set(), set()
    positions = Counter()
    longest_is_correct = total_questions = 0

    for item in items:
        where = item.get("_file", item.get("id", "?"))

        def err(message):
            errors.append(f"{where}: {message}")

        def warn(message):
            warnings.append(f"{where}: {message}")

        # identity
        pid = item.get("id", "")
        if not re.fullmatch(r"rd-\d{3,}", pid):
            err(f"id '{pid}' must look like rd-001")
        if pid in seen_ids:
            err(f"duplicate id {pid}")
        seen_ids.add(pid)
        title = (item.get("title") or "").strip()
        if not title:
            err("missing title")
        if title.lower() in seen_titles:
            err(f"duplicate title '{title}'")
        seen_titles.add(title.lower())
        if item.get("topic") not in TOPICS:
            err(f"topic must be one of {sorted(TOPICS)}")
        if item.get("difficulty") not in (1, 2, 3, 4, 5):
            err("difficulty must be 1-5")

        # text
        text = item.get("text", "")
        count = len(words(text))
        if not (MIN_WORDS <= count <= MAX_WORDS):
            err(f"passage is {count} words; must be {MIN_WORDS}-{MAX_WORDS}")
        if re.search(r"https?://|\[\d+\]|\{\{|\}\}|==", text):
            err("text contains a URL, citation marker or wiki markup")
        if "_" in text:
            err("text contains an underscore (leftover italic markup)")
        if "  " in text or text != text.strip():
            err("text has stray whitespace")
        grade = flesch_kincaid_grade(text)
        low, high = EXPECTED_GRADE.get(item.get("difficulty"), (0, 99))
        # An author can record why the formula misleads (e.g. archaic vocabulary with short sentences).
        if not (low <= grade <= high) and not item.get("difficultyReason"):
            warn(f"difficulty {item.get('difficulty')} but reading grade is {grade} (expected {low}-{high})")

        # source and license
        source = item.get("source") or {}
        kind = source.get("kind")
        if kind == "original":
            if source.get("license") != "Original":
                err("original passages must have license 'Original'")
        elif kind == "wikipedia":
            if not str(source.get("license", "")).startswith("CC BY-SA"):
                err("wikipedia passages must carry a CC BY-SA license")
            if "wikipedia.org" not in source.get("url", ""):
                err("wikipedia passages need the article url")
            if source.get("author") != "Wikipedia contributors":
                err("wikipedia author must be 'Wikipedia contributors'")
            if not source.get("retrieved"):
                err("wikipedia passages need a 'retrieved' date")
        elif kind == "public_domain":
            if source.get("license") != "Public domain (US)":
                err("public-domain passages must have license 'Public domain (US)'")
            year = source.get("publicationYear")
            if not isinstance(year, int) or year >= PUBLIC_DOMAIN_BEFORE:
                err(f"publicationYear must be an integer before {PUBLIC_DOMAIN_BEFORE}")
            if not source.get("author") or not source.get("url"):
                err("public-domain passages need author and url")
        else:
            err("source.kind must be original, wikipedia or public_domain")
        if not source.get("title"):
            err("source.title is required")

        # questions
        questions = item.get("questions", [])
        if not (3 <= len(questions) <= 5):
            err(f"has {len(questions)} questions; must have 3-5")
        skills = [q.get("skill") for q in questions]
        if "inference" not in skills:
            err("needs at least one inference question")
        if len(set(skills)) < 3:
            warn("questions cover fewer than 3 different skills")
        for index, q in enumerate(questions, start=1):
            label = f"q{index}"
            if q.get("skill") not in SKILLS:
                err(f"{label}: skill must be one of {sorted(SKILLS)}")
            if len((q.get("prompt") or "").strip()) < 12:
                err(f"{label}: prompt too short")
            choices = q.get("choices", [])
            if len(choices) != 4 or any(not str(c).strip() for c in choices):
                err(f"{label}: needs exactly 4 non-empty choices")
                continue
            if len({c.strip().lower() for c in choices}) != 4:
                err(f"{label}: choices must be distinct")
            correct = q.get("correctIndex")
            if correct not in (0, 1, 2, 3):
                err(f"{label}: correctIndex must be 0-3")
                continue
            if len((q.get("explanation") or "").strip()) < 25:
                err(f"{label}: explanation must say why the answer is right (25+ chars)")
            positions[correct] += 1
            total_questions += 1
            # A correct answer that is merely a character or two longer isn't a tell; one that is
            # clearly longer than every other choice is.
            others = sorted((len(c) for i, c in enumerate(choices) if i != correct), reverse=True)
            if len(choices[correct]) >= 1.2 * others[0]:
                longest_is_correct += 1
            if any(re.search(r"\b(all|none) of the above\b", c, re.I) for c in choices):
                err(f"{label}: avoid 'all/none of the above'")

    # near-duplicate passages
    pools = [(i.get("_file"), shingles(i.get("text", ""))) for i in items]
    for a in range(len(pools)):
        for b in range(a + 1, len(pools)):
            small = min(len(pools[a][1]), len(pools[b][1])) or 1
            overlap = len(pools[a][1] & pools[b][1]) / small
            if overlap > 0.4:
                errors.append(f"{pools[a][0]} and {pools[b][0]}: passages overlap {overlap:.0%}")

    # whole-bank bias checks
    if total_questions >= 20:
        for position in range(4):
            share = positions[position] / total_questions
            if share > 0.34 or share < 0.16:
                warnings.append(f"correct answer is choice {'ABCD'[position]} {share:.0%} of the time (aim for ~25%)")
        share = longest_is_correct / total_questions
        if share > 0.40:
            warnings.append(f"the correct choice is clearly the longest in {share:.0%} of questions (test-takers can exploit this)")
    return errors, warnings, total_questions


def main():
    items = load_items()
    errors, warnings, questions = validate(items)
    for line in warnings:
        print("warning:", line)
    for line in errors:
        print("ERROR:", line)
    print(f"{len(items)} passages, {questions} questions: {len(errors)} errors, {len(warnings)} warnings")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
