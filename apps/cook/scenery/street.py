"""The main street of Tomoshibi: the gate that one comes in by, houses of which no two are alike side by side, lamps, banners, the wall, the way itself, and what
people have left lying there."""
import math

from gate import lantern, paper
from hand import BLACK, GOLD, PAPER, RED, STONE, STRAW, WOOD, piece, worn
from green import CHERRY, DRY, around, verge
from trees import crown

PLASTER, FLOOR, TILE, WINDOW = (0.86, 0.80, 0.72), (0.36, 0.22, 0.17), (0.22, 0.27, 0.42), (1.00, 0.80, 0.44)
NEW, IRON, CLOTH, INDIGO, OCHRE = (0.55, 0.38, 0.24), (0.20, 0.20, 0.27), (0.86, 0.22, 0.20), (0.20, 0.24, 0.56), (0.72, 0.46, 0.16)
ROPE = (0.50, 0.42, 0.29)
INSIDE, SLEEP = (0.74, 0.50, 0.24), (0.30, 0.27, 0.40)
CLAY, LATH = (0.60, 0.43, 0.32), (0.47, 0.33, 0.23)
IVY = ((0.10, 0.27, 0.22), (0.17, 0.40, 0.28), (0.30, 0.56, 0.36))
GRASS, WAY, PALE_WAY = (0.20, 0.42, 0.34), (0.46, 0.42, 0.50), (0.53, 0.49, 0.56)


def wood(name, centre, size, colour=WOOD, crook=0.0, chip=0.0, brush=0.30, **rest):
    piece(name, "box", centre, size, colour, brush=brush, crook=crook, chip=chip, **rest)


def main_gate():
    """Older and heavier than the one at the shrine. A split in one pillar is held by two bands of iron."""
    g = "main_gate"
    for side in (-1, 1):
        y = 4.6 * side
        piece(g, "column", (0, y, 0), (1.5, 1.5, 1), BLACK, brush=0.35, chip=0.16, sides=12)
        piece(g, "column", (0, y, 0.9), (1.05, 1.05, 8.6), RED, brush=0.20, crook=0.12, sides=14, lean=(0.0, -0.35 * side, 0.0), top=0.86 if side < 0 else 0.90)
        worn(g, "bare", (-0.3, y - 0.45 * side, 2.2), (1.5, 1.1, 2.4 if side < 0 else 1.6), 1 if side < 0 else 0.8)
        worn(g, "moss", (0.5, y + 0.3 * side, 0.5), (1.7, 1.9, 2.4 if side < 0 else 1.4), 1)
    for z, wide in ((3.35, 1.13), (4.25, 1.12)):
        piece(g, "column", (0, 4.6 - 0.35 * (z - 0.9) / 8.6, z), (wide, wide, 0.17), IRON, brush=0.25, sides=14)
    wood(g, (-0.5, 4.42, 2.95), (0.12, 0.34, 1.85), NEW, crook=0.02, chip=0.06, roll=2.0)
    piece(g, "box", (0, 0, 7), (0.6, 11.6, 0.8), RED, brush=0.20, crook=0.13, chip=0.2)
    piece(g, "box", (0, 0, 7.8), (0.5, 0.9, 1.6), RED, brush=0.2)
    piece(g, "box", (-0.02, 0, 7.75), (0.95, 1.2, 1.75), BLACK, brush=0.3, chip=0.08, roll=-2.5)
    piece(g, "box", (-0.03, 0, 7.95), (1.05, 0.82, 1.35), GOLD, brush=0.2, roll=-2.5)
    # the name of the village as a painter would shorten it: a flame over a line
    for x in (-0.56, 0.5):
        piece(g, "ball", (x, 0.02, 8.45), (0.06, 0.34, 0.56), RED, brush=0.2, sides=8, lean=(0.0, 0.06, 0.0))
        piece(g, "box", (x, 0.0, 8.2), (0.06, 0.5, 0.09), BLACK, brush=0.3, roll=-5.0)
    piece(g, "box", (0, 0, 9.35), (13.6, 1, 0.7), RED, brush=0.20, crook=0.08, chip=0.2, turn=90, bend=0.75, climb=-0.16)
    piece(g, "box", (0, 0, 10), (15.4, 1.5, 0.55), BLACK, brush=0.35, crook=0.09, chip=0.28, turn=90, bend=1.1, top=1.03, climb=-0.16)
    sag, climb = 0.85, -0.35

    def rope(y):
        return 6.30 + sag * (y / 4.2) ** 2 + climb * y / 8.4
    piece(g, "rod", (0, 0, 6.1), (8.5, 0.42, 0.38), STRAW, brush=0.28, crook=0.04, turn=90, bend=sag, climb=climb, sides=8)
    for y in (-2.8, -1.5, -0.2, 0.75, 1.9, 2.6):
        long = 0.55 + 0.16 * math.sin(y * 4)
        piece(g, "column", (0, y, rope(y) - long - 0.1), (0.27, 0.27, long), STRAW, brush=0.3, sides=7, top=0.4, chip=0.08, lean=(0.0, 0.05 * math.sin(y * 7), 0.0))
    for y, how in ((-2.15, 3), (-0.85, 1), (0.3, 0), (1.35, 0), (2.25, 2)):
        paper(g, y, rope(y) - 0.14, how)
    lantern(g, -3.3, 6.1, "round", scale=1.12)
    lantern(g, 3.15, 6.45, "round")
    worn(g, "soot", (0, -3.3, 6.8), (2.2, 2.2, 1.9), 0.9)
    worn(g, "soot", (0, 3.15, 7.0), (1.8, 1.5, 1.4), 0.7)


