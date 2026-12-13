#!/usr/bin/env python3
"""Draw Dawnwatch's images : the Crimson Dawn crest (a rising sun on a crimson shield), the header band,
and the map pins. Original drawings, made here from shapes ; nothing is copied from the game or elsewhere.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_art.py

Writes into addons\\Dawnwatch\\Media (32-bit TGA, sizes that are powers of two) :
    crest.tga     128 x 128   the crest, in the hub's header, the draft and the alert
    icon.tga       64 x 64    the same, bolder, for the game's addon list
    header.tga    512 x 128   the band behind the hub's title : rays of a sun rising at the left
    portrait.tga  128 x 128   the crest on a crimson ground, for the round portrait of the game's window frame
    pin_rally.tga  64 x 64    a rally call on the map
    pin_camp.tga   64 x 64    a field camp
    pin_site.tga   64 x 64    any other place pointed at
    pin_mate.tga   32 x 32    a guildmate who shares a location
    pin_ring.tga   64 x 64    the ring that pulses round a pin just pointed at
    bell.tga       64 x 64    the notice bell beside the minimap (0.24.0) : a gold bell on the pins' crimson disc
    badge.tga      32 x 32    the bell's count : a dark disc in a thin gold ring
and docs\\dawnwatch-art.png, a sheet of all of them on a dark and a light ground, to look at.
"""
import math
import os
import struct

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "addons", "Dawnwatch", "Media")
DOCS = os.path.join(ROOT, "docs")

S = 1024  # everything is drawn on a canvas this size, then shrunk
CRIMSON = (139, 23, 28)
CRIMSON_DARK = (74, 10, 14)
CRIMSON_LIGHT = (178, 36, 41)
GOLD = (201, 162, 75)
GOLD_LIGHT = (240, 207, 117)
GOLD_DARK = (120, 96, 46)
INK = (23, 8, 8)


def blank(size=S):
    return Image.new("L", (size, size), 0)


def polygon(points, size=S):
    mask = blank(size)
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return mask


def disc(cx, cy, r, size=S):
    mask = blank(size)
    ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return mask


def box(x0, y0, x1, y1, size=S):
    mask = blank(size)
    ImageDraw.Draw(mask).rectangle((x0, y0, x1, y1), fill=255)
    return mask


def union(*masks):
    out = masks[0]
    for mask in masks[1:]:
        out = ImageChops.lighter(out, mask)
    return out


def inside(mask, other):
    return ImageChops.multiply(mask, other)


def without(mask, other):
    return ImageChops.multiply(mask, ImageChops.invert(other))


def shield_points(scale=1.0, cx=S / 2, cy=S / 2):
    """A heater shield : flat top, straight sides, a pointed round bottom."""
    half, top, waist, tip = 0.39 * S, -0.42 * S, 0.06 * S, 0.45 * S
    points = [(-half, top), (half, top), (half, waist)]
    for step in range(1, 24):  # the right side curving in to the tip
        t = step / 24.0
        angle = t * math.pi / 2
        points.append((half * math.cos(angle) ** 0.85, waist + (tip - waist) * math.sin(angle)))
    points.append((0, tip))
    for step in range(23, 0, -1):
        t = step / 24.0
        angle = t * math.pi / 2
        points.append((-half * math.cos(angle) ** 0.85, waist + (tip - waist) * math.sin(angle)))
    points.append((-half, waist))
    return [(cx + x * scale, cy + y * scale) for x, y in points]


def rays(cx, cy, inner, outer, count, spread, start=180.0, end=0.0):
    """Wedges of light round the upper half of a sun."""
    mask = blank()
    draw = ImageDraw.Draw(mask)
    for index in range(count):
        middle = math.radians(start + (end - start) * (index + 0.5) / count)
        half = math.radians(spread / 2.0)
        a, b = middle - half, middle + half
        tip_half = half * 0.35
        draw.polygon([
            (cx + inner * math.cos(a), cy - inner * math.sin(a)),
            (cx + outer * math.cos(middle - tip_half), cy - outer * math.sin(middle - tip_half)),
            (cx + outer * math.cos(middle + tip_half), cy - outer * math.sin(middle + tip_half)),
            (cx + inner * math.cos(b), cy - inner * math.sin(b)),
        ], fill=255)
    return mask


