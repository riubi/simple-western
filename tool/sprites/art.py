"""The fighters' text art.

Frames are 32x32 with the feet on row 28 and the body centred between
columns 10 and 21, so it stays put when the sprite is flipped. Every hero
faces right.

Letters are colour roles; each hero's palette colours them:

    k outline        H h  hat, its band     S s  skin, its shade
    F hair or beard  C c  shirt             V v  vest or coat
    B belt           Y    buckle, badge     G g  gun metal, dark metal
    w gun grip       P p  near, far leg     O o  near, far boot
    R cartridge      A    scarf

A pose is drawn once for every hero. Its `body` starts at BODY_AT and the
hero's head goes on top at HEAD_AT, moved by `head`. A pose can also send
the hat its own way with `hat`, mark where a badge goes with `chest`, or
draw the whole frame itself as `art`, from row `top` down, when the head
lies on the ground.
"""

HEAD_AT = (8, 13)
BODY_AT = (4, 20)

# The first rows of a head are its hat, down to the brim; the rest is the
# face.
HAT_ROWS = 5

# --- Heads -----------------------------------------------------------------
# 16 columns from column 8, 9 rows from row 13. The brim is on row 17.

HEADS = {
    'drifter': [
        "......kkkkk.....",
        ".....kHhkHk.....",
        ".....kHHhHk.....",
        ".....kHHHHHk....",
        "..kkkHHHHHHkkk..",
        "....kskSSsskk...",
        "....kSkSFFFFk...",
        ".....kFFSSSFFk..",
        "......kFFFFFk...",
    ],
    'outlaw': [
        "......kkkk......",
        "......khHk......",
        ".....kHhHHk.....",
        ".....kHHHHHk....",
        "..kkkHHHHHHkkk..",
        "....kskSSSssk...",
        "....kSkSFFFFk...",
        ".....kFFFFFFk...",
        "......kkkkkk....",
    ],
    'sheriff': [
        ".....kkkkkk.....",
        "....kHHHhHHk....",
        "....kHHHHHHk....",
        "....khhhhhhk....",
        ".kkkHHHHHHHHkkk.",
        "....kFssFFsk....",
        "....kFSSSkSSk...",
        "....kFSSFFFFk...",
        ".....kkSFSFk....",
    ],
    'bandit': [
        "......kkkkk.....",
        ".....kHHHHHk....",
        ".....kHHHHHk....",
        ".....khhhhhk....",
        "..kkkHHHHHHHkk..",
        "....kskSSSSk....",
        "....kSkSSSSSk...",
        "....kAAAAAAAk...",
        ".....kAAAAAk....",
    ],
    'ranger': [
        "......kkkkk.....",
        ".....kHhHHHk....",
        ".....kHHHHHk....",
        ".....khhhhhk....",
        "..kkkHHHHHHHkk..",
        "....kFkSSSSk....",
        "....kFkSSSSSk...",
        "....kFSSFFFSk...",
        ".....kkSSSSk....",
    ],
}

# --- Poses -----------------------------------------------------------------
# Body art: 24 columns from column 4 (column 16 is the 13th letter) and
# 9 rows from row 20.

_STAND_LEGS = [
    "........kppkkPBk........",
    "........kpk..kPk........",
    ".......kook..kOOk.......",
]

_WIDE_LEGS = [
    "........kppkkPPk........",
    ".......kppk..kPPk.......",
    "......kook....kOOk......",
]

_STAND = dict(chest=(14, 22), body=[
    "........................",
    "........kVVCCVVk........",
    ".......kVVVCCVVVk.......",
    ".......kVkVCCVkVk.......",
    ".......kSkVCCVkSk.......",
    "........kBBYBBwk........",
] + _STAND_LEGS)

# Breathing in: shoulders and head up a pixel.
_BREATH_IN = dict(head=(0, -1), chest=(14, 21), body=[
    "........kVVCCVVk........",
    ".......kVVVCCVVVk.......",
    ".......kVkVCCVkVk.......",
    ".......kVkVCCVkVk.......",
    ".......kSkVCCVkSk.......",
    "........kBBYBBwk........",
] + _STAND_LEGS)

