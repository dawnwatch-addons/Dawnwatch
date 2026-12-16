#!/usr/bin/env python3
"""Pictures of Dawnwatch's windows, drawn from the mock client : the addon builds its real frames, the mock lists
every region with its anchors, sizes, colours and text, and this lays them out the way the game does and paints them.

Usage (from the workspace root):
    tools\\.venv\\Scripts\\python.exe -I tests\\dawnwatch\\preview.py [--only <text>]

Writes docs\\dawnwatch-preview\\<scene>.png, one per scene of tests\\dawnwatch\\preview.lua.

What it is good for : seeing a layout before the game is started (overlaps, text cut off, crowding, empty space),
and showing what a page will look like. What it is not : the game. The font is a stand-in for the game's (text
widths differ a little), there are no game textures, and nothing here proves a frame draws at all in the client.
Text the game would cut off for lack of room is cut here too, with "..." in orange so that it stands out.
"""
import importlib.util
import json
import math
import os
import re
import sys

from lupa import lua51
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "docs", "dawnwatch-preview")
MEDIA_PREFIX = "Interface\\AddOns\\Dawnwatch\\"
FONT, FONT_BOLD = r"C:\Windows\Fonts\constan.ttf", r"C:\Windows\Fonts\constanb.ttf"
# a stand-in for the game's Morpheus (its quest-title letters) : a book face, bold
FONT_TITLE = r"C:\Windows\Fonts\GARABD.TTF" if os.path.isfile(r"C:\Windows\Fonts\GARABD.TTF") else FONT_BOLD
SCREEN = (1600, 900)
STRATA = ["BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP"]
LAYERS = ["BACKGROUND", "BORDER", "ARTWORK", "OVERLAY", "HIGHLIGHT"]

spec = importlib.util.spec_from_file_location("dwrun", os.path.join(HERE, "run.py"))
run = importlib.util.module_from_spec(spec)
spec.loader.exec_module(run)

GLUE = r"""
local mockSource, files, sceneSource, _, _, knownSource, eventsSource, extensions = ...
local known = assert(loadstring(knownSource, "=known"))()
local events = assert(loadstring(eventsSource, "=events"))()
local sim = assert(loadstring(mockSource, "@mock.lua"))(known, events)
sim.files = files
for at = 1, #extensions, 2 do assert(loadstring(extensions[at + 1], "@" .. extensions[at]))(sim) end
math.randomseed(20261120)
local shots = {}
local function shot(name, client, frame)
	shots[#shots + 1] = name .. "\1" .. (frame or "") .. "\1" .. sim.dump(client)
end
assert(loadstring(sceneSource, "@preview.lua"))(sim, shot)
local problems = {}
for _, client in ipairs(sim.clients) do
	for _, problem in ipairs(client.errors) do problems[#problems + 1] = client.name .. ": " .. problem end
end
for _, problem in ipairs(sim.errors) do problems[#problems + 1] = problem end
return table.concat(shots, "\2") .. "\3" .. table.concat(problems, " | ")
"""

_fonts = {}


def font(size, bold, title=False):
    key = (max(6, int(round(size))), bold, title)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(FONT_TITLE if title else FONT_BOLD if bold else FONT, key[0] + (2 if title else 0))
    return _fonts[key]


def runs(text, colour):
    """Split game text into (text, colour) runs : |cffRRGGBB ... |r colours, links and textures dropped."""
    out, current = [], colour
    text = re.sub(r"\|H.-\|h", "", text)
    text = re.sub(r"\|H[^|]*\|h", "", text).replace("|h", "")
    text = re.sub(r"\|A[^|]*\|a", "", text)
    text = re.sub(r"\|T[^|]*\|t", "\u25a0 ", text)  # an icon written into a text : a small square stands for it
    for part in re.split(r"(\|c[0-9a-fA-F]{8}|\|r)", text):
        if part.startswith("|c"):
            current = tuple(int(part[4 + i:6 + i], 16) for i in (0, 2, 4)) + (255,)
        elif part == "|r":
            current = colour
        elif part:
            out.append((part, current))
    return out


