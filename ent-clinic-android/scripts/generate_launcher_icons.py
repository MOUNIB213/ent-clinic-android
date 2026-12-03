#!/usr/bin/env python3
"""Generate ENT Clinic launcher icons (ear + sound waves on a blue->green
gradient) with PIL. Run from the project root:

    python3 scripts/generate_launcher_icons.py

Outputs android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/
ic_launcher.png (48/72/96/144/192 px). The motif mirrors the in-app
CustomPainter logo in lib/core/widgets/clinic_logo.dart.
"""
import os
from PIL import Image, ImageDraw

BLUE = (30, 136, 229)   # #1E88E5
GREEN = (67, 160, 71)   # #43A047
WHITE = (255, 255, 255)

SIZES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}


def gradient(size: int) -> Image.Image:
    """Diagonal blue -> green gradient."""
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * size)
            r = int(BLUE[0] + (GREEN[0] - BLUE[0]) * t)
            g = int(BLUE[1] + (GREEN[1] - BLUE[1]) * t)
            b = int(BLUE[2] + (GREEN[2] - BLUE[2]) * t)
            px[x, y] = (r, g, b)
    return img


def draw_motif(draw: ImageDraw.ImageDraw, s: int) -> None:
    cx, cy = s * 0.44, s * 0.50
    # Outer ear: a "C" opening to the right.
    r = s * 0.26
    draw.arc(
        [cx - r, cy - r, cx + r, cy + r],
        start=-112, end=124, fill=WHITE, width=max(2, int(s * 0.055)),
    )
    # Inner ear canal hook.
    r2 = s * 0.13
    draw.arc(
        [cx + s * 0.02 - r2, cy + s * 0.03 - r2,
         cx + s * 0.02 + r2, cy + s * 0.03 + r2],
        start=-81, end=108, fill=WHITE, width=max(2, int(s * 0.05)),
    )
    # Earlobe dot.
    dr = s * 0.035
    draw.ellipse(
        [cx - s * 0.02 - dr, cy + s * 0.27 - dr,
         cx - s * 0.02 + dr, cy + s * 0.27 + dr],
        fill=WHITE,
    )
    # Sound waves radiating to the right.
    wx, wy = cx + s * 0.06, cy
    for i in range(3):
        wr = s * (0.32 + i * 0.09)
        draw.arc(
            [wx - wr, wy - wr, wx + wr, wy + wr],
            start=-76, end=76, fill=WHITE, width=max(2, int(s * 0.045)),
        )


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    base = gradient(192)
    draw = ImageDraw.Draw(base)
    draw_motif(draw, 192)
    for density, size in SIZES.items():
        icon = base.resize((size, size), Image.LANCZOS)
        out_dir = os.path.join(
            root, "android", "app", "src", "main", "res",
            f"mipmap-{density}",
        )
        os.makedirs(out_dir, exist_ok=True)
        out = os.path.join(out_dir, "ic_launcher.png")
        icon.save(out, "PNG")
        print(f"wrote {out} ({size}x{size})")


if __name__ == "__main__":
    main()
