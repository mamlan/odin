# Odin practice content

Reading passages (and, later, puzzles and other practice items) live here as plain JSON, are checked
and built by the scripts in `tools/`, and are published as static files. The app downloads them, so
the library can grow without an app update. Only a small starter set is bundled in the app.

```
content/
  reading/          one JSON file per passage (the source of truth, reviewed in git)
  tools/            validate.py, build.py, fetch_wikipedia.py, fetch_gutenberg.py
  dist/             build output: manifest.json + packs/ (gitignored; this is what gets hosted)
```

## Everyday workflow

```bash
python3 content/tools/validate.py          # check every passage
python3 content/tools/build.py --seed 8    # build dist/ and refresh the bundled starter set
```

`build.py` refuses to build if anything fails validation. Output is deterministic: rebuilding
unchanged content gives byte-identical files, so a pack's hash changes only when its content does.
Re-run with `--seed 8` after content changes and commit the refreshed
`Sources/Resources/Content/reading-seed.json` with them.

## Passage format

```json
{
  "id": "rd-001",
  "title": "Why the Sky Looks Blue",
  "topic": "science",
  "difficulty": 1,
  "text": "Paragraph one.\n\nParagraph two.",
  "source": { "kind": "original", "title": "...", "author": "Odin", "license": "Original" },
  "questions": [
    { "skill": "inference", "prompt": "...?", "choices": ["a", "b", "c", "d"], "correctIndex": 2, "explanation": "Why this is right." }
  ]
}
```

The validator enforces: 110-460 words, 3-5 questions each with 4 distinct choices, at least one
inference question, an explanation for every answer, no "all/none of the above", no near-duplicate
passages, and no markup or URLs in the text. Across the whole bank it warns if the correct answer
sits in one position too often, or is clearly the longest choice too often (both are patterns a
test-taker can exploit). `difficulty` is 1-5; if the readability formula misleads (archaic words,
short sentences), record why in `"difficultyReason"`.

## Sources and licenses

| `source.kind` | Where from | License | Rules |
|---|---|---|---|
| `original` | Written for Odin | `Original` | No credit needed |
| `wikipedia` | `fetch_wikipedia.py` | CC BY-SA 4.0 | Verbatim text; the app shows the credit and link. Adapted text must stay CC BY-SA |
| `public_domain` | `fetch_gutenberg.py` | `Public domain (US)` | Published before 1930 only. The app shows the credit |

Fetch third-party text **while authoring**, never from the app: the app talks only to your own
hosting. (The public Gutendex mirror was unreachable when this was built, which is exactly why.)

```bash
python3 content/tools/fetch_wikipedia.py "Octopus" --lang simple --list        # browse paragraphs
python3 content/tools/fetch_wikipedia.py "Octopus" --lang simple --id rd-040 --topic nature --difficulty 2 --paragraphs 2-4
python3 content/tools/fetch_gutenberg.py 575 --find "Studies serve"            # find a passage
python3 content/tools/fetch_gutenberg.py 575 --numbered 193                    # number its sentences
python3 content/tools/fetch_gutenberg.py 575 --pick 193 --sentences 1-12 --id rd-041 --topic philosophy --difficulty 5 --year 1625
```

Both create a scaffold with provenance filled in; you add the title and questions.

## Publishing

`dist/` is a static site: `manifest.json` plus `packs/reading.json`. Host that folder anywhere that
serves files over HTTPS (Cloudflare Pages, GitHub Pages, S3 + CDN), then set `CONTENT_BASE_URL` in
`Config/Secrets.xcconfig` to the folder's URL (for example `https://odin-content.pages.dev/`).
With it empty, the app uses only the bundled starter set.

To ship new passages: add them, `validate.py`, `build.py`, upload `dist/`. Installed apps pick the
change up within hours (they check the manifest's hash) with no app update.

The app never trusts a download blindly: a pack replaces the cache only if its SHA-256 matches the
manifest, it decodes, its schema version is supported, and it isn't empty. Bump `SCHEMA_VERSION`
in `tools/build.py` and `ContentService.supportedSchemaVersion` together if the format ever
changes incompatibly; older apps then ignore the new pack rather than misread it.

## Growing the bank

Hand-written passages are the best quality but slow. To scale up, generate candidates with an AI
model and put them through the same gate: a second pass that answers each question *without* seeing
the key (drop any that disagree), the validator, and a human spot-check of a sample before
publishing. That generator isn't built yet.
