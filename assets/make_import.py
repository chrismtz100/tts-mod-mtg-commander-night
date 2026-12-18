"""Draws the picture on each board's Import button: assets/import.png, 512 x 512.
Needs Google Chrome, which turns the drawing into a picture.
Run from the project folder: python3 assets/make_import.py"""
import math
import os
import random
import subprocess
import tempfile

CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
# One card for each colour of mana: light, dark
CARDS = [("#fff6d2", "#c9a860"), ("#6cc3f2", "#175384"), ("#8d76a0", "#2c2036"), ("#ff8f5e", "#a52a17"), ("#83cf84", "#1f6a3a")]


def card(i):
    light, dark = CARDS[i]
    turn = (i - 2) * 19
    return f"""<g transform="rotate({turn} 256 440) translate(256 {158 if i != 2 else 150})">
      <rect x="-53" y="-74" width="106" height="148" rx="10" fill="#17100c" stroke="#ffe3a0" stroke-width="3.5"/>
      <rect x="-43" y="-64" width="86" height="128" rx="5" fill="url(#c{i})"/>
      <rect x="-35" y="-55" width="70" height="55" rx="3" fill="#fff" fill-opacity=".25"/>
      <path d="M0-53 L8-35 L26-27 L8-19 L0-1 L-8-19 L-26-27 L-8-35Z" fill="#fff" fill-opacity=".9"/>
      <path d="M-33 15H33M-33 29H33M-33 43H12" stroke="#fff" stroke-opacity=".5" stroke-width="5" stroke-linecap="round"/>
    </g>"""


def sparks():
    r = random.Random(7)
    out = []
    for _ in range(38):
        a, d = r.uniform(math.pi * 1.08, math.pi * 1.92), r.uniform(60, 285)
        x, y = 256 + d * math.cos(a), 350 + d * math.sin(a)
        out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r.uniform(1.5, 4.5):.1f}" fill="#ffe9a8" opacity="{r.uniform(.4, 1):.2f}"/>')
    return "".join(out)


def drawing():
    fills = "".join(f'<linearGradient id="c{i}" x2="0" y2="1"><stop stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
                    for i, (a, b) in enumerate(CARDS))
    rays = "".join(f'<path d="M256 350 L{256 + 520 * math.cos(math.radians(a - 3)):.0f} {350 + 520 * math.sin(math.radians(a - 3)):.0f} '
                   f'L{256 + 520 * math.cos(math.radians(a + 3)):.0f} {350 + 520 * math.sin(math.radians(a + 3)):.0f}Z"/>' for a in range(186, 360, 14))
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512"><defs>{fills}
    <linearGradient id="gold" x2="0" y2="1"><stop stop-color="#ffe296"/><stop offset=".5" stop-color="#d6963e"/><stop offset="1" stop-color="#7e4b1c"/></linearGradient>
    <radialGradient id="back" cy=".68" r=".8"><stop stop-color="#8d4716"/><stop offset=".5" stop-color="#3d2117"/><stop offset="1" stop-color="#160d0a"/></radialGradient>
    <radialGradient id="hole"><stop stop-color="#fffbe0"/><stop offset=".45" stop-color="#ffc550"/><stop offset="1" stop-color="#d4511a"/></radialGradient>
    <linearGradient id="beam" x2="0" y2="1"><stop stop-color="#ffd66b" stop-opacity="0"/><stop offset="1" stop-color="#ffe9a8" stop-opacity=".85"/></linearGradient>
    <radialGradient id="rayfade" gradientUnits="userSpaceOnUse" cx="256" cy="350" r="360"><stop stop-color="#ffc550" stop-opacity=".55"/><stop offset="1" stop-color="#ffc550" stop-opacity="0"/></radialGradient>
    <filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="16"/></filter>
    <filter id="shade" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dy="5" stdDeviation="6" flood-opacity=".7"/></filter></defs>
    <rect width="512" height="512" fill="url(#gold)"/>
    <rect x="13" y="13" width="486" height="486" rx="30" fill="url(#back)"/>
    <clipPath id="in"><rect x="13" y="13" width="486" height="486" rx="30"/></clipPath>
    <g clip-path="url(#in)"><g fill="url(#rayfade)">{rays}</g>
    <g filter="url(#shade)" transform="translate(256 148) scale(.9) translate(-256 -158)">{card(0)}{card(4)}{card(1)}{card(3)}{card(2)}</g>
    <ellipse cx="256" cy="350" rx="190" ry="52" fill="#ff9a30" opacity=".75" filter="url(#soft)"/>
    <ellipse cx="256" cy="350" rx="172" ry="40" fill="url(#hole)" stroke="url(#gold)" stroke-width="10"/>
    <path d="M112 350 L150 205 H362 L400 350 A144 28 0 0 1 112 350Z" fill="url(#beam)" opacity=".7"/>
    <path d="M232 244 H280 V300 H318 L256 364 L194 300 H232Z" fill="#fffdf0" stroke="#7a3510" stroke-width="7" stroke-linejoin="round" filter="url(#shade)"/>
    {sparks()}</g>
    <rect x="24" y="24" width="464" height="464" rx="22" fill="none" stroke="#d6963e" stroke-opacity=".6" stroke-width="3"/>
    <text x="256" y="466" text-anchor="middle" font-family="Georgia" font-weight="bold" font-size="98" fill="#fff0c4"
      stroke="#170d09" stroke-width="12" paint-order="stroke" stroke-linejoin="round">Import</text></svg>"""


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        page = os.path.join(folder, "import.html")
        with open(page, "w") as f:
            f.write(f'<!DOCTYPE html><body style="margin:0;overflow:hidden">{drawing()}</body>')
        subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={folder}/profile", "--window-size=512,512",
                        f"--screenshot={os.path.abspath('assets/import.png')}", "file://" + page], check=True, capture_output=True, timeout=60)
