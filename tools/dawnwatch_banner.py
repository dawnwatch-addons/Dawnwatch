#!/usr/bin/env python3
"""Paint Dawnwatch's banner : Theramore at a crimson dawn, for the band at the top of the hub.

An original painting made here from shapes, light and noise ; nothing is copied from the game or elsewhere. Theramore
as everyone knows it : a stone citadel on an isle, a great tower over it, round towers on the walls, ships at the
quays, the marsh across the water ; here at sunrise, the guild's hour.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_banner.py

Writes addons\\Dawnwatch\\Media\\banner.tga (1024 x 128, 32-bit) and docs\\dawnwatch-banner.png to look at.
The hub shows rows 20 to 108 of it, 948 pixels wide : the left third is kept dark for the guild's name, the
right fifth lies under the Rally for Backup button.
"""
import math
import os
import random
import struct

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "addons", "Dawnwatch", "Media")
DOCS = os.path.join(ROOT, "docs")

W, H = 1024, 128
K = 3                      # painted this many times larger, then shrunk
HORIZON = 84
SUN = (700, 80)
OX = -46                   # the citadel and the quays, moved this far left of where they were drawn


def P(x, y):
    return (x * K, y * K)


def Q(x, y):
    """A point of the citadel or the quays."""
    return ((x + OX) * K, y * K)


def mix(a, b, t):
    return tuple(int(round(p + (q - p) * t)) for p, q in zip(a, b))


def ramp(stops, y):
    for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
        if y0 <= y <= y1:
            return mix(c0, c1, (y - y0) / float(max(1e-6, y1 - y0)))
    return stops[-1][1] if y > stops[-1][0] else stops[0][1]


def layer():
    return Image.new("RGBA", (W * K, H * K), (0, 0, 0, 0))


def mask():
    return Image.new("L", (W * K, H * K), 0)


def paint(base, m, colour, alpha=1.0):
    """Paint `colour` (a colour or an image) through mask m onto base."""
    if isinstance(colour, tuple):
        colour = Image.new("RGBA", base.size, colour + (255,))
    if alpha < 1:
        m = m.point(lambda v: int(v * alpha))
    base.paste(colour, (0, 0), m)


def sky():
    image = Image.new("RGBA", (W * K, H * K))
    draw = ImageDraw.Draw(image)
    stops = [(0, (20, 5, 16)), (24, (60, 12, 32)), (46, (136, 26, 38)), (64, (214, 72, 44)), (76, (250, 150, 72)), (HORIZON, (255, 214, 128))]
    for y in range(H * K):
        draw.line([(0, y), (W * K, y)], fill=ramp(stops, y / K) + (255,))
    # the sun's glow, wide and soft
    glow = Image.new("L", (W * K, H * K), 0)
    gd = ImageDraw.Draw(glow)
    sx, sy = SUN
    for radius in range(340, 0, -4):
        value = int(255 * (1 - radius / 340.0) ** 2.2)
        gd.ellipse((P(sx - radius * 1.6, sy - radius) + P(sx + radius * 1.6, sy + radius)), fill=value)
    paint(image, glow, (255, 196, 110), 0.85)
    return image


def clouds(image, rng):
    """Long thin clouds, dark above, lit from below near the sun."""
    for _ in range(26):
        y = rng.uniform(10, 70)
        x = rng.uniform(-60, W)
        length = rng.uniform(90, 320)
        thick = rng.uniform(1.6, 4.5)
        near = max(0.0, 1 - abs(x + length / 2 - SUN[0]) / 520.0)
        low = y / 70.0
        body = mix((52, 16, 34), (150, 52, 58), low)
        lit = mix(body, (255, 168, 112), near * (0.35 + 0.65 * low))
        m = mask()
        ImageDraw.Draw(m).ellipse(P(x, y - thick) + P(x + length, y + thick), fill=255)
        m = m.filter(ImageFilter.GaussianBlur(K * thick * 0.9))
        paint(image, m, body, 0.75)
        rim = mask()
        ImageDraw.Draw(rim).ellipse(P(x + length * 0.08, y + thick * 0.2) + P(x + length * 0.92, y + thick * 1.1), fill=255)
        rim = rim.filter(ImageFilter.GaussianBlur(K * 1.2))
        paint(image, rim, lit, 0.7)


