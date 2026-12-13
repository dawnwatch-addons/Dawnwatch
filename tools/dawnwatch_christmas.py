#!/usr/bin/env python3
"""Draw Dawnwatch's Christmas look : a pine garland with snow on it, crimson bows, baubles, the bulbs and their
glow, holly, a Santa hat for the crest, a stack of gifts and two kinds of snowflake. Original drawings made here
from shapes, in Crimson Dawn's crimson and gold ; nothing is copied from the game or from another addon.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_christmas.py

Every piece is drawn in the window's own units (what UI\\Christmas.lua places it at), eight canvas pixels to a
unit, then shrunk to its texture. Writes into addons\\Dawnwatch\\Media (32-bit TGA, sizes that are powers of two) :
    xmas_swag.tga      512 x 128   one swag of the garland across the top, 180 x 48 (stretched to fit the window)
    xmas_side.tga      128 x 512   a strand hanging down a side, 30 x 200 (the right one is this one mirrored)
    xmas_bow.tga       128 x 128   a crimson bow with a gold rim, 30 x 26
    xmas_baubles.tga   256 x 64    four baubles side by side (crimson, gold, silver, sapphire), each 14 x 17
    xmas_bulb.tga       32 x 64    a bulb of a string of lights, grey, tinted in the game, 7 x 12
    xmas_glow.tga       64 x 64    a bulb's glow, white, drawn added and tinted
    xmas_holly.tga      64 x 64    a sprig of holly, 26 x 22
    xmas_hat.tga       256 x 256   the Santa hat on the crest, 74 x 56
    xmas_gifts.tga     256 x 256   a stack of three gifts, 72 x 60 (the left one is this one mirrored)
    xmas_flake.tga      16 x 16    a soft snowflake
    xmas_star.tga       32 x 32    a six-armed snow crystal
    xmas_sleigh.tga    256 x 128   Santa's sleigh seen from its side, facing right, 96 x 48 (mirrored to fly left) ;
                                   Great-father Winter (the game's own model) sits in it, hidden below the waist
    xmas_reins.tga     256 x 128   two reins with gold bells, from the sleigh up to the reindeer, 72 x 28
and docs\\dawnwatch-christmas-art.png, a sheet of all of them at the size the window draws them, to look at.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dawnwatch_art import DOCS, MEDIA, write_tga  # noqa: E402  (the same TGA writer as the other images)

SS = 8  # canvas pixels to one of the window's units

CRIMSON = (156, 20, 30)
CRIMSON_DARK = (88, 8, 14)
CRIMSON_LIGHT = (212, 58, 62)
GOLD = (214, 168, 70)
GOLD_LIGHT = (250, 220, 130)
GOLD_DARK = (128, 92, 34)
SNOW = (244, 248, 255)
SNOW_SHADE = (176, 194, 222)


def lerp(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


class Piece:
    """A canvas measured in the window's units."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.image = Image.new("RGBA", (int(w * SS), int(h * SS)), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)

    @staticmethod
    def p(x, y):
        return (x * SS, y * SS)

    def line(self, points, colour, width):
        self.draw.line([self.p(*q) for q in points], fill=colour + (255,) if len(colour) == 3 else colour,
                       width=max(1, int(round(width * SS))), joint="curve")

    def ellipse(self, cx, cy, rx, ry, colour, outline=None, width=0.0):
        box = (SS * (cx - rx), SS * (cy - ry), SS * (cx + rx), SS * (cy + ry))
        self.draw.ellipse(box, fill=None if colour is None else (colour + (255,) if len(colour) == 3 else colour),
                          outline=None if outline is None else outline + (255,), width=max(1, int(round(width * SS))) if outline else 0)

    def polygon(self, points, colour, outline=None, width=0.0):
        self.draw.polygon([self.p(*q) for q in points], fill=colour + (255,) if len(colour) == 3 else colour)
        if outline:
            self.line(list(points) + [points[0]], outline, width)

    def layer(self):
        """A see-through layer of the same size, to be blurred or faded and laid on top."""
        return Image.new("RGBA", self.image.size, (0, 0, 0, 0))

    def lay(self, layer, blur=0.0):
        if blur:
            layer = layer.filter(ImageFilter.GaussianBlur(blur * SS))
        self.image.alpha_composite(layer)


