"""The gate of the shrine, its lamps, its stairs, the wall beside them and the slabs behind it."""
import math

from hand import BLACK, GLOW, GOLD, LANTERN, OUT, PALE, PAPER, RED, RIB, STONE, STRAW, piece, worn


def lantern(thing, y, top, how, x=0.0, scale=1.0, reach=None):
    """Hangs with its upper end there. how: round, slim or out. The one that is out has no flame and a dent."""
    wide, tall = (scale * size for size in {"round": (0.84, 1.05), "slim": (0.6, 1.0), "out": (0.8, 0.98)}[how])
    reach = (8 if how == "round" else 5) if reach is None else reach
    lit = {"glows": True, **({"reach": reach} if reach else {})} if how != "out" else {}
    colour = {"round": LANTERN, "slim": (1.0, 0.72, 0.34), "out": OUT}[how]
    aside = 0.0 if how == "round" else 0.07 * scale
    low = top - tall - 0.18 * scale
    piece(thing, "column", (x, y - aside, low), (wide * 0.55, wide * 0.55, 0.105 * scale), BLACK, sides=10)
    piece(thing, "ball", (x, y - aside, low + 0.06 * scale), (wide, wide, tall), colour, brush=0.10, sides=12, lean=(0.0, 1.0 * aside, 0.0), **lit)
    piece(thing, "column", (x, y, top - 0.15 * scale), (wide * 0.55, wide * 0.55, 0.126 * scale), BLACK, sides=10)
    for share, width in ((0.23, 0.887), (0.49, 1.033), (0.75, 0.887)):
        piece(thing, "column", (x, y - aside * (1 - share), low + 0.06 * scale + tall * share), (wide * width, wide * width, 0.024), RIB, sides=12)
    piece(thing, "column", (x, y, top - 0.04), (0.05, 0.05, 0.5 * scale), BLACK, sides=5)


def paper(gate, y, top, how):
    """A strip that is folded to and fro. how: 0 whole, 1 short and turned, 2 torn, 3 long and in the wind."""
    folds = [[(0.42, 0), (0.42, 0.17), (0.42, 0.0)], [(0.40, 0), (0.40, 0.18)], [(0.42, 0), (0.17, -0.12)], [(0.38, 0), (0.38, 0.17), (0.38, 0.02), (0.36, 0.2)]][how]
    wind, turn = [(0.0, 0.0), (0.05, 24.0), (0.02, -10.0), (0.13, 8.0)][how]
    for i, (wide, aside) in enumerate(folds):
        high = 0.32 if how != 2 or i == 0 else 0.24
        piece(gate, "box", (wind * (i + 1), y + aside, top - 0.31 * (i + 1)), (0.05, wide, high), PAPER, brush=0.08, turn=turn,
            lean=(-wind, 0.13 if i % 2 == 0 else -0.13, 0.0), roll=[0.0, 0.0, 14.0, 0.0][how] * i)


