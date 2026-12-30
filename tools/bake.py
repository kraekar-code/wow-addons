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


def save_glow(name, alpha, size=SIZE, light=None):
    """White, or gray where light (0..1) is given, so a solid effect keeps its shading when tinted."""
    a = Image.fromarray((np.clip(alpha, 0, 1) * 255).round().astype("uint8")).resize((size, size), Image.LANCZOS)
    gray = Image.new("L", a.size, 255)
    if light is not None:
        gray = Image.fromarray((np.clip(light, 0, 1) * 255).round().astype("uint8")).resize((size, size), Image.LANCZOS)
    Image.merge("RGBA", (gray, gray, gray, a)).save(f"{out_dir}/{name}.tga")


def polar_noise(rng, rings, spokes, rr, th):
    """Smooth noise that closes on itself around the circle. rr and th are in 0..1."""
    g = rng.random((rings, spokes))
    v, u = np.clip(rr, 0, 1) * (rings - 1), (th % 1) * spokes
    i, j = np.floor(v).astype(int), np.floor(u).astype(int)
    f, h = v - i, u - j
    f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h)
    i2, j, j2 = np.minimum(i + 1, rings - 1), j % spokes, (j + 1) % spokes
    return (g[i, j] * (1 - h) + g[i, j2] * h) * (1 - f) + (g[i2, j] * (1 - h) + g[i2, j2] * h) * f


def picture_ring(name, center, source, band, rim, gap, gamma=1, speck=1):
    """Bends the ring in art/NAME_ring.jpg to another band. Black around it becomes transparent.

    source is the ring's radii in the picture, band its radii on the wheel, where
    the rim is 1, and rim where that falls in the texture. gap is the widest dark
    line, in pixels, that stays solid. A gamma under 1 brightens the picture. Spots
    smaller than speck are removed.
    """
    image = Image.open(f"{art_dir}/{name}_ring.jpg").convert("RGB")
    lit = image.convert("L").point(lambda v: 255 if v > 11 else 0)
    solid = lit.filter(ImageFilter.MaxFilter(gap)).filter(ImageFilter.MinFilter(gap - 4))
    solid = solid.filter(ImageFilter.MinFilter(speck)).filter(ImageFilter.MaxFilter(speck))
    pixels = np.dstack([np.asarray(image), np.asarray(solid.filter(ImageFilter.GaussianBlur(1)))]).astype(float)
    u = r / (N / 2) / rim
    far = source[0] + (u - band[0]) / (band[1] - band[0]) * (source[1] - source[0])
    sx = np.clip(center[0] + far * x / r, 0, 1022)
    sy = np.clip(center[1] + far * y / r, 0, 1022)
    i, j = sy.astype(int), sx.astype(int)
    f, h = (sy - i)[..., None], (sx - j)[..., None]
    out = (pixels[i, j] * (1 - h) + pixels[i, j + 1] * h) * (1 - f) + (pixels[i + 1, j] * (1 - h) + pixels[i + 1, j + 1] * h) * f
    out[..., :3] = 255 * (out[..., :3] / 255) ** gamma
    out[..., 3] *= np.clip((u - 0.955) / 0.012, 0, 1) * (r < N / 2)
    Image.fromarray(out.round().astype("uint8"), "RGBA").resize((SIZE, SIZE), Image.LANCZOS).save(f"{out_dir}/{name}.tga")


