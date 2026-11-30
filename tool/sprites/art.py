"""The fighters' text art.

Frames are 32x32 with the feet on row 28 and the body centred between
columns 10 and 21, so it stays put when the sprite is flipped. Every hero
faces right.

Letters are colour roles; each hero's palette colours them:

    k outline        H h  hat, its band     S s  skin, its shade
    F hair or beard  C c  shirt             V v  vest or coat
    B belt           Y    buckle, badge     P p  near, far leg
    O o  near, far boot                     A    scarf

A pose is drawn once for every hero. Its `body` starts at BODY_AT and the
hero's head goes on top at HEAD_AT, moved by `head`. A pose can also send
the hat its own way with `hat`, mark where a badge goes with `chest`, or
draw the whole frame itself as `art`, from row `top` down, when the head
lies on the ground.

The gun isn't drawn here: weapons.py draws it in a sheet of its own, laid
over the fighter's frame for frame, so any fighter can carry any gun. A
pose that shows a gun says where and how it is held:

    gun    how: 'rest' holstered or carried, 'draw' coming up level at the
           belly, 'aim' level at the shoulder, 'kick' thrown up by the
           shot, 'reload' held up in front to load
    hand   the near hand, which holds a drawn gun
    belt   where a holstered gun's grip shows, for a gun at rest
    round  where the free hand holds a round while reloading

A long gun is shot in both hands: SHOOT_TWO_HANDED is the shot with the
far hand forward, on the gun's fore-end, where the gun leaves it a gap.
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

_STAND = dict(chest=(14, 22), gun='rest', hand=(19, 24), belt=(18, 25), body=[
    "........................",
    "........kVVCCVVk........",
    ".......kVVVCCVVVk.......",
    ".......kVkVCCVkVk.......",
    ".......kSkVCCVkSk.......",
    "........kBBYBBBk........",
] + _STAND_LEGS)

# Breathing in: shoulders and head up a pixel.
_BREATH_IN = dict(head=(0, -1), chest=(14, 21), gun='rest', hand=(19, 24),
                  belt=(18, 25), body=[
    "........kVVCCVVk........",
    ".......kVVVCCVVVk.......",
    ".......kVkVCCVkVk.......",
    ".......kVkVCCVkVk.......",
    ".......kSkVCCVkSk.......",
    "........kBBYBBBk........",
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
    ".........kBBYBBBk.......",
]

_RUN_ARMS_FRONT = [
    "........................",
    ".........kVVCCVVk.......",
    "........kVVVCCVVVkk.....",
    "........kVkVCCVVkVSk....",
    "........kSkVCCVVkkk.....",
    ".........kBBYBBBk.......",
]

# Down after a step: the shoulders and head drop a pixel.
_RUN_DOWN = [
    "........................",
    "........................",
    ".........kVVCCVVk.......",
    "........kVVVCCVVVk......",
    "........kSkVCCVkSk......",
    ".........kBBYBBBk.......",
]

RUN = [
    # The near foot lands ahead.
    dict(head=(1, 0), chest=(15, 22), gun='rest',
         hand=(19, 24), belt=(19, 25), body=_RUN_ARMS_BACK + [
        ".........kppkPPk........",
        "........kpk...kPPk......",
        ".......kook....kOOk.....",
    ]),
    # Down on the near leg as the far knee comes through.
    dict(head=(1, 1), chest=(15, 23), gun='rest',
         hand=(20, 24), belt=(19, 25), body=_RUN_DOWN + [
        ".........kPPkppk........",
        "..........kPPkook.......",
        "..........kOOk..........",
    ]),
    # Pushing off: the near leg trails, the far one reaches ahead.
    dict(head=(1, -1), chest=(15, 21), gun='rest',
         hand=(22, 22), belt=(19, 24), body=_RUN_ARMS_FRONT[1:] + [
        ".........kPPkppk........",
        "........kPPk..kppk......",
        ".......kOOk....kook.....",
        "........................",
    ]),
    # The far foot lands ahead.
    dict(head=(1, 0), chest=(15, 22), gun='rest',
         hand=(22, 23), belt=(19, 25), body=_RUN_ARMS_FRONT + [
        ".........kPPkppk........",
        "........kPk...kppk......",
        ".......kOOk....kook.....",
    ]),
    # Down on the far leg as the near knee comes through.
    dict(head=(1, 1), chest=(15, 23), gun='rest',
         hand=(20, 24), belt=(19, 25), body=_RUN_DOWN + [
        ".........kppkPPk........",
        "..........kppkOOk.......",
        "..........kook..........",
    ]),
    # Pushing off: the far leg trails, the near one reaches ahead.
    dict(head=(1, -1), chest=(15, 21), gun='rest',
         hand=(19, 23), belt=(19, 24), body=_RUN_ARMS_BACK[1:] + [
        ".........kppkPPk........",
        "........kppk..kPPk......",
        ".......kook....kOOk.....",
        "........................",
    ]),
]

# Arm straight out at shoulder height, the hand on column 21 of row 22.
_AIM = dict(chest=(14, 22), gun='aim', hand=(21, 22), body=[
    "........................",
    "........kVVCCVVkkk......",
    ".......kVVVCCVVVVSk.....",
    ".......kVkVCCVVkkk......",
    ".......kSkVCCVk.........",
    "........kBBYBBBk........",
] + _WIDE_LEGS)

SHOOT = [
    # Drawing: the gun comes up from the holster, level at the belly.
    dict(chest=(14, 22), gun='draw', hand=(20, 23), body=[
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
    dict(head=(-1, 0), chest=(13, 22), gun='kick', hand=(20, 21), body=[
        "........................",
        "........kVVCCVVVS.......",
        ".......kVVVCCVVVkk......",
        ".......kVkVCCVVkk.......",
        ".......kSkVCCVk.........",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    _AIM,
]

# The shot of a long gun: the far arm reaches forward under the near one to
# hold the fore-end from below, instead of hanging at the side.
_AIM_TWO_HANDED = dict(_AIM, body=[
    "........................",
    "........kVVCCVVkkk......",
    ".......kVVVCCVVVVSk.....",
    ".......kVVVCCVvvvvvSk...",
    ".......kVVVCCVkkkkkk....",
    "........kBBYBBBk........",
] + _WIDE_LEGS)

SHOOT_TWO_HANDED = [
    dict(SHOOT[0], body=[
        "........................",
        "........kVVCCVVk........",
        ".......kVVVCCVVVkk......",
        ".......kVVVCCVVVSk......",
        ".......kVVVCCVvvvvSk....",
        "........kBBYBBBkkkk.....",
    ] + _WIDE_LEGS),
    _AIM_TWO_HANDED,
    _AIM_TWO_HANDED,
    # The kick throws both hands up.
    dict(SHOOT[3], body=[
        "........................",
        "........kVVCCVVVS.Sk....",
        ".......kVVVCCVVvvvkk....",
        ".......kVVVCCVkkkk......",
        ".......kVVVCCVk.........",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    _AIM_TWO_HANDED,
]

# Reloading: the gun held up in front, the head bent over it while the free
# hand brings a round from the belt to the gun. The near hand is on column
# 23 of row 22, and the gun is drawn over the head.
_HOLDING_UP = [
    "........................",
    "........kVVCCVVk..kk....",
    ".......kVVVCCVVVkkSSk...",
    ".......kVkVCCVVkVVkkk...",
]

_RELOADING = dict(head=(0, 1), chest=(14, 22), gun='reload', hand=(23, 22))

RELOAD = [
    # Bringing the gun up.
    dict(_RELOADING, body=_HOLDING_UP + [
        ".......kSkVCCVVVk.......",
        "........kBBYBBBk........",
    ] + _WIDE_LEGS),
    # The free hand takes a round from the belt.
    dict(_RELOADING, round=(14, 25), body=_HOLDING_UP + [
        ".......kVkVCCVVVk.......",
        "........kSBYBBBk........",
    ] + _WIDE_LEGS),
    # ... and pushes it into the gun.
    dict(_RELOADING, round=(21, 21), body=[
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
    'shoot-two-handed': SHOOT_TWO_HANDED,
    'reload': RELOAD,
    'death': DEATH,
}

# --- Heroes ----------------------------------------------------------------

PALETTES = {
    # Player one: brown hat, black beard, brown coat.
    'drifter': dict(
        k='231617', H='502D16', h='382013', S='E8C6AF', s='AB8272',
        F='231617', C='E7DCD4', c='B8ADA5', V='714020', v='402412',
        B='2E1D14', Y='C9A227', P='7C584A', p='5A3E34', O='4A2C18',
        o='2B1A10', A='B03A2E',
    ),
    # Player two: grey hat, maroon shirt, jeans.
    'outlaw': dict(
        k='1B1F21', H='394449', h='26292C', S='E8C6AF', s='C5856D',
        F='1B1F21', C='6B2E3E', c='532932', V='5D4A43', v='3E302C',
        B='2A1E1A', Y='B8B8B8', P='2F6383', p='21476A', O='6A3D3B',
        o='3E2422', A='6B2E3E',
    ),
    # An old lawman: cream hat, grey hair, a drooping grey moustache and a
    # bushy brow, black vest with a gold star.
    'sheriff': dict(
        k='241A14', H='D9C08C', h='8A6A3A', S='E8C6AF', s='B98A6E',
        F='BDBAB4', C='EFEDE6', c='BDB8AC', V='2B2A2E', v='1A191C',
        B='3B2A1E', Y='F2C94C', P='6E6A64', p='4E4A45', O='2B2018',
        o='161010', A='F2C94C',
    ),
    # A masked robber: black hat, red bandana, dark duster.
    'bandit': dict(
        k='141414', H='2A2A30', h='55555E', S='D9A88A', s='A8775C',
        F='141414', C='4A4F5A', c='33373F', V='3A2F28', v='241D18',
        B='1E1A16', Y='9A9AA0', P='5B4636', p='3F3026', O='1E1A16',
        o='0E0C0A', A='B3322B',
    ),
    # A ranger: olive hat, red hair, blue shirt.
    'ranger': dict(
        k='1F1A17', H='6B7A4A', h='3F4A2A', S='F0CDB4', s='C89A80',
        F='B5532A', C='3F78A8', c='2C5A80', V='8A6A42', v='5E4A30',
        B='3A2A1C', Y='C9A227', P='7A6A55', p='57493A', O='5A3A22',
        o='33210F', A='B5532A',
    ),
}

# The teams' colours, worn over every hero's own vest or coat, so which side
# a fighter is on shows at a glance. The game's health bars show the same
# colours (lib/config/team.dart).
TEAMS = {
    'blue': dict(V='3478DC', v='1F4E99'),
    'red': dict(V='CE3A30', v='8A2018'),
}

# What some heroes wear on the chest, at a pose's `chest`.
BADGES = {'sheriff': 'Y'}