def window(name, middle, y, low, wide, high, how="lit", bars=7):
    """Paper on a lattice that looks towards -y. how: lit, somebody (a shadow behind the paper), patched, or asleep."""
    piece(name, "box", (middle, y, low), (wide, 0.12, high), SLEEP if how == "asleep" else WINDOW, **({} if how == "asleep" else {"glows": True}))
    front = y - 0.066
    step = wide / (bars - 1)
    if how == "somebody":           # who sits there with a bowl
        piece(name, "ball", (middle + 0.5, front - 0.002, low + 0.98), (0.44, 0.02, 0.5), INSIDE, sides=10, glows=True)
        piece(name, "box", (middle + 0.46, front, low + 0.04), (0.95, 0.02, 0.98), INSIDE, top=0.5, glows=True)
        piece(name, "box", (middle - 0.12, front - 0.001, low + 0.42), (0.55, 0.02, 0.16), INSIDE, roll=0.0, glows=True, top=1.3)
    if how == "patched":
        piece(name, "box", (middle + 1.5 * step, front, low + high * 0.27), (step * 1.0, 0.03, high * 0.25), (1.0, 0.66, 0.36), glows=True)
        piece(name, "box", (middle - 2.5 * step, front, low + high * 0.52), (step * 1.0, 0.03, high * 0.23), INSIDE, glows=True)
    piece(name, "box", (middle, front, low), (0.08, 0.1, high), WOOD, brush=0.3, columns=bars, across=step)
    for i in range(5):
        z = low - 0.035 + high * i / 4
        wood(name, (middle, front - 0.01, z), (wide + 0.12 * (i in (0, 4)), 0.11, 0.075 + 0.05 * (i in (0, 4))), roll=0.5 * math.sin(i * 5 + middle))


def cloth(name, middle, y, top, wide, colour, long, mark=None):
    """A curtain in a door, of strips that hang as they please."""
    wood(name, (middle, y, top), (wide + 0.3, 0.09, 0.09), crook=0.02)
    each = wide / len(long)
    for i, length in enumerate(long):
        x = middle - wide / 2 + each * (i + 0.5)
        sway = 0.05 * math.sin(i * 2.7 + middle + wide)
        piece(name, "box", (x + sway, y - 0.05 - 0.6 * abs(sway), top - length), (each * 0.93, 0.04, length), colour, brush=0.16, chip=0.05, lean=(-sway, 0.6 * abs(sway), 0.0))
        if mark and i in (1, 2):
            piece(name, "box", (x + 0.5 * sway, y - 0.09 - 0.3 * abs(sway), top - 0.72), (each * 0.55, 0.03, 0.34), mark, brush=0.1, roll=0.0, chip=0.05)


