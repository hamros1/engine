"""Sayo of Tomoshibi, who strolls before the stalls and knows everybody's secrets. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P sayo.py -- --skeleton UAL1_Standard.glb --glb sayo.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import flat_eye
from figure import ARM_AT
from head import Skull, mouth
from kit import smooth, stroke, through, unit
from person import assemble, make
from village_heads import Hair, knowing, LINE, put_up, under_hair
from village_parts import VILLAGE, Villager, circle, from_axis, hem, robe, spine

COLOURS = {**VILLAGE,
    "skin": "F8E1D6+", "skin shade": "C899A8+", "skin line": "6C3348", "brow": "1C1624", "lid": "A98BB4", "lips": "8C2342",
    "iris dark": "3A3050", "iris": "8F82AE", "iris light": "D6CDEA*", "hair shade": "3A3450", "hair": "262133", "hair dark": "100D18", "hair light": "57527A", "hair white": "EDEAF4", "gold": "E3B044",
    "kimono": "253A8C", "kimono dark": "131D4E", "cloud": "8FA6DC", "collar": "F1ECF6", "trousers": "3A3358", "cord": "FFD36A", "knot": "F0801A", "knot dark": "A94A12", "shawl": "C7B8E6", "shawl dark": "8A78B4", "fan": "F6E8C8"}
TRUNK = [(.872, .162, .086, .110, .006), (.92, .163, .086, .112, .006), (.97, .150, .081, .100, .008), (1.02, .130, .074, .084, .010), (1.07, .117, .070, .074, .012),
         (1.12, .113, .071, .071, .014), (1.18, .118, .080, .073, .016), (1.25, .128, .094, .077, .018), (1.32, .137, .100, .082, .022), (1.372, .142, .093, .084, .027),
         (1.432, .139, .077, .081, .036), (1.461, .127, .063, .073, .038), (1.490, .096, .052, .061, .036), (1.512, .060, .044, .051, .028), (1.535, .039, .036, .040, .020)]
ARM = [(.165, .055, .059), (.225, .051, .055), (.30, .045, .048), (.40, .040, .042), (.47, .037, .037), (.52, .033, .032), (.58, .030, .029), (.66, .025, .023), (.715, .021, .017), (.745, .021, .016)]
EYE = dict(x=.170, z=.406, half=.118, up=.042, down=.046, tilt=.030, iris=.058, tall=1.10, lash=.038, brow=.012, brow_z=.146, brow_tilt=.16)
SHOULDER, HANGS = np.array((.185, 1.435)), math.radians(72)         # how arms hang when she stands and walks
HELD = {"pelvis": .35, "spine_01": .65}


def cloud(place, x, y, w, h):
    """A thin cloud: long, flat below, two swells above."""
    line = [(-1, 0), (-.62, -.30), (0, -.36), (.55, -.28), (1, .02), (.62, .20), (.40, .62), (.12, .70), (-.05, .34), (-.30, .30), (-.44, .56), (-.66, .50), (-.76, .16)]
    return "cloud", [place(x + w * a, y + h * b) for a, b in line]


class Stroller(Villager):
    def kimono(self):
        f, b = self.on_front, self.on_back
        shapes = [("kimono", self.around(.872, .96))]
        shapes.append(("skin", [f(-.030, 1.530), f(-.040, 1.49), f(.0, 1.415), f(.040, 1.49), f(.030, 1.530)]))
        # left over right, with a pale collar under it
        shapes.append(("collar", stroke([f(-.044, 1.512), f(-.030, 1.462), f(.004, 1.405)], lambda t: .024)))
        shapes.append(("collar", stroke([f(.044, 1.512), f(.030, 1.462), f(-.010, 1.395), f(-.060, 1.30)], lambda t: .024)))
        shapes.append(("kimono dark", stroke([f(-.062, 1.505), f(-.052, 1.455), f(-.016, 1.385)], lambda t: .024)))
        shapes.append(("kimono dark", stroke([f(.062, 1.505), f(.051, 1.450), f(.010, 1.375), f(-.048, 1.27), f(-.078, 1.19)], lambda t: .026)))
        place = lambda x, z: b(x, z)
        shapes.append(("glow light", circle(place, .020, 1.345, .074, 18)))
        shapes += [cloud(place, .055, 1.312, .070, .024), cloud(place, -.040, 1.368, .062, .020), cloud(place, -.034, 1.270, .055, .018)]
        self.skin(shapes, "kimono", 120)
        self.sleeve(self.arm_rows((.168, .195, .23, .30, .415, .444, .47, .51, .54, .62, .74)), ["kimono"] * 8 + ["collar"] + ["skin"] * 2)
        self.hands("skin")

    def sleeves(self):
        line = [i / 12 - .5 for i in range(13)]
        shapes = [("glow", [(.5 * x, .306) for x in line] + [(.5 * x, .290) for x in line[::-1]])]
        shapes += [cloud(lambda x, y: (x, y), -.040, .215, .050, .024)]
        self.wide_sleeve("kimono", "kimono dark", start=.36, long_=.28, drop=.27, open_=.018, shapes=shapes)

    def skirt(self):
        """Narrow, open at the left side."""
        def drawing(wide, long_):
            place = lambda x, y: (x, y)
            behind = -.5 * wide + wide * (180 - 82) / 356          # where the middle of the back lies on it
            shapes = [("glow", hem(wide, long_ - .028, long_ - .010, 28))]
            shapes += [("glow light", circle(place, behind + .035, .60, .105, 14))]
            for x, y, w, h in ((.10, .655, .13, .034), (-.05, .55, .11, .028), (-.13, .74, .12, .034), (.16, .80, .11, .030), (-.25, .62, .08, .026)):
                shapes.append(cloud(place, behind + x, y, w, h))
            front = -.5 * wide + wide * (375 - 82) / 356
            shapes.append(("kimono dark", stroke([(front - .075, .0), (front - .070, .30), (front - .050, .62), (front - .030, long_ - .030)], lambda t: .013)))
            for x, y, w, h in ((-.16, .72, .10, .032), (.07, .80, .10, .030), (.05, .62, .07, .024)):
                shapes.append(cloud(place, front + x, y, w, h))
            return shapes
        self.hanging(260, 178, 1.03, lambda s: .080 + .05 * abs(s) ** 6, .30, "kimono", "kimono", robe(.10), drawing, .0, 24, 8, wave=.018, waves=7, narrow=.13, rim="glow dark", thick=.022)

    def obi(self):
        self.sash(.995, 1.170, .014, "knot", 3, ((1.066, 1.092, .021, "cord"),))
        # flat and broad behind: two wings, and the pillow before them
        out = np.array((0, 1.0, 0))
        y = self.on_trunk(180, 1.09)[1]
        for s in (1, -1):
            path = [(s * .02, y + .030, 1.120), (s * .10, y + .050, 1.165), (s * .195, y + .030, 1.185)]
            low = [(s * .02, y + .030, 1.060), (s * .105, y + .050, 1.010), (s * .185, y + .028, .985)]
            for way, w in ((path, .058), (low, .048)):
                def place(u, t):
                    p = through(way, (t,))[0]
                    return p + np.array((-s * .25 * u * w, .010 * (1 - u * u), u * w * (.75 + .4 * t)))
                self.sheet(place, .11, .20, 2, 4, "knot", "knot dark", HELD, lambda p: out, (("cord", [(-.055, .165), (0, .165), (.055, .165), (.055, .180), (0, .180), (-.055, .180)]),), .012, rim="knot dark")
        self.turned((0, y + .012, 1.090), (0, 1, .06), [(0, .080), (.012, .104), (.050, .100), (.064, .078)], ["knot dark", "knot", "knot"], HELD, 12)
        self.box((0, y + .046, 1.090), (.034, 0, 0), (0, .036, 0), (0, 0, .110), "knot dark", HELD)
        self.box((0, y + .052, 1.090), (.112, 0, 0), (0, .034, 0), (0, 0, .013), "cord", HELD)

    def fan(self):
        """Closed, in the sash at her left."""
        p = self.on_trunk(34, 1.10)
        o = unit(from_axis(p))
        a, up = p + o * .012 - (0, 0, .03), unit((.30, -.16, 1))
        side = unit(np.cross(up, o))
        for lo, hi, w, w2, c in ((0, .12, .010, .014, "wood"), (.12, .225, .015, .023, "fan"), (.225, .240, .025, .025, "gold")):
            m, n = a + up * lo, a + up * hi
            v = [q + side * x * k + o * y * .009 for q, k in ((m, w), (n, w2)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            self.f.add(v, [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)], c, {"spine_01": .7, "spine_02": .3})
        self.cord([a + up * .115 + o * .010, a + up * .10 + o * .026 + side * .02, a + up * .03 + o * .036 + side * .026, a - up * .05 + o * .036 + side * .022], .0075, "cord", HELD, 6, 5)

    def shawl(self):
        """Over both elbows, in a long bow behind the back. It is laid out for arms that hang, and turned back from there to the T."""
        share = lambda u: smooth(.30, 1, u)

        def place(s, t):
            u, side = abs(s), math.copysign(1, s)
            x, z = .285 * u ** .85, 1.215 - .285 * (1 - u ** 2.0) - (.110 + .055 * (1 - u ** 2)) * t
            y = .085 + .130 * (1 - u ** 3) + .020 * math.sin(math.pi * t)
            a, (cx, cz) = share(u), SHOULDER
            c, n = math.cos(HANGS), math.sin(HANGS)
            turn = np.array(((1 - a + a * c, a * n), (-a * n, 1 - a + a * c)))
            x, z = np.linalg.solve(turn, np.array((x - cx, z - cz))) + SHOULDER
            return np.array((x * side, y, z))

        def held(p):
            u = near(p)
            j, arm = "_l" if p[0] > 0 else "_r", share(u)
            back = {n: w * (1 - arm) for n, w in spine(1.0).items()}
            return {**back, "upperarm" + j: arm * .75, "lowerarm" + j: arm * .25}
        rows = [(i / 40, t, place(i / 40, t)) for i in range(41) for t in (0, .33, .67, 1)]
        near = lambda p: min(rows, key=lambda r: np.linalg.norm(r[2] - (abs(p[0]), p[1], p[2])))[0]
        edge = lambda lo, hi: [(.8 * (i / 20 - .5), hi) for i in range(21)] + [(.8 * (.5 - i / 20), lo) for i in range(21)]
        self.sheet(place, .8, .16, 16, 3, "shawl", "shawl dark", held, lambda p: np.array((0, 1.0, 0)), (("glow light", edge(.128, .150)),), .008, rim="shawl dark")
        # its ends lie over the arm and fall in front of it
        for s in (1, -1):
            path = [(.400, .120, 1.425), (.402, .098, 1.492), (.408, .030, 1.500), (.425, -.012, 1.440), (.490, -.020, 1.375), (.590, .000, 1.320), (.700, .010, 1.290)]

            def end(u, t):
                p, q = through(path, (max(t - .02, 0), min(t + .02, 1)))
                side = unit(np.cross(unit(q - p), unit(np.array((0, -.6, .3)) + np.array((0, 1.0, .8)) * (t < .25))))
                side = side if side[0] >= 0 else -side
                p = through(path, (t,))[0] + side * u * (.040 + .030 * smooth(.3, 1, t))
                return p * (s, 1, 1)
            j = "_l" if s > 0 else "_r"
            stripe = [("glow light", [(-.07, .325), (0, .325), (.07, .325), (.07, .350), (0, .350), (-.07, .350)])]
            self.sheet(end, .14, .38, 2, 9, "shawl", "shawl dark", {"upperarm" + j: .5, "lowerarm" + j: .5}, lambda p: p - (p[0], *ARM_AT(min(abs(p[0]), .74))), stripe, .008, rim="shawl dark")

    def legs(self):
        rows = ((.835, -.014), (.75, -.018), (.64, -.014), (.555, -.008), (.505, -.005), (.44, -.003), (.30, -.002))
        super().legs([(z, *(self.leg_size(z) + (0, 0, m, m))) for z, m in rows], "kimono")
        self.bare_shins(.33, "collar")
        self.sandals("collar", "knot", "wood", .030)


def character():
    body = Stroller(TRUNK, arm=ARM)

    def covered():
        under_hair(body.f, LINE)
    parts = (body.kimono, body.sleeves, body.skirt, body.obi, body.fan, body.shawl, body.legs, body.neck)
    return assemble(body, parts, Hair(body.f, Skull(), (52, 45)), put_up, knowing(EYE) + flat_eye({**EYE, "brow_z": .178, "brow_tilt": .22}, 1) + flat_eye(EYE, -1), (covered,), lips=mouth(.058, .004, .126, .004))


make("sayo", COLOURS, character)