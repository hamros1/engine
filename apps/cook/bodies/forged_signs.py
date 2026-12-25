"""The eight signs of forged pieces, each as a small mesh for the place that every coat, mantle and mask leaves free for it: --piece says which, such as sign_moon_coat.
All in the colour of the edges. The eight are those of the agreed page. Metres."""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from figure import TRUNK, spine
from forged_kit import COLOURS, Forge
from forged_mantles import BOSS, ON_BOSS
from forged_masks import HEAD, brow_at
from forged_outlines import SIGNS
from person import make, option

_, sign, shape = option("--piece").split("_")


def character():
    f = Forge(TRUNK)
    # where: from the drawing to the surface, its size, the joints, how thick, and which way it looks. Seen from behind, left is left
    where = {
        "coat": (lambda u, v: f.on_trunk(180 - math.degrees(u / .13), 1.345 + v, .054), .056, lambda p: spine(p[2]), .020, lambda p: np.array((p[0], p[1], 0))),
        "mantle": (lambda u, v: BOSS + np.array((-u, .008, v)), .046, ON_BOSS, .008, lambda p: np.array((0, 1.0, 0))),
        "mask": (lambda u, v: brow_at(u, v, .043), .027, HEAD, .012, lambda p: np.array((0, -1.0, 0))),
    }[shape]
    base, size, held, thick, out = where
    for outlines in SIGNS[sign]:
        big = [[(x * size, y * size) for x, y in o] for o in outlines]
        f.slab([("edge", big[0]), *((None, o) for o in big[1:])], base, held, thick, None, out, (.02, .02), (1,), .002, egg=.6)
    return f.f


make("forged_" + option("--piece"), {"edge": COLOURS["road"]["edge"]}, character)
