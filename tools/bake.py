"""Bake the Shiftwheel textures: python3 tools/bake.py ART_DIR OUT_DIR

ART_DIR holds square pictures named after the forms below (.jpg).
Every texture is a full disc, so the game only has to rotate it around its center.
There is one set for each side of the screen, so the active picture is always upright.
"""
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageFilter

art_dir, out_dir = sys.argv[1:3]
SIZE, SS = 512, 2
N = SIZE * SS
R = N / 2 - 4
HUB = R * 0.17
FORMS = ["human", "bear", "cat", "moonkin", "travel"]
# Pictures that replace a form in its own portion.
VARIANTS = {"tree": "human", "aquatic": "travel", "flight": "travel"}
# Direction of the active portion, in degrees, for each side of the screen.
SIDES = {"left": 0, "right": 180, "top": -90, "bottom": 90}
# Point of each picture to center in its portion, and picture size in disc radii.
FOCUS = {
    "human": (0.60, 0.40, 1.50), "bear": (0.60, 0.42, 1.45), "cat": (0.63, 0.45, 1.45),
    "moonkin": (0.50, 0.44, 1.50), "travel": (0.57, 0.42, 1.55),
    "tree": (0.50, 0.44, 1.50), "aquatic": (0.55, 0.42, 1.50), "flight": (0.57, 0.42, 1.50),
}
GOLD = np.array([201, 170, 113]) / 255

y, x = np.mgrid[:N, :N] + 0.5 - N / 2
r = np.hypot(x, y)


def smooth(v):
    return np.clip(v + 0.5, 0, 1)


def save(name, rgb, alpha):
    a = np.clip(alpha, 0, 1)
    # Resize premultiplied, so edges do not pick up a dark fringe.
    im = np.dstack([np.clip(rgb, 0, 1) * a[..., None], a])
    ch = [np.asarray(Image.fromarray(im[..., i].astype("float32")).resize((SIZE, SIZE), Image.LANCZOS)) for i in range(4)]
    a = np.clip(ch[3], 0, 1)
    out = np.dstack([np.clip(c / np.maximum(a, 1e-3), 0, 1) for c in ch[:3]] + [a])
    Image.fromarray((out * 255).round().astype("uint8"), "RGBA").save(f"{out_dir}/{name}.tga")


def sector(center):
    """Signed distance in pixels to the inside of the 72 degree sector."""
    th = np.radians((np.degrees(np.arctan2(-y, x)) - center + 180) % 360 - 180)
    edge = r * np.sin(np.clip(np.radians(36) - np.abs(th), -np.pi / 2, np.pi / 2))
    return np.minimum(np.minimum(edge, R - r), r - HUB)


def place(form, base, turn, blur):
    """Picture upright in the active portion, then turned with the disc."""
    u, v, zoom = FOCUS[form]
    im = Image.open(f"{art_dir}/{form}.jpg").convert("RGB")
    side = int(R * zoom)
    im = im.resize((side, side), Image.LANCZOS)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(R * 0.012))
    if base == 180:
        im, u = im.transpose(Image.FLIP_LEFT_RIGHT), 1 - u
    cx = N / 2 + R * 0.66 * np.cos(np.radians(base))
    cy = N / 2 - R * 0.66 * np.sin(np.radians(base))
    canvas = Image.new("RGB", (N, N))
    canvas.paste(im, (int(cx - u * side), int(cy - v * side)))
    return np.asarray(canvas.rotate(turn, Image.BICUBIC)) / 255.0


def noise(rng, n, across, along):
    """Smooth noise in 0..1 with the given grain on each axis."""
    g = rng.random((max(2, int(n / across)), max(2, int(n / along)))).astype("float32")
    return np.asarray(Image.fromarray(g).resize((n, n), Image.BICUBIC))