def side_wall(name, side, x, long, low, high, how, half=1.2):
    """A wall at the end of a house, long yards from corner to corner: boards below, clay plaster above, and a place where it has fallen off. half: of the window in its middle."""
    out, number, rail = 0.03 * side, side + 3 * how, 0.78       # the rail over the boards ends under the frame of the window
    boards = max(3, round((long - 0.4) / 0.6))
    for k in range(3):              # three sorts of boards, taken in turn
        first = -long / 2 + 0.2 + 0.6 * k + 0.3
        many = len(range(k, boards, 3))
        piece(name, "box", (x + out * (1 + 0.5 * (k == 1)), first + 0.9 * (many - 1), low), (0.09, 0.58, rail - 0.05 * (k == 2)), (FLOOR, WOOD, (0.31, 0.20, 0.17))[(k + how) % 3], brush=0.34, chip=0.04,
            rows=many, along=1.8)
    wood(name, (x + 1.6 * out, 0, low + rail - 0.02), (0.13, long - 0.25, 0.10), crook=0.025, chip=0.03)
    for y in (-half - 0.42, half + 0.42):               # posts in the plaster
        wood(name, (x + out, y, low + rail), (0.08, 0.17, high * 0.98 - rail), lean=(0.0, 0.05 * math.sin(number + y), 0.0))
    end = 1 if number % 2 else -1
    # the plaster has fallen, and one sees the clay and the laths that held it
    y, z = end * (long / 2 - 0.85), low + high * 0.60
    piece(name, "ball", (x + 0.02 * side, y + 0.03, z), (0.055, 1.0, 0.56), CLAY, brush=0.3, sides=9, rough=0.2)
    piece(name, "ball", (x + 0.02 * side, y - 0.40, z - 0.07), (0.05, 0.75, 0.42), CLAY, brush=0.3, sides=9, rough=0.2)
    for i in range(3):
        wood(name, (x + 1.9 * out, y + 0.04 * math.sin(i * 4), z + 0.14 + 0.13 * i), (0.03, 0.62 - 0.12 * abs(i - 1), 0.035), LATH, climb=0.0, roll=3.0 * math.sin(i * 3 + number))
    if side < 0:                    # rain runs down from the eaves here, and moss grows on the other side
        worn(name, "soot", (x, -end * (long / 2 - 0.9), low + high), (0.8, 1.7, 1.5), 0.62)
        return
    worn(name, "moss", (x, -end * (long / 2 - 1.0), low), (0.9, 3.2, 1.0), 0.9)


