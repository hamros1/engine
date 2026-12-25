"""The gate of the shrine and what stands about it, as somebody would have made it by hand: rows for data/look/thing_pieces.txt. Ours.

    python3 gate.py ../../../data/look/thing_pieces.txt

writes the rows anew after the line that begins with "# By gate.py". --only strokes,lines and so on leaves the other tricks out, for pictures of one trick alone."""
import math
import sys
from pathlib import Path

MARK = "# By gate.py"
TRICKS = {"symmetry", "wear", "strokes", "lines", "shapes"}
RED, BLACK, PAPER, GOLD = (0.80, 0.13, 0.10), (0.13, 0.11, 0.17), (0.94, 0.92, 0.90), (0.95, 0.70, 0.25)
STONE, PALE, WOOD, GLOW = (0.52, 0.53, 0.62), (0.68, 0.68, 0.74), (0.22, 0.15, 0.15), (1.00, 0.93, 0.70)
LANTERN, RIB, OUT, STRAW = (1.00, 0.36, 0.16), (0.86, 0.22, 0.20), (0.42, 0.20, 0.17), (0.80, 0.70, 0.46)
PINK, DEEP, LIGHT = (0.98, 0.56, 0.72), (0.80, 0.40, 0.60), (1.00, 0.72, 0.82)

rows, tricks, seeds = [], set(TRICKS), [0]


def on(trick):
    return trick in tricks


def text(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, tuple):
        return ", ".join(text(part) for part in value)
    return f"{value:.4g}" if isinstance(value, float) else str(value)


def piece(thing, kind, centre, size, colour=None, brush=0.0, ink=1.0, crook=0.0, chip=0.0, **rest):
    seeds[0] += 1
    row = {"thing": thing, "kind": kind, "centre": tuple(map(float, centre)), "size": tuple(map(float, size))}
    if colour:
        row["colour"] = colour
        row["seed"] = 1 + seeds[0] * 7 % 251
        if on("strokes") and brush:
            row["brush"] = float(brush)
        if on("lines") and ink and kind != "blossom":
            row["ink"] = float(ink)
        if on("shapes"):
            row.update({name: float(value) for name, value in (("crook", crook), ("chip", chip)) if value})
    row.update(rest)
    rows.append(row)


def worn(thing, kind, centre, size, deep):
    if on("wear"):
        piece(thing, kind, centre, size, deep=float(deep))


def lantern(gate, y, top, how):
    """Hangs with its upper end there. how: round, slim or out. The one that is out has no flame and a dent."""
    wide, tall = {"round": (0.84, 1.05), "slim": (0.6, 1.0), "out": (0.8, 0.98)}[how]
    lit = {"glows": True, "reach": 8 if how == "round" else 5} if how != "out" else {}
    colour = {"round": LANTERN, "slim": (1.0, 0.72, 0.34), "out": OUT}[how]
    aside = 0.0 if how == "round" or not on("symmetry") else 0.07
    low = top - tall - 0.18
    piece(gate, "column", (0, y - aside, low), (wide * 0.55, wide * 0.55, 0.105), BLACK, sides=10)
    piece(gate, "ball", (0, y - aside, low + 0.06), (wide, wide, tall), colour, brush=0.10, sides=12, lean=(0.0, 1.0 * aside, 0.0), **lit)
    piece(gate, "column", (0, y, top - 0.15), (wide * 0.55, wide * 0.55, 0.126), BLACK, sides=10)
    for share, width in ((0.23, 0.887), (0.49, 1.033), (0.75, 0.887)):
        piece(gate, "column", (0, y - aside * (1 - share), low + 0.06 + tall * share), (wide * width, wide * width, 0.024), RIB, sides=12)
    piece(gate, "column", (0, y, top - 0.04), (0.05, 0.05, 0.5), BLACK, ink=0, sides=5)


