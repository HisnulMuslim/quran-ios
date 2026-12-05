#!/usr/bin/env python3
"""Generates VideoQuran/Resources/letter_counts.json: letters per ayah, in mushaf order (6,236).

Hasanat estimate per Tirmidhi 2910 ("Alif is a letter, Lam is a letter and Mim is a letter"):
letters are counted as written in the Uthmani mushaf (the app's own Arabic text). Vowel marks,
shadda, sukun, tatweel, the small dagger alif and other small Quranic signs are not letters.

Run from the repo root: python3 VideoQuran/scripts/generate_letter_counts.py
"""
import json
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DB = ROOT / "Domain/QuranResources/Databases/quran.ar.uthmani.v2.db"
OUT = ROOT / "VideoQuran/VideoQuran/Resources/letter_counts.json"

LETTERS = set(range(0x0621, 0x063B)) | set(range(0x0641, 0x064B)) | {0x0671, 0x06C1, 0x06CC}


def letters(text: str) -> int:
    return sum(1 for ch in text if ord(ch) in LETTERS)


def main() -> int:
    rows = sqlite3.connect(DB).execute("select sura, ayah, text from arabic_text order by sura, ayah").fetchall()
    counts = {(s, a): letters(t) for s, a, t in rows}
    expected = {(1, 1): 19, (1, 3): 12, (2, 1): 3, (112, 1): 11}
    for verse, value in expected.items():
        if counts[verse] != value:
            print(f"{verse[0]}:{verse[1]} has {counts[verse]} letters, expected {value}", file=sys.stderr)
            return 1
    if len(rows) != 6236 or min(counts.values()) <= 0:
        print("unexpected ayah count or an empty ayah", file=sys.stderr)
        return 1
    OUT.write_text(json.dumps([counts[(s, a)] for s, a, _ in rows], separators=(",", ":")))
    print(f"{OUT.relative_to(ROOT)}: {len(rows)} ayahs, {sum(counts.values())} letters"
          f" (1:2 = {counts[(1, 2)]})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
