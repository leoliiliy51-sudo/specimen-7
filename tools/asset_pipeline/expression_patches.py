#!/usr/bin/env python3
"""Sprite "dicing" for character expressions.

Every expression of a character was generated from the same base pose, so most
of each 1152x1536 sprite is the same body repeated. This tool stores:

  * the default expression as the one full sprite per character,
  * every other expression as a small cropped *patch* (face, hands - whatever
    actually changed) placed over that full sprite, when the change is local
    enough; expressions with a different pose stay full sprites,
  * blink/talk overlays cropped to their visible area.

Output goes to assets/characters/<c>/packed/ plus layout.json, which
tools/gen_characters.py turns into portrait export overrides. Originals stay in
assets/characters/<c>/ (excluded from exports) so the pipeline can be re-run.

References: Naninovel's SpriteDicing (split sprites into units, drop duplicates)
and the Ren'Py "layered image / diff patch" practice of storing expressions as
deltas over a base.

    python3 tools/asset_pipeline/expression_patches.py [--preview DIR]
"""
import argparse
import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from gen_characters import CHARACTERS  # noqa: E402

CHAR_DIR = ROOT / "assets" / "characters"
PAD = 28                 # px around the changed area
FEATHER = 10.0           # px soft edge inside the patch border
MAX_PATCH_FRACTION = 0.42  # of the sprite's opaque area; above that keep a full sprite
WEBP = dict(quality=88, alpha_quality=95, method=6)


def load_rgba(p: Path) -> np.ndarray:
    return np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)


def bbox(mask: np.ndarray):
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def crop_overlay(src: Path, dst: Path) -> dict | None:
    """Crop a mostly transparent full-canvas overlay to its visible area."""
    a = load_rgba(src)
    bb = bbox(a[..., 3] > 2)
    if bb is None:
        return None
    x0, y0, x1, y1 = bb
    x0, y0 = max(0, x0 - 2), max(0, y0 - 2)
    x1, y1 = min(a.shape[1], x1 + 2), min(a.shape[0], y1 + 2)
    Image.fromarray(a[y0:y1, x0:x1].astype(np.uint8), "RGBA").save(dst, "WEBP", **WEBP)
    return {"path": dst, "pos": [int(x0), int(y0)]}


