"""Draws the town's main street, where survival is played.

    python3 tool/sprites/town.py [--preview DIR]

Writes, into assets/images/backgrounds/, town.png: a row of false-front
storefronts on a boardwalk, which repeats without a seam, so the game tiles
it along the horizon over a screen of any width; and street.png: a patch of
the street's packed dirt with wheel ruts and hoofprints, which repeats like
the desert's sand. Like the backdrop, each art pixel is 2 PNG pixels and the
game draws them at their own size.

Writes, into assets/images/objects/, what stands along the street outside
the arena: a lamp, a hitching rail, a horse, a wagon, a house and a shed.
The horse comes as a sheet of its poses, facing left and, under them, right:
standing tied, stamping, rearing and galloping.
Like the props, each art pixel is 4 PNG pixels, drawn at half size, and
they are lit from the left.

The sun sets behind the street, so the fronts face away from it: they are
in shade, with a warm rim where the sun catches their top and the edge
towards it, and the windows glow with lamps lit inside. The sun sets in the
gap left in the middle, at the edges of the image, where only a hitching
rail stands.

With --preview, writes into DIR instead, to look at: town.png, the street
over the sky, the mesas and its dirt, and decorations.png, the things along
it side by side.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from backdrop import (  # noqa: E402
    BACKGROUNDS, CLEAR, GROUND_HEIGHT, GROUND_WIDTH, OBJECTS, blank, dithered, grain,
    ground_patches, ground_putter, rgb, save, tiled_noise)
from compose import sheet  # noqa: E402
from pixels import read_png, write_png  # noqa: E402

# --- The storefronts -------------------------------------------------------

WIDTH = 640
HEIGHT = 64

# The rows of the boardwalk along the bottom, in front of the buildings.
WALK_TOP = HEIGHT - 4

# The middle of the gap the sun sets in: u = 0, at both edges.
SUN = 0

TRIM = rgb('47292A')
DOOR = rgb('3A2321')
SIGN_BOARD = rgb('4C3029')
SIGN_INK = rgb('F1D6A2')
GOLD_INK = rgb('EBC46C')

RIM = rgb('F2AA6C')
DIM_RIM = rgb('C98760')

LAMP = rgb('FFD27A')
LAMP_EDGE = rgb('F2B25A')
DARK_PANE = rgb('3A2A33')
PANE_SHEEN = rgb('6A5262')

WALK_TOP_LIT = rgb('A87454')
WALK_TOP_SHADE = rgb('8B5C42')
WALK_FRONT = rgb('5C3A2D')
WALK_GAP = rgb('472B22')

FAR = rgb('C08473')  # the water tower and the church, further off
FAR_RIM = rgb('E8B48A')

# Letters for the signs, 5 art pixels tall.
FONT = {
    'A': [".#.", "#.#", "###", "#.#", "#.#"],
    'B': ["##.", "#.#", "##.", "#.#", "##."],
    'E': ["###", "#..", "##.", "#..", "###"],
    'F': ["###", "#..", "##.", "#..", "#.."],
    'G': [".##", "#..", "#.#", "#.#", ".##"],
    'H': ["#.#", "#.#", "###", "#.#", "#.#"],
    'I': ["###", ".#.", ".#.", ".#.", "###"],
    'K': ["#.#", "#.#", "##.", "#.#", "#.#"],
    'L': ["#..", "#..", "#..", "#..", "###"],
    'N': ["#..#", "##.#", "#.##", "#..#", "#..#"],
    'O': [".#.", "#.#", "#.#", "#.#", ".#."],
    'R': ["##.", "#.#", "##.", "#.#", "#.#"],
    'S': [".##", "#..", ".#.", "..#", "##."],
    'T': ["###", ".#.", ".#.", ".#.", ".#."],
    'U': ["#.#", "#.#", "#.#", "#.#", "###"],
}


def shade(colour, factor):
    return tuple(max(0, min(255, round(c * factor))) for c in colour[:3]) + (255,)


class Street:
    def __init__(self):
        self.art = blank(WIDTH, HEIGHT)

    def dot(self, u, y, colour):
        if 0 <= y < HEIGHT:
            self.art[y][u % WIDTH] = colour

    def fill(self, u, y, width, height, colour):
        for row in range(y, y + height):
            for column in range(u, u + width):
                self.dot(column, row, colour)

    # --- Parts -------------------------------------------------------------

    def clapboard(self, u, top, width, bottom, base):
        """A wall of boards laid across, with a dark line under every third
        row and a lighter board now and then."""
        line, light = shade(base, .8), shade(base, 1.07)
        for y in range(top, bottom):
            board = (bottom - y) % 3
            for x in range(u, u + width):
                colour = line if board == 0 else light if board == 2 and (x * 7 + y) % 11 == 0 else base
                self.dot(x, y, colour)

    def window(self, u, y, width, height, lit, shutters=None):
        """A window in a dark frame, lit by a lamp inside or dark with the
        evening sky on its top panes."""
        self.fill(u - 1, y - 1, width + 2, height + 2, TRIM)
        for row in range(height):
            for column in range(width):
                if lit:
                    edge = row == 0 or column == 0 or column == width - 1
                    colour = LAMP_EDGE if edge or dithered(column, row, .2) else LAMP
                else:
                    colour = PANE_SHEEN if row < height // 3 and (row + column) % 3 else DARK_PANE
                self.dot(u + column, y + row, colour)
        # Mullions.
        middle = u + width // 2
        for row in range(height):
            self.dot(middle, y + row, TRIM)
        self.fill(u, y + height // 2, width, 1, TRIM)
        if shutters:
            self.fill(u - 3, y - 1, 2, height + 2, shutters)
            self.fill(u + width + 1, y - 1, 2, height + 2, shutters)

    def bars(self, u, y, width, height):
        for column in range(u + 1, u + width, 2):
            for row in range(y, y + height):
                self.dot(column, row, TRIM)

    def door(self, u, width, height, batwing=None):
        """A door standing on the boardwalk; a saloon's has swinging half
        doors in front of the lit room."""
        top = WALK_TOP - height
        self.fill(u - 1, top - 1, width + 2, height + 1, TRIM)
        if batwing:
            self.fill(u, top, width, height, LAMP)
            for row in range(height):
                if dithered(row, row, .3):
                    self.dot(u, top + row, LAMP_EDGE)
            leaf = height // 2
            for row in range(top + 4, top + 4 + leaf):
                for column in range(u, u + width):
                    if column != u + width // 2:
                        self.dot(column, row, batwing if (row - top) % 3 else shade(batwing, .8))
        else:
            self.fill(u, top, width, height, DOOR)
            self.fill(u + 1, top + 2, width - 2, height // 2 - 2, shade(DOOR, 1.25))
            self.dot(u + width - 2, top + height // 2 + 1, LAMP_EDGE)

    def sign(self, u, y, text, ink=SIGN_INK, board=SIGN_BOARD):
        """A board with [text] on it; [u] is its middle."""
        glyphs = [FONT[letter] for letter in text]
        width = sum(len(g[0]) for g in glyphs) + len(glyphs) - 1
        left = u - width // 2
        self.fill(left - 3, y - 2, width + 6, 9, TRIM)
        self.fill(left - 2, y - 1, width + 4, 7, board)
        x = left
        for glyph in glyphs:
            for row, line in enumerate(glyph):
                for column, mark in enumerate(line):
                    if mark == '#':
                        self.dot(x + column, y + row, ink)
            x += len(glyph[0]) + 1

    def porch_roof(self, u, width, y, colour, posts=3):
        """The roof over the boardwalk in front of a building, on posts."""
        self.fill(u - 1, y, width + 2, 2, colour)
        self.fill(u - 1, y + 2, width + 2, 1, shade(colour, .75))
        for i in range(posts):
            x = u + round(i * (width - 1) / (posts - 1))
            self.fill(x, y + 3, 1, WALK_TOP - y - 3, TRIM)

    def balcony(self, u, width, y):
        """A railing along the porch roof, for the floor above."""
        self.fill(u - 1, y - 4, width + 2, 1, TRIM)
        for x in range(u - 1, u + width + 1, 2):
            self.fill(x, y - 3, 1, 3, TRIM)

    def lantern(self, u, y):
        self.dot(u, y, TRIM)
        self.fill(u - 1, y + 1, 3, 3, LAMP)
        self.dot(u, y + 2, rgb('FFF3C8'))
        self.fill(u - 1, y + 4, 3, 1, TRIM)

    def rim(self, u, width, top, profile=None):
        """Catches the sun on the top edge of a front and on the edge
        towards the sun: brighter the nearer the building stands to it."""
        middle = (u + width / 2) % WIDTH
        distance = min(abs(middle - SUN), WIDTH - abs(middle - SUN))
        colour = RIM if distance < 160 else DIM_RIM
        sunward_left = middle < WIDTH / 2
        tops = profile or [top] * width
        for i, y in enumerate(tops):
            self.dot(u + i, y, colour)
        edge = u if sunward_left else u + width - 1
        edge_top = tops[0] if sunward_left else tops[-1]
        for y in range(edge_top, WALK_TOP):
            if y - edge_top < 14 or dithered(edge, y, .5):
                self.dot(edge, y, colour)

    # --- Buildings ---------------------------------------------------------

    def front(self, u, width, top, base, wall_top=None):
        """A false front: the boards from [top] down to the boardwalk, with
        a cap along the top. Below [wall_top], if given, the real building
        is wider by a pixel each side, so the front shows."""
        self.clapboard(u, top, width, WALK_TOP, base)
        self.fill(u - 1, top, width + 2, 1, shade(base, .7))
        self.rim(u - 1, width + 2, top)

    def saloon(self, u):
        width, base = 66, rgb('8C4A3A')
        self.front(u, width, 8, base)
        self.sign(u + width // 2, 12, 'SALOON')
        # Upstairs: three windows, two lit, onto the balcony.
        for i, lit in enumerate([True, False, True]):
            self.window(u + 8 + i * 20, 24, 8, 9, lit)
        self.porch_roof(u, width, 38, shade(base, .7), posts=4)
        self.balcony(u, width, 38)
        self.door(u + width // 2 - 5, 10, 16, batwing=rgb('9A6440'))
        self.window(u + 6, 45, 12, 8, True)
        self.window(u + width - 18, 45, 12, 8, True)
        self.lantern(u + width // 2 - 9, 42)
        self.lantern(u + width // 2 + 8, 42)

    def hotel(self, u):
        width, base = 54, rgb('6E5562')
        self.front(u, width, 12, base)
        self.sign(u + width // 2, 16, 'HOTEL')
        for i, lit in enumerate([False, True, False]):
            self.window(u + 7 + i * 16, 26, 7, 9, lit, shutters=shade(base, .7))
        self.porch_roof(u, width, 39, shade(base, .75), posts=3)
        self.balcony(u, width, 39)
        self.door(u + width // 2 - 4, 8, 15)
        self.window(u + 7, 46, 9, 8, True)
        self.window(u + width - 16, 46, 9, 8, False)

    def bank(self, u):
        width, base = 46, rgb('8F6B5B')
        self.fill(u, 26, width, WALK_TOP - 26, base)
        # Stone blocks.
        for y in range(27, WALK_TOP, 4):
            self.fill(u, y, width, 1, shade(base, .85))
            for x in range(u + (0 if (y // 4) % 2 else 3), u + width, 6):
                self.fill(x, y + 1, 1, 3, shade(base, .85))
        # A cornice and a pediment.
        profile = [max(20, 26 - min(i, width - 1 - i) // 3) for i in range(width + 2)]
        for i, top in enumerate(profile):
            self.fill(u - 1 + i, top, 1, 27 - top, shade(base, .75))
        self.fill(u - 1, 26, width + 2, 2, shade(base, 1.12))
        self.rim(u - 1, width + 2, 0, profile)
        self.sign(u + width // 2, 31, 'BANK', ink=GOLD_INK)
        self.door(u + width // 2 - 4, 8, 17)
        for x in (u + 5, u + width - 13):
            self.window(x, 42, 8, 10, True)
            self.bars(x, 42, 8, 10)

    def sheriff(self, u):
        width, base = 42, rgb('7A5442')
        self.front(u, width, 22, base)
        self.sign(u + width // 2, 26, 'SHERIFF')
        self.porch_roof(u, width, 37, shade(base, .7), posts=3)
        self.door(u + 6, 8, 16)
        self.window(u + 23, 44, 12, 8, False)
        self.bars(u + 23, 44, 12, 8)
        # A star over the door.
        for dx, dy in [(0, -1), (-1, 0), (0, 0), (1, 0), (-1, 1), (1, 1)]:
            self.dot(u + 10 + dx, 40 + dy, GOLD_INK)

    def store(self, u):
        width, base = 58, rgb('6C5546')
        self.front(u, width, 18, base)
        self.sign(u + width // 2, 22, 'STORE')
        # A striped awning instead of a plain porch roof.
        for x in range(u - 1, u + width + 1):
            stripe = rgb('8A4A3E') if (x - u) // 4 % 2 else rgb('B79478')
            self.fill(x, 33, 1, 4, stripe if (x - u) % 4 else shade(stripe, .85))
        self.fill(u - 1, 37, width + 2, 1, TRIM)
        for x in (u, u + width // 2, u + width - 1):
            self.fill(x, 38, 1, WALK_TOP - 38, TRIM)
        self.door(u + width // 2 - 4, 9, 16)
        self.window(u + 5, 42, 14, 11, True)
        self.window(u + width - 19, 42, 14, 11, True)
        # Goods out front: a barrel and a crate.
        self.fill(u + 2, WALK_TOP - 6, 5, 6, rgb('6B4128'))
        self.fill(u + 2, WALK_TOP - 4, 5, 1, TRIM)
        self.fill(u + width - 8, WALK_TOP - 5, 6, 5, rgb('7E5233'))
        self.fill(u + width - 8, WALK_TOP - 5, 6, 1, TRIM)

    def guns(self, u):
        width, base = 36, rgb('5F4A4E')
        self.front(u, width, 24, base)
        self.sign(u + width // 2, 28, 'GUNS')
        self.porch_roof(u, width, 37, shade(base, .75), posts=2)
        self.door(u + 4, 8, 16)
        self.window(u + 18, 43, 12, 9, True)

    def stable(self, u):
        width, base = 60, rgb('84503A')
        # A gable roof, its edges catching the sun.
        middle = width // 2
        profile = [14 + abs(i - middle) * 2 // 3 for i in range(width)]
        for i, top in enumerate(profile):
            self.clapboard(u + i, top, 1, WALK_TOP, base)
        self.rim(u, width, 0, profile)
        self.sign(u + middle, 26, 'STABLE')
        # The hay loft and the big doors.
        self.fill(u + middle - 5, 16, 10, 7, DOOR)
        self.fill(u + middle - 4, 19, 8, 4, rgb('C9A04E'))
        self.fill(u + middle - 11, 35, 22, WALK_TOP - 35, TRIM)
        for x in range(u + middle - 10, u + middle + 10):
            self.fill(x, 36, 1, WALK_TOP - 36, shade(base, .9 if (x - u) % 3 else .7))
        for i in range(20):
            self.dot(u + middle - 10 + i, 36 + i, TRIM)
            self.dot(u + middle + 9 - i, 36 + i, TRIM)

    def house(self, u, width, base, lit):
        middle = width // 2
        profile = [30 + abs(i - middle) * 2 // 3 for i in range(width)]
        for i, top in enumerate(profile):
            self.clapboard(u + i, top, 1, WALK_TOP, base)
        self.rim(u, width, 0, profile)
        self.door(u + 4, 7, 14)
        self.window(u + width - 12, 44, 7, 7, lit)

    def church(self, u):
        """Further back than the street, so paler and with a steeple."""
        width = 40
        middle = width // 2
        for i in range(width):
            top = 20 + abs(i - middle) * 2 // 3
            self.fill(u + i, top, 1, WALK_TOP - top, FAR)
        self.fill(u + middle - 4, 6, 8, 16, FAR)
        for y in range(0, 6):
            self.fill(u + middle - 4 + (6 - y) * 2 // 3, y, 8 - (6 - y) * 4 // 3, 1, FAR)
        self.fill(u + middle, 0, 1, 3, FAR_RIM)
        self.fill(u + middle - 1, 1, 3, 1, FAR_RIM)
        self.window(u + middle - 2, 10, 4, 6, True)
        self.fill(u + middle - 4, 6, 1, 16, FAR_RIM)

    def water_tower(self, u):
        """Off behind the buildings, on four stilts."""
        self.fill(u, 10, 18, 12, FAR)
        self.fill(u + 1, 8, 16, 2, FAR)
        self.fill(u + 4, 6, 10, 2, FAR)
        self.fill(u, 10, 1, 12, FAR_RIM)
        for x in (u + 1, u + 6, u + 11, u + 16):
            self.fill(x, 22, 1, WALK_TOP - 22, FAR)
        for y in range(24, WALK_TOP, 8):
            self.fill(u + 1, y, 16, 1, FAR)

    # --- The street --------------------------------------------------------

    def boardwalk(self, start, end):
        for u in range(start, end):
            self.dot(u, WALK_TOP, WALK_TOP_LIT if u % 7 else WALK_TOP_SHADE)
            self.dot(u, WALK_TOP + 1, WALK_TOP_SHADE)
            for y in (WALK_TOP + 2, WALK_TOP + 3):
                self.dot(u, y, WALK_GAP if u % 12 == 0 else WALK_FRONT)

    def hitching_rail(self, start, end):
        rail = rgb('3E2427')
        for u in range(start, end):
            self.dot(u, HEIGHT - 7, rail)
            self.dot(u, HEIGHT - 8, RIM)
        for u in range(start, end, 12):
            self.fill(u, HEIGHT - 7, 1, 7, rail)


def town():
    street = Street()
    # Behind the street first.
    street.water_tower(194)
    street.church(370)

    street.boardwalk(37, 603)
    street.bank(38)
    street.sheriff(87)
    street.store(132)
    street.guns(214)
    street.stable(256)
    street.house(322, 34, rgb('74574A'), True)
    street.house(414, 26, rgb('6A4E48'), False)
    street.hotel(444)
    street.saloon(501)
    street.house(570, 30, rgb('7C5A4C'), True)

    street.hitching_rail(-30, 31)
    return street.art


# --- The street's dirt -----------------------------------------------------

DIRT = rgb('D9A35F')
DIRT_DARK = rgb('D09A58')
DIRT_PALE = rgb('DFAD6A')
RUT = rgb('B98447')
RUT_LIP = rgb('E7B977')
HOOF = rgb('B27E47')
STRAW = rgb('EBCB7E')
STRAW_SHADE = rgb('C9A052')
GRIT = rgb('CB9654')
GRIT_LIT = rgb('E8B873')

# The two wheel tracks of each wagon that went by, as the rows they run
# along: wagons keep to the middle of the street, which is all of the arena.
RUTS = [(44, 62), (98, 117)]


def street_ground():
    """Packed dirt that repeats every GROUND_WIDTH by GROUND_HEIGHT, as the
    desert's sand does: worn smooth, with wheel ruts running along the street
    and hoofprints between them, and bits of straw."""
    rng = random.Random(23)
    art = blank(GROUND_WIDTH, GROUND_HEIGHT, DIRT)
    put = ground_putter(art)
    ground_patches(art, rng, DIRT_DARK, DIRT_PALE, coarseness=.8, cuts=(.65, .32))

    # Ruts: a groove dark on its far side and lit on its near one, wavering a
    # little, worn away here and there.
    worn = tiled_noise(rng, 16)
    for pair, rows in enumerate(RUTS):
        phase = rng.uniform(0, math.tau)
        for track, row in enumerate(rows):
            for x in range(GROUND_WIDTH):
                if worn(x, row) < .3:
                    continue
                wave = math.sin(x / GROUND_WIDTH * math.tau * (pair + 1) + phase + track * .4)
                y = row + round(wave * 1.4)
                put(x, y, RUT)
                if worn(x, row) > .4:
                    put(x, y + 1, RUT_LIP)

        # Hoofprints down the middle of the pair, where the horses walked.
        middle = (rows[0] + rows[1]) // 2
        x = rng.randrange(8)
        while x < GROUND_WIDTH - 2:
            y = middle + rng.choice((-3, -1, 1, 3))
            put(x, y, HOOF)
            put(x + 1, y, HOOF)
            put(x, y + 1, RUT_LIP)
            x += rng.randint(6, 13)

    for _ in range(26):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        slope = rng.choice((-1, 1))
        for i in range(rng.randint(2, 4)):
            put(x + i, y + (i * slope) // 2, STRAW if i % 2 == 0 else STRAW_SHADE)

    for _ in range(28):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        put(x, y, GRIT_LIT)
        put(x + 1, y + 1, GRIT)

    grain(rng, put, 110, (GRIT, DIRT_PALE))
    return art


# --- What stands along the street outside the arena ------------------------

PROP_SCALE = 4
WOOD_LIT = rgb('C98A3E')
WOOD = rgb('B06E22')
WOOD_SHADE = rgb('7B470C')
WOOD_DARK = rgb('4E2C08')
IRON = rgb('3E3634')
IRON_LIT = rgb('6A5E56')
CANVAS = rgb('EEE4CF')
CANVAS_SHADE = rgb('C2B396')
SHINGLE = rgb('5E3A22')
SHINGLE_LIT = rgb('7A4E2E')
GROUND_SHADOW = (0, 0, 0, 58)

HORSE = {
    'M': rgb('3E2414'),  # mane, tail
    'L': rgb('A8653A'),  # coat in the light
    'B': rgb('8A4E2A'),
    'b': rgb('6A3A1E'),  # coat in shade, legs
    'E': rgb('1A0E06'),  # eye
    'S': rgb('4A2A12'),  # saddle
    'R': rgb('9E3B2E'),  # saddle blanket
    'h': rgb('2A1A10'),  # hooves
    '_': GROUND_SHADOW,
}

# A saddled horse standing tied, facing left.
HORSE_ART = [
    "...M..................",
    "..LLM.................",
    ".LELBM................",
    "LLLLBBM...............",
    "LLb.LBBM..............",
    ".b...LBBM.............",
    ".....LBBBMSSSS........",
    "......LBBRRSSRBBBBBBM.",
    "......LBBBBBBBBBBBBBbM",
    "......LBBBBBBBBBBBBbbM",
    ".......bBBBBBBBBBBbb.M",
    ".......bb.b.....bb.b.M",
    ".......b..b.....b..b..",
    ".......b..b.....b..b..",
    ".......h..h.....h..h..",
    "._____________________",
]

# The horse's frames, all on one canvas, its hooves on the ground row at
# the bottom, in the order of the game's poses (lib/object/horse.dart):
# standing tied, stamping, rearing and four of a gallop.
HORSE_SIZE = (24, 22)

# The head, the neck and the body at a gallop, the tail streaming back.
_GALLOP_TOP = [
    "...M....................",
    "..LLM...................",
    ".LELBM..................",
    "LLLLBBM.................",
    "LLb.LBBM................",
    ".b...LBBM...............",
    ".....LBBBMSSSS..........",
    "......LBBRRSSRBBBBBBMMM.",
    "......LBBBBBBBBBBBBBbM.M",
    "......LBBBBBBBBBBBBbb...",
    ".......bBBBBBBBBBBbb....",
]

_GALLOP_SHADOW = "...________________....."

_GALLOP_LEGS = [
    # Gathered under the belly, off the ground.
    [
        "........bb....bbb.......",
        ".........bb..bb.........",
        "..........hhh...........",
        "........................",
    ],
    # The hind legs come down, the front ones folded up.
    [
        "......bbb.......b.b.....",
        "......b.........b..b....",
        "................b...b...",
        "................h...h...",
    ],
    # The front legs reach down, the hind ones push off behind.
    [
        ".....bb.b.........bb....",
        "....b....b..........b...",
        "....b.....b..........b..",
        "....h......h..........h.",
    ],
    # Stretched out, front and back.
    [
        "....bbb..........bbb....",
        "..bb...............bb...",
        ".b...................bb.",
        "h......................h",
    ],
]

HORSE_REARING = [
    ".....M..................",
    "....LLM.................",
    "...LELBM................",
    "..LLLLBBM...............",
    "..LLb.LBBM..............",
    "...b...LBBM.............",
    ".......LBBBM............",
    "......bLBBBBM...........",
    ".....b.LBBBBBSS.........",
    "....bb.bLBBBRRSSS.......",
    "...b...b.LBBBBRRSB......",
    "...h...h..bBBBBBBBB.....",
    "...........bBBBBBBBB....",
    "............bBBBBBBBbM..",
    ".............bBBBBbbbM..",
    ".............bbBBbbb.M..",
    ".............bb..bb..M..",
    ".............b....b..M..",
    "............b.....b.....",
    "............b....b......",
    "............h....h......",
    "..........__________....",
]


def horse_frames():
    """The horse's poses on canvases of one size, bottoms lined up."""
    width, height = HORSE_SIZE
    standing = [line.ljust(width, '.') for line in HORSE_ART]
    stamping = standing[:11] + [
        ".......bb.bb....bb.b.M..",
        ".......b...b....b..b....",
        ".......b........b..b....",
        ".......h........h..h....",
    ] + standing[15:]
    gallop = [_GALLOP_TOP + legs + [_GALLOP_SHADOW] for legs in _GALLOP_LEGS]
    frames = [standing, stamping, HORSE_REARING] + gallop
    for frame in frames:
        assert all(len(line) == width for line in frame), frame
        assert len(frame) <= height, frame
    return [['.' * width] * (height - len(frame)) + frame for frame in frames]


