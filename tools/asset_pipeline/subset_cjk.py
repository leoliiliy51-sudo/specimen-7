#!/usr/bin/env python3
"""Build the Simplified Chinese fonts the game ships: subsets of Noto Serif SC.

    NOTO_SC_DIR=/path/to/noto-cjk/Serif/SubsetOTF/SC python3 tools/asset_pipeline/subset_cjk.py

The full fonts are ~12 MB each, too heavy for the web build, so the game keeps:
  - every character in the `zh` column of localization/*.csv (all game text),
  - the 3,755 common characters of GB 2312 level 1 (names the player may type),
  - ASCII and the usual Chinese punctuation.
Re-run after the Chinese text changes; tools/check_glyphs.py reports anything missing.
Fonts: SIL Open Font License 1.1 (assets/fonts/OFL_NotoSerifSC.txt).
"""
import csv
import os
import sys
from pathlib import Path

from fontTools import subset

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(os.environ.get("NOTO_SC_DIR", "/home/claude/notofonts/noto-cjk/Serif/SubsetOTF/SC"))
OUT = ROOT / "assets/fonts"


def gb2312_level1() -> set[str]:
    chars = set()
    for hi in range(0xB0, 0xD8):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    return chars


def game_text() -> set[str]:
    chars = set()
    for p in sorted((ROOT / "localization").glob("*.csv")):
        rows = list(csv.reader(p.open(encoding="utf-8")))
        if not rows or "zh" not in rows[0]:
            continue
        c = rows[0].index("zh")
        for r in rows[1:]:
            if len(r) > c:
                chars.update(r[c])
    return chars


def main() -> int:
    chars = gb2312_level1() | game_text()
    chars |= {chr(c) for c in range(0x20, 0x7F)}
    chars |= set("、。，．·“”‘’《》〈〉「」『』【】（）……——！？：；～－＋＝％＃＆＊／０１２３４５６７８９ ")
    text = "".join(sorted(chars))
    for weight in ("Regular",):   # headings embolden it (autoload/locale.gd)
        src = SRC / f"NotoSerifSC-{weight}.otf"
        if not src.exists():
            print("missing", src)
            return 1
        out = OUT / f"NotoSerifSC-{weight}-subset.otf"
        opts = subset.Options()
        opts.layout_features = ["*"]
        opts.name_IDs = ["*"]
        opts.notdef_outline = True
        font = subset.load_font(str(src), opts)
        s = subset.Subsetter(opts)
        s.populate(text=text)
        s.subset(font)
        subset.save_font(font, str(out), opts)
        print(f"wrote {out.name}: {out.stat().st_size // 1024} KB, {len(chars)} chars")
    return 0


if __name__ == "__main__":
    sys.exit(main())