def rising_sun(cx, horizon, radius, bold=1.0):
    """The mask of the motif : half a sun on a horizon, rays above, three lines of water below."""
    above = box(0, 0, S, horizon)
    sun = inside(disc(cx, horizon, radius), above)
    light = inside(rays(cx, horizon, radius * 1.28, radius * 2.15, 7, 13.0 * bold), above)
    line = box(cx - radius * 2.2, horizon + radius * 0.10, cx + radius * 2.2, horizon + radius * (0.10 + 0.16 * bold))
    water_a = box(cx - radius * 1.55, horizon + radius * 0.50, cx + radius * 1.55, horizon + radius * (0.50 + 0.13 * bold))
    water_b = box(cx - radius * 0.90, horizon + radius * 0.86, cx + radius * 0.90, horizon + radius * (0.86 + 0.11 * bold))
    return union(sun, light, line, water_a, water_b)


def vertical(top, bottom, size=S):
    """An image shading from one colour at the top to another at the bottom."""
    image = Image.new("RGB", (size, size))
    draw = ImageDraw.Draw(image)
    for y in range(size):
        t = y / (size - 1.0)
        draw.line([(0, y), (size, y)], fill=tuple(int(round(a + (b - a) * t)) for a, b in zip(top, bottom)))
    return image


def compose(layers, ground=GOLD):
    """Layers of (mask, colour or image) painted in order. Clear pixels keep `ground` as their colour, so
    that nothing dark creeps in at the edges when the picture is shrunk."""
    image = Image.new("RGBA", (S, S), ground + (0,))
    for mask, paint in layers:
        if isinstance(paint, tuple):
            paint = Image.new("RGB", (S, S), paint)
        image.paste(paint.convert("RGBA"), mask=mask)
    return image


def shrunk(image, width, height=None, ground=GOLD):
    height = height or width
    small = image.convert("RGBa").resize((width, height), Image.Resampling.LANCZOS).convert("RGBA")
    red, green, blue, alpha = small.split()
    clear = alpha.point(lambda value: 255 if value == 0 else 0)
    small.paste(Image.new("RGBA", small.size, ground + (0,)), mask=clear)
    return small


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


def crest(bold=1.0):
    outer = polygon(shield_points(1.0))
    rim = polygon(shield_points(1.0 - 0.075 * bold))
    field = polygon(shield_points(1.0 - 0.12 * bold))
    sun = inside(rising_sun(S / 2, S * 0.52, S * 0.135 * (1.0 + 0.12 * (bold - 1.0)), bold), field)
    # a darker band across the top of the field, as a tabard has
    chief = inside(box(0, 0, S, S * 0.20), field)
    return compose([
        (outer, GOLD_DARK),
        (rim, vertical(GOLD_LIGHT, GOLD)),
        (field, vertical(CRIMSON_LIGHT, CRIMSON_DARK)),
        (chief, CRIMSON_DARK),
        (sun, vertical(GOLD_LIGHT, GOLD)),
    ])


def portrait():
    """128 x 128, opaque : the crest on a crimson ground, for the round portrait of the game's own window frame
    (the game cuts the circle out of it)."""
    ground = Image.new("RGB", (S, S), INK)
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).ellipse((S * 0.02, S * 0.02, S * 0.98, S * 0.98), fill=255)
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.10))
    ground.paste(vertical(CRIMSON, CRIMSON_DARK), mask=glow)
    image = ground.convert("RGBA")
    small = crest(1.15).resize((int(S * 0.74), int(S * 0.74)), Image.Resampling.LANCZOS)
    image.alpha_composite(small, (int(S * 0.13), int(S * 0.15)))
    return image.resize((128, 128), Image.Resampling.LANCZOS)


