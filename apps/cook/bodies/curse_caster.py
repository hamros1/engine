"""The curse user (caster), whose words must be obeyed. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P curse_caster.py -- --skeleton UAL1_Standard.glb --glb curse_caster.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import flat_eye, frown, tied
from curse_parts import Order, from_axis, hang
from figure import spine
from hair import Hair
from head import Skull, eyes, put
from kit import smooth, stroke, through
from person import assemble, make

COLOURS = {
    "skin": "FBE4DA+", "skin shade": "CF9DB2+", "skin line": "7A3B4C", "line": "14081A", "white": "FFFFFF+", "white shade": "C3B2D8+", "brow": "3A0F28",
    "iris dark": "4B0C34", "iris": "C42A6E*", "iris light": "FF86A8*", "hair": "571A38", "hair dark": "2C0C20", "hair light": "B04468", "mark": "C1152B",
    "suit": "2B2734", "cape": "7C1D3F", "cape dark": "4E1029", "hakama": "343043", "boot": "262230", "sole": "6B5F63",
    "paper": "EFE4CC", "paper shade": "B59F8C", "seal": "C1152B", "cord": "D21F35", "thread": "F3E3D0"}
TRUNK = [(.872, .156, .084, .106, .006), (.92, .158, .084, .108, .006), (.97, .144, .078, .096, .008), (1.02, .122, .072, .080, .010), (1.07, .104, .066, .068, .012),
         (1.12, .098, .066, .064, .014), (1.18, .104, .074, .066, .016), (1.25, .118, .092, .072, .018), (1.32, .130, .100, .078, .022), (1.372, .138, .094, .082, .027),
         (1.432, .138, .078, .080, .036), (1.461, .128, .064, .072, .038), (1.490, .096, .052, .060, .036), (1.512, .060, .044, .050, .028), (1.535, .040, .036, .040, .020)]
ARM = [(.165, .050, .054), (.225, .045, .048), (.30, .037, .040), (.42, .030, .031), (.52, .031, .030), (.66, .025, .022), (.715, .021, .017), (.745, .021, .016)]
EYE = dict(x=.170, z=.424, half=.118, up=.066, down=.050, tilt=.034, iris=.059, tall=1.16, lash=.036, brow=.0125, brow_z=.128, brow_tilt=.10)


def draped(p):
    """The cape lies on the shoulders and goes with the arms where it covers them."""
    x, s = abs(p[0]), "_l" if p[0] >= 0 else "_r"
    arm, reach = smooth(.05, .19, x), smooth(.13, .27, x)
    w = {n: v * (1 - arm) for n, v in spine(max(p[2], 1.28)).items()}
    w["clavicle" + s] = arm * (1 - reach)
    w["upperarm" + s] = arm * reach
    return w


class Commander(Order):
    def suit(self):
        shapes = [("hakama", self.around(.872, 1.03))]
        shapes.append(("cape", stroke([self.on_front(*p) for p in ((0, 1.30), (0, 1.20), (0, 1.05))], lambda t: .010)))
        self.skin(shapes, "suit", 120)
        self.sleeve(self.arm_rows(), ["suit"] * 15)
        self.hands("skin")
        self.forearms(.655, .752, 3)

    def trousers(self):
        self.legs([
            (.835, .092, .004, .087, .098), (.78, .097, .002, .092, .100), (.70, .104, -.002, .100, .102), (.62, .110, -.004, .107, .104), (.555, .114, -.004, .112, .106), (.52, .115, -.002, .114, .108),
            (.47, .116, .003, .118, .114), (.42, .115, .008, .116, .114), (.385, .108, .014, .100, .100), (.355, .096, .020, .066, .072), (.335, .088, .024, .046, .054)], "hakama", .055)
        self.shins(.355, .095, 5)
        self.feet()
        for s in (1, -1):
            self.knot((s * .140, .012, .345), (s, -.25, 0), {"calf_l" if s > 0 else "calf_r": 1}, .034)

    def cape(self):
        def place(s, t):
            a = math.pi * s
            k, side, y = math.cos(a), math.sin(a), .026 + .03 * abs(math.sin(a))
            low = 1.205 if k > 0 else 1.17
            top = np.array((.078 * side, .024 - .064 * k, 1.500))
            over = np.array((.185 * side, y - (.122 if k > 0 else .118) * k, 1.418 + .095 * abs(side) ** 1.5))
            end = np.array((.350 * side, y - (.158 if k > 0 else .172) * k, low + (1.490 - low) * abs(side) ** 2.2 + .012 * math.sin(a * 8) * abs(k)))
            return through((top, over, end), (t,))[0]
        hem = lambda lo, hi: [(.9 * (i / 28 - .5), hi) for i in range(29)] + [(.9 * (.5 - i / 28), lo) for i in range(29)]
        shapes = [("paper", hem(.262, .300)), ("cape", hem(.276, .284))]
        self.sheet(place, .9, .30, 28, 5, "cape", "cape dark", draped, from_axis, shapes, .009, closed=True)
        self.knot((0, -.052, 1.488), (0, -1, .5), {"spine_03": 1}, .056)

    def collar(self):
        """Stands before the mouth. What is drawn on it is sewn shut."""
        def place(s, t):
            a = math.pi * s
            front = (1 + math.cos(a)) / 2
            low = np.array((.086 * math.sin(a), .022 - .068 * math.cos(a), 1.494))
            mid = np.array((.092 * math.sin(a), .006 - (.114 if front > .5 else .096) * math.cos(a), 1.552))
            high = np.array((.101 * math.sin(a), -.002 - (.128 if front > .5 else .105) * math.cos(a), 1.585 + .048 * smooth(.15, .9, front)))
            return through((low, mid, high), (t,))[0]
        wide, tall = .60, .14
        line = lambda x: .083 + .010 * math.cos(x / .105 * math.pi)
        shapes = [("thread", stroke([(x, line(x)) for x in np.linspace(-.105, .105, 11)], lambda t: .0055))]
        for i in range(-3, 4):
            x = i * .029
            lean = .006 * (-1) ** i
            shapes.append(("thread", stroke([(x - lean, line(x) - .021), (x + .001, line(x)), (x + lean, line(x) + .021)], lambda t: .0058)))
        rim = [(wide * (i / 20 - .5), .1284) for i in range(21)] + [(wide * (.5 - i / 20), .136) for i in range(21)]
        shapes.append(("cape dark", rim))
        self.sheet(place, wide, tall, 20, 5, "cape", "cape dark", lambda p: {"Head": smooth(1.49, 1.56, p[2]), "neck_01": .5 - .5 * smooth(1.49, 1.56, p[2]), "spine_03": .5 - .5 * smooth(1.49, 1.56, p[2])},
                   from_axis, shapes, .005, closed=True)

    def belt(self):
        """A skirt of talismans, no two of the same length."""
        self.ring(1.030, .050, .012, "cape")
        self.ring(1.030, .014, .018, "cord")
        long_ = (.46, .34, .42, .36, .49, .37, .53, .40, .50, .35, .44, .38)
        for i, l in enumerate(long_):
            a = math.radians(360 / len(long_) * i)
            away = np.array((math.sin(a), -math.cos(a), 0))
            p = []
            for t, far in ((0, .016), (.35, .052 + .008 * (i % 2)), (.7, .080 + .010 * (i % 2)), (1, .104 + .014 * (i % 3))):
                z = 1.012 - l * t
                p.append(self.on_trunk(math.degrees(a), max(z, .915)) * (1, 1, 0) + away * far + (0, 0, z))
            self.paper(p, .084, hang(.10), from_axis, 1.0, only=((0, 1, 2, 3, 4), (0, 4, 5, 6), (0, 3, 4))[i % 3 if i else 0], nv=4)
        self.knot(self.on_trunk(180, 1.03) + (0, .020, .004), (0, 1, 0), {"pelvis": 1}, .075, drop=3.2)

    def woven(self):
        """Paper in the tied hair: bands around it, and two long strips from the knot."""
        away = lambda p: np.array((0, 1.0, 0))
        held = tail_weights
        for s, end, x in ((1, -1.25, .24), (-1, -1.02, -.26)):
            p = [put(q) for q in ((s * .05, .66, .02), (x * .8, .80, -.25), (x, .93, -.70), (x * 1.08, .97, end))]
            self.paper(p, .046, held, away, 1.0, only=(0, 1, 2, 3, 4))
        self.knot(put((0, .66, .035)), (0, 1, .1), {"Head": 1}, .052, drop=1.6)


def tail_weights(p):
    low = smooth(1.545, 1.36, p[2]) * (p[1] > .09)
    w = {n: v * low for n, v in spine(p[2]).items()}
    w["Head"] = 1 - low
    return w


def marks(e):
    """Red at the outer corners of the eyes, one stroke up and one down, and one on the brow."""
    shapes = []
    X = lambda s, u: s * (e["x"] + e["half"] * u)
    for s in (1, -1):
        shapes.append(("mark", stroke([(X(s, .55), e["z"] - .052), (X(s, 1.0), e["z"] - .012), (X(s, 1.36), e["z"] + .066)], lambda t: .040 * math.sin(math.pi * min(t * .75 + .2, 1)) + .002)))
        shapes.append(("mark", stroke([(X(s, .72), e["z"] - .080), (X(s, .80), e["z"] - .118), (X(s, .72), e["z"] - .165)], lambda t: .022 * (1 - t) + .002)))
    shapes.append(("mark", stroke([(0, .640), (.004, .60), (0, .545)], lambda t: .024 * math.sin(math.pi * min(t + .1, 1)) + .002)))
    return shapes


def character():
    body = Commander(TRUNK, arm=ARM)
    parts = (body.suit, body.trousers, body.cape, body.collar, body.belt, body.neck, body.woven)
    return assemble(body, parts, Hair(body.f, Skull(), (48, 42), tail_weights), tied, marks(EYE) + eyes(EYE, flat_eye), ears=(), **frown())


make("curse_caster", COLOURS, character)
