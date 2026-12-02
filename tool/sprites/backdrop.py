"""Draws the evening sky, the horizon and the sand behind the arena.

    python3 tool/sprites/backdrop.py

Writes, into assets/images/backgrounds/, a slice of the sky, the first
stars, the mesas and the town on the horizon, and a patch of sand; into
assets/images/objects/, the sun, the clouds and a vulture's frames.

Each art pixel is 2 PNG pixels and the game draws them at their own size,
so they are as big as the fighters' and the props' pixels. The sky, the
stars, the horizon and the sand repeat without a seam, so the game can tile
them over a screen of any size. Like the props they have no outline and a
few flat shades each, with ordered dithering where one shade turns into the
next. The sun sets in the middle, so the mesas are backlit and the clouds
lit from below.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from pixels import write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BACKGROUNDS = os.path.join(ROOT, 'assets', 'images', 'backgrounds')
OBJECTS = os.path.join(ROOT, 'assets', 'images', 'objects')
SCALE = 2

CLEAR = (0, 0, 0, 0)

# Thresholds of a 4x4 ordered dither, out of 16.
BAYER = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


def rgb(code, alpha=255):
    return (int(code[0:2], 16), int(code[2:4], 16), int(code[4:6], 16), alpha)


def dithered(x, y, share):
    """Whether pixel (x, y) takes the second of two shades mixed in [share]."""
    return BAYER[y % 4][x % 4] < share * 16


def blank(width, height, fill=CLEAR):
    return [[fill] * width for _ in range(height)]


def enlarge(art):
    return [[p for p in row for _ in range(SCALE)] for row in art for _ in range(SCALE)]


def save(folder, name, art):
    write_png(os.path.join(folder, name + '.png'), enlarge(art))


# --- Sky -------------------------------------------------------------------

# From the horizon up: each band's colour and how many art pixels tall it
# is. The game repeats the top row up to the top of the screen.
SKY_BANDS = [
    ('FBE6B4', 10),
    ('F8D391', 14),
    ('F4BB71', 18),
    ('EE9F61', 22),
    ('E2845E', 24),
    ('CB6D66', 26),
    ('A75F6F', 28),
    ('835779', 30),
    ('645078', 40),
    ('564975', 50),
    ('4A436F', 40),
]
SKY_WIDTH = 4  # one period of the dither
SKY_MIX = 4


def sky():
    height = sum(tall for _, tall in SKY_BANDS)
    tops = [sum(tall for _, tall in SKY_BANDS[:i + 1]) for i in range(len(SKY_BANDS))]
    art = blank(SKY_WIDTH, height)
    for d in range(height):  # art pixels above the horizon
        band = next(i for i, top in enumerate(tops) if d < top or i == len(tops) - 1)
        y = height - 1 - d
        for x in range(SKY_WIDTH):
            colour = SKY_BANDS[band][0]
            # Each band mixes into the next over SKY_MIX rows either side.
            for edge in (band - 1, band):
                if 0 <= edge < len(tops) - 1 and abs(d + .5 - tops[edge]) < SKY_MIX:
                    share = (d + .5 - tops[edge] + SKY_MIX) / (2 * SKY_MIX)
                    colour = SKY_BANDS[edge + 1 if dithered(x, y, share) else edge][0]
            art[y][x] = rgb(colour)
    return art


# --- Sun and clouds --------------------------------------------------------

SUN_RADIUS = 18
# How far past the sun each ring of its glow reaches, and its colour.
SUN_GLOW = [
    (4, rgb('FFF2C8', 112)),
    (10, rgb('FFEFC0', 66)),
    (19, rgb('FFE9B4', 38)),
    (32, rgb('FFE4A8', 18)),
]
GLOW_MIX = 1.5


def sun():
    reach = SUN_RADIUS + SUN_GLOW[-1][0]
    size = reach * 2 + 1
    art = blank(size, size)
    rings = [SUN_RADIUS + glow for glow, _ in SUN_GLOW]
    for y in range(size):
        for x in range(size):
            distance = math.hypot(x - reach, y - reach)
            if distance <= SUN_RADIUS - 1.5:
                art[y][x] = rgb('FFF7DE')
            elif distance <= SUN_RADIUS + .3:
                art[y][x] = rgb('FFE7A2')
            else:
                # Each ring mixes into the next over GLOW_MIX pixels.
                ring = next((i for i, edge in enumerate(rings) if distance <= edge), len(rings))
                for edge in (ring - 1, ring):
                    if 0 <= edge < len(rings) and abs(distance - rings[edge]) < GLOW_MIX:
                        share = (distance - rings[edge] + GLOW_MIX) / (2 * GLOW_MIX)
                        ring = edge + 1 if dithered(x, y, share) else edge
                if ring < len(rings):
                    art[y][x] = SUN_GLOW[ring][1]
    return art


MOON_RADIUS = 8
MOON = rgb('F4EBD0')
MOON_SHADE = rgb('D8CDB0')
MOON_CRATER = rgb('C2B69A')
MOON_HALO = rgb('F4EBD0', 40)


def moon():
    """The full moon over a night fight: pale, its seas a shade darker, in
    a faint halo."""
    reach = MOON_RADIUS + 3
    size = reach * 2 + 1
    art = blank(size, size)
    craters = [(-3, -2, 2.2), (2, 1, 2.6), (-1, 4, 1.4), (4, -4, 1.2)]
    for y in range(size):
        for x in range(size):
            dx, dy = x - reach, y - reach
            distance = math.hypot(dx, dy)
            if distance <= MOON_RADIUS + .3:
                colour = MOON
                if any(math.hypot(dx - cx, dy - cy) <= r for cx, cy, r in craters):
                    colour = MOON_CRATER
                elif dx + dy > MOON_RADIUS * .9 or distance > MOON_RADIUS - .8:
                    colour = MOON_SHADE
                art[y][x] = colour
            elif distance <= reach and dithered(x, y, 1 - (distance - MOON_RADIUS) / 3):
                art[y][x] = MOON_HALO
    return art


CLOUD_TOP = rgb('D27F86')
CLOUD_BODY = rgb('EFA48A')
CLOUD_GLOW = rgb('F8BE95')
CLOUD_LIT = rgb('FFD9A3')

# How wide each cloud is and how many bumps it has.
CLOUDS = [(96, 4), (64, 3), (128, 6), (48, 2), (80, 4)]


def cloud(seed, width, bumps):
    """A long evening cloud: a flat base with a few [bumps] on top, lit from
    below by the low sun and darker on top."""
    rng = random.Random(seed)
    height = 24
    base = height - 5
    puffs = [(width / 2, base, width / 2 - 1, 3)]
    for i in range(bumps):
        rx = rng.uniform(.12, .2) * width
        cx = rx + 2 + (width - 2 * rx - 4) * (i + .5) / bumps + rng.uniform(-3, 3)
        middle = 0 < i < bumps - 1 or bumps < 3
        ry = rng.uniform(5, 9) if middle else rng.uniform(3, 5)
        puffs.append((cx, base - ry * .45, rx, ry))
    inside = [[any(((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1
                   for cx, cy, rx, ry in puffs)
               for x in range(width)] for y in range(height)]

    def depth(x, y, step):
        """How many pixels of cloud there are from (x, y) going [step]."""
        count = 0
        while 0 <= y + step * (count + 1) < height and inside[y + step * (count + 1)][x]:
            count += 1
        return count

    art = blank(width, height)
    for y in range(height):
        for x in range(width):
            if not inside[y][x]:
                continue
            below, above = depth(x, y, 1), depth(x, y, -1)
            if below == 0:
                colour = CLOUD_LIT
            elif below == 1 or (below == 2 and dithered(x, y, .5)):
                colour = CLOUD_GLOW
            elif above == 0 or (above == 1 and dithered(x, y, .5)):
                colour = CLOUD_TOP
            else:
                colour = CLOUD_BODY
            art[y][x] = colour
    return trim(art)


def trim(art):
    rows = [y for y, row in enumerate(art) if any(p[3] for p in row)]
    columns = [x for x in range(len(art[0])) if any(row[x][3] for row in art)]
    return [row[columns[0]:columns[-1] + 1] for row in art[rows[0]:rows[-1] + 1]]


# --- Horizon ---------------------------------------------------------------

HORIZON_WIDTH = 1200
HORIZON_HEIGHT = 72
PLAIN = 5  # rows of far-off ground under the mesas

FAR = {'body': rgb('D9A08E'), 'rim': rgb('F7D6AF'), 'dim rim': rgb('E6B79E'),
       'band': rgb('D19584'), 'haze': rgb('EDC69B')}
NEAR = {'body': rgb('AE6B58'), 'rim': rgb('EDA772'), 'dim rim': rgb('C98463'),
        'shade': rgb('93584B'), 'band': rgb('A1624F'), 'gully': rgb('8A5243'),
        'haze': rgb('C78C72')}
PLAIN_COLOURS = [rgb('EDC88A'), rgb('E5BB78')]
TOWN = {'body': rgb('8F5D50'), 'lit': rgb('A56E59'), 'shade': rgb('774B42'),
        'window': rgb('5F3B35')}


def wrapped(u):
    """Where [u], counted from the middle of the screen, is in the image."""
    return int(u) % HORIZON_WIDTH


def mesa(heights, centre, top, tall, cliff, talus, rng):
    """Raises a flat-topped mesa: a plateau [top] wide, cliffs [cliff] wide
    down to about half its height, then slopes of scree [talus] wide."""
    shoulder = tall * rng.uniform(.45, .6)
    reach = top / 2 + cliff + talus
    for u in range(int(centre - reach) - 1, int(centre + reach) + 2):
        off = abs(u + .5 - centre)
        if off <= top / 2:
            h = tall
        elif off <= top / 2 + cliff:
            h = tall - (tall - shoulder) * (off - top / 2) / cliff
        elif off <= reach:
            h = shoulder * (1 - (off - top / 2 - cliff) / talus) ** 1.6
        else:
            continue
        x = wrapped(u)
        heights[x] = max(heights[x], int(round(h)))


def ridge(rng, shapes):
    heights = [0] * HORIZON_WIDTH
    for centre, top, tall, cliff, talus in shapes:
        mesa(heights, centre, top, tall, cliff, talus, rng)
    # Low rolling ground between them, so no gap reaches the plain.
    for x in range(HORIZON_WIDTH):
        u = x if x < HORIZON_WIDTH / 2 else x - HORIZON_WIDTH
        roll = 3 + 2 * math.sin(u / 23) + 1.5 * math.sin(u / 9 + 1)
        heights[x] = max(heights[x], int(round(roll)))
    return heights


def paint_range(art, heights, colours, glow, shade, bands, haze, gullies, rng):
    """Fills a range of mountains [heights] tall standing on the plain,
    backlit by the sun setting in the middle: rimmed with light where they
    face it, brighter the nearer they are to it, until [glow] pixels away;
    in shade [shade] pixels wide on the sides away from it; crossed by
    broken bands of rock every [bands] rows, with a share [gullies] of the
    cliffs worn into gullies, and fading into the haze over the plain
    [haze] rows up."""
    base = HORIZON_HEIGHT - PLAIN
    band_rows = set(range(4, 60, bands))
    worn = set()
    for x in range(HORIZON_WIDTH):
        tall = heights[x]
        if tall >= 12 and rng.random() < gullies:
            # Wanders a little on its way down.
            gx = x
            for d in range(tall - 2, tall - 2 - rng.randint(4, int(tall * .6)), -1):
                worn.add((gx % HORIZON_WIDTH, d))
                if rng.random() < .3:
                    gx += rng.choice((-1, 1))

    for x in range(HORIZON_WIDTH):
        u = x if x < HORIZON_WIDTH / 2 else x - HORIZON_WIDTH
        sunward = 1 if u < 0 else -1
        light = 1.5 * (1 - abs(u) / glow)
        slope = heights[(x - 1) % HORIZON_WIDTH] != heights[(x + 1) % HORIZON_WIDTH]
        for d in range(heights[x]):
            y = base - 1 - d

            def open_sky(step):
                return heights[(x + step) % HORIZON_WIDTH] <= d

            # Mixes the rims' shades only where one turns into the next.
            lit = light + (BAYER[y % 4][x % 4] / 16 - .5) * .2
            colour = colours['body']
            if (d == heights[x] - 1 or open_sky(sunward)) and lit > .15:
                colour = colours['rim' if lit > .55 else 'dim rim']
            elif shade and any(open_sky(-sunward * i) for i in range(1, shade + 1)):
                colour = colours['shade']
            elif (x, d) in worn:
                colour = colours['gully']
            elif d in band_rows and rng.random() < .8:
                colour = colours['band']
            elif slope and d < heights[x] * .6 and rng.random() < .25:
                colour = colours['band']  # scree
            if d < haze and dithered(x, y, (haze - d) / (haze + 2)):
                colour = colours['haze']
            art[y][x] = colour


def horizon():
    rng = random.Random(7)
    art = blank(HORIZON_WIDTH, HORIZON_HEIGHT)

    # Far mesas, pale in the haze, with a low saddle in the middle for the
    # sun to set into between two buttes.
    far = ridge(rng, [
        (-64, 10, 40, 2, 10), (66, 14, 46, 2, 12), (-30, 30, 11, 3, 8),
        (28, 24, 9, 3, 8), (-150, 60, 30, 3, 18), (-230, 22, 44, 2, 10),
        (-330, 90, 26, 3, 20), (-430, 34, 38, 2, 12), (-520, 70, 30, 3, 16),
        (150, 80, 28, 3, 18), (250, 16, 50, 2, 10), (290, 40, 34, 2, 12),
        (390, 100, 24, 3, 22), (500, 30, 42, 2, 12), (560, 60, 28, 3, 14),
    ])
    paint_range(art, far, FAR, glow=360, shade=0, bands=7, haze=10,
                gullies=0, rng=rng)

    # Nearer, redder mesas off to the sides.
    near = [0] * HORIZON_WIDTH
    for centre, top, tall, cliff, talus in [
        (-190, 70, 22, 2, 14), (-290, 40, 30, 2, 12), (-470, 110, 18, 2, 18),
        (-560, 30, 26, 2, 10), (200, 50, 20, 2, 14), (340, 90, 26, 2, 16),
        (470, 36, 32, 2, 12),
    ]:
        mesa(near, centre, top, tall, cliff, talus, rng)
    paint_range(art, near, NEAR, glow=300, shade=3, bands=5, haze=5,
                gullies=.12, rng=rng)

    # The plain the mesas stand on, hazy, with faint streaks.
    for y in range(HORIZON_HEIGHT - PLAIN, HORIZON_HEIGHT):
        for x in range(HORIZON_WIDTH):
            art[y][x] = PLAIN_COLOURS[0]
    for _ in range(140):
        x, y = rng.randrange(HORIZON_WIDTH), rng.randrange(HORIZON_HEIGHT - PLAIN, HORIZON_HEIGHT)
        for i in range(rng.randint(3, 9)):
            art[y][(x + i) % HORIZON_WIDTH] = PLAIN_COLOURS[1]

    town(art, -250)
    windmill(art, 236)
    poles(art, 300, 580, 30)
    for u in [-420, -372, -120, -96, 118, 160, 420, 452, 520]:
        saguaro(art, u, rng.randint(6, 10), rng)
    dead_tree(art, -150)
    return art


def ground_line():
    return HORIZON_HEIGHT - PLAIN + 2


def rect(art, u, top, width, height, colour):
    for y in range(top, top + height):
        for i in range(width):
            art[y][wrapped(u + i)] = colour


def building(art, u, width, height, front, colour=TOWN):
    """A wooden house with a false front [front] pixels over its roof."""
    base = ground_line()
    rect(art, u, base - height, width, height, colour['body'])
    rect(art, u + 1, base - height - front, width - 2, front, colour['body'])
    rect(art, u, base - height, 1, height, colour['lit'])
    rect(art, u + width - 1, base - height, 1, height, colour['shade'])
    rect(art, u, base - height, width, 1, colour['shade'])  # the porch roof
    for i in range(2, width - 2, 3):
        rect(art, u + i, base - height + 3, 1, 2, colour['window'])
    rect(art, u + width // 2, base - 3, 1, 3, colour['window'])  # the door


def town(art, u):
    building(art, u, 9, 9, 3)
    building(art, u + 11, 7, 7, 2)
    building(art, u + 20, 11, 10, 4)
    building(art, u + 33, 6, 6, 2)
    # A water tower on four legs.
    base = ground_line()
    tower = u + 44
    for leg in (0, 5):
        rect(art, tower + leg, base - 10, 1, 10, TOWN['shade'])
    rect(art, tower, base - 6, 6, 1, TOWN['shade'])
    rect(art, tower - 1, base - 16, 8, 6, TOWN['body'])
    rect(art, tower - 1, base - 16, 1, 6, TOWN['lit'])
    rect(art, tower, base - 17, 6, 1, TOWN['body'])
    rect(art, tower + 2, base - 18, 2, 1, TOWN['body'])


def windmill(art, u):
    base = ground_line()
    top = base - 20
    # A lattice tower narrowing upwards.
    for d in range(20):
        spread = 3 - d * 3 // 20
        art[base - 1 - d][wrapped(u - spread)] = TOWN['lit']
        art[base - 1 - d][wrapped(u + spread)] = TOWN['shade']
        if d % 4 == 2:
            rect(art, u - spread, base - 1 - d, spread * 2 + 1, 1, TOWN['shade'])
    # The wheel, its blades and the vane behind it.
    for angle in range(0, 360, 30):
        for r in range(1, 6):
            x = u + round(r * math.cos(math.radians(angle)))
            y = top + round(r * math.sin(math.radians(angle)))
            art[y][wrapped(x)] = TOWN['body']
    art[top][wrapped(u)] = TOWN['shade']
    rect(art, u + 1, top - 1, 6, 1, TOWN['body'])
    rect(art, u + 6, top - 3, 2, 3, TOWN['body'])


def poles(art, start, end, step):
    """Telegraph poles with a sagging wire."""
    base = ground_line()
    tall = 12
    for u in range(start, end + 1, step):
        rect(art, u, base - tall, 1, tall, TOWN['shade'])
        rect(art, u - 2, base - tall + 1, 5, 1, TOWN['shade'])
        if u + step <= end:
            for i in range(1, step):
                sag = round(2.5 * math.sin(math.pi * i / step))
                art[base - tall + 1 + sag][wrapped(u + i)] = TOWN['shade']


def saguaro(art, u, tall, rng):
    base = ground_line() - 1
    rect(art, u, base - tall, 2, tall, TOWN['body'])
    art[base - tall][wrapped(u)] = TOWN['lit']
    for side in (-1, 1):
        if rng.random() < .75:
            at = rng.randint(tall // 3, tall // 2 + 1)
            up = rng.randint(2, 4)
            arm = u - 1 if side < 0 else u + 2
            art[base - at][wrapped(arm)] = TOWN['body']
            arm2 = u - 2 if side < 0 else u + 3
            rect(art, arm2, base - at - up, 1, up + 1, TOWN['body'])


def dead_tree(art, u):
    base = ground_line() - 1
    rect(art, u, base - 9, 1, 9, TOWN['shade'])
    for dx, dy, length in [(-1, -6, 3), (1, -5, 3), (-1, -8, 2), (1, -8, 2)]:
        for i in range(length):
            art[base + dy - i][wrapped(u + dx * (i + 1))] = TOWN['shade']


# --- Stars and vultures ----------------------------------------------------

STARS_WIDTH = 300
STARS_HEIGHT = 160
STAR = (0xFF, 0xF1, 0xDA)


def stars():
    """The first stars, high up where the sky is darkest: fainter and fewer
    lower down. Its top row stays clear, as the game repeats it."""
    rng = random.Random(5)
    art = blank(STARS_WIDTH, STARS_HEIGHT)
    for _ in range(70):
        x, y = rng.randrange(STARS_WIDTH), rng.randrange(2, STARS_HEIGHT - 2)
        height = 1 - y / STARS_HEIGHT  # how far up the star is
        if rng.random() > height + .15:
            continue
        alpha = int(50 + 150 * height * rng.uniform(.6, 1))
        art[y][x] = STAR + (alpha,)
        if rng.random() < .12:
            # A brighter one, with short rays.
            art[y][x] = STAR + (min(255, alpha + 60),)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                art[y + dy][(x + dx) % STARS_WIDTH] = STAR + (alpha // 2,)
    return art


VULTURE = rgb('4C3347')

# Gliding, then the wings up and down.
VULTURE_FRAMES = [
    [
        "...........",
        "X.........X",
        ".XXX...XXX.",
        "....XXX....",
        ".....X.....",
    ],
    [
        "X.........X",
        ".X.......X.",
        "..XX...XX..",
        "....XXX....",
        ".....X.....",
    ],
    [
        "...........",
        "...........",
        "..XXXXXXX..",
        ".X..XXX..X.",
        "X....X....X",
    ],
]


def vulture():
    """A far-off vulture's frames, side by side."""
    return [
        [VULTURE if pixel == 'X' else CLEAR for frame in VULTURE_FRAMES for pixel in frame[y]]
        for y in range(len(VULTURE_FRAMES[0]))
    ]