IDLE = [_STAND, _BREATH_IN]

# A run, as the players move fast: leaning forward, the body bobbing, the
# legs passing under it and both feet off the ground between steps. Steps
# land on the first and fourth frames.
_RUN_ARMS_BACK = [
    "........................",
    ".........kVVCCVVk.......",
    "........kVVVCCVVVk......",
    ".......kSkVCCVVkVk......",
    "........kkVCCVkSk.......",
    ".........kBBYBBwk.......",
]

_RUN_ARMS_FRONT = [
    "........................",
    ".........kVVCCVVk.......",
    "........kVVVCCVVVkk.....",
    "........kVkVCCVVkVSk....",
    "........kSkVCCVVkkk.....",
    ".........kBBYBBwk.......",
]

# Down after a step: the shoulders and head drop a pixel.
_RUN_DOWN = [
    "........................",
    "........................",
    ".........kVVCCVVk.......",
    "........kVVVCCVVVk......",
    "........kSkVCCVkSk......",
    ".........kBBYBBwk.......",
]

RUN = [
    # The near foot lands ahead.
    dict(head=(1, 0), chest=(15, 22), body=_RUN_ARMS_BACK + [
        ".........kppkPPk........",
        "........kpk...kPPk......",
        ".......kook....kOOk.....",
    ]),
    # Down on the near leg as the far knee comes through.
    dict(head=(1, 1), chest=(15, 23), body=_RUN_DOWN + [
        ".........kPPkppk........",
        "..........kPPkook.......",
        "..........kOOk..........",
    ]),
    # Pushing off: the near leg trails, the far one reaches ahead.
    dict(head=(1, -1), chest=(15, 21), body=_RUN_ARMS_FRONT[1:] + [
        ".........kPPkppk........",
        "........kPPk..kppk......",
        ".......kOOk....kook.....",
        "........................",
    ]),
    # The far foot lands ahead.
    dict(head=(1, 0), chest=(15, 22), body=_RUN_ARMS_FRONT + [
        ".........kPPkppk........",
        "........kPk...kppk......",
        ".......kOOk....kook.....",
    ]),
    # Down on the far leg as the near knee comes through.
    dict(head=(1, 1), chest=(15, 23), body=_RUN_DOWN + [
        ".........kppkPPk........",
        "..........kppkOOk.......",
        "..........kook..........",
    ]),
    # Pushing off: the far leg trails, the near one reaches ahead.
    dict(head=(1, -1), chest=(15, 21), body=_RUN_ARMS_BACK[1:] + [
        ".........kppkPPk........",
        "........kppk..kPPk......",
        ".......kook....kOOk.....",
        "........................",
    ]),
]

# The revolver, facing right, as it is held: a dark cylinder and frame at
# the hand, the barrel on top of them and the grip down from the hand. A
# light stripe alone reads as a blade, so the dark cylinder is what makes it
# a gun. The hand is at column 1, row 2.
_GUN = [
    "..kkkkk.",
    ".kggGGGk",
    ".Sggkkk.",
    "kwgk....",
    "kwk.....",
    ".k......",
]
_GUN_HAND = (1, 2)


def _rotated_up(art):
    """The art turned a quarter left, so a gun points up."""
    width = len(art[0])
    return [
        "".join(row[width - 1 - i] for row in art) for i in range(width)
    ]


# Muzzle up, for reloading; the hand is at column 2, row 6.
_GUN_UP = _rotated_up(_GUN)
_GUN_UP_HAND = (_GUN_HAND[1], len(_GUN[0]) - 1 - _GUN_HAND[0])


def _gun(hand_x, hand_y, art=_GUN, hand=_GUN_HAND):
    """The gun drawn over the fighter with the hand at (hand_x, hand_y)."""
    return (hand_x - hand[0], hand_y - hand[1], art)


