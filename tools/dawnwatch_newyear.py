#!/usr/bin/env python3
"""Draw Dawnwatch's New Year look : the pieces that take the place of the Christmas ones from 27 December. Original
drawings made here from shapes, in Crimson Dawn's crimson and gold ; nothing is copied from the game or from
another addon. The fireworks themselves are the game's own models (UI\\Fireworks.lua).

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_newyear.py

Every piece has the size and the lines of the Christmas piece it stands in for (tools\\dawnwatch_christmas.py), so
UI\\Christmas.lua places both alike. Writes into addons\\Dawnwatch\\Media (32-bit TGA) :
    newyear_swag.tga      512 x 128   one swag of gold tinsel, 180 x 48
    newyear_side.tga      128 x 512   a strand of it down a side, 30 x 200
    newyear_baubles.tga   256 x 64    four hanging stars side by side (crimson, gold, silver, sapphire), each 14 x 17
    newyear_holly.tga      64 x 64    a rosette where a strand ends, 26 x 22
    newyear_hat.tga       256 x 256   a party hat on the crest, 74 x 56
    newyear_gifts.tga     256 x 256   a crate of rockets, 72 x 60
    newyear_flake.tga      16 x 16    a piece of confetti, white, tinted in the game
    newyear_star.tga       32 x 32    a four-pointed spark, white, tinted in the game
    newyear_burst.tga     256 x 256   a firework's sparks, white, tinted : behind the game's own burst, or alone
                                      where the game has no model
The bow, the bulbs and their glow are the Christmas ones. Also docs\\dawnwatch-newyear-art.png, a sheet to look at.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dawnwatch_art import DOCS, MEDIA, write_tga  # noqa: E402
from dawnwatch_christmas import (BAUBLES, CRIMSON, CRIMSON_DARK, CRIMSON_LIGHT, GOLD, GOLD_DARK, GOLD_LIGHT, SS,  # noqa: E402
                                 Piece, bezier, finish, lerp, walk)

WOOD, WOOD_DARK, WOOD_LIGHT = (122, 80, 44), (66, 40, 20), (164, 116, 68)
SAPPHIRE, SAPPHIRE_DARK, SAPPHIRE_LIGHT = (42, 84, 184), (14, 28, 88), (146, 186, 255)


def tinsel(piece, path, thickness, rng):
    """A rope of gold tinsel : fine strips in three passes from dark to bright, some crimson, the last ones glinting."""
    piece.line(path, GOLD_DARK, thickness * 0.3)
    passes = (((70, 46, 14), (120, 84, 30), 1.0, 3), ((160, 116, 40), (214, 168, 70), 0.85, 2), ((236, 196, 96), (255, 244, 196), 0.6, 1))
    for low, high, reach, count in passes:
        for x, y, dx, dy in walk(path, 0.42):
            for _ in range(count):
                angle = math.atan2(dy, dx) + rng.choice((-1, 1)) * rng.uniform(0.5, 2.6)
                length = thickness * 0.52 * reach * rng.uniform(0.6, 1.12)
                colour = lerp(low, high, rng.random())
                if rng.random() < 0.16:
                    colour = lerp(CRIMSON, CRIMSON_LIGHT, rng.random()) if reach < 1 else CRIMSON_DARK
                piece.line([(x, y), (x + math.cos(angle) * length, y + math.sin(angle) * length)], colour, 0.45)


def swag():
    piece, rng = Piece(180, 48), random.Random(2701)
    path = [(x, 11.0 + 23.0 * (1 - (2 * x / 180 - 1) ** 2)) for x in [i * 1.0 - 6 for i in range(193)]]
    tinsel(piece, path, 14.0, rng)
    return finish(piece, 512, 128, (160, 116, 40))


def side():
    piece, rng = Piece(30, 200), random.Random(2702)
    path = [(15 - 7 * abs(math.sin(math.pi * y / 100)), y) for y in [i * 1.0 - 4 for i in range(209)]]
    tinsel(piece, path, 11.0, rng)
    return finish(piece, 128, 512, (160, 116, 40))


def star_points(cx, cy, r, inner=0.42, count=5, turn=-90.0):
    return [(cx + (r if i % 2 == 0 else r * inner) * math.cos(math.radians(turn + i * 180 / count)),
             cy + (r if i % 2 == 0 else r * inner) * math.sin(math.radians(turn + i * 180 / count))) for i in range(count * 2)]


def facets(piece, cx, cy, r, dark, base, light):
    """A five-pointed star with folded faces, lit from the upper left."""
    points = star_points(cx, cy, r)
    piece.polygon(star_points(cx, cy, r * 1.1), dark)
    for i in range(10):
        a, b = points[i], points[(i + 1) % 10]
        lit = -((a[0] + b[0]) / 2 - cx) - ((a[1] + b[1]) / 2 - cy) + (r * 0.5 if i % 2 else -r * 0.5)
        piece.polygon([(cx, cy), a, b], light if lit > r * 0.35 else base if lit > -r * 0.45 else lerp(dark, base, 0.4))


def baubles():
    out = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for index, (dark, base, light) in enumerate(BAUBLES):
        piece = Piece(14, 17)
        piece.line([(7, 0), (7, 4)], GOLD_DARK, 0.6)
        facets(piece, 7, 10, 6.0, dark, base, light)
        out.paste(finish(piece, 64, 64, base), (index * 64, 0))
    return out


def rosette():
    piece = Piece(26, 22)
    for flip in (-1, 1):
        piece.polygon([(13, 11), (13 + flip * 8.5, 20.5), (13 + flip * 5, 19.4), (13 + flip * 3, 21.6)], CRIMSON_DARK, GOLD_DARK, 0.35)
    for i in range(16):
        a, b = math.radians(i * 22.5), math.radians((i + 1) * 22.5)
        piece.polygon([(13, 9.6), (13 + 9.2 * math.cos(a), 9.6 + 9.2 * math.sin(a)), (13 + 9.2 * math.cos(b), 9.6 + 9.2 * math.sin(b))],
                      CRIMSON if i % 2 else CRIMSON_LIGHT)
    piece.ellipse(13, 9.6, 9.2, 9.2, None, GOLD, 0.6)
    facets(piece, 13, 9.8, 5.6, GOLD_DARK, GOLD, GOLD_LIGHT)
    return finish(piece, 64, 64, CRIMSON_DARK)


def hat():
    """A party hat leaning left, its rim where the Santa hat's brim lies, along the top of the crest's round frame."""
    piece, rng = Piece(74, 56), random.Random(2703)
    left, right, tip = (13, 43.4), (55, 32.8), (24.5, 6)
    rim = bezier([left, (28, 43.5), (46, 38.5), right], 24)
    def across(t, up):  # t along the rim, up toward the tip
        x, y = rim[int(round(t * 24))]
        return (x + (tip[0] - x) * up, y + (tip[1] - y) * up)
    steps = 24
    for i in range(steps):
        t = i / (steps - 1)
        shade = lerp(CRIMSON_LIGHT, CRIMSON, t / 0.4) if t < 0.4 else lerp(CRIMSON, CRIMSON_DARK, (t - 0.4) / 0.6)
        piece.polygon([rim[i], rim[i + 1], tip], shade)
    for low, high in ((0.16, 0.27), (0.43, 0.54), (0.7, 0.8)):  # gold bands round it
        band = [across(i / 24, low) for i in range(25)] + [across(i / 24, high) for i in range(24, -1, -1)]
        piece.polygon(band, GOLD)
        piece.line([across(i / 24, high) for i in range(12)], GOLD_LIGHT, 0.7)
        piece.line([across(i / 24, low) for i in range(12, 25)], GOLD_DARK, 0.7)
    for t, up in ((0.22, 0.36), (0.55, 0.36), (0.84, 0.36), (0.42, 0.62)):
        x, y = across(t, up)
        piece.polygon(star_points(x, y, 1.9), GOLD_LIGHT)
    def tuft(cx, cy, reach, count):
        for _ in range(count):
            a, r = rng.uniform(0, 2 * math.pi), reach * rng.uniform(0.6, 1.0)
            piece.line([(cx, cy), (cx + r * math.cos(a), cy + r * math.sin(a))], lerp(GOLD, (255, 246, 206), rng.random()), 0.5)
    for x, y, _, _ in walk(rim, 1.6):
        tuft(x, y, 3.0, 16)
    tuft(tip[0], tip[1], 5.6, 120)
    return finish(piece, 256, 256, CRIMSON)


def rocket(piece, x, foot, top, colours, lean=0.0):
    """A rocket standing in the crate : its stick, its tube with two gold rings, its pointed cap."""
    dark, base, light = colours
    def at(dx, y):
        return (x + dx + lean * (foot - y), y)
    piece.line([at(0, foot), at(0, top + 8)], WOOD_LIGHT, 1.0)
    low = top + 19
    for i in range(10):
        a = -3.4 + 6.8 * i / 10
        t = i / 9
        piece.polygon([at(a, top + 6), at(a + 0.75, top + 6), at(a + 0.75, low), at(a, low)],
                      lerp(light, base, t / 0.4) if t < 0.4 else lerp(base, dark, (t - 0.4) / 0.6))
    for y in (top + 7, low - 2.4):
        piece.polygon([at(-3.5, y), at(3.5, y), at(3.5, y + 1.5), at(-3.5, y + 1.5)], GOLD)
    piece.polygon([at(-4.6, top + 6.4), at(0, top), at(4.6, top + 6.4)], GOLD, GOLD_DARK, 0.35)
    piece.polygon([at(-3.4, top + 5.8), at(0, top + 0.8), at(-0.6, top + 5.8)], GOLD_LIGHT)


def crate():
    piece = Piece(72, 60)
    ground = piece.layer()
    ImageDraw.Draw(ground).ellipse((SS * 2, SS * 56.5, SS * 70, SS * 62), fill=(0, 0, 0, 110))
    piece.lay(ground, 1.0)
    crimson, gold, silver, sapphire = BAUBLES
    rocket(piece, 17, 44, 9, sapphire, -0.10)
    rocket(piece, 39, 44, 6, gold, 0.08)
    rocket(piece, 28, 44, 2, crimson)
    rocket(piece, 47, 44, 14, silver, 0.2)
    for index, (y0, y1) in enumerate(((34, 42), (42.6, 50.6), (51.2, 59.6))):
        piece.polygon([(8, y0), (52, y0), (52, y1), (8, y1)], lerp(WOOD_LIGHT, WOOD, index / 2), WOOD_DARK, 0.5)
        for grain in (0.35, 0.7):
            piece.line([(10, y0 + (y1 - y0) * grain), (50, y0 + (y1 - y0) * grain)], lerp(WOOD, WOOD_DARK, 0.4), 0.3)
    for x in (8, 47):
        piece.polygon([(x, 33), (x + 5, 33), (x + 5, 59.8), (x, 59.8)], WOOD_LIGHT, WOOD_DARK, 0.5)
        for y in (36, 57):
            piece.ellipse(x + 2.5, y, 0.8, 0.8, GOLD, GOLD_DARK, 0.25)
    facets(piece, 30, 47, 7.0, GOLD_DARK, GOLD, GOLD_LIGHT)
    # a round of crackers beside it, its fuse lit
    piece.ellipse(61, 53.2, 6.6, 6.4, CRIMSON_DARK)
    piece.ellipse(60.4, 52.6, 5.6, 5.4, CRIMSON)
    piece.ellipse(58.8, 50.6, 2.2, 1.7, CRIMSON_LIGHT)
    piece.polygon([(58.8, 45.6), (63.2, 45.6), (63.2, 48), (58.8, 48)], GOLD, GOLD_DARK, 0.35)
    piece.line(bezier([(61, 45.6), (61, 41), (66, 42), (66.4, 38)], 14), WOOD_LIGHT, 0.8)
    piece.polygon(star_points(66.4, 37, 3.6, 0.3, 4), GOLD_LIGHT)
    piece.ellipse(66.4, 37, 1.2, 1.2, (255, 255, 240))
    return finish(piece, 256, 256, WOOD_DARK)


def confetti():
    piece = Piece(16, 16)
    piece.polygon([(3, 5), (11, 2), (13, 10), (5, 13)], (255, 255, 255))
    piece.polygon([(5, 13), (13, 10), (12.4, 7.6), (4.4, 10.6)], (206, 206, 206))
    return finish(piece, 16, 16, (255, 255, 255))


def spark():
    piece = Piece(32, 32)
    piece.polygon(star_points(16, 16, 15, 0.2, 4), (255, 255, 255))
    piece.ellipse(16, 16, 4, 4, (255, 255, 255))
    return finish(piece, 32, 32, (255, 255, 255))


def burst():
    """Three rings of sparks flying out from the middle, each a trail that brightens to its head."""
    piece, rng = Piece(64, 64), random.Random(2704)
    for count, reach in ((26, 30.0), (20, 22.0), (13, 14.0)):
        for i in range(count):
            a = 2 * math.pi * (i + rng.uniform(-0.25, 0.25)) / count
            r = reach * rng.uniform(0.9, 1.0)
            for s in range(12):
                t = s / 12
                p, q = r * (0.35 + 0.65 * t), r * (0.35 + 0.65 * (t + 1 / 12))
                piece.line([(32 + p * math.cos(a), 32 + p * math.sin(a)), (32 + q * math.cos(a), 32 + q * math.sin(a))],
                           (255, 255, 255, int(230 * t * t)), 0.3 + 0.5 * t)
            piece.ellipse(32 + r * math.cos(a), 32 + r * math.sin(a), 0.85, 0.85, (255, 255, 255))
    return finish(piece, 256, 256, (255, 255, 255))


SHOWN = (("swag", 180, 48), ("side", 30, 200), ("baubles", 56, 17), ("holly", 26, 22), ("hat", 74, 56), ("gifts", 72, 60),
         ("flake", 6, 6), ("star", 11, 11), ("burst", 150, 150))


def sheet(made):
    zoom = 2
    width = 20 + sum(w * zoom + 20 for _, w, _ in SHOWN)
    out = Image.new("RGBA", (width, 2 * 420), (24, 14, 16, 255))
    ImageDraw.Draw(out).rectangle((0, 420, width, 840), fill=(110, 120, 132, 255))
    for band in (0, 420):
        x = 20
        for name, w, h in SHOWN:
            image = made[name].resize((w * zoom, h * zoom), Image.Resampling.LANCZOS)
            if name in ("flake", "star", "burst"):
                tinted = Image.new("RGBA", image.size, (255, 205, 100, 0))
                tinted.putalpha(image.getchannel("A"))
                image = tinted
            out.alpha_composite(image, (x, band + 10))
            x += w * zoom + 20
    return out


def main():
    os.makedirs(MEDIA, exist_ok=True)
    made = {"swag": swag(), "side": side(), "baubles": baubles(), "holly": rosette(), "hat": hat(), "gifts": crate(),
            "flake": confetti(), "star": spark(), "burst": burst()}
    for name, image in made.items():
        write_tga(os.path.join(MEDIA, "newyear_" + name + ".tga"), image)
    sheet(made).convert("RGB").save(os.path.join(DOCS, "dawnwatch-newyear-art.png"))
    print("wrote %d images" % len(made))


if __name__ == "__main__":
    main()