def house(name, how):
    """how: plain, mended or overgrown. Its floor, walls and posts are where they always were."""
    mended, overgrown = how == "mended", how == "overgrown"
    piece(name, "box", (0, 0, 0), (10.6, 7.6, 0.5), STONE, brush=0.20, chip=0.12)
    # the floor before the door, board by board
    for i in range(4):
        wood(name, (0.06 * math.sin(i * 5 + len(how)), -5.05 + 0.375 * i + 0.19, 0), (10 + 0.12 * math.sin(i * 3), 0.355, 0.5 - 0.012 * (i % 2)),
            NEW if mended and i == 1 else FLOOR, chip=0.06, brush=0.26)
    piece(name, "box", (0, 0, 0.5), (10, 7, 3.2), PLASTER, brush=0.14)
    for i, (x, y) in enumerate(((-5, -3.5), (-5, 3.5), (5, -3.5), (5, 3.5))):
        wood(name, (x, y, 0.5), (0.37, 0.37, 3.2), crook=0.03 if y < 0 else 0.0)
    wood(name, (0, 0, 0.5), (10.12, 7.12, 0.4))
    wood(name, (0, 0, 3.35), (10.14, 7.14, 0.35))
    for side in (-1, 1):
        side_wall(name, side, 5.0 * side, 7.0, 0.5, 3.2, ("plain", "mended", "overgrown").index(how))
    windows = {"plain": ("somebody", "lit"), "mended": ("lit", "asleep"), "overgrown": ("patched", "lit")}[how]
    window(name, -2.9, -3.53, 0.75, 3.2, 2.3, windows[0])
    window(name, 2.9, -3.53, 0.75, 3.2, 2.3, windows[1])
    if mended:                      # one shutter is closed, and two new boards hold it
        for i in range(3):
            wood(name, (3.65 + 0.42 * i, -3.72, 0.7), (0.40, 0.07, 2.42 - 0.05 * (i % 2)), FLOOR, chip=0.05, roll=0.0)
        wood(name, (3.95, -3.79, 1.25), (1.5, 0.06, 0.2), NEW, chip=0.04, roll=0.0, climb=0.22)
        wood(name, (3.95, -3.79, 2.25), (1.45, 0.06, 0.19), NEW, chip=0.04, climb=-0.14)
    piece(name, "box", (0, -3.55, 0.5), (1.7, 0.2, 2.6), BLACK, brush=0.2)
    cloth(name, 0, -3.7, 3.08, 1.7, {"plain": CLOTH, "mended": INDIGO, "overgrown": OCHRE}[how],
        {"plain": (1.12, 1.05, 1.15, 0.9), "mended": (1.0, 1.1, 1.04, 1.14), "overgrown": (1.18, 0.98, 0.72, 1.08)}[how], PAPER if mended else None)
    # windows at the sides, one of them with a board over it
    for side in (-1, 1):
        dark = (side > 0) == (how == "plain")
        x = 5.03 * side
        piece(name, "box", (x, 0, 1.4), (0.12, 2.4, 1.4), SLEEP if dark else WINDOW, **({} if dark else {"glows": True}))
        piece(name, "box", (x + 0.066 * side, 0, 1.4), (0.1, 0.07, 1.4), WOOD, brush=0.3, rows=5, along=0.6)
        for z in (1.365, 2.065, 2.765):
            wood(name, (x + 0.07 * side, 0, z), (0.1, 2.5, 0.08))
    for i, x in enumerate((-4.8, -1.6, 1.6, 4.8)):
        slip = 0.05 * math.sin(i * 4 + len(how))
        wood(name, (x, -4.85, 0.5), (0.21, 0.21, 2.95), NEW if mended and i == 2 else WOOD, crook=0.035, lean=(slip, 0.0, 0.0))
    wood(name, (0, -4.85, 3.2), (9.9, 0.2, 0.2), crook=0.04, chip=0.05)
    piece(name, "roof", (0, -0.35, 3.6), (13, 11, 3.4), TILE, brush=0.17, top=0.55, bend=0.7, sides=13 if overgrown else 16)
    piece(name, "box", (0, -0.35, 6.85), (7.6, 0.5, 0.5), BLACK, brush=0.3, crook=0.05, chip=0.14, bend=0.35, climb={"plain": 0.05, "mended": -0.1, "overgrown": 0.14}[how])
    # one lantern is lit for the street, the other one hangs lower, or is out
    lantern(name, -4.7, 3.0 if not overgrown else 2.86, "round", x=-1.14, scale=0.76, reach=6)
    lantern(name, -4.72, 2.88 if not mended else 3.0, "out" if mended else "slim" if overgrown else "round", x=1.16, scale=0.76, reach=0)
    worn(name, "soot", (-1.14, -4.6, 3.4), (1.8, 1.2, 1.2), 0.9)
    # where feet go, and where the damp climbs
    worn(name, "bare", (0.1, -4.6, 0.5), (3.4, 1.8, 0.5), 0.9)
    worn(name, "moss", (-4.9, -3.4, 0.35), (3.2, 2.6, 1.5 if not overgrown else 1.9), 0.9)
    worn(name, "moss", (4.6, 3.6, 0.3), (4.5, 1.6, 1.7), 0.9)
    if overgrown:
        worn(name, "moss", (3.8, -4.3, 4.0), (4.4, 3.0, 1.6), 1)
        for x, y, z, size in ((-4.95, -3.75, 1.35, (0.9, 0.6, 1.7)), (-5.05, -3.6, 2.6, (1.1, 0.8, 1.3)), (-4.4, -3.8, 3.15, (1.9, 0.6, 0.7)), (-5.2, -2.4, 2.9, (0.6, 1.9, 1.0))):
            crown(name, (x, y, z), size, *IVY, dense=4.0)
        for i in range(2):
            wood(name, (-4.85 - 0.08 * i, -3.72, 0.45), (0.06, 0.06, 2.4 - 0.4 * i), WOOD, crook=0.09)
    elif how == "plain":
        worn(name, "moss", (-5.0, 2.2, 4.3), (3.4, 4.4, 1.7), 0.9)