def sun(image):
    sx, sy = SUN
    m = mask()
    ImageDraw.Draw(m).ellipse(P(sx - 19, sy - 19) + P(sx + 19, sy + 19), fill=255)
    paint(image, m.filter(ImageFilter.GaussianBlur(K * 2)), (255, 236, 176))
    core = mask()
    ImageDraw.Draw(core).ellipse(P(sx - 14, sy - 14) + P(sx + 14, sy + 14), fill=255)
    paint(image, core.filter(ImageFilter.GaussianBlur(K)), (255, 250, 222))


def hills(image, rng):
    """The marsh across the water : low hazy hills and the crowns of mangroves, nearer ones darker."""
    for depth, (colour, top, bottom, x0, x1) in enumerate([
        ((122, 52, 58), 72, HORIZON, -10, 470),
        ((84, 30, 42), 76, HORIZON, -10, 380),
    ]):
        points = [P(x0, HORIZON + 1)]
        x = x0
        while x < x1:
            points.append(P(x, top + rng.uniform(0, bottom - top) * (0.4 + 0.6 * abs(math.sin(x / 47.0)))))
            x += rng.uniform(6, 14)
        points.append(P(x1, HORIZON + 1))
        m = mask()
        ImageDraw.Draw(m).polygon(points, fill=255)
        trees = ImageDraw.Draw(m)
        for _ in range(int((x1 - x0) / 9)):
            tx = rng.uniform(x0, x1)
            ty = top + rng.uniform(-3, 4)
            r = rng.uniform(2.5, 6.5)
            trees.ellipse(P(tx - r * 1.4, ty - r) + P(tx + r * 1.4, ty + r * 0.6), fill=255)
        paint(image, m.filter(ImageFilter.GaussianBlur(K * (1.4 - depth * 0.3))), colour)


def crenels(draw, x0, x1, y, step=4.0, tooth=2.2, high=2.4):
    x = x0
    while x + tooth <= x1:
        draw.rectangle(Q(x, y - high) + Q(x + tooth, y), fill=255)
        x += step


def tower(draw, cx, half, top, roof, flag=None):
    draw.rectangle(Q(cx - half, top) + Q(cx + half, HORIZON), fill=255)
    if roof:
        draw.polygon([Q(cx - half - 1.4, top), Q(cx + half + 1.4, top), Q(cx, top - roof)], fill=255)
    else:
        crenels(draw, cx - half, cx + half + 1, top, step=3.2, tooth=1.8, high=2.2)
    if flag:
        tip = top - (roof or 3)
        draw.line(Q(cx, tip) + Q(cx, tip - 7), fill=255, width=K)
        draw.polygon([Q(cx, tip - 7), Q(cx + 6 * flag, tip - 5.5), Q(cx, tip - 4)], fill=255)


def far_shore(image):
    m = mask()
    ImageDraw.Draw(m).rectangle(P(740, HORIZON - 1.6) + P(W, HORIZON + 0.5), fill=255)
    paint(image, m.filter(ImageFilter.GaussianBlur(K * 0.8)), (150, 60, 62), 0.8)