def header():
    """512 x 128 : a sun rising behind the crest at the left, its rays fading out to the right."""
    width, height = 2048, 512
    image = Image.new("RGBA", (width, height), CRIMSON + (0,))
    glow = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(glow)
    cx, cy = 150, 300
    for index in range(11):
        middle = math.radians(-58 + index * 12.5)
        half = math.radians(2.6)
        reach = 2100
        draw.polygon([(cx, cy), (cx + reach * math.cos(middle - half), cy - reach * math.sin(middle - half)),
                      (cx + reach * math.cos(middle + half), cy - reach * math.sin(middle + half))], fill=255)
    draw.ellipse((cx - 250, cy - 250, cx + 250, cy + 250), fill=255)
    glow = glow.filter(ImageFilter.GaussianBlur(6))
    # the light thins out with distance from the sun
    fade = Image.new("L", (width, height), 0)
    pixels = fade.load()
    for y in range(height):
        for x in range(width):
            distance = math.hypot(x - cx, y - cy)
            pixels[x, y] = int(max(0.0, 1.0 - distance / 1700.0) ** 1.6 * 110)
    image.paste(Image.new("RGBA", (width, height), CRIMSON_LIGHT + (255,)), mask=ImageChops.multiply(glow, fade))
    warm = Image.new("L", (width, height), 0)
    ImageDraw.Draw(warm).ellipse((cx - 230, cy - 230, cx + 230, cy + 230), fill=70)
    warm = warm.filter(ImageFilter.GaussianBlur(60))
    image.paste(Image.new("RGBA", (width, height), GOLD + (255,)), mask=warm)
    return image.convert("RGBa").resize((512, 128), Image.Resampling.LANCZOS).convert("RGBA")


def pin_rally():
    ring = disc(S / 2, S / 2, S * 0.47)
    face = disc(S / 2, S / 2, S * 0.40)
    sun = inside(rising_sun(S / 2, S * 0.56, S * 0.15, 1.5), disc(S / 2, S / 2, S * 0.36))
    return compose([(ring, GOLD_LIGHT), (disc(S / 2, S / 2, S * 0.435), INK), (face, vertical(CRIMSON_LIGHT, CRIMSON)), (sun, GOLD_LIGHT)])


def pin_camp():
    ring = disc(S / 2, S / 2, S * 0.47)
    face = disc(S / 2, S / 2, S * 0.40)
    tent = polygon([(S * 0.50, S * 0.24), (S * 0.80, S * 0.72), (S * 0.20, S * 0.72)])
    door = polygon([(S * 0.50, S * 0.44), (S * 0.60, S * 0.72), (S * 0.40, S * 0.72)])
    ground = box(S * 0.18, S * 0.72, S * 0.82, S * 0.77)
    return compose([(ring, GOLD), (disc(S / 2, S / 2, S * 0.435), INK), (face, vertical((70, 46, 30), (38, 22, 16))),
                    (union(without(tent, door), ground), GOLD_LIGHT), (door, CRIMSON_LIGHT)])


def pin_site():
    outer = polygon([(S * 0.5, S * 0.04), (S * 0.92, S * 0.5), (S * 0.5, S * 0.96), (S * 0.08, S * 0.5)])
    rim = polygon([(S * 0.5, S * 0.10), (S * 0.86, S * 0.5), (S * 0.5, S * 0.90), (S * 0.14, S * 0.5)])
    face = polygon([(S * 0.5, S * 0.20), (S * 0.77, S * 0.5), (S * 0.5, S * 0.80), (S * 0.23, S * 0.5)])
    return compose([(outer, INK), (rim, GOLD_LIGHT), (face, vertical(CRIMSON_LIGHT, CRIMSON)), (disc(S / 2, S / 2, S * 0.09), GOLD_LIGHT)])


def pin_mate():
    return compose([(disc(S / 2, S / 2, S * 0.46), INK), (disc(S / 2, S / 2, S * 0.38), GOLD_LIGHT), (disc(S / 2, S / 2, S * 0.20), CRIMSON)])


def pin_ring():
    ring = without(disc(S / 2, S / 2, S * 0.48), disc(S / 2, S / 2, S * 0.40))
    soft = ring.filter(ImageFilter.GaussianBlur(10))
    image = Image.new("RGBA", (S, S), GOLD_LIGHT + (0,))
    image.paste(Image.new("RGBA", (S, S), GOLD_LIGHT + (255,)), mask=soft)
    return image