def horse_sheet():
    """The horse's frames side by side, facing left, and under them the same
    frames facing right, so its shadow turns with it."""
    frames = [from_text(frame, HORSE) for frame in horse_frames()]
    return sheet(frames) + sheet([[row[::-1] for row in frame] for frame in frames])


class Prop:
    """A small canvas for one prop."""

    def __init__(self, width, height):
        self.width, self.height = width, height
        self.art = blank(width, height)

    def dot(self, x, y, colour):
        if 0 <= x < self.width and 0 <= y < self.height:
            self.art[y][x] = colour

    def fill(self, x, y, width, height, colour):
        for row in range(y, y + height):
            for column in range(x, x + width):
                self.dot(column, row, colour)

    def shadow(self, x, width):
        self.fill(x, self.height - 1, width, 1, GROUND_SHADOW)

    def wheel(self, cx, cy, radius):
        """A spoked wheel seen from the side."""
        for y in range(self.height):
            for x in range(self.width):
                d = math.hypot(x - cx, y - cy)
                if radius - 1 <= d <= radius + .3:
                    self.dot(x, y, WOOD_DARK)
        for angle in range(0, 180, 45):
            a = math.radians(angle)
            for step in range(-int(radius), int(radius) + 1):
                self.dot(round(cx + math.cos(a) * step), round(cy + math.sin(a) * step), WOOD_SHADE)
        self.dot(round(cx), round(cy), WOOD_DARK)


