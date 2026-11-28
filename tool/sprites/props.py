"""Draws the props and ground details from text art.

    python3 tool/sprites/props.py [--preview DIR]

Writes assets/images/objects/<name>.png. Like the cactus and the tree, each
art pixel is 4 PNG pixels, the game draws them at half size, and they have
no outline: two or three flat shades per material, lit from the left, and a
faint shadow where they touch the ground. With --preview, writes them
enlarged on sand next to the cactus and the tree instead.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from pixels import read_png, write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'images', 'objects')
SCALE = 4

# Colours, most of them taken from the tree and the cactus.
PALETTE = {
    # Wood, as the tree's.
    'L': (0xB0, 0x6E, 0x22, 255),
    'D': (0x7B, 0x47, 0x0C, 255),
    'W': (0xC9, 0x8A, 0x3E, 255),   # sunlit plank
    'H': (0x4E, 0x2C, 0x08, 255),   # iron hoops, shadowed wood
    # Stone.
    'R': (0xA8, 0x97, 0x7E, 255),
    'r': (0x84, 0x74, 0x60, 255),
    'q': (0x5F, 0x52, 0x44, 255),
    # Bone.
    'B': (0xEE, 0xE4, 0xCF, 255),
    'b': (0xC2, 0xB3, 0x96, 255),
    # Dark ground: cracks, holes.
    'c': (0x9C, 0x6A, 0x26, 255),
    # The shadow where a prop meets the ground, as faint as the cactus's.
    '_': (0, 0, 0, 58),
}

PROPS = {
    # Low cover. Lit from the left, hoops at the top, middle and bottom.
    'barrel': [
        "..HHHHHH..",
        ".HWWWLLDH.",
        ".HHHHHHHH.",
        "HWLLLLLDDH",
        "HWLLLLLDDH",
        "HHHHHHHHHH",
        "HWLLLLLDDH",
        "HWLLLLLDDH",
        "HWLLLLLDDH",
        ".HHHHHHHH.",
        ".HWLLLDDH.",
        "._________",
    ],
    # Two crates, a small one on a big one, with braces across their faces.
    'crates': [
        "..HHHHHHHH....",
        "..HWWWWWLH....",
        "..HWHLLHLH....",
        "..HWLHHLLH....",
        "..HWHLLHLH....",
        "HHHHHHHHHHHHH.",
        "HWWWWWWWWWLLH.",
        "HWHLLLLLLLHLH.",
        "HWLHLLLLLHLLH.",
        "HWLLHLLLHLLLH.",
        "HWLLLHHHLLLLH.",
        "HWLLHLLLHLLLH.",
        "HWLHLLLLLHLLH.",
        "HHHHHHHHHHHHH.",
        "_____________.",
    ],
    # A boulder, light on its top and left.
    'rock': [
        "......RRRR......",
        "....RRRRRRrr....",
        "..RRRRRRRrrrrr..",
        ".RRRRRRRrrrrrrq.",
        "RRRRRRrrrrrrrqqq",
        "RRRRrrrrrrrqqqqq",
        "rrrrrrrrrqqqqqqq",
        ".rrrrrqqqqqqqqq.",
        "________________",
    ],
}

# Flat things on the ground: no shadow and nobody bumps into them.
DECALS = {
    'stones': [
        "..R.......",
        ".Rr....R..",
        "......Rrq.",
        "...r......",
        "Rq....r...",
    ],
    'skull': [
        "b........b",
        ".bb....bb.",
        "..bBBBBb..",
        "..BcBBcB..",
        "...BBBB...",
        "...bBBb...",
        "....bb....",
    ],
    'cracks': [
        "c.........",
        ".c....c...",
        ".cc..c....",
        "...cc.....",
        "....c..cc.",
        "....cc...c",
        "......c...",
    ],
}


def to_image(art):
    rows = []
    for line in art:
        row = []
        for letter in line:
            pixel = (0, 0, 0, 0) if letter == '.' else PALETTE[letter]
            row += [pixel] * SCALE
        rows += [list(row) for _ in range(SCALE)]
    return rows


def preview(images, background=(214, 170, 92, 255), zoom=2, gap=24):
    """Puts images side by side, bottoms lined up, enlarged on sand."""
    height = max(len(image) for image in images) * zoom + gap
    width = sum(len(image[0]) * zoom + gap for image in images) + gap
    out = [[background] * width for _ in range(height)]
    x0 = gap
    for image in images:
        top = height - gap // 2 - len(image) * zoom
        for y, row in enumerate(image):
            for x, pixel in enumerate(row):
                if pixel[3] == 0:
                    continue
                a = pixel[3] / 255
                for dy in range(zoom):
                    for dx in range(zoom):
                        under = out[top + y * zoom + dy][x0 + x * zoom + dx]
                        out[top + y * zoom + dy][x0 + x * zoom + dx] = tuple(
                            round(p * a + u * (1 - a)) for p, u in zip(pixel[:3], under[:3])) + (255,)
        x0 += len(image[0]) * zoom + gap
    return out


def main():
    images = {name: to_image(art) for name, art in {**PROPS, **DECALS}.items()}
    if '--preview' in sys.argv:
        directory = sys.argv[sys.argv.index('--preview') + 1]
        os.makedirs(directory, exist_ok=True)
        existing = [read_png(os.path.join(OUT, f'{name}.png'))[2] for name in ('cactus', 'tree')]
        write_png(os.path.join(directory, 'props.png'),
                  preview(existing + list(images.values())))
        return
    for name, image in images.items():
        write_png(os.path.join(OUT, f'{name}.png'), image)


if __name__ == '__main__':
    main()
