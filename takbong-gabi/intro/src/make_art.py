"""Draws the pixel art and synthesises the sound effects for the intro cutscene.

Run from anywhere:  python make_art.py
Writes ../art/*.png and ../audio/*.wav (every image is drawn 1 pixel = 1 game pixel, no smoothing).
Palette is lifted from the game's own sprites so the cutscene matches.
"""
import math
import os
import random
import struct
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "art")
AUDIO = os.path.join(HERE, "..", "audio")
FONT = os.path.join(HERE, "..", "..", "assets", "fonts", "PressStart2P-Regular.ttf")
os.makedirs(ART, exist_ok=True)
os.makedirs(AUDIO, exist_ok=True)


def C(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# --- palette (from city.png, sky.png, road.png and the runner sprite) ---
OUT = C("#1a1028")
INK = C("#0a0e30")
NAVY = C("#1a1f4a")
NAVY2 = C("#22264f")
NAVY3 = C("#2b2f63")
SKY = C("#24316e")
WALL = C("#7a5a5a")
WALL_L = C("#8d6a68")
WALL_D = C("#5f4549")
TEAL = C("#3e7a6e")
TEAL_L = C("#4f7a6a")
ROOF = C("#3d5280")
ROOF_L = C("#5a72a8")
ROOF_D = C("#2a3860")
TRIM = C("#c7bfae")
CREAM = C("#f4f0e4")
GOLD = C("#ffcf5a")
GOLD_L = C("#ffd77a")
GOLD_XL = C("#fff2b0")
AMBER = C("#e09a3a")
RED = C("#e0433a")
RED_D = C("#a82a32")
WOOD = C("#8a5a3c")
WOOD_D = C("#5a3a28")
SKIN = C("#c98a5b")
SKIN_D = C("#9c6440")
HAIR = C("#2a1d26")
BLUE = C("#2f4f99")
BLUE_D = C("#223a73")
CONCRETE = C("#6a6a80")
CONCRETE_D = C("#4a4a5e")
CONCRETE_L = C("#9a9aae")
SCREEN = C("#bfe8ff")
SCREEN_D = C("#7fb8e8")


class Cv:
    """A tiny pixel canvas: half-open rectangles, no anti-aliasing."""

    def __init__(self, w, h, fill=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), fill)
        self.d = ImageDraw.Draw(self.im)

    def r(self, x0, y0, x1, y1, c):
        self.d.rectangle([x0, y0, x1 - 1, y1 - 1], fill=c)

    def box(self, x0, y0, x1, y1, fill, line=OUT):
        self.r(x0, y0, x1, y1, line)
        self.r(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), c)

    def poly(self, pts, c):
        self.d.polygon(pts, fill=c)

    def ell(self, x0, y0, x1, y1, c):
        self.d.ellipse([x0, y0, x1 - 1, y1 - 1], fill=c)

    def line(self, pts, c, w=1):
        self.d.line(pts, fill=c, width=w)

    def blend(self, draw_fn):
        """draw_fn(ImageDraw) paints on a transparent layer that is alpha-composited on top."""
        layer = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(layer))
        self.im.alpha_composite(layer)
        self.d = ImageDraw.Draw(self.im)

    def glow(self, cx, cy, rx, ry, color, strength=90, steps=30):
        def f(d):
            for i in range(steps):
                t = i / (steps - 1)
                a = max(1, int(strength * (1 - t) ** 1.6 / steps * 2.4))
                ex, ey = rx * (1 - t * 0.85), ry * (1 - t * 0.85)
                d.ellipse([cx - ex, cy - ey, cx + ex, cy + ey], fill=color[:3] + (a,))
        self.blend(f)

    def text(self, x, y, s, c, size=8):
        f = ImageFont.truetype(FONT, size)
        self.d.text((x, y), s, font=f, fill=c)

    def save(self, name):
        self.im.save(os.path.join(ART, name))