# --- Sand ------------------------------------------------------------------

GROUND_WIDTH = 256
GROUND_HEIGHT = 160

SAND = rgb('E9B45B')
SAND_PATCH = rgb('E5B057')
SAND_PALE = rgb('ECB963')
RIPPLE = rgb('DCA74F')
RIPPLE_CREST = rgb('F0C270')
PEBBLE = rgb('CF9A4B')
PEBBLE_LIT = rgb('F4CD84')
PEBBLE_SHADE = rgb('C38C3D')


def tiled_noise(rng, cell):
    """Smooth noise that repeats every GROUND_WIDTH by GROUND_HEIGHT."""
    columns, rows = GROUND_WIDTH // cell, GROUND_HEIGHT // cell
    grid = [[rng.random() for _ in range(columns)] for _ in range(rows)]

    def smooth(t):
        return t * t * (3 - 2 * t)

    def at(x, y):
        gx, gy = x / cell, y / cell
        x0, y0 = int(gx), int(gy)
        fx, fy = smooth(gx - x0), smooth(gy - y0)
        row0, row1 = grid[y0 % rows], grid[(y0 + 1) % rows]
        top = row0[x0 % columns] * (1 - fx) + row0[(x0 + 1) % columns] * fx
        bottom = row1[x0 % columns] * (1 - fx) + row1[(x0 + 1) % columns] * fx
        return top * (1 - fy) + bottom * fy

    return at


