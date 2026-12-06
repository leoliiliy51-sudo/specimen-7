#!/usr/bin/env python3
"""Subset the bundled fonts to the characters the game can actually show.

The full CJK fonts are ~27 MB, which is heavy for the Web build. All text in
the game is fixed (no free text entry), so every glyph it can display is in
the repo: dialogue/UI CSVs, timelines, character files and string literals in
scripts. This keeps those characters plus a safety net (ASCII, Latin-1,
punctuation, kana, the 2,350 KS X 1001 Hangul syllables, card suits, arrows)
and drops the rest. Variable-font axes and OpenType layout features are kept.

    python3 tools/subset_fonts.py            # write subsets to build/fonts/ and report sizes
    python3 tools/subset_fonts.py --in-place # overwrite assets/fonts/*.ttf (CI does this before exporting)

Requires fontTools (`pip install fonttools`).
"""
import argparse
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parents[1]
FONT_DIR = ROOT / "assets" / "fonts"
TEXT_GLOBS = [
    "localization/*.csv",
    "dialogic/**/*.dtl",
    "dialogic/**/*.dch",
    "autoload/**/*.gd",
    "scenes/**/*.gd",
    "scenes/**/*.tscn",
    "project.godot",
]
SAFETY_RANGES = [
    (0x0020, 0x007E),  # ASCII
    (0x00A0, 0x00FF),  # Latin-1 supplement
    (0x0152, 0x0153), (0x2010, 0x2027), (0x2030, 0x203E), (0x2060, 0x2060),  # punctuation, word joiner
    (0x2190, 0x2199),  # arrows
    (0x25A0, 0x25FF),  # geometric shapes
    (0x2600, 0x266F),  # misc symbols incl. card suits
    (0x3000, 0x303F),  # CJK punctuation
    (0x3041, 0x309F),  # hiragana
    (0x30A0, 0x30FF),  # katakana
    (0x3131, 0x318E),  # Hangul compatibility jamo
    (0xFF01, 0xFF5E),  # full-width ASCII
    (0xFF61, 0xFF9F),  # half-width kana
]


def ks_x_1001_hangul() -> set[int]:
    out = set()
    for lead in range(0xB0, 0xC9):
        for trail in range(0xA1, 0xFF):
            try:
                out.add(ord(bytes([lead, trail]).decode("euc-kr")))
            except UnicodeDecodeError:
                pass
    return out


def game_text_codepoints() -> set[int]:
    cps: set[int] = set()
    for pattern in TEXT_GLOBS:
        for path in ROOT.glob(pattern):
            if "addons" in path.parts:
                continue
            cps.update(ord(c) for c in path.read_text(encoding="utf-8", errors="ignore"))
    return {c for c in cps if c >= 0x20}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--in-place", action="store_true")
    args = ap.parse_args()

    unicodes = game_text_codepoints() | ks_x_1001_hangul()
    for lo, hi in SAFETY_RANGES:
        unicodes.update(range(lo, hi + 1))

    out_dir = FONT_DIR if args.in_place else ROOT / "build" / "fonts"
    out_dir.mkdir(parents=True, exist_ok=True)
    total_before = total_after = 0
    for src in sorted(FONT_DIR.glob("*.ttf")):
        before = src.stat().st_size
        opts = subset.Options()
        opts.layout_features = ["*"]
        opts.name_IDs = ["*"]
        opts.name_languages = ["*"]
        opts.notdef_outline = True
        opts.glyph_names = False
        opts.hinting = False
        opts.drop_tables += ["DSIG"]
        font = TTFont(str(src))
        sub = subset.Subsetter(opts)
        sub.populate(unicodes=sorted(unicodes))
        sub.subset(font)
        dst = out_dir / src.name
        font.save(str(dst))
        after = dst.stat().st_size
        total_before += before
        total_after += after
        print(f"{src.name:36s} {before/1e6:6.2f} MB -> {after/1e6:6.2f} MB")
    print(f"{'total':36s} {total_before/1e6:6.2f} MB -> {total_after/1e6:6.2f} MB ({len(unicodes)} code points kept)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
