"""Draws what moves about the arena on its own: a crow and a tumbleweed.

    python3 tool/sprites/critters.py [--preview DIR]

Writes assets/images/objects/crow.png and tumbleweed.png, their frames side
by side. Like the fighters, and unlike the props, one PNG pixel is one unit
in the game. With --preview, writes them enlarged on sand to DIR instead.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from pixels import write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'images', 'objects')
CLEAR = (0, 0, 0, 0)

CROW_COLOURS = {
    'K': (0x1E, 0x1B, 0x24, 255),  # feathers
    'k': (0x3D, 0x38, 0x4A, 255),  # the wing's sheen
    'w': (0xA8, 0xA0, 0x90, 255),  # the glint in its eye
    'b': (0x4E, 0x48, 0x52, 255),  # beak
    'm': (0x7A, 0x2E, 0x2E, 255),  # the inside of its open beak
    'f': (0x4A, 0x40, 0x38, 255),  # feet
}

# Facing right, its feet on the frame's bottom row, in the order of the
# game's poses (lib/object/crow.dart): sitting, pecking, cawing, crouched
# to jump, hopping; flying with the wings up, half up, spread to glide,
# half down and down; and flaring its wings to land.
CROW_FRAMES = [
    [
        "............",
        "........KK..",
        ".......KKwK.",
        ".......KKKbb",
        "....KKKKKK..",
        "..kKKkkKKK..",
        ".kKkkkkKK...",
        "kK..KKKK....",
        ".....f.f....",
        "....ff.ff...",
    ],
    [
        "............",
        "............",
        "............",
        ".kK.........",
        "..kKKKK.....",
        "...kkKKKKK..",
        "....KKKKKKK.",
        ".....KKK.KwK",
        ".....f.f..Kb",
        "....ff.ff..b",
    ],
    [
        "..........b.",
        "........KKb.",
        ".......KKwm.",
        ".......KKKbb",
        "....KKKKKK..",
        "..kKKkkKKK..",
        ".kKkkkkKK...",
        "kK..KKKK....",
        ".....f.f....",
        "....ff.ff...",
    ],
    [
        "............",
        "............",
        "........KK..",
        ".......KKwK.",
        ".......KKKbb",
        "...KKKKKKK..",
        ".kKkkkkKKK..",
        "kKKkkkKKK...",
        "....fKKf....",
        "...ff..ff...",
    ],
    [
        "............",
        "...kk...KK..",
        "....kk.KKwK.",
        ".....kKKKKbb",
        "...KKKKKKK..",
        ".kKKkkKKK...",
        "kK..KKKK....",
        ".....ff.....",
        "............",
        "............",
    ],
    [
        ".kk.........",
        ".kkk........",
        "..kkk.......",
        "...kkKK.KK..",
        "kKKKKKKKKwbb",
        "kkKKKKKKKK..",
        "...KKKKK....",
        "............",
        "............",
        "............",
    ],
    [
        "............",
        "............",
        "kkkk........",
        ".kkkkKK.KK..",
        "kKKKKKKKKwbb",
        "kkKKKKKKKK..",
        "...KKKKK....",
        "............",
        "............",
        "............",
    ],
    [
        "............",
        "............",
        "............",
        "........KK..",
        "kKKKKKKKKwbb",
        "kkkkkkkKKK..",
        ".kkkkkKKK...",
        "..kkk.......",
        "............",
        "............",
    ],
    [
        "............",
        "............",
        "............",
        "........KK..",
        "kKKKKKKKKwbb",
        "kkKKkkKKKK..",
        "...kkkKKK...",
        "...kkkk.....",
        "....kk......",
        "............",
    ],
    [
        "............",
        "............",
        "............",
        "........KK..",
        "kKKKKKKKKwbb",
        "kkKKKkKKKK..",
        "...KkkkKK...",
        "....kkkk....",
        ".....kkk....",
        "......k.....",
    ],
    [
        ".kk.........",
        "..kk....KK..",
        "...kk..KKwK.",
        "....kKKKKKbb",
        "..kKKKKKKK..",
        ".kKKKKKK....",
        "kK....ff....",
        ".......ff...",
        "............",
        "............",
    ],
]

WEED_SIZE = 15
WEED_DARK = (0x5A, 0x3E, 0x1A, 255)
WEED = (0x8A, 0x62, 0x2E, 255)
WEED_LIGHT = (0xBE, 0x96, 0x52, 255)


def crow():
    """The crow's frames, side by side."""
    return [
        [CROW_COLOURS.get(pixel, CLEAR) for frame in CROW_FRAMES for pixel in frame[y]]
        for y in range(len(CROW_FRAMES[0]))
    ]


def tumbleweed():
    """A ball of tangled dry twigs: loops of twig at random around the
    middle, darker behind and lit from the top left in front. Its frames
    are the ball turned a quarter at a time, so it rolls with every pixel
    whole."""
    rng = random.Random(3)
    art = [[CLEAR] * WEED_SIZE for _ in range(WEED_SIZE)]
    middle = (WEED_SIZE - 1) / 2
    for _ in range(6):
        radius_x, radius_y = rng.uniform(3.5, 7), rng.uniform(2.5, 6.5)
        tilt = rng.uniform(0, math.pi)
        shift_x, shift_y = rng.uniform(-1.5, 1.5), rng.uniform(-1.5, 1.5)
        for step in range(90):
            t = step / 90 * 2 * math.pi
            x = radius_x * math.cos(t)
            y = radius_y * math.sin(t)
            px = round(middle + shift_x + x * math.cos(tilt) - y * math.sin(tilt))
            py = round(middle + shift_y + x * math.sin(tilt) + y * math.cos(tilt))
            if not (0 <= px < WEED_SIZE and 0 <= py < WEED_SIZE):
                continue
            if math.hypot(px - middle, py - middle) > middle + .3:
                continue
            front = math.sin(t) > 0
            lit = px + py < WEED_SIZE * .6 and step % 3 == 0
            colour = (WEED_LIGHT if lit else WEED) if front else WEED_DARK
            if art[py][px] in (CLEAR, WEED_DARK) or front:
                art[py][px] = colour

    def turned(image):
        return [list(row) for row in zip(*image[::-1])]

    frames = [art]
    for _ in range(3):
        frames.append(turned(frames[-1]))
    return [sum((frame[y] for frame in frames), []) for y in range(WEED_SIZE)]


def preview(image, zoom=8, background=(214, 170, 92, 255)):
    out = []
    for row in image:
        line = []
        for pixel in row:
            line += [pixel if pixel[3] else background] * zoom
        out += [list(line) for _ in range(zoom)]
    return out


def main():
    images = {'crow': crow(), 'tumbleweed': tumbleweed()}
    if '--preview' in sys.argv:
        directory = sys.argv[sys.argv.index('--preview') + 1]
        os.makedirs(directory, exist_ok=True)
        for name, image in images.items():
            write_png(os.path.join(directory, f'{name}.png'), preview(image))
        return
    for name, image in images.items():
        write_png(os.path.join(OUT, f'{name}.png'), image)


if __name__ == '__main__':
    main()