def torn_mask():
    """Alpha of the floating half-disc, facing right: a torn, dry-brush cut that melts away."""
    rng, n = np.random.default_rng(11), SIZE
    d = (np.arange(n) + 0.5 - n / 2)[None, :] / (n / 2)
    cut = -0.17 + (noise(rng, n, 90, n) - 0.5) * 0.34 + (noise(rng, n, 26, n) - 0.5) * 0.18
    fibers = (noise(rng, n, 5, 80) - 0.5) * 0.30 + (noise(rng, n, 13, 150) - 0.5) * 0.26
    grain = (noise(rng, n, 4, 4) - 0.5) * 0.14
    body = np.clip((d - cut + fibers + grain) / 0.10, 0, 1)
    flecks = noise(rng, n, 7, 12) - 0.80 - np.clip(cut - d, 0, 1) * 0.42
    a = np.maximum(body, np.clip(flecks * 14, 0, 1) * 0.9)
    return a * np.clip((d + 0.72) / 0.35, 0, 1)


def bake(side):
    base = SIDES[side]
    rgb = np.zeros((N, N, 3)) + np.array([13, 18, 24]) / 255
    for i, form in enumerate(FORMS):
        turn = 72 * i if side == "right" else -72 * i
        d = sector(base + turn)
        m = smooth(d - 3)[..., None]
        pic = place(form, base, turn, True)
        gray = pic.mean(2, keepdims=True)
        rgb = rgb * (1 - m) + (pic * 0.6 + gray * 0.4) * 0.6 * m
        for name in [form] + [v for v, of in VARIANTS.items() if of == form]:
            save(f"{name}_{side}", place(name, base, turn, False), smooth(d - 3))
    for radius, width in ((R - 3, 3.5), (HUB, 3)):
        k = smooth(width - np.abs(r - radius))[..., None]
        rgb = rgb * (1 - k) + GOLD * k
    save(f"disc_{side}", rgb, smooth(R - r))
    d = sector(base)
    line = smooth(5 - np.abs(d - 4)) + np.exp(-np.maximum(d, 0) / 13) * (d > 0) * 0.55
    save(f"frame_{side}", np.ones((N, N, 3)), line)
    a = Image.fromarray((torn_mask() * 255).round().astype("uint8")).rotate(base, Image.BICUBIC)
    white = Image.new("L", a.size, 255)
    Image.merge("RGBA", (white, white, white, a)).save(f"{out_dir}/torn_{side}.tga")


if __name__ == "__main__":
    with Pool(4) as pool:
        pool.map(bake, SIDES)
    # Bar textures, tinted in the game. Gloss is lit from above. Neon has two
    # bright edges and a dark middle, so the text stays readable.
    t = np.linspace(0, 1, 32)[:, None] * np.ones((1, 32))
    edge = np.minimum(t, 1 - t)
    for name, light in {
        "gloss": np.where(t < 0.45, 1 - t * 0.35, 0.80 - (t - 0.45) * 0.45),
        "neon": np.where(edge < 0.09, 1, 0.20 + 0.55 * np.exp(-(edge - 0.09) / 0.12)),
    }.items():
        gray = Image.fromarray((light * 255).round().astype("uint8"))
        Image.merge("RGB", (gray, gray, gray)).convert("RGBA").save(f"{out_dir}/bar_{name}.tga")
    # Halo of the active bar: 8 pixels of falloff around an empty middle.
    p = np.abs(np.arange(64) - 31.5) - 24
    q = np.hypot(np.maximum(p, 0)[:, None], np.maximum(p, 0)[None, :])
    halo = np.clip(1 - q / 8, 0, 1) ** 2 * (np.maximum(p[:, None], p[None, :]) > 0)
    a = Image.fromarray((halo * 255).round().astype("uint8"))
    white = Image.new("L", a.size, 255)
    Image.merge("RGBA", (white, white, white, a)).save(f"{out_dir}/halo.tga")
    Image.open(f"{art_dir}/moonkin.jpg").convert("RGBA").resize((64, 64), Image.LANCZOS).save(f"{out_dir}/icon.tga")
