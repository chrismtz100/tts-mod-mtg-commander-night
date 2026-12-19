"""Draws assets/mana.png: the six official mana symbols, in the pentagon of a Magic card's back with colourless in
its middle. It is one picture because TTS only draws a picture that covers the middle of its panel.
The symbols in assets/mana are Scryfall's copies (https://scryfall.com/docs/api/colors). Needs Google Chrome.
Run from the project's folder: python3 assets/make_mana.py
"""
import base64, math, os, re, subprocess, tempfile

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
# The same numbers as Layout.MANA in Global/mtg/layout.lua
W, H, PIP, RADIUS, MIDDLE = 256, 280, 64, 100, 166
SCALE = 4
# The discs: deeper than the official pale ones, to stand out on the dark board. The same as PIPS in Global/mtg/panels/seat.lua
DISCS = {"W": "#ecd36f", "U": "#3f9bdc", "B": "#947fa3", "R": "#e2552f", "G": "#3f9f58", "C": "#a8a09a"}


def place(i):
    """Clockwise from the top: white, blue, black, red, green."""
    a = math.radians(72 * i)
    return W / 2 + RADIUS * math.sin(a), MIDDLE - RADIUS * math.cos(a)


def symbol(kind, x, y):
    with open(f"assets/mana/{kind}.svg") as f:
        drawing, found = re.subn(r"""fill=(["'])#[0-9A-Fa-f]{6}\1""", f'fill="{DISCS[kind]}"', f.read(), count=1)  # the disc comes first
    assert found, kind
    data = base64.b64encode(drawing.encode()).decode()
    return (f'<img src="data:image/svg+xml;base64,{data}" style="position:absolute;left:{x - PIP / 2}px;top:{y - PIP / 2}px;'
            f'width:{PIP}px;height:{PIP}px">')


if __name__ == "__main__":
    symbols = "".join(symbol(k, *place(i)) for i, k in enumerate("WUBRG")) + symbol("C", W / 2, MIDDLE)
    with tempfile.TemporaryDirectory() as folder:
        page = os.path.join(folder, "mana.html")
        with open(page, "w") as f:
            f.write(f'<!DOCTYPE html><body style="margin:0;overflow:hidden">{symbols}</body>')
        subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                        f"--user-data-dir={folder}/profile", f"--window-size={W},{H}", f"--force-device-scale-factor={SCALE}",
                        f"--screenshot={os.path.abspath('assets/mana.png')}", "file://" + page], check=True, capture_output=True, timeout=60)