def bell():
    """The notice bell (0.24.0) : a gold bell, its knob and clapper, on the crimson disc of the map pins."""
    ring = disc(S / 2, S / 2, S * 0.47)
    face = disc(S / 2, S / 2, S * 0.40)
    dome = inside(disc(S * 0.50, S * 0.45, S * 0.17), box(0, 0, S, S * 0.45))
    body = polygon([(S * 0.33, S * 0.44), (S * 0.67, S * 0.44), (S * 0.73, S * 0.66), (S * 0.27, S * 0.66)])
    lip = box(S * 0.23, S * 0.645, S * 0.77, S * 0.70)
    knob = disc(S * 0.50, S * 0.255, S * 0.045)
    clapper = disc(S * 0.50, S * 0.755, S * 0.06)
    shine = polygon([(S * 0.40, S * 0.36), (S * 0.44, S * 0.34), (S * 0.40, S * 0.62), (S * 0.35, S * 0.62)])
    return compose([(ring, GOLD_LIGHT), (disc(S / 2, S / 2, S * 0.435), INK), (face, vertical(CRIMSON_LIGHT, CRIMSON)),
                    (clapper, GOLD), (union(dome, body, lip, knob), vertical(GOLD_LIGHT, GOLD)), (shine, (250, 232, 170))])


def badge():
    """The bell's count (0.24.0) : a dark disc in a thin gold ring, the number written on it by the game."""
    return compose([(disc(S / 2, S / 2, S * 0.48), GOLD_LIGHT), (disc(S / 2, S / 2, S * 0.40), INK)])


def sheet(images):
    """Everything side by side on a dark and on a light ground, at the sizes the game draws them."""
    width = 40 + sum(image.size[0] + 24 for image, _ in images)
    out = Image.new("RGB", (max(width, 620), 2 * 170 + 20), (30, 30, 34))
    draw = ImageDraw.Draw(out)
    for band, ground in enumerate(((22, 9, 10), (150, 160, 140))):
        top = 10 + band * 170
        draw.rectangle((10, top, out.size[0] - 10, top + 160), fill=ground)
        x = 24
        for image, name in images:
            out.paste(image, (x, top + 14 + (128 - image.size[1]) // 2), image)
            draw.text((x, top + 144), name, fill=(235, 225, 200) if band == 0 else (20, 20, 20))
            x += image.size[0] + 24
    return out


def main():
    os.makedirs(MEDIA, exist_ok=True)
    made = [
        ("crest", shrunk(crest(1.0), 128)),
        ("icon", shrunk(crest(1.35), 64)),
        ("header", header()),
        ("portrait", portrait()),
        ("pin_rally", shrunk(pin_rally(), 64, ground=GOLD_LIGHT)),
        ("pin_camp", shrunk(pin_camp(), 64, ground=GOLD_LIGHT)),
        ("pin_site", shrunk(pin_site(), 64, ground=GOLD_LIGHT)),
        ("pin_mate", shrunk(pin_mate(), 32, ground=GOLD_LIGHT)),
        ("pin_ring", shrunk(pin_ring(), 64, ground=GOLD_LIGHT)),
        ("bell", shrunk(bell(), 64, ground=GOLD_LIGHT)),
        ("badge", shrunk(badge(), 32, ground=GOLD_LIGHT)),
    ]
    for name, image in made:
        write_tga(os.path.join(MEDIA, name + ".tga"), image)
    shown = [(image, name) for name, image in made]
    # the pins at the size the map draws them, too
    for name, size in (("pin_rally", 34), ("pin_camp", 28), ("pin_site", 26), ("pin_mate", 16), ("icon", 32), ("bell", 26)):
        image = dict(made)[name]
        shown.append((image.resize((size, size), Image.Resampling.LANCZOS), "%s@%d" % (name.replace("pin_", ""), size)))
    sheet(shown).save(os.path.join(DOCS, "dawnwatch-art.png"))
    print("wrote %d images to addons\\Dawnwatch\\Media and docs\\dawnwatch-art.png" % len(made))


if __name__ == "__main__":
    main()
