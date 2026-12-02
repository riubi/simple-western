"""Draws the places a duel can be fought in besides the desert and the town:
a red canyon, Boot Hill's graveyard, a ranch and a railroad station.

    python3 tool/sprites/locations.py [--preview DIR]

Writes, into assets/images/backgrounds/, for each place, <place>-ground.png:
a patch of its ground that repeats without a seam, as the desert's sand
does; and <place>.png: what stands along the far side of the arena, in
front of the mesas, which repeats along the horizon as the town's street
does. Like the backdrop, each art pixel is 2 PNG pixels.

The sun sets in the middle of the screen, at the edges of the strips, so
they leave a gap there and are backlit: dark, with a warm rim where the sun
catches their tops and the edges towards it.

With --preview, writes into DIR instead, to look at: each place's strip over
the sky, the mesas and its ground.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from backdrop import (  # noqa: E402
    BACKGROUNDS, GROUND_HEIGHT, GROUND_WIDTH, blank, dithered, grain, ground_patches,
    ground_putter, pebbles, rgb, save)
import town as street_tools  # noqa: E402
from town import DIM_RIM, RIM  # noqa: E402

WIDTH = street_tools.WIDTH
HEIGHT = street_tools.HEIGHT


def sun_distance(u):
    """How far column [u] of a strip is from where the sun sets."""
    u %= WIDTH
    return min(u, WIDTH - u)


def rim_colour(u):
    """The sun's rim on column [u]: brighter the nearer the sun."""
    return RIM if sun_distance(u) < 170 else DIM_RIM


class Strip:
    """A strip along the horizon, [u] wrapping round its width."""

    def __init__(self):
        self.art = blank(WIDTH, HEIGHT)

    def dot(self, u, y, colour):
        if 0 <= y < HEIGHT:
            self.art[y][u % WIDTH] = colour

    def fill(self, u, y, width, height, colour):
        for row in range(y, y + height):
            for column in range(u, u + width):
                self.dot(column, row, colour)

    def rim(self, u, top):
        """Catches the sun on a top edge: brighter the nearer the sun."""
        self.dot(u, top, rim_colour(u))

    def edge(self, u, top, bottom):
        """Catches the sun down an edge towards it, fading out."""
        colour = rim_colour(u)
        for y in range(top, bottom):
            if y - top < 8 or dithered(u, y, .5 * max(0, 1 - (y - top) / 24)):
                self.dot(u, y, colour)


def periodic(rng, waves):
    """A smooth wavy line that repeats every WIDTH: [waves] sines of whole
    turns over the width, each with a weight."""
    parts = [(frequency, weight, rng.uniform(0, math.tau)) for frequency, weight in waves]
    total = sum(weight for _, weight, _ in parts)

    def at(u):
        return sum(weight * math.sin(u / WIDTH * math.tau * frequency + phase)
                   for frequency, weight, phase in parts) / total

    return at


def ground(base, patch, pale, marks):
    """A patch of ground: [base] with faint wide patches of [patch] and
    [pale], then [marks] drawn over it."""
    def draw(seed):
        rng = random.Random(seed)
        art = blank(GROUND_WIDTH, GROUND_HEIGHT, base)
        ground_patches(art, rng, patch, pale)
        marks(rng, ground_putter(art))
        return art

    return draw


# --- The canyon ------------------------------------------------------------

CANYON_SAND = rgb('D7864F')
CANYON_PATCH = rgb('CD7D49')
CANYON_PALE = rgb('DE9259')
CANYON_CRACK = rgb('B2643A')
CANYON_CRACK_LIP = rgb('E7A068')
CANYON_STONE = rgb('A9583A')
CANYON_STONE_LIT = rgb('EBA675')


def canyon_marks(rng, put):
    """Dry mud cracked into plates, and red stones."""
    for _ in range(26):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        for _ in range(rng.randint(5, 12)):
            put(x, y, CANYON_CRACK)
            put(x, y + 1, CANYON_CRACK_LIP)
            step = rng.choice(((1, 0), (1, 0), (1, 1), (1, -1), (0, 1)))
            x, y = x + step[0], y + step[1]
    pebbles(rng, put, 50, CANYON_STONE_LIT, CANYON_STONE, CANYON_CRACK)
    grain(rng, put, 80, (CANYON_CRACK, CANYON_PALE))