def make_patch(base: np.ndarray, expr: np.ndarray):
    """Return (patch_rgba, x0, y0) or None when the expression needs a full sprite."""
    ba, ea = base[..., 3] / 255.0, expr[..., 3] / 255.0
    # colour difference weighted by coverage, blurred so redrawn line noise drops out
    diff = np.abs(cv2.GaussianBlur(base[..., :3], (0, 0), 2.5) - cv2.GaussianBlur(expr[..., :3], (0, 0), 2.5)).sum(2)
    diff = diff * np.minimum(ba, ea)
    # silhouette jitter from the matte (thin hair strands, edge pixels) is ignored:
    # only alpha changes that survive a small erosion count as real shape changes
    k5 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))
    alpha_changed = cv2.erode((np.abs(ba - ea) > 0.35).astype(np.uint8), k5)
    erased = cv2.erode(((ba - ea) > 0.35).astype(np.uint8), k5)
    changed = ((diff > 55) | (alpha_changed > 0)).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(changed, 8)
    keep = np.isin(lab, [i for i in range(1, n) if st[i, cv2.CC_STAT_AREA] >= 150])
    changed = cv2.dilate(keep.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (35, 35)))
    opaque = (np.maximum(ba, ea) > 0.5).sum()
    if changed.sum() == 0:
        return "same"
    if changed.sum() > MAX_PATCH_FRACTION * opaque:
        return None
    # an overlay can only add: if the expression removed a real chunk of the base, keep it full
    if (erased & changed).sum() > 600:
        return None
    x0, y0, x1, y1 = bbox(changed > 0)
    x0, y0 = max(0, x0 - PAD), max(0, y0 - PAD)
    x1, y1 = min(base.shape[1], x1 + PAD), min(base.shape[0], y1 + PAD)
    # feathered mask: 1 inside the changed area, fading to 0 towards it edge
    m = cv2.GaussianBlur(changed.astype(np.float32), (0, 0), FEATHER)
    m = np.clip(m * 1.6, 0, 1)[y0:y1, x0:x1]
    e = expr[y0:y1, x0:x1].copy()
    b = base[y0:y1, x0:x1]
    # where the patch fades out, blend toward the base so its edge is invisible
    e[..., :3] = e[..., :3] * m[..., None] + b[..., :3] * (1 - m[..., None])
    e[..., 3] = np.maximum(e[..., 3] * m, b[..., 3] * m)
    return e, int(x0), int(y0)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="")
    args = ap.parse_args()
    layout = {}
    total_before = total_after = 0
    for cid, folder, _name, _col, default, exprs in CHARACTERS:
        cdir = CHAR_DIR / folder
        out = cdir / "packed"
        out.mkdir(exist_ok=True)
        for old in out.glob("*.webp"):
            old.unlink()
        base_path = cdir / f"{folder}_{default}.webp"
        base = load_rgba(base_path)
        full_out = out / f"{folder}_{default}.webp"
        Image.fromarray(base.astype(np.uint8), "RGBA").save(full_out, "WEBP", **WEBP)
        entry = {"canvas": [base.shape[1], base.shape[0]], "expressions": {}}
        for expr in exprs:
            src = cdir / f"{folder}_{expr}.webp"
            if not src.exists():
                continue
            total_before += src.stat().st_size
            info = {"image": full_out}
            if expr != default:
                ex = load_rgba(src)
                res = make_patch(base, ex)
                if res is None:
                    dst = out / f"{folder}_{expr}.webp"
                    Image.fromarray(ex.astype(np.uint8), "RGBA").save(dst, "WEBP", **WEBP)
                    info = {"image": dst}
                elif res != "same":
                    patch, x0, y0 = res
                    dst = out / f"{folder}_{expr}_patch.webp"
                    Image.fromarray(patch.astype(np.uint8), "RGBA").save(dst, "WEBP", **WEBP)
                    info["patch"] = dst
                    info["patch_pos"] = [x0, y0]
                    if args.preview:
                        comp = base.copy()
                        h, w = patch.shape[:2]
                        a = patch[..., 3:4] / 255.0
                        comp[y0:y0 + h, x0:x0 + w, :3] = patch[..., :3] * a + comp[y0:y0 + h, x0:x0 + w, :3] * (1 - a)
                        comp[y0:y0 + h, x0:x0 + w, 3] = np.maximum(comp[y0:y0 + h, x0:x0 + w, 3], patch[..., 3])
                        Path(args.preview).mkdir(parents=True, exist_ok=True)
                        side = np.hstack([ex, comp]).astype(np.uint8)
                        Image.fromarray(side, "RGBA").convert("RGB").resize((side.shape[1] // 3, side.shape[0] // 3)).save(
                            Path(args.preview) / f"{folder}_{expr}.jpg", quality=80)
            for layer in ("blink", "talk"):
                ov = cdir / f"{folder}_{expr}_{layer}.webp"
                if ov.exists():
                    total_before += ov.stat().st_size
                    c = crop_overlay(ov, out / ov.name)
                    if c:
                        info[layer] = c["path"]
                        info[layer + "_pos"] = c["pos"]
            entry["expressions"][expr] = {k: (f"res://{v.relative_to(ROOT).as_posix()}" if isinstance(v, Path) else v)
                                          for k, v in info.items()}
            kind = "patch" if "patch" in info else ("full" if info["image"] != full_out or expr == default else "same")
            print(f"{folder:8s} {expr:12s} {kind}")
        layout[cid] = entry
        total_after += sum(p.stat().st_size for p in out.glob("*.webp"))
    (CHAR_DIR / "layout.json").write_text(json.dumps(layout, indent=1, ensure_ascii=False))
    print(f"source sprites+overlays {total_before / 1e6:.1f} MB -> packed {total_after / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
