#!/usr/bin/env python3
"""Generate the Piexed AEGIS OS loader splash as an 8-bit BMP.

The FreeBSD loader reads /boot/splash.bmp. This script uses only the Python
standard library so a FreeBSD build host does not need an image library.

Usage: python3 scripts/gen-splash-bmp.py <output.bmp>
"""

import struct
import sys

WIDTH = 640
HEIGHT = 400

BG = 0
RED = 1
TEAL = 2
WHITE = 3
DIM = 4
DARKRED = 5

PALETTE = [
    (5, 5, 11),
    (230, 57, 70),
    (42, 157, 143),
    (244, 245, 248),
    (100, 105, 125),
    (120, 8, 20),
]

# 5x7 font, only the glyphs used in the wordmark.
FONT = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "G": ("01110", "10001", "10000", "10111", "10001", "10001", "01110"),
    "I": ("11111", "00100", "00100", "00100", "00100", "00100", "11111"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def canvas():
    return bytearray([BG]) * (WIDTH * HEIGHT)


def put(pixels, x, y, color):
    if 0 <= x < WIDTH and 0 <= y < HEIGHT:
        pixels[y * WIDTH + x] = color


def rect(pixels, x0, y0, x1, y1, color, fill=False):
    for y in range(max(0, y0), min(HEIGHT, y1 + 1)):
        for x in range(max(0, x0), min(WIDTH, x1 + 1)):
            if fill or x in (x0, x1) or y in (y0, y1):
                put(pixels, x, y, color)


def text(pixels, x, y, value, color, scale=2):
    cx = x
    for ch in value:
        glyph = FONT.get(ch, FONT[" "])
        for row, bits in enumerate(glyph):
            for col, bit in enumerate(bits):
                if bit == "1":
                    for dy in range(scale):
                        for dx in range(scale):
                            put(pixels, cx + col * scale + dx,
                                y + row * scale + dy, color)
        cx += 6 * scale


def ring(pixels, cx, cy, radius, color, thickness=2):
    r2_out = radius * radius
    r2_in = (radius - thickness) * (radius - thickness)
    for y in range(cy - radius, cy + radius + 1):
        for x in range(cx - radius, cx + radius + 1):
            d = (x - cx) * (x - cx) + (y - cy) * (y - cy)
            if r2_in <= d <= r2_out:
                put(pixels, x, y, color)


def shield(pixels, cx, cy, w, h):
    # Simple shield outline with a red rim and dim glass.
    for y in range(cy - h, cy + h + 1):
        rel = (y - (cy - h)) / (2 * h)
        if rel <= 0.62:
            half = w
        else:
            half = int(w * (1.0 - (rel - 0.62) / 0.38))
        if rel < 0.05 or rel > 0.95:
            continue
        put(pixels, cx - half, y, RED)
        put(pixels, cx + half, y, RED)
        for x in range(cx - half + 1, cx + half):
            if rel < 0.04 or rel > 0.96 or x in (cx - half + 2, cx + half - 2):
                put(pixels, x, y, DARKRED)
    for x in range(cx - w + 8, cx + w - 7):
        put(pixels, x, cy - h + 8, DIM)
        put(pixels, x, cy + h - 8, DIM)


def write_bmp(path, pixels):
    # 8-bit indexed BMP, bottom-up rows, 4-byte row padding.
    row_size = (WIDTH + 3) & ~3
    image_size = row_size * HEIGHT
    palette = b"".join(bytes((b, g, r, 0)) for r, g, b in PALETTE)
    palette += bytes(4 * (256 - len(PALETTE)))
    offset = 14 + 40 + len(palette)
    file_size = offset + image_size
    header = struct.pack("<2sIHHI", b"BM", file_size, 0, 0, offset)
    info = struct.pack("<IiiHHIIiiII", 40, WIDTH, HEIGHT, 1, 8, 0,
                       image_size, 2835, 2835, 256, 0)
    body = bytearray()
    for y in range(HEIGHT - 1, -1, -1):
        row = pixels[y * WIDTH:(y + 1) * WIDTH]
        body.extend(row)
        body.extend(b"\x00" * (row_size - WIDTH))
    with open(path, "wb") as out:
        out.write(header)
        out.write(info)
        out.write(palette)
        out.write(body)


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: gen-splash-bmp.py <output.bmp>")
    p = canvas()

    # Deep vignette bands.
    for y in range(HEIGHT):
        shade = DIM if y < 40 or y > HEIGHT - 40 else BG
        if shade != BG:
            for x in range(WIDTH):
                put(p, x, y, shade)

    ring(p, 320, 158, 104, TEAL, 2)
    ring(p, 320, 158, 86, DARKRED, 1)
    shield(p, 320, 165, 54, 70)

    text(p, 175, 52, "PIEXED", WHITE, 3)
    text(p, 220, 86, "AEGIS OS", RED, 3)

    # Footer rule and wordmark.
    for x in range(120, 520):
        put(p, x, 318, DIM)
    text(p, 232, 336, "9.1.0", DIM, 2)

    write_bmp(sys.argv[1], p)
    print("wrote", sys.argv[1], f"({WIDTH}x{HEIGHT}, 8-bit BMP)")


if __name__ == "__main__":
    main()
