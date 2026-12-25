"""Test pieces of clothing: plain shapes to try dressing with, on the skeleton of every body. None is final. --piece says which of them. Metres."""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from curse_parts import from_axis, hang
from figure import TRUNK, arm_weights, spine
from kit import curve, smooth, unit
from person import make, option
from village_parts import Villager

COLOURS = {"cloth": "2A2D38", "cloth dark": "191B24", "edge": "D9D2C0", "grey": "6C6A72", "grey dark": "46444E", "indigo": "2F3F78", "indigo dark": "1D2850",
           "bone": "CFC6B0", "red dark": "4A1620", "red": "8E2A34", "white": "E8E4DA", "white shade": "B0A99C", "teal": "2F8F88", "gold": "C89B3C", "gold dark": "7E5F22", "leather": "5A4030"}
OUTSIDE = [(z, w + .020, front + .024, back + .022, y) for z, w, front, back, y in TRUNK]


def over_back(p):
    """What falls from the shoulders: with the back, and from the hips on with the legs."""
    return hang(.2)(p) if p[2] < 1.03 else spine(min(p[2], 1.46))


class Clothes(Villager):
    def around_head(self, rows, half, outer, inner, held, middle=180, nu=16, nv=8, rim=None):
        """Cloth round the head. rows: share of the way down, height, radius, how far back its middle is."""
        at = curve(rows)

        def place(s, t):
            z, r, y = at(t)
            a = math.radians(middle + half * s)
            return np.array((r * math.sin(a), y - r * 1.12 * math.cos(a), z))
        self.sheet(place, .6, .5, nu, nv, outer, inner, held, lambda p: np.array((p[0], p[1] - .02, .02)), thick=.008, rim=rim)

    def hood(self):
        held = lambda p: {"Head": smooth(1.50, 1.58, p[2]), "spine_03": 1 - smooth(1.50, 1.58, p[2])}
        self.around_head([(0, 1.925, .012, .045), (.12, 1.905, .085, .042), (.32, 1.82, .150, .035), (.55, 1.70, .158, .03), (.76, 1.56, .118, .03), (.88, 1.50, .150, .03), (1, 1.44, .205, .03)],
                         138, "cloth", "cloth dark", held, rim="edge")

    def hat(self):
        self.turned((0, .035, 1.795), (0, -.05, 1), [(0, .335), (.012, .335), (.075, .20), (.135, .06), (.15, .012)], ["leather", "bone", "bone", "bone"], {"Head": 1}, 20)

    def veil(self):
        held = lambda p: {"Head": smooth(1.48, 1.55, p[2]), "neck_01": 1 - smooth(1.48, 1.55, p[2])}
        self.around_head([(0, 1.655, .108, .02), (.4, 1.60, .104, .015), (1, 1.50, .112, .01)], 88, "red dark", "red", held, 0, rim="red")

    def upper(self, cloth, dark, edge):
        size = curve(OUTSIDE)
        self.skin([], cloth, size=size)
        cuff = .712
        rows = [(x, *(self.arm_size(x) + .013 + .012 * smooth(.45, .70, x))) for x in (.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .52, .58, .65, .69, cuff)]
        self.sleeve(rows + [(cuff - .004, .026, .024)], [cloth] * 14 + [edge, dark], size=size, outer=15)

    def coat(self):
        self.upper("cloth", "cloth dark", "edge")
        for middle in (0, 180):
            self.hanging(middle, 91, 1.02, .70, .30, "cloth", "cloth dark", hang(.06), lift=.030, rim="edge")

    def long_coat(self):
        self.upper("white", "white shade", "gold")
        self.hanging(180, 152, 1.02, .30, .55, "white", "white shade", hang(.09), lift=.032, nu=24, nv=9, rim="gold")

    def gloves(self):
        self.hands("leather")
        rows = [(x, *(self.arm_size(x) + m)) for x, m in ((.60, .016), (.64, .013), (.70, .010), (.742, .008))]
        # a cuff over the wrist, closed to both sides
        from figure import ARM_AT
        from kit import tube
        v, f = tube([((x, *ARM_AT(x)), (0, d, 0), (0, 0, h)) for x, d, h in rows], 12, closed=True)
        self.both(v, f, "grey", arm_weights)

    def girdle(self):
        self.sash(.985, 1.095, .034, "indigo", more=((1.025, 1.055, .042, "edge"),))
        self.hanging(22, 14, 1.03, .62, .25, "indigo", "indigo dark", hang(.05), lift=.046, nu=4, rim="edge")

    def trousers(self):
        self.sash(.868, .99, .016, "grey")
        self.short_trousers(.15, .040, "grey", "grey dark", .03, .022)

    def shoes(self):
        self.boots("leather", "bone", "grey")

    def cloak(self):
        def place(s, t):
            z = 1.485 + (.24 - 1.485) * t
            p = self.on_trunk(180 + (62 + 20 * smooth(0, .5, t)) * s, max(z, 1.10))
            q = np.array((p[0] * (1.05 + .85 * t), p[1] + .10 * t, z))
            return q + unit(from_axis(q)) * (.045 + .02 * math.sin(9 * s) * t)
        self.sheet(place, .8, 1.25, 18, 10, "teal", "cloth dark", over_back, thick=.008, rim="edge")


PIECES = {"hood": Clothes.hood, "hat": Clothes.hat, "veil": Clothes.veil, "coat": Clothes.coat, "long_coat": Clothes.long_coat, "gloves": Clothes.gloves,
          "sash": Clothes.girdle, "trousers": Clothes.trousers, "boots": Clothes.shoes, "cloak": Clothes.cloak}


def character():
    body = Clothes(TRUNK)
    PIECES[option("--piece")](body)
    return body.f


make("test_" + option("--piece"), COLOURS, character)