def gate():
    g = "shrine_gate"
    for side in (-1, 1):
        y = 4.6 * side
        piece(g, "column", (0, y, 0), (1.5, 1.5, 1), BLACK, brush=0.35, chip=0.16, sides=12)
        piece(g, "column", (0, y, 0.9), (1.05, 1.05, 8.6), RED, brush=0.20, crook=0.10, sides=14, lean=(0.0, -0.35 * side, 0.0),
            top=0.88 if side < 0 else 0.84)
        # paint is gone where hands touch it on the way through, more on the side one goes by
        worn(g, "bare", (-0.3, y - 0.45 * side, 2.35), (1.5, 1.1, 1.5 if side < 0 else 2.2), 1 if side > 0 else 0.8)
        # moss at the foot, on the side away from the moon
        worn(g, "moss", (-0.6, y + 0.25 * side, 0.55), (1.7, 1.9, 1.3 if side > 0 else 2.6), 1)
    piece(g, "box", (0, 0, 7), (0.6, 11.6, 0.8), RED, brush=0.20, crook=0.10, chip=0.18)
    piece(g, "box", (0, 0, 7.8), (0.5, 0.9, 1.6), RED, brush=0.2)
    piece(g, "box", (0.1, 0, 7.75), (0.8, 1.15, 1.75), BLACK, brush=0.3, chip=0.08, roll=3.0)
    piece(g, "box", (0.12, 0, 7.95), (0.9, 0.8, 1.35), GOLD, brush=0.18, roll=3.0)
    piece(g, "box", (0, 0, 9.35), (13.6, 1, 0.7), RED, brush=0.20, crook=0.07, chip=0.16, turn=90, bend=0.75, climb=0.12)
    piece(g, "box", (0, 0, 10), (15.4, 1.5, 0.55), BLACK, brush=0.35, crook=0.08, chip=0.24, turn=90, bend=1.1, top=1.03, climb=0.12)
    # the rope: it sags, and hangs lower at one end
    sag, climb = 0.75, 0.3

    def rope(y):
        return 6.36 + sag * (y / 4.2) ** 2 + climb * y / 8.4
    piece(g, "rod", (0, 0, 6.2), (8.5, 0.36, 0.32), STRAW, brush=0.25, crook=0.03, turn=90, bend=sag, climb=climb, sides=8)
    for y in (-2.9, -1.9, -0.55, 0.9, 1.45, 2.95):
        long = 0.5 + 0.14 * math.sin(y * 5)
        piece(g, "column", (0, y, rope(y) - long - 0.08), (0.24, 0.24, long), STRAW, brush=0.3, sides=7, top=0.4, chip=0.08, lean=(0.0, 0.05 * math.sin(y * 9), 0.0))
    for y, how in ((-2.35, 0), (-1.15, 3), (0.25, 1), (2.1, 2)):
        paper(g, y, rope(y) - 0.12, how)
    lantern(g, -3.2, 6.35, "round")
    lantern(g, 3.25, 6.6, "out")
    lantern(g, 2.72, 6.0, "slim")
    piece(g, "column", (0, 2.72, 6.0), (0.04, 0.04, 1.0), BLACK, sides=5)
    # soot over the flames
    worn(g, "soot", (0, -3.2, 7.0), (2.2, 2.2, 1.9), 0.9)
    worn(g, "soot", (0, 2.72, 7.0), (1.8, 1.5, 1.4), 0.8)


def lamp(name, how):
    """Of stone. how: 0 leans, 1 stands straight under moss, 2 has lost the ball on its top."""
    pitch, roll = [(4.0, 2.5), (0.0, -0.8), (-1.5, 1.0)][how]
    a, b = math.radians(pitch), math.radians(roll)

    def part(kind, centre, size, colour, foot=False, **rest):
        x, y, z = centre
        if not foot:        # the whole lamp is tipped about its foot
            y, z = y * math.cos(b) - z * math.sin(b), y * math.sin(b) + z * math.cos(b)
            x, z = x * math.cos(a) - z * math.sin(a), x * math.sin(a) + z * math.cos(a)
            rest.update(pitch=pitch, roll=roll)
        piece(name, kind, (x, y, z), size, colour, brush=0 if rest.get("glows") else 0.22, **rest)
    part("column", (0, 0, 0), (1.1, 1.1, 0.3), STONE, foot=True, sides=6, chip=0.10)
    part("column", (0, 0, 0.24), (0.42, 0.42, 1.08), PALE, sides=8, top=0.85, crook=0.02)
    part("column", (0, 0, 1.3), (0.95, 0.95, 0.2), STONE, sides=6, chip=0.10)
    part("column", (0, 0, 1.5), (0.6, 0.6, 0.5), GLOW, sides=6, glows=True, reach=5)
    for i in range(6):
        turn = math.radians(30 + 60 * i)
        part("box", (0.31 * math.cos(turn), 0.31 * math.sin(turn), 1.5), (0.1, 0.1, 0.5), STONE, crook=0.008)
    part("column", (0, 0, 2), (1.4, 1.4, 0.45), STONE, sides=6, top=0.25, chip=0.16)
    if how != 2:
        part("ball", (0, 0, 2.4), (0.26, 0.26, 0.36), PALE, sides=8)
    else:                   # it lies on the foot
        part("ball", (-0.36, 0.2, 0.28), (0.26, 0.26, 0.28), PALE, foot=True, sides=8)
    worn(name, "soot", (0, 0, 2.02), (1.1, 1.1, 0.36), 1)
    worn(name, "moss", (-0.45, 0.1, 0.1), (1.3, 1.5, 0.9 if how != 1 else 1.7), 1)
    if how == 1:
        worn(name, "moss", (-0.5, -0.15, 2.15), (0.95, 1.2, 0.7), 1)


