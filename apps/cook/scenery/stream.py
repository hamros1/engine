"""The stream, and what is at it: a bridge of boards, banks of stones that somebody laid, two ways out of the bed, a bucket and a rod."""
import math

from gate import PAPER
from hand import BLACK, GLOW, GOLD, LANTERN, PALE, RED, STONE, STRAW, WOOD, piece, worn
from street import CLOTH, IRON, NEW, ROPE, wood

DEEP, RIPPLE, LIGHT = (0.15, 0.19, 0.50), (0.17, 0.225, 0.55), (0.31, 0.39, 0.76)


def bridge():
    """Its deck is where the ramps of map_solids.txt are: 1.7 high in its middle, and on the ground 7 yards away from it."""
    name = "bridge"

    def high(x):
        return 1.7 - 1.55 * (x / 6.8) ** 2
    piece(name, "box", (0, 0, 1.30), (13.7, 4.2, 0.26), BLACK, brush=0.2, bend=-1.55)
    for i in range(23):
        x = -6.6 + 0.6 * i
        wide = 4.44 + 0.10 * math.sin(i * 2.3)
        # light enough that a dark fighter shows on it
        board = NEW if i in (7, 16) else (0.50, 0.34, 0.26) if i % 4 == 2 else (0.46, 0.30, 0.23)
        wood(name, (x, 0.05 * math.sin(i * 5.1), high(x) - 0.125 - 0.012 * (i % 3 == 1)), (0.565, wide, 0.125), board, chip=0.06, brush=0.34, pitch=math.degrees(math.atan(-3.1 * x / 46.24)))
    for side in (-1, 1):
        y = 2.35 * side
        piece(name, "box", (0, y, 1.2), (14.2, 0.35, 0.6), RED, brush=0.22, bend=-1.6)
        piece(name, "box", (0, y, 2.75), (14.2, 0.2, 0.2), RED, brush=0.22, crook=0.03, bend=-1.6)
        piece(name, "box", (0, y, 2.2), (14.2, 0.12, 0.12), RED, brush=0.22, crook=0.04, bend=-1.6)
        for i, x in enumerate((-6.75, -4.5, -2.25, 0, 2.25, 4.5, 6.75)):
            slip = 0.04 * math.sin(i * 3.7 + side)
            foot = 1.35 - 1.5 * (x / 6.75) ** 2
            piece(name, "box", (x, y, foot), (0.29, 0.29, 1.75), RED, brush=0.24, chip=0.07, lean=(slip, 0.0, 0.0))
            if (i, side) != (4, 1):         # one knob is gone since long ago
                piece(name, "ball", (x + slip, y, foot + 1.7), (0.42, 0.42, 0.5), GOLD, brush=0.22, sides=9)
        for x in (-2.6, 2.6):
            piece(name, "column", (x, 1.9 * side, -2.2), (0.5, 0.5, 3.2), RED, brush=0.25, crook=0.05, sides=9)
            worn(name, "moss", (x, 1.9 * side, -0.6), (1.0, 1.0, 1.7), 1)
        # no paint is left where hands lie on the rail, and moss is where it stands on the bank
        worn(name, "bare", (-1.2 * side, y, 2.86), (5.5, 0.6, 0.5), 0.9)
        worn(name, "moss", (6.6 * side, y, 0.05), (1.8, 0.9, 1.1), 1)
    # a post that broke is held by rope
    wood(name, (-4.5, -2.56, 0.75), (0.16, 0.14, 1.6), NEW, chip=0.03)
    for z in (1.05, 1.95):
        piece(name, "box", (-4.5, -2.44, z), (0.37, 0.44, 0.09), ROPE, brush=0.35, chip=0.02)
    for i in range(5):                      # where everybody walks
        worn(name, "bare", (-5 + 2.5 * i, 0.4 * math.sin(i * 2.0), high(-5 + 2.5 * i)), (2.6, 2.4, 0.8), 0.62)