def ground_patches(art, rng, patch, pale, coarseness=.7, cuts=(.64, .3)):
    """Wide, faint patches of [patch] and [pale] over a ground's [art]:
    smooth noise, [coarseness] of it wide and the rest finer, dithered at
    the edges; [patch] above the first of [cuts], [pale] below the second."""
    coarse, fine = tiled_noise(rng, 32), tiled_noise(rng, 16)
    for y in range(GROUND_HEIGHT):
        for x in range(GROUND_WIDTH):
            n = (coarse(x, y) * coarseness + fine(x, y) * (1 - coarseness)
                 + (BAYER[y % 4][x % 4] / 16 - .5) * .08)
            if n > cuts[0]:
                art[y][x] = patch
            elif n < cuts[1]:
                art[y][x] = pale


def ground_putter(art):
    """Puts a colour on a ground's [art], wrapping round its edges so it
    repeats without a seam."""
    def put(x, y, colour):
        art[y % GROUND_HEIGHT][x % GROUND_WIDTH] = colour

    return put


def pebbles(rng, put, count, lit, mid, shade):
    """[count] pebbles about the ground, lit from the top left."""
    for _ in range(count):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        if rng.random() < .6:
            put(x, y, mid)
            put(x + 1, y + 1, shade)
        else:
            put(x, y, lit)
            put(x + 1, y, mid)
            put(x, y + 1, mid)
            put(x + 1, y + 1, shade)