def citadel():
    """Theramore's walls, towers and keep, as one silhouette ; and where its windows are lit."""
    m = mask()
    d = ImageDraw.Draw(m)
    # the isle under it
    d.polygon([Q(352, HORIZON + 1), Q(372, 79), Q(430, 77), Q(560, 76.5), Q(690, 77.5), Q(742, 80), Q(760, HORIZON + 1)], fill=255)
    # houses in the lower town, west of the walls
    for x, w, h in [(360, 12, 5), (374, 10, 6), (386, 14, 5), (402, 9, 7)]:
        d.rectangle(Q(x, 79 - h) + Q(x + w, 80), fill=255)
        d.polygon([Q(x - 1.5, 79 - h), Q(x + w + 1.5, 79 - h), Q(x + w / 2.0, 79 - h - 5)], fill=255)
    # the curtain wall, crenellated, and the round towers along it
    d.rectangle(Q(416, 68) + Q(712, HORIZON), fill=255)
    crenels(d, 416, 712, 68)
    for cx, top, roof, flag in [(420, 56, 10, 1), (472, 60, 0, None), (650, 58, 9, -1), (708, 55, 10, 1)]:
        tower(d, cx, 6.5, top, roof, flag)
    # the keep : a great block, its own towers, and the great tower over everything
    d.rectangle(Q(486, 48) + Q(612, HORIZON), fill=255)
    crenels(d, 486, 612, 48, step=4.6, tooth=2.6, high=3)
    tower(d, 494, 7, 38, 11, -1)
    tower(d, 604, 7.5, 36, 12, 1)
    d.rectangle(Q(531, 30) + Q(569, 48), fill=255)          # the hall's upper storey
    crenels(d, 531, 569, 30, step=4.2, tooth=2.4, high=2.6)
    tower(d, 550, 9.5, 18, 0, None)                         # the great tower
    d.rectangle(Q(544, 12) + Q(556, 18), fill=255)
    d.polygon([Q(541, 12), Q(559, 12), Q(550, -4)], fill=255)
    d.line(Q(550, -4) + Q(550, -9), fill=255, width=K)
    # the gatehouse and the stair down to the quays
    d.rectangle(Q(624, 60) + Q(640, HORIZON), fill=255)
    crenels(d, 624, 641, 60, step=3.4, tooth=2, high=2.4)
    # the quays : piers on posts, and three ships
    for y, x0, x1 in [(81, 700, 770), (82.5, 712, 790)]:
        d.rectangle(Q(x0, y) + Q(x1, y + 0.9), fill=255)
        for x in range(int(x0), int(x1), 9):
            d.rectangle(Q(x, y) + Q(x + 0.9, HORIZON + 2), fill=255)
    for cx, size, masts in [(652, 1.0, 3), (694, 0.8, 2), (774, 0.55, 2)]:
        ship(d, cx, size, masts)
    lights = []
    rng = random.Random(7)
    for x0, x1, y0, y1, count in [(488, 610, 52, 74, 10), (532, 568, 33, 46, 4), (543, 557, 20, 28, 2), (420, 700, 71, 79, 9), (360, 410, 74, 79, 4)]:
        for _ in range(count):
            lights.append((rng.uniform(x0, x1) + OX, rng.uniform(y0, y1)))
    return m, lights


def ship(d, cx, size, masts):
    s = size
    d.polygon([Q(cx - 22 * s, 78), Q(cx + 22 * s, 78), Q(cx + 16 * s, 84), Q(cx - 18 * s, 84)], fill=255)
    d.polygon([Q(cx + 14 * s, 78), Q(cx + 22 * s, 78), Q(cx + 22 * s, 74.5), Q(cx + 14 * s, 75.5)], fill=255)  # the stern castle
    for index in range(masts):
        mx = cx + (-11 + 11 * index) * s
        top = 78 - (34 - 6 * abs(index - 1)) * s
        d.line(Q(mx, 78) + Q(mx, top), fill=255, width=max(1, int(K * 0.9)))
        for yard in (0.32, 0.62):
            y = top + (78 - top) * yard
            half = 8 * s * (1.1 - yard * 0.4)
            d.line(Q(mx - half, y) + Q(mx + half, y), fill=255, width=max(1, int(K * 0.7)))
            d.polygon([Q(mx - half, y), Q(mx + half, y), Q(mx + half * 0.8, y + 5 * s), Q(mx - half * 0.8, y + 5 * s)], fill=255)
        d.line(Q(mx, top) + Q(cx + 24 * s, 78), fill=150, width=1)
        d.line(Q(mx, top) + Q(cx - 24 * s, 78.5), fill=150, width=1)
    d.line(Q(cx - 22 * s, 78) + Q(cx - 32 * s, 74), fill=255, width=max(1, int(K * 0.8)))  # the bowsprit