def paper(gate, y, top, how):
    """A strip that is folded to and fro. how: 0 whole, 1 short and turned, 2 torn, 3 long and in the wind."""
    if not on("shapes"):
        piece(gate, "box", (0, y, top - 0.75), (0.06, 0.45, 0.75), PAPER, brush=0.08, lean=(0.0, 0.12, 0.0))
        return
    folds = [[(0.42, 0), (0.42, 0.17), (0.42, 0.0)], [(0.40, 0), (0.40, 0.18)], [(0.42, 0), (0.17, -0.12)], [(0.38, 0), (0.38, 0.17), (0.38, 0.02), (0.36, 0.2)]][how]
    wind, turn = [(0.0, 0.0), (0.05, 24.0), (0.02, -10.0), (0.13, 8.0)][how]
    for i, (wide, aside) in enumerate(folds):
        high = 0.32 if how != 2 or i == 0 else 0.24
        piece(gate, "box", (wind * (i + 1), y + aside, top - 0.31 * (i + 1)), (0.05, wide, high), PAPER, brush=0.08, ink=0.8, turn=turn,
            lean=(-wind, 0.13 if i % 2 == 0 else -0.13, 0.0), roll=[0.0, 0.0, 14.0, 0.0][how] * i)


def gate():
    g, even = "shrine_gate", not on("symmetry")
    for side in (-1, 1):
        y = 4.6 * side
        piece(g, "column", (0, y, 0), (1.5, 1.5, 1), BLACK, brush=0.35, chip=0.16, sides=12)
        piece(g, "column", (0, y, 0.9), (1.05, 1.05, 8.6), RED, brush=0.20, crook=0.10, sides=14, lean=(0.0, -0.35 * side, 0.0),
            top=0.88 if even or side < 0 else 0.84)
        # paint is gone where hands touch it on the way through, more on the side one goes by
        worn(g, "bare", (-0.3, y - 0.45 * side, 2.35), (1.5, 1.1, 1.5 if side < 0 else 2.2), 1 if side > 0 else 0.8)
        # moss at the foot, on the side away from the moon
        worn(g, "moss", (-0.6, y + 0.25 * side, 0.55), (1.7, 1.9, 1.3 if side > 0 else 2.6), 1)
    piece(g, "box", (0, 0, 7), (0.6, 11.6, 0.8), RED, brush=0.20, crook=0.10, chip=0.18)
    tilt = 0.0 if even else 3.0
    piece(g, "box", (0, 0, 7.8), (0.5, 0.9, 1.6), RED, brush=0.2)
    piece(g, "box", (0.1, 0, 7.75), (0.8, 1.15, 1.75), BLACK, brush=0.3, chip=0.08, roll=tilt)
    piece(g, "box", (0.12, 0, 7.95), (0.9, 0.8, 1.35), GOLD, brush=0.18, roll=tilt)
    piece(g, "box", (0, 0, 9.35), (13.6, 1, 0.7), RED, brush=0.20, crook=0.07, chip=0.16, turn=90, bend=0.75, climb=0.0 if even else 0.12)
    piece(g, "box", (0, 0, 10), (15.4, 1.5, 0.55), BLACK, brush=0.35, crook=0.08, chip=0.24, turn=90, bend=1.1, top=1.03, climb=0.0 if even else 0.12)
    # the rope: it sags, and hangs lower at one end
    sag, climb = (0.75, 0.0 if even else 0.3) if on("shapes") else (0.5, 0.0)

    def rope(y):
        return 6.36 + sag * (y / 4.2) ** 2 + climb * y / 8.4
    if on("shapes"):
        piece(g, "rod", (0, 0, 6.2), (8.5, 0.36, 0.32), STRAW, brush=0.25, crook=0.03, turn=90, bend=sag, climb=climb, sides=8)
        for y in ((-2.9, -1.9, -0.55, 0.9, 1.45, 2.95) if not even else (-3, -1.6, 0, 1.6, 3)):
            long = 0.5 + 0.14 * math.sin(y * 5)
            piece(g, "column", (0, y, rope(y) - long - 0.08), (0.24, 0.24, long), STRAW, brush=0.3, ink=0.8, sides=7, top=0.4, chip=0.08, lean=(0.0, 0.05 * math.sin(y * 9), 0.0))
    else:
        piece(g, "box", (0, 0, 6.5), (8.4, 0.35, 0.35), PAPER, brush=0.1, turn=90, bend=0.5)
    under = 0.12 if on("shapes") else -0.12
    for y, how in (((-2.35, 0), (-1.15, 3), (0.25, 1), (2.1, 2)) if not even else ((-2.4, 0), (-0.8, 0), (0.8, 0), (2.4, 0))):
        paper(g, y, rope(y) - under, how)
    if even:
        lantern(g, -3.15, 6.43, "round")
        lantern(g, 3.15, 6.43, "round")
    else:
        lantern(g, -3.2, 6.35, "round")
        lantern(g, 3.25, 6.6, "out")
        lantern(g, 2.72, 6.0, "slim")
        piece(g, "column", (0, 2.72, 6.0), (0.04, 0.04, 1.0), BLACK, ink=0, sides=5)
    # soot over the flames
    worn(g, "soot", (0, -3.2, 7.0), (2.2, 2.2, 1.9), 0.9)
    worn(g, "soot", (0, 2.72, 7.0) if not even else (0, 3.15, 7.0), (1.8, 1.5, 1.4), 0.8)