def grain(rng, put, share, colours):
    """A fine grain: one pixel in [share] of one of [colours]."""
    for _ in range(GROUND_WIDTH * GROUND_HEIGHT // share):
        put(rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT),
            colours[int(rng.random() * len(colours))])


def ground():
    rng = random.Random(11)
    art = blank(GROUND_WIDTH, GROUND_HEIGHT, SAND)
    put = ground_putter(art)

    # Wide, faint patches of darker and paler sand.
    ground_patches(art, rng, SAND_PATCH, SAND_PALE)

    # Ripples the wind left: short wavy lines in small groups.
    for _ in range(12):
        x, y = rng.randrange(GROUND_WIDTH), rng.randrange(GROUND_HEIGHT)
        for line in range(rng.randint(2, 4)):
            length = rng.randint(5, 11)
            start = x + rng.randint(-2, 2)
            phase = rng.uniform(0, math.tau)
            for i in range(length):
                wave = round(math.sin(i / 2.2 + phase) * .6)
                put(start + i, y + line * 3 + wave, RIPPLE)
                if i % 3 != 2:
                    put(start + i, y + line * 3 + wave - 1, RIPPLE_CREST)

    pebbles(rng, put, 60, PEBBLE_LIT, PEBBLE, PEBBLE_SHADE)
    grain(rng, put, 90, (RIPPLE, RIPPLE_CREST))
    return art


def main():
    save(BACKGROUNDS, 'sky', sky())
    save(BACKGROUNDS, 'stars', stars())
    save(BACKGROUNDS, 'horizon', horizon())
    save(BACKGROUNDS, 'ground', ground())
    save(OBJECTS, 'sun', sun())
    save(OBJECTS, 'moon', moon())
    save(OBJECTS, 'vulture', vulture())
    for number, (width, bumps) in enumerate(CLOUDS, start=1):
        save(OBJECTS, f'cloud{number}', cloud(number, width, bumps))


if __name__ == '__main__':
    main()
