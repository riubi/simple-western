"""The guns' text art, drawn in sheets of their own over the fighters'.

A gun's sheet has a frame for every frame of the fighter's idle, run,
shoot and reload sheets, with the gun where that pose holds it (see the
`gun`, `hand`, `belt` and `round` of the poses in art.py), so it lines up
whoever carries it. A dying fighter drops the gun: the death sheets have
none.

For each way of holding it, a gun gives its art, facing right, and the
point on the art that goes at the pose's hand, or at its belt for a
holstered gun. Letters:

    k outline       G g  metal, dark metal    w W  wood, its light
    R r  a round, its brass

An S marks a hand that holds the gun. Hands are the fighter's, drawn in
its sheet, so the gun's sheet leaves them out. A long gun is held in both
hands as it shoots, so it takes the fighters' two-handed shot (see
`two_handed` and art.py).
"""


def _rotated_up(art):
    """The art turned a quarter left, so a gun points up."""
    width = len(art[0])
    return [
        "".join(row[width - 1 - i] for row in art) for i in range(width)
    ]


# --- Revolver ----------------------------------------------------------------

# As it is held: a dark cylinder and frame at the hand, the barrel on top of
# them and the grip down from the hand. A light stripe alone reads as a
# blade, so the dark cylinder is what makes it a gun. The barrel is a row
# over the hand, so the muzzle of the aimed gun is at the right edge of
# column 27, row 21.
_REVOLVER = [
    "..kkkkk.",
    ".kggGGGk",
    ".Sggkkk.",
    "kwgk....",
    "kwk.....",
    ".k......",
]
_REVOLVER_HAND = (1, 2)

REVOLVER = dict(
    # Holstered, only the grip shows over the belt.
    rest=(["w"], 'belt', (0, 0)),
    draw=(_REVOLVER, 'hand', _REVOLVER_HAND),
    aim=(_REVOLVER, 'hand', _REVOLVER_HAND),
    kick=(_REVOLVER, 'hand', _REVOLVER_HAND),
    # Muzzle up, the cylinder in front of the face.
    reload=(_rotated_up(_REVOLVER), 'hand',
            (_REVOLVER_HAND[1], len(_REVOLVER[0]) - 1 - _REVOLVER_HAND[0])),
    round=["R"],
    palette=dict(k='231617', G='A7ACB9', g='5E6270', w='6B4022', R='D9A441'),
)

# --- Double-barrelled shotgun --------------------------------------------------

# Aimed from the shoulder: two slim barrels, the near one light and the far
# one dark, a dark action over the hand, the fore-end under the barrels
# ahead of it, held from below by the other hand, and a light stock along
# the cheek to the shoulder, over the arm. The lower barrel is on the hand's
# row less one, like the revolver's, so the shot leaves at the same height;
# the muzzle is at the right edge of column 30.
_SHOTGUN = [
    "......kkkkkkkkk.",
    ".....kgGGGGGGGGk",
    ".kWWWWgggggggggk",
    ".kww..SwWwkkkkk.",
    "..kk....Sk......",
]
_SHOTGUN_HAND = (6, 3)


def _tilted(art, hand, rise):
    """The art tilted about the hand, a pixel up for every two across ahead
    of it and down behind it, or the other way round for a negative
    [rise]. Returns the art and where the hand is on it."""
    hand_x, hand_y = hand
    shifts = [-rise * ((x - hand_x) // 2) for x in range(len(art[0]))]
    top, bottom = min(shifts), max(shifts)
    out = [['.'] * len(art[0]) for _ in range(len(art) + bottom - top)]
    for y, row in enumerate(art):
        for x, letter in enumerate(row):
            if letter != '.':
                out[y + shifts[x] - top][x] = letter
    hand_y += shifts[hand_x] - top
    # Rows the tilt left empty would only push the art off the frame.
    while not out[0].count('.') < len(out[0]):
        out.pop(0)
        hand_y -= 1
    while not out[-1].count('.') < len(out[-1]):
        out.pop()
    return ["".join(row) for row in out], (hand_x, hand_y)


# Thrown up by the kick.
_SHOTGUN_KICK, _SHOTGUN_KICK_HAND = _tilted(_SHOTGUN, _SHOTGUN_HAND, 1)

# Carried low in one hand, the barrels pointing ahead at the ground.
_SHOTGUN_CARRIED, _SHOTGUN_CARRIED_HAND = _tilted(
    _SHOTGUN[:-1] + ["..kk...kkk......"], _SHOTGUN_HAND, -1)

# Broken open to load: the stock under the arm, the barrels tipped down
# ahead and the open breech up by the free hand, where the round goes.
_SHOTGUN_OPEN = [
    ".......kk.....",
    "......kkgk....",
    ".kWWWWkSSgk...",
    ".kwwwwkk.kGgk.",
    "..kkkk....kGgk",
    "...........kk.",
]
_SHOTGUN_OPEN_HAND = (8, 2)

SHOTGUN = dict(
    two_handed=True,
    rest=(_SHOTGUN_CARRIED, 'hand', _SHOTGUN_CARRIED_HAND),
    draw=(_SHOTGUN, 'hand', _SHOTGUN_HAND),
    aim=(_SHOTGUN, 'hand', _SHOTGUN_HAND),
    kick=(_SHOTGUN_KICK, 'hand', _SHOTGUN_KICK_HAND),
    reload=(_SHOTGUN_OPEN, 'hand', _SHOTGUN_OPEN_HAND),
    # A red shell with a brass head.
    round=["R"],
    palette=dict(k='1E1714', G='9EA4AE', g='4E535C', w='6E3F22', W='9A6236',
                 R='B8352B', r='D9A441'),
)

WEAPONS = {
    'revolver': REVOLVER,
    'shotgun': SHOTGUN,
}
