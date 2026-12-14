#!/usr/bin/env python3
"""Lint the Dialogic timelines against the dialogue table and the assets.

Checks, for every dialogic/timelines/*.dtl:
  * each `#id:` line has a row in localization/dialogue.csv with non-empty
    ko/en/ja, and the csv `ko` column matches the timeline text (the timeline
    is the source of truth for Korean);
  * ids are unique across all timelines;
  * csv Text/Choice rows that no timeline uses (stale rows);
  * `char_x (expression)` references point at a real character and portrait;
  * background/music/sound paths exist;
  * `jump label`, `jump timeline/` and `jump timeline/label` targets exist.

usage: python3 tools/check_translations.py [--sync-ko]
  --sync-ko   rewrite the csv ko column from the timelines, then re-check
exit code 1 when any error is found.
"""
from __future__ import annotations

import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TIMELINES = ROOT / "dialogic/timelines"
CHARACTERS = ROOT / "dialogic/characters"
CSV_PATH = ROOT / "localization/dialogue.csv"
LANGS = ("ko", "en", "ja", "zh", "pt")

ID_RE = re.compile(r"#id:\s*(\S+)\s*$")
SPEAKER_RE = re.compile(r"^(?P<who>[A-Za-z_][\w]*)\s*(\((?P<portrait>[^)]*)\))?\s*:\s*(?P<text>.*)$")
CHOICE_RE = re.compile(r"^-\s*(?P<text>(?:\\\||[^|])*?)\s*(\|.*)?$")
CHAR_REF_RE = re.compile(r"^(?:join|update|leave)\s+(?P<who>char_\w+)(?:\s*\((?P<portrait>[^)]*)\))?")
PATH_RE = re.compile(r'\[(?:background|music|sound)\b[^\]]*?\b(?:arg|path)="(?P<path>res://[^"]+)"')
JUMP_RE = re.compile(r"^jump\s+(?:(?P<timeline>[^/\s]*)/)?(?P<label>\S*)\s*$")
LABEL_RE = re.compile(r"^label\s+(?P<label>\S+)\s*$")


def load_portraits() -> dict[str, set[str]]:
    """character id -> portrait names, read from the .dch files."""
    out: dict[str, set[str]] = {}
    for dch in sorted(CHARACTERS.glob("*.dch")):
        lines = dch.read_text(encoding="utf-8").splitlines()
        names: set[str] = set()
        for i, line in enumerate(lines[:-1]):
            m = re.match(r'^"(\w+)": \{$', line.strip())
            if m and lines[i + 1].strip().startswith('"export_overrides"'):
                names.add(m.group(1))
        out[dch.stem] = names
    return out


def parse_timeline(path: Path) -> dict:
    """Collect translatable lines, references, labels and jumps of one timeline."""
    info = {"lines": [], "refs": [], "paths": [], "labels": set(), "jumps": []}
    for no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        m = LABEL_RE.match(line)
        if m:
            info["labels"].add(m.group("label"))
            continue
        m = JUMP_RE.match(line)
        if m:
            info["jumps"].append((no, m.group("timeline"), m.group("label")))
            continue
        for pm in PATH_RE.finditer(line):
            info["paths"].append((no, pm.group("path")))
        m = CHAR_REF_RE.match(line)
        if m:
            info["refs"].append((no, m.group("who"), m.group("portrait")))
            continue
        idm = ID_RE.search(line)
        if not idm:
            continue
        body = line[: idm.start()].rstrip()
        tid = idm.group(1)
        if body.startswith("-"):
            cm = CHOICE_RE.match(body)
            text = cm.group("text").strip() if cm else body[1:].strip()
            info["lines"].append((no, "Choice", tid, text))
            continue
        sm = SPEAKER_RE.match(body)
        if sm and sm.group("who").startswith("char_"):
            info["refs"].append((no, sm.group("who"), sm.group("portrait")))
            text = sm.group("text").strip()
        else:
            text = body
        info["lines"].append((no, "Text", tid, text))
    return info


def read_csv() -> tuple[list[str], list[list[str]]]:
    with CSV_PATH.open(encoding="utf-8", newline="") as f:
        rows = list(csv.reader(f))
    return rows[0], rows[1:]


def write_csv(header: list[str], rows: list[list[str]]) -> None:
    with CSV_PATH.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


def main() -> int:
    sync_ko = "--sync-ko" in sys.argv
    errors: list[str] = []
    warnings: list[str] = []
    portraits = load_portraits()
    timelines = {p.stem: parse_timeline(p) for p in sorted(TIMELINES.glob("*.dtl"))}

    header, rows = read_csv()
    col = {name: header.index(name) for name in ("keys",) + LANGS}
    by_key = {r[col["keys"]]: r for r in rows if r}

    seen: dict[str, str] = {}
    used_keys: set[str] = set()
    for tl, info in timelines.items():
        rel = f"{tl}.dtl"
        for no, kind, tid, text in info["lines"]:
            where = f"{rel}:{no}"
            if tid in seen:
                errors.append(f"{where}: duplicate id {tid} (also {seen[tid]})")
            seen[tid] = where
            key = f"{kind}/{tid}/text"
            used_keys.add(key)
            row = by_key.get(key)
            if row is None:
                errors.append(f"{where}: {key} missing from dialogue.csv")
                continue
            if sync_ko and row[col["ko"]] != text:
                row[col["ko"]] = text
            for lang in LANGS:
                if not row[col[lang]].strip():
                    errors.append(f"{where}: {key} has no {lang} text")
            if row[col["ko"]] != text:
                errors.append(f"{where}: {key} ko differs from the timeline\n    dtl: {text}\n    csv: {row[col['ko']]}")

        for no, who, portrait in info["refs"]:
            where = f"{rel}:{no}"
            if who not in portraits:
                errors.append(f"{where}: unknown character {who}")
            elif portrait and portrait not in portraits[who]:
                errors.append(f"{where}: {who} has no portrait '{portrait}' (has: {', '.join(sorted(portraits[who]))})")

        for no, res in info["paths"]:
            # "#night" etc. after a background path picks a time of day (LivingBackground.TIMES)
            if not (ROOT / res.split("#")[0].removeprefix("res://")).exists():
                errors.append(f"{rel}:{no}: missing file {res}")

        for no, target_tl, label in info["jumps"]:
            where = f"{rel}:{no}"
            if target_tl is None:
                if label and label not in info["labels"]:
                    errors.append(f"{where}: jump to unknown label '{label}'")
            elif target_tl not in timelines:
                errors.append(f"{where}: jump to unknown timeline '{target_tl}'")
            elif label and label not in timelines[target_tl]["labels"]:
                errors.append(f"{where}: jump to unknown label '{target_tl}/{label}'")

    for key in by_key:
        if key.startswith(("Text/", "Choice/")) and key not in used_keys:
            warnings.append(f"dialogue.csv: {key} is not used by any timeline")

    if sync_ko:
        write_csv(header, rows)
        print("ko column synced from timelines")

    for w in warnings:
        print("WARN ", w)
    for e in errors:
        print("ERROR", e)
    total = sum(len(i["lines"]) for i in timelines.values())
    print(f"{len(timelines)} timelines, {total} translatable lines, "
          f"{len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors or warnings else 0


if __name__ == "__main__":
    sys.exit(main())
