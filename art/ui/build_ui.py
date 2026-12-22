"""Draws the UI icons in white and gray so the game can tint them. Run: python art/ui/build_ui.py"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

S = 4
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "export", "ui")

LIT = (255, 255, 255, 255)
SHADE = (196, 196, 196, 255)
HOLE = (0, 0, 0, 0)

# ---------------------------------------------------------------- helpers

def sc(points):
    return [(x * S, y * S) for x, y in points]


def chamfer(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def finish(img, size):
    """Supersampled -> final size, premultiplied so edges don't get dark fringes."""
    return img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ---------------------------------------------------------------- icons (128 x 128)
# Details are cut out (HOLE), never drawn dark, so a tinted icon stays one colour family.

def icon_flag(d):
    d.polygon(sc([(20, 10), (29, 10), (29, 118), (20, 118)]), fill=LIT)
    d.polygon(sc([(25, 10), (29, 10), (29, 118), (25, 118)]), fill=SHADE)
    quad = [(33, 16), (116, 26), (116, 80), (33, 70)]  # top-left, top-right, bottom-right, bottom-left
    cols, rows = 5, 3
    for i in range(cols):
        for j in range(rows):
            def at(u, v):
                return lerp(lerp(quad[0], quad[1], u), lerp(quad[3], quad[2], u), v)
            u0, u1, v0, v1 = i / cols, (i + 1) / cols, j / rows, (j + 1) / rows
            if (i + j) % 2 == 0:
                d.polygon(sc([at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1)]), fill=LIT if j < 2 else SHADE)


def icon_road(d):
    d.polygon(sc([(44, 12), (84, 12), (120, 116), (8, 116)]), fill=LIT)
    d.polygon(sc([(64, 12), (84, 12), (120, 116), (64, 116)]), fill=SHADE)
    for top, bottom in ((18, 34), (46, 68), (84, 116)):
        wt, wb = 1.5 + top * 0.06, 1.5 + bottom * 0.06
        d.polygon(sc([(64 - wt, top), (64 + wt, top), (64 + wb, bottom), (64 - wb, bottom)]), fill=HOLE)


def icon_trophy(d):
    d.polygon(sc([(30, 20), (10, 22), (12, 46), (38, 62), (40, 50), (24, 42), (22, 32), (31, 31)]), fill=SHADE)
    d.polygon(sc([(98, 20), (118, 22), (116, 46), (90, 62), (88, 50), (104, 42), (106, 32), (97, 31)]), fill=SHADE)
    d.polygon(sc([(26, 12), (102, 12), (96, 56), (76, 74), (52, 74), (32, 56)]), fill=LIT)
    d.polygon(sc([(64, 12), (102, 12), (96, 56), (76, 74), (64, 74)]), fill=SHADE)
    d.polygon(sc([(56, 74), (72, 74), (75, 96), (53, 96)]), fill=SHADE)
    d.polygon(sc([(34, 96), (94, 96), (100, 116), (28, 116)]), fill=LIT)
    d.polygon(sc([(64, 96), (94, 96), (100, 116), (64, 116)]), fill=SHADE)


def icon_bone(d):
    """A bone lying diagonally: octagon knobs at both ends, lit along the top, shaded underneath."""
    def turn(points):
        angle = math.radians(-35)
        cos, sin = math.cos(angle), math.sin(angle)
        return [(64 + (x - 64) * cos - (y - 64) * sin, 64 + (x - 64) * sin + (y - 64) * cos) for x, y in points]

    def knob(cx, cy, r):
        return [(cx + math.cos(k * math.pi / 4 + math.pi / 8) * r, cy + math.sin(k * math.pi / 4 + math.pi / 8) * r) for k in range(8)]

    knobs = [(22, 52), (22, 76), (106, 52), (106, 76)]
    for cx, cy in knobs:
        d.polygon(sc(turn(knob(cx, cy, 15))), fill=LIT)
    d.polygon(sc(turn([(22, 54), (106, 54), (106, 74), (22, 74)])), fill=LIT)
    # Shaded underside: the lower knobs and the shaft's lower half.
    for cx, cy in knobs[1::2]:
        d.polygon(sc(turn([p for p in knob(cx, cy, 15) if p[1] >= cy - 0.01] + [(cx - 15, cy), (cx + 15, cy)])), fill=SHADE)
    d.polygon(sc(turn([(24, 64), (104, 64), (104, 74), (24, 74)])), fill=SHADE)


def icon_chevron(d):
    d.polygon(sc([(82, 10), (106, 32), (70, 64), (106, 96), (82, 118), (28, 64)]), fill=LIT)
    d.polygon(sc([(28, 64), (70, 64), (106, 96), (82, 118)]), fill=SHADE)


def icon_play(d):
    d.polygon(sc([(28, 10), (116, 64), (28, 118)]), fill=LIT)
    d.polygon(sc([(28, 64), (116, 64), (28, 118)]), fill=SHADE)


ICONS = {
    "IconFlag": icon_flag,
    "IconRoad": icon_road,
    "IconTrophy": icon_trophy,
    "IconBone": icon_bone,
    "IconChevronLeft": icon_chevron,
    "IconPlay": icon_play,
}

# How the contact sheet tints them (same as the game's DesignTokens).
SHEET_TINTS = [(255, 200, 30), (240, 240, 232), (32, 24, 6), (82, 86, 98)]


def tint(img, colour):
    r, g, b, a = img.split()
    grey = r
    tinted = Image.merge("RGB", [grey.point(lambda v, c=c: v * c // 255) for c in colour])
    return Image.merge("RGBA", (*tinted.split(), a))


def build():
    os.makedirs(OUT, exist_ok=True)
    for stale in os.listdir(OUT):
        if stale.endswith(".png"):
            os.remove(os.path.join(OUT, stale))
    icons = {}
    for name, draw_fn in ICONS.items():
        img = Image.new("RGBA", (128 * S, 128 * S), (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(img))
        icons[name] = finish(img, (128, 128))
    # Mirrored, not rotated, so the shaded facet stays at the bottom.
    icons["IconChevronRight"] = icons["IconChevronLeft"].transpose(Image.FLIP_LEFT_RIGHT)
    for name, img in icons.items():
        img.save(os.path.join(OUT, f"{name}.png"))

    cell = 150
    sheet = Image.new("RGBA", (len(icons) * cell, len(SHEET_TINTS) * cell + 24), (40, 43, 52, 255))
    draw = ImageDraw.Draw(sheet)
    for column, (name, img) in enumerate(icons.items()):
        for row, colour in enumerate(SHEET_TINTS):
            bg = (40, 43, 52, 255) if row != 2 else (255, 200, 30, 255)
            draw.rectangle([column * cell, row * cell, (column + 1) * cell - 1, (row + 1) * cell - 1], fill=bg)
            sheet.alpha_composite(tint(img, colour), (column * cell + 11, row * cell + 11))
        draw.text((column * cell + 8, len(SHEET_TINTS) * cell + 6), name, fill=(255, 255, 255, 255), font=ImageFont.load_default())
    sheet.save(os.path.join(OUT, "kit.png"))


if __name__ == "__main__":
    build()