class Scene:
    def __init__(self, widgets):
        self.w = {item["id"]: item for item in widgets}
        self.children = {}
        for item in widgets:
            self.children.setdefault(item["parent"], []).append(item["id"])
        self.rects = {}
        self.solving = set()
        self.cut = 0

    # --- what a region inherits
    def scale(self, wid):
        item = self.w[wid]
        return item["scale"] * (self.scale(item["parent"]) if item["parent"] else 1.0)

    def visible(self, wid):
        item = self.w[wid]
        return item["shown"] and (self.visible(item["parent"]) if item["parent"] else True)

    def alpha(self, wid):
        item = self.w[wid]
        return item["alpha"] * (self.alpha(item["parent"]) if item["parent"] else 1.0)

    def strata(self, wid):
        item = self.w[wid]
        if item["strata"]:
            return STRATA.index(item["strata"])
        return self.strata(item["parent"]) if item["parent"] else STRATA.index("MEDIUM")

    def level(self, wid):
        item = self.w[wid]
        if item["level"]:
            return item["level"]
        return (self.level(item["parent"]) + 1) if item["parent"] else 1

    # --- text
    def lines(self, item, width, scale):
        size = (item.get("fsize") or 12) * scale
        face = font(size, "OUTLINE" in (item.get("fflags") or ""), "MORPHEUS" in (item.get("ffile") or "").upper())
        colour = tuple(int(round(c * 255)) for c in (item.get("tcolor") or [1, 1, 1, 1]))
        out = []
        for raw in item["text"].split("\n"):
            pieces = runs(raw, colour)
            if item.get("wrap") and width:
                line, used = [], 0.0
                for text, col in pieces:
                    for word in re.findall(r"\S+\s*", text) or [text]:
                        wide = face.getlength(word)
                        if line and used + face.getlength(word.rstrip()) > width:
                            out.append(line)
                            line, used = [], 0.0
                        line.append((word, col))
                        used += wide
                out.append(line)
            else:
                out.append(pieces)
        return out, face, size

    def text_size(self, item, scale, width=None):
        lines, face, size = self.lines(item, width, scale)
        widest = max([sum(face.getlength(text) for text, _ in line) for line in lines] + [0])
        return widest, len(lines) * size * 1.18

    # --- layout, in the game's coordinates (origin bottom left, y up) : returns left, bottom, right, top
    def rect(self, wid):
        if wid in self.rects:
            return self.rects[wid]
        if wid in self.solving:
            return None
        self.solving.add(wid)
        item = self.w[wid]
        scale = self.scale(wid)
        result = None
        points = item["points"]
        if item["name"] == "UIParent":
            result = (0.0, 0.0, float(SCREEN[0]), float(SCREEN[1]))
        elif points:
            width, height = item["w"] * scale, item["h"] * scale
            xs, ys = {}, {}
            for point, rel, rel_point, x, y in points:
                target = rel or item["parent"]
                base = self.rect(target) if target else (0.0, 0.0, float(SCREEN[0]), float(SCREEN[1]))
                if base is None:
                    continue
                if point == "ALL":
                    xs, ys = {"LEFT": base[0], "RIGHT": base[2]}, {"BOTTOM": base[1], "TOP": base[3]}
                    break
                bx = base[0] if "LEFT" in rel_point else base[2] if "RIGHT" in rel_point else (base[0] + base[2]) / 2
                by = base[3] if "TOP" in rel_point else base[1] if "BOTTOM" in rel_point else (base[1] + base[3]) / 2
                xs["LEFT" if "LEFT" in point else "RIGHT" if "RIGHT" in point else "CENTER"] = bx + x * scale
                ys["TOP" if "TOP" in point else "BOTTOM" if "BOTTOM" in point else "CENTER"] = by + y * scale
            if xs and ys:
                if item["kind"] == "FontString":
                    known = (xs["RIGHT"] - xs["LEFT"]) if ("LEFT" in xs and "RIGHT" in xs) else (width or None)
                    tw, th = self.text_size(item, scale, known)
                    width, height = width or tw, height or th
                if "LEFT" in xs and "RIGHT" in xs:
                    left, right = xs["LEFT"], xs["RIGHT"]
                elif "LEFT" in xs:
                    left, right = xs["LEFT"], xs["LEFT"] + width
                elif "RIGHT" in xs:
                    left, right = xs["RIGHT"] - width, xs["RIGHT"]
                else:
                    left, right = xs["CENTER"] - width / 2, xs["CENTER"] + width / 2
                if "TOP" in ys and "BOTTOM" in ys:
                    bottom, top = ys["BOTTOM"], ys["TOP"]
                elif "TOP" in ys:
                    bottom, top = ys["TOP"] - height, ys["TOP"]
                elif "BOTTOM" in ys:
                    bottom, top = ys["BOTTOM"], ys["BOTTOM"] + height
                else:
                    bottom, top = ys["CENTER"] - height / 2, ys["CENTER"] + height / 2
                result = (left, bottom, right, top)
        self.solving.discard(wid)
        self.rects[wid] = result
        return result

    # --- painting
    def box(self, wid):
        """The rect in picture coordinates (y down), or None."""
        rect = self.rect(wid)
        if rect is None or rect[2] - rect[0] <= 0 or rect[3] - rect[1] <= 0:
            return None
        return (rect[0], SCREEN[1] - rect[3], rect[2], SCREEN[1] - rect[1])

    def paint_texture(self, image, wid):
        item, box = self.w[wid], self.box(wid)
        if box is None:
            return
        left, top, right, bottom = [int(round(v)) for v in box]
        if right <= left or bottom <= top:
            return
        alpha = self.alpha(wid)
        if self.paint_game_texture(image, wid, left, top, right, bottom):
            return
        if "color" in item:
            r, g, b, a = item["color"]
            layer = Image.new("RGBA", (right - left, bottom - top), (int(r * 255), int(g * 255), int(b * 255), int(a * alpha * 255)))
        elif item.get("tex", "").startswith(MEDIA_PREFIX):
            path = os.path.join(ROOT, "addons", "Dawnwatch", *item["tex"][len(MEDIA_PREFIX):].split("\\")) + ".tga"
            if not os.path.isfile(path):
                layer = Image.new("RGBA", (right - left, bottom - top), (0, 255, 0, 255))  # the game's missing-texture green
            else:
                source = Image.open(path).convert("RGBA")
                coords = item.get("coords")
                if coords and len(coords) == 4:
                    w, h = source.size
                    l, r, t, b = coords
                    source = source.crop((int(min(l, r) * w), int(min(t, b) * h), int(max(l, r) * w), int(max(t, b) * h)))
                    if l > r:  # mirrored, as the game draws it when left lies right of right
                        source = source.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                    if t > b:
                        source = source.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
                layer = source.resize((right - left, bottom - top), Image.Resampling.LANCZOS)
                if item.get("round"):
                    # cut round by the game's portrait mask, its edge smoothed
                    big = Image.new("L", ((right - left) * 4, (bottom - top) * 4), 0)
                    ImageDraw.Draw(big).ellipse((0, 0, big.width - 1, big.height - 1), fill=255)
                    cut = big.resize(layer.size, Image.Resampling.LANCZOS)
                    layer.putalpha(ImageChops.multiply(layer.getchannel("A"), cut))
                vertex = item.get("vertex") or [1, 1, 1, 1]
                if any(abs(v - 1) > 0.001 for v in vertex[:3]):
                    # tinted : each channel times the texture's vertex colour, as the game draws it
                    r, g, b, a = layer.split()
                    r, g, b = (ch.point(lambda v, k=k: int(v * k)) for ch, k in zip((r, g, b), vertex[:3]))
                    layer = Image.merge("RGBA", (r, g, b, a))
                alpha *= vertex[3]
                if alpha < 1:
                    layer.putalpha(layer.getchannel("A").point(lambda v: int(v * alpha)))
                if item.get("blend") == "ADD":
                    # added : what lies under it is brightened by its colour, as much as it is opaque
                    added = Image.new("RGB", layer.size, (0, 0, 0))
                    added.paste(layer.convert("RGB"), mask=layer.getchannel("A"))
                    under = image.crop((left, top, right, bottom)).convert("RGB")
                    lit = ImageChops.add(under, added).convert("RGBA")
                    image.paste(lit, (left, top))
                    return
        else:
            return
        image.alpha_composite(layer, (left, top)) if 0 <= left and 0 <= top and right <= SCREEN[0] and bottom <= SCREEN[1] else image.paste(layer, (left, top), layer)

    # --- the game's own parts, sketched. The real art is the game's and is not on this machine : these stand
    # for where a part is and roughly what it is, nothing more.
    def paint_part(self, image, wid):
        item, box = self.w[wid], self.box(wid)
        template = item.get("template") or ""
        if box is None or not template:
            return
        l, t, r, b = [int(round(v)) for v in box]
        if r - l < 3 or b - t < 3:
            return
        alpha = self.alpha(wid)
        layer = Image.new("RGBA", image.size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)

        def band(top, bottom, radius, outline):
            for y in range(t, b):
                k = (y - t) / max(1, b - t - 1)
                draw.line((l + 1, y, r - 2, y), fill=tuple(int(a + (c - a) * k) for a, c in zip(top, bottom)) + (255,))
            draw.rounded_rectangle((l, t, r - 1, b - 1), radius=radius, outline=outline + (255,), width=1)

        if template.startswith("NineSlice:"):
            layout = template.split(":", 1)[1]
            if layout in ("PortraitFrameTemplate", "ButtonFrameTemplateNoPortrait"):
                draw.rectangle((l, t, r - 1, t + 21), fill=(40, 35, 34, 255))
                for i, colour in enumerate(((14, 12, 12), (118, 108, 94), (170, 158, 138), (92, 84, 74), (18, 16, 16))):
                    draw.rectangle((l + i, t + i, r - 1 - i, b - 1 - i), outline=colour + (255,))
                draw.line((l + 4, t + 21, r - 5, t + 21), fill=(92, 84, 74, 255))
                draw.line((l + 4, t + 22, r - 5, t + 22), fill=(14, 12, 12, 255))
                if layout == "PortraitFrameTemplate":
                    # the portrait's round ring is the frame's corner piece : it is there with the portrait hidden too,
                    # empty (0.39.1 : Crimson Hall hid the crest and left it so, and the pictures did not show it)
                    pl, pt, pr, pb = l - 5, t - 7, l + 57, t + 55
                    draw.ellipse((pl + 2, pt, pr - 3, pb - 5), fill=(0, 0, 0, 0))  # open : the portrait shows through
                    draw.ellipse((pl - 4, pt - 4, pr + 2, pb), outline=(14, 12, 12, 255), width=2)
                    draw.ellipse((pl - 2, pt - 2, pr, pb - 2), outline=(170, 158, 138, 255), width=4)
            elif layout == "InsetFrameTemplate":
                for i, colour in enumerate(((16, 14, 14), (104, 94, 84), (30, 26, 26))):
                    draw.rectangle((l + i, t + i, r - 1 - i, b - 1 - i), outline=colour + (255,))
            elif layout == "TooltipDefaultLayout":
                center, edge = item.get("center") or [0.09, 0.09, 0.19, 1], item.get("edge") or [1, 1, 1, 1]
                fill = tuple(int(c * 255) for c in center[:3]) + (int(center[3] * 255),)
                line = tuple(int(c * 255) for c in edge[:3]) + (int(edge[3] * 255),)
                draw.rounded_rectangle((l, t, r - 1, b - 1), radius=4, fill=fill, outline=line if edge[3] > 0 else None, width=1)
        elif template == "UIPanelButtonTemplate":
            if not item["enabled"]:
                band((74, 66, 62), (46, 42, 40), 3, (96, 88, 80))
            elif item.get("locked"):
                band((206, 58, 44), (132, 24, 20), 3, (250, 214, 110))
            else:
                band((150, 24, 22), (86, 10, 10), 3, (186, 148, 62))
        elif template == "UIPanelCloseButton":
            band((168, 30, 26), (96, 12, 12), 3, (186, 148, 62))
            draw.line((l + 7, t + 7, r - 8, b - 8), fill=(250, 214, 110, 255), width=2)
            draw.line((l + 7, b - 8, r - 8, t + 7), fill=(250, 214, 110, 255), width=2)
        elif template == "UICheckButtonTemplate":
            draw.rounded_rectangle((l + 4, t + 4, r - 5, b - 5), radius=2, fill=(12, 9, 9, 255), outline=(170, 140, 70, 255), width=1)
            if item.get("checked"):
                draw.line((l + 7, t + 12, l + 11, b - 8, r - 5, t + 4), fill=(255, 214, 60, 255), width=3)
        elif template in ("InputBoxTemplate", "SearchBoxTemplate"):
            draw.rounded_rectangle((l - 4, t + 1, r + 1, b - 2), radius=3, fill=(8, 6, 6, 235), outline=(120, 108, 92, 255), width=1)
            if template == "SearchBoxTemplate":
                draw.ellipse((l + 3, t + 5, l + 11, t + 13), outline=(170, 160, 140, 255), width=1)
                draw.line((l + 10, t + 12, l + 13, t + 16), fill=(170, 160, 140, 255), width=1)
        else:
            return
        if alpha < 1:
            layer.putalpha(layer.getchannel("A").point(lambda v: int(v * alpha)))
        image.alpha_composite(layer)

    def paint_game_texture(self, image, wid, left, top, right, bottom):
        """A sketch of one of the game's images, by its file or atlas name. True when something was drawn."""
        item = self.w[wid]
        tex, atlas = item.get("tex", ""), item.get("atlas", "")
        vertex = item.get("vertex") or [1, 1, 1, 1]
        alpha = self.alpha(wid) * vertex[3]
        size = (right - left, bottom - top)
        if tex.endswith("UI-Background-Rock") or tex.endswith("UI-Background-Marble"):
            base = (92, 86, 80) if tex.endswith("Rock") else (58, 54, 56)
            tone = tuple(int(c * v) for c, v in zip(base, vertex[:3]))
            layer = Image.new("RGBA", size, tone + (255,))
            # a little grain, the same every time
            state = 12345
            draw = ImageDraw.Draw(layer)
            for _ in range(size[0] * size[1] // 90):
                state = (state * 1103515245 + 12345) & 0x7FFFFFFF
                x, y, d = state % size[0], (state >> 11) % size[1], ((state >> 22) % 23) - 11
                draw.point((x, y), fill=tuple(max(0, min(255, c + d)) for c in tone) + (255,))
        elif tex.endswith("UI-Achievement-Parchment-Horizontal"):
            # golden parchment, darker towards its edges, with a little grain and a few stains
            w, h = size
            layer = Image.new("RGBA", size, (0, 0, 0, 255))
            draw = ImageDraw.Draw(layer)
            for y in range(h):
                for x in range(0, w, 4):
                    dx, dy = abs(x / max(1, w - 1) - 0.5) * 2, abs(y / max(1, h - 1) - 0.5) * 2
                    edge = max(dx ** 6, dy ** 5)
                    k = 1 - 0.45 * edge
                    draw.line((x, y, x + 3, y), fill=(int(206 * k), int(160 * k), int(96 * k), 255))
            state = 4242
            for _ in range(w * h // 60):
                state = (state * 1103515245 + 12345) & 0x7FFFFFFF
                x, y, d = state % w, (state >> 11) % h, ((state >> 22) % 25) - 12
                r, g, b, _ = layer.getpixel((x, y))
                draw.point((x, y), fill=(max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)), 255))
        elif tex.endswith("UI-Achievement-Category-Background"):
            layer = Image.new("RGBA", size, (0, 0, 0, 0))
            draw = ImageDraw.Draw(layer)
            draw.rounded_rectangle((0, 1, size[0] - 1, size[1] - 2), radius=5, fill=(30, 16, 12, 245), outline=(150, 92, 52, 255), width=2)
            draw.line((6, 4, size[0] - 7, 4), fill=(70, 40, 26, 255))
        elif tex.endswith("Indicator-Green") or tex.endswith("Indicator-Gray"):
            layer = Image.new("RGBA", size, (0, 0, 0, 0))
            draw = ImageDraw.Draw(layer)
            body = (40, 200, 40) if tex.endswith("Green") else (120, 116, 110)
            draw.ellipse((1, 1, size[0] - 2, size[1] - 2), fill=body + (255,), outline=(10, 20, 10, 255))
            draw.ellipse((size[0] * 0.3, size[1] * 0.22, size[0] * 0.55, size[1] * 0.45), fill=(230, 255, 230, 200))
        elif tex.startswith("Interface\\Icons\\") or tex.startswith("#"):
            # an icon of the game's : a bevelled square in a colour of its own name, with a mark in the middle
            seed = sum(ord(c) * (i + 1) for i, c in enumerate(tex))
            hue = [(150, 60, 40), (60, 110, 160), (90, 130, 60), (160, 120, 50), (110, 70, 140), (60, 130, 130), (170, 80, 90)][seed % 7]
            layer = Image.new("RGBA", size, hue + (255,))
            draw = ImageDraw.Draw(layer)
            w, h = size
            for i in range(max(1, w // 3)):
                shade = tuple(min(255, int(c * (1.35 - 0.6 * i / max(1, w // 3)))) for c in hue)
                draw.rectangle((i, i, w - 1 - i, h - 1 - i), outline=shade + (255,))
            draw.ellipse((w * 0.3, h * 0.3, w * 0.7, h * 0.7), fill=(235, 215, 160, 255))
        elif atlas.startswith("classicon-"):
            colours = {"warrior": (199, 156, 110), "paladin": (245, 140, 186), "hunter": (171, 212, 115), "rogue": (255, 245, 105), "priest": (240, 240, 240),
                       "shaman": (0, 112, 222), "mage": (105, 204, 240), "warlock": (148, 130, 201), "druid": (255, 125, 10)}
            layer = Image.new("RGBA", size, (0, 0, 0, 0))
            ImageDraw.Draw(layer).ellipse((0, 0, size[0] - 1, size[1] - 1), fill=colours.get(atlas[10:], (128, 128, 128)) + (255,), outline=(40, 30, 20, 255))
        elif tex.endswith("UI-QuestTitleHighlight"):
            layer = Image.new("RGBA", size, tuple(int(255 * v) for v in vertex[:3]) + (0,))
            ramp = Image.linear_gradient("L").rotate(90, expand=True).resize(size)
            edge = Image.linear_gradient("L").rotate(270, expand=True).resize(size)
            layer.putalpha(ImageChops.multiply(ramp, edge).point(lambda v: min(255, int(v * 1.6))))
        elif tex.endswith("UI-ScrollBar-Knob"):
            layer = Image.new("RGBA", size, (0, 0, 0, 0))
            ImageDraw.Draw(layer).rounded_rectangle((2, 0, size[0] - 3, size[1] - 1), radius=3, fill=(190, 150, 62, 255), outline=(250, 214, 110, 255))
        elif atlas == "common-dropdown-a-button":
            layer = Image.new("RGBA", size, (0, 0, 0, 0))
            draw = ImageDraw.Draw(layer)
            draw.ellipse((0, 0, size[0] - 1, size[1] - 1), fill=(60, 16, 14, 255), outline=(190, 150, 62, 255))
            draw.polygon(((4, 6), (size[0] - 5, 6), (size[0] // 2, size[1] - 5)), fill=(250, 214, 110, 255))
        elif tex.endswith("\\Media\\portrait") and not item.get("round"):  # the game's own portrait, ring and all
            path = os.path.join(ROOT, "addons", "Dawnwatch", "Media", "portrait.tga")
            if not os.path.isfile(path):
                return False
            layer = Image.open(path).convert("RGBA").resize(size, Image.Resampling.LANCZOS)
            mask = Image.new("L", size, 0)
            ImageDraw.Draw(mask).ellipse((2, 0, size[0] - 3, size[1] - 5), fill=255)
            layer.putalpha(mask)
            ring = ImageDraw.Draw(image)
            ring.ellipse((left - 4, top - 4, right + 2, bottom), outline=(14, 12, 12, 255), width=2)
            ring.ellipse((left - 2, top - 2, right, bottom - 2), outline=(170, 158, 138, 255), width=4)
        else:
            return False
        if alpha < 1:
            layer.putalpha(layer.getchannel("A").point(lambda v: int(v * alpha)))
        image.alpha_composite(layer, (left, top)) if 0 <= left and 0 <= top and right <= SCREEN[0] and bottom <= SCREEN[1] else image.paste(layer, (left, top), layer)
        return True

    def paint_text(self, image, wid):
        item, box = self.w[wid], self.box(wid)
        if box is None or not item["text"]:
            return
        scale = self.scale(wid)
        left, top, right, bottom = box
        width = right - left
        lines, face, size = self.lines(item, width, scale)
        draw = ImageDraw.Draw(image)
        line_height = size * 1.18
        total = len(lines) * line_height
        vertical = item.get("jv") or "MIDDLE"
        y = top if vertical == "TOP" else bottom - total if vertical == "BOTTOM" else top + ((bottom - top) - total) / 2
        outline = "OUTLINE" in (item.get("fflags") or "")
        for line in lines:
            wide = sum(face.getlength(text) for text, _ in line)
            cut = False
            if wide > width + 1 and not item.get("wrap"):
                # the game cuts a line that does not fit : drop letters until it does, and say so in orange
                cut, self.cut = True, self.cut + 1
                if os.environ.get("DW_SHOW_CUT"): print("  cut:", "".join(text for text, _ in line)[:80])
                budget, kept = width - face.getlength("..."), []
                for text, col in line:
                    while text and face.getlength(text) > budget:
                        text = text[:-1]
                    kept.append((text, col))
                    budget -= face.getlength(text)
                    if budget <= 0:
                        break
                line = kept
                wide = sum(face.getlength(text) for text, _ in line) + face.getlength("...")
            justify = item.get("jh") or "CENTER"
            x = left if justify == "LEFT" else right - wide if justify == "RIGHT" else left + (width - wide) / 2
            for text, col in line:
                if outline:
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        draw.text((x + dx, y + dy), text, font=face, fill=(0, 0, 0, 255))
                draw.text((x, y), text, font=face, fill=col[:3] + (int(col[3] * self.alpha(wid)),))
                x += face.getlength(text)
            if cut:
                draw.text((x, y), "...", font=face, fill=(255, 140, 0, 255))
            y += line_height

    # The game's models cannot be drawn here : an actor of a model scene stands in as a rough shape of its size, where
    # the scene's camera puts it (0.22.0, Santa's sleigh). Known displays : a reindeer, Great-father Winter.
    STAND_INS = {15903: ("deer", 1.15, 2.68, 2.78, (126, 84, 50)), 13369: ("man", 0.4, 0.4, 1.55, (178, 32, 40))}

    def paint_actors(self, image, wid):
        item, rect = self.w[wid], self.rect(wid)
        camera, fov = item.get("camera"), item.get("fov")
        if not rect or not camera or not fov:
            return
        draw = ImageDraw.Draw(image)
        cx, cy = (rect[0] + rect[2]) / 2, (rect[1] + rect[3]) / 2
        half = (rect[2] - rect[0]) / 2
        for actor in item.get("actors", []):
            known = self.STAND_INS.get(actor["display"])
            if not known or not actor["shown"] or not actor["loaded"]:
                continue
            kind, back, front, height, colour = known
            s = actor["scale"]
            x, y, z = (v * s for v in actor["pos"])  # the game draws an actor at its place times its scale
            k = half / ((camera[0] - x) * math.tan(fov / 2))
            facing = 1 if math.sin(actor["yaw"]) >= 0 else -1

            def at(along, up):  # yards along the way it faces and up from its feet -> picture point
                return (cx + (y - camera[1] + facing * along * s) * k, SCREEN[1] - (cy + (z - camera[2] + up * s) * k))
            dark = tuple(int(c * 0.6) for c in colour)
            if kind == "deer":
                for leg in (-0.8, -0.5, 1.0, 1.3):
                    draw.line([at(leg, 1.0), at(leg + 0.25 * facing * facing, 0.05)], fill=dark + (255,), width=max(1, int(k * 0.12)))
                a, b = at(-back * 0.9, 0.75), at(front * 0.62, 1.75)
                draw.ellipse((min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])), fill=colour + (255,))
                h1, h2 = at(front * 0.62, 1.55), at(front, 2.15)
                draw.ellipse((min(h1[0], h2[0]), min(h1[1], h2[1]), max(h1[0], h2[0]), max(h1[1], h2[1])), fill=colour + (255,))
                for tine in (0.0, 0.25):
                    draw.line([at(front * 0.78 - tine, 2.05), at(front * 0.6 - tine, height)], fill=(200, 180, 140, 255), width=max(1, int(k * 0.08)))
            else:
                a, b = at(-back, 0.0), at(front, height * 0.82)
                draw.ellipse((min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])), fill=colour + (255,))
                h1, h2 = at(-back * 0.6, height * 0.7), at(back * 0.6, height)
                draw.ellipse((min(h1[0], h2[0]), min(h1[1], h2[1]), max(h1[0], h2[0]), max(h1[1], h2[1])), fill=(236, 200, 170, 255))
                beard1, beard2 = at(-back * 0.5, height * 0.55), at(back * 0.7, height * 0.78)
                draw.ellipse((min(beard1[0], beard2[0]), min(beard1[1], beard2[1]), max(beard1[0], beard2[0]), max(beard1[1], beard2[1])), fill=(246, 246, 250, 255))
                arm = at(back * 1.4, height * 1.05)
                draw.line([at(back * 0.6, height * 0.65), arm], fill=colour + (255,), width=max(1, int(k * 0.2)))

    # A dress-up model (0.25.0, the Gear page) : the game draws a character in 3D ; here a plain figure stands in, its
    # height the frame's, a sword at its side when something was tried on in a hand or the unit wears one.
    def paint_figure(self, image, wid):
        item, box = self.w[wid], self.box(wid)
        model = item.get("model") or {}
        if not box or not model.get("unit"):
            return
        draw = ImageDraw.Draw(image)
        left, top, right, bottom = box
        h = (bottom - top) * 0.9
        cx, foot = (left + right) / 2, bottom - (bottom - top) * 0.05
        skin, cloth, metal = (196, 160, 128, 255), (120, 112, 140, 255), (170, 170, 182, 255)
        u = h / 8.0  # a figure eight heads tall
        draw.ellipse((cx - 0.5 * u, foot - 8 * u, cx + 0.5 * u, foot - 7 * u), fill=skin)
        draw.polygon([(cx - 1.1 * u, foot - 6.9 * u), (cx + 1.1 * u, foot - 6.9 * u), (cx + 0.8 * u, foot - 4 * u), (cx - 0.8 * u, foot - 4 * u)], fill=metal)
        draw.polygon([(cx - 0.8 * u, foot - 4 * u), (cx + 0.8 * u, foot - 4 * u), (cx + 0.6 * u, foot), (cx + 0.15 * u, foot),
                      (cx, foot - 2.6 * u), (cx - 0.15 * u, foot), (cx - 0.6 * u, foot)], fill=cloth)
        for side in (-1, 1):
            draw.line([(cx + side * 1.05 * u, foot - 6.7 * u), (cx + side * 1.4 * u, foot - 3.6 * u)], fill=metal, width=max(2, int(0.35 * u)))
        if not model.get("sheathed"):
            draw.line([(cx + 1.45 * u, foot - 3.4 * u), (cx + 2.2 * u, foot - 7.4 * u)], fill=(214, 214, 230, 255), width=max(2, int(0.18 * u)))

    def paint(self):
        image = Image.new("RGBA", SCREEN, (0, 0, 0, 255))
        # something like a game world behind the windows : dusk over hills, so that see-through panels show
        ground = ImageDraw.Draw(image)
        for y in range(SCREEN[1]):
            t = y / SCREEN[1]
            ground.line([(0, y), (SCREEN[0], y)], fill=(int(54 + 40 * t), int(74 + 30 * t), int(92 - 30 * t), 255))
        frames = [wid for wid, item in self.w.items() if item["kind"] not in ("Texture", "FontString", "MaskTexture") and self.visible(wid)]
        frames.sort(key=lambda wid: (self.strata(wid), self.level(wid), wid))
        def sliced(cid, layouts):
            template = self.w[cid].get("template") or ""
            return self.w[cid]["shown"] and template.startswith("NineSlice:") and template.split(":", 1)[1] in layouts
        for wid in frames:
            if sliced(wid, ("TooltipDefaultLayout", "InsetFrameTemplate")):
                continue  # drawn with the frame it belongs to : the game gives it that frame's level
            kids = self.children.get(wid, [])
            for cid in [c for c in kids if sliced(c, ("TooltipDefaultLayout",))]:
                self.paint_part(image, cid)
            self.paint_part(image, wid)
            rims = [c for c in kids if sliced(c, ("InsetFrameTemplate",))]
            regions = [rid for rid in kids if self.w[rid]["kind"] in ("Texture", "FontString") and self.w[rid]["shown"]]
            regions.sort(key=lambda rid: (LAYERS.index(self.w[rid]["layer"] or "ARTWORK"), rid))
            ground_first = [rid for rid in regions if (self.w[rid]["layer"] or "ARTWORK") == "BACKGROUND"]
            regions = ground_first + [-c for c in rims] + [rid for rid in regions if rid not in ground_first]
            for rid in regions:
                if rid < 0:
                    self.paint_part(image, -rid)
                    continue
                if self.w[rid]["kind"] == "Texture":
                    self.paint_texture(image, rid)
                else:
                    self.paint_text(image, rid)
            item = self.w[wid]
            if item["kind"] == "ModelScene":
                self.paint_actors(image, wid)
            if item["kind"] == "DressUpModel":
                self.paint_figure(image, wid)
            if item["kind"] == "EditBox" and item["text"] and item.get("multi"):
                # a box of many lines : its text wrapped, from its top down, as tall as the text is
                rect = self.rect(wid)
                if rect and rect[2] > rect[0]:
                    clone = dict(item, kind="FontString", jh="LEFT", jv="TOP", wrap=True)
                    self.w[-wid] = clone
                    _, tall = self.text_size(clone, self.scale(wid), rect[2] - rect[0])
                    self.rects[-wid] = (rect[0], rect[3] - tall, rect[2], rect[3])
                    self.paint_text(image, -wid)
            elif item["kind"] == "EditBox" and item["text"]:
                # the box's own text, inside its insets
                box = self.box(wid)
                if box:
                    clone = dict(item, kind="FontString", jh="LEFT", wrap=False)
                    self.w[-wid] = clone
                    self.rects[-wid] = (self.rect(wid)[0] + 6, self.rect(wid)[1], self.rect(wid)[2] - 6, self.rect(wid)[3])
                    self.paint_text(image, -wid)
        return image

    def spills(self):
        """What runs off the page on screen : (page key, how many visible parts reach past its bottom or right edge)."""
        out = []
        for wid, item in self.w.items():
            if not item.get("page") or not self.visible(wid):
                continue
            page = self.rect(wid)
            if page is None:
                continue
            count, todo = 0, list(self.children.get(wid, []))
            while todo:
                cid = todo.pop()
                child = self.w[cid]
                if not self.visible(cid) or self.strata(cid) != self.strata(wid):
                    continue  # a menu opened over the page stands above it, and may reach past it
                todo.extend(self.children.get(cid, []))
                rect = self.rect(cid)
                if rect is None or rect[2] - rect[0] <= 0 or rect[3] - rect[1] <= 0:
                    continue
                if child["kind"] == "FontString" and not child["text"]:
                    continue
                if rect[1] < page[1] - 2 or rect[2] > page[2] + 2:
                    count += 1
                    if os.environ.get("DW_SPILL"):  # which part : its kind, text and place against the page's
                        print("  spill on %s: %s %r %s (page %s)" % (item["page"], child["kind"], (child.get("text") or "")[:40], rect, page))
            if count:
                out.append((item["page"], count))
        return out

    def named(self, name):
        for wid, item in self.w.items():
            if item["name"] == name:
                return wid
        return None


def main():
    args = sys.argv[1:]
    only = args[args.index("--only") + 1].lower() if "--only" in args else None
    mock = run.read(os.path.join(HERE, "mock.lua"))
    files = run.toc_files(run.ADDON)
    # preview.lua, then every preview_*.lua in a block of its own : the later files use the first one's guild
    scenes = run.read(os.path.join(HERE, "preview.lua"))
    for name in sorted(os.listdir(HERE)):
        if name.startswith("preview_") and name.endswith(".lua"):
            scenes += "\ndo\n" + run.read(os.path.join(HERE, name)) + "\nend\n"
    methods, events = run.known_methods(), run.known_events()
    known = "return {\n" + "".join("  %s = %s,\n" % (kind, run.lua_set(names)) for kind, names in methods.items()) + "}"
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    text = lua.execute("return function(...) local go = assert(loadstring(select(5, ...), '@glue')) return go(...) end")(
        mock, lua.table_from(files), scenes, 0, GLUE, known, "return " + run.lua_set(events), lua.table_from(run.mock_extensions()))
    shots, _, problems = text.partition("\3")
    os.makedirs(OUT, exist_ok=True)
    for shot in shots.split("\2"):
        if not shot:
            continue
        name, frame, dump = shot.split("\1", 2)
        if only and only not in name.lower():
            continue
        scene = Scene(json.loads(dump))
        image = scene.paint()
        crop = None
        if frame:
            boxes = [scene.box(scene.named(part)) for part in frame.split(",") if scene.named(part) and scene.visible(scene.named(part))]
            boxes = [box for box in boxes if box]
            if boxes:
                pad = 16
                crop = (max(0, int(min(b[0] for b in boxes)) - pad), max(0, int(min(b[1] for b in boxes)) - pad),
                        min(SCREEN[0], int(max(b[2] for b in boxes)) + pad), min(SCREEN[1], int(max(b[3] for b in boxes)) + pad))
        if crop:
            image = image.crop(crop)
        path = os.path.join(OUT, name + ".png")
        image.convert("RGB").save(path)
        spilled = scene.spills()
        notes = (["%d line(s) cut off for lack of room" % scene.cut] if scene.cut else []) + \
            ["%d part(s) run off the page %s" % (count, page) for page, count in spilled]
        print("%-28s %4d x %-4d %s" % (name, image.size[0], image.size[1], "; ".join(notes)))
    if problems:
        print("\nerrors while building the scenes: " + problems)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
