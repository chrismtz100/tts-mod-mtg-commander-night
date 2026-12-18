"""Draws the table's icon and its Workshop picture. Needs pillow and numpy.
Run from the project folder: python3 assets/make_icon.py

assets/icon.png       the emblem alone, 1024 x 1024 with a clear background
assets/thumbnail.jpg  the Workshop picture, 1024 x 1024: emblem, name and line"""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
SS = 3  # drawn this many times larger, then scaled down for smooth edges
FONTS = "/System/Library/Fonts/Supplemental/"
GOLD = [(255, 226, 150), (214, 150, 62), (120, 70, 24)]
SEATS = ["#b4552b", "#3d86a0", "#cdb582", "#5b8347", "#93567a", "#66737b"]


def hexagon(cx, cy, r, turn=0.0):
    return [(cx + r * math.cos(math.radians(60 * i + turn)),
             cy + r * math.sin(math.radians(60 * i + turn))) for i in range(6)]


def gradient(size, top, bottom):
    t = np.linspace(0, 1, size[1])[:, None, None]
    a, b = np.array(top, float), np.array(bottom, float)
    rows = a + (b - a) * np.clip(t, 0, 1)
    return Image.fromarray(np.broadcast_to(rows, (size[1], size[0], 3)).astype(np.uint8))


def gold_fill(size, mask):
    """A metal look: light at the top, dark at the bottom, masked."""
    n = size[1]
    t = np.linspace(0, 1, n)
    c = np.interp(t, [0, .45, 1], [0, 1, 2])
    cols = np.array([np.interp(c, [0, 1, 2], [GOLD[0][k], GOLD[1][k], GOLD[2][k]]) for k in range(3)]).T
    img = Image.fromarray(np.broadcast_to(cols[:, None, :], (n, size[0], 3)).astype(np.uint8)).convert("RGBA")
    img.putalpha(mask)
    return img


def glow(size, cx, cy, r, color, strength):
    Y, X = np.mgrid[0:size, 0:size]
    d = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2) / r
    a = np.clip(1 - d, 0, 1) ** 2 * strength
    img = np.zeros((size, size, 4), np.uint8)
    img[..., :3] = color
    img[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(img)


def flame(d, cx, cy, h, color):
    """A teardrop standing on (cx, cy): round at the bottom, a point at the top."""
    pts = []
    for i in range(181):
        t = math.pi * 2 * i / 180
        x = math.sin(t) * math.sin(t / 2) ** 1.4 * h * .40
        y = -math.cos(t) * h / 2
        pts.append((cx + x, cy - h / 2 + y))
    d.polygon(pts, fill=color)


def emblem():
    n = S * SS
    c = n / 2
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))

    # warm light behind the table
    img.alpha_composite(glow(n, c, c, n * .5, (255, 140, 40), .55))

    # gold rim, then the felt
    R = n * .40
    rim = Image.new("L", (n, n))
    ImageDraw.Draw(rim).polygon(hexagon(c, c, R), fill=255)
    shadow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    shadow.putalpha(rim.filter(ImageFilter.GaussianBlur(n * .02)).point(lambda v: v * .8))
    img.alpha_composite(shadow, (0, int(n * .015)))
    img.alpha_composite(gold_fill((n, n), rim))

    felt = Image.new("L", (n, n))
    ImageDraw.Draw(felt).polygon(hexagon(c, c, R * .91), fill=255)
    felt_img = gradient((n, n), (74, 48, 34), (38, 24, 18)).convert("RGBA")
    felt_img.putalpha(felt)
    img.alpha_composite(felt_img)
    line = Image.new("L", (n, n))
    ImageDraw.Draw(line).polygon(hexagon(c, c, R * .87), outline=255, width=int(n * .004))
    lines = Image.new("RGBA", (n, n), (214, 150, 62, 0))
    lines.putalpha(line.point(lambda v: v * .5))
    img.alpha_composite(lines)

    # one mat per seat, facing the middle
    for i, col in enumerate(SEATS):
        a = math.radians(60 * i + 90)
        mx, my = c + math.cos(a) * R * .56, c + math.sin(a) * R * .56
        mw, mh = R * .50, R * .25
        mat = Image.new("RGBA", (int(mw * 1.6), int(mw * 1.6)), (0, 0, 0, 0))
        md = ImageDraw.Draw(mat)
        ox, oy = mat.width / 2, mat.height / 2
        md.rounded_rectangle([ox - mw / 2, oy - mh / 2, ox + mw / 2, oy + mh / 2],
                             radius=mh * .14, fill=col, outline=(255, 226, 150), width=int(n * .003))
        # three card spots
        cw, ch = mh * .42, mh * .6
        for k in (-1, 0, 1):
            x = ox + k * cw * 1.45
            md.rounded_rectangle([x - cw / 2, oy - ch / 2, x + cw / 2, oy + ch / 2],
                                 radius=cw * .12, outline=(255, 255, 255, 150), width=int(n * .0025))
        mat = mat.rotate(-math.degrees(a) - 90 + 180, resample=Image.BICUBIC)
        img.alpha_composite(mat, (int(mx - mat.width / 2), int(my - mat.height / 2)))

    # the fire in the middle
    img.alpha_composite(glow(n, c, c, R * .42, (255, 170, 60), .9))
    d = ImageDraw.Draw(img)
    fh = R * .46
    base = c + fh * .45
    flame(d, c, base, fh, (214, 74, 28))
    flame(d, c, base - fh * .03, fh * .74, (245, 140, 40))
    flame(d, c, base - fh * .06, fh * .48, (255, 220, 120))
    return img.resize((S, S), Image.LANCZOS)