def finish(piece, tw, th, ground):
    """Shrunk to its texture. Clear pixels keep `ground` as their colour, so the game's filtering draws no dark
    fringe round the edges."""
    small = piece.image.convert("RGBa").resize((tw, th), Image.Resampling.LANCZOS).convert("RGBA")
    clear = small.getchannel("A").point(lambda v: 255 if v == 0 else 0)
    small.paste(Image.new("RGBA", small.size, ground + (0,)), mask=clear)
    return small


def bezier(points, steps=60):
    """A curve through the control points (any count), as a list of points."""
    out = []
    for i in range(steps + 1):
        t = i / steps
        pts = list(points)
        while len(pts) > 1:
            pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]) for a, b in zip(pts, pts[1:])]
        out.append(pts[0])
    return out


def walk(path, step):
    """Points every `step` units along a path, with the direction there : (x, y, dx, dy)."""
    out, carry = [], 0.0
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        if length == 0:
            continue
        dx, dy = (x1 - x0) / length, (y1 - y0) / length
        at = carry
        while at <= length:
            out.append((x0 + dx * at, y0 + dy * at, dx, dy))
            at += step
        carry = at - length
    return out


# --- the garland ----------------------------------------------------------------------------------------------

def pine(piece, path, thickness, rng, snow=1.0, frost=0.5, outward=None):
    """A rope of pine round `path`: a dark branch, needles in three passes from dark to light (the last with frost on
    the tips that point up), then drifts of snow lying in it on the side that is up (or `outward`, a direction, for
    a strand that hangs)."""
    piece.line(path, (58, 40, 24), thickness * 0.2)
    passes = (((12, 42, 24), (20, 58, 32), 1.0, 1.0, 3),
              ((24, 78, 40), (34, 98, 50), 0.85, 0.9, 2),
              ((50, 120, 60), (78, 152, 80), 0.55, 0.45, 1))
    for low, high, reach, density, count in passes:
        for x, y, dx, dy in walk(path, 0.42):
            if rng.random() > density:
                continue
            for _ in range(count):
                angle = math.atan2(dy, dx) + rng.choice((-1, 1)) * rng.uniform(0.35, 2.75)
                length = thickness * 0.52 * reach * rng.uniform(0.7, 1.12)
                sx, sy = x + rng.gauss(0, thickness * 0.07), y + rng.gauss(0, thickness * 0.07)
                ex, ey = sx + math.cos(angle) * length, sy + math.sin(angle) * length
                piece.line([(sx, sy), (ex, ey)], lerp(low, high, rng.random()), 0.5)
                if count == 1 and math.sin(angle) < -0.3 and rng.random() < frost:
                    piece.line([(sx + (ex - sx) * 0.62, sy + (ey - sy) * 0.62), (ex, ey)], lerp(SNOW_SHADE, SNOW, rng.random()), 0.5)
    if snow <= 0:
        return
    # snow lies in drifts of every length : how much there is follows a smoothed random line along the rope, and
    # where there is enough, overlapping flat lumps make one drift, lying in the needles.
    knots = [rng.random() for _ in range(200)]

    def amount(at):
        i, f = int(at / 2.6), (at / 2.6) % 1.0
        f = (1 - math.cos(f * math.pi)) / 2
        return knots[i % 200] * (1 - f) + knots[(i + 1) % 200] * f

    shade, white = piece.layer(), piece.layer()
    ds, dw = ImageDraw.Draw(shade), ImageDraw.Draw(white)
    along = 0.0
    for x, y, dx, dy in walk(path, 0.3):
        along += 0.3
        much = amount(along) - (1.0 - 0.45 * snow)
        if much <= 0:
            continue
        nx, ny = (dy, -dx) if dy < 0 or (dy == 0 and -dx < 0) else (-dy, dx)
        if ny > 0:
            nx, ny = -nx, -ny
        if outward:
            nx, ny = outward
        out = thickness * (0.16 + 0.08 * rng.random())
        cx, cy = x + nx * out, y + ny * out
        rx = 0.4 + 2.6 * min(0.4, much) * rng.uniform(0.85, 1.1)
        ry = rx * 0.48
        ds.ellipse((SS * (cx - rx), SS * (cy - ry + 0.5), SS * (cx + rx), SS * (cy + ry + 0.5)), fill=SNOW_SHADE + (255,))
        dw.ellipse((SS * (cx - rx * 0.95), SS * (cy - ry), SS * (cx + rx * 0.95), SS * (cy + ry * 0.75)), fill=SNOW + (255,))
    piece.lay(shade, 0.14)
    piece.lay(white, 0.07)


