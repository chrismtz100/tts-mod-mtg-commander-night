"""Makes the table's backgrounds (4096 x 2048) and their thumbnails from 360 degree panoramas.

python3 assets/make_backgrounds.py tavern=picture.png library=other.png ...   (needs pillow and numpy)

A panorama is twice as wide as it is high, in equirectangular projection. TTS remembers files by
address, so give a changed picture a new name here and in Global/mtg/view.lua."""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "backgrounds")
W, H = 4096, 2048
BLEND = 24  # columns on each side over which the two edges are brought together
FACING = {"hoard": 35}  # where a thumbnail looks, in degrees right of the middle


def join(a):
    """Shares the difference between the left and right edge out over the columns beside them."""
    step = a[:, 0] - a[:, -1]
    for sigma in range(2):  # smoothed up and down, so that only a change of tone is moved and no detail
        step = (np.roll(step, 1, 0) + step + np.roll(step, -1, 0)) / 3
    for i in range(BLEND):
        by = step * (0.5 * (1 - i / BLEND))
        a[:, i] -= by
        a[:, -1 - i] += by
    return a.clip(0, 255)


def enlarge(image):
    w, h = image.size
    pad = 32  # what is on the other side, so that the edges still meet afterwards
    wide = Image.fromarray(np.pad(np.asarray(image), ((0, 0), (pad, pad), (0, 0)), mode="wrap"))
    edge = round(pad * W / w)
    big = wide.resize((W + 2 * edge, H), Image.LANCZOS)
    if w < W:
        big = big.filter(ImageFilter.UnsharpMask(2, 60, 2))
    return big.crop((edge, 0, edge + W, H))


def look(image, yaw, width=320, height=200, fov=95):
    """What someone in the middle sees, as a flat picture."""
    a = np.asarray(image)
    t = np.tan(np.radians(fov / 2))
    x, y = np.meshgrid(np.linspace(-t, t, width * 2), np.linspace(t, -t, height * 2) * height / width)
    y = y + 0.12  # a little above the floor
    lon = np.arctan2(x, 1) + np.radians(yaw)
    lat = np.arctan2(y, np.hypot(x, 1))
    rows = ((0.5 - lat / np.pi) * H).astype(int).clip(0, H - 1)
    cols = ((lon / (2 * np.pi) + 0.5) * W).astype(int) % W
    return Image.fromarray(a[rows, cols]).resize((width, height), Image.LANCZOS)


def main():
    os.makedirs(os.path.join(OUT, "thumbs"), exist_ok=True)
    for pair in sys.argv[1:]:
        key, path = pair.split("=", 1)
        source = Image.open(path).convert("RGB")
        if source.width != 2 * source.height:
            sys.exit(f"{path} is {source.width} x {source.height}, and must be twice as wide as it is high")
        big = enlarge(Image.fromarray(join(np.asarray(source).astype(float)).astype("uint8")))
        big.save(os.path.join(OUT, key + ".jpg"), quality=88, optimize=True)
        look(big, FACING.get(key, 0)).save(os.path.join(OUT, "thumbs", key + ".jpg"), quality=85, optimize=True)
        print(key, os.path.getsize(os.path.join(OUT, key + ".jpg")) // 1024, "KB")


main()