def from_text(art, palette):
    return [[CLEAR if mark == '.' else palette[mark] for mark in line] for line in art]


def lamp():
    """A street lamp: an iron post with a lit lantern on top."""
    prop = Prop(5, 22)
    prop.fill(1, 0, 3, 1, IRON)
    prop.fill(0, 1, 5, 5, IRON)
    prop.fill(1, 1, 3, 4, LAMP)
    prop.dot(2, 2, rgb('FFF3C8'))
    prop.dot(2, 3, rgb('FFF3C8'))
    prop.fill(1, 6, 1, 14, IRON_LIT)
    prop.fill(2, 6, 1, 14, IRON)
    prop.fill(0, 19, 5, 2, IRON)
    prop.fill(0, 19, 1, 2, IRON_LIT)
    prop.shadow(0, 5)
    return prop.art


def lamp_out():
    """The street lamp shot out: its glass broken and dark."""
    art = lamp()
    prop = Prop(5, 22)
    prop.art = art
    prop.fill(1, 1, 3, 4, DARK_PANE)
    prop.dot(1, 1, PANE_SHEEN)
    prop.dot(3, 3, PANE_SHEEN)
    prop.dot(2, 4, IRON)
    return prop.art


def lantern():
    """A lantern hung from a wooden post's arm, lit."""
    prop = Prop(7, 21)
    prop.fill(1, 1, 1, 19, WOOD_LIT)
    prop.fill(2, 1, 1, 19, WOOD_SHADE)
    prop.fill(1, 1, 6, 1, WOOD)
    prop.fill(1, 2, 6, 1, WOOD_DARK)
    prop.dot(5, 3, IRON)
    prop.fill(4, 4, 3, 1, IRON)
    prop.fill(4, 5, 3, 3, LAMP)
    prop.dot(5, 6, rgb('FFF3C8'))
    prop.fill(4, 8, 3, 1, IRON)
    prop.fill(0, 19, 4, 1, WOOD_DARK)
    prop.shadow(0, 5)
    return prop.art


