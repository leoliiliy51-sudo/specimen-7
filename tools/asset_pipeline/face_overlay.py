#!/usr/bin/env python3
"""Cut a face overlay (blink / talk) out of an AI-edited copy of a sprite.

    face_overlay.py SOURCE.png EDITED.png MATTED.webp OUT.webp [--region eyes|mouth]

SOURCE  the raw generated expression (same canvas as the matted sprite)
EDITED  the same image edited so only the eyes (or mouth) changed
MATTED  the final sprite with alpha (used to clip the overlay to the body)

The edit model redraws the whole picture, so the two images differ slightly
everywhere (lines, grain). Only the area that changed *a lot* is kept: the
largest strongly-changed blob in the upper body, grown and feathered, then
tone-matched to the source along its rim so no seam shows when it is drawn
over the base sprite. Output is a same-size RGBA image, transparent except for
the patch, so the game can overlay it at the sprite's own origin.
"""
import argparse
import sys

import cv2
import numpy as np
from PIL import Image


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("source")
    ap.add_argument("edited")
    ap.add_argument("matted")
    ap.add_argument("out")
    ap.add_argument("--region", default="eyes", choices=["eyes", "mouth"])
    ap.add_argument("--debug", default="")
    a = ap.parse_args()

    src = cv2.imread(a.source, cv2.IMREAD_COLOR).astype(np.float32)
    edt = cv2.imread(a.edited, cv2.IMREAD_COLOR)
    if edt.shape[:2] != src.shape[:2]:
        edt = cv2.resize(edt, (src.shape[1], src.shape[0]), interpolation=cv2.INTER_AREA)
    edt = edt.astype(np.float32)
    matte = np.array(Image.open(a.matted).convert("RGBA"))[:, :, 3].astype(np.float32) / 255.0
    h, w = matte.shape

    # register the edit onto the source (the model sometimes nudges by a pixel or two)
    g1 = cv2.cvtColor(src.astype(np.uint8), cv2.COLOR_BGR2GRAY).astype(np.float32)
    g2 = cv2.cvtColor(edt.astype(np.uint8), cv2.COLOR_BGR2GRAY).astype(np.float32)
    (dx, dy), _ = cv2.phaseCorrelate(g1, g2)
    if abs(dx) > 0.3 or abs(dy) > 0.3:
        m = np.float32([[1, 0, -dx], [0, 1, -dy]])
        edt = cv2.warpAffine(edt, m, (w, h), borderMode=cv2.BORDER_REPLICATE)

    # blurred difference so thin re-drawn line art does not count, real changes do
    diff = np.abs(cv2.GaussianBlur(src, (0, 0), 3) - cv2.GaussianBlur(edt, (0, 0), 3)).sum(2)
    strong = (diff > 60).astype(np.uint8)
    # drop speckles (re-drawn line art) before joining blobs
    n0, lab0, st0, _ = cv2.connectedComponentsWithStats(strong, 8)
    small = np.where(st0[:, cv2.CC_STAT_AREA] < 120)[0]
    strong[np.isin(lab0, small)] = 0

    # search window: the head region of the body silhouette
    ys, xs = np.where(matte > 0.5)
    top = ys.min()
    body_h = ys.max() - top
    win = np.zeros_like(strong)
    if a.region == "eyes":
        win[top: top + int(body_h * 0.42), :] = 1
    else:
        win[top: top + int(body_h * 0.5), :] = 1
    strong &= win
    strong = cv2.morphologyEx(strong, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))

    n, lab, stats, _ = cv2.connectedComponentsWithStats(strong, 8)
    if n <= 1:
        print("no changed region found", file=sys.stderr)
        return 2
    # eyes: keep the largest blob plus any blob of similar size at the same height (two eyes)
    order = sorted(range(1, n), key=lambda i: -stats[i, cv2.CC_STAT_AREA])
    main_i = order[0]
    keep = [main_i]
    cy = stats[main_i, cv2.CC_STAT_TOP] + stats[main_i, cv2.CC_STAT_HEIGHT] / 2
    for i in order[1:4]:
        ci = stats[i, cv2.CC_STAT_TOP] + stats[i, cv2.CC_STAT_HEIGHT] / 2
        if stats[i, cv2.CC_STAT_AREA] > stats[main_i, cv2.CC_STAT_AREA] * 0.25 and abs(ci - cy) < 90:
            keep.append(i)
    region = np.isin(lab, keep).astype(np.uint8)
    region = cv2.dilate(region, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41)))
    area = int(region.sum())
    if area > h * w * 0.08:
        print(f"changed region too large ({area} px) - edit moved more than the face", file=sys.stderr)
        return 3

    alpha = cv2.GaussianBlur(region.astype(np.float32), (0, 0), 7)
    alpha = np.clip(alpha * 1.4, 0, 1) * matte

    # tone-match: average colour offset on the rim of the patch
    rim = (alpha > 0.05) & (alpha < 0.5)
    if rim.sum() > 50:
        off = (src[rim] - edt[rim]).mean(0)
        edt = np.clip(edt + off, 0, 255)

    rgb = cv2.cvtColor(edt.astype(np.uint8), cv2.COLOR_BGR2RGB)
    out = np.dstack([rgb, (alpha * 255).astype(np.uint8)])
    Image.fromarray(out, "RGBA").save(a.out, "WEBP", quality=92, alpha_quality=100, method=5)

    if a.debug:
        y0, y1 = np.where(region.any(1))[0][[0, -1]]
        x0, x1 = np.where(region.any(0))[0][[0, -1]]
        pad = 60
        y0, y1, x0, x1 = max(0, y0 - pad), min(h, y1 + pad), max(0, x0 - pad), min(w, x1 + pad)
        base = src[y0:y1, x0:x1]
        comp = base * (1 - alpha[y0:y1, x0:x1, None]) + edt[y0:y1, x0:x1] * alpha[y0:y1, x0:x1, None]
        cv2.imwrite(a.debug, np.hstack([base, comp]).astype(np.uint8))
    print(f"ok shift=({dx:.2f},{dy:.2f}) blobs={len(keep)} area={area}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
