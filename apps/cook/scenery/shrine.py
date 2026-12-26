"""The upper terrace: the shrine, an old pagoda, and what the one who sweeps here has left standing."""
import math

from gate import lantern
from green import CHERRY, DRY, around, verge
from hand import BLACK, GOLD, PALE, PAPER, RED, STONE, STRAW, WOOD, piece, worn
from street import CLOTH, FLOOR, GRASS, PALE_WAY, PLASTER, ROPE, SLEEP, WAY, WINDOW, window, wood

ROOF, FADED, OLD = (0.46, 0.16, 0.20), (0.62, 0.17, 0.14), (0.80, 0.73, 0.66)


def upper_ground():
    """The way from the stairs to the shrine, and the branch to the pagoda."""
    name = "upper_ground"
    piece(name, "box", (0, 0, -0.4), (40, 72, 0.4), GRASS, brush=0.07)
    piece(name, "box", (-7, 0, -0.05), (24.6, 7.2, 0.054), WAY, brush=0.09)
    piece(name, "box", (0, 11, -0.05), (7.2, 15.4, 0.054), WAY, brush=0.09)
    for i in range(16):
        side = 1 if i % 2 else -1
        piece(name, "column", (-18.2 + 3.2 * (i // 2) + 0.9 * (i % 2), 3.7 * side, -0.05), (3.6 + math.sin(i * 7.3), 1.1 + 0.4 * math.sin(i * 3.1), 0.0532 + 0.0003 * (i % 4)), WAY, brush=0.09, chip=0.3, sides=9)
    for i in range(10):
        side = 1 if i % 2 else -1
        piece(name, "column", (3.7 * side, 5.2 + 3 * (i // 2) + 0.8 * (i % 2), -0.05), (1.1 + 0.4 * math.sin(i * 3.7), 3.3 + 0.8 * math.sin(i * 2.2), 0.0533 + 0.0003 * (i % 3)), WAY, brush=0.09, chip=0.3, sides=9)
    for i in range(8):
        piece(name, "column", (-18 + 2.9 * i, 0.5 * math.sin(i * 1.7), -0.05), (4.0 + math.sin(i * 4.0), 2.8 + 0.6 * math.sin(i * 2.6), 0.0555 + 0.0003 * (i % 2)), PALE_WAY, brush=0.09, chip=0.4, sides=10)
    lines = [((36, 4.9), (48.8, 4.9), 2, 0.18, CHERRY), ((36, -4.9), (47, -4.9), 2, 0.18, CHERRY)]
    lines += [((52.2, 24.2), (52.2, 12), 5, 0.26, DRY), ((64, 12), (64, 24.2), 5, 0.26, DRY), ((52.4, 24.2), (64, 24.2), 5, 0.28, DRY)]         # the foot of the pagoda
    lines += [((35.2, 5), (35.2, 35), 2.2, 0.28, None), ((35.2, -35), (35.2, -5), 2.2, 0.28, None), ((72.85, -34.8), (72.85, 34.8), 2, 0.32, None)]
    along, across = math.cos(math.radians(-60)), math.sin(math.radians(-60))

    def by(x, y):               # beside the shrine, which stands turned at (54, -6)
        return 54 + along * x - across * y, -6 + across * x + along * y
    lines += [(by(-5.8, -4.2), by(-5.8, 4.6), 6, 0.26, DRY), (by(5.8, 4.6), by(5.8, -4.2), 6, 0.26, DRY), (by(-5.6, 4.9), by(5.6, 4.9), 5, 0.3, None)]
    verge(name, (54, 0), lines)


def shrine():
    """Its steps, floor and walls are where they were. The cord of the bell is worn by hands."""
    name = "shrine"
    piece(name, "box", (0, 0, 0), (11, 9, 0.9), STONE, brush=0.2, chip=0.13)
    piece(name, "stairs", (0, -5.4, 0), (1.8, 4, 0.9), PALE, brush=0.2, chip=0.06, turn=90, sides=4)
    piece(name, "box", (0, 0, 0.9), (8.4, 6, 3.4), PLASTER, brush=0.14)
    for x, y in ((-4.2, -3), (-4.2, 3), (4.2, -3), (4.2, 3)):
        wood(name, (x, y, 0.9), (0.38, 0.38, 3.4), crook=0.03)
    wood(name, (0, 0, 0.9), (8.54, 6.14, 0.4))
    wood(name, (0, 0, 3.95), (8.56, 6.16, 0.35))
    window(name, -2.6, -3.03, 1.3, 2.4, 2.4, bars=5)
    window(name, 2.6, -3.03, 1.3, 2.4, 2.4, "patched", bars=5)
    for side in (-1, 1):            # two doors, and one was painted again
        piece(name, "box", (0.55 * side, -3.05, 0.9), (1.07, 0.2, 3), RED if side < 0 else (0.70, 0.14, 0.12), brush=0.22, chip=0.03)
        for z in (1.5, 2.9):
            piece(name, "box", (0.55 * side, -3.17, z), (0.9, 0.05, 0.13), GOLD, brush=0.25, chip=0.02)
    for i, x in enumerate((-4.65, -1.55, 1.55, 4.65)):
        piece(name, "column", (x, -4.1, 0.9), (0.52, 0.52, 3.4), RED, brush=0.24, crook=0.03, sides=10)
        piece(name, "column", (x, -4.1, 0.88), (0.74, 0.74, 0.2), STONE, brush=0.2, chip=0.05, sides=9)
        worn(name, "bare", (x, -4.1, 1.15), (0.9, 0.9, 0.7), 0.8 if i in (1, 2) else 0.45)
    piece(name, "roof", (0, -0.3, 4.2), (13.4, 11.4, 4.4), ROOF, brush=0.17, top=0.5, bend=1.1, sides=16)
    piece(name, "box", (0.05, -0.3, 8.5), (7.2, 0.6, 0.6), GOLD, brush=0.25, crook=0.05, chip=0.08, bend=0.5)
    # the thick rope of straw, with paper, and the bell
    piece(name, "box", (0, -4.4, 3.62), (8.6, 0.42, 0.40), STRAW, brush=0.4, crook=0.05, bend=0.4)
    for i, x in enumerate((-3.3, -2.4, 2.3, 3.4)):
        piece(name, "box", (x, -4.5, 2.95 + 0.05 * math.sin(i * 4)), (0.30, 0.03, 0.62), PAPER, brush=0.1, chip=0.05)
    piece(name, "ball", (0, -4.4, 3.18), (0.44, 0.44, 0.44), GOLD, brush=0.25, sides=10)
    wood(name, (0, -4.45, 1.95), (0.09, 0.09, 1.3), ROPE, crook=0.03)
    wood(name, (0, -4.45, 1.78), (0.15, 0.15, 0.24), CLOTH)
    lantern(name, -4.6, 3.35, "round", x=-1.55, reach=8)
    lantern(name, -4.6, 3.28, "round", x=1.55, scale=0.94, reach=8)
    worn(name, "bare", (0, -4.6, 0.9), (2.4, 2.4, 0.5), 0.8)
    worn(name, "moss", (-5.0, -3.6, 0.3), (3.0, 3.0, 1.1), 1)
    worn(name, "moss", (4.6, 4.0, 0.4), (4.0, 2.0, 1.2), 0.9)
    worn(name, "moss", (3.6, 3.6, 5.0), (5.5, 5.0, 1.8), 0.9)


def pagoda_weathered():
    """Five roofs, each less broad than the one below, and none quite straight. The walls have not been painted for long. Its base and tower are as in map_solids.txt."""
    name = "pagoda_weathered"
    piece(name, "box", (0, 0, 0), (11, 11, 1), STONE, brush=0.2, chip=0.14, top=0.95)
    at, wide = 1.0, 7.0
    for floor in range(5):
        high, half = 3.2 - 0.25 * floor, wide / 2
        piece(name, "box", (0, 0, at), (wide, wide, high), OLD, brush=0.16)
        for x, y in ((-half, -half), (-half, half), (half, -half), (half, half)):
            wood(name, (x, y, at), (0.35, 0.35, high), RED if floor % 2 == 0 else FADED, crook=0.03 if floor < 1 else 0.0)
        wood(name, (0, 0, at), (wide + 0.12, wide + 0.12, 0.34))
        wood(name, (0, 0, at + high - 0.32), (wide + 0.14, wide + 0.14, 0.30))
        glass, tall = wide * 0.46, high - 1.25
        for k, (x, y) in enumerate(((0, -1), (0, 1), (-1, 0), (1, 0))):         # one side of each floor is dark
            lit, out, bar = (floor + k) % 4 != 3, half + 0.03, half + 0.096
            how = {"glows": True} if lit else {"brush": 0.1}
            piece(name, "box", (x * out, y * out, at + 0.62), (glass, 0.12, tall) if y else (0.12, glass, tall), WINDOW if lit else SLEEP, **how)
            many = {"columns": 4, "across": glass / 3} if y else {"rows": 4, "along": glass / 3}
            piece(name, "box", (x * bar, y * bar, at + 0.62), (0.08, 0.1, tall) if y else (0.1, 0.08, tall), WOOD, brush=0.3, **many)
        roof = wide + 5.0 - 0.35 * floor
        piece(name, "roof", (0.03 * math.sin(floor * 3), 0, at + high - 0.05), (roof, roof, 1.75), ROOF if floor != 2 else (0.40, 0.19, 0.24), brush=0.18, top=0.52, bend=0.75, sides=8 - floor,
            turn=0.7 * math.sin(floor * 2.2))
        side = 1 if floor % 2 else -1
        if floor in (0, 1, 3):
            worn(name, "moss", ((roof / 2 - 1.2) * side, roof / 2 - 1.5, at + high + 0.2), (4.0, 4.0, 1.5), 0.95)
        if floor < 2:
            worn(name, "soot", (-half * side, 0.8, at + high), (1.0, 2.4, 1.8), 0.7)
        at, wide = at + high + 1.05, wide - 0.85
    piece(name, "column", (0, 0, at + 0.2), (0.2, 0.2, 3.3), BLACK, brush=0.2, crook=0.05, sides=8)
    for i in range(5):
        piece(name, "column", (0, 0, at + 0.8 + 0.42 * i), (0.95 - 0.12 * i, 0.95 - 0.12 * i, 0.1), GOLD, brush=0.25, sides=10)
    piece(name, "ball", (0, 0, at + 3.3), (0.42, 0.42, 0.55), GOLD, brush=0.2, sides=9)
    worn(name, "moss", (-4.6, -4.6, 0.3), (4.5, 4.0, 1.4), 1)
    worn(name, "moss", (4.4, 2.6, 0.2), (3.0, 5.5, 1.2), 0.9)
    worn(name, "bare", (0, -5.2, 1.0), (3.2, 1.6, 0.5), 0.8)


def broom():
    """Laid down beside a heap of petals that is nearly swept together."""
    name = "broom"
    piece(name, "rod", (0, 0, 0.09), (1.55, 0.045, 0.045), (0.62, 0.50, 0.28), brush=0.3, crook=0.03, sides=6)
    piece(name, "column", (0.92, 0, 0.0), (0.17, 0.30, 0.13), STRAW, brush=0.4, sides=8, chip=0.03)
    piece(name, "box", (1.22, 0, 0.0), (0.55, 0.42, 0.10), STRAW, brush=0.45, chip=0.07)
    piece(name, "box", (0.84, 0, 0.02), (0.08, 0.24, 0.14), ROPE, brush=0.3)
    piece(name, "ball", (1.85, 0.12, -0.08), (0.8, 0.65, 0.26), CHERRY[0], brush=0.35, sides=9, rough=0.12)
    for i in range(9):
        a = 1.3 * i
        piece(name, "column", (1.85 + (0.5 + 0.12 * math.sin(i * 4)) * math.cos(a), 0.12 + 0.48 * math.sin(a), 0.003), (0.19, 0.12, 0.014), CHERRY[i % 2], sides=5, turn=float(41 * i % 180))


def offering_bowl():
    """Rice cakes, an orange and a cup. Somebody was here today."""
    name = "offering_bowl"
    piece(name, "box", (0, 0, 0), (0.95, 0.5, 0.26), FLOOR, brush=0.3, chip=0.04)
    piece(name, "column", (-0.12, 0, 0.26), (0.26, 0.26, 0.13), RED, brush=0.2, sides=10, top=1.6)
    for x, y, z in ((-0.2, 0.02, 0.35), (-0.05, -0.05, 0.35), (-0.12, 0.07, 0.35), (-0.12, 0.0, 0.45)):
        piece(name, "ball", (x, y, z), (0.16, 0.16, 0.12), PAPER, brush=0.1, sides=8)
    piece(name, "ball", (0.24, -0.06, 0.26), (0.17, 0.17, 0.16), (0.95, 0.55, 0.18), brush=0.16, sides=8)
    piece(name, "column", (0.36, 0.12, 0.26), (0.10, 0.10, 0.11), PALE, brush=0.15, sides=8, top=1.2)


def upper_terrace():
    upper_ground()
    shrine()
    pagoda_weathered()
    broom()
    offering_bowl()
