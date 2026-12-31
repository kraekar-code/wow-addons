"""Bake the Burstlight textures: python3 tools/bake_burstlight.py Burstlight

Writes Burstlight/Media/*.tga and Burstlight/Shapes.lua. Textures are white and
tinted in the game. A status bar crops its picture in a straight line, so each arc
is a picture that fills its box along that line, never a radial fill.
Lengths are in ring radii, x to the right and y up, from the middle of the ring.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

out = sys.argv[1]
THICKNESS = {"thin": 0.030, "normal": 0.051, "bold": 0.082}
# Angles of each piece, and whether it fills upward. 1 is the charge that fills first.
ARCS = {
    "left": (143, 217, True), "right": (-37, 37, True), "top": (53, 127, False),
    "right1": (-37, -2.5, True), "right2": (2.5, 37, True),
    "top1": (92.5, 127, False), "top2": (53, 87.5, False),
}
MARGIN = 0.2


def grid(box, size, ss):
    x0, y0, x1, y1 = box
    w, h = size[0] * ss, size[1] * ss
    x = x0 + (np.arange(w) + 0.5) / w * (x1 - x0)
    y = y1 - (np.arange(h) + 0.5) / h * (y1 - y0)
    return np.meshgrid(x, y)


def inside(x, y, a, b, thick):
    r = np.hypot(x, y)
    th = np.degrees(np.arctan2(y, x))
    middle = (a + b) / 2
    off = np.abs((th - middle + 180) % 360 - 180)
    return (np.abs(r - 1) <= thick / 2) & (off <= (b - a) / 2)


def bounds(a, b, thick):
    t = np.radians(np.linspace(a, b, 400))
    p = np.concatenate([np.stack([np.cos(t), np.sin(t)]) * (1 + s * thick / 2) for s in (-1, 1)], 1)
    return p[0].min(), p[1].min(), p[0].max(), p[1].max()


def save(name, alpha):
    a = Image.fromarray((np.clip(alpha, 0, 1) * 255).round().astype("uint8"))
    white = Image.new("L", a.size, 255)
    Image.merge("RGBA", (white, white, white, a)).save(f"{out}/Media/{name}.tga")


def shrink(alpha, size):
    return np.asarray(Image.fromarray((alpha * 255).astype("uint8")).resize(size, Image.BOX)) / 255


def light(a, b, box, size):
    """Glow of an arc: distance to it, turned into light."""
    x, y = grid(box, size, 1)
    th = np.degrees(np.arctan2(y, x))
    middle = (a + b) / 2
    off = (th - middle + 180) % 360 - 180
    near = np.radians(middle + np.clip(off, -(b - a) / 2, (b - a) / 2))
    d = np.maximum(np.hypot(x - np.cos(near), y - np.sin(near)) - 0.02, 0)
    return (0.75 * np.exp(-d / 0.028) + 0.35 * np.exp(-d / 0.07)) * np.clip((MARGIN - d) / 0.08, 0, 1), off


shapes = {}


def shape(name, box):
    x0, y0, x1, y1 = box
    shapes[name] = [round(float(v), 4) + 0.0 for v in ((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0)]


for name, (a, b, up) in ARCS.items():
    half = name[-1] in "12"
    size = (128, 256 if half else 512) if up else (256 if half else 512, 128)
    for kind, thick in THICKNESS.items():
        box = bounds(a, b, thick)
        save(f"{name}_{kind}", shrink(inside(*grid(box, size, 4), a, b, thick), size))
        shape(f"{name}_{kind}", box)
    x0, y0, x1, y1 = bounds(a, b, 0.04)
    box = (x0 - MARGIN, y0 - MARGIN, x1 + MARGIN, y1 + MARGIN)
    size = (128, 256) if up else (256, 128)
    save(f"{name}_glow", light(a, b, box, size)[0])
    shape(f"{name}_glow", box)
    if not half:
        # This glow empties with its arc, so its box ends where the arc ends.
        x0, y0, x1, y1 = bounds(a, b, THICKNESS["normal"])
        box = (x0 - MARGIN, y0, x1 + MARGIN, y1) if up else (x0, y0 - MARGIN, x1, y1 + MARGIN)
        glow, off = light(a, b, box, size)
        save(f"{name}_run", glow * np.clip(((b - a) / 2 - np.abs(off)) / 6, 0, 1))
        shape(f"{name}_run", box)

# White line that closes the ring between the arcs.
box = (-1.2, -1.2, 1.2, 1.2)
line = np.zeros((1024, 1024))
x, y = grid(box, (512, 512), 2)
for a, b in ((129, 141), (39, 51), (219, 321)):
    line = np.maximum(line, inside(x, y, a, b, 0.017))
soft = np.asarray(Image.fromarray((line * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(9))) / 255
save("link", shrink(np.clip(line + soft * 0.9, 0, 1), (512, 512)))
shape("link", box)

# Light of the straight bands, brightest at the named side.
t = (np.arange(128) + 0.5) / 128
fade = (0.62 * np.exp(-t / 0.16) + 0.30 * np.exp(-t / 0.42)) * np.clip((1 - t) / 0.3, 0, 1)
fade = np.tile(fade, (16, 1))
save("fade_left", fade)
save("fade_right", fade[:, ::-1])
save("fade_top", fade.T)

# Icon: the ring with its three colors.
x, y = grid((-1.25, -1.25, 1.25, 1.25), (64, 64), 4)
icon = np.zeros((256, 256, 3)) + np.array([18, 13, 31])
for name, color in (("left", (93, 255, 74)), ("top", (53, 214, 255)), ("right", (255, 201, 40))):
    icon[inside(x, y, *ARCS[name][:2], 0.3)] = color
icon[np.hypot(x, y) < 0.22] = (255, 255, 255)
Image.fromarray(icon.astype("uint8")).resize((64, 64), Image.LANCZOS).convert("RGBA").save(f"{out}/Media/icon.tga")

with open(f"{out}/Shapes.lua", "w") as f:
    f.write("-- Written by tools/bake_burstlight.py: middle x, middle y, width and height of\n")
    f.write("-- every texture of the ring, in ring radii.\nlocal _, ns = ...\n\nns.SHAPES = {\n")
    for name, v in shapes.items():
        f.write("\t%s = { %s },\n" % (name, ", ".join("%g" % n for n in v)))
    f.write("}\n")