def lantern_out():
    """The lantern shot out: its glass broken and dark."""
    prop = Prop(7, 21)
    prop.art = lantern()
    prop.fill(4, 5, 3, 3, DARK_PANE)
    prop.dot(4, 5, PANE_SHEEN)
    prop.dot(6, 7, IRON)
    return prop.art


def rail():
    """A hitching rail: two posts and a pole across them."""
    prop = Prop(20, 8)
    prop.fill(0, 1, 20, 1, WOOD_LIT)
    prop.fill(0, 2, 20, 1, WOOD_SHADE)
    for x in (1, 17):
        prop.fill(x, 0, 1, 7, WOOD)
        prop.fill(x + 1, 0, 1, 7, WOOD_SHADE)
        prop.dot(x, 0, WOOD_LIT)
    prop.shadow(0, 20)
    return prop.art


def wagon():
    """A covered wagon, its tongue to the left, waiting for its horses."""
    prop = Prop(32, 22)
    # The canvas over its hoops, lit from the left.
    for y in range(1, 10):
        inset = 2 if y == 1 else 1 if y == 2 else 0
        for x in range(5 + inset, 28 - inset):
            colour = CANVAS_SHADE if x > 22 or y == 9 or x in (11, 17, 23) else CANVAS
            prop.dot(x, y, colour)
    prop.fill(7, 0, 19, 1, CANVAS_SHADE)
    # The box.
    prop.fill(4, 10, 25, 1, WOOD_LIT)
    prop.fill(4, 11, 25, 3, WOOD)
    prop.fill(26, 11, 3, 3, WOOD_SHADE)
    prop.fill(4, 14, 25, 1, WOOD_DARK)
    for x in (4, 28):
        prop.fill(x, 10, 1, 5, WOOD_DARK)
    # The tongue and the wheels.
    prop.fill(0, 15, 6, 1, WOOD_SHADE)
    prop.fill(0, 14, 1, 1, WOOD_SHADE)
    prop.wheel(9.5, 16.5, 4)
    prop.wheel(23.5, 15.5, 5)
    prop.shadow(4, 26)
    return prop.art