# Arm straight out at shoulder height, the hand on column 21 of row 22. The
# barrel is on row 21 and its muzzle at the right edge of column 27.
_AIM = dict(chest=(14, 22), over=[_gun(21, 22)], body=[
    "........................",
    "........kVVCCVVkkk......",
    ".......kVVVCCVVVVSk.....",
    ".......kVkVCCVVkkk......",
    ".......kSkVCCVk.........",
    "........kBBYBBBk........",
] + _WIDE_LEGS)

SHOOT = [
    # Drawing: the gun comes up from the holster, level at the belly.
    dict(chest=(14, 22), over=[_gun(20, 23)], body=[
        "........................",
        "........kVVCCVVk........",
        ".......kVVVCCVVVkk......",
        ".......kVkVCCVVVSk......",
        ".......kSkVCCVkkk.......",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    _AIM,
    # Firing: the game draws the flash at the muzzle.
    _AIM,
    # The kick throws the hand up and back.
    dict(head=(-1, 0), chest=(13, 22), over=[_gun(20, 21)], body=[
        "........................",
        "........kVVCCVVVS.......",
        ".......kVVVCCVVVkk......",
        ".......kVkVCCVVkk.......",
        ".......kSkVCCVk.........",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    _AIM,
]

# Reloading: the revolver held up in front, the head bent over it while the
# free hand brings a cartridge from the belt to the cylinder. The gun is
# drawn over the head, with the hand on column 23 of row 22.
_RELOAD_GUN = _gun(23, 22, _GUN_UP, _GUN_UP_HAND)

_HOLDING_UP = [
    "........................",
    "........kVVCCVVk..kk....",
    ".......kVVVCCVVVkkSSk...",
    ".......kVkVCCVVkVVkkk...",
]

RELOAD = [
    # Bringing the gun up.
    dict(head=(0, 1), chest=(14, 22), over=[_RELOAD_GUN], body=_HOLDING_UP + [
        ".......kSkVCCVVVk.......",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    # The free hand takes a cartridge from the belt.
    dict(head=(0, 1), chest=(14, 22), over=[_RELOAD_GUN], body=_HOLDING_UP + [
        ".......kVkVCCVVVk.......",
        "........kSRYBBBk........",
    ] + _WIDE_LEGS),
    # ... and pushes it into the cylinder.
    dict(head=(0, 1), chest=(14, 22), over=[_RELOAD_GUN, (21, 21, ["R"])], body=[
        "........................",
        "........kVVCCVkSSk......",
        ".......kVVVVVVVkkkSSk...",
        ".......kVkVCCVVkVVkkk...",
        ".......kkkVCCVVVk.......",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
]

# On the back, behind where the feet were, with the boots up.
_LYING = [
    "...kkk...kkkk...................",
    "..kSSFk.kVVCCk......kk..........",
    ".kSSFFkkVVVCCVkkkkkkOOk.........",
    ".kSFFFkSVVVCCVBBPPPPkOk.........",
    "..kkkkkkkkkkkkkkkkkkkk..........",
]

# Shot from the front, a fighter falls on the back: thrown back, staggering,
# down on the knees, falling, a bounce on the ground, still. The hat flies
# off and drops about where the fighter stood, ahead of the boots.
DEATH = [
    # Hit: thrown back, arms up, the hat lifting.
    dict(head=(-1, 0), hat=(-1, -1), body=[
        "........................",
        ".......kVVCCVVk.........",
        "......kVVVCCVVVk.kk.....",
        ".....kSkVVCCVVkkSk......",
        "......kkVCCVVk..........",
        ".......kBBYBBk..........",
    ] + _WIDE_LEGS),
    # Staggering back, the knees giving.
    dict(head=(-2, 1), hat=(-1, -5), body=[
        "........................",
        "........................",
        "......kVVCCVVk..........",
        ".....kVVVCCVVVk.kk......",
        "....kSkVVCCVVkkSk.......",
        "......kBBYBBBk..........",
        "......kppkkPPk..........",
        ".....kppk...kPPk........",
        "....kook.....kOOk.......",
    ]),
    # On the knees.
    dict(head=(-2, 3), hat=(2, -4), body=[
        "........................",
        "........................",
        "........................",
        "........................",
        "......kVVCCVVk..........",
        ".....kVVVCCVVVk.........",
        "....kSkVkCCVkkSk........",
        ".....kBBkPPPPPPk........",
        "....kookkkkkkOOk........",
    ]),
    # Falling back.
    dict(top=20, hat=(6, 3), art=[
        "................................",
        "....kkk.........................",
        "...kSSFk........................",
        "...kSFFkkk......................",
        "....kkVVCCkk....................",
        ".....kVVCCVVkk..................",
        "......kkBYBPPPkk................",
        "........kkkkkPPPk.kk............",
        "...........kkkkOOOkOOk..........",
    ]),
    # Hitting the ground and bouncing up a little.
    dict(top=23, hat=(10, 11), art=_LYING),
    # Still.
    dict(top=24, hat=(10, 11), art=_LYING),
]

POSES = {
    'idle': IDLE,
    'run': RUN,
    'shoot': SHOOT,
    'reload': RELOAD,
    'death': DEATH,
}

# --- Heroes ----------------------------------------------------------------

_COMMON = dict(R='D9A441')

PALETTES = {
    # Player one: brown hat, black beard, brown coat.
    'drifter': dict(
        _COMMON, k='231617', H='502D16', h='382013', S='E8C6AF', s='AB8272',
        F='231617', C='E7DCD4', c='B8ADA5', V='714020', v='402412',
        B='2E1D14', Y='C9A227', G='A7ACB9', g='5E6270', w='6B4022',
        P='7C584A', p='5A3E34', O='4A2C18', o='2B1A10', A='B03A2E',
    ),
    # Player two: grey hat, maroon shirt, jeans.
    'outlaw': dict(
        _COMMON, k='1B1F21', H='394449', h='26292C', S='E8C6AF', s='C5856D',
        F='1B1F21', C='6B2E3E', c='532932', V='5D4A43', v='3E302C',
        B='2A1E1A', Y='B8B8B8', G='8C9AA6', g='4F5A63', w='6A3D3B',
        P='2F6383', p='21476A', O='6A3D3B', o='3E2422', A='6B2E3E',
    ),
    # An old lawman: cream hat, grey hair, a drooping grey moustache and a
    # bushy brow, black vest with a gold star.
    'sheriff': dict(
        _COMMON, k='241A14', H='D9C08C', h='8A6A3A', S='E8C6AF', s='B98A6E',
        F='BDBAB4', C='EFEDE6', c='BDB8AC', V='2B2A2E', v='1A191C',
        B='3B2A1E', Y='F2C94C', G='B4BAC4', g='5E6270', w='7A4A26',
        P='6E6A64', p='4E4A45', O='2B2018', o='161010', A='F2C94C',
    ),
    # A masked robber: black hat, red bandana, dark duster.
    'bandit': dict(
        _COMMON, k='141414', H='2A2A30', h='55555E', S='D9A88A', s='A8775C',
        F='141414', C='4A4F5A', c='33373F', V='3A2F28', v='241D18',
        B='1E1A16', Y='9A9AA0', G='9AA3AE', g='4C525C', w='5A3420',
        P='5B4636', p='3F3026', O='1E1A16', o='0E0C0A', A='B3322B',
    ),
    # A ranger: olive hat, red hair, blue shirt.
    'ranger': dict(
        _COMMON, k='1F1A17', H='6B7A4A', h='3F4A2A', S='F0CDB4', s='C89A80',
        F='B5532A', C='3F78A8', c='2C5A80', V='8A6A42', v='5E4A30',
        B='3A2A1C', Y='C9A227', G='A7ACB9', g='5E6270', w='6B4022',
        P='7A6A55', p='57493A', O='5A3A22', o='33210F', A='B5532A',
    ),
}

# What some heroes wear on the chest, at a pose's `chest`.
BADGES = {'sheriff': 'Y'}
