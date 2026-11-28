"""Builds sprite sheets from text art: parts placed on 32x32 frames."""

FRAME = 32

# Text art uses these letters for colour roles; each hero's palette gives
# them colours. A '.' is transparent.
ROLES = 'kHhSsFCcVvBYGgwPpOoRA'


def blank():
    return [['.'] * FRAME for _ in range(FRAME)]


def stamp(frame, art, x, y):
    """Draws text art with its top-left at (x, y); dots are transparent."""
    for dy, row in enumerate(art):
        for dx, letter in enumerate(row):
            if letter != '.' and 0 <= y + dy < FRAME and 0 <= x + dx < FRAME:
                frame[y + dy][x + dx] = letter
    return frame


def to_rgba(frame, palette):
    rows = []
    for row in frame:
        out = []
        for letter in row:
            if letter == '.':
                out.append((0, 0, 0, 0))
            else:
                hex_ = palette[letter]
                out.append((int(hex_[0:2], 16), int(hex_[2:4], 16), int(hex_[4:6], 16), 255))
        rows.append(out)
    return rows


def sheet(frames):
    """Puts frames side by side."""
    return [sum((frame[y] for frame in frames), []) for y in range(FRAME)]


def preview(rows, scale, crop=(2, 30, 8, 30),
            background=(214, 170, 92, 255), line=(150, 110, 50, 255)):
    """Enlarges each frame's middle, cropped to columns crop[0]..crop[1]
    and rows crop[2]..crop[3], on a sand background with the ground line
    under row 28 and a line between frames."""
    left, right, top, bottom = crop
    frames = len(rows[0]) // FRAME
    out = []
    for y in range(top, bottom):
        for sy in range(scale):
            row = []
            for f in range(frames):
                for x in range(left, right):
                    for sx in range(scale):
                        p = rows[y][f * FRAME + x]
                        if x == left and sx == 0:
                            row.append(line)
                        elif y == 28 and sy == scale - 1:
                            row.append(line)
                        else:
                            row.append(p if p[3] else background)
            out.append(row)
    return out
