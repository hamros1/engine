"""What grows and lies at the edges of the ground: tufts, small flowers and fallen leaves. All of it is lower than a hand is long, stands along walls, trees and
stones and at the edge of a way, and never on it. So it hides neither feet nor a mark on the ground. It is part of the ground, and needs no thing of its own."""
import math

from hand import piece

BLADES = ((0.30, 0.60, 0.44), (0.38, 0.69, 0.48), (0.50, 0.76, 0.50))
PETALS = ((0.94, 0.92, 0.90), (0.66, 0.60, 0.98), (0.95, 0.72, 0.34))
CHERRY, DRY = ((0.98, 0.56, 0.72), (0.76, 0.36, 0.61)), ((0.62, 0.40, 0.20), (0.47, 0.46, 0.24))


def luck(i, which):
    """The same number each time, 0 to 1."""
    value = math.sin(i * 12.9898 + which * 78.233) * 43758.5453
    return value - math.floor(value)


def tuft(name, x, y, z, tall, i):
    """Three blades, one upright and two that fall away from it, and every second time only two."""
    colour, turn = BLADES[int(3 * luck(i, 1))], 2 * math.pi * luck(i, 3)
    for side in (-1, 0, 1) if i % 2 else (0, 1):
        high, wide = tall * (1.1 if side == 0 else 0.6 + 0.4 * luck(i, 5 + side)), 0.055 + 0.03 * luck(i, 9 + side)
        away = 0.07 * side, (0.65 * side + 0.25 * (luck(i, 12) - 0.5)) * high
        piece(name, "column", (x + away[0] * math.cos(turn), y + away[0] * math.sin(turn), z), (wide, wide * 0.7, high), colour, sides=3, top=0.08, lean=(away[1] * math.cos(turn), away[1] * math.sin(turn), 0.0),
            turn=float(int(120 * luck(i, 8))))


def flower(name, x, y, z, i):
    colour, high = PETALS[int(3 * luck(i, 11)) if luck(i, 12) > 0.4 else 0], 0.09 + 0.07 * luck(i, 13)
    piece(name, "column", (x, y, z), (0.02, 0.02, high), BLADES[1], sides=3)
    piece(name, "column", (x, y, z + high), (0.13, 0.12, 0.022), colour, sides=5, top=0.75, turn=float(int(72 * luck(i, 14))))


def leaf(name, x, y, z, i, colours):
    piece(name, "column", (x, y, z + 0.003), (0.19 + 0.06 * luck(i, 21), 0.10, 0.014), colours[int(2 * luck(i, 22))], sides=4, turn=float(int(180 * luck(i, 23))))


def verge(name, origin, lines, free=()):
    """lines: from, to, so many tufts for ten yards, how tall, colours of leaves or None. All as on the map. free: boxes in which nothing may grow."""
    number = sum(map(ord, name))
    for (x0, y0), (x1, y1), much, tall, leaves in lines:
        long = math.hypot(x1 - x0, y1 - y0)
        for k in range(max(1, round(long * much / 10))):
            number += 1
            # in groups with bare ground between them, as things grow
            at = (k + 0.5 + 0.9 * (luck(number, 31) - 0.5)) / max(1, round(long * much / 10))
            at += 0.35 / max(long, 1) * math.sin(at * long * 2.1)
            aside = 0.30 * (luck(number, 32) - 0.5)
            x, y = x0 + (x1 - x0) * at - aside * (y1 - y0) / max(long, 0.1), y0 + (y1 - y0) * at + aside * (x1 - x0) / max(long, 0.1)
            if any(a <= x <= c and b <= y <= d for a, b, c, d in free):
                continue
            x, y = x - origin[0], y - origin[1]
            tuft(name, x, y, 0.0, tall, number)
            if luck(number, 33) > 0.68:
                flower(name, x + 0.24, y + 0.1 * math.cos(number), 0.0, number)
            if leaves and luck(number, 34) > 0.45:
                leaf(name, x - 0.3 * math.cos(number), y + 0.28 * math.sin(number), 0.0, number, leaves)


def around(x, y, far, much, tall, leaves):
    """The foot of a tree, a stone or a post, with so many tufts: points, for verge."""
    return [((x + far * math.cos(a), y + far * math.sin(a)),) * 2 + (much, tall, leaves) for a in (2 * math.pi * (i + 0.6 * luck(i + int(x * 7), 41)) / much for i in range(much))]
