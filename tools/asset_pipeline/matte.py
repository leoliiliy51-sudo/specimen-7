#!/usr/bin/env python3
"""Flat-backdrop matte for generated VN sprites.

Sprites are generated on a flat neutral-gray backdrop. Every character has a
dark outline, so background regions can be found by flood-filling near-backdrop
pixels from the border, plus large *uniform* enclosed backdrop pockets (gaps
between an arm and the body). A soft alpha band is then computed at the edge
and the backdrop colour is un-mixed from semi-transparent pixels (defringe).

usage: matte.py IN.png OUT.png [--debug DEBUG.png]
"""
import argparse

import cv2
import numpy as np
from scipy import ndimage as ndi


def estimate_bg(img: np.ndarray) -> np.ndarray:
    h, w, _ = img.shape
    border = np.concatenate([img[0:4].reshape(-1, 3), img[h - 4:h].reshape(-1, 3),
                             img[:, 0:4].reshape(-1, 3), img[:, w - 4:w].reshape(-1, 3)])
    # The backdrop is a neutral mid-gray. When the character covers most of the
    # border (e.g. spread wings), a plain median would pick the character's
    # colour, so prefer the neutral-gray border pixels when there are enough.
    sat = border.max(axis=1) - border.min(axis=1)
    lum = border.mean(axis=1)
    gray = border[(sat < 12) & (lum > 95) & (lum < 165)]
    if len(gray) > 200:
        return np.median(gray, axis=0)
    return np.median(border, axis=0)


def matte(img: np.ndarray, t_low=14.0, t_high=70.0, pocket_min=900, pocket_std=4.0,
          t_glow=115.0, glow_reach=40):
    f = img.astype(np.float32)
    bg = estimate_bg(f)
    d = np.linalg.norm(f - bg[None, None, :], axis=2)

    near = d < t_low
    lab, n = ndi.label(near)
    h, w = near.shape
    edge_ids = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bgmask = np.isin(lab, list(edge_ids))

    # enclosed pockets of pure backdrop (big + very uniform)
    sizes = ndi.sum(np.ones_like(d), lab, index=np.arange(1, n + 1))
    for i, s in enumerate(sizes, start=1):
        if i in edge_ids or s < pocket_min:
            continue
        region = lab == i
        if f[region].std(axis=0).max() >= pocket_std or d[region].mean() >= t_low * 0.75:
            continue
        # a real see-through gap is enclosed by the character's dark outline;
        # flat gray costume parts (e.g. plate armour) are ringed by mid tones
        ring = ndi.binary_dilation(region, iterations=3) & ~region
        if np.percentile(f[ring].mean(axis=1), 20) < 60:
            bgmask |= region

    # absorb soft glow/haze painted onto the backdrop next to the silhouette:
    # grow the background through smooth, low-contrast pixels, stopping at the
    # dark outline and never more than `glow_reach` px from the clean backdrop
    lum = f.mean(axis=2)
    gx = cv2.Sobel(lum, cv2.CV_32F, 1, 0, ksize=3)
    gy = cv2.Sobel(lum, cv2.CV_32F, 0, 1, ksize=3)
    grad = np.hypot(gx, gy) / 8.0
    sat = f.max(axis=2) - f.min(axis=2)
    outline = ndi.binary_dilation(lum < 75, iterations=1)
    near_bg = ndi.distance_transform_edt(~bgmask) <= glow_reach
    glow_ok = (d < t_glow) & (grad < 9.0) & (sat < 22) & ~outline & near_bg
    bgmask = ndi.binary_propagation(bgmask, mask=glow_ok | bgmask)

    # soft alpha in a band around the background region
    dist_to_bg = ndi.distance_transform_edt(~bgmask)
    band = (dist_to_bg > 0) & (dist_to_bg <= 3.5)
    alpha = np.ones_like(d)
    alpha[bgmask] = 0.0
    a_band = np.clip((d - t_low) / (t_high - t_low), 0.0, 1.0)
    alpha[band] = np.maximum(a_band[band], np.clip((dist_to_bg[band] - 1.0) / 2.5, 0, 1))
    # light smoothing of the edge only
    blurred = cv2.GaussianBlur(alpha, (0, 0), 0.6)
    edge_zone = ndi.binary_dilation(band, iterations=1) | ndi.binary_dilation(bgmask, iterations=1) & ~bgmask
    alpha = np.where(edge_zone, blurred, alpha)
    alpha[bgmask & (dist_to_bg == 0)] = 0.0
    alpha = np.clip(alpha, 0, 1)

    # defringe: un-mix backdrop colour from partially transparent pixels
    a3 = alpha[..., None]
    safe = np.maximum(a3, 0.05)
    fg = (f - (1.0 - a3) * bg[None, None, :]) / safe
    fg = np.where(a3 > 0.98, f, fg)
    fg = np.clip(fg, 0, 255)

    rgba = np.dstack([fg, alpha * 255.0]).round().astype(np.uint8)
    return rgba, bgmask


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--debug")
    a = ap.parse_args()
    img = cv2.cvtColor(cv2.imread(a.src, cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB)
    rgba, bgmask = matte(img)
    cv2.imwrite(a.dst, cv2.cvtColor(rgba, cv2.COLOR_RGBA2BGRA))
    if a.debug:
        dbg = img.copy()
        dbg[bgmask] = (255, 0, 255)
        cv2.imwrite(a.debug, cv2.cvtColor(dbg, cv2.COLOR_RGB2BGR))


if __name__ == "__main__":
    main()
