# palette.png: the eight colours the cannon and the chest are painted with.
# fun.png: the nine of what the cannon shoots for fun, and its effects.
# Run from the project folder: python assets/make_palette.py
import struct
import zlib

PICTURES = {
    "palette": ["8a5a32", "4d2f1a", "4a4744", "c9983f", "14110f", "8d8780", "e8dcc0", "ffffff"],
    "fun": ["5fd13a", "ff7a1a", "ffd23f", "7a2bd6", "85817a", "c98f55", "c8261c", "0b0910", "f5f1e8"],
}
SIZE = 32


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


for name, colours in PICTURES.items():
    row = b"\0" + b"".join(bytes.fromhex(colour) * SIZE for colour in colours)
    with open("assets/mesh/" + name + ".png", "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE * len(colours), SIZE, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(row * SIZE, 9)) + chunk(b"IEND", b""))
