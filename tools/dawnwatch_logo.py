#!/usr/bin/env python3
"""Draw Dawnwatch's pictures for its pages : the avatar, the logo, a banner, and a sheet to judge them by.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tools\\dawnwatch_logo.py

Writes into docs\\ :
    dawnwatch-avatar-400.png        400 x 400, a full tile : the crest on a dark ground with a sunburst behind it.
                                    CurseForge asks for exactly 400 x 400 for a project's avatar.
    dawnwatch-avatar-400-clear.png  400 x 400, the crest alone on a clear ground (the other way to do it)
    dawnwatch-logo.png              512 x 512, the crest alone on a clear ground
    dawnwatch-banner.png            1280 x 360
    dawnwatch-logo-preview.png      both avatars at 400, 128, 64 and 32 on three grounds

Everything is an original drawing : the crest is the one tools\\dawnwatch_art.py draws for the game (a rising sun on
a crimson shield), drawn here a little bolder so that it still reads at 32 pixels. The lettering on the banner
is set in Constantia, a font that comes with Windows ; no font file is shipped.
"""
import importlib.util
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DOCS = os.path.join(ROOT, "docs")

spec = importlib.util.spec_from_file_location("dawnwatch_art", os.path.join(HERE, "dawnwatch_art.py"))
art = importlib.util.module_from_spec(spec)
spec.loader.exec_module(art)

S = art.S
INK, CRIMSON_DARK, CRIMSON, GOLD, GOLD_LIGHT = art.INK, art.CRIMSON_DARK, art.CRIMSON, art.GOLD, art.GOLD_LIGHT
FONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")


def scaled(mask, factor):
    """A mask drawn for the whole canvas, shrunk about the canvas's middle."""
    size = int(S * factor)
    small = mask.resize((size, size), Image.Resampling.LANCZOS)
    out = Image.new("L", (S, S), 0)
    out.paste(small, ((S - size) // 2, (S - size) // 2))
    return out


def ground():
    """A dark tile : near black at the corners, deep crimson behind the crest."""
    radial = Image.radial_gradient("L").resize((S, S), Image.Resampling.BICUBIC)  # black in the middle, white at the rim
    inner = Image.new("RGB", (S, S), (96, 16, 20))
    outer = Image.new("RGB", (S, S), (20, 6, 7))
    return Image.composite(outer, inner, radial.point(lambda value: min(255, int(value * 1.25))))


def sunburst(strength):
    """Faint wedges of light all round the middle, and a soft glow."""
    wedges = art.rays(S / 2, S * 0.52, S * 0.20, S * 0.80, 20, 7.0, start=360.0, end=0.0)
    wedges = wedges.filter(ImageFilter.GaussianBlur(S * 0.004))
    glow = art.disc(S / 2, S * 0.50, S * 0.36).filter(ImageFilter.GaussianBlur(S * 0.09))
    light = ImageChops.add(wedges.point(lambda value: int(value * strength)), glow.point(lambda value: int(value * 0.30)))
    return light


def crest_image(bold):
    return art.crest(bold)


def avatar_tile():
    image = ground().convert("RGBA")
    image.paste(Image.new("RGBA", (S, S), GOLD_LIGHT + (255,)), mask=sunburst(0.16))
    crest = crest_image(1.18)
    # the crest a little smaller than the tile, with a shadow under it
    factor = 0.86
    size = int(S * factor)
    small = crest.convert("RGBa").resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")
    offset = ((S - size) // 2, (S - size) // 2 + int(S * 0.012))
    shadow = Image.new("L", (S, S), 0)
    shadow.paste(small.split()[3], (offset[0], offset[1] + int(S * 0.018)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(S * 0.022)).point(lambda value: int(value * 0.75))
    image.paste(Image.new("RGBA", (S, S), (8, 2, 3, 255)), mask=shadow)
    image.alpha_composite(small, offset)
    return image.convert("RGB")


def avatar_clear():
    return crest_image(1.18)


def banner():
    width, height = 2560, 720
    radial = Image.radial_gradient("L").resize((width * 2, height * 3), Image.Resampling.BICUBIC).crop((width // 6, height, width // 6 + width, height * 2))
    image = Image.composite(Image.new("RGB", (width, height), (16, 5, 6)), Image.new("RGB", (width, height), (92, 15, 19)), radial).convert("RGBA")
    # light behind the crest
    glow = Image.new("L", (width, height), 0)
    ImageDraw.Draw(glow).ellipse((60, -120, 900, 840), fill=110)
    glow = glow.filter(ImageFilter.GaussianBlur(120))
    image.paste(Image.new("RGBA", (width, height), GOLD_LIGHT + (255,)), mask=glow.point(lambda value: int(value * 0.38)))
    crest = crest_image(1.1).convert("RGBa").resize((560, 560), Image.Resampling.LANCZOS).convert("RGBA")
    image.alpha_composite(crest, (200, 84))
    draw = ImageDraw.Draw(image)
    title = ImageFont.truetype(os.path.join(FONTS, "constanb.ttf"), 220)
    line = ImageFont.truetype(os.path.join(FONTS, "constan.ttf"), 72)
    small = ImageFont.truetype(os.path.join(FONTS, "constan.ttf"), 52)
    left = 880
    draw.text((left + 6, 150 + 8), "DAWNWATCH", font=title, fill=(10, 3, 4, 255))
    draw.text((left, 150), "DAWNWATCH", font=title, fill=GOLD_LIGHT + (255,))
    draw.line((left + 8, 392, left + 1460, 392), fill=GOLD + (255,), width=5)
    draw.text((left + 6, 418), "A guild hub for WoW Forever", font=line, fill=(236, 226, 204, 255))
    draw.text((left + 6, 522), "Rally calls   Roster   Chat   Crafting   Bank   Raids", font=small, fill=GOLD + (255,))
    return image.convert("RGB").resize((1280, 360), Image.Resampling.LANCZOS)


def preview(tile, clear):
    grounds = [(24, 24, 28), (236, 236, 240), (58, 64, 82)]
    sizes = [400, 128, 64, 32]
    pad = 24
    row_width = sum(sizes) + pad * (len(sizes) + 1)
    sheet = Image.new("RGB", (row_width, (400 + pad * 2) * len(grounds) * 2), (0, 0, 0))
    y = 0
    for picture in (tile, clear):
        for colour in grounds:
            band = Image.new("RGB", (row_width, 400 + pad * 2), colour)
            x = pad
            for size in sizes:
                small = picture.convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
                band.paste(small, (x, pad + (400 - size) // 2), small)
                x += size + pad
            sheet.paste(band, (0, y))
            y += 400 + pad * 2
    return sheet


def main():
    os.makedirs(DOCS, exist_ok=True)
    tile = avatar_tile().resize((400, 400), Image.Resampling.LANCZOS)
    clear_big = avatar_clear()
    clear = art.shrunk(clear_big, 400)
    written = {
        "dawnwatch-avatar-400.png": tile,
        "dawnwatch-avatar-400-clear.png": clear,
        "dawnwatch-logo.png": art.shrunk(clear_big, 512),
        "dawnwatch-banner.png": banner(),
    }
    written["dawnwatch-logo-preview.png"] = preview(tile, clear)
    for name, image in written.items():
        path = os.path.join(DOCS, name)
        image.save(path, "PNG", optimize=True)
        print("%-34s %4d x %-4d %7d bytes" % (name, image.size[0], image.size[1], os.path.getsize(path)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