def street_lamp(name, mended):
    """At the way, 3.9 yards high. One leans, the other was broken once and is bound to a second post."""
    tip = 0.0 if mended else 0.17
    piece(name, "column", (0, 0, 0), (0.52, 0.52, 0.35), STONE, brush=0.22, chip=0.09, sides=8)
    wood(name, (0, 0, 0.3), (0.21, 0.21, 3.6), crook=0.05, lean=(tip, 0.0, 0.0))
    if mended:
        wood(name, (-0.19, 0.03, 0.3), (0.15, 0.17, 1.9), NEW, crook=0.02, chip=0.03)
        for z in (0.85, 1.25, 1.9):
            piece(name, "box", (-0.08, 0.01, z), (0.42, 0.27, 0.075), ROPE, brush=0.35, chip=0.02, pitch=4.0 - 5 * (z > 1))
    else:
        worn(name, "bare", (0.05, 0, 1.4), (0.8, 0.8, 1.1), 0.9)
    wood(name, (0.45 + tip, 0, 3.55), (1.45, 0.17, 0.19), crook=0.03, chip=0.05, climb=0.0 if mended else -0.1)
    wood(name, (0.2 + tip, 0, 3.12), (0.62, 0.11, 0.11), climb=0.5)
    piece(name, "box", (0.45 + tip, 0, 3.9), (1.75, 0.64, 0.15), BLACK, brush=0.35, chip=0.1, top=0.7, climb=0.07 if mended else -0.12)
    lantern(name, 0, 3.5 if mended else 3.42, "round", x=0.85 + tip, reach=7.5)
    worn(name, "soot", (0.85 + tip, 0, 3.75), (1.1, 0.8, 0.7), 1)
    worn(name, "moss", (-0.1, 0.1, 0.15), (0.8, 0.8, 0.8), 1)


def lantern_line():
    """A rope over the way that nobody has pulled tight, with lanterns from several years."""
    name = "lantern_line"
    for x, high in ((-9, 5.6), (9, 5.75)):
        piece(name, "column", (x, 0, 0), (0.31, 0.31, high), WOOD, brush=0.35, crook=0.07, sides=8, top=0.8, lean=(-0.012 * x, 0.0, 0.0))
        piece(name, "ball", (x * 0.99, 0, high - 0.1), (0.36, 0.36, 0.38), GOLD, brush=0.2, sides=8)
        worn(name, "moss", (x, 0, 0.1), (0.8, 0.8, 0.9), 1)

    def high_at(x):
        return 4.23 + 1.1 * (x / 9) ** 2 + 0.16 * x / 18
    piece(name, "rod", (0, 0, 4.2), (18, 0.07, 0.06), BLACK, bend=1.1, climb=0.16, sides=5)
    # the lanterns 1.95 to each side are as wide as a head, and hang where whoever looks along the middle of a way finds them: so the line gives way before the camera
    for i, x in enumerate((-7.7, -6.0, -3.75, -1.95, 0.1, 1.95, 3.95, 5.7, 7.85)):
        how, scale, reach = (("round", 0.80, 7), ("slim", 0.84, 0), ("round", 0.72, 0), ("round", 0.80, 0), ("slim", 0.88, 7), ("round", 0.79, 0), ("out", 0.76, 0), ("slim", 0.84, 0), ("round", 0.78, 7))[i]
        lantern(name, 0, high_at(x) - 0.05 - 0.07 * (i % 3 == 1), how, x=x, scale=scale, reach=reach)
    for x in (-5.0, -1.0, 4.8):     # knots with a strip of cloth
        piece(name, "box", (x, 0, high_at(x) - 0.42), (0.13, 0.03, 0.44), CLOTH if x != -1.0 else PAPER, brush=0.15, chip=0.05, lean=(0.05, 0.0, 0.0))


