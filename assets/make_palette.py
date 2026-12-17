# The eight colours the cannon and the chest are painted with.
# Run from the project folder: python assets/make_palette.py
import struct
import zlib

COLOURS = ["8a5a32", "4d2f1a", "4a4744", "c9983f", "14110f", "8d8780", "e8dcc0", "ffffff"]
SIZE = 32


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


row = b"\0" + b"".join(bytes.fromhex(colour) * SIZE for colour in COLOURS)
with open("assets/mesh/palette.png", "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE * len(COLOURS), SIZE, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(row * SIZE, 9)) + chunk(b"IEND", b""))