def bank():
    """Eight yards of it, many times in a row. No two stones are of one size, and the wall under them stands in the water."""
    name = "bank"
    at = -4.0
    for i, long in enumerate((1.55, 1.05, 1.4, 0.9, 1.7, 1.4)):
        aside = 0.05 * math.sin(i * 4.3)
        piece(name, "box", (aside, at + long / 2, -0.05), (0.93 + 0.08 * math.sin(i * 2.9), long - 0.07, 0.30 - 0.035 * (i % 3)), PALE if i in (1, 4) else STONE, brush=0.22, chip=0.13, top=0.93,
            turn=1.8 * math.sin(i * 5.7))
        at += long
    piece(name, "box", (0, 0, -1.2), (0.7, 8.02, 1.2), STONE, brush=0.2)
    for i, (y, z, long) in enumerate(((-3.1, -0.62, 1.5), (-1.3, -0.6, 1.8), (0.8, -0.63, 1.9), (2.9, -0.6, 1.7), (-2.2, -1.15, 1.8), (0.0, -1.15, 2.0), (2.2, -1.15, 1.9))):
        piece(name, "box", (0.02 * math.sin(i * 3.3), y, z), (0.80, long, 0.5), PALE if i % 4 == 2 else STONE, brush=0.24, chip=0.1)
    worn(name, "moss", (0, -2.2, -0.55), (1.6, 3.6, 0.9), 1)
    worn(name, "moss", (0, 1.4, -0.65), (1.6, 3.0, 0.7), 0.9)
    worn(name, "moss", (0.1, 3.4, 0.2), (1.3, 1.6, 0.5), 0.85)


def way_up(name, x, y, towards, wide=5):
    """Steps out of the bed: seven broad pale stones on the ramp of map_solids.txt, which rises 2 in 3.2. Towards: 1 east, -1 west."""
    for i in range(7):
        share = (i + 0.5) / 7
        z = -2 + 2 * share
        along = x + towards * (-1.6 + 3.2 * share)
        piece(name, "box", (along, y + 0.1 * math.sin(i * 3.1), z - 0.5), (0.52, wide - 0.3 - 0.25 * (i % 2), 0.53), PALE, brush=0.2, chip=0.14, turn=1.5 * math.sin(i * 2.2))
    worn(name, "moss", (x - 0.6 * towards, y - 0.4 * wide, -1.0), (3.0, 0.32 * wide, 1.3), 1)
    worn(name, "moss", (x - 0.4 * towards, y + 0.44 * wide, -1.0), (2.6, 0.24 * wide, 1.3), 0.9)
    # a low stone at each side of the uppermost step, with a small light in it, that one sees from the water
    for side in (-1, 1):
        at, far = x + 1.75 * towards, y + (wide / 2 - 0.05) * side
        piece(name, "box", (at, far, -0.1), (0.62, 0.55, 0.40), STONE, brush=0.24, chip=0.12, turn=6.0 * side)
        piece(name, "box", (at, far, 0.3), (0.40, 0.38, 0.17), GLOW, glows=True)
        piece(name, "box", (at, far, 0.47), (0.66, 0.60, 0.12), PALE, brush=0.22, chip=0.10, turn=-5.0 * side)


def water():
    """Night-blue, with darker and lighter runs along the stream, and petals that came down it."""
    name = "water"
    piece(name, "box", (0, 0, -0.1), (8.2, 72, 0.1), DEEP, brush=0.10)
    for i in range(15):
        piece(name, "column", (2.6 * math.sin(i * 2.4), -33 + 4.7 * i, -0.02), (1.5 + 0.7 * math.sin(i * 1.7), 6.0 + 1.8 * math.sin(i * 3.1), 0.022 + 0.0006 * (i % 3)), RIPPLE, brush=0.08, chip=0.35, sides=14,
            turn=4.0 * math.sin(i * 5.0))
    for i in range(34):                     # light on small waves, each a stroke with two points
        piece(name, "column", (3.3 * math.sin(i * 2.17 + 0.4), -33.3 + 2.0 * i, 0.004), (0.08 + 0.05 * abs(math.sin(i * 1.3)), 2.0 + 0.9 * math.sin(i * 4.1), 0.012), LIGHT, sides=4, glows=True, turn=2.5 * math.sin(i * 3.0))
    for i in range(26):                     # petals gather where the water is slow
        side = 1 if i % 3 else -1
        piece(name, "column", (side * (3.35 - 0.75 * abs(math.sin(i * 1.9))), -9 + 0.75 * i + 0.8 * math.sin(i * 2.6), 0.0), (0.2, 0.13, 0.016), (0.98, 0.56, 0.72) if i % 4 else (0.76, 0.36, 0.61), sides=5,
            turn=float(37 * i % 180))