def swag():
    """One swag: hung at its two ends on the window's top edge, 24 units deep in the middle. Its top is 10 units
    above the window's edge, so the ends sit on the edge with their snow above it."""
    piece, rng = Piece(180, 48), random.Random(1201)
    ends, deepest = 11.0, 34.0
    path = [(x, ends + (deepest - ends) * (1 - (2 * x / 180 - 1) ** 2)) for x in [i * 1.0 - 6 for i in range(193)]]
    pine(piece, path, 16.0, rng)
    return finish(piece, 512, 128, (20, 60, 32))


def side():
    """A strand down a side of the window, held at three points, swinging out 7 units between them. Its line is 15
    units in, so that line lies on the window's edge."""
    piece, rng = Piece(30, 200), random.Random(1202)
    path = [(15 - 7 * abs(math.sin(math.pi * y / 100)), y) for y in [i * 1.0 - 4 for i in range(209)]]
    pine(piece, path, 13.0, rng, snow=0.0, frost=0.35)
    return finish(piece, 128, 512, (20, 60, 32))


# --- bows, baubles, lights, holly ---------------------------------------------------------------------------

def bow():
    piece = Piece(30, 26)
    edge = 0.55
    for flip in (1, -1):
        def m(x, y):
            return (15 + flip * (x - 15), y)
        tail = [m(14, 11), m(17, 12.5), m(10.5, 25), m(8.6, 22.6), m(6.2, 25.2)]
        piece.polygon(tail, CRIMSON_DARK, GOLD, edge)
    for flip in (1, -1):
        cx = 15 - flip * 7.2
        piece.ellipse(cx, 8.4, 7.0, 5.4, CRIMSON, GOLD, edge)
        piece.ellipse(cx + flip * 1.4, 9.2, 3.6, 2.4, CRIMSON_DARK)
        piece.line(bezier([(cx - 4.6, 6.0), (cx, 3.4), (cx + 4.6, 6.0)], 20), CRIMSON_LIGHT, 1.0)
    piece.polygon([(12, 6.4), (18, 6.4), (18.6, 13.6), (11.4, 13.6)], CRIMSON, GOLD, edge)
    piece.line([(13.2, 7.6), (13.0, 12.4)], CRIMSON_LIGHT, 0.9)
    return finish(piece, 128, 128, CRIMSON_DARK)


BAUBLES = (
    ((70, 6, 12), (176, 24, 34), (240, 96, 96)),       # crimson
    ((112, 74, 16), (218, 164, 50), (255, 230, 146)),  # gold
    ((88, 94, 104), (186, 192, 202), (252, 253, 255)), # silver
    ((14, 28, 88), (42, 84, 184), (146, 186, 255)),    # sapphire
)


def bauble(dark, base, light):
    piece = Piece(14, 17)
    piece.ellipse(7, 1.6, 1.25, 1.25, None, GOLD_DARK, 0.45)
    cx, cy, r = 7.0, 10.5, 6.3
    rings = 48
    for i in range(rings):
        t = i / (rings - 1)
        colour = lerp(dark, base, min(1.0, t * 1.6)) if t < 0.62 else lerp(base, light, (t - 0.62) / 0.38)
        rr = r * (1 - t * 0.92)
        piece.ellipse(cx - r * 0.34 * t, cy - r * 0.34 * t, rr, rr, colour)
    rim = piece.layer()
    ImageDraw.Draw(rim).arc((SS * (cx - r + 0.6), SS * (cy - r + 0.6), SS * (cx + r - 0.6), SS * (cy + r - 0.6)), 20, 110,
                            fill=light + (150,), width=int(0.7 * SS))
    piece.lay(rim, 0.25)
    shine = piece.layer()
    ImageDraw.Draw(shine).ellipse((SS * (cx - 3.9), SS * (cy - 4.0), SS * (cx - 1.2), SS * (cy - 2.0)), fill=(255, 255, 255, 235))
    piece.lay(shine, 0.3)
    piece.polygon([(5.1, 2.4), (8.9, 2.4), (9.1, 4.6), (4.9, 4.6)], GOLD, GOLD_DARK, 0.35)
    piece.line([(5.8, 3.0), (5.7, 4.2)], GOLD_LIGHT, 0.5)
    return finish(piece, 64, 64, base)


