"""Builds docs/showcase.png: three app screenshots in phone frames on a
brand background with a headline. Local only (Pillow), no network.

    python tool/make_showcase.py docs/screenshots/01_store.png docs/screenshots/02_scan.png docs/screenshots/04_bench_done.png

Screenshots come from the emulator:
    adb exec-out screencap -p > docs/screenshots/01_store.png
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

TEAL = (14, 154, 167)
TEAL_DARK = (8, 104, 113)
YELLOW = (255, 200, 61)
WHITE = (255, 255, 255)
INK = (19, 33, 43)

W, H = 2400, 1720
PHONE_W = 470
HEADLINE = "Count a shelf in seconds."
SUB = "On-device product counting for minimarkets - offline, private, with a CPU/GPU/NPU benchmark."
CAPTIONS = ["Store dashboard", "Live shelf scan", "Accelerator benchmark"]


def font(size, bold=False):
    candidates = (
        ["C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf", "DejaVuSans-Bold.ttf"]
        if bold
        else ["C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/arial.ttf", "DejaVuSans.ttf"]
    )
    for c in candidates:
        try:
            return ImageFont.truetype(c, size)
        except OSError:
            continue
    return ImageFont.load_default()


def background():
    img = Image.new("RGB", (W, H), TEAL)
    # Vertical gradient teal -> darker teal.
    px = img.load()
    for y in range(H):
        t = y / H
        col = tuple(int(TEAL[i] * (1 - t) + TEAL_DARK[i] * t) for i in range(3))
        for x in range(W):
            px[x, y] = col
    d = ImageDraw.Draw(img, "RGBA")
    # Soft brand shapes.
    d.ellipse((-300, 900, 700, 1900), fill=(255, 255, 255, 18))
    d.ellipse((1800, -400, 2800, 600), fill=(255, 200, 61, 40))
    d.rounded_rectangle((1950, 1150, 2350, 1550), radius=120, fill=(255, 255, 255, 14))
    return img


def phone(shot: Image.Image) -> Image.Image:
    """Wraps a screenshot in a rounded phone body with a soft shadow."""
    ratio = shot.height / shot.width
    sw = PHONE_W - 36
    sh = int(sw * ratio)
    shot = shot.convert("RGB").resize((sw, sh), Image.LANCZOS)
    bw, bh = PHONE_W, sh + 36
    m = 90  # margin so the blurred shadow is never clipped
    body = Image.new("RGBA", (bw + 2 * m, bh + 2 * m), (0, 0, 0, 0))
    shadow = Image.new("RGBA", body.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((m, m + 18, m + bw, m + 18 + bh), radius=76, fill=(0, 0, 0, 110))
    body = Image.alpha_composite(body, shadow.filter(ImageFilter.GaussianBlur(26)))
    d = ImageDraw.Draw(body)
    d.rounded_rectangle((m, m, m + bw, m + bh), radius=76, fill=(18, 22, 26, 255))
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), radius=60, fill=255)
    body.paste(shot, (m + 18, m + 18), mask)
    # Camera punch-hole.
    cx = m + bw // 2
    d.ellipse((cx - 9, m + 30, cx + 9, m + 48), fill=(10, 12, 14, 255))
    return body


def main(paths):
    if len(paths) != 3:
        sys.exit(__doc__)
    img = background().convert("RGBA")
    d = ImageDraw.Draw(img)
    d.text((140, 110), "StockLens", font=font(54, True), fill=YELLOW)
    d.text((140, 180), HEADLINE, font=font(96, True), fill=WHITE)
    d.text((144, 310), SUB, font=font(40), fill=(220, 240, 242))

    phones = [phone(Image.open(p)) for p in paths]
    gap = -20  # frames carry their own shadow margin
    total = sum(p.width for p in phones) + gap * (len(phones) - 1)
    x = (W - total) // 2
    top = 370
    for i, p in enumerate(phones):
        y = top + (0 if i == 1 else 50)  # middle phone slightly higher
        img.alpha_composite(p, (x, y))
        cap = CAPTIONS[i]
        cw = d.textlength(cap, font=font(34, True))
        pill_w = cw + 56
        px = x + (p.width - pill_w) / 2
        py = min(y + p.height - 70, H - 80)
        d.rounded_rectangle((px, py, px + pill_w, py + 58), radius=29, fill=YELLOW)
        d.text((px + 28, py + 8), cap, font=font(34, True), fill=INK)
        x += p.width + gap

    out = Path("docs/showcase.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(out, optimize=True)
    print(f"wrote {out} ({out.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main(sys.argv[1:])
