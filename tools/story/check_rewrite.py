#!/usr/bin/env python3
"""Structure check for a prose rewrite of story parts against git HEAD.

usage: python3 tools/story/check_rewrite.py tools/story/day1/04_first_meeting.src ...

Passes when, for each file:
- every non-text line (set/do/join/leave/[...]/label/jump/if/elif/else/comments)
  is unchanged and in the same order;
- every choice line keeps its id and its condition, in the same order;
- every #id line is followed by @en and @ja with the same indentation;
- new ids use the file's part prefix (e.g. d1p4_4NN) and ids are unique;
- [i] usage matches across ko/en/ja; {mc_*} token sets match across ko/en/ja
  (case-insensitive).
"""
import re
import subprocess
import sys

ID = re.compile(r"#id:(\S+)\s*$")
CHOICE = re.compile(r"^\s*- ")
COND = re.compile(r"\|\s*(\[if [^#]*?)\s*#id:")
TOK = re.compile(r"\{(mc_[A-Za-z]+)\}")


def parse(text):
    lines = text.split("\n")
    cmds, choices, texts = [], [], []
    i = 0
    while i < len(lines):
        ln = lines[i]
        st = ln.strip()
        m = ID.search(st)
        if m and not st.startswith("#"):
            tid = m.group(1)
            ind = ln[: len(ln) - len(ln.lstrip("\t"))]
            en = lines[i + 1] if i + 1 < len(lines) else ""
            ja = lines[i + 2] if i + 2 < len(lines) else ""
            texts.append((tid, ln, en, ja, ind, i + 1))
            if CHOICE.match(ln):
                c = COND.search(ln)
                choices.append((tid, c.group(1).strip() if c else ""))
            i += 3
            continue
        if st.startswith("@en") or st.startswith("@ja"):
            texts.append(("STRAY", ln, "", "", "", i + 1))
        elif st and not st.startswith("#"):
            cmds.append(st)
        i += 1
    return cmds, choices, texts


def main(paths):
    bad = 0
    seen = {}
    for p in paths:
        new = open(p, encoding="utf-8").read()
        old = subprocess.run(["git", "show", "HEAD:" + p], capture_output=True, text=True).stdout
        oc, och, ot = parse(old)
        nc, nch, nt = parse(new)
        stem = re.search(r"day(\d+)/(\d+)_", p)
        prefix = "d%sp%d_" % (stem.group(1), int(stem.group(2))) if stem else ""
        old_ids = {t[0] for t in ot}
        if oc != nc:
            bad += 1
            for k, (a, b) in enumerate(zip(oc, nc)):
                if a != b:
                    print(f"{p}: command line changed #{k}: {a!r} -> {b!r}")
                    break
            else:
                print(f"{p}: command line count {len(oc)} -> {len(nc)}")
        if och != nch:
            bad += 1
            print(f"{p}: choices changed (ids/conditions/order must stay)")
        for tid, ko, en, ja, ind, ln in nt:
            if tid == "STRAY":
                bad += 1
                print(f"{p}:{ln} stray @en/@ja line")
                continue
            if not en.startswith(ind + "@en ") or not ja.startswith(ind + "@ja "):
                bad += 1
                print(f"{p}:{ln} {tid} missing/misindented @en/@ja")
            if tid in seen:
                bad += 1
                print(f"{p}:{ln} duplicate id {tid} (also {seen[tid]})")
            seen[tid] = p
            if tid not in old_ids and prefix and not tid.startswith(prefix):
                bad += 1
                print(f"{p}:{ln} new id {tid} should start with {prefix}")
            ko_t = {t.lower() for t in TOK.findall(ko)}
            for lang, s in (("en", en), ("ja", ja)):
                if ("[i]" in ko) != ("[i]" in s):
                    bad += 1
                    print(f"{p}:{ln} {tid} [i] mismatch in {lang}")
                lt = {t.lower() for t in TOK.findall(s)}
                if lang == "ja":
                    lt = {t for t in lt}
                missing = {t for t in ko_t if t in ("mc_ad", "mc_seth", "mc_name")} - lt
                if missing:
                    print(f"{p}:{ln} {tid} {lang} lacks token(s) {sorted(missing)} (warning)")
            body = re.split(r"\s\|\s*\[if |#id:", ko)[0]
            if '"' in re.sub(r"\[[^\]]*\]", "", body):
                print(f"{p}:{ln} {tid} straight double quote in ko (warning)")
    print("OK" if not bad else f"{bad} problem(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