def glow_textures():
    """Light effects, tinted and added to the screen in the game."""
    rng = np.random.default_rng(4)
    q = r / (N / 2)
    th = np.arctan2(y, x) / (2 * np.pi) + 0.5
    fade = np.clip((1 - q) / 0.12, 0, 1)
    # Flames start at the rim of the wheel, at 1 / 1.6 of the texture, and lean with the turn.
    d = np.maximum(q - 0.612, 0) / 0.388
    lean = th + d * 0.10
    tongue = 0.6 * polar_noise(rng, 5, 26, d, lean) + 0.4 * polar_noise(rng, 9, 70, d, lean + d * 0.05)
    reach = 0.10 + 0.95 * np.clip(tongue - 0.22, 0, 1) ** 1.3
    flames = np.exp(-(d / reach) ** 1.5) * (0.55 + 0.45 * tongue) + 0.6 * np.exp(-d / 0.05)
    save_glow("flames", flames * smooth((q - 0.60) * 60) * fade)
    save_glow("ring", np.exp(-(((q - 0.9) / 0.012) ** 2)) + 0.45 * np.exp(-np.abs(q - 0.9) / 0.035) * np.clip((1 - q) / 0.05, 0, 1))
    arcs = polar_noise(rng, 60, 5, q, th) * polar_noise(rng, 24, 9, q, th)
    save_glow("streaks", np.clip(arcs * 2.6 - 0.75, 0, 1) * smooth((q - 0.2) * 40) * smooth((0.97 - q) * 60) * (0.35 + 0.65 * q))
    # Emblems of the hub, which is at 0.26 of these textures.
    rays = np.abs(np.cos(th * np.pi * 12)) ** 14 * np.exp(-np.maximum(q - 0.26, 0) / 0.26)
    rays += np.abs(np.sin(th * np.pi * 12)) ** 22 * np.exp(-np.maximum(q - 0.26, 0) / 0.13)
    core = smooth((0.235 - q) * 60)
    save_glow("sun", (core + (1 - core) * (0.9 * rays + 0.55 * np.exp(-np.maximum(q - 0.24, 0) / 0.09))) * fade, 256)
    craters = polar_noise(rng, 7, 9, q / 0.24, th)
    halo = 0.5 * np.exp(-np.maximum(q - 0.24, 0) / 0.10) + 0.8 * np.exp(-(((q - 0.50) / 0.012) ** 2)) + 0.4 * np.exp(-(((q - 0.66) / 0.01) ** 2))
    stars = np.exp(-(((q - 0.58) / 0.03) ** 2)) * np.abs(np.cos(th * np.pi * 9)) ** 500
    save_glow("moon", (core * (0.62 + 0.38 * smooth((craters - 0.45) * 5)) + (1 - core) * np.maximum(halo, stars)) * fade, 256)
    # Arrow of the options window, pointing up.
    save_glow("arrow", smooth((np.minimum(0.62 - y / (N / 2), (y / (N / 2) + 0.62) * 0.55 - np.abs(x / (N / 2)) * 0.9)) * 30), 32)
    # Defensives each have their own band, so they can show together and with the flames.
    # Barkskin replaces the rim and grows outward, never over the pictures.
    # Survival Instincts goes around it.
    picture_ring("bark", (501, 505), (300, 500), (0.965, 1.25), 1 / 1.34, 7, 0.9)
    picture_ring("chain", (512, 510), (352, 507), (0.985, 1.27), 1 / 1.3, 9, 0.75, 13)
    u = q / 0.9
    # Frenzied Regeneration: three soft arms that flow out of the hub.
    arm = (th * 3 + 0.75 * np.log(np.maximum(u, 0.05))) % 1 - 0.5
    flow = np.exp(-((arm / 0.21) ** 2))
    solid = smooth((flow - 0.36) * 6) * smooth((u - 0.175) * 60) * smooth((0.55 - u) * 30)
    shade = 0.12 + 0.88 * smooth((flow - 0.52) * 7) * (0.55 + 0.45 * flow ** 2 + 0.25 * (polar_noise(rng, 14, 60, u, th) - 0.5))
    save_glow("regen", solid, light=shade)


if __name__ == "__main__":
    with Pool(4) as pool:
        pool.map(bake, SIDES)
    # Bar textures, tinted in the game. Gloss is lit from above. Neon has two
    # bright edges and a dark middle, so the text stays readable.
    t = np.linspace(0, 1, 32)[:, None] * np.ones((1, 32))
    edge = np.minimum(t, 1 - t)
    for name, light in {
        "gloss": np.where(t < 0.45, 1 - t * 0.12, 0.84 - (t - 0.45) * 0.22),
        "neon": np.where(edge < 0.09, 1, 0.20 + 0.55 * np.exp(-(edge - 0.09) / 0.12)),
    }.items():
        gray = Image.fromarray((light * 255).round().astype("uint8"))
        Image.merge("RGB", (gray, gray, gray)).convert("RGBA").save(f"{out_dir}/bar_{name}.tga")
    glow_textures()
    # Light that falls from the mega bar, brightest at the top center.
    x, y = np.meshgrid(np.linspace(-1, 1, 256), np.linspace(0, 1, 64))
    a = np.clip(1 - np.sqrt(x ** 2 + y ** 2), 0, 1) ** 1.3
    out = np.full((64, 256, 4), 255, "uint8")
    out[..., 3] = (a * 255).round()
    Image.fromarray(out, "RGBA").save(f"{out_dir}/mega_glow.tga")

    Image.open(f"{art_dir}/moonkin.jpg").convert("RGBA").resize((64, 64), Image.LANCZOS).save(f"{out_dir}/icon.tga")
