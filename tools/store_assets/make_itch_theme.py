"""itch.io theme images: banner (960x260 at 2x) and embed background (1600x900).
Artwork is only scaled/cropped."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import sys
ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/itch")
art = Image.open(ROOT / "assets/bg/bg_title.webp").convert("RGB")
logo0 = Image.open(ROOT / "tools/store_assets/logo_white_master.png").convert("RGBA")
logo0 = logo0.crop(logo0.getbbox())
mono = ImageFont.truetype(str(ROOT / "assets/fonts/AnonymousPro-Regular.ttf"), 24)
ice = (198, 226, 236)

def put_logo(im, x, y, w, sub=True):
    lg = logo0.resize((w, round(logo0.height * w / logo0.width)), Image.LANCZOS)
    im.alpha_composite(lg, (x, y))
    if sub:
        d = ImageDraw.Draw(im)
        yy = y + lg.height + 22
        d.line((x + 2, yy, x + w, yy), fill=(*ice, 120), width=2)
        d.text((x + 2, yy + 14), "A YANDERE VISUAL NOVEL", font=mono, fill=(*ice, 235))

# banner 1920x520: a band across his eyes
b = art.crop((0, 290, 1920, 810)).convert("RGBA")
put_logo(b, 90, 70, 480)
b.convert("RGB").save(OUT / "banner_1920x520.png")

# embed background 1600x900: the title art, logo top-left (the Run button sits in the middle)
e = art.resize((1600, 900), Image.LANCZOS).convert("RGBA")
put_logo(e, 70, 70, 400)
e.convert("RGB").save(OUT / "embed_bg_1600x900.png")
print("ok")
