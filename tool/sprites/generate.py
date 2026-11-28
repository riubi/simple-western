"""Draws the fighters' sprite sheets from the text art in art.py.

    python3 tool/sprites/generate.py [--preview DIR]

Writes assets/images/fighters/<hero>-<animation>.png, one 32x32 frame per
animation step, side by side. With --preview, writes enlarged sheets on a
sand background to DIR instead, to look at the art.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from art import BADGES, BODY_AT, HAT_ROWS, HEAD_AT, HEADS, PALETTES, POSES  # noqa: E402
from compose import blank, preview, sheet, stamp, to_rgba  # noqa: E402
from pixels import write_png  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'assets', 'images', 'fighters')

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

    for x, y, art in pose.get('over', []):
        stamp(frame, art, x, y)

    if 'hat' in pose:
        dx, dy = pose['hat']
        stamp(frame, hat, HEAD_AT[0] + dx, HEAD_AT[1] + dy)

    if hero in BADGES and 'chest' in pose:
        x, y = pose['chest']
        frame[y][x] = BADGES[hero]
    return frame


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
        os.makedirs(OUT, exist_ok=True)

    for hero, palette in PALETTES.items():
        previews = []
        for name, frames in POSES.items():
            rows = sheet([to_rgba(draw(pose, hero), palette) for pose in frames])
            if preview_dir is None:
                write_png(os.path.join(OUT, f'{hero}-{name}.png'), rows)
            else:
                previews.append(preview(rows, 10))
        if preview_dir is not None:
            write_png(os.path.join(preview_dir, f'{hero}.png'), stacked(previews))


if __name__ == '__main__':
    main()