def stairs():
    s = "shrine_stairs"
    piece(s, "stairs", (0, 0, -0.15), (12, 8, 6), PALE, brush=0.17, sides=20)
    for i in range(20):
        x, z = -6 + 0.6 * i, -0.15 + 0.3 * (i + 1)
        aside = 0.55 * math.sin(i * 0.9)            # people do not walk along a ruler
        worn(s, "hollow", (x, aside, z), (0.9, 4.2, 0.5), 0.085 + 0.02 * math.sin(i * 2.3))
        if i % 2 == 0:
            worn(s, "bare", (x + 0.3, aside, z + 0.1), (1.6, 3.2 + math.sin(i), 1.2), 0.5)
        if i % 3 != 1:
            side = 1 if i % 2 else -1
            worn(s, "moss", (x + 0.35, side * 3.95, z), (0.9, 1.5 + 0.6 * math.sin(i * 1.7), 0.9), 0.9)
    for side in (-1, 1):
        for i in range(4):
            slip = [0.0, 0.05, -0.03, 0.04][(i + side) % 4]
            piece(s, "box", (-4.5 + 3 * i, side * 4.3 + slip, 1.5 * i), (3, 0.7, 2.2 + slip), STONE, brush=0.20, crook=0.03, chip=0.20)
            if (i + side) % 2 or side > 0:
                worn(s, "moss", (-5.7 + 3 * i, side * 4.3, 1.5 * i + 2.1), (1.2, 1.5, 1.0), 1)
            worn(s, "moss", (-5.9 + 3 * i, side * 4.2, 1.5 * i + 0.15), (1.4, 1.3, 0.8), 0.9)


def wall(name, turn):
    piece(name, "box", (1, 0, 0), (2, 8, 5.985), STONE, brush=0.18)
    stones = [(-3.3, 0.08), (-1.3, 0.08), (0.7, 0.08), (2.7, 0.08), (-2.5, 1.53), (-0.5, 1.53), (1.5, 1.53), (3.5, 1.53),
        (-3.3, 2.98), (-1.3, 2.98), (0.7, 2.98), (2.7, 2.98), (-2.5, 4.43), (-0.5, 4.43), (1.5, 4.43), (3.5, 4.43)]
    for i, (y, z) in enumerate(stones):
        luck = math.sin(i * 12.9 + turn * 4.1)
        deep = 0.03 * luck
        pale = (i * 7 + turn * 3) % 4 == 0
        piece(name, "box", (-0.05 + deep, y, z), (0.3, 1.8, 1.3), PALE if pale else STONE, brush=0.22, chip=0.12, top=0.94)
    piece(name, "box", (0.4, 0, 5.68), (1.3, 8, 0.35), PALE, brush=0.18, crook=0.02, chip=0.1)
    for y, z, wide, tall, deep in (((-3, 0, 4.4, 2.2, 1), (1.8, 0, 3.0, 1.2, 0.9), (2.2, 5.5, 2.6, 1.5, 0.9)), ((2.6, 0, 3.6, 2.8, 1), (-2.4, 0, 2.6, 1.0, 0.9), (-1.0, 5.6, 3.4, 1.2, 0.9)))[turn]:
        worn(name, "moss", (-0.2, y, z), (1.4, wide, tall), deep)


def slab(name, turn):
    for i, (x, y, wide, deep, sides) in enumerate(((0, 0, 2.2, 1.9, 7), (1.75, 0.9, 1.3, 1.4, 6), (1.7, -0.95, 1.2, 1.3, 6), (0.2, 1.6, 1.4, 1.1, 6), (0.1, -1.6, 1.5, 1.2, 7))):
        away = 0.12 * math.sin(i * 5 + turn * 2)
        piece(name, "column", (x + away, y - away, -0.08), (wide, deep, 0.13), PALE if (i + turn) % 2 else STONE, brush=0.13, chip=0.2, sides=sides, turn=9.0 * turn * i)
    worn(name, "moss", (1.9, 0.3 - 1.4 * turn, 0.05), (1.4, 1.7, 0.6), 0.9)
    worn(name, "bare", (0, 0, 0.05), (2.4, 1.6, 0.6), 0.6)


def shrine_gate():
    gate()
    for how, name in enumerate(("stone_lamp_leaning", "stone_lamp_mossy", "stone_lamp_bare")):
        lamp(name, how)
    stairs()
    wall("shrine_wall_one", 0)
    wall("shrine_wall_two", 1)
    slab("slab_worn_one", 0)
    slab("slab_worn_two", 1)
