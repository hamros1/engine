"""The square between the stream and the stairs: its ground, two tall houses, and three stands that sell fruit, noodles and sweets."""
import math

from green import CHERRY, DRY, around, verge
from gate import lantern, slab
from hand import BLACK, GOLD, PALE, PAPER, RED, STONE, STRAW, WOOD, piece, worn
from street import CLOTH, FLOOR, GRASS, INDIGO, IRON, NEW, OCHRE, PALE_WAY, PLASTER, TILE, WAY, WINDOW, cloth, side_wall, window, wood


def east_ground(way_up):
    """Trodden earth between the stalls. Its edge is ragged, and it is palest where one walks from the bridge to the stairs."""
    name = "east_ground"
    piece(name, "box", (0, 0, -2.2), (42, 72, 2.2), GRASS, brush=0.07)
    piece(name, "box", (-3.5, 0, -0.05), (34.0, 23.4, 0.054), WAY, brush=0.09)
    for i in range(22):             # north and south edge
        x, side = -20 + 33 * (i // 2 + 0.5 * (i % 2)) / 10.5, 1 if i % 2 else -1
        piece(name, "column", (x, side * 11.75, -0.05), (3.4 + math.sin(i * 7.3), 1.2 + 0.5 * math.sin(i * 3.1), 0.0532 + 0.0003 * (i % 4)), WAY, brush=0.09, chip=0.3, sides=9, turn=float(8 * math.sin(i * 5)))
    for i in range(8):              # and that before the stairs
        piece(name, "column", (13.6, -10.5 + 3 * i, -0.05), (1.4 + 0.5 * math.sin(i * 3.7), 3.2 + math.sin(i * 2.2), 0.0530 + 0.0004 * (i % 3)), WAY, brush=0.09, chip=0.3, sides=9)
    for i in range(12):
        x = -18.5 + 2.95 * i
        piece(name, "column", (x, 0.8 * math.sin(i * 1.7), -0.05), (4.2 + math.sin(i * 4.0), 3.0 + 0.8 * math.sin(i * 2.6), 0.0555 + 0.0003 * (i % 2)), PALE_WAY, brush=0.09, chip=0.4, sides=10, turn=float(10 * math.sin(i * 3)))
    for i, (x, y) in enumerate(((-3.5, 5.6), (-14.5, -5.6), (-2, -5.6), (-10, 9.6), (3.2, 10.2), (4, -10.8))):        # before the stalls and the doors
        piece(name, "column", (x, y, -0.05), (4.2 + 0.6 * math.sin(i * 2), 2.4 + 0.4 * math.sin(i * 5), 0.0562), PALE_WAY, brush=0.09, chip=0.4, sides=10)
    way_up(name, -9.6 - 13, -22, 1)
    way_up(name, -9.6 - 13, 8, 1, 3)
    lines = [((x, s * 12.9), (x, s * 21), 4.2, 0.30, None) for s in (1, -1) for x in (-4.15, 8.15, 10.35, 21.7)]          # beside the houses
    lines += [((-7, s * 12.15), (-4.4, s * 12.15), 4.2, 0.2, DRY) for s in (1, -1)] + [((22.4, s * 12.3), (27, s * 12.3), 3.4, 0.22, DRY) for s in (1, -1)]
    lines += [((33.55, 5.2), (33.55, 35), 2.6, 0.32, DRY), ((33.55, -35), (33.55, -5.2), 2.6, 0.32, DRY)]                   # along the wall
    lines += [((-3, y), (33, y), 2.2, 0.32, None) for y in (-34.85, 34.85)]
    lines += [((-6.95, a), (-6.95, b), 3.4, 0.22, None) for a, b in ((4.8, 6), (10, 35), (-19.2, -4.8), (-35, -25))]   # above the stream
    lines += around(-3.2, 10.5, 0.95, 6, 0.22, CHERRY) + around(22.5, 10.8, 0.9, 6, 0.22, CHERRY)
    for x, y, far in ((27, -16, 0.8), (26.5, 22, 0.75), (-4, 29, 0.85), (-6.3, -8.4, 1.2), (-6.2, 20, 1.2), (31, -9, 1.25), (30.5, 9.5, 1.25), (20.6, -5.4, 0.85), (20.6, 5.4, 0.85)):
        lines += around(x, y, far, 5, 0.24, DRY)
    verge(name, (13, 0), lines, ((21, 12, 27, 13), (19, -4, 34, 4), (22, 12, 26, 36)))


def tall_house():
    """Two floors and a balcony on which somebody airs a blanket. Its walls stand where map_solids.txt has them."""
    name = "tall_house"
    piece(name, "box", (0, 0, 0), (11.6, 8.6, 0.5), STONE, brush=0.20, chip=0.12)
    piece(name, "box", (0, 0, 0.5), (11, 8, 3.2), PLASTER, brush=0.14)
    for x, y in ((-5.5, -4), (-5.5, 4), (5.5, -4), (5.5, 4)):
        wood(name, (x, y, 0.5), (0.38, 0.38, 3.2), crook=0.03 if y < 0 else 0.0)
    wood(name, (0, 0, 0.5), (11.12, 8.12, 0.4))
    wood(name, (0, 0, 3.35), (11.14, 8.14, 0.35))
    for side in (-1, 1):
        side_wall(name, side, 5.5 * side, 8.0, 0.5, 3.2, 1, half=0.5)
    window(name, -3.3, -4.03, 0.75, 3.4, 2.4, "somebody")
    window(name, 3.3, -4.03, 0.75, 3.4, 2.4, "patched")
    piece(name, "box", (0, -4.05, 0.5), (2.2, 0.2, 2.8), BLACK, brush=0.2)
    cloth(name, 0, -4.2, 3.28, 2.2, INDIGO, (1.12, 1.2, 1.05, 1.16, 0.98), PAPER)
    piece(name, "roof", (0, 0, 3.5), (14.4, 11.4, 2.2), TILE, brush=0.17, top=0.72, bend=0.6, sides=12)
    piece(name, "box", (0, 0, 4.6), (9, 6.2, 3), PLASTER, brush=0.14)
    for x, y in ((-4.5, -3.1), (-4.5, 3.1), (4.5, -3.1), (4.5, 3.1)):
        wood(name, (x, y, 4.6), (0.36, 0.36, 3))
    wood(name, (0, 0, 4.6), (9.12, 6.32, 0.4))
    wood(name, (0, 0, 7.25), (9.14, 6.34, 0.35))
    window(name, 0, -3.13, 5.0, 7.6, 1.9, bars=13)
    for side in (-1, 1):
        x = 4.53 * side
        piece(name, "box", (x, 0, 5.2), (0.12, 3.4, 1.5), WINDOW, glows=True)
        piece(name, "box", (x + 0.066 * side, 0, 5.2), (0.1, 0.07, 1.5), WOOD, brush=0.3, rows=7, along=0.567)
        for z in (5.165, 5.915, 6.665):
            wood(name, (x + 0.07 * side, 0, z), (0.1, 3.5, 0.08))
        worn(name, "soot", (x, 2.4 * side, 7.4), (0.8, 1.6, 1.8), 0.6)
    for i in range(4):              # the balcony, board by board
        wood(name, (0.05 * math.sin(i * 5), -4.42 + 0.35 * i, 4.75 - 0.01 * (i % 2)), (9.6 + 0.1 * math.sin(i * 3), 0.335, 0.18), NEW if i == 2 else FLOOR, chip=0.04)
    piece(name, "box", (0, -4.55, 4.9), (0.1, 0.1, 0.8), CLOTH, brush=0.2, columns=13, across=0.79)
    wood(name, (0, -4.55, 5.65), (9.8, 0.17, 0.14), CLOTH, brush=0.22)
    # a blanket over the rail, and two pots with something green
    piece(name, "box", (2.35, -4.67, 4.78), (1.5, 0.05, 1.05), OCHRE, brush=0.16, crook=0.03, chip=0.07)
    piece(name, "box", (2.35, -4.55, 5.79), (1.5, 0.27, 0.04), OCHRE, brush=0.16)
    for x, tall in ((-3.9, 0.42), (-3.35, 0.3)):
        piece(name, "column", (x, -4.25, 4.93), (0.28, 0.28, 0.26), (0.55, 0.33, 0.25), brush=0.25, sides=9, top=1.25)
        for i in range(4):
            a = 1.6 * i + x
            piece(name, "column", (x, -4.25, 5.17), (0.08, 0.06, tall), (0.25, 0.50, 0.36), sides=4, top=0.1, lean=(0.2 * math.cos(a), 0.2 * math.sin(a), 0.0))
    piece(name, "roof", (0, 0, 7.4), (12.6, 9.6, 3.4), TILE, brush=0.17, top=0.5, bend=0.8, sides=11)
    piece(name, "box", (0, 0, 10.65), (6.8, 0.5, 0.55), BLACK, brush=0.3, crook=0.05, chip=0.14, bend=0.4, climb=-0.09)
    lantern(name, -5, 3.08, "round", x=-4.4, reach=7)
    lantern(name, -5, 3.0, "round", x=4.4, scale=0.94, reach=7)
    worn(name, "soot", (-4.4, -4.9, 3.6), (1.8, 1.4, 1.2), 0.9)
    worn(name, "bare", (0, -4.2, 0.5), (3.0, 1.2, 0.5), 0.9)
    worn(name, "moss", (-5.4, -3.9, 0.2), (3.4, 2.0, 1.1), 0.9)
    worn(name, "moss", (3.9, 3.5, 4.3), (4.0, 3.6, 1.5), 0.9)


def awning(name, colours, sag, short):
    """Strips of cloth over a stand, from 3.3 yards high behind to 2.55 before. Short: which strip is torn."""
    many = len(colours)
    each = 4.4 / many
    for i, colour in enumerate(colours):
        x, low = -2.2 + each * (i + 0.5), sag * math.sin(math.pi * (i + 0.5) / many)
        piece(name, "box", (x, -0.1, 2.88 - low), (3.1, each * 0.99, 0.045), colour, brush=0.15, turn=90, climb=0.72, bend=0.05)
        long = 0.17 if i == short else 0.32 + 0.05 * math.sin(i * 2.9)
        piece(name, "box", (x, -1.66, 2.57 - low - long), (each * 0.95, 0.04, long), colour, brush=0.15, chip=0.05)


def stand(name, colour, how):
    """What all three have: a table 4.3 yards wide, whose front looks along -y, on four posts. It is as wide as in map_solids.txt."""
    piece(name, "box", (0, 0, 0), (3.95, 1.55, 0.98), FLOOR, brush=0.2)
    for i in range(9):              # its front, board by board
        slip = math.sin(i * 3.3 + how)
        wood(name, (-1.76 + 0.44 * i, -0.79, 0.03 + 0.02 * slip), (0.42, 0.06, 0.94), NEW if (i, how) in ((2, 0), (6, 1)) else (0.31, 0.20, 0.17) if (i + how) % 3 == 0 else FLOOR, chip=0.04, brush=0.34)
    for i in range(3):              # three boards to put things on
        wood(name, (0.04 * math.sin(i * 4 + how), -0.63 + 0.63 * i, 1.0), (4.3, 0.61, 0.12), colour, chip=0.06, crook=0.01)
    for x in (-2, 2):
        wood(name, (x, -1, 0), (0.15, 0.15, 2.66), crook=0.04, lean=(0.05 * math.sin(how + x), 0.0, 0.0))
        wood(name, (x, 1, 0), (0.15, 0.15, 3.24), crook=0.04)
    wood(name, (0, -1, 2.58), (4.3, 0.11, 0.11), crook=0.03)
    worn(name, "bare", (0.2, -0.8, 1.1), (3.2, 0.9, 0.4), 0.85)
    worn(name, "moss", (1.9 if how else -1.9, -0.8, 0.0), (1.8, 1.4, 0.8), 0.9)


def heap(name, x, y, z, colour, size, many, how):
    """Round things, some on others."""
    for i in range(many):
        ring = i < many * 2 // 3
        a = 2.1 * i + how
        far = size * (0.85 if ring else 0.35)
        piece(name, "ball", (x + far * math.cos(a), y + 0.8 * far * math.sin(a), z + (0.0 if ring else 0.72 * size)), (size, size, 0.92 * size), colour if i % 4 else tuple(0.82 * c for c in colour), brush=0.16, sides=9)


def stall_fruit():
    name = "stall_fruit"
    stand(name, WOOD, 0)
    awning(name, (CLOTH, PAPER) * 4, 0.10, 5)
    for i, (x, colour, size) in enumerate(((-1.55, (0.95, 0.55, 0.18), 0.2), (-0.62, (0.86, 0.22, 0.20), 0.18), (0.32, (0.98, 0.62, 0.55), 0.2), (1.3, (0.52, 0.62, 0.24), 0.19))):
        # each kind in a flat basket that is tipped towards who buys
        piece(name, "column", (x, -0.28, 1.12), (0.86, 0.80, 0.13), STRAW, brush=0.35, sides=10, top=1.1, roll=-3.0)
        heap(name, x, -0.28, 1.2, colour, size, 7 if i != 1 else 4, i)
    piece(name, "ball", (1.72, 0.45, 1.12), (0.52, 0.52, 0.46), (0.24, 0.44, 0.26), brush=0.3, sides=9)
    piece(name, "box", (-1.0, 0.6, 1.12), (0.5, 0.05, 0.36), PAPER, brush=0.1, chip=0.03, roll=-8.0)
    lantern(name, -1.2, 2.5, "round", x=-1.7, scale=0.66, reach=5)
    lantern(name, -1.2, 2.44, "slim", x=1.68, scale=0.66, reach=0)


def stall_noodles():
    """The pot is on the fire, the soup steams, and three bowls wait."""
    name = "stall_noodles"
    stand(name, FLOOR, 1)
    awning(name, (INDIGO, INDIGO, PAPER, INDIGO, INDIGO, PAPER, INDIGO), 0.07, 1)
    piece(name, "column", (-1.2, 0.05, 1.12), (0.92, 0.92, 0.22), (0.36, 0.26, 0.25), brush=0.25, sides=10)
    piece(name, "box", (-1.2, -0.42, 1.16), (0.32, 0.06, 0.12), (1.0, 0.55, 0.20), glows=True)
    piece(name, "column", (-1.2, 0.05, 1.34), (0.80, 0.80, 0.42), IRON, brush=0.25, sides=11, top=1.12)
    piece(name, "column", (-1.2, 0.05, 1.70), (0.80, 0.80, 0.07), (0.86, 0.66, 0.40), brush=0.2, sides=11)
    wood(name, (-1.05, 0.1, 1.6), (0.045, 0.045, 0.75), crook=0.01, lean=(0.28, 0.1, 0.0))
    for i, (x, y) in enumerate(((0.1, -0.42), (0.62, -0.36), (1.62, -0.46))):
        piece(name, "column", (x, y, 1.12), (0.25, 0.25, 0.17), (RED, INDIGO, RED)[i], brush=0.18, sides=10, top=1.6)
        piece(name, "column", (x, y, 1.25), (0.35, 0.35, 0.03), (0.93, 0.80, 0.52), brush=0.2, sides=10)
    for i in range(5):              # bowls in a stack, and one more that was put there in a hurry
        piece(name, "column", (1.2 + 0.02 * math.sin(i * 3), 0.42, 1.12 + 0.085 * i), (0.24, 0.24, 0.12), INDIGO if i % 2 else PAPER, brush=0.15, sides=9, top=1.45)
    for i in range(4):              # strips with what there is today
        piece(name, "box", (-0.55 + 0.42 * i, 0.93, 1.75 - 0.05 * (i % 2)), (0.26, 0.03, 0.82), PAPER if i != 2 else OCHRE, brush=0.1, chip=0.04, roll=0.0, lean=(0.03 * math.sin(i * 3), 0.0, 0.0))
        piece(name, "box", (-0.55 + 0.42 * i, 0.905, 1.95), (0.07, 0.02, 0.45), BLACK, brush=0.2)
    for x in (-0.55, 0.85):         # who eats sits here
        piece(name, "column", (x, -1.12, 0), (0.44, 0.36, 0.42), WOOD, brush=0.3, chip=0.04, sides=9)
    worn(name, "soot", (-1.2, 0.0, 2.95), (1.9, 1.9, 1.2), 0.95)
    worn(name, "soot", (-1.2, 0.0, 1.2), (1.5, 1.3, 0.8), 0.8)
    lantern(name, -1.2, 2.5, "round", x=1.7, scale=0.7, reach=5)
    lantern(name, -1.2, 2.5, "out", x=-1.72, scale=0.64)


def stall():
    """Sweets on sticks, and a wheel of paper for children."""
    name = "stall"
    stand(name, WOOD, 2)
    awning(name, (OCHRE, PAPER, OCHRE, OCHRE, PAPER, OCHRE), 0.12, 0)
    wood(name, (-1.0, -0.1, 1.12), (1.35, 0.5, 0.14), NEW, chip=0.04)
    for i in range(6):
        x = -1.52 + 0.21 * i
        piece(name, "box", (x, -0.1, 1.2), (0.025, 0.025, 0.5), STRAW, lean=(0.03 * math.sin(i * 3), 0.0, 0.0))
        for k in range(3 if i != 4 else 1):
            piece(name, "ball", (x + 0.01 * k * math.sin(i * 3), -0.1, 1.42 + 0.12 * k), (0.15, 0.15, 0.13), ((0.98, 0.60, 0.74), PAPER, (0.62, 0.72, 0.42))[k], brush=0.12, sides=7)
    for i, (x, y) in enumerate(((0.35, -0.35), (0.8, -0.3), (0.55, 0.2), (1.35, -0.32))):
        piece(name, "box", (x, y, 1.12), (0.38, 0.32, 0.17), (PAPER, CLOTH, INDIGO, PAPER)[i], brush=0.12, chip=0.03, turn=(4.0, -9.0, 16.0, 3.0)[i])
        piece(name, "box", (x, y, 1.285), (0.40, 0.06, 0.02), GOLD, turn=(4.0, -9.0, 16.0, 3.0)[i])
    piece(name, "box", (1.78, -0.5, 1.12), (0.03, 0.03, 0.85), STRAW)
    for i in range(4):
        a = math.pi / 2 * i + 0.5
        piece(name, "box", (1.78 + 0.13 * math.cos(a), -0.54, 1.90 + 0.13 * math.sin(a)), (0.2, 0.03, 0.11), (CLOTH, GOLD, INDIGO, PAPER)[i], brush=0.1, roll=0.0)
    lantern(name, -1.2, 2.5, "slim", x=-1.7, scale=0.72, reach=5)
    lantern(name, -1.2, 2.46, "round", x=1.72, scale=0.62, reach=0)


def paper_umbrella():
    """Open, and laid on its edge to dry."""
    name = "paper_umbrella"
    many, wide = 12, 1.75
    piece(name, "column", (0, 0, 0.16), (wide, wide, 0.42), RED, brush=0.18, sides=many, top=0.05, roll=58.0)
    piece(name, "column", (0, -0.005, 0.165), (wide * 0.60, wide * 0.60, 0.425), PAPER, brush=0.12, sides=many, top=0.05, roll=58.0)
    piece(name, "column", (0, 0.02, 0.20), (0.05, 0.05, 1.25), STRAW, sides=6, roll=238.0)


def fruit_crates():
    name = "fruit_crates"
    for i, (x, y, z, turn) in enumerate(((0, 0, 0, 3.0), (0.92, 0.06, 0, -6.0), (0.35, 0.04, 0.46, 9.0))):
        for k in range(3):
            for side in (-1, 1):
                a = math.radians(turn)
                off = 0.27 * side
                wood(name, (x - off * math.sin(a), y + off * math.cos(a), z + 0.02 + 0.145 * k), (0.80, 0.035, 0.12), (0.50, 0.36, 0.24) if (k + i) % 2 else FLOOR, chip=0.03, turn=turn)
        for side in (-1, 1):
            wood(name, (x + 0.39 * side * math.cos(math.radians(turn)), y + 0.39 * side * math.sin(math.radians(turn)), z), (0.05, 0.56, 0.44), WOOD, turn=turn)
        piece(name, "box", (x, y, z + 0.02), (0.74, 0.5, 0.30), (0.28, 0.20, 0.16), turn=turn)
    heap(name, 0.92, 0.06, 0.32, (0.95, 0.55, 0.18), 0.19, 6, 1)
    heap(name, 0.35, 0.04, 0.78, (0.86, 0.22, 0.20), 0.18, 7, 2)
    piece(name, "ball", (-0.62, -0.32, 0), (0.18, 0.18, 0.17), (0.95, 0.55, 0.18), brush=0.16, sides=9)       # one rolled away


def square(way_up):
    east_ground(way_up)
    tall_house()
    stall()
    stall_fruit()
    stall_noodles()
    paper_umbrella()
    fruit_crates()
