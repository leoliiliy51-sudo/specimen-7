#!/usr/bin/env python3
"""Split the Web export into a fast boot pack and a streamed content pack.

    python3 tools/web_split.py prepare             # edit export_presets.cfg (CI workspace only)
    godot --headless --path . --export-pack "WebContent" build/web/<name>.pck
    python3 tools/web_split.py manifest build/web/<name>.pck
    godot --headless --path . --export-release "Web" build/web/index.html

`prepare` adds a "WebContent" preset that exports only the heavy art
(character sprites, story backgrounds, event CGs) and excludes the same files
from the "Web" preset. `manifest` writes res://content_manifest.cfg, which the
ContentPack autoload reads to download and mount the pack at runtime.
Desktop presets are untouched (single pack).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PRESETS = ROOT / "export_presets.cfg"
MANIFEST = ROOT / "content_manifest.cfg"

# heavy art streamed after the title appears; title art and CG thumbnails stay in the boot pack
CONTENT_GLOBS = ["assets/characters/*/packed/*.webp", "assets/bg/*.webp", "assets/cg/*.webp",
                 "assets/audio/bgm_*.ogg", "assets/audio/amb_*.ogg"]
# the title music ships in the boot pack so it plays as soon as the title appears
KEEP_IN_BOOT = {"assets/bg/bg_title.webp", "assets/audio/bgm_title.ogg"}


def content_files() -> list[str]:
    files = []
    for g in CONTENT_GLOBS:
        for p in sorted(ROOT.glob(g)):
            rel = p.relative_to(ROOT).as_posix()
            if rel in KEEP_IN_BOOT or rel.endswith("_thumb.webp"):
                continue
            files.append(rel)
    return files


def prepare() -> None:
    text = PRESETS.read_text()
    if 'name="WebContent"' in text:
        print("already prepared")
        return
    files = content_files()
    # 1) exclude the content from the Web boot pack
    m = re.search(r'(\[preset\.0\]\n(?:.*\n)*?exclude_filter=")([^"]*)(")', text)
    extra = ", ".join(files)
    text = text[:m.start(2)] + (m.group(2) + ", " if m.group(2) else "") + extra + text[m.end(2):]
    # the manifest is a plain .cfg (not a resource): ship it in the boot pack explicitly
    text = re.sub(r'(\[preset\.0\]\n(?:.*\n)*?include_filter=")([^"]*)(")',
                  lambda mm: mm.group(1) + ((mm.group(2) + ", ") if mm.group(2) else "") + "content_manifest.cfg" + mm.group(3),
                  text, count=1)
    # 2) a resources-only preset for the content pack (same Web options)
    n = max(int(i) for i in re.findall(r"\[preset\.(\d+)\]", text)) + 1
    opts = re.search(r"\[preset\.0\.options\]\n((?:.*\n)*?)(?=\[preset\.|\Z)", text).group(1)
    export_files = ", ".join(f'"res://{f}"' for f in files)
    text += f"""
[preset.{n}]

name="WebContent"
platform="Web"
runnable=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({export_files})
include_filter=""
exclude_filter=""
export_path=""
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.{n}.options]

{opts}"""
    PRESETS.write_text(text)
    print(f"WebContent preset: {len(files)} files")


def manifest(pck: str) -> None:
    p = Path(pck)
    MANIFEST.write_text(f'[content]\n\nfile="{p.name}"\nbytes={p.stat().st_size}\n')
    print(f"manifest: {p.name} {p.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    if sys.argv[1:2] == ["prepare"]:
        prepare()
    elif sys.argv[1:2] == ["manifest"] and len(sys.argv) == 3:
        manifest(sys.argv[2])
    else:
        print(__doc__)
        sys.exit(2)
