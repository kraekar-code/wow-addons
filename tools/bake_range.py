"""Bake the range mark: python3 tools/bake_range.py Shiftwheel

Writes Shiftwheel/Media/swirl.tga (one still picture) and swirl_spin.tga (32 frames,
8 by 4, one full turn). White with a dark edge, tinted in the game.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out, CELL, SS, FRAMES, COLUMNS = sys.argv[1], 128, 4, 32, 8


def wind(turn, edge):
    """The four bands of the funnel, open at one end that travels around."""
    n = CELL * SS
    image = Image.new("L", (n, n))
    draw = ImageDraw.Draw(image)
    s = n * 0.6
    for i in range(4):
        q = turn + i * 0.9
        x, y, w = n / 2 + np.sin(q) * s * 0.06, n / 2 + s * (-0.5 + i * 0.32), s * (1 - 0.22 * i) * 0.62
        a = np.linspace(q, q + 5.0, 140)
        # Thicker in front than behind, and pointed at both ends.
        taper = np.clip(np.minimum(a - q, q + 5.0 - a) / 0.9, 0, 1) ** 0.6
        radius = s * (0.055 * (0.8 + 0.3 * np.sin(a)) * taper + edge)
        for px, py, r in zip(x + w * np.cos(a), y + w * 0.3 * np.sin(a), radius):
            draw.ellipse((px - r, py - r, px + r, py + r), fill=255)
    return image


def frame(turn):
    small = lambda im: np.asarray(im.resize((CELL, CELL), Image.BOX)) / 255
    line, edge = small(wind(turn, 0)), small(wind(turn, 0.038))
    glow = small(wind(turn, 0.03).filter(ImageFilter.GaussianBlur(CELL * SS * 0.035))) * 0.55
    alpha = np.maximum(line, np.maximum(edge * 0.8, glow))
    # Bright on the line, dark on its edge, bright again in the glow outside.
    value = np.maximum(line, np.where(edge > 0.02, 0.1 * edge + (1 - edge), 1.0))
    a, v = [(np.clip(c, 0, 1) * 255).round().astype("uint8") for c in (alpha, value)]
    return np.dstack([v, v, v, a])


frames = [frame(2 * np.pi * i / FRAMES) for i in range(FRAMES)]
sheet = np.vstack([np.hstack(frames[r:r + COLUMNS]) for r in range(0, FRAMES, COLUMNS)])
Image.fromarray(frames[18]).save(f"{out}/Media/swirl.tga")
Image.fromarray(sheet).save(f"{out}/Media/swirl_spin.tga")