def lamp(name, how):
    """Of stone. how: 0 leans, 1 stands straight under moss, 2 has lost the ball on its top."""
    pitch, roll = ([(4.0, 2.5), (0.0, -0.8), (-1.5, 1.0)][how]) if on("symmetry") else (0.0, 0.0)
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
    part("column", (0, 0, 1.5), (0.6, 0.6, 0.5), GLOW, sides=6, glows=True, reach=5, ink=0)
    for i in range(6):
        turn = math.radians(30 + 60 * i)
        part("box", (0.31 * math.cos(turn), 0.31 * math.sin(turn), 1.5), (0.1, 0.1, 0.5), STONE, crook=0.008)
    part("column", (0, 0, 2), (1.4, 1.4, 0.45), STONE, sides=6, top=0.25, chip=0.16)
    if how != 2 or not on("symmetry"):
        part("ball", (0, 0, 2.4), (0.26, 0.26, 0.36), PALE, sides=8)
    else:                   # it lies on the foot
        part("ball", (-0.36, 0.2, 0.28), (0.26, 0.26, 0.28), PALE, foot=True, sides=8)
    worn(name, "soot", (0, 0, 2.02), (1.1, 1.1, 0.36), 1)
    worn(name, "moss", (-0.45, 0.1, 0.1), (1.3, 1.5, 0.9 if how != 1 else 1.7), 1)
    if how == 1:
        worn(name, "moss", (-0.5, -0.15, 2.15), (0.95, 1.2, 0.7), 1)


# limbs: from, how thick, its end seen from there. clumps: where, how large
TREES = [
    ([((0, 0, 0), 1.15, (0.6, 0.2, 3.0)), ((0.55, 0.2, 2.75), 0.68, (-2.3, 1.1, 3.0)), ((0.6, 0.2, 2.7), 0.66, (2.5, -1.1, 3.1)), ((0.6, 0.2, 2.45), 0.5, (0.1, -0.9, 4.3)), ((0.6, 0.3, 2.6), 0.4, (0.2, 2.2, 3.2)),
      ((-0.6, 0.75, 4.1), 0.3, (-1.7, -1.0, 0.7)), ((1.9, -0.3, 4.2), 0.3, (2.2, 1.0, 0.7))],
     [((-1.9, 1.4, 5.7), (3.9, 3.7, 2.5)), ((3.1, -0.9, 5.9), (4.2, 3.6, 2.7)), ((0.8, 2.7, 6.0), (3.4, 3.4, 2.3)), ((0.5, -0.9, 7.0), (3.9, 3.6, 2.5)),
      ((-2.7, -0.6, 4.9), (2.2, 2.4, 1.5)), ((4.4, 0.9, 5.0), (2.3, 2.1, 1.4))]),
    ([((0, 0, 0), 1.15, (0.3, -0.5, 2.6)), ((0.3, -0.45, 2.4), 0.75, (-1.2, -1.5, 3.2)), ((0.3, -0.5, 2.3), 0.62, (2.8, 0.9, 2.3)), ((-0.4, -1.3, 4.0), 0.36, (-0.2, 2.6, 2.0)),
      ((1.8, 0.0, 3.6), 0.3, (0.7, -2.0, 1.1))],
     [((-1.1, -1.9, 6.4), (4.4, 3.6, 2.8)), ((3.2, 0.5, 5.2), (3.6, 3.9, 2.1)), ((-0.6, 1.4, 6.5), (3.2, 3.3, 2.3)), ((2.4, -2.1, 5.3), (2.6, 2.3, 1.6)), ((0.6, -0.5, 7.5), (3.0, 2.8, 1.9))]),
    ([((0, 0, 0), 1.2, (0.6, 0.4, 2.8)), ((0.58, 0.4, 2.6), 0.72, (1.6, 1.6, 2.8)), ((0.55, 0.37, 2.5), 0.7, (-2.6, -0.1, 2.5)), ((-0.8, 0.4, 3.9), 0.34, (-0.7, -2.0, 1.3)),
      ((1.5, 1.2, 4.0), 0.32, (1.9, -1.7, 1.2))],
     [((2.3, 2.1, 6.1), (4.0, 4.0, 2.7)), ((-2.1, 0.4, 5.6), (4.1, 3.4, 2.4)), ((0.4, 0.5, 7.0), (3.8, 3.4, 2.3)), ((-1.5, -1.8, 5.3), (2.4, 2.5, 1.5)), ((3.6, -0.7, 5.4), (2.5, 2.3, 1.6))]),
]


