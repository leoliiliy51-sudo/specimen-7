#!/usr/bin/env python3
"""Build assets/ui/boot_splash.png (the loading screen) from the title art.

    python3 tools/asset_pipeline/make_splash.py

The author's portrait of No. 7 (assets/bg/bg_title.webp) fills the frame; the
title block, camera readout and the "LOADING OBSERVATION FEED" caption are
drawn on top. On the web the HTML progress bar sits under the caption
(bottom 12% of the page, centred; see export_presets.cfg html/head_include).
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / "assets/fonts"
W, H = 1920, 1080

TEAL = (84, 235, 189)
ICE = (158, 220, 238)
IVORY = (232, 243, 248)
RED = (232, 72, 72)


def font(name: str, size: int, wght: int | None = None) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), size)
    if wght is not None:
        try:
            f.set_variation_by_axes([wght])
        except Exception:
            pass
    return f


def spaced(d: ImageDraw.ImageDraw, xy, text, f, fill, spacing):
    x, y = xy
    for ch in text:
        d.text((x, y), ch, font=f, fill=fill)
        x += d.textlength(ch, font=f) + spacing
    return x


def main() -> None:
    bg = Image.open(ROOT / "assets/bg/bg_title.webp").convert("RGB").resize((W, H))
    img = bg.convert("RGBA")

    # legibility: darken the left, the bottom edge, a soft magenta bloom over the eyes
    shade = Image.new("RGBA", (W, H))
    sd = ImageDraw.Draw(shade)
    for x in range(1250):
        t = x / 1250
        a = int(255 * (0.86 * (1 - t) ** 1.2))
        sd.line([(x, 0), (x, H)], fill=(3, 5, 7, a))
    for y in range(260):
        sd.line([(0, H - 260 + y), (W, H - 260 + y)], fill=(3, 5, 7, int(180 * y / 260)))
    img = Image.alpha_composite(img, shade)
    glow = Image.new("RGBA", (W, H))
    ImageDraw.Draw(glow).ellipse((1120, 430, 1730, 690), fill=(255, 70, 200, 60))
    img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(70)))

    # camera scanlines + faint grid
    over = Image.new("RGBA", (W, H))
    od = ImageDraw.Draw(over)
    for y in range(0, H, 4):
        od.line([(0, y), (W, y)], fill=(*ICE, 7))
    for x in range(820, W, 48):
        od.line([(x, 0), (x, H)], fill=(*ICE, 5))
    # corner brackets
    c = (*ICE, 150)
    for (x, y, sx, sy) in [(28, 28, 1, 1), (W - 28, 28, -1, 1), (28, H - 28, 1, -1), (W - 28, H - 28, -1, -1)]:
        od.line([(x, y), (x + 70 * sx, y)], fill=c, width=2)
        od.line([(x, y), (x, y + 70 * sy)], fill=c, width=2)
    img = Image.alpha_composite(img, over)

    d = ImageDraw.Draw(img)
    mono = font("AnonymousPro-Regular.ttf", 24)
    mono_s = font("AnonymousPro-Regular.ttf", 20)
    disp = font("DMSans-Variable.ttf", 22, 500)

    # REC readout (top right)
    d.ellipse((1262, 38, 1278, 54), fill=RED)
    d.text((1290, 32), "REC", font=mono, fill=RED)
    d.text((1356, 32), "CAM-07 · B2 OBSERVATION WARD", font=mono, fill=(*ICE, 230))
    d.text((1290, 64), "2XXX.10.03  23:40:12", font=mono_s, fill=(*ICE, 170))

    # reticle over the face
    cx, cy, r = 1425, 560, 300
    for a0 in (20, 110, 200, 290):
        d.arc((cx - r, cy - r, cx + r, cy + r), a0, a0 + 50, fill=(*ICE, 120), width=2)
    d.text((cx + r - 120, cy - r + 6), "ZOOM ×4.0", font=mono_s, fill=(*ICE, 160))
    d.text((cx - r + 10, cy + r - 34), "TRACKING · SUBJECT-07", font=mono_s, fill=(*TEAL, 150))

    # title block (left)
    x0 = 150
    spaced(d, (x0, 312), "ASHFORD INSTITUTE OF LIFE SCIENCES  ·  2XXX", disp, (*ICE, 220), 7)
    # the author's hand-lettered logo (tools/store_assets/logo_white_master.png), with a soft shadow
    logo = Image.open(ROOT / "tools/store_assets/logo_white_master.png").convert("RGBA")
    lw = 500
    logo = logo.resize((lw, round(logo.height * lw / logo.width)), Image.LANCZOS)
    ly = 352
    shadow = Image.new("RGBA", (W, H))
    sh = Image.new("RGBA", logo.size, (0, 0, 0, 0))
    sh.putalpha(logo.getchannel("A").point(lambda v: v * 0.8))
    shadow.paste(sh, (x0 + 4, ly + 6), sh)
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(8)))
    layer = Image.new("RGBA", (W, H))
    layer.paste(logo, (x0 - 6, ly), logo)
    img = Image.alpha_composite(img, layer)
    d = ImageDraw.Draw(img)
    # measuring rule
    d.line([(x0, 668), (x0 + 820, 668)], fill=(*ICE, 160), width=1)
    for i in range(0, 821, 10):
        d.line([(x0 + i, 668), (x0 + i, 662 if i % 50 else 656)], fill=(*ICE, 140), width=1)
    d.rectangle((x0 + 812, 664, x0 + 822, 674), fill=TEAL)
    en = font("DMSans-Variable.ttf", 26, 500)
    spaced(d, (x0, 700), "OBSERVATION LOG  ·  B2 WARD", en, (*ICE, 220), 5)

    # loading caption, centred above the web progress bar (bottom 12%)
    cap = font("DMSans-Variable.ttf", 22, 500)
    text = "LOADING OBSERVATION FEED"
    sp = 6
    w = sum(d.textlength(ch, font=cap) + sp for ch in text) - sp
    spaced(d, ((W - w) / 2, 902), text, cap, (*ICE, 220), sp)

    out = ROOT / "assets/ui/boot_splash.png"
    # 256-colour palette with dithering: ~250 KB instead of ~770 KB. This image is the
    # first thing a web player downloads (the HTML loading screen), so smaller is faster.
    img.convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT,
                                dither=Image.Dither.FLOYDSTEINBERG).save(out, optimize=True)
    print("wrote", out)


if __name__ == "__main__":
    main()
