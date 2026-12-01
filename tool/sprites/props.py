"""Draws the props and ground details from text art.

    python3 tool/sprites/props.py [--preview DIR]

Writes assets/images/objects/<name>.png, and dynamite.png, a stick of
dynamite turning over in eight frames side by side. Like the cactus and the
tree, each art pixel is 4 PNG pixels, the game draws them at half size, and
they have no outline: two or three flat shades per material, lit from the
left, and a faint shadow where they touch the ground. With --preview, writes them
enlarged on sand next to the cactus and the tree instead.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from compose import sheet  # noqa: E402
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
    # Bullet holes in wood.
    'o': (0x2A, 0x17, 0x06, 255),
    # Cactus, as cactus.png, and its pale flesh where it is shot through.
    'G': (0x57, 0x73, 0x13, 255),
    'g': (0x79, 0x9A, 0x28, 255),
    'Y': (0x95, 0xA9, 0x38, 255),
    'p': (0xD2, 0xD6, 0x8C, 255),
    # A powder barrel's red paint, lit from the left, and the bone-pale
    # cross that warns it blows up.
    'F': (0xD8, 0x55, 0x3E, 255),
    'E': (0xB8, 0x2E, 0x24, 255),
    'e': (0x7E, 0x1C, 0x16, 255),
    # Soot a blast leaves on the ground, thicker in the middle.
    's': (0x24, 0x18, 0x0E, 90),
    'S': (0x1A, 0x10, 0x08, 150),
    # Water in a trough, the sky on it.
    '~': (0x9F, 0xC4, 0xC8, 255),
    'v': (0x6B, 0x96, 0xA3, 255),
    # The shadow where a prop meets the ground, as faint as the cactus's.
    '_': (0, 0, 0, 58),
    # A stick of dynamite's fuse.
    'f': (0xE6, 0xD6, 0xB0, 255),
    # Straw in a hay bale, lit from the left, and the twine round it.
    'A': (0xE8, 0xC8, 0x72, 255),
    'a': (0xD2, 0xAE, 0x58, 255),
    'z': (0xA8, 0x84, 0x3A, 255),
    't': (0x6E, 0x4A, 0x22, 255),
    # Moss on an old headstone.
    'm': (0x7E, 0x86, 0x52, 255),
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
    # The barrel full of powder: painted red, with a cross that warns it
    # blows up.
    'powder-barrel': [
        "..HHHHHH..",
        ".HWWWLLDH.",
        ".HHHHHHHH.",
        "HFEEEEEeeH",
        "HFEEEEEeeH",
        "HHHHHHHHHH",
        "HFEBEBEeeH",
        "HFEEBEEeeH",
        "HFEBEBEeeH",
        ".HHHHHHHH.",
        ".HFEEEeeH.",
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
    # A stone horse trough full of water, for the town: low cover that
    # bullets don't break.
    'trough': [
        ".RRRRRRRRRRRRRRr.",
        "Rr~~~~~~~~~~~~vrq",
        "Rr~~~~~~~~~vvvvrq",
        "RRRRRRRRRRRRRRRrq",
        "Rrrrrqrrrrrrqrrrq",
        "Rrrrrqrrrrrrqrrrq",
        "qqqqqqqqqqqqqqqqq",
        "Rrrqrrrrrrqrrrrrq",
        "Rrrqrrrrrrqrrrrqq",
        "_________________",
    ],
    # The town well: a stone ring under a little plank roof, with a bucket
    # on a rope.
    'well': [
        ".....HHHHH.....",
        "...HHWWWLLHH...",
        ".HHWWWWLLLLDHH.",
        "HWWWWWLLLLLDDDH",
        "HHHHHHHHHHHHHHH",
        ".LH.........DH.",
        ".LH....D....DH.",
        ".LH....D....DH.",
        ".LH...HHH...DH.",
        ".LH...WLH...DH.",
        ".LH...HHH...DH.",
        ".LH.........DH.",
        ".RRRRRRRRRRRRr.",
        "RRqoooooooooqrq",
        "RRRRRRRRRRRRRrq",
        "Rrrrqrrrrrqrrrq",
        "Rrrrqrrrrrqrrrq",
        "qqqqqqqqqqqqqqq",
        "Rrqrrrrrqrrrrrq",
        "Rrqrrrrrqrrrrqq",
        "_______________",
    ],
    # A headstone on Boot Hill: a slab rounded at the top, a cross cut in
    # it, moss creeping up from the ground. Bullets only chip it.
    'tombstone': [
        "...RRRRr...",
        ".RRRRRRrrr.",
        "RRRRRqRRrrq",
        "RRRRqqqRrrq",
        "RRRRRqRRrrq",
        "RRRRRqRRrrq",
        "RRRRRRRrrrq",
        "RRRRRRrrrrq",
        "RRmRRrrrrqq",
        "RmmRrrrmrqq",
        "qqqqqqqqqqq",
        "___________",
    ],
    # A coffin stood on end, waiting for its owner, a cross on its lid.
    'coffin': [
        "..HHHHH..",
        ".HWWLLLH.",
        "HWWLLLLDH",
        "HWLLHLLDH",
        "HWLHHHLDH",
        "HWLLHLLDH",
        "HWLLHLLDH",
        ".HWLLLDH.",
        ".HWLLLDH.",
        ".HWLLLDH.",
        ".HWLLLDH.",
        "..HWLDH..",
        "..HWLDH..",
        "..HHHHH..",
        "_________",
    ],
    # A bale of hay tied with twine, as on the ranch.
    'hay': [
        ".AAAAAAAAAAAAa.",
        "AAAAAaAAAAaAaaz",
        "AaAAtAAaAtAAaaz",
        "AAAAtAAAAtAaazz",
        "AAaAtAAAatAAazz",
        "AAAAtAaAAtAaazz",
        "aAAAtAAAAtAazzz",
        "aaaataaaatazzzz",
        ".azztzzzztzzzz.",
        "_______________",
    ],
    # A wooden cross over an old grave, outside the arena.
    'cross': [
        "..HH...",
        "..WL...",
        "HHWLHH.",
        "WWWLLD.",
        "..WL...",
        "..WL...",
        "..WL...",
        "..WD...",
        "._____.",
    ],
}

# Props after a few bullets, drawn on the same grid as the whole ones so
# they can take their place.
DAMAGED = {
    # The lid's edge shot off, holes with splinters, a hoop snapped.
    'barrel-hit': [
        "..HHH.....",
        ".HWWWH.DH.",
        ".HHHHHHHH.",
        "HWLLoWLDDH",
        "HWLLLLLDDH",
        "HHHHHHH.HH",
        "HWLHLLLDDH",
        "HWLHLLoWDH",
        "HWLLLLLDDH",
        ".HHHHHHHH.",
        ".HWLLLDDH.",
        "._________",
    ],
    # The same, with bare wood round the holes in the paint.
    'powder-barrel-hit': [
        "..HHH.....",
        ".HWWWH.DH.",
        ".HHHHHHHH.",
        "HFEEoWEeeH",
        "HFEEEEEeeH",
        "HHHHHHH.HH",
        "HFEBEBEeeH",
        "HFEEBEoWeH",
        "HFEBEBEeeH",
        ".HHHHHHHH.",
        ".HFEEEeeH.",
        "._________",
    ],
    # The small crate smashed down to its bottom boards, holes in the big
    # one.
    'crates-hit': [
        "..............",
        "..............",
        "..H..H.HH.....",
        "..HWLH.LLH....",
        "..HWHLLHLH....",
        "HHHHHHHHHHHHH.",
        "HWWWWWWWWWLLH.",
        "HWHLLLLLLLHLH.",
        "HWLHLoWLLHLLH.",
        "HWLLHLLLHLLLH.",
        "HWLLLHHHLLLLH.",
        "HWLLHLLLHLoWH.",
        "HWLHLLLLLHLLH.",
        "HHHHHHHHHHHHH.",
        "_____________.",
    ],
    # The lid split and shot through.
    'coffin-hit': [
        "..HHH.H..",
        ".HWW.LLH.",
        "HWWLLoWDH",
        "HWLLHLLDH",
        "HWLHH.LDH",
        "HWLLHLLDH",
        "HWoWHLLDH",
        ".HWLLLDH.",
        ".HWLL.DH.",
        ".HWLLLDH.",
        ".HWLoWDH.",
        "..HWLDH..",
        "..HWLDH..",
        "..HHHHH..",
        "_________",
    ],
    # Straw torn out of the top and the side, a tie snapped.
    'hay-hit': [
        "....A..AA..a...",
        ".AAAA.AAAAaA.a.",
        "AaAAtAAa.tAAaaz",
        "AAAA.AAAAtAa.zz",
        "AAaAAAAAatAAazz",
        "AAAA.AaAAtAa..z",
        "aAAAtAAAAtAazzz",
        "aaaataaaatazzzz",
        ".azztzzzztzzzz.",
        "_______________",
    ],
}

# What is left of a prop once it breaks, lying flat: players walk over it.
WRECKS = {
    # Staves spilled around the barrel's bottom and a hoop.
    'barrel-wreck': [
        ".....HHHH.......",
        "..WL.HLLDH...W..",
        ".WLLDHHHHH..WLD.",
        "....HWLLLDH.....",
        "HWD.HHHHHHH.WLLD",
        ".__._______.____",
    ],
    # Charred staves flung around the powder barrel's burnt bottom.
    'powder-barrel-wreck': [
        ".....HHHH.......",
        "..Fe.HooeH...E..",
        ".FEeDHHHHH..Feo.",
        "....HoEoeoH.....",
        "HEe.HHHHHHH.FEeH",
        ".__._______.____",
    ],
    # The big crate's bottom boards and loose planks.
    'crates-wreck': [
        "......H.......H.",
        ".WL..HWH...HWLH.",
        "HHHHHHHHHHHH.H..",
        "HWLLHLLLHLLHWWLD",
        "HHHHHHHHHHHH....",
        "____________.___",
    ],
    # The coffin's boards scattered, its lid face down.
    'coffin-wreck': [
        "....HHHHHHHH....",
        ".WL.HWLLLLDH..W.",
        "....HHHHHHHH.WLD",
        "HWD..........H..",
        ".WLLDH...HWLLD..",
        "._____.._______.",
    ],
    # Straw spread over the ground, a loop of twine in it.
    'hay-wreck': [
        "..a...A....a....",
        ".AaA.zAAa.AaAz..",
        "aAAzAAtttAAaAAa.",
        ".zAaAtAAAtzAAzAa",
        "..a.zAaAzaA.za..",
        ".______________.",
    ],
    # A stump, pale where it broke, and the top lying beside it.
    'cactus-wreck': [
        "......p.............",
        ".....pYp............",
        ".....YgG...pGgYgGgG.",
        ".....YgG..pYgYYgYYG.",
        ".....gGG...GGGGGGG..",
        "....______._______..",
    ],
}

# Flat things on the ground: no shadow and nobody bumps into them.
DECALS = {
    # Where a powder barrel blew up: soot splashed out from the middle.
    'scorch': [
        ".......s...s..ss..s.....",
        "...s..ssSSsSSSSs.s...s..",
        ".s..sSSSSSSSSSSSSSs.s...",
        "..sSSSSSSSSSSSSSSSSSss..",
        "ssSSSSSSSSSSSSSSSSSSSSs.",
        ".sSSSSSSSSSSSSSSSSSSSss.",
        "..ssSSSSSSSSSSSSSSSSs.s.",
        ".s..sSSSSSsSSSSSSs.s....",
        "......s.s..s..s.........",
    ],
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


# A stick of dynamite, red paper lit from above, its fuse at one end:
# lying across, and turned an eighth further over in each next frame, as it
# tumbles through the air thrown right. The last four are the first four
# upside down.
DYNAMITE_QUARTER = [
    [
        "........",
        "........",
        "......f.",
        ".FFFFFf.",
        ".eeeee..",
        "........",
        "........",
        "........",
    ],
    [
        "........",
        ".F......",
        ".eF.....",
        "..eF....",
        "...eF...",
        "....eF..",
        ".....ef.",
        "......f.",
    ],
    [
        "........",
        "...eF...",
        "...eF...",
        "...eF...",
        "...eF...",
        "...eF...",
        "....f...",
        ".....f..",
    ],
    [
        "........",
        "......e.",
        ".....eF.",
        "....eF..",
        "...eF...",
        "..eF....",
        ".fF.....",
        "f.......",
    ],
]


def dynamite():
    frames = DYNAMITE_QUARTER + [[line[::-1] for line in frame[::-1]]
                                 for frame in DYNAMITE_QUARTER]
    return sheet([to_image(frame) for frame in frames])


def to_image(art):
    rows = []
    for line in art:
        row = []
        for letter in line:
            pixel = (0, 0, 0, 0) if letter == '.' else PALETTE[letter]
            row += [pixel] * SCALE
        rows += [list(row) for _ in range(SCALE)]
    return rows


def damaged_cactus():
    """The cactus with its right arm shot off and two holes, drawn by
    changing cactus.png's 4-pixel blocks, so it keeps the cactus's size and
    its faint shadow."""
    width, height, image = read_png(os.path.join(OUT, 'cactus.png'))
    image = [list(row) for row in image]

    def fill(column, row, pixel):
        for y in range(row * SCALE, min((row + 1) * SCALE, height)):
            for x in range(column * SCALE, (column + 1) * SCALE):
                image[y][x] = pixel

    # The arm and where it joined the trunk, above the left arm.
    for row in range(9):
        for column in range(9, width // SCALE):
            fill(column, row, (0, 0, 0, 0))
    fill(9, 7, PALETTE['p'])
    fill(9, 8, PALETTE['G'])
    fill(7, 4, PALETTE['o'])
    fill(7, 10, PALETTE['o'])
    return image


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
    images = {name: to_image(art)
              for name, art in {**PROPS, **DAMAGED, **WRECKS, **DECALS}.items()}
    images['cactus-hit'] = damaged_cactus()
    images['dynamite'] = dynamite()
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
