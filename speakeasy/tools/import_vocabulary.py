#!/usr/bin/env python3
"""Merge words from a CSV into mobile/assets/content/vocabulary.json.

CSV columns: category,en,te,pron,example   (UTF-8, header row required).
Files ending in .tsv are read as tab-separated (handy when examples contain commas).
  * category must be an existing category id (daily, office, business, travel,
    shopping, food, family, emotions, health, technology, interview) or a new
    id together with --new-category id:"Name":"Telugu name":icon
  * Existing words (same category + English) are updated, new ones appended.

Usage:
  python3 tools/import_vocabulary.py words.csv
  python3 tools/import_vocabulary.py words.csv --new-category "sports:Sports:క్రీడలు:sports"

After importing, restart the backend (it re-seeds when the content hash
changes) and rebuild the app (the file is bundled for offline use).
"""
import argparse
import csv
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
VOCAB = ROOT / "mobile" / "assets" / "content" / "vocabulary.json"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--new-category", action="append", default=[], help='id:Name:TeluguName:icon')
    args = ap.parse_args()

    data = json.loads(VOCAB.read_text(encoding="utf-8"))
    cats = {c["id"]: c for c in data["categories"]}
    for spec in args.new_category:
        cid, name, name_te, icon = spec.split(":", 3)
        if cid not in cats:
            cats[cid] = {"id": cid, "name": name, "nameTe": name_te, "icon": icon, "words": []}
            data["categories"].append(cats[cid])

    added = updated = 0
    errors = []
    delimiter = "\t" if args.csv.endswith(".tsv") else ","
    with open(args.csv, encoding="utf-8-sig", newline="") as f:
        for n, row in enumerate(csv.DictReader(f, delimiter=delimiter, quoting=csv.QUOTE_NONE if delimiter == "\t" else csv.QUOTE_MINIMAL), start=2):
            row = {k: (v or "").strip() for k, v in row.items()}
            missing = [k for k in ("category", "en", "te", "pron", "example") if not row.get(k)]
            if missing:
                errors.append(f"line {n}: missing {', '.join(missing)}")
                continue
            cat = cats.get(row["category"])
            if cat is None:
                errors.append(f"line {n}: unknown category '{row['category']}' (use --new-category)")
                continue
            entry = [row["en"], row["te"], row["pron"], row["example"]]
            for i, w in enumerate(cat["words"]):
                if w[0].lower() == row["en"].lower():
                    cat["words"][i] = entry
                    updated += 1
                    break
            else:
                cat["words"].append(entry)
                added += 1

    if errors:
        print("\n".join(errors), file=sys.stderr)
        print("Nothing written: fix the errors above.", file=sys.stderr)
        return 1
    VOCAB.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    total = sum(len(c["words"]) for c in data["categories"])
    print(f"Added {added}, updated {updated}. Total words: {total}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
