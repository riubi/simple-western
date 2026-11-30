"""Draws the fighters' and the guns' sprite sheets from the text art in
art.py and weapons.py.

    python3 tool/sprites/generate.py [--preview DIR]

Writes assets/images/fighters/<hero>-<team>-<animation>.png and
assets/images/weapons/<gun>-<animation>.png, one 32x32 frame per animation
step, side by side. Every hero is drawn once for each team, in its colours.
The game draws a gun's frame over the fighter's. With --preview, writes
enlarged sheets on a sand background to DIR instead, to look at the art:
each hero of each team with the revolver, and each gun on the drifter.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from art import BADGES, BODY_AT, HAT_ROWS, HEAD_AT, HEADS, PALETTES, POSES, TEAMS  # noqa: E402
from compose import FRAME, blank, layered, preview, sheet, stamp, to_rgba  # noqa: E402
from pixels import write_png  # noqa: E402
from weapons import WEAPONS  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IMAGES = os.path.join(ROOT, 'assets', 'images')
FIGHTERS = os.path.join(IMAGES, 'fighters')
GUNS = os.path.join(IMAGES, 'weapons')

# The animations that show the gun; a dying fighter has dropped it.
ARMED = ['idle', 'run', 'shoot', 'reload']

# The top of a head that lost its hat, over the face rows.
BARE = [
    "......kkkkk.....",
    ".....kFFFFFk....",
]


def draw(pose, hero):
    head = HEADS[hero]
    hat, face = head[:HAT_ROWS], head[HAT_ROWS:]
    frame = blank()

    if 'art' in pose:
        stamp(frame, pose['art'], 0, pose.get('top', 0))
    else:
        stamp(frame, pose['body'], *BODY_AT)
        dx, dy = pose.get('head', (0, 0))
        x, y = HEAD_AT[0] + dx, HEAD_AT[1] + dy
        if 'hat' in pose:
            stamp(frame, BARE, x, y + HAT_ROWS - len(BARE))
        else:
            stamp(frame, hat, x, y)
        stamp(frame, face, x, y + HAT_ROWS)

    if 'hat' in pose:
        dx, dy = pose['hat']
        stamp(frame, hat, HEAD_AT[0] + dx, HEAD_AT[1] + dy)

    if hero in BADGES and 'chest' in pose:
        x, y = pose['chest']
        frame[y][x] = BADGES[hero]
    return frame


def fighter_animation(weapon, animation):
    """The fighter's animation a gun is drawn over: its two-handed one for a
    gun held in both hands, where it has one."""
    two_handed = f'{animation}-two-handed'
    if weapon.get('two_handed') and two_handed in POSES:
        return two_handed
    return animation


def draw_gun(pose, weapon):
    """The gun alone, where and as [pose] holds it."""
    frame = blank()
    art, at, (hold_x, hold_y) = weapon[pose['gun']]
    x, y = pose[at][0] - hold_x, pose[at][1] - hold_y
    _check_hands(pose, art, x, y)
    _stamp_whole(frame, art, x, y)
    if 'round' in pose:
        _stamp_whole(frame, weapon['round'], *pose['round'])
    return frame


def _check_hands(pose, art, x, y):
    """Checks the gun's hands are the fighter's: the gun leaves gaps for
    them, which would show whatever else the fighter has there."""
    body = draw(pose, next(iter(HEADS)))
    for dy, row in enumerate(art):
        for dx, letter in enumerate(row):
            if letter == 'S':
                assert body[y + dy][x + dx] == 'S', (pose['gun'], x + dx, y + dy)


def _stamp_whole(frame, art, x, y):
    """Stamps art that has to fit the frame: a gun cut off at its edge would
    be missed, and its muzzle flash would show off the end of it."""
    assert 0 <= x and x + len(art[0]) <= FRAME, (x, art)
    assert 0 <= y and y + len(art) <= FRAME, (y, art)
    # The hand is the fighter's.
    stamp(frame, [row.replace('S', '.') for row in art], x, y)


def stacked(images, gap=(120, 90, 40, 255)):
    """Puts preview images one under another."""
    width = max(len(image[0]) for image in images)
    out = []
    for image in images:
        for row in image:
            out.append(row + [gap] * (width - len(row)))
        out.append([gap] * width)
    return out


def main():
    preview_dir = None
    if '--preview' in sys.argv:
        preview_dir = sys.argv[sys.argv.index('--preview') + 1]
        os.makedirs(preview_dir, exist_ok=True)
    else:
        os.makedirs(FIGHTERS, exist_ok=True)
        os.makedirs(GUNS, exist_ok=True)

    fighters = {
        (hero, team): {
            name: sheet([to_rgba(draw(pose, hero), {**palette, **colours})
                         for pose in frames])
            for name, frames in POSES.items()
        }
        for hero, palette in PALETTES.items()
        for team, colours in TEAMS.items()
    }
    guns = {
        gun: {
            name: sheet([to_rgba(draw_gun(pose, weapon), weapon['palette'])
                         for pose in POSES[fighter_animation(weapon, name)]])
            for name in ARMED
        }
        for gun, weapon in WEAPONS.items()
    }

    if preview_dir is None:
        for (hero, team), sheets in fighters.items():
            for name, rows in sheets.items():
                write_png(os.path.join(FIGHTERS, f'{hero}-{team}-{name}.png'), rows)
        for gun, sheets in guns.items():
            for name, rows in sheets.items():
                write_png(os.path.join(GUNS, f'{gun}-{name}.png'), rows)
        return

    def armed(fighter, gun):
        sheets = fighters[fighter]
        weapon = WEAPONS[gun]
        return stacked([
            preview(layered(sheets[fighter_animation(weapon, name)],
                            guns[gun][name]), 10)
            for name in ARMED
        ] + [preview(sheets['death'], 10)])

    for hero, team in fighters:
        write_png(os.path.join(preview_dir, f'{hero}-{team}.png'),
                  armed((hero, team), 'revolver'))
    first = next(iter(TEAMS))
    for gun in guns:
        write_png(os.path.join(preview_dir, f'{gun}.png'),
                  armed(('drifter', first), gun))


if __name__ == '__main__':
    main()
