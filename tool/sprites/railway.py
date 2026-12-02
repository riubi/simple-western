"""Draws what runs on rails and the rails themselves: the station's train,
its crossing signal and the railroad.

    python3 tool/sprites/railway.py [--preview DIR]

Writes, into assets/images/objects/, the train's locomotive, tender, coach
and boxcar, each facing right and, under that, left; and the crossing
signal. Like the props, each art pixel is 4 PNG pixels, drawn
at half size, and they are lit from the left.

Writes, into assets/images/backgrounds/, rails.png: a stretch of the
railroad across the arena, which repeats along it. Like the ground, each
art pixel is 2 PNG pixels, drawn at its own size.

With --preview, writes into DIR instead, to look at: railway.png, all of it
on the station's ground.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from backdrop import BACKGROUNDS, CLEAR, rgb, save  # noqa: E402
from pixels import write_png  # noqa: E402
from town import (  # noqa: E402
    DARK_PANE, GROUND_SHADOW, IRON, IRON_LIT, LAMP, LAMP_EDGE, PANE_SHEEN, Prop, WOOD, WOOD_DARK,
    WOOD_LIT, WOOD_SHADE, save_prop)

# The engine's iron, its brass and its red.
BLACK = rgb('2C2729')
BLACK_LIT = rgb('4A4246')
BLACK_SHINE = rgb('6E6468')
BRASS = rgb('D8A945')
BRASS_SHADE = rgb('9C7428')
RED = rgb('A8392C')
RED_LIT = rgb('C9513B')
RED_SHADE = rgb('7C2A22')
COAL = rgb('1E1A1C')
COAL_LIT = rgb('55504E')
STEEL = rgb('8E8A86')
STEEL_LIT = rgb('BDB8B0')

# The coach's green and the boxcar's brown.
GREEN = rgb('3F5E46')
GREEN_LIT = rgb('557A5C')
GREEN_SHADE = rgb('2E4634')
ROOF = rgb('3A3034')
ROOF_LIT = rgb('564A4C')
BOX = rgb('8C4A2C')
BOX_LIT = rgb('A65E38')
BOX_SHADE = rgb('6A3620')

# The crossbuck's paint.
WHITE = rgb('EEE4CF')
WHITE_SHADE = rgb('B9AE98')
SIGNAL_LAMP = rgb('5A1E1A')


def wheel(prop, cx, cy, radius, rim=BLACK, spokes=BLACK_LIT, hub=BLACK_SHINE, centre=None):
    """An iron wheel seen from the side: its rim, spokes between it and the
    hub, and on a driving wheel a coloured [centre] round the hub."""
    for y in range(prop.height):
        for x in range(prop.width):
            d = math.hypot(x - cx, y - cy)
            if d > radius + .3:
                continue
            if d >= radius - 1:
                colour = rim
            elif centre is not None and d < radius / 2:
                colour = centre
            elif radius >= 3 and (round(x - cx) == 0 or round(y - cy) == 0 or
                                  abs(abs(x - cx) - abs(y - cy)) < .6):
                colour = spokes
            else:
                colour = rim if radius < 3 else COAL
            prop.dot(x, y, colour)
    prop.dot(round(cx - .5), round(cy - .5), hub)


def truck(prop, centre, y):
    """A car's truck: two small wheels under a frame."""
    prop.fill(centre - 5, y - 2, 11, 1, BLACK_LIT)
    wheel(prop, centre - 3, y + .5, 2)
    wheel(prop, centre + 3, y + .5, 2)


