"""Genta of Tomoshibi, the old man at the shrine, who has hunted what is written in the black book. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P genta.py -- --skeleton UAL1_Standard.glb --glb genta.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from head import Skull
from kit import bands, stroke, tube, unit
from person import assemble, make
from village_heads import beard, Hair, HIGH, OLD, old_face, swept_back, under_hair
from village_parts import VILLAGE, Villager, from_axis, hang, hem, on_back, robe, spine, trunk_weights

COLOURS = {**VILLAGE,
    "skin": "E9BE9C+", "skin shade": "B5806F+", "skin line": "6A372E", "brow": "D9DDE8", "scar": "9C4040",
    "iris dark": "3A2A16", "iris": "A8762A", "iris light": "F0C860*", "hair": "E6E8F0", "hair dark": "A9AEC4", "hair light": "FFFFFF", "hair shade": "C3C8DA",
    "haori": "26306E", "haori dark": "161C46", "wave": "C9D6F2", "robe": "8B8C9C", "robe dark": "55566A", "under": "E4DCCB",
    "straw": "D8AE62", "straw light": "EBC97F", "straw dark": "94692F", "book": "17131D", "cord": "D2402A"}
TRUNK = [(.872, .178, .122, .116, .002), (.92, .182, .132, .118, .002), (.97, .182, .140, .116, .003), (1.02, .180, .143, .112, .005), (1.07, .178, .142, .108, .008),
         (1.12, .178, .138, .106, .012), (1.18, .180, .132, .106, .016), (1.25, .184, .126, .108, .020), (1.32, .188, .120, .110, .025), (1.372, .190, .112, .110, .029),
         (1.432, .182, .096, .102, .036), (1.461, .162, .080, .090, .038), (1.490, .122, .064, .074, .036), (1.512, .080, .052, .060, .028), (1.535, .054, .042, .048, .020)]
ARM = [(.165, .068, .072), (.225, .066, .070), (.30, .060, .063), (.40, .052, .054), (.47, .046, .046), (.52, .042, .040), (.58, .039, .038), (.66, .032, .030), (.715, .026, .022), (.745, .025, .019)]
LEG = [(.12, .088, .036, .034, .040), (.20, .088, .033, .039, .044), (.30, .088, .028, .046, .051), (.40, .088, .018, .052, .058), (.53, .088, .000, .052, .054), (.68, .088, .001, .068, .072), (.84, .086, .006, .084, .092)]
EYE = dict(x=.162, z=.420, half=.098, up=.040, down=.036, tilt=-.012, iris=.046, tall=1.08, lash=.024, brow=.001, brow_z=.14, brow_tilt=0)


def beard_weights(p):
    """The end of the beard rests on the breast."""
    low = min(max((1.52 - p[2]) / .22, 0), 1) * .55
    return {"Head": 1 - low, "spine_03": low}


class Elder(Villager):
    def robes(self):
        f = self.on_front
        line = [(.052, 1.515), (.074, 1.46), (.086, 1.36), (.082, 1.24), (.076, 1.12), (.074, 1.03)]
        shapes = [("haori", self.around(.872, .96)), ("robe", [f(x, z) for x, z in line] + [f(-x, z) for x, z in line[::-1]])]
        shapes.append(("under", stroke([f(-.040, 1.515), f(-.020, 1.45), f(.016, 1.36), f(.030, 1.31)], lambda t: .020 * (1 - .6 * t))))
        shapes.append(("robe dark", stroke([f(.044, 1.515), f(.020, 1.45), f(-.020, 1.35), f(-.060, 1.22), f(-.072, 1.12)], lambda t: .020)))
        shapes += self.collar_bands(line, .040, "haori dark", "wave", .007)
        self.skin(shapes, "haori", 120)
        self.sleeve(self.arm_rows((.168, .195, .23, .30, .415, .444, .47, .51, .60, .74)), ["haori"] * 6 + ["robe"] * 3 + ["skin"])
        self.hands("skin")

    @staticmethod
    def waves(wide, long_, n=9, tall=.16):
        """Pale water along the hem, each wave with a curl."""
        shapes, step, z = [], wide / n, long_ - tall
        crest = lambda x: tall * (.40 * math.sin(math.pi * ((x / step) % 1)) ** .7)
        xs = [wide * (i / (n * 4) - .5) for i in range(n * 4 + 1)]
        shapes.append(("wave", [(x, long_ - .010) for x in xs] + [(x, z + .062 - crest(x + wide / 2)) for x in xs[::-1]]))
        for i in range(n):
            x = wide * ((i + .5) / n - .5)
            for r, w in ((.30, .013),):
                arc = [(x + step * r * math.cos(t), z + .080 - step * r * .95 * math.sin(t)) for t in np.linspace(-.25, math.pi + .1, 6)]
                shapes.append(("haori", stroke(arc, lambda t, w=w: w)))
        return shapes

    def skirts(self):
        fold = lambda wide, long_: [("robe dark", hem(wide, long_ - .035, long_))]
        held = robe(.08)
        self.hanging(0, 82, 1.03, .23, .30, "robe", "robe", held, fold, .0, 10, 6, "robe dark", narrow=.10, thick=.020)
        self.hanging(180, 82, 1.03, .20, .30, "robe", "robe", held, fold, .0, 10, 6, "robe dark", narrow=.10, thick=.020)
        # the haori is open in front and reaches to the knee
        self.hanging(180, 146, 1.045, lambda s: .50 + .03 * s * s, .40, "haori", "haori dark", held, self.waves, .030, 18, 5, wave=.02, thick=.020)
        self.wide_sleeve("haori", "haori dark", start=.34, long_=.27, drop=.24, open_=.022, shapes=self.sleeve_hem())

    @staticmethod
    def sleeve_hem():
        line = [i / 12 - .5 for i in range(13)]
        return [("wave", [(.5 * x, .298) for x in line] + [(.5 * x, .262 + .012 * math.cos(x * 6 * math.pi)) for x in line[::-1]])]

    def rope(self):
        """The rope of a shrine: two strands wound around each other, and strips of folded paper."""
        n, k = 36, 4
        for turn in (0, math.pi):
            rows = []
            for i in range(n):
                a = 360 * i / n
                p = self.on_trunk(a, 1.045)
                out = unit(from_axis(p))
                t = 2 * math.pi * 9 * i / n + turn
                c = p + out * (.046 + .016 * math.cos(t)) + (0, 0, .017 * math.sin(t))
                rows.append((c, out * .021, np.array((0, 0, .021))))
            v, f = tube(rows, k)
            f += [((n - 1) * k + j, (n - 1) * k + (j + 1) % k, (j + 1) % k, j) for j in range(k)]
            self.f.add(v, f, "straw light" if turn else "straw", lambda p: spine(p[2]))
        for a in (12, -30, 74, 145, 180, 215):
            self.zigzag(a)

    def zigzag(self, a):
        p = self.on_trunk(a, 1.03)
        out = unit(from_axis(p))
        side = np.array((-out[1], out[0], 0))
        p = p + out * .074
        w = hang(.02)
        held = w((p[0], p[1], .92))
        for i in range(4):
            c = p + side * (.017 * (-1) ** i) + out * (.004 * i + .004 * (i % 2)) - (0, 0, .040 + .048 * i)
            self.box(c, side * .027, out * .003, np.array((0, 0, .027)) + side * .007 * (-1) ** i, "white" if i % 2 == 0 else "paper", held)

    def hat(self):
        """Wide, of straw, on his back by its cord."""
        up = unit((0, 1, .10))
        o, a = np.array((-.02, .175, 1.325)), np.array((1.0, 0, 0))
        b = np.cross(up, a)
        k, rows = 18, []
        for r, h in ((.0, .055), (.262, -.012), (.272, -.004), (.200, .044), (.176, .058), (.040, .140), (.006, .150)):
            r = max(r, .004)
            rows.append((o + up * h, a * r, b * r))
        v, f = tube(rows, k, closed=True)
        self.f.add(v, f, bands(["straw dark", "straw dark", "straw", "straw dark", "straw light", "straw dark"], k) + ["straw dark"] * 2, on_back)
        # its cord goes round the neck
        for s in (1, -1):
            self.cord([(s * .10, .165, 1.43), (s * .118, .100, 1.490), (s * .108, .020, 1.524), (s * .080, -.045, 1.492), (s * .046, -.088, 1.430), (0, -.108, 1.375)], .0085, "cord", trunk_weights, 10, 5)

    def things(self):
        """The black book at the right hip, and a small light at the left."""
        w = hang(0)
        out = unit((-1, -.10, .0))
        side = np.array((-out[1], out[0], 0))
        o = np.array((-.268, -.005, .905))
        held = w((-.1, 0, .90))
        up = unit((0, .10, 1))
        self.box(o, side * .078, out * .030, up * .105, "book", held)
        self.box(o + side * .004 - up * .001, side * .079, out * .022, up * .100, "paper", held)
        self.box(o, side * .083, out * .035, up * .009, "cord", held)
        self.box(o - side * .020, side * .009, out * .036, up * .110, "cord", held)
        p = self.on_trunk(-88, 1.045)
        self.cord([p + out * .05, o + up * .11], .010, "cord", held, 2, 5)
        self.knot(o + out * .036 - side * .020, out, held, .036, 1.7)
        held = w((.1, 0, .90))
        q = self.on_trunk(48, 1.03) + (.050, -.050, 0)
        self.cord([q, q - (0, 0, .055)], .006, "cord", held, 2, 4)
        self.lantern(q - (0, 0, .100), .050, held, k=10)
        self.cord([q - (0, 0, .148), q - (0, 0, .20)], .009, "cord", held, 2, 5)

    def legs(self):
        rows = ((.835, -.012), (.75, -.018), (.64, -.014), (.555, -.008), (.505, -.004), (.44, .002), (.37, .001))
        super().legs([(z, *(self.leg_size(z) + (0, 0, m, m))) for z, m in rows], "robe")
        self.shins(.39, .10, 4)
        self.sandals("paper", "haori dark")


def character():
    body, skull = Elder(TRUNK, LEG, ARM), Skull(OLD)

    def beards():
        beard(Hair(body.f, skull, (50, 43), beard_weights))

    def covered():
        under_hair(body.f, HIGH)
    parts = (body.robes, body.skirts, body.rope, body.hat, body.things, body.legs, body.neck)
    return assemble(body, parts, Hair(body.f, skull, (56, 47)), swept_back, old_face(EYE), (covered, beards), nose=((.002, .200), (.034, .212), (.008, .262)))


make("genta", COLOURS, character)