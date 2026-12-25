"""The outlines of the eight signs of forged pieces, for the meshes (forged_signs.py) and for their pictures (icons/forge.py)."""
import math

from planar import FLAME, stroke, through


def round_(x, y, r, n=16, tall=1.0):
    return [(x + r * math.sin(2 * math.pi * i / n), y + r * tall * math.cos(2 * math.pi * i / n)) for i in range(n)]


def line(points, wide, n=14, ends=(.35, .35)):
    """A stroke of the brush through the points, thinner at its ends."""
    return stroke([tuple(p[:2]) for p in through([(*p, 0) for p in points], [i / n for i in range(n + 1)])], lambda t: wide * (ends[0] + (1 - ends[0]) * min(t * 4, 1)) * (ends[1] + (1 - ends[1]) * min((1 - t) * 3, 1)))


def lens(a, b, n=8):
    up = [(a * (2 * i / n - 1), b * (1 - abs(2 * i / n - 1) ** 1.8)) for i in range(n + 1)]
    return up + [(x, -y) for x, y in up[-2:0:-1]]


def petal(a, long_, curl):
    s, k = math.sin(a), math.cos(a)
    side = 1 if s > 0 else -1
    turn = lambda x, y: (x * k + y * s, y * k - x * s)
    return [turn(0, .10), turn(side * .10, long_ * .55), turn(side * .02, long_), turn(-side * curl, long_ * .86)]


# On a field from -1 to 1. Each sign is one or more outlines, and the ones without a colour are holes in the one before.
SIGNS = {
    "eye": [[lens(1.0, .62), lens(.78, .42)], [round_(0, 0, .30, 12), [(0, .20), (.055, 0), (0, -.20), (-.055, 0)]], [line([(-.55, .78), (0, .98), (.55, .78)], .13)]],
    "moon": [[[(.92 * math.sin(t), .92 * math.cos(t)) for t in (math.pi * (.12 + 1.76 * i / 24) for i in range(25))] + [(.20 + .66 * math.sin(t), .16 + .66 * math.cos(t)) for t in (math.pi * (1.80 - 1.62 * i / 20) for i in range(21))]]],
    "flame": [[[(x * 1.02, y * 1.0) for x, y in FLAME], [(x * .42 + .04, y * .42 - .32) for x, y in FLAME]]],
    "wave": [[line([(-1.0, -.50), (-.62, -.10), (-.30, .52), (.22, .78), (.66, .50), (.62, .10), (.30, .06), (.22, .30)], .26, 22, (.3, .25))], [line([(-.55, -.58), (-.12, -.20), (.12, -.42), (.52, -.12), (.96, -.36)], .20)], [line([(-.86, -.90), (-.30, -.68), (.10, -.88), (.50, -.66), (.92, -.82)], .16)]],
    "lily": [[line(petal(math.radians(a), long_, curl), .20, 10, (.5, .15))] for a, long_, curl in ((14, .98, .30), (-14, .98, .30), (52, .92, .34), (-52, .92, .34), (92, .84, .30), (-92, .84, .30))] + [[line([(0, .10), (.03, -.45), (-.05, -.98)], .13, 10, (.8, .6))]],
    "gate": [[[(-1.0, .84), (-.55, .70), (0, .66), (.55, .70), (1.0, .84), (.93, .55), (.5, .44), (0, .41), (-.5, .44), (-.93, .55)]], [[(-.80, .20), (.80, .20), (.80, .03), (-.80, .03)]],
             [[(-.60, .38), (-.42, .38), (-.46, -.92), (-.70, -.92)]], [[(.42, .38), (.60, .38), (.70, -.92), (.46, -.92)]], [[(-.09, .36), (.09, .36), (.09, .24), (-.09, .24)]]],
    "fang": [[[(-.98, .62), (-.5, .80), (0, .86), (.5, .80), (.98, .62), (.90, .20), (.74, -.35), (.48, -.92), (.40, -.30), (.30, .18), (.10, .02), (0, -.12), (-.10, .02), (-.30, .18), (-.40, -.30), (-.48, -.92), (-.74, -.35), (-.90, .20)]]],
    "star": [[[((1.0 if i % 2 == 0 else .40) * math.sin(math.pi * i / 5), (1.0 if i % 2 == 0 else .40) * math.cos(math.pi * i / 5) - .06) for i in range(10)], [(.17 * math.sin(math.pi * (2 * i + 1) / 5), .17 * math.cos(math.pi * (2 * i + 1) / 5) - .06) for i in range(5)]]],
}