def banner():
    name = "banner"
    piece(name, "column", (0, 0, 0), (0.15, 0.15, 5.5), WOOD, brush=0.35, crook=0.08, sides=6, lean=(0.06, 0.0, 0.0))
    wood(name, (0.46, 0, 5.12), (0.98, 0.07, 0.07), crook=0.02, climb=0.06)
    piece(name, "box", (0.47, 0, 2.5), (0.82, 0.05, 2.62), CLOTH, brush=0.17, crook=0.05, lean=(0.02, 0.0, 0.0))
    # its end is torn into three
    for x, long, sway in ((0.20, 1.15, 0.05), (0.47, 0.82, -0.04), (0.74, 1.3, 0.09)):
        piece(name, "box", (x - sway, sway, 2.52 - long), (0.24, 0.045, long), CLOTH, brush=0.17, crook=0.03, chip=0.06, lean=(sway, -sway, 0.0))
    piece(name, "ball", (0.47, 0, 4.0), (0.56, 0.12, 0.56), PAPER, brush=0.1, sides=10)
    piece(name, "ball", (0.47, 0, 4.1), (0.24, 0.16, 0.34), RED, brush=0.1, sides=8, lean=(0.04, 0.0, 0.0))
    piece(name, "box", (0.45, 0, 2.6), (0.22, 0.09, 1.15), PAPER, brush=0.12, chip=0.05, lean=(0.03, 0.0, 0.0))
    worn(name, "moss", (0, 0, 0.1), (0.5, 0.5, 0.9), 1)


def wall():
    """Eight yards of it, many times in a row: so nothing on it may catch the eye."""
    name = "wall"
    piece(name, "box", (0, 0, 0), (8, 0.9, 0.7), STONE, brush=0.20)
    piece(name, "box", (0, 0, 0.7), (8, 0.6, 2.2), PLASTER, brush=0.10)
    wood(name, (0, 0, 1.6), (8.02, 0.70, 0.17), crook=0.03)
    piece(name, "box", (0, 0, 0.7), (0.3, 0.72, 2.2), WOOD, brush=0.3, columns=2, across=7.7)
    piece(name, "roof", (0, 0, 2.85), (8.3, 1.9, 0.75), TILE, brush=0.16, top=1.0, sides=14)
    piece(name, "box", (0, 0, 3.5), (8.3, 0.36, 0.3), BLACK, brush=0.3, crook=0.03)
    worn(name, "moss", (-1.9, 0, 0.5), (3.6, 1.6, 1.3), 0.9)
    worn(name, "moss", (2.6, 0, 0.3), (2.0, 1.6, 0.9), 0.8)


