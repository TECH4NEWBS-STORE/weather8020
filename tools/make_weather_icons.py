# Draws Weather8020's in-app weather glyphs (flat, colourful, readable at 40 px on a
# dark Sailfish background). Output: <out>/weather/*.png, alert-*.png, arrow.png
import math
import os
import sys
from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else "qml/images"
N = 128            # output size
S = N * 4          # drawn large, scaled down for smooth edges
U = S / 100.0      # 1 unit = 1% of the canvas

SUN = (255, 196, 61)
SUN_RAY = (255, 176, 40)
MOON = (236, 232, 214)
CLOUD = (232, 238, 246)
CLOUD_SHADE = (196, 206, 220)
DARK = (148, 160, 178)
DARK_SHADE = (118, 128, 146)
RAIN = (88, 172, 255)
SNOW = (255, 255, 255)
BOLT = (255, 214, 64)
FOG = (200, 208, 220)


def canvas():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def circle(d, cx, cy, r, fill):
    d.ellipse([(cx - r) * U, (cy - r) * U, (cx + r) * U, (cy + r) * U], fill=fill)


def sun(d, cx=50, cy=50, r=20, rays=True):
    if rays:
        for i in range(8):
            a = math.pi * 2 * i / 8
            x0, y0 = cx + math.cos(a) * (r + 6), cy + math.sin(a) * (r + 6)
            x1, y1 = cx + math.cos(a) * (r + 15), cy + math.sin(a) * (r + 15)
            d.line([x0 * U, y0 * U, x1 * U, y1 * U], fill=SUN_RAY, width=int(6 * U))
            circle(d, x0, y0, 3, SUN_RAY)
            circle(d, x1, y1, 3, SUN_RAY)
    circle(d, cx, cy, r, SUN)


def moon(im, cx=50, cy=50, r=24):
    m = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(m)
    md.ellipse([(cx - r) * U, (cy - r) * U, (cx + r) * U, (cy + r) * U], fill=255)
    rr = r * 0.85
    ox, oy = cx + r * 0.55, cy - r * 0.45
    md.ellipse([(ox - rr) * U, (oy - rr) * U, (ox + rr) * U, (oy + rr) * U], fill=0)
    im.paste(Image.new("RGBA", (S, S), MOON + (255,)), (0, 0), m)


def cloud(d, cx=52, cy=56, w=1.0, fill=CLOUD, shade=CLOUD_SHADE):
    # base bar + three puffs, with a slightly darker underside
    def puffs(col, dy):
        circle(d, cx - 18 * w, cy + 4 * w + dy, 13 * w, col)
        circle(d, cx - 2 * w, cy - 6 * w + dy, 18 * w, col)
        circle(d, cx + 17 * w, cy + 3 * w + dy, 14 * w, col)
        d.rounded_rectangle([(cx - 31 * w) * U, (cy + 2 * w + dy) * U, (cx + 31 * w) * U, (cy + 17 * w + dy) * U],
                            radius=int(7.5 * w * U), fill=col)
    puffs(shade, 2.5 * w)
    puffs(fill, 0)


def drops(d, xs, y0, length=12, color=RAIN, width=5):
    for x in xs:
        d.line([x * U, y0 * U, (x - 4) * U, (y0 + length) * U], fill=color, width=int(width * U))
        circle(d, x - 4, y0 + length, width / 2.0, color)
        circle(d, x, y0, width / 2.0, color)


def flakes(d, pts, r=4.2):
    for (x, y) in pts:
        for i in range(3):
            a = math.pi * i / 3
            dx, dy = math.cos(a) * r, math.sin(a) * r
            d.line([(x - dx) * U, (y - dy) * U, (x + dx) * U, (y + dy) * U], fill=SNOW, width=int(2.4 * U))
        circle(d, x, y, 1.6, SNOW)


def bolt(d, x=52, y=66):
    pts = [(x + 2, y), (x - 9, y + 17), (x - 1, y + 17), (x - 6, y + 32), (x + 10, y + 11), (x + 1, y + 11), (x + 6, y)]
    d.polygon([(px * U, py * U) for px, py in pts], fill=BOLT)


def save(im, name, folder="weather"):
    path = os.path.join(OUT, folder) if folder else OUT
    os.makedirs(path, exist_ok=True)
    im.resize((N, N), Image.LANCZOS).save(os.path.join(path, name + ".png"))


