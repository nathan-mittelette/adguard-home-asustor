#!/usr/bin/env python3
"""Génère apkg/CONTROL/icon.png (256x256, PNG RGBA transparent) : un bouclier vert
avec une coche blanche, dessiné par supersampling (bibliothèque standard uniquement)."""
import struct
import zlib
from pathlib import Path

SIZE = 256
SS = 4  # facteur de supersampling

GREEN = (95, 184, 120)  # vert AdGuard
WHITE = (255, 255, 255)

# Bouclier (coordonnées en pixels 256)
SHIELD = [(52, 44), (204, 44), (204, 128), (128, 218), (52, 128)]
# Coche blanche : polyline épaisse
CHECK = [(92, 126), (118, 152), (168, 98)]
CHECK_W = 9.0


def in_polygon(x, y, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def dist_to_segment(x, y, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    if dx == 0 and dy == 0:
        return ((x - ax) ** 2 + (y - ay) ** 2) ** 0.5
    t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return ((x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2) ** 0.5


def render():
    total = SS * SS
    px = bytearray(SIZE * SIZE * 4)
    for py in range(SIZE):
        for pxx in range(SIZE):
            cov_g = 0
            cov_w = 0
            for sy in range(SS):
                for sx in range(SS):
                    x = pxx + (sx + 0.5) / SS
                    y = py + (sy + 0.5) / SS
                    if in_polygon(x, y, SHIELD):
                        cov_g += 1
                        d = min(
                            dist_to_segment(x, y, CHECK[i][0], CHECK[i][1], CHECK[i + 1][0], CHECK[i + 1][1])
                            for i in range(len(CHECK) - 1)
                        )
                        if d <= CHECK_W:
                            cov_w += 1
            idx = (py * SIZE + pxx) * 4
            if cov_g:
                a_g = cov_g / total
                a_w = cov_w / total
                r = int(WHITE[0] * a_w + GREEN[0] * max(0.0, a_g - a_w))
                g = int(WHITE[1] * a_w + GREEN[1] * max(0.0, a_g - a_w))
                b = int(WHITE[2] * a_w + GREEN[2] * max(0.0, a_g - a_w))
                a = int(255 * min(1.0, a_g + a_w))
                px[idx] = r
                px[idx + 1] = g
                px[idx + 2] = b
                px[idx + 3] = a
    return bytes(px)


def write_png(path, rgba):
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = b""
    stride = SIZE * 4
    for y in range(SIZE):
        raw += b"\x00" + rgba[y * stride:(y + 1) * stride]
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    Path(path).write_bytes(png)


if __name__ == "__main__":
    out = Path(__file__).resolve().parent.parent / "apkg" / "CONTROL" / "icon.png"
    write_png(out, render())
    print(f"icon générée : {out} ({SIZE}x{SIZE})")
