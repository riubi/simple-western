"""Draws the saloon a duel can be fought in: inside, under its lamps.

    python3 tool/sprites/saloon.py [--preview DIR]

Writes, into assets/images/backgrounds/, saloon-ground.png: the plank floor,
which repeats without a seam, as the desert's sand does; and saloon.png: the
back wall standing on the far side of the arena, in place of the sky: the
bar and the mirror behind it, the stairs up to the balcony and the rooms
upstairs. The game repeats it along the horizon, and its top row up to the
top of the screen, so the chandeliers' chains go on up into the dark. Like
the backdrop, each art pixel is 2 PNG pixels.

Writes, into assets/images/objects/, the saloon's props: a table knocked on
its side that bullets break, a table standing with bottles on it, an iron
stove and an upright piano, the bottles and a glass that bullets shatter,
and outside the side walls a tall mirror and a cabinet of bottles. Like the
other props, each art pixel is 4 PNG pixels, drawn at half size, and they
are lit from the left.

With --preview, writes into DIR instead, to look at: the back wall over the
floor with the props stood on it, three times as big.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from backdrop import (  # noqa: E402
    BACKGROUNDS, CLEAR, GROUND_HEIGHT, GROUND_WIDTH, OBJECTS, blank, dithered, rgb, save,
    tiled_noise)
from pixels import write_png  # noqa: E402

# --- Colours ---------------------------------------------------------------

# Wood, as the other props': lit, mid, shaded and dark.
WOOD_LIT = rgb('C98A3E')
WOOD = rgb('B06E22')
WOOD_SHADE = rgb('7B470C')
WOOD_DARK = rgb('4E2C08')
HOLE = rgb('2A1706')
SPLINTER = rgb('E0B070')

IRON = rgb('3E3634')
IRON_LIT = rgb('6A5E56')
IRON_DARK = rgb('2A2422')
EMBER = rgb('E86A2A')
EMBER_LIT = rgb('FFB35A')

LAMP = rgb('FFD27A')
LAMP_EDGE = rgb('F2B25A')
FLAME = rgb('FFF3C8')

BRASS = rgb('D9A441')
BRASS_DARK = rgb('9A6E24')
GOLD = rgb('C9963E')
GOLD_LIT = rgb('EBC46C')
GOLD_DARK = rgb('8E6326')

GLASS = rgb('A9BFC4')
GLASS_LIT = rgb('D6E6E8')
GLASS_DARK = rgb('7E969C')
BACKING = rgb('3A2418')

AMBER = rgb('A8641E')
AMBER_LIT = rgb('D9923A')
GREEN = rgb('3F6E3A')
GREEN_LIT = rgb('6FA25E')
CLEAR_GLASS = rgb('C8DCDE')
CORK = rgb('D2B48C')
LABEL = rgb('E8DCC0')

# A table's varnished top.
TOP_SHEEN = rgb('F0C783')
TOP_LIT = rgb('DCA458')
TOP = rgb('C98A3E')
TOP_SHADE = rgb('A86E2C')
TOP_SEAM = rgb('8A5418')

GROUND_SHADOW = (0, 0, 0, 58)

# --- The floor -------------------------------------------------------------

FLOOR = rgb('C59C6A')
FLOOR_PATCH = rgb('BC9262')
FLOOR_PALE = rgb('CDA675')
SEAM = rgb('98704A')
GRAIN = rgb('B4895A')
KNOT = rgb('8A6038')
NAIL = rgb('6E5038')
SAWDUST = rgb('E2C793')

# How tall a board is, in art pixels: the boards run along the arena, and
# fit the patch a whole number of times.
BOARD = 5


def floor():
    """Boards laid across, worn pale in patches where boots go, joined end
    to end here and there, nailed at the joints, with their grain, a knot
    now and then and sawdust strewn over them."""
    rng = random.Random(59)
    art = blank(GROUND_WIDTH, GROUND_HEIGHT, FLOOR)
    coarse = tiled_noise(rng, 32)

    def put(x, y, colour):
        art[y % GROUND_HEIGHT][x % GROUND_WIDTH] = colour

    for row in range(GROUND_HEIGHT // BOARD):
        top = row * BOARD
        # The joints between the boards of the row, staggered, and each
        # board a shade of its own.
        first = x = rng.randrange(GROUND_WIDTH)
        joints = []
        while x < first + GROUND_WIDTH - 40:
            joints.append(x)
            x += rng.randint(56, 110)
        joints = sorted(joint % GROUND_WIDTH for joint in joints)
        for i, joint in enumerate(joints):
            end = joints[(i + 1) % len(joints)]
            length = (end - joint) % GROUND_WIDTH or GROUND_WIDTH
            tone = rng.choice((FLOOR, FLOOR, FLOOR_PATCH, FLOOR_PALE))
            for dx in range(length):
                for y in range(top + 1, top + BOARD):
                    # Worn paler where boots go most.
                    worn = coarse(joint + dx, y) < .32 and dithered(joint + dx, y, .5)
                    put(joint + dx, y, FLOOR_PALE if worn else tone)
            for y in range(top + 1, top + BOARD):
                put(joint, y, SEAM)
            put(joint + 2, top + 2, NAIL)
            put(joint - 2, top + 2, NAIL)
        for x in range(GROUND_WIDTH):
            put(x, top, SEAM)
        # The grain: short streaks along the board.
        for _ in range(rng.randint(4, 7)):
            x, y = rng.randrange(GROUND_WIDTH), top + rng.randint(2, BOARD - 1)
            for i in range(rng.randint(4, 14)):
                if (x + i) % GROUND_WIDTH not in joints:
                    put(x + i, y, GRAIN)
        if rng.random() < .3:
            x, y = rng.randrange(GROUND_WIDTH), top + 2
            put(x, y, KNOT)
            put(x + 1, y, KNOT)

    for _ in range(GROUND_WIDTH * GROUND_HEIGHT // 220):
        put(rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT), SAWDUST)
    return art


# --- The back wall ---------------------------------------------------------

WIDTH = 640
HEIGHT = 120
FLOOR_ROW = HEIGHT - 1

CEILING = rgb('2A1A13')
CEILING_SEAM = rgb('22150F')
CHAIN = rgb('4A3A30')
BEAM = rgb('4A2E1E')
BEAM_LIT = rgb('6E4630')
BEAM_DARK = rgb('2E1C12')
PAPER = rgb('7A3A30')
PAPER_DOT = rgb('94523E')
PAPER_SHADE = rgb('6A3129')
UPPER = rgb('5A2C26')
UPPER_DOT = rgb('6C382E')
WAINSCOT = rgb('5A3826')
WAINSCOT_SEAM = rgb('43291B')
WAINSCOT_LIT = rgb('6C4630')
RAIL = rgb('8A5A36')
RAIL_LIT = rgb('B07A48')
BASEBOARD = rgb('3A2418')
DOOR = rgb('5A3624')
DOOR_PANEL = rgb('4A2C1D')
BAR_TOP = rgb('B07A48')
BAR_TOP_LIT = rgb('D19A5E')
BAR_FRONT = rgb('6A3F26')
BAR_PANEL = rgb('7C4C2E')
BAR_PANEL_DARK = rgb('4E2E1C')
PIANO = rgb('3A2219')
PIANO_LIT = rgb('5A3828')
KEY = rgb('EEE4CF')
KEY_DARK = rgb('1E1210')
BONE = rgb('E8DCC0')
BONE_SHADE = rgb('B8A88A')
CURTAIN = rgb('8C2F2A')
CURTAIN_LIT = rgb('A8423A')
FRAME_TRIM = rgb('47292A')
OUTSIDE = [rgb('E2845E'), rgb('EE9F61'), rgb('F4BB71'), rgb('F8D391')]
OUTSIDE_GROUND = rgb('D9A35F')
OUTSIDE_FAR = rgb('A75F6F')

# The rows of the wall, from the top: the dark under the roof, the beam
# under it, the wall upstairs behind the balcony's railing, the balcony's
# edge, the wallpaper downstairs, the rail along it and the boards under it.
BEAM_TOP = 20
UPPER_TOP = 26
RAILING_TOP = 50
BALCONY_TOP = 60
PAPER_TOP = 66
CHAIR_RAIL = 95
WAINSCOT_TOP = 96
BASEBOARD_TOP = 117

# Where the bar is, its top's row, and where the stairs climb from and to.
BAR = (-112, 112)
BAR_TOP_ROW = 106
STAIRS = (-290, -156)


class Wall:
    """The wall, [u] from the middle of the screen, wrapping round."""

    def __init__(self):
        self.art = blank(WIDTH, HEIGHT)

    def dot(self, u, y, colour):
        if 0 <= y < HEIGHT:
            self.art[y][u % WIDTH] = colour

    def fill(self, u, y, width, height, colour):
        for row in range(y, y + height):
            for column in range(u, u + width):
                self.dot(column, row, colour)

    def frame(self, u, y, width, height, colour):
        """An outline [width] by [height]."""
        self.fill(u, y, width, 1, colour)
        self.fill(u, y + height - 1, width, 1, colour)
        self.fill(u, y, 1, height, colour)
        self.fill(u + width - 1, y, 1, height, colour)


def wall():
    wall = Wall()
    u0 = -WIDTH // 2

    # The dark under the roof, the beam and the wallpaper, a damask of dots
    # set diamond-wise, darker upstairs.
    for u in range(u0, u0 + WIDTH):
        for y in range(HEIGHT):
            if y < BEAM_TOP:
                colour = CEILING_SEAM if u % 7 == 0 else CEILING
            elif y < UPPER_TOP:
                colour = BEAM_LIT if y == BEAM_TOP else BEAM_DARK if y == UPPER_TOP - 1 else BEAM
            elif y < BALCONY_TOP:
                colour = UPPER_DOT if (u % 8 == 0 and y % 8 == 2) or (u % 8 == 4 and y % 8 == 6) else UPPER
            elif y < PAPER_TOP:
                colour = BEAM_LIT if y == BALCONY_TOP else BEAM_DARK if y == PAPER_TOP - 1 else BEAM
            elif y < CHAIR_RAIL:
                dot = (u % 10 == 0 and y % 10 == 4) or (u % 10 == 5 and y % 10 == 9)
                colour = PAPER_DOT if dot else PAPER_SHADE if y == PAPER_TOP else PAPER
            elif y == CHAIR_RAIL:
                colour = RAIL_LIT
            elif y < BASEBOARD_TOP:
                board = u % 5
                colour = WAINSCOT_SEAM if board == 0 else WAINSCOT_LIT if board == 1 else WAINSCOT
                if y == WAINSCOT_TOP:
                    colour = RAIL
            else:
                colour = BASEBOARD
            wall.dot(u, y, colour)

    # Upstairs: the rooms' doors, lamps between them, and the railing.
    for u in range(-260, 300, 56):
        if STAIRS[0] - 6 < u < STAIRS[1] + 4:
            continue
        room_door(wall, u)
        sconce(wall, u + 28, 38)
    for u in range(u0, u0 + WIDTH):
        wall.dot(u, RAILING_TOP, RAIL_LIT)
        wall.dot(u, RAILING_TOP + 1, BEAM)
        if u % 4 == 0:
            wall.fill(u, RAILING_TOP + 2, 1, BALCONY_TOP - RAILING_TOP - 2, BEAM)
        wall.dot(u, BALCONY_TOP - 1, BEAM_DARK)

    # Downstairs, from the left: a post where the wall repeats, the stairs
    # with the piano under them, a clock, the bar, the windows and a door.
    post(wall, u0)
    stairs(wall)
    piano(wall, -214)
    clock(wall, -136)
    bar(wall)
    for u in (134, 214):
        window(wall, u)
    poster(wall, 180)
    back_door(wall, 262)
    for u in (-124, 122, 254):
        sconce(wall, u, 74)

    # The chandeliers, hung on chains from the dark: their chains go up as
    # the game repeats the top row.
    for u in (-64, 64):
        chandelier(wall, u, 40)
    return wall.art


def room_door(wall, u):
    """A door upstairs, [u] its left, standing on the balcony behind the
    railing."""
    top, width = UPPER_TOP + 6, 12
    wall.fill(u - 1, top - 1, width + 2, BALCONY_TOP - top + 1, BEAM_DARK)
    wall.fill(u, top, width, BALCONY_TOP - top, DOOR)
    for x in (u + 2, u + 7):
        wall.frame(x, top + 2, 3, 7, DOOR_PANEL)
        wall.frame(x, top + 11, 3, 8, DOOR_PANEL)
    wall.dot(u + width - 2, top + 11, BRASS)


def sconce(wall, u, y):
    """A lamp on the wall: a bracket and a lit chimney."""
    wall.fill(u - 1, y + 5, 3, 1, BRASS_DARK)
    wall.dot(u, y + 6, BRASS_DARK)
    wall.fill(u - 1, y + 1, 3, 4, LAMP)
    wall.dot(u, y + 2, FLAME)
    wall.dot(u, y, LAMP_EDGE)


def post(wall, u):
    """A post from the floor up to the beam, where the wall repeats."""
    wall.fill(u - 2, UPPER_TOP, 5, FLOOR_ROW - UPPER_TOP + 1, BEAM)
    wall.fill(u - 2, UPPER_TOP, 1, FLOOR_ROW - UPPER_TOP + 1, BEAM_LIT)
    wall.fill(u + 2, UPPER_TOP, 1, FLOOR_ROW - UPPER_TOP + 1, BEAM_DARK)


def stairs(wall):
    """The stairs up the wall to the balcony, left to right: the treads,
    the stringer under them and the banister over them, the dark under
    the stairs."""
    start, end = STAIRS
    run, rise = end - start, FLOOR_ROW - BALCONY_TOP

    def tread(u):
        """The top of the step at column [u]: steps of a few columns."""
        steps = 16
        step = min(steps - 1, (u - start) * steps // run)
        return FLOOR_ROW - round((step + 1) * rise / steps)

    for u in range(start, end):
        top = tread(u)
        # The line along the steps' noses, the stringer under them and the
        # dark under the stairs.
        nose = FLOOR_ROW - round((u - start) * rise / run)
        under = min(FLOOR_ROW + 1, nose + 6)
        for y in range(under, FLOOR_ROW + 1):
            wall.dot(u, y, BEAM_DARK if dithered(u, y, .7) else CEILING)
        wall.fill(u, top, 1, max(0, under - top), RAIL)
        wall.dot(u, top, RAIL_LIT)
        wall.fill(u, under - 2, 1, 2, BEAM)
        if tread(u + 1) != top:
            wall.fill(u, top + 1, 1, 2, BEAM)
        # The banister: a rail over the treads on balusters.
        rail = nose - 12
        wall.dot(u, rail, RAIL_LIT)
        wall.dot(u, rail + 1, BEAM)
        if u % 4 == 0:
            wall.fill(u, rail + 2, 1, top - rail - 2, BEAM)
    # The newel post at the foot.
    wall.fill(start - 1, FLOOR_ROW - 16, 3, 17, BEAM)
    wall.fill(start - 1, FLOOR_ROW - 16, 1, 17, BEAM_LIT)
    wall.fill(start - 2, FLOOR_ROW - 17, 5, 2, RAIL_LIT)


def piano(wall, u):
    """An upright piano, [u] its left, under the stairs: candle holders on
    its front, the keys and a stool."""
    top, width = FLOOR_ROW - 19, 26
    wall.fill(u, top, width, 20, PIANO)
    wall.fill(u, top, width, 1, PIANO_LIT)
    wall.fill(u, top, 1, 20, PIANO_LIT)
    wall.frame(u + 3, top + 2, width - 6, 6, PIANO_LIT)
    wall.fill(u - 1, top + 9, width + 2, 2, PIANO_LIT)
    for i in range(width - 2):
        wall.dot(u + 1 + i, top + 11, KEY)
        wall.dot(u + 1 + i, top + 12, KEY_DARK if i % 7 in (1, 2, 4, 5) else KEY)
    for x in (u + 2, u + width - 3):
        wall.dot(x, top - 1, BRASS)
        wall.dot(x, top - 2, FLAME)
        wall.fill(x, top + 13, 1, 7, PIANO_LIT)
    wall.fill(u + 9, FLOOR_ROW - 6, 8, 2, BAR_PANEL)
    wall.fill(u + 10, FLOOR_ROW - 4, 1, 5, BAR_PANEL_DARK)
    wall.fill(u + 15, FLOOR_ROW - 4, 1, 5, BAR_PANEL_DARK)


def clock(wall, u):
    """A tall clock on the wall, its pendulum hanging still."""
    wall.fill(u - 4, PAPER_TOP + 5, 9, 20, BAR_FRONT)
    wall.fill(u - 4, PAPER_TOP + 5, 1, 20, BAR_PANEL)
    for y in range(PAPER_TOP + 7, PAPER_TOP + 13):
        for x in range(u - 2, u + 3):
            if math.hypot(x - u, y - PAPER_TOP - 10) < 2.9:
                wall.dot(x, y, KEY)
    wall.dot(u, PAPER_TOP + 9, KEY_DARK)
    wall.dot(u + 1, PAPER_TOP + 10, KEY_DARK)
    wall.fill(u, PAPER_TOP + 14, 1, 7, BRASS_DARK)
    wall.fill(u - 1, PAPER_TOP + 20, 3, 2, BRASS)


def bar(wall):
    """The bar: the back bar against the wall, with the mirror in the
    middle under a pair of horns and shelves of bottles either side, and
    the counter in front, its top lit, panelled, with a brass rail along
    its foot."""
    left, right = BAR
    rng = random.Random(61)

    # The back bar: shelves either side of the mirror, on a cupboard.
    back_left, back_right = left + 10, right - 10
    wall.fill(back_left, PAPER_TOP + 4, back_right - back_left, BAR_TOP_ROW - PAPER_TOP - 4, BAR_PANEL_DARK)
    wall.fill(back_left - 2, PAPER_TOP + 2, back_right - back_left + 4, 2, BAR_TOP_LIT)
    wall.fill(back_left - 2, PAPER_TOP + 4, back_right - back_left + 4, 1, BAR_FRONT)
    mirror_half = 34
    for side in (-1, 1):
        inner = mirror_half + 3
        start, end = (back_left, -inner) if side < 0 else (inner, back_right)
        for shelf in (PAPER_TOP + 13, PAPER_TOP + 22, PAPER_TOP + 31):
            wall.fill(start, shelf, end - start, 1, BAR_TOP)
            wall.fill(start, shelf + 1, end - start, 1, BAR_FRONT)
            u = start + 1
            while u < end - 3:
                if rng.random() < .82:
                    bottle(wall, u, shelf - 1, rng.choice(BOTTLES))
                u += rng.randint(3, 5)
        wall.fill(start - 1 if side < 0 else end, PAPER_TOP + 4, 1, BAR_TOP_ROW - PAPER_TOP - 4, BAR_FRONT)

    # The mirror in its gilt frame, the room's lamps in it.
    top, bottom = PAPER_TOP + 8, BAR_TOP_ROW - 4
    wall.fill(-mirror_half - 2, top - 2, mirror_half * 2 + 4, bottom - top + 4, GOLD_DARK)
    wall.fill(-mirror_half - 1, top - 1, mirror_half * 2 + 2, 1, GOLD_LIT)
    wall.fill(-mirror_half - 1, top - 1, 1, bottom - top + 2, GOLD)
    for y in range(top, bottom):
        for u in range(-mirror_half, mirror_half):
            streak = (u + y) % 23 in (0, 1) or (u + y) % 23 == 5
            colour = GLASS_LIT if streak else GLASS_DARK if y > bottom - 4 else GLASS
            wall.dot(u, y, colour)
    for u in (-20, 18):
        wall.fill(u, top + 4, 2, 3, LAMP)
    # The horns over it.
    horns(wall, 0, PAPER_TOP + 1)

    # The counter.
    wall.fill(left, BAR_TOP_ROW, right - left, 2, BAR_TOP_LIT)
    wall.fill(left, BAR_TOP_ROW + 1, right - left, 1, BAR_TOP)
    wall.fill(left + 1, BAR_TOP_ROW + 2, right - left - 2, FLOOR_ROW - BAR_TOP_ROW - 1, BAR_FRONT)
    for u in range(left + 3, right - 12, 14):
        wall.frame(u, BAR_TOP_ROW + 4, 11, 7, BAR_PANEL)
        wall.fill(u + 1, BAR_TOP_ROW + 10, 10, 1, BAR_PANEL_DARK)
    for u in range(left, right):
        wall.dot(u, FLOOR_ROW - 2, BRASS if u % 9 else BRASS_DARK)
    wall.fill(left, BAR_TOP_ROW, 1, FLOOR_ROW - BAR_TOP_ROW + 1, BAR_TOP)
    # Glasses and a bottle left on the counter.
    for u in (-90, -52, -47, 30, 70, 96):
        wall.fill(u, BAR_TOP_ROW - 2, 2, 2, CLEAR_GLASS)
        wall.dot(u, BAR_TOP_ROW - 1, AMBER_LIT)
    bottle(wall, 40, BAR_TOP_ROW - 1, BOTTLES[0])


BOTTLES = [(AMBER, AMBER_LIT), (GREEN, GREEN_LIT), (CLEAR_GLASS, LABEL), (rgb('5A2E2A'), rgb('8A4A3E'))]


def bottle(wall, u, bottom, colours):
    """A bottle on the wall's shelf, [bottom] the row it stands on."""
    mid, lit = colours
    wall.fill(u, bottom - 4, 3, 5, mid)
    wall.fill(u, bottom - 4, 1, 5, lit)
    wall.dot(u + 1, bottom - 5, mid)
    wall.dot(u + 1, bottom - 6, CORK)