def baubles():
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for index, colours in enumerate(BAUBLES):
        sheet.paste(bauble(*colours), (index * 64, 0))
    return sheet


def bulb():
    """Grey, so that the game's tint makes each one its colour ; the socket stays dark."""
    piece = Piece(7, 12)
    glass = 40
    for i in range(glass):
        t = i / (glass - 1)
        piece.ellipse(3.5 - 0.5 * t, 7.4 - 0.9 * t, 3.0 * (1 - 0.7 * t), 4.5 * (1 - 0.7 * t), lerp((196, 196, 196), (255, 255, 255), t))
    piece.polygon([(1.9, 0.2), (5.1, 0.2), (5.3, 3.6), (1.7, 3.6)], (64, 70, 62), (34, 38, 32), 0.3)
    piece.line([(2.5, 0.8), (2.4, 3.0)], (110, 118, 104), 0.45)
    return finish(piece, 32, 64, (220, 220, 220))


def glow():
    image = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    pixels = []
    for y in range(64):
        for x in range(64):
            d = math.hypot(x - 31.5, y - 31.5) / 32.0
            pixels.append((255, 255, 255, int(255 * max(0.0, math.exp(-4.2 * d * d) - 0.015))))
    image.putdata(pixels)
    return image


def leaf(piece, cx, cy, angle, length, width, fill, edge):
    """A holly leaf: an almond with spiky dips along both sides."""
    ca, sa = math.cos(angle), math.sin(angle)
    points = []
    steps = 64
    for i in range(steps):
        t = i / steps * 2 * math.pi
        x = math.cos(t) * length / 2
        y = math.sin(t) * width / 2 * (1 - 0.18 * math.cos(t) ** 2)
        dip = 1 - 0.3 * max(0.0, math.cos(t * 7)) if 0.25 < (t % math.pi) < math.pi - 0.25 else 1
        x, y = x * (0.97 + 0.03 * dip), y * dip
        points.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    piece.polygon(points, fill, edge, 0.45)
    piece.line([(cx - length / 2 * ca * 0.85, cy - length / 2 * sa * 0.85), (cx + length / 2 * ca * 0.85, cy + length / 2 * sa * 0.85)],
               (78, 152, 84), 0.4)


def holly():
    piece = Piece(26, 22)
    leaf(piece, 8.4, 13.0, math.radians(200), 15.5, 7.2, (20, 94, 44), (10, 56, 26))
    leaf(piece, 17.6, 13.0, math.radians(-20), 15.5, 7.2, (24, 104, 48), (10, 56, 26))
    leaf(piece, 13.0, 16.6, math.radians(90), 11.0, 6.0, (18, 84, 40), (10, 56, 26))
    for x, y in ((11.2, 9.6), (14.8, 9.6), (13.0, 12.2)):
        piece.ellipse(x, y, 2.4, 2.4, (190, 14, 26), (110, 6, 14), 0.3)
        piece.ellipse(x - 0.8, y - 0.8, 0.7, 0.7, (255, 150, 150))
    return finish(piece, 64, 64, (20, 94, 44))


# --- the hat, the gifts, the snow ----------------------------------------------------------------------------

def fluff(piece, outline, radius, rng, shade=True):
    """Fur: soft round tufts along an outline, shaded below."""
    under, over = piece.layer(), piece.layer()
    du, do = ImageDraw.Draw(under), ImageDraw.Draw(over)
    for x, y, _, _ in walk(outline, 0.7):
        r = radius * rng.uniform(0.75, 1.1)
        if shade:
            du.ellipse((SS * (x - r), SS * (y - r + 0.7), SS * (x + r), SS * (y + r + 0.7)), fill=(186, 196, 214, 255))
        do.ellipse((SS * (x - r * 0.95), SS * (y - r), SS * (x + r * 0.95), SS * (y + r * 0.9)), fill=(250, 250, 252, 255))
    piece.lay(under, 0.15)
    piece.lay(over, 0.08)