def house(width, height, roof_top, window_lit):
    """A little house with a gable roof, as at the corners of the street."""
    prop = Prop(width, height)
    wall_top = roof_top + (width // 2) * 2 // 3
    bottom = height - 1
    for y in range(wall_top, bottom):
        for x in range(2, width - 2):
            board = (bottom - y) % 3
            colour = WOOD_SHADE if board == 0 else WOOD
            if x == 2:
                colour = WOOD_LIT
            elif x >= width - 4:
                colour = WOOD_SHADE if board else WOOD_DARK
            prop.dot(x, y, colour)
    # The roof: shingles in rows, the left slope catching the light.
    middle = width / 2 - .5
    for x in range(width):
        top = roof_top + round(abs(x - middle) * 2 / 3)
        for y in range(top, wall_top + 1):
            lit = x < middle
            colour = (SHINGLE_LIT if lit else SHINGLE) if (y - top) % 3 else WOOD_DARK
            prop.dot(x, y, colour)
        prop.dot(x, top, WOOD_LIT if x < middle else WOOD)
    prop.fill(1, wall_top + 1, width - 2, 1, WOOD_DARK)
    # The attic window, the door and a window.
    prop.fill(round(middle) - 1, wall_top - 5, 3, 3, LAMP if window_lit else DARK_PANE)
    door_x = 6
    prop.fill(door_x - 1, bottom - 13, 8, 13, WOOD_DARK)
    prop.fill(door_x, bottom - 12, 6, 12, WOOD_SHADE)
    prop.dot(door_x + 4, bottom - 6, LAMP_EDGE)
    window_x = width - 15
    prop.fill(window_x - 1, bottom - 16, 10, 9, WOOD_DARK)
    for y in range(bottom - 15, bottom - 8):
        for x in range(window_x, window_x + 8):
            prop.dot(x, y, (LAMP_EDGE if dithered(x, y, .25) else LAMP) if window_lit else
                     (PANE_SHEEN if y < bottom - 12 and (x + y) % 3 else DARK_PANE))
    prop.fill(window_x + 3, bottom - 15, 1, 7, WOOD_DARK)
    prop.fill(window_x, bottom - 12, 8, 1, WOOD_DARK)
    prop.fill(door_x - 2, bottom, 10, 1, WOOD_LIT)
    prop.shadow(2, width - 4)
    return prop.art


def decorations():
    return {
        'lamp': lamp(),
        'lamp-out': lamp_out(),
        'lantern': lantern(),
        'lantern-out': lantern_out(),
        'rail': rail(),
        'wagon': wagon(),
        'horse': horse_sheet(),
        'house': house(44, 38, 1, True),
        'shed': house(32, 30, 5, False),
    }


def save_prop(name, art):
    write_png(os.path.join(OBJECTS, name + '.png'),
              [[p for p in row for _ in range(PROP_SCALE)] for row in art for _ in range(PROP_SCALE)])


# --- Previews --------------------------------------------------------------


def preview(art, folder, ground_art=None):
    """The street over the sky, the mesas, the sun and the sand, at four
    times the art's size, centred where the sun sets."""
    def load(name, kind='backgrounds'):
        width, height, pixels = read_png(os.path.join(os.path.dirname(BACKGROUNDS), kind, name + '.png'))
        return [row[::2] for row in pixels[::2]]

    sky, horizon, sun = load('sky'), load('horizon'), load('sun', 'objects')
    ground = ground_art or load('ground')
    view_width, above, below = 480, 100, 160
    out = []
    for y in range(-above, below):
        row = []
        for x in range(-view_width // 2, view_width // 2):
            if y >= 0:
                pixel = ground[y % len(ground)][x % len(ground[0])]
            else:
                pixel = sky[max(0, len(sky) + y)][x % len(sky[0])]
                for layer, top in ((sun, None), (horizon, len(horizon)), (art, HEIGHT)):
                    if layer is sun:
                        sy, sx = y + 22 + len(sun) // 2, x + len(sun[0]) // 2
                        under = sun[sy][sx] if 0 <= sy < len(sun) and 0 <= sx < len(sun[0]) else CLEAR
                    else:
                        ly = top + y
                        under = layer[ly][x % len(layer[0])] if 0 <= ly < top else CLEAR
                    a = under[3] / 255
                    pixel = tuple(round(u * a + p * (1 - a)) for u, p in zip(under[:3], pixel[:3])) + (255,)
            row.append(pixel)
        out.append(row)
    os.makedirs(folder, exist_ok=True)
    write_png(os.path.join(folder, 'town.png'),
              [[p for p in row for _ in range(4)] for row in out for _ in range(4)])


def preview_props(props, folder):
    """The props side by side on the street's dirt, four times as big."""
    gap = 6
    width = sum(len(art[0]) + gap for art in props.values()) + gap
    height = max(len(art) for art in props.values()) + gap * 2
    dirt = street_ground()
    out = [[dirt[y % len(dirt)][x % len(dirt[0])] for x in range(width)] for y in range(height)]
    x0 = gap
    for art in props.values():
        top = height - gap - len(art)
        for y, row in enumerate(art):
            for x, pixel in enumerate(row):
                a = pixel[3] / 255
                under = out[top + y][x0 + x]
                out[top + y][x0 + x] = tuple(
                    round(p * a + u * (1 - a)) for p, u in zip(pixel[:3], under[:3])) + (255,)
        x0 += len(art[0]) + gap
    os.makedirs(folder, exist_ok=True)
    write_png(os.path.join(folder, 'decorations.png'),
              [[p for p in row for _ in range(4)] for row in out for _ in range(4)])


def main():
    art, dirt, props = town(), street_ground(), decorations()
    if '--preview' in sys.argv:
        folder = sys.argv[sys.argv.index('--preview') + 1]
        preview(art, folder, dirt)
        preview_props(props, folder)
        return
    save(BACKGROUNDS, 'town', art)
    save(BACKGROUNDS, 'street', dirt)
    for name, prop in props.items():
        save_prop(name, prop)


if __name__ == '__main__':
    main()