def west_ground(way_up):
    """The way is worn, and its edge is where grass and feet have agreed on it. What grows stands along walls, trees and stones, and low at the edge of the way."""
    name = "west_ground"
    piece(name, "box", (0, 0, -2.2), (40, 72, 2.2), GRASS, brush=0.07)
    piece(name, "box", (0, 0, -0.05), (39.6, 7.2, 0.054), WAY, brush=0.09)
    for i in range(34):
        x, side = -19 + 38 * (i // 2 + 0.5 * (i % 2)) / 17, 1 if i % 2 else -1
        wide, deep = 2.6 + 1.1 * math.sin(i * 7.3), 1.0 + 0.45 * math.sin(i * 3.1)
        onto = i % 3 != 0          # the way goes into the grass, or grass onto the way
        piece(name, "column", (x, side * (3.7 + (0.0 if onto else 0.25)), -0.05), (wide, deep, 0.0532 + (0.0 if onto else 0.0025) + 0.0002 * (i % 4)), WAY if onto else GRASS,
            brush=0.09 if onto else 0.07, chip=0.3, sides=9, turn=float(8 * math.sin(i * 5)))
    # paler where everybody walks
    for i, x in enumerate((-17.5, -13.6, -9.8, -6.2, -2.4, 1.6, 5.4, 9.6, 13.4, 17.0)):
        piece(name, "column", (x, 0.9 * math.sin(i * 1.9), -0.05), (4.4 + math.sin(i * 4.0), 2.7 + 0.7 * math.sin(i * 2.6), 0.0552 + 0.0003 * (i % 2)), PALE_WAY, brush=0.09, chip=0.4, sides=10,
            turn=float(10 * math.sin(i * 3)))
    way_up(name, -14.4 + 36, 22, -1)
    way_up(name, -14.4 + 36, -8, -1, 3)
    lines = [((-55, y), (-18, y), 1.6, 0.17, DRY) for y in (4.75, -4.75)]                                       # the edges of the way
    lines += [((-31, 8.6), (-21, 8.6), 4.2, 0.24, DRY), ((-45, 7.6), (-35, 7.6), 4.2, 0.24, DRY), ((-31, -8.6), (-21, -8.6), 4.2, 0.24, DRY)]       # before the houses
    lines += [((x, s * 9.5), (x, s * 17.5), 4.2, 0.30, None) for s in (1, -1) for x in (-31.55, -20.45)] + [((x, 8.5), (x, 16.5), 4.2, 0.30, None) for x in (-45.55, -34.45)]
    lines += [((-54.85, 6), (-54.85, 35), 2.2, 0.32, DRY), ((-54.85, -35), (-54.85, -6), 2.2, 0.32, DRY)]           # along the wall
    lines += [((-54, y), (-18, y), 2.2, 0.32, None) for y in (34.85, -34.85)]
    lines += [((-17.05, a), (-17.05, b), 3.4, 0.22, None) for a, b in ((4.8, 19.2), (25, 35), (-35, -10), (-6, -4.8))]       # above the stream
    lines += around(-31, 8.6, 0.85, 6, 0.22, CHERRY) + around(-20.5, -9.5, 1.0, 6, 0.22, CHERRY)
    for x, y, far in ((-41, -11, 0.75), (-22, 26, 0.8), (-28, -27, 0.8), (-17.8, 8, 1.25), (-17.6, -18, 1.25), (-45, -24, 1.25), (-33, 20.5, 3.05)):
        lines += around(x, y, far, 5, 0.26, DRY)
    # the doors, the red door and the way to it, the board and the sign stay free
    verge(name, (-36, 0), lines, ((-27.2, -9.4, -24.8, -7), (-27.2, 7, -24.8, 9.4), (-41.2, 6, -38.8, 8.4), (-37.4, -12, -31.8, -4), (-38.6, -5, -35, 5)))


def half_eaten_meal():
    """On the boards before a house: somebody will be back."""
    name = "half_eaten_meal"
    piece(name, "box", (0, 0, 0), (0.92, 0.62, 0.1), RED, brush=0.18, chip=0.03)
    piece(name, "box", (0, 0, 0.1), (0.8, 0.5, 0.012), BLACK, brush=0.2)
    piece(name, "column", (-0.2, 0.03, 0.1), (0.22, 0.22, 0.17), INDIGO, brush=0.15, sides=10, top=1.55)
    piece(name, "ball", (-0.2, 0.03, 0.2), (0.29, 0.29, 0.14), PAPER, brush=0.08, sides=8)
    piece(name, "column", (0.2, 0.1, 0.1), (0.24, 0.24, 0.09), PAPER, brush=0.1, sides=10, top=1.4)
    piece(name, "ball", (0.19, 0.1, 0.13), (0.24, 0.1, 0.08), (0.85, 0.45, 0.24), brush=0.2, sides=8, turn=25)
    piece(name, "column", (0.33, -0.15, 0.1), (0.13, 0.13, 0.17), (0.42, 0.50, 0.40), brush=0.15, sides=8, top=1.15)
    for i in range(2):
        piece(name, "box", (0.02 + 0.05 * i, -0.17, 0.115), (0.56, 0.022, 0.022), WOOD, turn=4.0 + 9 * i)
    # the cushion lies as it was left
    piece(name, "box", (0.02, 0.85, 0), (0.82, 0.74, 0.13), OCHRE, brush=0.18, crook=0.03, chip=0.07, turn=14)


def firewood():
    name = "firewood"
    for level in range(5):
        for i in range(8 - (level > 2) * 2 - (level > 3) * 3):
            luck = math.sin(i * 12.9 + level * 7.7)
            thick = 0.21 + 0.03 * luck
            piece(name, "rod", (-0.84 + 0.235 * i + 0.11 * (level % 2), 0.03 * luck, 0.185 * level - 0.0), (0.72 + 0.08 * luck, thick, thick), (0.36, 0.23, 0.16) if (i + level) % 3 else (0.44, 0.29, 0.19),
                brush=0.35, sides=6, turn=90)
    for x in (-1.06, 1.12):
        wood(name, (x, 0, 0), (0.1, 0.12, 1.15), crook=0.03, lean=(0.03, 0.0, 0.0))
    # a log to chop on, and the axe in it
    piece(name, "column", (1.75, -0.2, 0), (0.62, 0.62, 0.5), (0.42, 0.28, 0.19), brush=0.3, chip=0.05, sides=10)
    piece(name, "box", (1.72, -0.24, 0.42), (0.3, 0.05, 0.22), (0.55, 0.57, 0.64), brush=0.25)
    wood(name, (1.86, -0.24, 0.52), (0.055, 0.05, 0.85), NEW, crook=0.02, lean=(0.45, 0.0, 0.0))
    for x, y, turn in ((1.3, -0.62, 30.0), (2.2, -0.5, 100.0), (1.75, 0.35, 160.0)):
        piece(name, "box", (x, y, 0), (0.24, 0.09, 0.05), NEW, brush=0.3, chip=0.03, turn=turn)


def straw_sandals():
    """Two pairs, one of them a child's and kicked off."""
    name = "straw_sandals"
    for x, y, turn, size in ((-0.12, 0, 4.0, 1.0), (0.13, 0.02, -3.0, 1.0), (0.52, 0.1, 38.0, 0.68), (0.72, -0.14, -62.0, 0.68)):
        a = math.radians(turn)
        piece(name, "ball", (x, y, -0.03), (0.17 * size, 0.42 * size, 0.09), STRAW, brush=0.3, sides=9, turn=turn)
        for side in (-1, 1):
            ahead = 0.07 * size
            piece(name, "rod", (x + (0.035 * side * math.cos(a) - ahead * math.sin(a)) * size, y + 0.035 * side * math.sin(a) + ahead * math.cos(a), 0.05), (0.17 * size, 0.025, 0.02),
                CLOTH if size < 1 else INDIGO, sides=5, turn=turn + 90 + 24 * side, climb=0.02 * size)


def washing_line():
    name = "washing_line"
    for x in (-3, 3):
        piece(name, "column", (x, 0, 0), (0.14, 0.14, 2.7), WOOD, brush=0.35, crook=0.06, sides=6, lean=(-0.05 * x / 3, 0.0, 0.0))
    piece(name, "rod", (0, 0, 2.25), (6, 0.035, 0.03), STRAW, bend=0.35, climb=0.06, sides=5)
    for x, wide, long, colour in ((-1.95, 1.0, 1.25, INDIGO), (-0.75, 0.55, 0.8, PAPER), (-0.1, 0.5, 0.7, PAPER), (1.05, 1.15, 1.15, OCHRE), (2.1, 0.45, 0.6, CLOTH)):
        top = 2.27 + 0.35 * (x / 3) ** 2
        sway = 0.06 + 0.05 * math.sin(x * 4)
        piece(name, "box", (x, -sway, top - long), (wide, 0.035, long), colour, brush=0.13, crook=0.03, chip=0.07, lean=(0.0, sway, 0.0))
        if wide > 0.9:             # sleeves
            piece(name, "box", (x, -0.4 * sway, top - 0.42), (wide * 1.65, 0.05, 0.36), colour, brush=0.13, chip=0.08)


def street(way_up):
    main_gate()
    house("house", "plain")
    house("house_mended", "mended")
    house("house_overgrown", "overgrown")
    street_lamp("street_lamp_leaning", False)
    street_lamp("street_lamp_mended", True)
    lantern_line()
    banner()
    wall()
    west_ground(way_up)
    half_eaten_meal()
    firewood()
    straw_sandals()
    washing_line()