def glade(name, colour, half, long, many):
    """A light that lies on moving water: strokes across it, longest in the middle, broken here and there, each with two points."""
    for i in range(many):
        at = -1 + 2 * (i + 0.5) / many
        wide = long * math.sqrt(1 - at * at) * (0.82 + 0.18 * math.sin(i * 2.7))
        y, tall = half * at, 0.62 * 2 * half / many
        slip = 0.16 * math.sin(i * 1.9) * long
        if i % 3 == 1:              # broken in two
            piece(name, "column", (y, slip - 0.30 * wide, 0.01), (tall, 0.52 * wide, 0.015), colour, sides=6, glows=True)
            piece(name, "column", (y, slip + 0.33 * wide, 0.01), (0.7 * tall, 0.36 * wide, 0.015), colour, sides=6, glows=True)
        else:
            piece(name, "column", (y, slip, 0.01), (tall, wide, 0.015), colour, sides=6, glows=True)


def water_bucket():
    name = "water_bucket"
    piece(name, "column", (0, 0, 0), (0.46, 0.46, 0.44), (0.47, 0.32, 0.21), brush=0.35, sides=11, top=1.16)
    for z, wide in ((0.08, 0.49), (0.32, 0.545)):
        piece(name, "column", (0, 0, z), (wide, wide, 0.045), IRON, brush=0.2, sides=11)
    piece(name, "column", (0, 0, 0.40), (0.45, 0.45, 0.045), RIPPLE, brush=0.1, sides=11)
    piece(name, "hoop", (0, 0, 0.22), (0.56, 0.028, 0.56), ROPE, round=180.0, sides=5, brush=0.2, turn=20.0)
    # what was spilled on the way
    for x, y, wide in ((-0.55, 0.16, 0.42), (-0.95, -0.05, 0.24)):
        piece(name, "column", (x, y, 0.002), (wide, wide * 0.7, 0.012), (0.24, 0.34, 0.44), brush=0.08, chip=0.05, sides=8)
    piece(name, "rod", (0.52, -0.2, 0.03), (0.62, 0.05, 0.05), WOOD, brush=0.3, sides=6, turn=65.0)
    piece(name, "column", (0.64, 0.08, 0), (0.2, 0.2, 0.15), (0.55, 0.38, 0.24), brush=0.3, sides=9, top=1.1)


def fishing_rod():
    """Laid over a stone, its line in the water. Nobody is in a hurry. +x is towards the water."""
    name = "fishing_rod"
    piece(name, "rod", (0.9, 0, 0.52), (4.2, 0.055, 0.05), (0.62, 0.50, 0.28), brush=0.3, crook=0.05, sides=6, climb=1.35, top=0.35)
    piece(name, "box", (2.98, 0, -0.74), (0.012, 0.012, 1.98), PAPER)
    piece(name, "ball", (2.98, 0, -0.80), (0.14, 0.14, 0.18), CLOTH, brush=0.1, sides=8)
    piece(name, "column", (2.98, 0, -0.745), (0.55, 0.55, 0.012), LIGHT, sides=12, glows=True)
    # a basket with the catch, and a mat to sit on
    piece(name, "column", (-0.95, 0.62, 0), (0.44, 0.40, 0.34), STRAW, brush=0.4, sides=9, top=1.18)
    piece(name, "ball", (-0.98, 0.60, 0.24), (0.13, 0.5, 0.15), (0.62, 0.68, 0.78), brush=0.25, sides=8, turn=35.0, roll=28.0)
    piece(name, "box", (-1.0, -0.35, 0), (0.85, 0.75, 0.05), STRAW, brush=0.35, crook=0.02, chip=0.06, turn=12.0)


def stream():
    bridge()
    bank()
    water()
    glade("moon_glade", GLOW, 2.8, 2.6, 11)
    glade("lamp_glade", LANTERN, 1.1, 0.95, 7)
    water_bucket()
    fishing_rod()