def locomotive():
    """A steam locomotive facing right: the cab at the back, red with a
    lit window, the black boiler with brass bands and dome, the diamond
    stack, the headlamp, the cowcatcher, and the driving wheels with their
    rod."""
    prop = Prop(38, 21)
    # The cab and its roof.
    prop.fill(1, 2, 12, 1, BLACK)
    prop.fill(1, 3, 12, 1, BLACK_LIT)
    prop.fill(2, 4, 10, 10, RED)
    prop.fill(2, 4, 1, 10, RED_LIT)
    prop.fill(11, 4, 1, 10, RED_SHADE)
    prop.fill(4, 5, 5, 4, BLACK)
    prop.fill(5, 6, 3, 2, LAMP)
    prop.dot(5, 6, rgb('FFF3C8'))
    prop.fill(2, 13, 10, 1, RED_SHADE)
    # The boiler, lit along its top.
    for x in range(12, 33):
        prop.dot(x, 7, BLACK_SHINE)
        prop.dot(x, 8, BLACK_LIT)
        prop.fill(x, 9, 1, 5, BLACK)
        prop.dot(x, 14, COAL)
    for x in (16, 23, 30):
        prop.fill(x, 7, 1, 7, BRASS)
        prop.dot(x, 13, BRASS_SHADE)
    prop.fill(33, 7, 1, 7, BLACK_LIT)
    # The steam dome and the sand dome.
    prop.fill(20, 4, 4, 3, BRASS)
    prop.fill(21, 3, 2, 1, BRASS)
    prop.fill(23, 4, 1, 3, BRASS_SHADE)
    prop.fill(13, 5, 2, 2, BLACK_LIT)
    # The diamond stack.
    prop.fill(26, 0, 7, 1, BLACK_LIT)
    prop.fill(26, 1, 7, 1, BLACK)
    prop.fill(27, 2, 5, 1, BLACK)
    prop.fill(28, 3, 3, 4, BLACK)
    prop.fill(28, 3, 1, 4, BLACK_LIT)
    prop.dot(26, 0, BLACK_SHINE)
    # The headlamp.
    prop.fill(33, 4, 3, 3, BLACK)
    prop.fill(35, 5, 1, 1, LAMP)
    prop.dot(36, 5, LAMP_EDGE)
    # The running board, the cylinder and the cowcatcher.
    prop.fill(2, 14, 33, 1, BLACK_LIT)
    prop.fill(28, 15, 5, 2, BLACK)
    prop.fill(28, 15, 5, 1, BLACK_LIT)
    for i in range(5):
        prop.fill(33 + i, 15 + i, 1, 4 - i, RED if i % 2 == 0 else RED_SHADE)
    prop.fill(33, 15, 1, 5, RED_LIT)
    # The wheels, over the frame: two big drivers, red at the middle, and a
    # leading wheel, the rod between the drivers.
    wheel(prop, 9.5, 15.5, 4.5, centre=RED)
    wheel(prop, 19.5, 15.5, 4.5, centre=RED)
    wheel(prop, 28.5, 17.5, 2.5)
    for x in range(9, 21):
        prop.dot(x, 16, STEEL)
    prop.dot(9, 16, STEEL_LIT)
    prop.dot(20, 16, STEEL_LIT)
    prop.shadow(2, 35)
    return prop.art


def tender():
    """The tender behind the locomotive: black, heaped with coal."""
    prop = Prop(22, 14)
    for x in range(2, 20):
        top = 1 + round(abs(x - 10) / 4)
        for y in range(top, 4):
            prop.dot(x, y, COAL_LIT if (x * 3 + y) % 5 == 0 else COAL)
    prop.fill(1, 3, 20, 1, BLACK_SHINE)
    prop.fill(1, 4, 20, 6, BLACK)
    prop.fill(1, 4, 1, 6, BLACK_LIT)
    prop.fill(1, 6, 20, 1, BRASS_SHADE)
    prop.fill(1, 9, 20, 1, COAL)
    truck(prop, 6, 11)
    truck(prop, 16, 11)
    prop.shadow(1, 20)
    return prop.art


def coach():
    """A passenger coach: a clerestory roof, green sides with a row of lit
    windows, and a platform at each end."""
    prop = Prop(34, 17)
    prop.fill(3, 0, 28, 1, ROOF_LIT)
    prop.fill(3, 1, 28, 1, ROOF)
    prop.fill(1, 2, 32, 1, ROOF_LIT)
    prop.fill(1, 3, 32, 1, ROOF)
    prop.fill(2, 4, 30, 8, GREEN)
    prop.fill(2, 4, 1, 8, GREEN_LIT)
    prop.fill(31, 4, 1, 8, GREEN_SHADE)
    prop.fill(2, 11, 30, 1, GREEN_SHADE)
    prop.fill(2, 5, 30, 1, BRASS_SHADE)
    for x in range(4, 30, 5):
        prop.fill(x, 6, 3, 3, LAMP)
        prop.dot(x, 6, rgb('FFF3C8'))
        prop.dot(x + 2, 8, LAMP_EDGE)
    # The platforms' railings.
    for x in (0, 33):
        prop.fill(x, 6, 1, 6, BLACK_LIT)
    prop.fill(0, 12, 34, 1, BLACK)
    truck(prop, 8, 14)
    truck(prop, 26, 14)
    prop.shadow(1, 32)
    return prop.art


def boxcar():
    """A boxcar: brown planks, a sliding door with its bracing, a catwalk on
    the roof."""
    prop = Prop(34, 17)
    prop.fill(1, 1, 32, 1, ROOF_LIT)
    prop.fill(1, 2, 32, 1, ROOF)
    prop.fill(12, 0, 10, 1, WOOD_DARK)
    for x in range(1, 33):
        colour = BOX_SHADE if x % 4 == 0 else BOX
        if x == 1:
            colour = BOX_LIT
        prop.fill(x, 3, 1, 9, colour)
    prop.fill(32, 3, 1, 9, BOX_SHADE)
    # The door, braced with an X.
    prop.fill(13, 4, 8, 8, BOX_SHADE)
    for i in range(8):
        prop.dot(13 + i, 4 + i, BOX_LIT)
        prop.dot(20 - i, 4 + i, BOX_LIT)
    prop.fill(12, 4, 1, 8, BLACK_LIT)
    prop.fill(21, 4, 1, 8, BLACK_LIT)
    prop.fill(11, 3, 12, 1, BLACK_LIT)
    prop.fill(0, 12, 34, 1, BLACK)
    truck(prop, 8, 14)
    truck(prop, 26, 14)
    prop.shadow(1, 32)
    return prop.art