CANYON_FAR = rgb('C7806A')
CANYON_FAR_SHADE = rgb('B87561')
CANYON_NEAR = rgb('8E4334')
CANYON_NEAR_BAND = rgb('7C3A2E')
CANYON_NEAR_DARK = rgb('6A3128')
CANYON_TALUS = rgb('5C2C25')


def canyon_strip():
    """Red cliffs either side of the sunset, far ones pale with haze and
    near ones dark, banded with their layers of rock, a spire or two
    standing out, and rubble at their feet."""
    rng = random.Random(31)
    strip = Strip()
    far, near = periodic(rng, [(2, 3), (5, 2), (11, 1)]), periodic(rng, [(3, 3), (7, 2), (13, 1)])

    def rise(u, start, full):
        """0 by the sun, growing to 1 past [full] columns from it."""
        return max(0.0, min(1.0, (sun_distance(u) - start) / (full - start)))

    far_tops = [round(HEIGHT - (26 + 14 * far(u)) * rise(u, 30, 120)) for u in range(WIDTH)]
    for u in range(WIDTH):
        top = far_tops[u]
        if top >= HEIGHT - 2:
            continue
        for y in range(top, HEIGHT):
            strip.dot(u, y, CANYON_FAR_SHADE if (y - top) % 9 == 8 else CANYON_FAR)
        strip.rim(u, top)

    near_tops = []
    for u in range(WIDTH):
        height = (26 + 24 * (near(u) + 1) / 2) * rise(u, 70, 170)
        near_tops.append(round(HEIGHT - height))
    # Spires: thin columns of rock standing up out of the near cliffs.
    for centre in (130, 205, 452, 530):
        for i in range(-3, 4):
            u = centre + i
            near_tops[u] = min(near_tops[u], HEIGHT - 50 + abs(i) * 3 + (2 if i > 1 else 0))
    for u in range(WIDTH):
        top = near_tops[u]
        if top >= HEIGHT - 3:
            continue
        for y in range(top, HEIGHT):
            band = (y + u // 40) % 7
            colour = CANYON_NEAR_BAND if band == 0 else CANYON_NEAR
            if y > HEIGHT - 6:
                colour = CANYON_TALUS if dithered(u, y, .6) else CANYON_NEAR_DARK
            strip.dot(u, y, colour)
        strip.rim(u, top)
        # The side towards the sun catches it.
        towards = u - 1 if u < WIDTH / 2 else u + 1
        if near_tops[towards % WIDTH] > top + 1:
            strip.edge(u, top, HEIGHT - 6)
    # Fallen rocks at the cliffs' feet.
    for _ in range(40):
        u = rng.randrange(WIDTH)
        if near_tops[u] >= HEIGHT - 3:
            continue
        size = rng.randint(1, 3)
        strip.fill(u, HEIGHT - size - rng.randint(0, 2), size + 1, size, CANYON_TALUS)
        strip.dot(u, HEIGHT - size - 2, DIM_RIM)
    return strip.art


# --- Boot Hill -------------------------------------------------------------

BOOT_DIRT = rgb('CFA472')
BOOT_PATCH = rgb('C59A69')
BOOT_PALE = rgb('D8AF7E')
BOOT_GRASS = rgb('8E8644')
BOOT_GRASS_LIT = rgb('B2A85A')
BOOT_STONE = rgb('A8977E')
BOOT_STONE_LIT = rgb('CDBEA6')
BOOT_STONE_SHADE = rgb('84745F')


def boot_hill_marks(rng, put):
    """Packed dirt with tufts of dry grass and pale stones."""
    for _ in range(70):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        for blade in range(rng.randint(2, 4)):
            lean = rng.choice((-1, 0, 1))
            put(x + blade, y, BOOT_GRASS)
            put(x + blade + lean, y - 1, BOOT_GRASS_LIT if blade % 2 else BOOT_GRASS)
    pebbles(rng, put, 40, BOOT_STONE_LIT, BOOT_STONE, BOOT_STONE_SHADE)
    grain(rng, put, 90, (BOOT_PATCH, BOOT_PALE))


GRAVE = rgb('5E4F57')
GRAVE_DARK = rgb('4A3E46')
GRAVE_FAR = rgb('9A7476')
PICKET = rgb('4E3A36')
PICKET_DARK = rgb('3A2B29')
CHAPEL = rgb('6E5049')
TRIM = street_tools.TRIM
LAMP = street_tools.LAMP


def boot_hill_strip():
    """The graveyard on its hill: a rise with headstones and crosses on it,
    a chapel, bare trees and a picket fence in front, broken where the sun
    sets."""
    rng = random.Random(37)
    strip = Strip()
    hill = periodic(rng, [(1, 3), (3, 1)])

    def hill_top(u):
        return round(HEIGHT - 10 - 6 * (hill(u) + 1) / 2)

    # The rise, far and pale, over the plain.
    for u in range(WIDTH):
        if sun_distance(u) < 40:
            continue
        top = hill_top(u)
        for y in range(top, HEIGHT):
            strip.dot(u, y, GRAVE_FAR)
        strip.rim(u, top)

    # A chapel up the hill, its bell in the gable.
    u0 = 300
    width, base = 34, CHAPEL
    middle = width // 2
    for i in range(width):
        top = 26 + abs(i - middle) * 2 // 3
        strip.fill(u0 + i, top, 1, HEIGHT - top, base)
        strip.rim(u0 + i, top)
    strip.fill(u0 + middle - 3, 12, 6, 15, base)
    for y in range(6, 12):
        inset = (12 - y) * 2 // 3
        strip.fill(u0 + middle - 3 + inset, y, 6 - inset * 2, 1, base)
    strip.fill(u0 + middle, 1, 1, 5, DIM_RIM)
    strip.fill(u0 + middle - 1, 2, 3, 1, DIM_RIM)
    strip.fill(u0 + middle - 1, 15, 2, 3, rgb('C9A04E'))
    strip.fill(u0 + middle - 3, HEIGHT - 16, 6, 16, TRIM)
    strip.fill(u0 + 5, 40, 4, 6, LAMP)
    strip.fill(u0 + width - 9, 40, 4, 6, LAMP)
    strip.edge(u0, 26 + middle * 2 // 3, HEIGHT)

    def dead_tree(u, height):
        for y in range(HEIGHT - height, HEIGHT):
            strip.dot(u, y, GRAVE_DARK)
            strip.dot(u + 1, y, GRAVE_DARK)
        top = HEIGHT - height
        for side, length in ((-1, 7), (1, 9), (-1, 5)):
            y = top + rng.randint(2, height // 2)
            for i in range(length):
                strip.dot(u + (side * i if side < 0 else 1 + i), y - i // 2, GRAVE_DARK)
        strip.rim(u, top)

    for u, height in ((120, 40), (470, 34), (586, 28)):
        dead_tree(u, height)

    # Headstones and crosses on the rise.
    u = 44
    while u < WIDTH - 44:
        if abs(u - u0 - middle) < middle + 6:
            u += 8
            continue
        top = hill_top(u) - rng.randint(5, 9)
        if rng.random() < .45:
            strip.fill(u, top, 1, HEIGHT - top, GRAVE)
            strip.fill(u - 2, top + 2, 5, 1, GRAVE)
            strip.dot(u, top, RIM)
        else:
            strip.fill(u - 2, top + 1, 5, HEIGHT - top - 1, GRAVE)
            strip.fill(u - 1, top, 3, 1, GRAVE)
            strip.dot(u - 1, top, RIM)
            strip.dot(u, top, RIM)
        u += rng.randint(9, 17)

    # The picket fence along the front, with a gap where the sun sets.
    for u in range(WIDTH):
        if sun_distance(u) < 36:
            continue
        strip.dot(u, HEIGHT - 8, PICKET)
        strip.dot(u, HEIGHT - 4, PICKET)
        if u % 4 == 0:
            strip.fill(u, HEIGHT - 11, 1, 11, PICKET_DARK)
            strip.rim(u, HEIGHT - 12)
    return strip.art


# --- The ranch -------------------------------------------------------------

RANCH_GRASS = rgb('C9AE5C')
RANCH_PATCH = rgb('BFA454')
RANCH_PALE = rgb('D3BA69')
RANCH_BLADE = rgb('A58F43')
RANCH_BLADE_LIT = rgb('E1CB7E')
RANCH_DIRT = rgb('B98A4E')
RANCH_DIRT_LIT = rgb('D2A05E')


def ranch_marks(rng, put):
    """Dry grass in short blades, worn to dirt here and there."""
    for _ in range(GROUND_WIDTH * GROUND_HEIGHT // 30):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        put(x, y, RANCH_BLADE)
        if rng.random() < .5:
            put(x, y - 1, RANCH_BLADE_LIT)
    # Bare patches the cattle wore, ragged at the edges.
    for _ in range(7):
        cx, cy = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        rx, ry = rng.randint(5, 10), rng.randint(3, 5)
        for y in range(-ry, ry + 1):
            for x in range(-rx, rx + 1):
                d = (x / rx) ** 2 + (y / ry) ** 2
                if d < .55 or (d < 1 and dithered(cx + x, cy + y, 1 - d)):
                    put(cx + x, cy + y, RANCH_DIRT_LIT if y < -ry / 2 else RANCH_DIRT)
    grain(rng, put, 70, (RANCH_PATCH, RANCH_PALE))


BARN = rgb('7E3A2E')
BARN_DARK = rgb('652E25')
BARN_TRIM = rgb('C9B8A0')
HOUSE = rgb('6E5446')
WINDMILL = rgb('4A3A36')
HAY = rgb('B08A3E')
RAIL = rgb('4E3A30')


def ranch_strip():
    """A ranch across the grass: a red barn with its hay loft, the house
    with its windows lit, a windmill over the well, haystacks, and a split
    rail fence along the front, open where the sun sets."""
    rng = random.Random(41)
    strip = Strip()

    # The barn: a gambrel roof, the big doors braced with an X.
    u0, width = 120, 64
    middle = width // 2
    for i in range(width):
        d = abs(i - middle)
        top = 10 + d // 2 if d < 18 else 19 + (d - 18) * 3 // 2
        for y in range(top, HEIGHT):
            board = (u0 + i) % 4 == 0
            strip.dot(u0 + i, y, BARN_DARK if board else BARN)
        strip.rim(u0 + i, top)
    strip.edge(u0, 19 + (middle - 18) * 3 // 2, HEIGHT)
    strip.fill(u0 + middle - 6, 18, 12, 9, BARN_TRIM)
    strip.fill(u0 + middle - 5, 19, 10, 7, rgb('2E2220'))
    strip.fill(u0 + middle - 4, 22, 8, 4, rgb('C9A04E'))
    doors = (u0 + middle - 13, HEIGHT - 26, 26, 26)
    strip.fill(*doors, BARN_TRIM)
    strip.fill(doors[0] + 1, doors[1] + 1, doors[2] - 2, doors[3] - 1, BARN_DARK)
    for i in range(12):
        for half in (0, 13):
            strip.dot(doors[0] + half + i, doors[1] + 1 + i * 2, BARN_TRIM)
            strip.dot(doors[0] + half + i, doors[1] + 2 + i * 2, BARN_TRIM)
            strip.dot(doors[0] + half + 12 - i, doors[1] + 1 + i * 2, BARN_TRIM)
            strip.dot(doors[0] + half + 12 - i, doors[1] + 2 + i * 2, BARN_TRIM)
    strip.fill(doors[0] + 13, doors[1], 1, doors[3], BARN_TRIM)

    # The house, its porch and lit windows.
    u0, width = 236, 40
    middle = width // 2
    for i in range(width):
        top = 30 + abs(i - middle) * 2 // 3
        for y in range(top, HEIGHT):
            strip.dot(u0 + i, y, street_tools.shade(HOUSE, .82) if (HEIGHT - y) % 3 == 0 else HOUSE)
        strip.rim(u0 + i, top)
    strip.edge(u0, 30 + middle * 2 // 3, HEIGHT)
    for x in (u0 + 6, u0 + width - 12):
        strip.fill(x - 1, 45, 8, 8, TRIM)
        strip.fill(x, 46, 6, 6, LAMP)
    strip.fill(u0 + middle - 3, HEIGHT - 14, 6, 14, TRIM)
    strip.fill(u0 - 2, HEIGHT - 17, width + 4, 2, street_tools.shade(HOUSE, .7))

    # The windmill: a lattice tower, its wheel of blades and its vane.
    u0 = 452
    for y in range(14, HEIGHT):
        spread = (y - 14) // 6
        strip.dot(u0 - spread, y, WINDMILL)
        strip.dot(u0 + spread + 1, y, WINDMILL)
        if (y - 14) % 8 == 0:
            strip.fill(u0 - spread, y, spread * 2 + 2, 1, WINDMILL)
    centre = (u0, 12)
    for blade in range(12):
        angle = blade / 12 * math.tau
        for r in range(3, 10):
            strip.dot(round(centre[0] + math.cos(angle) * r), round(centre[1] + math.sin(angle) * r), WINDMILL)
    for r in range(10):
        strip.dot(centre[0] + 1 + r, centre[1], WINDMILL)
    strip.fill(centre[0] + 9, centre[1] - 3, 5, 5, WINDMILL)
    strip.dot(centre[0], centre[1] - 9, RIM)

    # Haystacks.
    for u in (52, 214, 330, 560):
        width = rng.randint(14, 20)
        for i in range(width):
            top = HEIGHT - 4 - round(10 * math.sin(math.pi * (i + .5) / width))
            for y in range(top, HEIGHT - 2):
                strip.dot(u + i, y, HAY if dithered(u + i, y, .8) else street_tools.shade(HAY, .85))
            strip.rim(u + i, top)

    # The split rail fence.
    for u in range(WIDTH):
        if sun_distance(u) < 30:
            continue
        strip.dot(u, HEIGHT - 9, RAIL)
        strip.rim(u, HEIGHT - 10)
        strip.dot(u, HEIGHT - 5, RAIL)
        if u % 16 == 0:
            strip.fill(u, HEIGHT - 12, 2, 12, RAIL)
    return strip.art


# --- The station -----------------------------------------------------------

STATION_DIRT = rgb('C9A274')
STATION_PATCH = rgb('BF986B')
STATION_PALE = rgb('D2AC7F')
CINDER = rgb('6E6058')
CINDER_LIT = rgb('9C8C80')
OIL = rgb('A88760')


def station_marks(rng, put):
    """Packed dirt by the railroad, strewn with cinders and gravel and
    stained here and there with oil."""
    for _ in range(9):
        cx, cy = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        rx, ry = rng.randint(3, 7), rng.randint(2, 3)
        for y in range(-ry, ry + 1):
            for x in range(-rx, rx + 1):
                d = (x / rx) ** 2 + (y / ry) ** 2
                if d < .5 or (d < 1 and dithered(cx + x, cy + y, 1 - d)):
                    put(cx + x, cy + y, OIL)
    pebbles(rng, put, 70, CINDER_LIT, CINDER, rgb('54483F'))
    grain(rng, put, 120, (CINDER, STATION_PALE, STATION_PATCH))


DEPOT = rgb('7A5A48')
DEPOT_TRIM = rgb('5A3E32')
FREIGHT = rgb('6A4E40')
TANK = rgb('6E4A34')
TANK_HOOP = rgb('3A2B28')
POLE = rgb('4A3830')
WIRE = rgb('5E4A40')


def station_strip():
    """A railroad station: the depot with its sign and long roof over the
    platform, its windows lit, the water tower for the engines, the freight
    shed, a semaphore by the line, and telegraph poles strung along it all,
    open where the sun sets."""
    street = street_tools.Street()
    walk = street_tools.WALK_TOP
    shade = street_tools.shade

    # The telegraph line, furthest back: poles and two sagging wires.
    poles = [u for u in range(48, 600, 44)]
    for u in poles:
        street.fill(u, 14, 1, walk - 14, POLE)
        street.fill(u - 3, 16, 7, 1, POLE)
        street.dot(u - 3, 15, DIM_RIM)
        street.dot(u + 3, 15, DIM_RIM)
    for a, b in zip(poles, poles[1:]):
        for u in range(a, b):
            sag = round(3 * math.sin(math.pi * (u - a) / (b - a)))
            street.dot(u, 16 + sag, WIRE)

    # The water tower: a tank of staves with iron hoops on stilts, its
    # spout swung up.
    u0 = 236
    street.fill(u0 + 2, 6, 20, 2, shade(TANK, .8))
    street.fill(u0, 8, 24, 14, TANK)
    for y in (11, 16, 20):
        street.fill(u0, y, 24, 1, TANK_HOOP)
    street.fill(u0 + 20, 8, 4, 14, shade(TANK, .8))
    for x in (u0 + 2, u0 + 9, u0 + 15, u0 + 21):
        street.fill(x, 22, 1, walk - 22, TANK_HOOP)
    for y in range(26, walk, 9):
        street.fill(u0 + 2, y, 20, 1, TANK_HOOP)
    for i in range(7):
        street.dot(u0 - 1 - i, 14 + i // 2, TANK_HOOP)
    street.rim(u0, 24, 8, [6, 6] + [6] * 20 + [8, 8])

    # The depot: a long building under a low roof, the platform roof out
    # in front of it on posts, the sign on it, and the platform.
    u0, width = 64, 120
    street.boardwalk(u0 - 14, u0 + width + 14)
    middle = width // 2
    profile = [24 + abs(i - middle) // 6 for i in range(width)]
    for i, top in enumerate(profile):
        for y in range(top, 31):
            street.dot(u0 + i, y, street_tools.SHINGLE if (y - top) % 3 else DEPOT_TRIM)
    street.rim(u0, width, 0, profile)
    street.clapboard(u0 + 2, 31, width - 4, walk, DEPOT)
    for x in (u0 + 12, u0 + 40, u0 + 72, u0 + 100):
        street.window(x, 44, 8, 8, x != u0 + 72)
    street.door(u0 + 26, 8, 15)
    street.door(u0 + 86, 8, 15)
    street.porch_roof(u0 - 10, width + 20, 38, DEPOT_TRIM, posts=6)
    street.sign(u0 + middle, 30, 'STATION')
    street.lantern(u0 + 56, 40)

    # The freight shed, its big door shut.
    u0, width = 338, 76
    street.boardwalk(u0 - 4, u0 + width + 4)
    street.front(u0, width, 26, FREIGHT)
    street.sign(u0 + width // 2, 30, 'FREIGHT')
    door = (u0 + 22, walk - 20, 32, 20)
    street.fill(door[0] - 1, door[1] - 1, door[2] + 2, door[3] + 1, street_tools.TRIM)
    street.fill(*door, shade(FREIGHT, .75))
    for i in range(door[3]):
        street.dot(door[0] + i * door[2] // door[3], door[1] + i, shade(FREIGHT, 1.1))
        street.dot(door[0] + door[2] - 1 - i * door[2] // door[3], door[1] + i, shade(FREIGHT, 1.1))
    street.window(u0 + 6, 44, 8, 7, True)
    street.window(u0 + width - 14, 44, 8, 7, False)

    # The semaphore by the line, its arm down: the way is clear.
    u0 = 470
    street.fill(u0, 6, 2, walk - 6, POLE)
    street.dot(u0, 6, DIM_RIM)
    for i in range(10):
        street.dot(u0 + 2 + i, 10 + i // 3, rgb('B8392C'))
        street.dot(u0 + 2 + i, 11 + i // 3, rgb('B8392C') if i < 8 else WHITE_TIP)
    street.fill(u0 - 3, 8, 3, 3, TANK_HOOP)
    street.dot(u0 - 2, 9, rgb('7EC07A'))

    # Stacks of ties waiting by the line.
    for u0, rows in ((520, 4), (552, 3)):
        for row in range(rows):
            top = walk - 3 * (row + 1)
            inset = row * 2
            street.fill(u0 + inset, top, 22 - inset * 2, 3, shade(TANK, .9))
            street.fill(u0 + inset, top, 22 - inset * 2, 1, shade(TANK, 1.2))
            street.dot(u0 + inset, top + 1, TANK_HOOP)
            street.dot(u0 + 21 - inset, top + 1, TANK_HOOP)
    return street.art


WHITE_TIP = rgb('E6DCC6')


PLACES = {
    'canyon': (canyon_strip, ground(CANYON_SAND, CANYON_PATCH, CANYON_PALE, canyon_marks), 29),
    'boot-hill': (boot_hill_strip, ground(BOOT_DIRT, BOOT_PATCH, BOOT_PALE, boot_hill_marks), 43),
    'ranch': (ranch_strip, ground(RANCH_GRASS, RANCH_PATCH, RANCH_PALE, ranch_marks), 47),
    'station': (station_strip, ground(STATION_DIRT, STATION_PATCH, STATION_PALE, station_marks), 53),
}


def main():
    preview_dir = None
    if '--preview' in sys.argv:
        preview_dir = sys.argv[sys.argv.index('--preview') + 1]
    for name, (strip, ground_art, seed) in PLACES.items():
        art, dirt = strip(), ground_art(seed)
        if preview_dir is not None:
            folder = os.path.join(preview_dir, name)
            street_tools.preview(art, folder, dirt)
            continue
        save(BACKGROUNDS, name, art)
        save(BACKGROUNDS, f'{name}-ground', dirt)


if __name__ == '__main__':
    main()
