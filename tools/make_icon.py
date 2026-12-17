# Weather8020 launcher icon in the stock Sailfish OS style (see Messages / Media player):
# a circle with one square corner, soft diagonal gradient, pale inner disc and a
# muted, flat glyph (sun and cloud). Drawn large and scaled down for smooth edges.
import os
import sys
from PIL import Image, ImageDraw, ImageChops

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
S = 1032            # 86 * 12
K = S / 86.0        # template units -> pixels

OUTER_TL = (120, 200, 255)  # sky blue, top-left
OUTER_BR = (40, 104, 214)   # deep blue, bottom-right
INNER_TL = (226, 238, 255)
INNER_BR = (198, 214, 250)
GLYPH = (88, 104, 150)      # muted slate cloud, like the stock glyphs
GLYPH_SHADE = (60, 74, 120)
SUN = (238, 166, 52)        # muted amber


def gradient(size, c0, c1):
    """Diagonal gradient from top-left (c0) to bottom-right (c1)."""
    w, h = size
    g = Image.new("RGB", (w, h))
    px = g.load()
    for y in range(h):
        for x in range(w):
            t = (x + y) / float(w + h - 2)
            px[x, y] = tuple(int(c0[i] + (c1[i] - c0[i]) * t) for i in range(3))
    return g


def shape_mask():
    """Circle with the top-right corner left square."""
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    d.ellipse([0, 0, S - 1, S - 1], fill=255)
    d.rounded_rectangle([S // 2, 0, S - 1, S // 2], radius=int(3 * K), fill=255)
    d.rectangle([S // 2, int(3 * K), S - 1, S // 2], fill=255)
    d.rectangle([S // 2, 0, S - int(3 * K), S // 2], fill=255)
    return m


def main():
    small = 258  # gradients are computed small and scaled up (fast, still smooth)
    outer = gradient((small, small), OUTER_TL, OUTER_BR).resize((S, S), Image.BICUBIC)
    icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    icon.paste(outer, (0, 0), shape_mask())

    # pale inner disc, slightly offset like the stock icons' inner faces
    r = int(33 * K)
    cx, cy = S // 2, S // 2
    inner = gradient((small, small), INNER_TL, INNER_BR).resize((2 * r, 2 * r), Image.BICUBIC)
    dm = Image.new("L", (2 * r, 2 * r), 0)
    ImageDraw.Draw(dm).ellipse([0, 0, 2 * r - 1, 2 * r - 1], fill=255)
    icon.paste(inner, (cx - r, cy - r), dm)

    d = ImageDraw.Draw(icon)
    u = K * 1.1  # glyph unit
    # sun peeking out top-left
    sx, sy, sr = cx - 7 * u, cy - 7 * u, 10 * u
    import math
    for i in range(8):
        a = math.pi * 2 * i / 8 + math.pi / 8
        x0, y0 = sx + math.cos(a) * (sr + 3 * u), sy + math.sin(a) * (sr + 3 * u)
        x1, y1 = sx + math.cos(a) * (sr + 7.5 * u), sy + math.sin(a) * (sr + 7.5 * u)
        d.line([x0, y0, x1, y1], fill=SUN, width=int(2.6 * u))
    d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=SUN)
    # cloud in front, bottom-right
    def puff(x, y, r, col):
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)
    for col, dy in ((GLYPH_SHADE, 1.4 * u), (GLYPH, 0)):
        bx, by = cx + 3 * u, cy + 7 * u + dy
        puff(bx - 10 * u, by + 1 * u, 7.5 * u, col)
        puff(bx + 0.5 * u, by - 4.5 * u, 10 * u, col)
        puff(bx + 11 * u, by + 1.5 * u, 7 * u, col)
        d.rounded_rectangle([bx - 17 * u, by + 1 * u, bx + 18 * u, by + 8.5 * u], radius=3.7 * u, fill=col)

    # keep everything inside the outer shape
    alpha = ImageChops.multiply(icon.split()[3], shape_mask())
    icon.putalpha(alpha)

    os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
    for size in (86, 108, 128, 172, 256):
        icon.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "icons", "%d.png" % size))
    icon.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "logo-preview.png"))
    print("icons written to", os.path.join(OUT, "icons"))


if __name__ == "__main__":
    main()
