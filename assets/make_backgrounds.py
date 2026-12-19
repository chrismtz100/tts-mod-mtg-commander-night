"""Makes the table's backgrounds (8192 x 4096) and their thumbnails from 360 degree panoramas.

python3 assets/make_backgrounds.py path/to/realesrgan-ncnn-vulkan tavern=picture.png library=other.png ...

Needs pillow, numpy and Real-ESRGAN (github.com/xinntao/Real-ESRGAN/releases, with its models folder beside
the program). It draws clean edges but smooths wood and stone away, so some of the plain picture is mixed in.

A panorama is twice as wide as it is high, in equirectangular projection. TTS remembers files by
address, so give a changed picture a new name here and in Global/mtg/view.lua. A thumbnail that is already
there is kept."""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "backgrounds")
W, H = 8192, 4096
PAD = 32  # columns from the other side, so that the edges still meet after enlarging
PLAIN = 0.45  # how much of the plain picture is mixed in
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


def enlarge(image, upscaler):
    wide = Image.fromarray(np.pad(np.asarray(image), ((0, 0), (PAD, PAD), (0, 0)), mode="wrap"))
    with tempfile.TemporaryDirectory() as folder:
        small, large = os.path.join(folder, "small.png"), os.path.join(folder, "large.png")
        wide.save(small)
        models = os.path.join(os.path.dirname(os.path.abspath(upscaler)), "models")
        subprocess.run([upscaler, "-i", small, "-o", large, "-n", "realesrgan-x4plus", "-s", "4", "-m", models],
                       check=True, capture_output=True)
        drawn = Image.open(large).convert("RGB")
    edge = round(PAD * W / image.width)
    size = (W + 2 * edge, H)
    plain = wide.resize(size, Image.BICUBIC).filter(ImageFilter.UnsharpMask(4, 60, 2))
    return Image.blend(drawn.resize(size, Image.LANCZOS), plain, PLAIN).crop((edge, 0, edge + W, H))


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
    upscaler = sys.argv[1]
    for pair in sys.argv[2:]:
        key, path = pair.split("=", 1)
        source = Image.open(path).convert("RGB")
        if source.width != 2 * source.height:
            sys.exit(f"{path} is {source.width} x {source.height}, and must be twice as wide as it is high")
        big = enlarge(Image.fromarray(join(np.asarray(source).astype(float)).astype("uint8")), upscaler)
        path, thumb = os.path.join(OUT, key + "-8k.jpg"), os.path.join(OUT, "thumbs", key + ".jpg")
        big.save(path, quality=82, optimize=True)
        if not os.path.exists(thumb):
            look(big, FACING.get(key, 0)).save(thumb, quality=85, optimize=True)
        print(key, os.path.getsize(path) // 1024, "KB", flush=True)


main()