def horns(wall, u, y):
    """A steer's skull with its long horns."""
    for i in range(1, 16):
        for side in (-1, 1):
            lift = 0 if i < 10 else (i - 9) // 2
            wall.dot(u + side * (i + 1), y + 2 - lift, BONE if i < 13 else BONE_SHADE)
    wall.fill(u - 2, y + 1, 4, 3, BONE)
    wall.fill(u - 1, y + 4, 2, 2, BONE_SHADE)
    wall.dot(u - 1, y + 2, KEY_DARK)
    wall.dot(u + 1, y + 2, KEY_DARK)


def window(wall, u):
    """A window onto the street at sundown, [u] its middle, between red
    curtains."""
    top, width, height = PAPER_TOP + 5, 14, 20
    left = u - width // 2
    wall.fill(left - 1, top - 1, width + 2, height + 2, FRAME_TRIM)
    for y in range(height):
        band = min(len(OUTSIDE) - 1, y * len(OUTSIDE) // (height - 6))
        for x in range(width):
            colour = OUTSIDE[band]
            if y >= height - 6:
                colour = OUTSIDE_FAR if y < height - 3 and (x * 3 + y) % 7 < 4 else OUTSIDE_GROUND
            wall.dot(left + x, top + y, colour)
    wall.fill(u, top, 1, height, FRAME_TRIM)
    wall.fill(left, top + height // 2, width, 1, FRAME_TRIM)
    for side in (-1, 1):
        edge = left - 2 if side < 0 else left + width - 1
        for y in range(top - 2, top + height + 1):
            spread = 3 if y < top + height - 4 else 2
            for i in range(spread):
                x = edge + i if side < 0 else edge + 1 - i + 1
                wall.dot(x, y, CURTAIN_LIT if i == 0 else CURTAIN)
    wall.fill(left - 3, top - 3, width + 6, 1, BRASS_DARK)


def poster(wall, u):
    """A wanted poster: a face and a line of print."""
    left, top = u - 5, PAPER_TOP + 6
    wall.fill(left, top, 10, 13, LABEL)
    wall.fill(left + 2, top + 1, 6, 1, KEY_DARK)
    wall.fill(left + 3, top + 3, 4, 5, BONE_SHADE)
    wall.fill(left + 3, top + 3, 4, 1, KEY_DARK)
    wall.fill(left + 2, top + 9, 6, 1, BONE_SHADE)
    wall.fill(left + 3, top + 11, 4, 1, BONE_SHADE)


def back_door(wall, u):
    """The door to the back room, shut."""
    top, width = WAINSCOT_TOP - 14, 14
    wall.fill(u - 1, top - 1, width + 2, FLOOR_ROW - top + 2, FRAME_TRIM)
    wall.fill(u, top, width, FLOOR_ROW - top + 1, DOOR)
    wall.frame(u + 2, top + 2, width - 4, 10, DOOR_PANEL)
    wall.frame(u + 2, top + 15, width - 4, 14, DOOR_PANEL)
    wall.dot(u + width - 3, top + 14, BRASS)


def chandelier(wall, u, y):
    """A wagon wheel hung flat on chains, candles burning round it."""
    for row in range(0, y - 2):
        wall.dot(u, row, CHAIN if row % 2 else BEAM_LIT)
    for side in (-1, 1):
        for i in range(1, 5):
            wall.dot(u + side * i * 2, y - 2 + i // 2 - 2 + 2, CHAIN)
    wall.fill(u - 9, y + 1, 19, 1, WOOD_DARK)
    wall.fill(u - 10, y + 2, 21, 1, WOOD_SHADE)
    wall.fill(u - 9, y + 3, 19, 1, WOOD_DARK)
    for x in range(u - 8, u + 9, 4):
        wall.dot(x, y, KEY)
        wall.dot(x, y - 1, LAMP)
        wall.dot(x, y - 2, FLAME if x % 8 else LAMP_EDGE)


# --- Props -----------------------------------------------------------------

PROP_SCALE = 4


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

    def clear(self, x, y):
        self.dot(x, y, CLEAR)


def upturned_table():
    """A table knocked on its side for cover, its top towards us: a face of
    varnished planks, the edge of the top along it and the legs sticking up
    behind, in the shade."""
    prop = Prop(18, 15)
    for x in (2, 14):
        prop.fill(x, 0, 2, 4, WOOD_SHADE)
        prop.fill(x + 1, 0, 1, 4, WOOD_DARK)
        prop.dot(x, 0, WOOD)
    prop.fill(1, 4, 16, 1, TOP_SHEEN)
    prop.dot(0, 5, TOP_LIT)
    prop.dot(17, 5, TOP_SHADE)
    for y in range(5, 13):
        for x in range(18):
            if (x in (0, 17)) and y in (5, 12):
                continue
            if x % 4 == 1 and 0 < x < 17:
                colour = TOP_SEAM
            elif x < 4:
                colour = TOP_LIT
            elif x > 13:
                colour = TOP_SHADE
            else:
                colour = TOP
            prop.dot(x, y, colour)
    prop.fill(1, 13, 16, 1, WOOD_DARK)
    # A sheen on the varnish.
    for x, y in ((3, 6), (2, 7), (7, 6)):
        prop.dot(x, y, TOP_SHEEN)
    prop.shadow(1, 16)
    return prop.art


def upturned_table_hit(whole):
    """The table shot through: holes with splinters, a leg shot off and a
    bite out of the top's edge."""
    prop = Prop(18, 15)
    prop.art = [list(row) for row in whole]
    for x, y in ((6, 7), (11, 10), (3, 11)):
        prop.dot(x, y, HOLE)
        prop.dot(x + 1, y, SPLINTER)
    prop.fill(14, 0, 2, 3, CLEAR)
    prop.dot(14, 3, SPLINTER)
    for x, y in ((9, 4), (10, 4), (11, 4), (10, 5), (11, 5)):
        prop.clear(x, y)
    prop.dot(9, 5, SPLINTER)
    prop.dot(12, 5, TOP_SEAM)
    return prop.art


def upturned_table_wreck():
    """Its planks lying where it broke, a leg among them."""
    prop = Prop(18, 6)
    for x0, y, length in ((1, 1, 6), (8, 2, 8), (3, 3, 7), (11, 4, 6)):
        prop.fill(x0, y, length, 1, WOOD)
        prop.dot(x0, y, WOOD_LIT)
        prop.dot(x0 + length - 1, y, WOOD_SHADE)
    prop.fill(12, 1, 4, 1, WOOD_DARK)
    prop.dot(16, 0, WOOD_DARK)
    prop.fill(1, 5, 16, 1, GROUND_SHADOW)
    return prop.art


# Where a standing table's top is, in its art's pixels: the bottles stand
# on it, the game puts them there. Keep in step with SaloonTable.
TABLE_TOP = (3, 12, 3)


def table():
    """A round table standing on one leg: its top seen from above the near
    edge, planks across it, the leg and its foot, and its shadow."""
    prop = Prop(16, 13)
    for y in range(6):
        half = round(8 * math.sqrt(max(0, 1 - ((y - 2.5) / 3.2) ** 2)))
        for x in range(8 - half, 8 + half):
            if y == 5:
                colour = WOOD_DARK
            elif y == 4:
                colour = TOP_SHADE
            else:
                colour = TOP_LIT if x < 6 else TOP
            prop.dot(x, y, colour)
    for x, y in ((3, 1), (4, 1), (2, 2)):
        prop.dot(x, y, TOP_SHEEN)
    prop.fill(7, 6, 2, 4, WOOD_SHADE)
    prop.fill(7, 6, 1, 4, WOOD)
    prop.fill(4, 10, 8, 1, WOOD_SHADE)
    prop.fill(5, 10, 2, 1, WOOD)
    prop.fill(3, 11, 2, 1, WOOD_DARK)
    prop.fill(11, 11, 2, 1, WOOD_DARK)
    prop.fill(2, 12, 12, 1, GROUND_SHADOW)
    return prop.art


def bottle_prop(mid, lit):
    """A whiskey bottle: its cork, its neck and its body, lit from the
    left, with a label."""
    prop = Prop(3, 7)
    prop.dot(1, 0, CORK)
    prop.dot(1, 1, mid)
    prop.dot(1, 2, lit)
    prop.fill(0, 3, 3, 4, mid)
    prop.fill(0, 3, 1, 4, lit)
    prop.dot(1, 4, LABEL)
    prop.dot(2, 4, LABEL)
    return prop.art


def shot_glass():
    """A glass with a finger of whiskey in it."""
    prop = Prop(2, 3)
    prop.fill(0, 0, 2, 1, CLEAR_GLASS)
    prop.fill(0, 1, 2, 2, AMBER_LIT)
    prop.dot(0, 1, CLEAR_GLASS)
    return prop.art


def stove():
    """A pot-bellied iron stove: its pipe going up, its belly with the fire
    glowing through the grate, on four short legs."""
    prop = Prop(11, 22)
    prop.fill(4, 0, 3, 8, IRON)
    prop.fill(4, 0, 1, 8, IRON_LIT)
    prop.fill(3, 3, 5, 1, IRON_DARK)
    prop.fill(2, 8, 7, 1, IRON_LIT)
    prop.fill(1, 9, 9, 1, IRON)
    for y in range(10, 17):
        half = 5 if 11 <= y <= 15 else 4
        for x in range(5 - half, 6 + half):
            colour = IRON_LIT if x <= 5 - half + 1 else IRON_DARK if x >= 4 + half else IRON
            prop.dot(x, y, colour)
    prop.fill(3, 11, 5, 4, IRON_DARK)
    for x in range(3, 8):
        prop.dot(x, 12, EMBER_LIT if x % 2 else EMBER)
        prop.dot(x, 13, EMBER if x % 2 else IRON_DARK)
    prop.fill(1, 17, 9, 1, IRON_LIT)
    prop.fill(2, 18, 7, 1, IRON)
    for x in (2, 7):
        prop.fill(x, 19, 2, 2, IRON_DARK)
    prop.shadow(1, 9)
    return prop.art


PIANO_MID = rgb('4A2C20')


def upright_piano():
    """An upright piano for cover, its front towards us: the lid, carved
    panels with a candle holder either side, the keys, and the lower case
    on curved legs, its pedals between them."""
    prop = Prop(20, 17)
    prop.fill(0, 0, 20, 1, PIANO_LIT)
    prop.fill(0, 1, 20, 1, PIANO_MID)
    prop.fill(1, 2, 18, 7, PIANO)
    prop.fill(1, 2, 1, 7, PIANO_LIT)
    for x in (4, 11):
        for y in (3, 6):
            prop.fill(x, y, 5, 1, PIANO_LIT if y == 3 else PIANO_MID)
        prop.fill(x, 3, 1, 4, PIANO_LIT)
        prop.fill(x + 4, 3, 1, 4, PIANO_MID)
    for x in (2, 17):
        prop.dot(x, 4, BRASS)
        prop.dot(x, 3, FLAME)
    prop.fill(0, 9, 20, 1, PIANO_LIT)
    for i in range(18):
        prop.dot(1 + i, 10, KEY_DARK if i % 7 in (1, 2, 4, 5) else KEY)
        prop.dot(1 + i, 11, KEY)
    prop.fill(1, 12, 18, 4, PIANO)
    prop.fill(5, 12, 10, 1, PIANO_MID)
    prop.fill(5, 14, 10, 1, PIANO_MID)
    for x in (1, 17):
        prop.fill(x, 12, 2, 3, PIANO_LIT if x == 1 else PIANO_MID)
        prop.dot(x + (0 if x == 1 else 1), 15, PIANO_LIT if x == 1 else PIANO_MID)
    prop.dot(9, 15, BRASS)
    prop.dot(11, 15, BRASS)
    prop.shadow(1, 18)
    return prop.art


# Where the mirror's glass is, in its art's pixels. Keep in step with
# Mirror.
MIRROR_GLASS = (3, 4, 8, 19)


def mirror(broken=False):
    """A tall mirror in a gilt frame on a stand, the room in it; or, shot,
    its glass gone but for shards round the edge, the dark backing showing,
    and the frame chipped."""
    prop = Prop(14, 30)
    # The crest and the frame.
    prop.fill(5, 0, 4, 1, GOLD_LIT)
    prop.fill(3, 1, 8, 1, GOLD)
    prop.fill(1, 2, 12, 2, GOLD_DARK)
    prop.fill(1, 2, 12, 1, GOLD)
    prop.fill(1, 2, 2, 23, GOLD_DARK)
    prop.fill(1, 2, 1, 23, GOLD_LIT)
    prop.fill(11, 2, 2, 23, GOLD_DARK)
    prop.fill(1, 23, 12, 2, GOLD_DARK)
    prop.fill(1, 23, 12, 1, GOLD)
    x0, y0, width, height = MIRROR_GLASS
    for y in range(y0, y0 + height):
        for x in range(x0, x0 + width):
            streak = (x + y) % 11 in (0, 1)
            colour = GLASS_LIT if streak else GLASS_DARK if x > x0 + width - 3 else GLASS
            prop.dot(x, y, colour)
    # The lamp across the room, in it.
    prop.fill(5, 8, 2, 2, LAMP)
    if broken:
        prop.fill(x0, y0, width, height, BACKING)
        for x, y in ((0, 0), (1, 0), (2, 0), (0, 1), (7, 0), (6, 0), (7, 1), (0, 18), (0, 17),
                     (1, 18), (7, 18), (6, 18), (7, 17), (0, 9), (7, 12)):
            prop.dot(x0 + x, y0 + y, GLASS if (x + y) % 3 else GLASS_LIT)
        for x, y in ((3, 5), (4, 6), (4, 7), (2, 10), (5, 11), (3, 14)):
            prop.dot(x0 + x, y0 + y, WOOD_DARK)
        prop.clear(12, 9)
        prop.dot(11, 9, GOLD_LIT)
    # The stand.
    prop.fill(6, 25, 2, 3, WOOD_DARK)
    prop.fill(2, 28, 10, 1, WOOD_SHADE)
    prop.fill(2, 28, 2, 1, WOOD)
    prop.shadow(2, 10)
    return prop.art


# The cabinet's shelves, the rows the bottles stand on, in its art's
# pixels, and how far in from its sides they reach. Keep in step with
# BottleShelf.
SHELVES = (10, 18, 26)
SHELF_INSIDE = (2, 20)


def cabinet():
    """A cabinet of bottles by the wall: a crown on top, three shelves
    against its dark back and a cupboard under them. The bottles on its
    shelves are the game's."""
    prop = Prop(22, 31)
    prop.fill(1, 0, 20, 1, WOOD_LIT)
    prop.fill(0, 1, 22, 2, WOOD)
    prop.fill(0, 1, 22, 1, WOOD_LIT)
    prop.fill(1, 3, 20, 25, WOOD_DARK)
    prop.fill(2, 3, 18, 1, HOLE)
    for side in (0, 20):
        prop.fill(side, 3, 2, 25, WOOD)
    prop.fill(0, 3, 1, 25, WOOD_LIT)
    prop.fill(21, 3, 1, 25, WOOD_SHADE)
    for shelf in SHELVES:
        prop.fill(2, shelf, 18, 1, WOOD_LIT)
        prop.fill(2, shelf + 1, 18, 1, WOOD_SHADE)
    prop.fill(0, 28, 22, 2, WOOD)
    prop.fill(0, 28, 22, 1, WOOD_SHADE)
    prop.dot(10, 29, BRASS)
    prop.dot(12, 29, BRASS)
    prop.shadow(0, 22)
    return prop.art


def props():
    whole = upturned_table()
    return {
        'upturned-table': whole,
        'upturned-table-hit': upturned_table_hit(whole),
        'upturned-table-wreck': upturned_table_wreck(),
        'table': table(),
        'bottle': bottle_prop(AMBER, AMBER_LIT),
        'bottle-green': bottle_prop(GREEN, GREEN_LIT),
        'shot-glass': shot_glass(),
        'stove': stove(),
        'piano': upright_piano(),
        'mirror': mirror(),
        'mirror-broken': mirror(broken=True),
        'cabinet': cabinet(),
    }


def save_prop(name, art):
    write_png(os.path.join(OBJECTS, name + '.png'),
              [[p for p in row for _ in range(PROP_SCALE)] for row in art for _ in range(PROP_SCALE)])


# --- Preview ---------------------------------------------------------------


def preview(folder, back, ground, things):
    """The middle of the back wall over the floor, with the props stood on
    it, three times as big."""
    width, below = int(os.environ.get("PREVIEW_WIDTH", 400)), 90
    out = []
    for y in range(-HEIGHT - 20, below):
        row = []
        for u in range(-width // 2, width // 2):
            if y >= 0:
                row.append(ground[y % GROUND_HEIGHT][u % GROUND_WIDTH])
            else:
                row.append(back[max(0, HEIGHT + y)][u % WIDTH])
        out.append(row)

    def put(art, left, bottom):
        for y, line in enumerate(art):
            for x, pixel in enumerate(line):
                oy, ox = HEIGHT + 20 + bottom - len(art) + y, left + x
                if pixel[3] and 0 <= oy < len(out) and 0 <= ox < width:
                    a = pixel[3] / 255
                    under = out[oy][ox]
                    out[oy][ox] = tuple(round(p * a + q * (1 - a)) for p, q in zip(pixel[:3], under[:3])) + (255,)

    x = 6
    for name in ('upturned-table', 'upturned-table-hit', 'upturned-table-wreck', 'table', 'stove', 'piano',
                 'mirror', 'mirror-broken', 'cabinet'):
        art = things[name]
        put(art, x, 50)
        if name == 'table':
            put(things['bottle'], x + 4, 50 - 13 + TABLE_TOP[2] + 1)
            put(things['shot-glass'], x + 9, 50 - 13 + TABLE_TOP[2] + 1)
        if name == 'cabinet':
            for i, shelf in enumerate(SHELVES):
                for j, kind in enumerate(('bottle', 'bottle-green', 'bottle', 'shot-glass', 'bottle')):
                    put(things[kind], x + 3 + j * 4, 50 - 31 + shelf)
        x += len(art[0]) + 6
    os.makedirs(folder, exist_ok=True)
    write_png(os.path.join(folder, 'saloon.png'),
              [[p for p in row for _ in range(3)] for row in out for _ in range(3)])


def main():
    back, ground, things = wall(), floor(), props()
    if '--preview' in sys.argv:
        preview(sys.argv[sys.argv.index('--preview') + 1], back, ground, things)
        return
    save(BACKGROUNDS, 'saloon', back)
    save(BACKGROUNDS, 'saloon-ground', ground)
    for name, art in things.items():
        save_prop(name, art)


if __name__ == '__main__':
    main()
