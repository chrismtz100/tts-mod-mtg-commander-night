"""Draws the eight gallery playmats (1920 x 1120, 12:7). Needs pillow and numpy.
Run from the project folder: python3 assets/make_mats.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1920, 1120
MATS = {
    "ember": ("#4a1712", "#b4552b"), "tide": ("#0f2b46", "#3d86a0"),
    "dune": ("#6f5a3a", "#cdb582"), "grove": ("#15301c", "#5b8347"),
    "dusk": ("#2d2140", "#93567a"), "slate": ("#24292d", "#66737b"),
    "moss": ("#33391b", "#8d8b45"), "frost": ("#3c5566", "#b7ced6"),
}
X, Y = np.meshgrid(np.linspace(0, 1, W), np.linspace(0, 1, H))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def line(rng, base, height, bumps):
    """A soft random ridge across the mat, as a height for every column."""
    y = np.full(W, base)
    for k in range(1, bumps + 1):
        y += height / k * np.sin(2 * np.pi * k * X[0] * rng.uniform(0.6, 1.1) + rng.uniform(0, 6.3))
    return y


def shade(img, mask, amount):
    return img * (1 + amount * mask[..., None])


def polys(rng, count, sides, size, blur=0):
    m = Image.new("L", (W, H))
    for _ in range(count):
        layer = Image.new("L", (W, H))
        cx, cy, r, a = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(*size), rng.uniform(0, 6.3)
        pts = [(cx + r * rng.uniform(.8, 1.2) * np.cos(a + 6.283 * i / sides),
                cy + r * rng.uniform(.8, 1.2) * np.sin(a + 6.283 * i / sides)) for i in range(sides)]
        ImageDraw.Draw(layer).polygon(pts, fill=int(rng.uniform(40, 120)))
        m = Image.fromarray(np.maximum(np.asarray(m), np.asarray(layer)))
    return np.asarray(m.filter(ImageFilter.GaussianBlur(blur)), float) / 255


def dots(rng, count, size, blur):
    m = Image.new("L", (W, H))
    d = ImageDraw.Draw(m)
    for _ in range(count):
        x, y, r = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(*size)
        d.ellipse((x - r, y - r, x + r, y + r), fill=int(rng.uniform(60, 255)))
    return np.asarray(m.filter(ImageFilter.GaussianBlur(blur)), float) / 255


def draw(name, dark, light, seed):
    rng = np.random.default_rng(seed)
    t = np.clip(X * .6 + Y * .5 - .05, 0, 1)[..., None]
    img = rgb(dark) * (1 - t) + rgb(light) * t
    if name in ("ember", "dune", "dusk", "tide"):
        n = {"ember": 4, "dune": 6, "dusk": 4, "tide": 9}[name]
        for i in range(n):
            ridge = line(rng, .3 + .7 * i / n, .06 if name != "tide" else .03, 3)
            img = shade(img, 1 / (1 + np.exp(-(Y - ridge) * 260)), -.11)
            if name in ("tide", "dune"):
                img = shade(img, np.exp(-((Y - ridge) * 240) ** 2), .35)
    if name == "ember":
        img = img + dots(rng, 170, (1, 4), 1)[..., None] * np.array([190, 110, 40])
    if name == "dusk":
        sun = np.hypot((X - .72) * W, (Y - .27) * H)
        img = shade(img, 1 / (1 + np.exp((sun - 130) / 2)) * (Y < .5), .45)
    if name == "grove":
        for _ in range(26):
            x, w = rng.uniform(0, 1), rng.uniform(.004, .02)
            bend = x + .012 * np.sin(Y * rng.uniform(2, 5) + rng.uniform(0, 6))
            img = shade(img, 1 / (1 + np.exp((np.abs(X - bend) - w) * 900)), rng.uniform(-.3, .12))
    if name == "slate":
        img = shade(img, polys(rng, 26, 4, (120, 420)), .45)
    if name == "frost":
        img = shade(img, polys(rng, 34, 3, (80, 330)), .4)
    if name == "moss":
        img = shade(img, dots(rng, 120, (20, 130), 5), -.3)
        img = shade(img, dots(rng, 60, (10, 50), 3), .25)
    edge = np.minimum(np.minimum(X, 1 - X) * W, np.minimum(Y, 1 - Y) * H)
    img = shade(img, np.exp(-edge / 110), -.35)
    img += rng.normal(0, 1.2, (H, W, 1))
    return Image.fromarray(np.clip(img, 0, 255).astype("uint8"))


if __name__ == "__main__":
    for seed, (name, (dark, light)) in enumerate(MATS.items()):
        draw(name, dark, light, seed + 3).quantize(256, dither=Image.Dither.FLOYDSTEINBERG).save(
            f"assets/playmats/{name}.png", optimize=True)
