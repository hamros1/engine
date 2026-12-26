"""Trees: a trunk with a few crooked limbs, and clumps of dabs that leave the sky to be seen between them. The inside of a crown is dark, its upper edge light."""
from hand import WOOD, piece, worn

PINK, DEEP, LIGHT = (1.00, 0.61, 0.78), (0.76, 0.36, 0.61), (1.00, 0.78, 0.88)

# limbs: from, how thick, its end seen from there. clumps: where, how large
CHERRIES = {
    "cherry_wide": ([((0, 0, 0), 1.15, (0.6, 0.2, 3.0)), ((0.55, 0.2, 2.75), 0.68, (-2.3, 1.1, 3.0)), ((0.6, 0.2, 2.7), 0.66, (2.5, -1.1, 3.1)), ((0.6, 0.2, 2.45), 0.5, (0.1, -0.9, 4.3)),
            ((0.6, 0.3, 2.6), 0.4, (0.2, 2.2, 3.2)), ((-0.6, 0.75, 4.1), 0.3, (-1.7, -1.0, 0.7)), ((1.9, -0.3, 4.2), 0.3, (2.2, 1.0, 0.7))],
        [((-1.9, 1.4, 5.7), (3.9, 3.7, 2.5)), ((3.1, -0.9, 5.9), (4.2, 3.6, 2.7)), ((0.8, 2.7, 6.0), (3.4, 3.4, 2.3)), ((0.5, -0.9, 7.0), (3.9, 3.6, 2.5)),
            ((-2.7, -0.6, 4.9), (2.2, 2.4, 1.5)), ((4.4, 0.9, 5.0), (2.3, 2.1, 1.4))]),
    "cherry_tall": ([((0, 0, 0), 1.15, (0.3, -0.5, 2.6)), ((0.3, -0.45, 2.4), 0.75, (-1.2, -1.5, 3.2)), ((0.3, -0.5, 2.3), 0.62, (2.8, 0.9, 2.3)), ((-0.4, -1.3, 4.0), 0.36, (-0.2, 2.6, 2.0)),
            ((1.8, 0.0, 3.6), 0.3, (0.7, -2.0, 1.1))],
        [((-1.1, -1.9, 6.4), (4.4, 3.6, 2.8)), ((3.2, 0.5, 5.2), (3.6, 3.9, 2.1)), ((-0.6, 1.4, 6.5), (3.2, 3.3, 2.3)), ((2.4, -2.1, 5.3), (2.6, 2.3, 1.6)), ((0.6, -0.5, 7.5), (3.0, 2.8, 1.9))]),
    "cherry_split": ([((0, 0, 0), 1.2, (0.6, 0.4, 2.8)), ((0.58, 0.4, 2.6), 0.72, (1.6, 1.6, 2.8)), ((0.55, 0.37, 2.5), 0.7, (-2.6, -0.1, 2.5)), ((-0.8, 0.4, 3.9), 0.34, (-0.7, -2.0, 1.3)),
            ((1.5, 1.2, 4.0), 0.32, (1.9, -1.7, 1.2))],
        [((2.3, 2.1, 6.1), (4.0, 4.0, 2.7)), ((-2.1, 0.4, 5.6), (4.1, 3.4, 2.4)), ((0.4, 0.5, 7.0), (3.8, 3.4, 2.3)), ((-1.5, -1.8, 5.3), (2.4, 2.5, 1.5)), ((3.6, -0.7, 5.4), (2.5, 2.3, 1.6))]),
}
FALLEN = ((0.9, -1.2, 3.6, 2.7, 9), (-1.5, 0.6, 2.4, 1.8, 7), (2.4, 1.5, 1.7, 1.3, 6), (-0.6, -2.9, 1.3, 1.0, 6), (3.4, -0.6, 0.9, 0.7, 5), (-2.7, -1.2, 0.8, 0.6, 5))


