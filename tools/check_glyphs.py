#!/usr/bin/env python3
"""Static tofu check: every character the game can display must exist in the
bundled fonts.

Scans the dialogue/UI tables (localization/*.csv), the timelines and every
string literal in GDScript (comments are ignored), and checks each character
against the union of assets/fonts/*.ttf (all locale font chains contain all
three families). Run before subsetting (CI does) so the result reflects the
source fonts; the runtime guard (scenes/tests/font_guard.gd) covers the
subset build.

usage: python3 tools/check_glyphs.py      exit code 1 if anything is missing
"""
import re
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
IGNORED = {0x2060, 0x200B, 0xFEFF, 0x00AD, 0xFE0F}
STRING_RE = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'')


def font_chars() -> set[int]:
    chars: set[int] = set()
    for f in sorted(list((ROOT / "assets/fonts").glob("*.ttf")) + list((ROOT / "assets/fonts").glob("*.otf"))):
        chars |= set(TTFont(str(f)).getBestCmap())
    return chars


def sources():
    for p in sorted((ROOT / "localization").glob("*.csv")):
        for no, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            yield p, no, line
    for p in sorted((ROOT / "dialogic/timelines").glob("*.dtl")):
        for no, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            if not line.lstrip().startswith("#"):
                yield p, no, line
    for p in sorted(ROOT.glob("**/*.gd")):
        if "addons" in p.parts or ".godot" in p.parts:
            continue
        for no, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            for m in STRING_RE.finditer(line):
                yield p, no, m.group(0)


def main() -> int:
    have = font_chars()
    missing: dict[int, list[str]] = {}
    for path, no, text in sources():
        for ch in text:
            cp = ord(ch)
            if cp < 0x20 or cp in IGNORED or cp in have:
                continue
            missing.setdefault(cp, []).append(f"{path.relative_to(ROOT)}:{no}")
    for cp, where in sorted(missing.items()):
        print(f"MISSING U+{cp:04X} '{chr(cp)}' — {', '.join(where[:5])}{' …' if len(where) > 5 else ''}")
    print(f"glyph check: {len(missing)} missing character(s)")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