def background():
    bg = gradient((S, S), (40, 20, 12), (12, 7, 5)).convert("RGBA")
    bg.alpha_composite(glow(S, S / 2, S * .40, S * .75, (150, 70, 20), .55))
    Y, X = np.mgrid[0:S, 0:S]
    v = np.sqrt((X - S / 2) ** 2 + (Y - S / 2) ** 2) / (S * .72)
    shade = Image.fromarray((np.clip(v - .55, 0, 1) * 1.6 * 255).clip(0, 255).astype(np.uint8))
    dark = Image.new("RGBA", (S, S), (0, 0, 0, 255))
    dark.putalpha(shade)
    bg.alpha_composite(dark)
    return bg


def centered(d, y, text, font, fill, spacing=0):
    if spacing:
        widths = [d.textlength(ch, font=font) for ch in text]
        total = sum(widths) + spacing * (len(text) - 1)
        x = (S - total) / 2
        for ch, w in zip(text, widths):
            d.text((x, y), ch, font=font, fill=fill)
            x += w + spacing
    else:
        d.text(((S - d.textlength(text, font=font)) / 2, y), text, font=font, fill=fill)


def thumbnail(icon):
    img = background()
    small = icon.resize((660, 660), Image.LANCZOS)
    img.alpha_composite(small, ((S - 660) // 2, 40))

    text = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(text)
    caps = ImageFont.truetype(FONTS + "Georgia Bold.ttf", 46)
    big = ImageFont.truetype(FONTS + "Georgia Bold.ttf", 118)
    sub = ImageFont.truetype(FONTS + "Georgia Italic.ttf", 40)
    centered(d, 710, "MAGIC THE GATHERING", caps, (240, 190, 110), spacing=7)
    centered(d, 768, "Dynamic Table", big, (255, 240, 215))
    centered(d, 918, "Commander for 2 to 8 players", sub, (240, 190, 110))
    shadow = text.filter(ImageFilter.GaussianBlur(6))
    shadow = Image.merge("RGBA", (*[Image.new("L", (S, S), 0)] * 3, shadow.getchannel("A")))
    img.alpha_composite(shadow, (0, 4))
    img.alpha_composite(text)
    return img.convert("RGB")


if __name__ == "__main__":
    icon = emblem()
    icon.save("assets/icon.png")
    thumbnail(icon).save("assets/thumbnail.jpg", quality=92)