def crown(name, middle, size, dark, colour, light, dense=1.0):
    """Dabs around a dark heart. The light ones lie on top, towards the moon."""
    x, y, z = middle
    much = dense * (size[0] * size[1] + 2 * size[0] * size[2]) / 3          # about as many cards for each yard of its surface
    piece(name, "blossom", (x - 0.03 * size[0], y, z - 0.10 * size[2]), tuple(0.80 * s for s in size), dark, sides=int(3.0 * much), rough=0.10)
    piece(name, "blossom", (x, y, z), size, colour, sides=int(5.0 * much), rough=0.28)
    piece(name, "blossom", (x + 0.10 * size[0], y, z + 0.20 * size[2]), tuple(0.84 * s for s in size), light, sides=int(2.0 * much), rough=0.42)


def cherry(name):
    limbs, clumps = CHERRIES[name]
    for i, (foot, thick, way) in enumerate(limbs):
        piece(name, "column", foot, (thick, thick * 0.92, way[2]), WOOD, brush=0.45, crook=0.16 if i else 0.06, sides=9 if thick > 0.6 else 6, top=0.38 if i else 0.55,
            lean=(float(way[0]), float(way[1]), 0.0))
    for middle, size in clumps:
        crown(name, middle, size, DEEP, PINK, LIGHT)
    # what has fallen lies in patches
    for x, y, wide, deep, sides in FALLEN:
        piece(name, "column", (x, y, -0.035), (wide, deep, 0.058), DEEP, brush=0.12, chip=0.45, sides=sides)
    worn(name, "moss", (-0.5, -0.2, 0.3), (1.5, 1.6, 2.6), 1)


PINE = ((0.10, 0.30, 0.30), (0.17, 0.44, 0.38), (0.32, 0.60, 0.48))
# a crooked trunk in three lengths, and pads of needles that lie on their limbs
# Up to two yards a trunk stands in its solid column, 0.9 wide. The bow comes above that
PINES = {
    "pine_bowed": ([((0, 0, 0), 0.85, (0.15, 0.05, 2.1)), ((0.14, 0.05, 2.0), 0.64, (0.6, 0.1, 1.1)), ((0.7, 0.14, 2.95), 0.56, (-0.9, 0.26, 2.05)), ((-0.2, 0.4, 4.9), 0.42, (0.7, -0.4, 2.0)), ((0.6, 0.2, 3.2), 0.28, (1.9, -0.6, 0.5)), ((-0.1, 0.4, 4.6), 0.26, (-1.8, 0.9, 0.4))],
        [((2.3, -0.5, 3.9), (3.4, 2.8, 0.95)), ((-1.8, 1.3, 5.1), (3.2, 2.9, 0.95)), ((1.2, 0.6, 5.9), (2.7, 2.6, 0.85)), ((0.4, -0.1, 7.1), (3.0, 2.6, 1.1))]),
    "pine_straight": ([((0, 0, 0), 0.8, (-0.25, 0.2, 3.2)), ((-0.24, 0.2, 3.1), 0.55, (0.4, -0.3, 3.6)), ((-0.2, 0.2, 3.4), 0.26, (-1.7, -0.8, 0.5)), ((0.0, 0.1, 4.6), 0.24, (1.6, 1.0, 0.4)), ((0.1, 0, 5.6), 0.2, (-1.2, 0.8, 0.4))],
        [((-1.7, -0.7, 4.0), (3.1, 2.8, 0.9)), ((1.5, 1.0, 5.2), (3.0, 2.7, 0.9)), ((-1.0, 0.8, 6.2), (2.4, 2.3, 0.8)), ((0.2, -0.1, 7.2), (2.4, 2.2, 1.1))]),
}


def pine(name):
    limbs, pads = PINES[name]
    for i, (foot, thick, way) in enumerate(limbs):
        piece(name, "column", foot, (thick, thick * 0.92, way[2]), WOOD, brush=0.45, crook=0.1, sides=8 if thick > 0.4 else 6, top=0.6, lean=(float(way[0]), float(way[1]), 0.0))
    for middle, size in pads:
        crown(name, middle, size, *PINE)


def trees():
    for name in PINES:
        pine(name)
    for name in CHERRIES:
        cherry(name)
