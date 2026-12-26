"""The training ground: posts that many have struck, and earth that many have trodden. Where one fights the floor stays calm."""
import math

from green import DRY, around, verge
from hand import PAPER, RED, WOOD, piece, worn
from street import FLOOR, GRASS, NEW, ROPE, WAY, wood

EARTH, TRODDEN, SAND, LINE, HEMP, CUT = (0.42, 0.36, 0.30), (0.54, 0.47, 0.38), (0.52, 0.47, 0.44), (0.90, 0.86, 0.78), (0.88, 0.82, 0.68), (0.78, 0.62, 0.42)


def post_ground():
    """Earth, with three paler lanes where one stands and strikes."""
    name = "post_ground"
    piece(name, "box", (0, 0, -2.2), (40, 40, 2.2), EARTH, brush=0.08)
    for k, y in enumerate((-8, 0, 8)):
        for i in range(6):
            piece(name, "column", (-17 + 2.85 * i, y + 0.15 * math.sin(i * 2.3 + k), -0.05), (3.5 + 0.4 * math.sin(i * 3 + k), 2.7 + 0.4 * math.sin(i * 1.9 + k), 0.0535 + 0.0004 * (i % 2)), TRODDEN, brush=0.09,
                chip=0.3, sides=10)
    lines = [((-46.8, 37), (-46.8, 46), 4.5, 0.28, DRY), ((-46.8, 66), (-46.8, 74.2), 4.5, 0.28, DRY), ((-46, 74.85), (-9, 74.85), 4, 0.28, DRY), ((-46, 37.2), (-30, 37.2), 4, 0.28, None)]
    for x, y in ((-10.5, 44.6), (-14.5, 45.4), (-18.5, 46.2), (-46.3, 43), (-46.3, 69), (-36, 74), (-28, 74.2), (-20, 74)):
        lines += around(x, y, 0.42, 4, 0.18, None)
    verge(name, (-28, 56), lines)


def ring_floor():
    """Swept sand between four posts. Nothing lies on it."""
    name = "ring_floor"
    piece(name, "box", (0, 0, -0.2), (40, 40, 0.204), SAND, brush=0.06)
    for side in (-1, 1):
        piece(name, "box", (0, 8 * side, -0.2), (0.3, 14, 0.21), LINE, brush=0.25)


def north_ground():
    name = "north_ground"
    piece(name, "box", (0, 0, -2.2), (56, 56, 2.2), GRASS, brush=0.07)
    lines = [((a, y), (b, y), 3, 0.28, DRY) for y in (42.9, 85.2) for a, b in ((0, 20), (28, 40))]
    verge(name, (20, 64), lines + [((x, 45), (x, 83), 3, 0.28, DRY) for x in (-1.2, 41.2)])


def north_path():
    """From the square to the ring."""
    name = "north_path"
    piece(name, "box", (0, 0, -0.05), (3.0, 32, 0.054), WAY, brush=0.09)
    for i in range(22):
        side = 1 if i % 2 else -1
        piece(name, "column", (1.45 * side, -14.6 + 2.9 * (i // 2) + 0.7 * (i % 2), -0.05), (0.9 + 0.3 * math.sin(i * 3.1), 2.7 + 0.6 * math.sin(i * 1.7), 0.0532 + 0.0003 * (i % 3)), WAY, brush=0.09, chip=0.3, sides=9)


def wooden_post():
    """Bound with rope where the blows land."""
    name = "wooden_post"
    piece(name, "column", (0, 0, 0), (0.40, 0.40, 1.3), (0.42, 0.27, 0.16), brush=0.34, crook=0.03, chip=0.03, sides=10)
    piece(name, "column", (0, 0, 1.29), (0.34, 0.34, 0.05), CUT, brush=0.3, chip=0.03, sides=10)
    for i in range(5):
        piece(name, "column", (0.01, 0, 0.76 + 0.068 * i), (0.47 + 0.02 * math.sin(i * 3), 0.47, 0.062), HEMP, brush=0.35, sides=10)
    piece(name, "box", (0.12, -0.24, 0.52), (0.05, 0.03, 0.27), HEMP, brush=0.3)
    for z, a in ((0.45, 0.4), (0.60, 1.3), (1.16, -0.5), (1.2, 2.6)):       # cuts
        piece(name, "box", (0.155 * math.cos(a), 0.155 * math.sin(a), z), (0.10, 0.09, 0.03), CUT, turn=math.degrees(a) + 90)
    worn(name, "bare", (0, 0, 1.15), (0.7, 0.7, 0.4), 0.8)
    worn(name, "moss", (-0.1, 0.12, 0.05), (0.7, 0.6, 0.4), 0.9)


def mended_fence():
    """Four yards of low rail. One board is new, and two places are tied."""
    name = "mended_fence"
    for i, x in enumerate((-1.95, 0, 1.95)):
        wood(name, (x, 0, 0), (0.17, 0.17, 1.02 + 0.05 * math.sin(i * 4)), crook=0.03, lean=(0.05 * math.sin(i * 3 + 1), 0.04 * math.sin(i * 5), 0.0))
    for k, z in enumerate((0.36, 0.76)):
        for side in (-1, 1):
            wood(name, (0.98 * side, -0.10, z), (2.05, 0.06, 0.15), NEW if (k, side) == (1, 1) else FLOOR, crook=0.03, chip=0.05, brush=0.34, climb=0.02 * math.sin(k * 3 + side))
    for x in (0.0, 1.95):
        piece(name, "box", (x, -0.03, 0.74), (0.24, 0.26, 0.07), ROPE, brush=0.35, chip=0.02)
    worn(name, "moss", (-1.3, 0, 0.1), (2.0, 0.6, 0.7), 0.9)


def worn_practice_sword():
    """A wooden one. It lies where somebody was called to supper, with the cloth for the hands beside it."""
    name = "worn_practice_sword"
    piece(name, "box", (0.18, 0, 0.02), (0.92, 0.055, 0.04), (0.62, 0.46, 0.28), brush=0.34, chip=0.015, turn=14.0)
    piece(name, "box", (-0.40, -0.144, 0.018), (0.30, 0.065, 0.05), RED, brush=0.3, chip=0.01, turn=14.0)
    piece(name, "column", (-0.24, -0.105, 0.02), (0.13, 0.13, 0.03), WOOD, sides=8)
    piece(name, "box", (-0.12, 0.34, 0), (0.42, 0.26, 0.05), PAPER, brush=0.14, crook=0.03, chip=0.05, turn=-20.0)
    worn(name, "bare", (0.4, 0.05, 0.05), (0.6, 0.3, 0.2), 0.9)


def training():
    post_ground()
    ring_floor()
    north_ground()
    north_path()
    wooden_post()
    mended_fence()
    worn_practice_sword()
