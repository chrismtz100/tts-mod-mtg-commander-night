# Build the shared shaded swatches for the arcane models.
import math
import random
import struct
import zlib

# Shadow, midtone and highlight. Order matches make_things.lua.
SWATCHES = """
411c29 98452a e9974a
180f20 482033 864036
101125 29314b 697b9b
8c4016 e69b32 fff4a4
06051a 100e22 27203b
293150 768bad e2f6ff
aa7043 f1ce8d fff8d5
8ea2c0 eef5ff ffffff
006960 0ad996 baff85
007198 1ae5fa ecffff
441292 8944ed f7afff
921041 f12b4a ff865d
bc1719 ff6821 ffc42f
ff9225 ffea59 ffffe2
853321 e78237 ffd089
b53961 ff8799 ffd9c2
""".strip().splitlines()
SIZE = 64


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def shade(stops, y):
    t = max(0, min(2, (y - 4) / 27.5))
    i = min(int(t), 1)
    a, b = map(bytes.fromhex, stops.split()[i:i + 2])
    return bytes(round(x + (z - x) * (t - i)) for x, z in zip(a, b))


rows = [b"\0" + b"".join(shade(s, y) * SIZE for s in SWATCHES) for y in reversed(range(SIZE))]
with open("assets/mesh/arcane/enamel.png", "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE * len(SWATCHES), SIZE, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


def texture(name, size, pixel):
    rows = [b"\0" + b"".join(pixel(x, y) for x in range(size)) for y in reversed(range(size))]
    with open("assets/mesh/arcane/" + name + "-v2.png", "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


def flame(x, y):
    ramp = ["d9190a", "ff3908", "ff7404", "ffb309", "ffef51", "ffffcb", "ffffff"]
    t = y * (len(ramp) - 1) / 256
    i = int(t)
    a, b = map(bytes.fromhex, ramp[i:i+2])
    return bytes(round(u + (v-u)*(t-i)) for u, v in zip(a, b))


# Layer broad mineral patches, fine grit and occasional pale veins.
rng = random.Random(47)
grain = [[rng.uniform(-1, 1) for _ in range(258)] for _ in range(258)]


def noise(x, y, scale):
    i, u = divmod(x, scale)
    j, v = divmod(y, scale)
    a, b = grain[i], grain[i+1]
    return ((a[j]*(scale-u)+b[j]*u)*(scale-v) + (a[j+1]*(scale-u)+b[j+1]*u)*v) / scale**2


def granite(x, y):
    patch = noise(x, y, 64)
    grit = noise(x, y, 8)
    vein = abs(math.sin(y*.046 + x*.021 + patch*1.6 + grit*.22))
    value = 132 + 38*patch + 22*noise(x, y, 24) + 14*grit + 14*noise(x, y, 2) + rng.gauss(0, 11)
    if vein < .062:
        value += 30
    return bytes(max(0, min(255, round(value + offset))) for offset in (6*patch, -2, -5-11*patch))


texture("fireball", 256, flame)
texture("rock", 512, granite)
