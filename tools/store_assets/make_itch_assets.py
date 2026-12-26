"""itch.io cover (630x500, saved at 2x) and five 1920x1080 screenshots.
The artwork is placed as drawn: scaled and cropped only, never retouched."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import shutil, sys

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/itch")
OUT.mkdir(parents=True, exist_ok=True)

W, H = 1260, 1000
bg = Image.open(ROOT / "assets/bg/bg_title.webp").convert("RGB")
s = H / bg.height
bg = bg.resize((round(bg.width * s), H), Image.LANCZOS)
cover = Image.new("RGB", (W, H))
cover.paste(bg, (W - bg.width, 0))
cover = cover.convert("RGBA")

logo = Image.open(ROOT / "tools/store_assets/logo_white_master.png").convert("RGBA")
logo = logo.crop(logo.getbbox())
lw = 470
logo = logo.resize((lw, round(logo.height * lw / logo.width)), Image.LANCZOS)
cover.alpha_composite(logo, (58, 70))

d = ImageDraw.Draw(cover)
def font(name, size, wght=None):
    f = ImageFont.truetype(str(ROOT / "assets/fonts" / name), size)
    if wght:
        try: f.set_variation_by_axes([wght])
        except Exception: pass
    return f
ice = (198, 226, 236)
mono = font("AnonymousPro-Regular.ttf", 26)
d.line((60, 70 + logo.height + 34, 60 + lw, 70 + logo.height + 34), fill=(*ice, 120), width=2)
d.text((60, 70 + logo.height + 52), "A YANDERE VISUAL NOVEL", font=mono, fill=(*ice, 235))
d.ellipse((60, H - 78, 76, H - 62), fill=(232, 64, 82))
d.text((90, H - 84), "CELL 07 · B2 OBSERVATION WARD", font=mono, fill=(*ice, 190))
cover = cover.convert("RGB")
cover.save(OUT / "cover_1260x1000.png")
cover.resize((630, 500), Image.LANCZOS).save(OUT / "cover_630x500.png")

shots = [
    ("/tmp/ss/title/f00000047.png", "1_title.png"),
    ("/tmp/ss/q1/f00000071.png", "2_three_months.png"),
    ("/tmp/ss/q1/f00000065.png", "3_questions.png"),
    ("/tmp/ss/q2/f00000014.png", "4_sing_for_me.png"),
    ("/tmp/ss/js/047_choice.png", "5_journal.png"),
]
for src, name in shots:
    Image.open(src).convert("RGB").save(OUT / name)
print(sorted(p.name for p in OUT.iterdir()))