def lit_window(c, x, y, w, h, lit=True, curtains=True):
    c.r(x - 3, y - 3, x + w + 3, y + h + 3, OUT)
    c.r(x - 2, y - 2, x + w + 2, y + h + 2, TRIM)
    c.r(x - 1, y - 1, x + w + 1, y + h + 1, OUT)
    if lit:
        for i in range(h):  # warm vertical gradient
            t = i / max(1, h - 1)
            col = GOLD_XL if t < 0.12 else (GOLD_L if t < 0.55 else GOLD)
            c.r(x, y + i, x + w, y + i + 1, col)
        if curtains:
            c.r(x, y, x + 7, y + h, RED)
            c.r(x + 2, y, x + 3, y + h, RED_D)
            c.r(x + w - 7, y, x + w, y + h, RED)
            c.r(x + w - 4, y, x + w - 3, y + h, RED_D)
    else:
        c.r(x, y, x + w, y + h, SKY)
        c.r(x + 3, y + 3, x + 9, y + 5, C("#3a4a90"))
        c.r(x + 3, y + 3, x + 5, y + 9, C("#3a4a90"))
    mid = x + w // 2
    c.r(mid - 1, y, mid + 1, y + h, OUT)
    c.r(x, y + h // 2 - 1, x + w, y + h // 2 + 1, OUT)
    c.r(x - 4, y + h + 3, x + w + 4, y + h + 6, CONCRETE_L)  # sill
    c.r(x - 4, y + h + 5, x + w + 4, y + h + 6, CONCRETE_D)


def star(c, cx, cy, r, col, col2):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    c.poly(pts, col)
    pts2 = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r * 0.62 if i % 2 == 0 else r * 0.28
        pts2.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    c.poly(pts2, col2)


# ------------------------------------------------------------------ house
def house():
    W, H = 340, 300
    c = Cv(W, H)
    base = 276
    # soft light spilling out of the lit upper window and the doorway
    c.glow(220, 118, 92, 70, GOLD, 70)
    c.glow(96, 238, 60, 60, GOLD, 60)
    # lower body
    c.box(40, 160, 300, base, WALL)
    for y in range(172, base, 14):
        c.r(41, y, 299, y + 1, WALL_D)
    for x in range(41, 299, 26):
        c.r(x, 161, x + 1, base, WALL_L)
    # upper body
    c.box(70, 86, 270, 160, WALL)
    for y in range(98, 160, 14):
        c.r(71, y, 269, y + 1, WALL_D)
    # gable roof (corrugated tin)
    apex_y, base_y = 16, 84
    for y in range(apex_y, base_y):
        t = (y - apex_y) / (base_y - apex_y)
        half = 6 + t * (122 - 6)
        x0, x1 = int(170 - half), int(170 + half)
        band = ROOF_L if (y // 3) % 2 == 0 else ROOF
        c.r(x0, y, x1, y + 1, OUT)
        c.r(x0 + 2, y, x1 - 2, y + 1, band)
    for x in range(52, 290, 10):  # tin ribs, only where there is roof
        for y in range(apex_y + 4, base_y):
            half = 6 + (y - apex_y) / (base_y - apex_y) * 116
            if abs(x - 170) < half - 3:
                c.px(x, y, ROOF_D)
    c.r(160, 12, 180, 17, ROOF_D)
    c.r(160, 12, 180, 14, ROOF_L)
    c.r(48, base_y, 292, base_y + 8, OUT)
    c.r(49, base_y, 291, base_y + 6, ROOF_D)
    c.r(49, base_y, 291, base_y + 2, ROOF)
    # christmas lights along the eaves
    cols = [RED, GOLD, C("#7be0a0"), C("#7fb8ff")]
    for i, x in enumerate(range(54, 290, 9)):
        c.r(x, base_y + 8, x + 3, base_y + 11, cols[i % 4])
        c.px(x + 1, base_y + 7, OUT)
    # porch awning between the floors
    c.r(28, 150, 312, 164, OUT)
    c.r(29, 151, 311, 162, ROOF_D)
    c.r(29, 151, 311, 153, ROOF_L)
    for x in range(30, 311, 10):
        c.r(x, 153, x + 1, 162, ROOF)
    # windows
    lit_window(c, 190, 98, 60, 44, True)       # his window (upper right)
    lit_window(c, 92, 98, 60, 44, False)
    lit_window(c, 152, 190, 46, 38, True, curtains=False)
    lit_window(c, 238, 190, 46, 38, False)
    # window glow on the wall right outside the lit one
    c.glow(220, 120, 70, 56, GOLD, 60)
    # doorway (the door itself is a separate sprite so it can swing open)
    c.r(72, 194, 122, base, OUT)
    c.r(74, 196, 120, base, TRIM)
    c.r(76, 198, 118, base, OUT)
    for i in range(base - 198):  # warm hallway light
        t = i / (base - 198)
        c.r(77, 198 + i, 117, 199 + i, GOLD_L if t < 0.6 else GOLD)
    c.r(77, 198, 117, 204, AMBER)
    c.r(100, 214, 102, base, C("#e8b84a"))   # hallway wall seam
    c.r(77, base - 6, 117, base, AMBER)
    # steps
    c.box(68, base, 126, base + 6, CONCRETE_L)
    c.box(62, base + 6, 132, base + 12, CONCRETE)
    # hanging parol by the door (the game's star lantern)
    c.line([(140, 164), (140, 178)], OUT)
    c.glow(140, 190, 26, 26, GOLD, 90)
    star(c, 140, 190, 12, OUT, OUT)
    star(c, 140, 190, 11, AMBER, GOLD)
    c.r(139, 187, 142, 190, GOLD_XL)
    c.r(135, 201, 137, 212, RED)
    c.r(143, 201, 145, 210, RED_D)
    # poinsettia pot
    c.box(48, 262, 66, 276, WOOD)
    for (px_, py_) in [(50, 254), (56, 250), (62, 254), (53, 258), (60, 258)]:
        c.ell(px_ - 5, py_ - 4, px_ + 5, py_ + 4, RED)
        c.px(px_, py_, GOLD)
    c.ell(54, 254, 60, 260, TEAL)
    # low front fence with a gate gap, plus end pillars
    c.r(0, 284, 62, 300, OUT)
    c.r(0, 286, 62, 300, CONCRETE)
    c.r(0, 286, 62, 289, CONCRETE_L)
    c.r(132, 284, 340, 300, OUT)
    c.r(132, 286, 340, 300, CONCRETE)
    c.r(132, 286, 340, 289, CONCRETE_L)
    for x in range(6, 340, 22):
        if not (60 < x < 134):
            c.r(x, 292, x + 12, 293, CONCRETE_D)
    for x0 in (0, 322):
        c.box(x0, 268, x0 + 18, 300, CONCRETE)
        c.r(x0 - 1, 266, x0 + 19, 271, OUT)
        c.r(x0, 267, x0 + 18, 270, CONCRETE_L)
    c.save("house.png")


def door():
    c = Cv(42, 82)
    c.box(0, 0, 42, 82, WOOD)
    for y in (6, 40):
        c.box(6, y, 36, y + 28, WOOD_D)
        c.r(8, y + 2, 34, y + 4, C("#6e4630"))
    c.ell(31, 40, 36, 45, GOLD)
    c.save("door.png")


# ---------------------------------------------------------------- bedroom
def bedroom():
    W, H = 320, 150
    c = Cv(W, H)
    c.r(0, 0, W, H, NAVY2)
    for x in range(0, W, 8):                       # wallpaper stripes
        c.r(x, 0, x + 4, 110, NAVY)
    c.r(0, 104, W, 112, NAVY3)                     # wainscot rail
    c.r(0, 110, W, 112, OUT)
    c.r(0, 112, W, H, HAIR)                        # floor
    for x in range(0, W, 22):
        c.r(x, 112, x + 1, H, OUT)
    for y in range(124, H, 14):
        c.r(0, y, W, y + 1, C("#34252f"))
    # window
    c.r(228, 10, 304, 96, OUT)
    c.r(230, 12, 302, 94, TRIM)
    c.r(232, 14, 300, 92, OUT)
    c.r(234, 16, 298, 90, INK)
    for i in range(74):
        t = i / 74
        c.r(234, 16 + i, 298, 17 + i, SKY if t > 0.55 else (C("#1d2a63") if t > 0.25 else C("#141d4c")))
    rnd = random.Random(7)
    for _ in range(16):
        c.px(rnd.randint(236, 296), rnd.randint(18, 60), CREAM)
    c.ell(268, 22, 286, 40, C("#fff8dc"))
    c.ell(274, 22, 290, 38, C("#141d4c"))       # crescent moon bite
    c.r(265, 53, 267, 90, OUT)                  # muntins
    c.r(234, 53, 298, 55, OUT)
    c.r(232, 94, 302, 100, CONCRETE_L)
    c.r(232, 98, 302, 100, CONCRETE_D)
    c.line([(246, 16), (246, 28)], OUT)          # parol hanging in the window
    star(c, 246, 36, 9, AMBER, GOLD)
    c.r(243, 44, 244, 52, RED)
    c.r(248, 44, 249, 50, RED_D)
    # moonlight on the floor and wall
    def moon(d):
        d.polygon([(232, 100), (302, 100), (276, 150), (150, 150)], fill=(150, 180, 255, 34))
        d.polygon([(230, 14), (232, 98), (170, 98), (170, 30)], fill=(150, 180, 255, 18))
    c.blend(moon)
    # clock showing 4:21
    c.ell(104, 22, 138, 56, OUT)
    c.ell(106, 24, 136, 54, CREAM)
    for i in range(12):
        a = i * math.pi / 6
        c.px(int(121 + math.sin(a) * 12), int(39 - math.cos(a) * 12), OUT)
    c.line([(121, 39), (121 + math.sin(math.radians(130)) * 7, 39 - math.cos(math.radians(130)) * 7)], OUT, 2)
    c.line([(121, 39), (121 + math.sin(math.radians(126)) * 11, 39 - math.cos(math.radians(126)) * 11)], RED_D)
    # wall calendar: Dec 16 circled, "9/9" promise
    c.box(160, 18, 208, 66, CREAM)
    c.r(161, 19, 207, 29, RED)
    c.text(166, 20, "DEC", CREAM, 8)
    for gy in range(3):
        for gx in range(3):
            c.r(168 + gx * 13, 35 + gy * 9, 174 + gx * 13, 40 + gy * 9, TRIM)
    c.r(168, 35, 174, 40, RED)
    c.box(186, 50, 212, 64, GOLD)
    c.text(188, 54, "9/9", OUT, 8)
    # bed: headboard, frame, sheet, blanket
    c.box(14, 60, 24, 122, WOOD_D)
    c.r(15, 61, 17, 121, WOOD)
    c.box(14, 104, 178, 122, WOOD_D)
    c.box(24, 92, 176, 106, TRIM)
    c.box(24, 100, 176, 110, CREAM)
    # pillow + sleeping head (turned to the viewer)
    c.box(26, 80, 66, 96, CREAM)
    c.r(27, 90, 65, 95, TRIM)
    c.ell(34, 62, 58, 90, SKIN)
    c.ell(46, 70, 58, 90, SKIN_D)
    c.ell(32, 56, 60, 76, HAIR)
    c.r(32, 66, 38, 72, HAIR)
    for tx in (31, 38, 45, 52, 58):          # bedhead tufts
        c.poly([(tx, 60), (tx + 4, 52 + (tx % 3)), (tx + 6, 61)], HAIR)
    c.r(40, 76, 44, 77, OUT)                 # closed eyes
    c.r(49, 76, 53, 77, OUT)
    c.r(44, 83, 49, 85, C("#5a1020"))         # mouth, slightly open
    c.px(40, 72, OUT); c.px(41, 71, OUT); c.px(42, 71, OUT)
    c.px(49, 71, OUT); c.px(50, 71, OUT); c.px(51, 72, OUT)
    c.r(36, 80, 39, 82, C("#d9805a"))          # cheek blush
    # blanket over the body, with folds and a foot sticking out
    c.poly([(62, 90), (120, 80), (172, 86), (178, 108), (60, 108)], OUT)
    c.poly([(64, 92), (120, 83), (170, 88), (175, 106), (62, 106)], RED_D)
    c.poly([(64, 92), (120, 83), (170, 88), (170, 92), (120, 88), (64, 97)], RED)
    for fx in (84, 104, 130, 152):
        c.line([(fx, 90), (fx + 6, 104)], C("#80202a"))
    c.box(172, 96, 190, 108, SKIN)
    c.r(173, 105, 189, 108, SKIN_D)
    # arm flopped off the bed toward the phone
    # bedside table with the phone propped on a charger
    c.box(190, 108, 226, 114, WOOD)
    c.box(194, 114, 222, 136, WOOD_D)
    c.r(196, 116, 220, 118, WOOD)
    c.box(206, 80, 218, 108, OUT)
    c.r(207, 82, 217, 106, SCREEN)
    c.r(207, 82, 217, 86, SCREEN_D)
    c.r(209, 92, 215, 94, CREAM)
    c.r(209, 97, 215, 99, CREAM)
    c.glow(212, 94, 36, 34, C("#9fd8ff"), 110)
    # slippers
    c.box(150, 134, 168, 142, CREAM)
    c.r(151, 140, 167, 142, RED)
    c.box(136, 138, 154, 146, CREAM)
    c.r(137, 144, 153, 146, RED)
    c.save("bedroom.png")


# ---------------------------------------------------------- shocked face
def face():
    W, H = 320, 144
    c = Cv(W, H)
    cx = 160
    # shoulders / shirt (the runner's red shirt)
    c.poly([(70, 144), (84, 112), (236, 112), (250, 144)], OUT)
    c.poly([(74, 144), (88, 115), (232, 115), (246, 144)], RED)
    c.poly([(74, 144), (88, 115), (120, 115), (112, 144)], RED_D)
    c.poly([(132, 112), (160, 134), (188, 112)], OUT)
    c.poly([(137, 112), (160, 128), (183, 112)], SKIN_D)
    # neck
    c.r(138, 100, 182, 118, SKIN_D)
    # hair back mass with bedhead spikes
    c.ell(88, 6, 232, 90, OUT)
    for sx, sy, sw in [(92, 22, 24), (116, 4, 24), (146, 0, 22), (176, 2, 24), (204, 16, 24)]:
        c.poly([(sx, sy + 34), (sx + sw // 2 + 6, sy - 10), (sx + sw, sy + 34)], OUT)
    # face
    c.ell(100, 20, 220, 118, OUT)
    c.ell(102, 22, 218, 116, SKIN)
    c.ell(170, 26, 218, 116, SKIN_D)
    c.ell(102, 22, 190, 100, SKIN)
    # hair fringe
    c.poly([(98, 52), (104, 26), (126, 14), (160, 12), (196, 16), (216, 30), (222, 54),
            (204, 36), (190, 46), (176, 34), (156, 48), (140, 34), (122, 48), (110, 36)], HAIR)
    c.poly([(116, 22), (134, 14), (160, 12), (150, 24)], C("#3b2c38"))
    # eyes: huge, white, tiny pupils (maximum "I overslept")
    for ex in (134, 186):
        c.ell(ex - 17, 50, ex + 17, 88, OUT)
        c.ell(ex - 15, 52, ex + 15, 86, CREAM)
        c.ell(ex - 4, 62, ex + 4, 76, OUT)
        c.r(ex - 2, 64, ex, 66, CREAM)
    # raised brows
    c.line([(114, 46), (128, 38), (150, 40)], OUT, 4)
    c.line([(170, 40), (192, 38), (208, 46)], OUT, 4)
    # wide open yell
    c.ell(136, 92, 186, 122, OUT)
    c.ell(138, 94, 184, 120, C("#5a1020"))
    c.r(142, 94, 180, 100, CREAM)
    c.ell(146, 108, 176, 122, RED)
    # sweat drops
    for dx, dy in ((226, 40), (94, 60)):
        c.poly([(dx, dy - 10), (dx + 7, dy + 4), (dx - 7, dy + 4)], OUT)
        c.ell(dx - 8, dy, dx + 8, dy + 16, OUT)
        c.poly([(dx, dy - 8), (dx + 5, dy + 4), (dx - 5, dy + 4)], C("#9fd8ff"))
        c.ell(dx - 6, dy + 2, dx + 6, dy + 14, C("#9fd8ff"))
        c.r(dx - 3, dy + 4, dx - 1, dy + 8, CREAM)
    # blush + pillow crease
    c.r(112, 96, 126, 100, C("#d9805a"))
    c.line([(196, 84), (212, 90)], SKIN_D, 2)
    c.save("gabi_face.png")


# ---------------------------------------------------------- sleeping face
def face_sleep():
    """Same head as the shocked close-up, but fast asleep under the blanket (the calm before the panic)."""
    W, H = 320, 144
    c = Cv(W, H)
    # pillow behind the head and the red blanket pulled up to his chin
    c.ell(40, 78, 280, 170, OUT)
    c.ell(44, 80, 276, 168, CREAM)
    c.ell(60, 96, 260, 168, C("#e6e0cc"))
    # head, slightly lower and tilted into the pillow
    c.ell(88, 8, 232, 96, OUT)
    for sx, sy, sw in [(94, 24, 24), (122, 8, 22), (152, 4, 22), (182, 8, 24), (206, 22, 22)]:
        c.poly([(sx, sy + 36), (sx + sw // 2 + 4, sy - 6), (sx + sw, sy + 36)], OUT)
    c.ell(100, 24, 220, 124, OUT)
    c.ell(102, 26, 218, 122, SKIN)
    c.ell(176, 30, 218, 122, SKIN_D)
    c.ell(102, 26, 192, 108, SKIN)
    c.poly([(98, 56), (104, 30), (126, 18), (160, 16), (196, 20), (216, 34), (222, 58),
            (204, 40), (190, 50), (176, 38), (156, 52), (140, 38), (122, 52), (110, 40)], HAIR)
    c.poly([(116, 26), (134, 18), (160, 16), (150, 28)], C("#3b2c38"))
    # closed eyes and relaxed brows
    for ex in (134, 186):
        c.line([(ex - 16, 74), (ex - 8, 82), (ex, 84), (ex + 8, 82), (ex + 16, 74)], OUT, 3)
        c.line([(ex - 14, 62), (ex, 58), (ex + 14, 62)], HAIR, 3)
    # small open mouth and a little drool
    c.ell(150, 100, 172, 114, OUT)
    c.ell(152, 102, 170, 112, C("#5a1020"))
    c.ell(170, 108, 177, 120, C("#9fd8ff"))
    c.poly([(173, 104), (177, 112), (169, 112)], C("#9fd8ff"))
    c.r(112, 96, 126, 100, C("#d9805a"))
    c.line([(194, 90), (208, 94)], SKIN_D, 2)
    # blanket up to the chin
    c.poly([(40, 144), (60, 120), (110, 112), (160, 124), (214, 112), (262, 120), (282, 144)], OUT)
    c.poly([(44, 144), (64, 124), (110, 116), (160, 128), (214, 116), (258, 124), (278, 144)], RED_D)
    c.poly([(64, 124), (110, 116), (160, 128), (214, 116), (258, 124), (258, 130), (214, 122), (160, 134), (110, 122), (64, 130)], RED)
    for fx in (90, 140, 200, 240):
        c.line([(fx, 128), (fx + 4, 144)], C("#80202a"))
    c.save("gabi_sleep.png")

# ------------------------------------------------------------ sound effects
SR = 22050


def write_wav(name, samples):
    x = np.clip(samples, -1, 1)
    data = (x * 32000).astype(np.int16)
    with wave.open(os.path.join(AUDIO, name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(data.tobytes())


def tone(freq, dur, kind="square", vol=0.5):
    t = np.arange(int(SR * dur)) / SR
    ph = 2 * np.pi * freq * t
    if kind == "square":
        w = np.sign(np.sin(ph))
    elif kind == "tri":
        w = 2 / np.pi * np.arcsin(np.sin(ph))
    else:
        w = np.sin(ph)
    return w * vol


def env(x, a=0.004, r=0.04):
    n = len(x)
    e = np.ones(n)
    na, nr = max(1, int(SR * a)), max(1, int(SR * r))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] = np.minimum(e[-nr:], np.linspace(1, 0, nr))
    return x * e


def sounds():
    rnd = np.random.RandomState(3)
    # phone vibrating on a wooden table: two buzzes
    t = np.arange(int(SR * 0.34)) / SR
    buzz = (np.sign(np.sin(2 * np.pi * 95 * t)) * 0.5 + np.sin(2 * np.pi * 190 * t) * 0.25)
    buzz *= (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 28 * t)))
    buzz = env(buzz, 0.01, 0.05)
    gap = np.zeros(int(SR * 0.14))
    write_wav("phone_buzz.wav", np.concatenate([buzz, gap, buzz, gap, buzz]) * 0.8)
    # message arrives: soft two-note pop
    pop = np.concatenate([env(tone(660, 0.07, "tri", 0.5)), env(tone(990, 0.12, "tri", 0.5), 0.004, 0.1)])
    write_wav("msg_pop.wav", pop)
    # typing tick
    write_wav("type_tick.wav", env(tone(1500, 0.028, "square", 0.25), 0.001, 0.02))
    # whoosh (filtered noise sweep)
    n = int(SR * 0.7)
    noise = rnd.uniform(-1, 1, n)
    k = np.linspace(4, 60, n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):  # one-pole low-pass with a rising cutoff
        acc += (noise[i] - acc) / k[i] * 3
        out[i] = acc
    out *= np.sin(np.linspace(0, np.pi, n)) ** 1.5
    write_wav("whoosh.wav", out / max(1e-6, np.abs(out).max()) * 0.7)
    # door slam / thud
    n = int(SR * 0.35)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * (140 * np.exp(-t * 9) + 40) * t) * np.exp(-t * 11)
    thud += rnd.uniform(-1, 1, n) * np.exp(-t * 40) * 0.5
    write_wav("door_slam.wav", thud * 0.9)
    # gasp: noisy rising inhale
    n = int(SR * 0.45)
    t = np.arange(n) / SR
    gasp = rnd.uniform(-1, 1, n) * np.sin(np.pi * t / 0.45) ** 2
    gasp = np.convolve(gasp, np.ones(6) / 6, mode="same") * 0.7
    write_wav("gasp.wav", gasp)
    # title hit: low boom + shimmer
    n = int(SR * 1.6)
    t = np.arange(n) / SR
    boom = np.sin(2 * np.pi * (70 * np.exp(-t * 1.3) + 38) * t) * np.exp(-t * 2.2)
    shimmer = sum(np.sin(2 * np.pi * f * t) * 0.08 for f in (880, 1320, 1760)) * np.exp(-t * 2.8)
    write_wav("title_hit.wav", (boom * 0.9 + shimmer))


if __name__ == "__main__":
    house()
    door()
    bedroom()
    face()
    face_sleep()
    sounds()
    print("ok")


