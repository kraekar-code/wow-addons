"""Bake the Shiftwheel textures: python3 tools/bake.py ART_DIR OUT_DIR [png]

ART_DIR holds square pictures named human, bear, cat, moonkin and travel (.jpg).
Every texture is a full disc, so the game only has to rotate it around its center.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

art_dir, out_dir = sys.argv[1:3]
ext = "png" if "png" in sys.argv[3:] else "tga"
SIZE, SS = 512, 2
N = SIZE * SS
R = N / 2 - 4
HUB = R * 0.17
FORMS = ["human", "bear", "cat", "moonkin", "travel"]
# Point of each picture to center in its portion, and picture size in disc radii.
FOCUS = {
    "human": (0.60, 0.40, 1.50), "bear": (0.60, 0.42, 1.45), "cat": (0.63, 0.45, 1.45),
    "moonkin": (0.50, 0.44, 1.50), "travel": (0.57, 0.42, 1.55),
}
GOLD = np.array([201, 170, 113]) / 255

y, x = np.mgrid[:N, :N] + 0.5 - N / 2
r = np.hypot(x, y)
smooth = lambda v: np.clip(v + 0.5, 0, 1)


def save(name, rgb, alpha):
    a = np.clip(alpha, 0, 1)
    # Resize premultiplied, so edges do not pick up a dark fringe.
    im = np.dstack([np.clip(rgb, 0, 1) * a[..., None], a])
    ch = [np.asarray(Image.fromarray(im[..., i].astype("float32")).resize((SIZE, SIZE), Image.LANCZOS)) for i in range(4)]
    a = np.clip(ch[3], 0, 1)
    out = np.dstack([np.clip(c / np.maximum(a, 1e-3), 0, 1) for c in ch[:3]] + [a])
    Image.fromarray((out * 255).round().astype("uint8"), "RGBA").save(f"{out_dir}/{name}.{ext}")


def sector(center):
    """Signed distance in pixels to the inside of the 72 degree sector."""
    th = np.radians((np.degrees(np.arctan2(-y, x)) - center + 180) % 360 - 180)
    edge = r * np.sin(np.clip(np.radians(36) - np.abs(th), -np.pi / 2, np.pi / 2))
    return np.minimum(np.minimum(edge, R - r), r - HUB)


def place(form, base, turn, blur):
    """Picture upright (mirrored on the right side), then turned with the disc."""
    u, v, zoom = FOCUS[form]
    im = Image.open(f"{art_dir}/{form}.jpg").convert("RGB")
    side = int(R * zoom)
    im = im.resize((side, side), Image.LANCZOS)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(R * 0.012))
    canvas = Image.new("RGB", (N, N))
    canvas.paste(im, (int(N / 2 + R * 0.66 - u * side), int(N / 2 - v * side)))
    if base:
        canvas = canvas.transpose(Image.FLIP_LEFT_RIGHT)
    return np.asarray(canvas.rotate(turn, Image.BICUBIC)) / 255.0


for side, base in (("left", 0), ("right", 180)):
    rgb = np.zeros((N, N, 3)) + np.array([13, 18, 24]) / 255
    for i, form in enumerate(FORMS):
        turn = -72 * i if base == 0 else 72 * i
        d = sector(base + turn)
        m = smooth(d - 3)[..., None]
        pic = place(form, base, turn, True)
        gray = pic.mean(2, keepdims=True)
        rgb = rgb * (1 - m) + (pic * 0.6 + gray * 0.4) * 0.6 * m
        save(f"{form}_{side}", place(form, base, turn, False), smooth(d - 3))
    for radius, width in ((R - 3, 3.5), (HUB, 3)):
        k = smooth(width - np.abs(r - radius))[..., None]
        rgb = rgb * (1 - k) + GOLD * k
    save(f"disc_{side}", rgb, smooth(R - r))
    d = sector(base)
    line = smooth(5 - np.abs(d - 4)) + np.exp(-np.maximum(d, 0) / 13) * (d > 0) * 0.55
    save(f"frame_{side}", np.ones((N, N, 3)), line)

if ext == "tga":
    c = np.hypot(*(np.mgrid[:N, :N] + 0.5 - N / 2))
    save("dot", np.ones((N, N, 3)), smooth(N / 2 - 8 - c))
    Image.open(f"{out_dir}/dot.tga").resize((64, 64), Image.LANCZOS).save(f"{out_dir}/dot.tga")
    Image.open(f"{art_dir}/moonkin.jpg").convert("RGBA").resize((64, 64), Image.LANCZOS).save(f"{out_dir}/icon.tga")