def sea(image, rng, silhouette):
    draw = ImageDraw.Draw(image)
    for y in range(HORIZON * K, H * K):
        t = (y / K - HORIZON) / float(H - HORIZON)
        draw.line([(0, y), (W * K, y)], fill=mix((150, 58, 52), (16, 5, 12), t ** 0.7) + (255,))
    # the citadel in the water, dim and broken by the waves
    below = silhouette.crop((0, 0, W * K, HORIZON * K)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    reflection = mask()
    reflection.paste(below.crop((0, 0, W * K, (H - HORIZON) * K)), (0, HORIZON * K))
    stripes = mask()
    sd = ImageDraw.Draw(stripes)
    for y in range(HORIZON * K, H * K, 2):
        if rng.random() < 0.72:
            sd.line([(0, y), (W * K, y)], fill=255)
    reflection = ImageChops.multiply(reflection.filter(ImageFilter.GaussianBlur(K * 0.8)), stripes)
    paint(image, reflection, (34, 10, 18), 0.55)
    # the sun's road on the water
    sx = SUN[0]
    road = mask()
    rd = ImageDraw.Draw(road)
    for _ in range(420):
        y = rng.uniform(HORIZON + 0.5, H)
        t = (y - HORIZON) / float(H - HORIZON)
        spread = 14 + 70 * t
        x = sx + rng.gauss(0, spread * 0.45)
        length = rng.uniform(3, 14) * (1 - 0.5 * t)
        value = int(255 * (1 - t) ** 1.3 * rng.uniform(0.5, 1))
        rd.line(P(x - length, y) + P(x + length, y), fill=value, width=K)
    paint(image, road.filter(ImageFilter.GaussianBlur(K * 0.4)), (255, 214, 140))
    # small waves catching the light elsewhere
    glints = mask()
    gd = ImageDraw.Draw(glints)
    for _ in range(260):
        y = rng.uniform(HORIZON + 1, H)
        x = rng.uniform(0, W)
        far = 1 - abs(x - sx) / 700.0
        if far <= 0:
            continue
        length = rng.uniform(2, 7)
        gd.line(P(x - length, y) + P(x + length, y), fill=int(120 * far * rng.uniform(0.4, 1)), width=K)
    paint(image, glints, (246, 142, 108))


def compose():
    rng = random.Random(1201)
    image = sky()
    clouds(image, rng)
    sun(image)
    hills(image, rng)
    far_shore(image)
    silhouette, lights = citadel()
    sea(image, rng, silhouette)
    # the citadel : dark against the sun, a little warmer at the edges the light wraps round
    halo = silhouette.filter(ImageFilter.GaussianBlur(K * 2.2))
    paint(image, ImageChops.subtract(halo, silhouette), (255, 170, 96), 0.35)
    soft = silhouette.filter(ImageFilter.GaussianBlur(K * 0.35))
    paint(image, soft, (30, 9, 17))
    # the haze of morning over its foot
    haze = mask()
    hd = ImageDraw.Draw(haze)
    for y in range(int(70 * K), int((HORIZON + 2) * K)):
        hd.line([(0, y), (W * K, y)], fill=int(90 * ((y / K - 70) / (HORIZON + 2 - 70)) ** 2))
    paint(image, ImageChops.multiply(haze, soft), (186, 84, 70), 0.6)
    # lit windows
    lit = mask()
    ld = ImageDraw.Draw(lit)
    for x, y in lights:
        ld.rectangle(P(x, y) + P(x + 1.1, y + 1.6), fill=255)
    lit = ImageChops.multiply(lit, silhouette)
    paint(image, lit.filter(ImageFilter.GaussianBlur(K * 0.9)), (255, 170, 80), 0.8)
    paint(image, lit, (255, 222, 140))
    # the guild's name stands on the left : night is kept there
    shade = mask()
    sd = ImageDraw.Draw(shade)
    for x in range(0, int(440 * K)):
        t = x / (440.0 * K)
        sd.line([(x, 0), (x, H * K)], fill=int(220 * (1 - t) ** 1.6))
    paint(image, shade, (10, 3, 8))
    # a little grain, as on a painted thing
    grain = Image.effect_noise((W * K, H * K), 22).point(lambda v: max(0, min(255, v - 128 + 128)))
    noisy = Image.merge("RGBA", [grain, grain, grain, Image.new("L", grain.size, 18)])
    image = Image.alpha_composite(image, noisy)
    out = image.convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    return out.convert("RGBA")


def write_tga(path, image):
    """32-bit, uncompressed, bottom row first."""
    width, height = image.size
    data = image.tobytes()
    body = bytearray()
    for y in range(height - 1, -1, -1):
        row = data[y * width * 4:(y + 1) * width * 4]
        for x in range(0, len(row), 4):
            body += bytes((row[x + 2], row[x + 1], row[x], row[x + 3]))
    with open(path, "wb") as handle:
        handle.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x08) + bytes(body))


def main():
    banner = compose()
    write_tga(os.path.join(MEDIA, "banner.tga"), banner)
    sheet = Image.new("RGBA", (W, H + 8 + 88), (24, 10, 12, 255))
    sheet.paste(banner, (0, 0))
    sheet.paste(banner.crop((0, 20, 948, 108)), (0, H + 8))
    sheet.save(os.path.join(DOCS, "dawnwatch-banner.png"))
    print("banner.tga written, and docs\\dawnwatch-banner.png")


if __name__ == "__main__":
    main()