def hat():
    """Leaning left, its tip flopping over to the right with the bobble hanging down. The brim lies along the top
    of the crest's round frame."""
    piece, rng = Piece(74, 56), random.Random(1203)
    body = bezier([(14, 38), (16, 22), (26, 6), (44, 4)], 30) + bezier([(44, 4), (58, 3), (66, 12), (65, 24)], 30) \
        + bezier([(65, 24), (60, 19), (56, 18), (54, 26)], 14) + bezier([(54, 26), (52, 30), (54, 33), (58, 32)], 10) \
        + [(57, 33), (16, 41)]
    piece.polygon(body, CRIMSON)
    shade = piece.layer()
    ImageDraw.Draw(shade).polygon([Piece.p(*q) for q in bezier([(48, 7), (60, 7), (65, 15), (64, 24)], 20)
                                   + bezier([(64, 24), (61, 28), (58, 31), (52, 34)], 12) + [(46, 30), (47, 18)]],
                                  fill=CRIMSON_DARK + (170,))
    piece.lay(shade, 2.2)
    light = piece.layer()
    ImageDraw.Draw(light).line([Piece.p(*q) for q in bezier([(20, 33), (21, 22), (28, 11), (40, 8)], 20)],
                               fill=CRIMSON_LIGHT + (200,), width=int(3.0 * SS), joint="curve")
    piece.lay(light, 1.8)
    fold = piece.layer()
    ImageDraw.Draw(fold).line([Piece.p(*q) for q in bezier([(36, 34), (38, 24), (44, 14), (52, 9)], 20)],
                              fill=CRIMSON_DARK + (150,), width=int(1.2 * SS), joint="curve")
    piece.lay(fold, 0.7)
    brim = bezier([(8, 44.5), (24, 40), (44, 35.5), (60, 31.5)], 40)
    for offset in (-2.2, 0.0, 2.2):
        fluff(piece, [(x, y + offset) for x, y in brim], 3.0, rng)
    bobble = [(66 + 4.2 * math.cos(t / 20 * 2 * math.pi), 29 + 4.2 * math.sin(t / 20 * 2 * math.pi)) for t in range(21)]
    piece.ellipse(66, 29.4, 5.4, 5.4, (190, 198, 214))
    piece.ellipse(65.6, 28.6, 5.0, 5.0, (248, 248, 252))
    fluff(piece, bobble, 2.2, rng, shade=False)
    return finish(piece, 256, 256, CRIMSON)


def box(piece, x0, y0, x1, y1, lid, colour, dark, light, ribbon, ribbon_dark, band):
    """A gift seen from the front: its side, a lid a little wider, and a ribbon down the middle."""
    for i in range(24):
        t = i / 23
        piece.polygon([(x0, y0 + lid + (y1 - y0 - lid) * t), (x1, y0 + lid + (y1 - y0 - lid) * t),
                       (x1, y1), (x0, y1)], lerp(colour, dark, t * 0.8))
    piece.polygon([(x0 - 1.4, y0), (x1 + 1.4, y0), (x1 + 1.4, y0 + lid), (x0 - 1.4, y0 + lid)], light, dark, 0.35)
    shadow = piece.layer()
    ImageDraw.Draw(shadow).rectangle((SS * x0, SS * (y0 + lid), SS * x1, SS * (y0 + lid + 1.3)), fill=(0, 0, 0, 90))
    piece.lay(shadow, 0.3)
    mid = (x0 + x1) / 2
    piece.polygon([(mid - band, y0), (mid + band, y0), (mid + band, y1), (mid - band, y1)], ribbon, ribbon_dark, 0.3)
    piece.line([(mid - band * 0.4, y0 + 0.4), (mid - band * 0.4, y1 - 0.4)], lerp(ribbon, (255, 255, 255), 0.35), 0.45)


def little_bow(piece, cx, cy, size, colour, dark, light):
    for flip in (1, -1):
        piece.ellipse(cx - flip * size * 0.55, cy - size * 0.1, size * 0.62, size * 0.42, colour, dark, 0.3)
        piece.ellipse(cx - flip * size * 0.45, cy - size * 0.05, size * 0.26, size * 0.18, dark)
    piece.polygon([(cx - size * 0.2, cy + size * 0.1), (cx - size * 0.85, cy + size * 0.85), (cx - size * 0.5, cy + size * 0.9)], dark)
    piece.polygon([(cx + size * 0.2, cy + size * 0.1), (cx + size * 0.85, cy + size * 0.85), (cx + size * 0.5, cy + size * 0.9)], dark)
    piece.ellipse(cx, cy, size * 0.26, size * 0.24, light, dark, 0.3)