def make():
    # clear
    im, d = canvas(); sun(d); save(im, "clear-day")
    im, d = canvas(); moon(im); save(im, "clear-night")
    # mostly clear / partly cloudy (day & night)
    for kind, scale in (("mostly", 0.62), ("partly", 0.8)):
        im, d = canvas(); sun(d, 38, 36, 17); cloud(d, 58, 62, scale); save(im, kind + "-day")
        im, d = canvas(); moon(im, 38, 36, 21); d = ImageDraw.Draw(im); cloud(d, 58, 62, scale); save(im, kind + "-night")
    # cloudy / overcast
    im, d = canvas(); cloud(d, 50, 52, 1.15); save(im, "cloudy")
    im, d = canvas(); cloud(d, 60, 42, 0.8, DARK, DARK_SHADE); cloud(d, 46, 58, 1.0); save(im, "overcast")
    # fog
    im, d = canvas(); cloud(d, 50, 36, 0.95)
    for i, (x0, x1) in enumerate(((16, 74), (28, 86), (18, 66))):
        y = 66 + i * 10
        d.rounded_rectangle([x0 * U, y * U, x1 * U, (y + 5) * U], radius=int(2.5 * U), fill=FOG)
    save(im, "fog")
    # drizzle / rain / heavy rain
    im, d = canvas(); cloud(d, 50, 40); drops(d, [38, 56, 74], 70, 8, width=4); save(im, "drizzle")
    im, d = canvas(); cloud(d, 50, 40); drops(d, [34, 50, 66, 82], 68, 16); save(im, "rain")
    im, d = canvas(); cloud(d, 50, 40, 1.0, DARK, DARK_SHADE); drops(d, [28, 42, 56, 70, 84], 66, 22, width=5.5); save(im, "heavy-rain")
    # freezing rain / sleet
    im, d = canvas(); cloud(d, 50, 40); drops(d, [36, 66], 68, 16); flakes(d, [(52, 76), (82, 80)]); save(im, "sleet")
    # snow
    im, d = canvas(); cloud(d, 50, 40); flakes(d, [(32, 72), (52, 80), (72, 72), (42, 92), (64, 92)]); save(im, "snow")
    # showers (day/night)
    im, d = canvas(); sun(d, 36, 30, 15); cloud(d, 56, 50, 0.85); drops(d, [44, 60, 76], 74, 14); save(im, "showers-day")
    im, d = canvas(); moon(im, 36, 30, 18); d = ImageDraw.Draw(im); cloud(d, 56, 50, 0.85); drops(d, [44, 60, 76], 74, 14); save(im, "showers-night")
    im, d = canvas(); sun(d, 36, 30, 15); cloud(d, 56, 50, 0.85); flakes(d, [(42, 80), (60, 88), (78, 80)]); save(im, "snow-showers-day")
    im, d = canvas(); moon(im, 36, 30, 18); d = ImageDraw.Draw(im); cloud(d, 56, 50, 0.85); flakes(d, [(42, 80), (60, 88), (78, 80)]); save(im, "snow-showers-night")
    # thunder
    im, d = canvas(); cloud(d, 50, 38, 1.0, DARK, DARK_SHADE); bolt(d, 52, 60); drops(d, [30, 76], 66, 12); save(im, "thunder")

    # warning triangles in the three MeteoAlarm colours
    for name, col in (("yellow", (255, 204, 0)), ("orange", (255, 136, 0)), ("red", (240, 60, 50))):
        im, d = canvas()
        tri = [(50, 10), (94, 88), (6, 88)]
        d.polygon([(x * U, y * U) for x, y in tri], fill=col)
        d.rounded_rectangle([45 * U, 34 * U, 55 * U, 66 * U], radius=int(5 * U), fill=(30, 20, 10))
        circle(d, 50, 77, 5.5, (30, 20, 10))
        save(im, "alert-" + name, None)

    # wind arrow pointing up (rotated in QML to where the wind blows)
    im, d = canvas()
    d.polygon([(50 * U, 8 * U), (80 * U, 58 * U), (56 * U, 50 * U), (56 * U, 92 * U), (44 * U, 92 * U), (44 * U, 50 * U), (20 * U, 58 * U)],
              fill=(255, 255, 255))
    save(im, "arrow", None)

    # small rain drop for chance-of-rain labels
    im, d = canvas()
    d.polygon([(50 * U, 6 * U), (78 * U, 58 * U), (22 * U, 58 * U)], fill=RAIN)
    circle(d, 50, 64, 28, RAIN)
    save(im, "drop", None)


if __name__ == "__main__":
    make()
    print("weather icons written to", OUT)