def tree(name, how):
    limbs, clumps = TREES[how if on("symmetry") else 0]
    for i, (foot, thick, way) in enumerate(limbs):
        piece(name, "column", foot, (thick, thick * 0.92, way[2]), WOOD, brush=0.45, crook=0.16 if i else 0.06, sides=9, top=0.55 if i < 1 else 0.38,
            lean=(float(way[0]), float(way[1]), 0.0))
    for i, (middle, size) in enumerate(clumps):
        wide = size[0]
        if not on("shapes"):
            x, y, z = middle
            piece(name, "ball", (x, y, z - size[2] / 2), size, PINK, brush=0.12, sides=12, rough=0.13)
            continue
        x, y, z = middle
        piece(name, "ball", (x, y, z - size[2] * 0.36), tuple(0.72 * s for s in size), DEEP, brush=0.10, ink=0, sides=10, rough=0.16)
        piece(name, "blossom", (x, y, z - 0.12 * size[2]), tuple(0.98 * s for s in size), DEEP, sides=int(14 * wide), rough=0.20)
        piece(name, "blossom", (x, y, z), size, PINK, sides=int(37 * wide), rough=0.30)
        piece(name, "blossom", (x + 0.12 * wide, y, z + 0.16 * size[2]), tuple(0.9 * s for s in size), LIGHT, sides=int(17 * wide), rough=0.47)
    # what has fallen lies in patches
    if on("shapes"):
        for x, y, wide, deep, sides in ((0.9, -1.2, 3.6, 2.7, 9), (-1.5, 0.6, 2.4, 1.8, 7), (2.4, 1.5, 1.7, 1.3, 6), (-0.6, -2.9, 1.3, 1.0, 6), (3.4, -0.6, 0.9, 0.7, 5), (-2.7, -1.2, 0.8, 0.6, 5)):
            piece(name, "column", (x, y, 0.005), (wide, deep, 0.02), DEEP, brush=0.12, ink=0.5, chip=0.45, sides=sides)
    else:
        piece(name, "column", (0.5, -1, 0.01), (6.4, 5.4, 0.03), PINK, brush=0.12, sides=9)
    worn(name, "moss", (-0.5, -0.2, 0.3), (1.5, 1.6, 2.6), 1)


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
            slip = [0.0, 0.05, -0.03, 0.04][(i + side) % 4] if on("symmetry") else 0.0
            piece(s, "box", (-4.5 + 3 * i, side * 4.3 + slip, 1.5 * i), (3, 0.7, 2.2 + slip), STONE, brush=0.20, crook=0.03, chip=0.20)
            if (i + side) % 2 or side > 0:
                worn(s, "moss", (-5.7 + 3 * i, side * 4.3, 1.5 * i + 2.1), (1.2, 1.5, 1.0), 1)
            worn(s, "moss", (-5.9 + 3 * i, side * 4.2, 1.5 * i + 0.15), (1.4, 1.3, 0.8), 0.9)