def gifts():
    piece, rng = Piece(72, 60), random.Random(1204)
    ground = piece.layer()
    ImageDraw.Draw(ground).ellipse((SS * 2, SS * 56.5, SS * 70, SS * 62), fill=(0, 0, 0, 110))
    piece.lay(ground, 1.0)
    green, green_dark, green_light = (28, 96, 52), (12, 52, 28), (52, 130, 72)
    box(piece, 6, 26, 44, 60, 5, CRIMSON, CRIMSON_DARK, CRIMSON_LIGHT, GOLD, GOLD_DARK, 2.6)
    box(piece, 46, 38, 67, 60, 4, green, green_dark, green_light, CRIMSON, CRIMSON_DARK, 1.8)
    box(piece, 7, 13, 21, 26, 3.4, GOLD, GOLD_DARK, GOLD_LIGHT, CRIMSON, CRIMSON_DARK, 1.5)
    little_bow(piece, 25, 24.5, 5.4, GOLD, GOLD_DARK, GOLD_LIGHT)
    little_bow(piece, 56.5, 37, 4.6, CRIMSON, CRIMSON_DARK, CRIMSON_LIGHT)
    little_bow(piece, 14, 12, 3.8, CRIMSON, CRIMSON_DARK, CRIMSON_LIGHT)
    for x0, x1, y in ((31, 44, 26), (47, 52, 38), (61, 67, 38), (6.5, 10.5, 13)):
        fluff(piece, [(x0 + (x1 - x0) * i / 10, y + rng.uniform(-0.3, 0.2)) for i in range(11)], 1.1, rng)
    return finish(piece, 256, 256, CRIMSON_DARK)


def flake():
    image = Image.new("RGBA", (16, 16), (255, 255, 255, 0))
    pixels = []
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 7.5) / 7.5
            pixels.append((255, 255, 255, int(255 * max(0.0, min(1.0, 1.35 - 1.35 * d * d)))))
    image.putdata(pixels)
    return image


def star():
    piece = Piece(32, 32)
    colour = (236, 244, 255)
    for arm in range(6):
        a = math.radians(arm * 60 - 90)
        ca, sa = math.cos(a), math.sin(a)
        piece.line([(16, 16), (16 + 13 * ca, 16 + 13 * sa)], colour, 1.7)
        for at, reach in ((6.0, 4.2), (9.5, 3.0)):
            bx, by = 16 + at * ca, 16 + at * sa
            for turn in (-1, 1):
                b = a + turn * math.radians(55)
                piece.line([(bx, by), (bx + reach * math.cos(b), by + reach * math.sin(b))], colour, 1.2)
    piece.ellipse(16, 16, 2.4, 2.4, (255, 255, 255))
    soft = piece.image.filter(ImageFilter.GaussianBlur(0.5 * SS))
    piece.image.alpha_composite(soft)
    return finish(piece, 32, 32, (230, 240, 255))


# --- Santa's sleigh (0.22.0) -------------------------------------------------------------------------------------
# The reindeer and Great-father Winter are the game's own models (UI\Sleigh.lua) ; this client has no sleigh
# model, so the sleigh and its reins are drawn here. Facing right ; the game mirrors them to fly left.

