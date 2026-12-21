#!/usr/bin/env python3
"""Build the Japanese fonts the game ships: subsets of Shippori Mincho.

    python3 tools/asset_pipeline/subset_ja.py

The full fonts (~8 MB each, kept in tools/fonts_src/, ignored by Godot) are too heavy
for the web build, so the game keeps:
  - every character in the `ja` column of localization/*.csv (all game text),
  - all of JIS X 0208 (kana, symbols and its 6,355 kanji: names the player may type),
  - ASCII and Latin-1 punctuation.
Re-run after the Japanese text changes; tools/check_glyphs.py reports anything missing.
Fonts: SIL Open Font License 1.1 (assets/fonts/OFL_ShipporiMincho.txt).
"""
import csv
from pathlib import Path

from fontTools import subset

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools/fonts_src"
OUT = ROOT / "assets/fonts"


def jis_x_0208() -> set[str]:
    chars = set()
    for hi in range(0xA1, 0xF5):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("euc_jp"))
            except UnicodeDecodeError:
                pass
    return chars


def game_text() -> set[str]:
    chars = set()
    for p in sorted((ROOT / "localization").glob("*.csv")):
        rows = list(csv.reader(p.open(encoding="utf-8")))
        if not rows or "ja" not in rows[0]:
            continue
        col = rows[0].index("ja")
        for r in rows[1:]:
            if col < len(r):
                chars.update(r[col])
    return chars


def main() -> None:
    chars = jis_x_0208() | game_text() | {chr(c) for c in range(0x20, 0x100)}
    text = "".join(sorted(chars))
    for name in ("ShipporiMincho-Regular",):   # headings embolden it (autoload/locale.gd)
        opts = subset.Options()
        opts.layout_features = ["*"]
        opts.name_IDs = ["*"]
        opts.notdef_outline = True
        font = subset.load_font(str(SRC / f"{name}.ttf"), opts)
        sub = subset.Subsetter(opts)
        sub.populate(text=text)
        sub.subset(font)
        out = OUT / f"{name}-subset.ttf"
        subset.save_font(font, str(out), opts)
        print(out.name, round(out.stat().st_size / 1024), "KB", len(chars), "chars")


if __name__ == "__main__":
    main()
