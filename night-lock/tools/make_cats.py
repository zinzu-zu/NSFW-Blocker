#!/usr/bin/env python3
"""Draws the cat pictures Night Lock shows in its windows (share/art/*.png).

Run it again after changing a drawing: python3 tools/make_cats.py
Needs Pillow. The Mac never runs this; it only uses the finished pictures.
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

S = 1024  # drawn at this size, saved at half for smooth edges
OUT = Path(__file__).resolve().parent.parent / "share" / "art"

Color = tuple[int, int, int]


def gradient(top: Color, bottom: Color) -> Image.Image:
    img = Image.new("RGB", (S, S))
    d = ImageDraw.Draw(img)
    for y in range(S):
        t = y / (S - 1)
        d.line([(0, y), (S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return img


def rounded_mask() -> Image.Image:
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle([40, 40, S - 40, S - 40], radius=200, fill=255)
    return m


def stars(d: ImageDraw.ImageDraw, pts: list[tuple[int, int, int]]) -> None:
    for x, y, r in pts:
        d.polygon([(x, y - r), (x + r // 3, y - r // 3), (x + r, y), (x + r // 3, y + r // 3),
                   (x, y + r), (x - r // 3, y + r // 3), (x - r, y), (x - r // 3, y - r // 3)],
                  fill=(255, 241, 186))


def moon(d: ImageDraw.ImageDraw, cx: int, cy: int, r: int, bg: Color) -> None:
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 236, 160))
    d.ellipse([cx - r + r // 2, cy - r - r // 6, cx + r + r // 2, cy + r - r // 6], fill=bg)


def cat(d: ImageDraw.ImageDraw, fur: Color, eyes: str, mouth: str, cap: bool = False,
        cy: int = 600) -> None:
    cx = S // 2
    dark = tuple(max(0, c - 70) for c in fur)
    pink = (255, 170, 185)
    # body peeking under the head
    d.ellipse([cx - 300, cy + 150, cx + 300, cy + 560], fill=fur)
    d.ellipse([cx - 120, cy + 260, cx + 120, cy + 520], fill=(255, 246, 236))
    # ears
    for side in (-1, 1):
        ex = cx + side * 190
        d.polygon([(ex - 120, cy - 150), (ex + side * 40, cy - 390), (ex + 120, cy - 150)], fill=fur)
        d.polygon([(ex - 65, cy - 165), (ex + side * 30, cy - 315), (ex + 65, cy - 165)], fill=pink)
    # head
    d.ellipse([cx - 320, cy - 270, cx + 320, cy + 250], fill=fur)
    # forehead stripes
    for dx in (-60, 0, 60):
        d.rounded_rectangle([cx + dx - 14, cy - 262, cx + dx + 14, cy - 170], radius=14, fill=dark)
    # muzzle
    d.ellipse([cx - 150, cy + 10, cx + 150, cy + 200], fill=(255, 246, 236))
    # cheeks
    for side in (-1, 1):
        x = cx + side * 205
        d.ellipse([x - 55, cy + 40, x + 55, cy + 100], fill=(255, 160, 170))
    # eyes
    for side in (-1, 1):
        x, y = cx + side * 130, cy - 40
        if eyes == "open":
            d.ellipse([x - 62, y - 70, x + 62, y + 70], fill=(45, 38, 60))
            d.ellipse([x - 32, y - 50, x + 4, y - 14], fill="white")
            d.ellipse([x + 14, y + 12, x + 32, y + 30], fill="white")
        elif eyes == "big":
            d.ellipse([x - 78, y - 85, x + 78, y + 85], fill=(45, 38, 60))
            d.ellipse([x - 44, y - 62, x + 8, y - 10], fill="white")
            d.ellipse([x + 16, y + 14, x + 42, y + 40], fill="white")
        else:  # closed, sleepy curves
            d.arc([x - 60, y - 40, x + 60, y + 50], start=20, end=160, fill=(45, 38, 60), width=16)
    # nose
    d.polygon([(cx - 30, cy + 40), (cx + 30, cy + 40), (cx, cy + 72)], fill=(240, 120, 140))
    # mouth
    if mouth == "smile":
        for side in (-1, 1):
            d.arc([cx + (side - 1) * 40 + (40 if side == 1 else 0), cy + 50,
                   cx + (side + 1) * 40 - (40 if side == -1 else 0), cy + 130],
                  start=10, end=170, fill=(70, 50, 60), width=10)
    elif mouth == "yawn":
        d.ellipse([cx - 50, cy + 80, cx + 50, cy + 190], fill=(120, 40, 60))
        d.ellipse([cx - 30, cy + 140, cx + 30, cy + 185], fill=pink)
    else:  # small "o"
        d.ellipse([cx - 22, cy + 90, cx + 22, cy + 140], fill=(120, 40, 60))
    # whiskers
    for side in (-1, 1):
        for k, dy in enumerate((-20, 15, 50)):
            d.line([(cx + side * 160, cy + 80 + dy // 2), (cx + side * 330, cy + 60 + dy + k * 6)],
                   fill=(90, 70, 80), width=7)
    # paws
    for side in (-1, 1):
        x = cx + side * 150
        d.ellipse([x - 85, cy + 400, x + 85, cy + 500], fill=fur)
        for t in (-35, 0, 35):
            d.line([(x + t, cy + 420), (x + t, cy + 455)], fill=dark, width=6)
    if cap:  # a sleepy nightcap on one ear
        d.polygon([(cx - 280, cy - 210), (cx + 60, cy - 300), (cx - 330, cy - 520)], fill=(120, 150, 240))
        d.rounded_rectangle([cx - 300, cy - 250, cx + 80, cy - 190], radius=30, fill=(250, 250, 255))
        d.ellipse([cx - 380, cy - 580, cx - 280, cy - 480], fill=(250, 250, 255))


def zzz(d: ImageDraw.ImageDraw, x: int, y: int) -> None:
    for i, size in enumerate((70, 55, 42)):
        ox, oy = x + i * 80, y - i * 85
        d.line([(ox, oy), (ox + size, oy)], fill="white", width=14)
        d.line([(ox + size, oy), (ox, oy + size)], fill="white", width=14)
        d.line([(ox, oy + size), (ox + size, oy + size)], fill="white", width=14)


def sun(d: ImageDraw.ImageDraw, cx: int, cy: int) -> None:
    for k in range(12):
        a = k * math.pi / 6
        d.line([(cx + 120 * math.cos(a), cy + 120 * math.sin(a)),
                (cx + 170 * math.cos(a), cy + 170 * math.sin(a))], fill=(255, 210, 90), width=20)
    d.ellipse([cx - 95, cy - 95, cx + 95, cy + 95], fill=(255, 210, 90))


def finish(bg: Image.Image, name: str) -> None:
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(bg, (0, 0), rounded_mask())
    out = out.resize((512, 512), Image.LANCZOS)
    out.save(OUT / name)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    orange: Color = (247, 170, 90)
    grey: Color = (170, 170, 190)

    # 30 minutes before: a cat under the rising moon
    night: Color = (52, 64, 130)
    bg = gradient(night, (120, 110, 190))
    d = ImageDraw.Draw(bg)
    moon(d, 770, 210, 105, (62, 72, 138))
    stars(d, [(170, 170, 30), (300, 95, 18), (620, 120, 22), (110, 380, 16), (900, 420, 20)])
    cat(d, orange, "open", "smile")
    finish(bg, "cat-moon.png")

    # 5 minutes before: a yawning cat
    bg = gradient((90, 70, 150), (230, 150, 170))
    d = ImageDraw.Draw(bg)
    stars(d, [(160, 160, 26), (860, 150, 26), (760, 330, 16)])
    cat(d, grey, "closed", "yawn")
    finish(bg, "cat-yawn.png")

    # lock time: a sleeping cat in a nightcap
    bg = gradient((25, 30, 70), (70, 70, 140))
    d = ImageDraw.Draw(bg)
    moon(d, 180, 190, 90, (30, 35, 76))
    stars(d, [(420, 110, 18), (560, 200, 14), (930, 520, 18)])
    cat(d, orange, "closed", "o", cap=True)
    zzz(d, 690, 300)
    finish(bg, "cat-sleep.png")

    # turning the lock off: a cat with pleading eyes
    bg = gradient((255, 214, 170), (250, 160, 150))
    d = ImageDraw.Draw(bg)
    cat(d, grey, "big", "o")
    finish(bg, "cat-please.png")

    # morning / lock off: a happy cat in the sun
    bg = gradient((150, 210, 250), (255, 230, 170))
    d = ImageDraw.Draw(bg)
    sun(d, 780, 230)
    cat(d, orange, "open", "smile")
    finish(bg, "cat-sun.png")

    # the app's icon: same as lock time, with a soft glow
    img = Image.open(OUT / "cat-sleep.png")
    glow = img.filter(ImageFilter.GaussianBlur(2))
    Image.alpha_composite(glow, img).save(OUT / "icon.png")


if __name__ == "__main__":
    main()
