"""The curse user (healer), a warden. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P curse_healer.py -- --skeleton UAL1_Standard.glb --glb curse_healer.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import MAN, flat_eye, frown, knotted
from curse_parts import Order, from_axis, hang, seal
from figure import ARM_AT, trunk_weights
from hair import Hair
from head import CENTRE, HELD, SIZE, Skull, put
from kit import curve, lock, smooth, stroke, through, unit
from person import assemble, make

COLOURS = {
    "skin": "EFD3BE+", "skin shade": "B98A8C+", "skin line": "6B3A3C", "line": "120E14", "white": "FFFFFF+", "white shade": "BBB4C6+", "brow": "2A2422",
    "iris dark": "26300F", "iris": "71893A", "iris light": "C2D07A*", "hair": "38302F", "hair dark": "1D1818", "hair light": "6B6260", "hair grey": "A9A5A6",
    "robe": "566739", "robe dark": "303B26", "under": "2E2624", "trousers": "3A302E", "boot": "2A2220", "sole": "8A6A48", "wood": "5E3524", "bead": "4A2A1E",
    "paper": "EFE4CC", "paper shade": "B59F8C", "seal": "C1152B", "cord": "D21F35"}
TRUNK = [(.872, .158, .092, .106, .006), (.92, .160, .092, .108, .006), (.97, .152, .088, .100, .008), (1.02, .142, .084, .092, .010), (1.07, .136, .082, .086, .012),
         (1.12, .135, .083, .083, .014), (1.18, .139, .087, .083, .016), (1.25, .147, .094, .086, .018), (1.32, .157, .099, .090, .022), (1.372, .163, .097, .093, .027),
         (1.432, .162, .086, .088, .036), (1.461, .148, .072, .078, .038), (1.490, .110, .057, .066, .036), (1.512, .070, .048, .054, .028), (1.535, .046, .038, .042, .020)]
ARM = [(.165, .061, .066), (.225, .058, .062), (.30, .052, .055), (.40, .046, .048), (.47, .038, .038), (.52, .035, .033), (.58, .033, .032), (.66, .027, .025), (.715, .023, .019), (.745, .023, .017)]
EYE = dict(x=.166, z=.408, half=.112, up=.031, down=.043, tilt=-.012, iris=.053, tall=1.10, lash=.028, brow=.021, brow_z=.112, brow_tilt=-.05)
STOLE = .072        # half its width


class Warden(Order):
    def robe(self):
        f, b = self.on_front, self.on_back
        zs = (1.03, 1.10, 1.17, 1.24, 1.31, 1.38, 1.44, 1.48, 1.512)
        wide = lambda z: STOLE * (1 + .10 * smooth(1.2, 1.44, z) - .32 * smooth(1.46, 1.512, z))
        strip = lambda on, lo, hi: [on(lo(z), z) for z in zs] + [on(hi(z), z) for z in zs[::-1]]
        shapes = []
        shapes.append(("under", [f(-.034, 1.535), f(-.040, 1.49), f(0, 1.37), f(.040, 1.49), f(.034, 1.535)]))
        # the stole: two bands in front that meet, one broad behind
        for s in (1, -1):
            shapes.append(("paper", strip(f, lambda z: s * (.004 + .034 * smooth(1.32, 1.49, z)), lambda z: s * wide(z))))
        shapes.append(("paper", strip(b, lambda z: -wide(z), wide)))
        shapes += seal(lambda x, y: b(x * .054, 1.425 - .33 * y), .105)
        for s in (1, -1):
            for top, tall in ((1.36, .13), (1.20, .13)):
                shapes += seal(lambda x, y: f(s * (.041 + .006 * smooth(1.2, 1.34, top - tall * y) + x * .024), top - tall * y), .062, (0, 3, 4))
        self.skin(shapes, "robe", 120)
        self.sleeve(self.arm_rows((.168, .192, .218, .25, .30, .36, .415, .444, .47, .488, .52, .58, .65, .705, .74)), ["robe"] * 11 + ["under"] * 4)
        self.forearms(.56, .762, 6)
        self.hands("skin")

    def sleeves(self):
        """Very wide, hanging back and down from the forearm, so that they fall behind it when the arm is lowered."""
        for side in (1, -1):
            def place(s, t):
                a = math.pi * s
                x = .375 + .300 * t
                y, z = ARM_AT(x)
                deep, tall = (max(q, .044) for q in self.arm_size(min(x, .47)))
                grow = smooth(0, .95, t)
                hang_ = max(math.cos(a), 0) ** .8 * (.275 * grow)
                body_ = np.array((0, math.cos(a) * .70 - math.sin(a) * .71, -math.cos(a) * .71 - math.sin(a) * .70))
                p = np.array((x + .03 * grow * max(math.cos(a), 0), y, z)) + body_ * (deep - .003 + .023 * t) * (1, 1, tall / deep)
                return (p + np.array((0, .70, -.71)) * hang_) * (side, 1, 1)
            wide, long_ = .5, .32
            shapes = [("paper", [(wide * (i / 16 - .5), .298) for i in range(17)] + [(wide * (.5 - i / 16), .278) for i in range(17)])]
            s_ = "_l" if side > 0 else "_r"

            def held(p):
                low = smooth(.425, .507, abs(p[0]))
                return {"upperarm" + s_: 1 - low, "lowerarm" + s_: low}
            inside = lambda p, side=side: np.array((0, p[1] - .10, p[2] - 1.41))
            self.sheet(place, wide, long_, 16, 5, "robe", "robe dark", held, inside, shapes, .007, closed=True, rim="robe dark")

    def skirt(self):
        """The robe to the shins, open at the sides, with the stole drawn on it before and behind."""
        def at(a, z, off):
            p = self.on_trunk(a, max(z, .90))
            far = 1.03 + .20 * smooth(1.03, .88, z) + .50 * smooth(1.0, .25, z)
            fold = 1 + .035 * math.sin(math.radians(a * 8)) * smooth(.95, .4, z)
            p = np.array((p[0] * (far - .10 * smooth(.8, .3, z)) * fold, p[1] * far * fold, z))
            return p + unit(from_axis(p)) * off
        for middle, half, end in ((0, 80, .30), (180, 80, .24)):
            def place(s, t):
                a = middle + half * s * (1 - .05 * t)
                low = end + .05 * s * s
                return at(a, 1.03 + (low - 1.03) * t, 0)

            def across(x, v):
                """How far across the cloth this x lies, at this depth."""
                lo, hi = 0.0, .9
                for _ in range(20):
                    m = (lo + hi) / 2
                    lo, hi = (m, hi) if abs(place(m, v / .78)[0]) < abs(x) else (lo, m)
                return math.copysign(lo, x) * .3, v
            hem = lambda lo, hi: [(.6 * (i / 16 - .5), hi) for i in range(17)] + [(.6 * (.5 - i / 16), lo) for i in range(17)]
            row = lambda v, way: [across(way * (STOLE + .020 * v) * i / 3, v) for i in range(-2, 3)]
            broad = lambda lo, hi, n: ([across(-STOLE - .020 * v, v) for v in np.linspace(lo, hi, n)] + row(hi, 1)
                                       + [across(STOLE + .020 * v, v) for v in np.linspace(hi, lo, n)] + row(lo, -1))
            shapes = [("robe dark", hem(.735, .765)), ("paper", broad(.004, .700, 9)), ("seal", broad(.640, .668, 2))]
            shapes += seal(lambda x, y: across(x * .056, .09 + .43 * y), .110)
            self.sheet(place, .6, .78, 16, 8, "robe", "robe dark", hang(.07), from_axis, shapes, .013, rim="robe dark")

    def belt(self):
        self.ring(1.030, .052, .020, "under")
        self.ring(1.030, .014, .026, "cord")
        p = self.on_trunk(0, 1.03)
        self.knot(p + (0, -.030, 0), (0, -1, 0), {"pelvis": .9, "spine_01": .1}, .060)

    def beads(self):
        """Over the left shoulder, down to the right hip, and up again behind."""
        front = [(48, 1.488), (34, 1.42), (16, 1.34), (-8, 1.26), (-38, 1.18), (-68, 1.12)]
        back = [(-100, 1.10), (-135, 1.15), (-166, 1.23), (-190, 1.32), (-212, 1.41), (-230, 1.475)]
        path = [self.on_trunk(a, z) for a, z in front + back]
        path += [np.array((.104, .036, 1.500))]
        path = path + [path[0]]
        fine = through(path, [i / 400 for i in range(401)])
        steps = np.cumsum([0] + [np.linalg.norm(b - a) for a, b in zip(fine, fine[1:])])
        n = 22
        for i in range(n):
            p = fine[int(np.searchsorted(steps, steps[-1] * i / n))]
            big = i in (3, 15)
            r = .035 if big else .0275
            up = unit(p - (0, .025, p[2] - .35 * max(p[2] - 1.44, 0) * 10))
            q = p + up * (r * .80 + .004)
            self.ball(q, r, "cord" if big else "bead", trunk_weights(p), 6)

    def legs(self):
        """Thin under the robe, so that no knee comes through it in a long stride."""
        rows = ((.835, -.012), (.79, -.018), (.72, -.018), (.64, -.014), (.585, -.010), (.53, -.006), (.47, -.002), (.42, .002), (.39, .003), (.37, .001))
        super().legs([(z, *(self.leg_size(z) + (0, 0, m, m))) for z, m in rows], ["robe dark"] * 3 + ["trousers"] * 7)
        self.shins(.39, .095, 6)
        self.feet()

    def bandage_over_eye(self, skull):
        middle = curve([(-180, 6), (-120, 4), (-90, 0), (-60, -8), (-25, -15), (2, -4), (30, 14), (60, 16), (100, 14), (180, 6)])
        half = curve([(-180, 7), (-60, 9), (-25, 13), (8, 8), (180, 7)])

        def place(s, t):
            az = 180 * s
            return put(skull.on(az, middle(az) + half(az) * (1 - 2 * t), .018))
        out = lambda p: p - put(CENTRE)
        crease = [("paper shade", [(.6 * (i / 28 - .5), .034) for i in range(4, 20)] + [(.6 * (i / 28 - .5), .030) for i in range(19, 3, -1)])]
        eye = -25 / 360 * .6
        crease += seal(lambda x, y: (eye + x * .026, .002 + .064 * y), .036, (1, 2, 3))
        self.sheet(place, .6, .07, 28, 2, "paper", "paper shade", {"Head": 1}, out, crease, .003, closed=True)


def lines(e):
    """Of his years, and a thin beard on the chin."""
    shapes = []
    for s in (1, -1):
        shapes.append(("skin line", stroke([(s * .070, .225), (s * .096, .180), (s * .100, .145)], lambda t: .005 * math.sin(math.pi * min(t + .1, 1)) + .0008)))
        shapes.append(("skin shade", stroke([(s * (e["x"] + e["half"] * u), e["z"] - .060) for u in (-.8, -.2, .4, .9)], lambda t: .010 * math.sin(math.pi * t) + .001)))
    return shapes + [("hair", [(-.020, .078), (.020, .078), (.046, .045), (.040, .012), (0, .008), (-.040, .012), (-.046, .045)])]


def character():
    body, skull = Warden(TRUNK, arm=ARM), Skull(MAN)

    def bandage():
        body.bandage_over_eye(skull)

    def beard():
        v, f = lock([put(p) for p in ((0, -.285, .045), (0, -.318, .0), (.004, -.310, -.085))], .040 * SIZE, .040 * SIZE, lambda p: np.array((0, -1.0, 0)), (0, .4, .75, 1), peak=.3, root=.8, tip=.8, dent=1)
        body.f.add(v, f, "hair", HELD)
    parts = (body.robe, body.sleeves, body.skirt, body.belt, body.beads, body.legs, body.neck, bandage)
    return assemble(body, parts, Hair(body.f, skull, (50, 43)), knotted, lines(EYE) + flat_eye(EYE, 1), (beard,), **frown(.6))


make("curse_healer", COLOURS, character)