def wall(name, turn):
    piece(name, "box", (1, 0, 0), (2, 8, 5.985), STONE, brush=0.18, ink=0)
    stones = [(-3.3, 0.08), (-1.3, 0.08), (0.7, 0.08), (2.7, 0.08), (-2.5, 1.53), (-0.5, 1.53), (1.5, 1.53), (3.5, 1.53),
        (-3.3, 2.98), (-1.3, 2.98), (0.7, 2.98), (2.7, 2.98), (-2.5, 4.43), (-0.5, 4.43), (1.5, 4.43), (3.5, 4.43)]
    for i, (y, z) in enumerate(stones):
        luck = math.sin(i * 12.9 + turn * 4.1)
        deep = 0.03 * luck if on("symmetry") else 0.0
        pale = (i * 7 + turn * 3) % 4 == 0
        piece(name, "box", (-0.05 + deep, y, z), (0.3, 1.8, 1.3), PALE if pale else STONE, brush=0.22, chip=0.12, top=0.94)
    piece(name, "box", (0.4, 0, 5.68), (1.3, 8, 0.35), PALE, brush=0.18, crook=0.02, chip=0.1)
    for y, z, wide, tall, deep in (((-3, 0, 4.4, 2.2, 1), (1.8, 0, 3.0, 1.2, 0.9), (2.2, 5.5, 2.6, 1.5, 0.9)), ((2.6, 0, 3.6, 2.8, 1), (-2.4, 0, 2.6, 1.0, 0.9), (-1.0, 5.6, 3.4, 1.2, 0.9)))[turn]:
        worn(name, "moss", (-0.2, y, z), (1.4, wide, tall), deep)


def slab(name, turn):
    for i, (x, y, wide, deep, sides) in enumerate(((0, 0, 2.2, 1.9, 7), (1.75, 0.9, 1.3, 1.4, 6), (1.7, -0.95, 1.2, 1.3, 6), (0.2, 1.6, 1.4, 1.1, 6), (0.1, -1.6, 1.5, 1.2, 7))):
        away = 0.12 * math.sin(i * 5 + turn * 2) if on("symmetry") else 0.0
        piece(name, "column", (x + away, y - away, -0.08), (wide, deep, 0.13), PALE if (i + turn) % 2 else STONE, brush=0.22, chip=0.2, sides=sides, turn=9.0 * turn * i if on("symmetry") else 0.0)
    worn(name, "moss", (1.9, 0.3 - 1.4 * turn, 0.05), (1.4, 1.7, 0.6), 0.9)
    worn(name, "bare", (0, 0, 0.05), (2.4, 1.6, 0.6), 0.6)


def write(path):
    gate()
    for how, name in enumerate(("stone_lamp_leaning", "stone_lamp_mossy", "stone_lamp_bare")):
        lamp(name, how)
    for how, name in enumerate(("cherry_wide", "cherry_tall", "cherry_split")):
        tree(name, how)
    stairs()
    wall("shrine_wall_one", 0)
    wall("shrine_wall_two", 1)
    slab("slab_worn_one", 0)
    slab("slab_worn_two", 1)
    old = path.read_text().split("\n" + MARK)[0].rstrip("\n")
    out = [old, "", f"{MARK} in apps/cook/scenery, which writes all rows from here on: the gate of the shrine and what stands about it, as if made by hand. Ours"]
    count = {}
    for row in rows:
        count[row["thing"]] = count.get(row["thing"], 0) + 1
        out += [f"[{row['thing']}_{count[row['thing']]}]"] + [f"{name} = {text(value)}" for name, value in row.items()] + [""]
    path.write_text("\n".join(out))
    print(len(rows), "rows of", len(count), "things")


if __name__ == "__main__":
    if "--only" in sys.argv:
        tricks.intersection_update(sys.argv[sys.argv.index("--only") + 1].split(","))
    write(Path(sys.argv[1]))
