#!/usr/bin/env python3
"""story/*.src -> dialogic/timelines/*.dtl + rows in localization/dialogue.csv.
A line with `#id:X` must be followed by `@en ...` and `@ja ...` lines, then
optionally `@zh ...` and `@pt ...` (a missing one falls back to English and is
counted as untranslated)."""
import csv, re, sys
from pathlib import Path
REPO = Path(sys.argv[1]); SRC = Path(__file__).parent
ID_RE = re.compile(r"#id:\s*(\S+)\s*$")
SPEAKER_RE = re.compile(r"^(?P<who>char_\w+)\s*(\([^)]*\))?\s*:\s*(?P<text>.*)$")
CHOICE_RE = re.compile(r"^-\s*(?P<text>(?:\\\||[^|])*?)\s*(\|.*)?$")
LANGS = ("en", "ja", "zh", "pt")
rows = {}
errors = []
untranslated = {"zh": 0, "pt": 0}
def _sources():
    """(timeline stem, display name, lines). A folder tools/story/<stem>/ of
    *.src parts is concatenated in name order into one timeline <stem>."""
    found = []
    for p in sorted(SRC.glob("*.src")):
        found.append((p.stem, p.name, p.read_text(encoding="utf-8").splitlines()))
    for d in sorted(x for x in SRC.iterdir() if x.is_dir() and any(x.glob("*.src"))):
        lines = []
        for part in sorted(d.glob("*.src")):
            lines += part.read_text(encoding="utf-8").splitlines()
        found.append((d.name, d.name + "/", lines))
    return sorted(found)

class _Src:
    def __init__(self, stem, name): self.stem = stem; self.name = name

for _stem, _name, lines in _sources():
    src = _Src(_stem, _name)
    out = []
    i = 0
    while i < len(lines):
        raw = lines[i]; st = raw.strip()
        if i == 0 and st.startswith("#"):
            out.append(raw.replace("Source of truth for Korean; ", "")); i += 1; continue
        if any(st.startswith("@" + l) for l in LANGS):
            errors.append(f"{src.name}:{i+1} stray {st[:3]}"); i += 1; continue
        m = ID_RE.search(st)
        if m and not st.startswith("#"):
            tid = m.group(1)
            body = st[:m.start()].rstrip()
            if body.startswith("-"):
                kind = "Choice"; text = CHOICE_RE.match(body).group("text").strip()
            else:
                sm = SPEAKER_RE.match(body)
                kind = "Text"; text = sm.group("text").strip() if sm else body
            tr = {}
            j = i + 1
            while j < len(lines) and lines[j].strip()[:3] in tuple("@" + l for l in LANGS):
                t = lines[j].strip()
                tr[t[1:3]] = t[4:].strip(); j += 1
            if "en" not in tr or "ja" not in tr:
                errors.append(f"{src.name}:{i+1} {tid} missing @en/@ja"); i += 1; continue
            for l in ("zh", "pt"):
                if not tr.get(l):
                    tr[l] = tr["en"]; untranslated[l] += 1
            key = f"{kind}/{tid}/text"
            if key in rows: errors.append(f"duplicate {tid}")
            rows[key] = (text, tr["en"], tr["ja"], tr["zh"], tr["pt"])
            for lang in LANGS:
                t = tr[lang]
                if text.count("{mc_name}") != t.count("{mc_name}"): errors.append(f"{tid} {lang} mc_name mismatch")
                if ("[i]" in text) != ("[i]" in t): errors.append(f"{tid} {lang} italics mismatch")
            out.append(raw); i = j; continue
        out.append(raw); i += 1
    (REPO / "dialogic/timelines" / (src.stem + ".dtl")).write_text("\n".join(out) + "\n", encoding="utf-8")
if errors:
    print("\n".join(errors)); sys.exit(1)
csv_path = REPO / "localization/dialogue.csv"
old = list(csv.reader(csv_path.open(encoding="utf-8")))
header = ["keys", "ko", "en", "ja", "zh", "pt"]
chars = {r[0]: r for r in old[1:] if r[0].startswith("Character/")}
CHARACTERS = [
    ["Character/rete/name", "표본 7호", "Specimen No. 7", "標本七号", "标本七号", "Espécime Nº 7"],
    ["Character/seth/name", "세스", "Seth", "セス", "塞斯", "Seth"],
    ["Character/graves/name", "그레이브스 소장", "Director Graves", "グレイヴス所長", "格雷夫斯所长", "Diretor Graves"],
    ["Character/warden/name", "WARDEN", "WARDEN", "WARDEN", "WARDEN", "WARDEN"],
]
with csv_path.open("w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(header)
    for row in CHARACTERS:
        w.writerow(row)
    for k, v in rows.items():
        w.writerow([k, *v])
print(f"{len(rows)} lines" + (f" (untranslated: zh {untranslated['zh']}, pt {untranslated['pt']})" if any(untranslated.values()) else ""))

# --- endings list for the Keepsakes menu (ui/ending/<file:label> in ui_menu.csv + endings_list.gd)
import re as _re
_endings = []
for stem, _n, L in _sources():
    title = None
    for i, l in enumerate(L):
        s = l.strip()
        if s.startswith("label "):
            title = None
        if s.startswith("— ") and "END ·" in s:
            ko = _re.sub(r"\s*#id:\S+\s*$", "", s)[2:]
            tl = {}
            for k in range(i + 1, min(i + 5, len(L))):
                t = L[k].strip()
                if t[:3] in ("@en", "@ja", "@zh", "@pt"):
                    tl[t[1:3]] = t[4:].lstrip("—— ").strip()
            title = (ko, tl["en"], tl["ja"], tl.get("zh", tl["en"]), tl.get("pt", tl["en"]))
        m = _re.search(r'GameState\.record_ending\("([^"]+)"\)', s)
        if m and title:
            _endings.append((m.group(1), title))
_seen_ids = set()
_endings = [e for e in _endings if not (e[0] in _seen_ids or _seen_ids.add(e[0]))]
(REPO / "scenes/ui/menus/endings_list.gd").write_text(
    "## Generated by tools/story/build.py — every ending id in story order (Keepsakes menu).\n"
    "const IDS := [\n" + "".join(f'\t"{e[0]}",\n' for e in _endings) + "]\n", encoding="utf-8")
_menu = REPO / "localization/ui_menu.csv"
_rows = [r for r in csv.reader(_menu.open(encoding="utf-8")) if not r[0].startswith("ui/ending/")]
_rows += [[f"ui/ending/{eid}", *t] for eid, t in _endings]
with _menu.open("w", encoding="utf-8", newline="") as f:
    csv.writer(f, lineterminator="\n").writerows(_rows)
print(f"{len(_endings)} endings")