def sleigh():
    """96 x 48 : runners curling up at the front, a crimson body with gold scrolls, a high back, a sack and a gift
    behind the seat. Great-father Winter sits between x 29 and 49 with his waist at the rim (y 17) : nothing is
    drawn above the rim there."""
    piece, rng = Piece(96, 48), random.Random(1205)
    # behind the side panel: the sack, tied at the neck, and a gift
    piece.ellipse(19.5, 11.5, 7.6, 8.2, (122, 82, 46))
    sack = piece.layer()
    ImageDraw.Draw(sack).ellipse((SS * 15.5, SS * 5.5, SS * 27.5, SS * 19.5), fill=(70, 44, 22, 150))
    piece.lay(sack, 1.4)
    piece.ellipse(17.6, 9.0, 2.6, 3.4, (160, 116, 70))
    piece.polygon([(17.5, 4.4), (22.5, 4.0), (21.2, 1.4), (18.6, 1.6)], (122, 82, 46))
    piece.line([(17.2, 4.6), (22.8, 4.2)], GOLD, 0.9)
    piece.polygon([(23.0, 9.5), (28.5, 9.5), (28.5, 17.5), (23.0, 17.5)], (36, 110, 60), (14, 56, 30), 0.4)
    piece.line([(25.75, 9.6), (25.75, 17.4)], GOLD, 0.9)
    piece.ellipse(25.75, 9.4, 1.4, 1.0, GOLD_LIGHT, GOLD_DARK, 0.3)

    # the body : the high back with its scroll, the rim, the front sweeping up into a curl
    body = bezier([(9, 40), (5.5, 34), (4.5, 22), (5.5, 12)], 16) + bezier([(5.5, 12), (6.5, 5), (13, 4.5), (14.5, 8.5)], 16) \
        + bezier([(14.5, 8.5), (16, 12.5), (22, 16.5), (30, 17)], 16) + [(60, 17)] \
        + bezier([(60, 17), (70, 17), (76, 12), (78, 6)], 16) + bezier([(78, 6), (80, 1.5), (87, 1.5), (87.5, 5.5)], 14) \
        + bezier([(87.5, 5.5), (88, 9), (84.5, 10.5), (82.8, 9)], 10) + bezier([(82.8, 9), (85, 20), (84, 33), (75, 40)], 18)
    piece.polygon(body, CRIMSON)
    dark = piece.layer()
    ImageDraw.Draw(dark).polygon([Piece.p(*q) for q in bezier([(6, 30), (40, 34), (70, 34), (84, 26)], 20)
                                  + [(80, 38), (74, 41), (9, 41)]], fill=CRIMSON_DARK + (210,))
    piece.lay(dark, 2.6)
    shine = piece.layer()
    ImageDraw.Draw(shine).line([Piece.p(*q) for q in bezier([(16, 14), (26, 19.5), (60, 19.5), (76, 13)], 24)],
                               fill=CRIMSON_LIGHT + (190,), width=int(1.8 * SS), joint="curve")
    piece.lay(shine, 1.0)
    # gold : along the rim and the curls, along the bottom, and scrolls on the side
    rim = bezier([(5.5, 12), (6.5, 5), (13, 4.5), (14.5, 8.5)], 16) + bezier([(14.5, 8.5), (16, 12.5), (22, 16.5), (30, 17)], 16) \
        + [(60, 17)] + bezier([(60, 17), (70, 17), (76, 12), (78, 6)], 16) + bezier([(78, 6), (80, 1.5), (87, 1.5), (87.5, 5.5)], 14) \
        + bezier([(87.5, 5.5), (88, 9), (84.5, 10.5), (82.8, 9)], 10)
    piece.line(rim, GOLD_DARK, 1.9)
    piece.line(rim, GOLD, 1.3)
    piece.line([(x, y - 0.3) for x, y in rim], GOLD_LIGHT, 0.45)
    piece.line([(9.5, 39.6), (74.5, 39.6)], GOLD_DARK, 1.2)
    piece.line([(9.5, 39.3), (74.5, 39.3)], GOLD, 0.7)
    for flip in (-1, 1):
        cx = 44
        scroll = bezier([(cx, 29), (cx + flip * 2, 23.5), (cx + flip * 11, 23.5), (cx + flip * 12, 28)], 18) \
            + bezier([(cx + flip * 12, 28), (cx + flip * 12.5, 32), (cx + flip * 8, 32.5), (cx + flip * 8, 29.5)], 10)
        piece.line(scroll, GOLD_DARK, 1.0)
        piece.line(scroll, GOLD, 0.6)
    piece.ellipse(44, 29.3, 1.3, 1.3, GOLD_LIGHT, GOLD_DARK, 0.3)
    for cx, cy in ((13.6, 7.8), (85.4, 7.2)):
        piece.ellipse(cx, cy, 1.5, 1.5, GOLD, GOLD_DARK, 0.35)
    # snow settled on the back and the front curl
    fluff(piece, bezier([(6, 9), (7, 5), (11.5, 4.2), (13.5, 6)], 8), 1.0, rng)
    fluff(piece, bezier([(79.5, 3.5), (81.5, 1.6), (85.5, 1.6), (87, 3.5)], 8), 0.9, rng)

    # the struts and the runners, curling up at the front and a little at the back
    for x in (17, 40, 63):
        piece.line([(x, 40), (x - 1.2, 45)], GOLD_DARK, 1.8)
        piece.line([(x, 40), (x - 1.2, 45)], GOLD, 1.1)
    runner = bezier([(3.5, 41.5), (1.5, 44), (4, 45.6), (9, 45.6)], 10) + [(74, 45.6)] \
        + bezier([(74, 45.6), (87, 45.6), (93, 38), (90.5, 30)], 18) + bezier([(90.5, 30), (88.5, 24.5), (82.5, 25), (83.5, 29.5)], 12) \
        + bezier([(83.5, 29.5), (84.2, 32), (87.3, 31.5), (87, 29)], 8)
    piece.line([(x, y + 0.5) for x, y in runner], (70, 46, 14), 2.4)
    piece.line(runner, GOLD_DARK, 2.0)
    piece.line(runner, GOLD, 1.3)
    piece.line([(x, y - 0.45) for x, y in runner], GOLD_LIGHT, 0.45)
    return finish(piece, 256, 128, CRIMSON_DARK)