def crossing():
    """A crossing signal: a crossbuck over a post with two lamps, dark
    until a train comes."""
    prop = Prop(8, 17)
    for i in range(6):
        prop.dot(1 + i, i, WHITE)
        prop.dot(6 - i, i, WHITE)
        prop.dot(1 + i, i + 1, WHITE_SHADE)
        prop.dot(6 - i, i + 1, WHITE_SHADE)
    prop.fill(3, 6, 2, 10, WHITE_SHADE)
    prop.fill(3, 6, 1, 10, WHITE)
    for y in (9, 12):
        prop.fill(3, y, 2, 1, BLACK)
    prop.fill(0, 7, 8, 1, BLACK)
    for x in (0, 5):
        prop.fill(x, 7, 3, 3, BLACK)
        prop.dot(x + 1, 8, SIGNAL_LAMP)
    prop.fill(2, 15, 4, 1, BLACK_LIT)
    prop.shadow(1, 6)
    return prop.art


def facing_both_ways(art):
    """The art facing right and, under it, the same facing left."""
    return art + [row[::-1] for row in art]


# --- The rails -------------------------------------------------------------

BALLAST = rgb('8E7E6C')
BALLAST_LIT = rgb('A89886')
BALLAST_DARK = rgb('6E6052')
TIE = rgb('5C3A22')
TIE_LIT = rgb('7A5030')
RAIL = rgb('5E5A58')
RAIL_LIT = rgb('C8C2BA')


def railroad():
    """A stretch of the railroad seen from above at a slant: ties across a
    bed of ballast, a far rail and a near one, glinting along the top.
    Repeats along the way it runs, as the arena's ground does."""
    width, height = 16, 10
    art = [[CLEAR] * width for _ in range(height)]
    for y in range(1, height):
        for x in range(width):
            art[y][x] = BALLAST_LIT if (x * 7 + y * 3) % 11 == 0 else (
                BALLAST_DARK if (x * 5 + y) % 9 == 0 else BALLAST)
    for x in (2, 3, 10, 11):
        for y in range(2, 9):
            art[y][x] = TIE_LIT if x in (2, 10) else TIE
    for y, lit in ((3, RAIL_LIT), (4, RAIL), (7, RAIL_LIT), (8, RAIL)):
        for x in range(width):
            art[y][x] = lit
    return art


# --- Previews --------------------------------------------------------------


def preview(props, rails, folder):
    """The props side by side over the railroad, on gravel, four times as
    big."""
    gap = 6
    width = sum(len(art[0]) + gap for art in props.values()) + gap
    height = max(len(art) for art in props.values()) + gap * 2 + len(rails)
    out = [[BALLAST_DARK if (x + y) % 7 == 0 else rgb('C2A27A') for x in range(width)]
           for y in range(height)]
    for y, row in enumerate(rails):
        for x in range(width):
            pixel = row[x % len(row)]
            if pixel[3]:
                out[height - len(rails) + y][x] = pixel
    x0 = gap
    for art in props.values():
        top = height - len(rails) - len(art) + 2
        for y, row in enumerate(art):
            for x, pixel in enumerate(row):
                a = pixel[3] / 255
                under = out[top + y][x0 + x]
                out[top + y][x0 + x] = tuple(
                    round(p * a + u * (1 - a)) for p, u in zip(pixel[:3], under[:3])) + (255,)
        x0 += len(art[0]) + gap
    os.makedirs(folder, exist_ok=True)
    write_png(os.path.join(folder, 'railway.png'),
              [[p for p in row for _ in range(4)] for row in out for _ in range(4)])


def main():
    props = {
        'locomotive': facing_both_ways(locomotive()),
        'tender': facing_both_ways(tender()),
        'coach': facing_both_ways(coach()),
        'boxcar': facing_both_ways(boxcar()),
        'crossing': crossing(),
    }
    rails = railroad()
    if '--preview' in sys.argv:
        folder = sys.argv[sys.argv.index('--preview') + 1]
        preview({name: art[:len(art) // 2] if name in ('locomotive', 'tender', 'coach', 'boxcar') else art
                 for name, art in props.items()} | {'locomotive-left': props['locomotive'][21:]},
                rails, folder)
        return
    for name, art in props.items():
        save_prop(name, art)
    save(BACKGROUNDS, 'rails', rails)


if __name__ == '__main__':
    main()