def reins():
    """72 x 28 : from the sleigh's front (lower left) up to a reindeer's chest (upper right), the near rein with three
    gold bells and the far one darker behind it. Its upper ends go into the reindeer, which hide them."""
    piece = Piece(72, 28)
    leather, leather_dark, leather_light = (112, 36, 26), (64, 20, 16), (156, 70, 50)
    far = bezier([(5, 18.5), (28, 24), (50, 16), (71.5, 2.5)], 40)
    piece.line(far, leather_dark, 1.0)
    near = bezier([(3, 22), (27, 27), (50, 21), (71, 5.5)], 40)
    piece.line(near, leather_dark, 1.6)
    piece.line(near, leather, 1.15)
    piece.line([(x, y - 0.35) for x, y in near], leather_light, 0.35)
    for at in (0.36, 0.55, 0.74):
        x, y = near[int(at * 40)]
        piece.line([(x, y), (x, y + 1.2)], leather_dark, 0.4)
        piece.ellipse(x, y + 2.1, 1.45, 1.35, GOLD, GOLD_DARK, 0.35)
        piece.ellipse(x - 0.45, y + 1.7, 0.45, 0.4, GOLD_LIGHT)
    return finish(piece, 256, 128, leather_dark)


# --- the sheet to look at ----------------------------------------------------------------------------------------

def sheet(made):
    """Every piece at the size the window draws it, on a dark and a light ground."""
    shown = [("swag", 180, 48), ("side", 30, 200), ("bow", 30, 26), ("baubles", 56, 17), ("bulb", 7, 12), ("glow", 26, 26),
             ("holly", 26, 22), ("hat", 74, 56), ("gifts", 72, 60), ("flake", 6, 6), ("star", 11, 11), ("sleigh", 96, 48), ("reins", 72, 28)]
    zoom = 2
    width = 30 + sum(w * zoom + 20 for _, w, _ in shown)
    out = Image.new("RGBA", (width, 2 * (200 * zoom + 40) + 10), (30, 30, 34, 255))
    draw = ImageDraw.Draw(out)
    for band, ground in enumerate(((24, 14, 16), (150, 160, 170))):
        top = 10 + band * (200 * zoom + 40)
        draw.rectangle((10, top, width - 10, top + 200 * zoom + 30), fill=ground + (255,))
        x = 20
        for name, w, h in shown:
            image = made[name].resize((w * zoom, h * zoom), Image.Resampling.LANCZOS)
            if name == "glow":
                tinted = Image.new("RGBA", image.size, (255, 200, 90, 0))
                tinted.putalpha(image.getchannel("A"))
                image = tinted
            out.alpha_composite(image, (x, top + 10))
            draw.text((x, top + 200 * zoom + 14), name, fill=(235, 225, 200) if band == 0 else (20, 20, 20))
            x += w * zoom + 20
    return out


def main():
    os.makedirs(MEDIA, exist_ok=True)
    made = {"swag": swag(), "side": side(), "bow": bow(), "baubles": baubles(), "bulb": bulb(), "glow": glow(),
            "holly": holly(), "hat": hat(), "gifts": gifts(), "flake": flake(), "star": star(), "sleigh": sleigh(), "reins": reins()}
    for name, image in made.items():
        write_tga(os.path.join(MEDIA, "xmas_" + name + ".tga"), image)
    sheet(made).convert("RGB").save(os.path.join(DOCS, "dawnwatch-christmas-art.png"))
    print("wrote %d images to addons\\Dawnwatch\\Media and docs\\dawnwatch-christmas-art.png" % len(made))


if __name__ == "__main__":
    main()
