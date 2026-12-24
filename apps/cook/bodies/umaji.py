"""Umaji, the horse head of the old road, a robber. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P umaji.py -- --skeleton UAL1_Standard.glb --glb umaji.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_parts import from_axis, hang
from figure import ARM_AT, FOOT, spine
from hair import Hair
from head import HELD, Skull, mouth, put
from kit import curve, fine, lock, smooth, stroke, through, tube, unit
from machine_parts import on_arm
from person import assemble, make
from road_parts import Mask, Robber, draped, teeth

COLOURS = {
    "skin": "E3C2AC+", "skin shade": "A87F86+", "skin line": "4A2432", "line": "120B14", "white": "FFF8E8+", "gold": "E0A93C", "ink": "33203F",
    "hair": "E9DDC4", "hair dark": "3A3036", "hair light": "FFF7E2", "mane dark": "BBA88E",
    "mask": "2D2A38", "mask light": "5C5870", "mask dark": "120E18", "tooth": "F4E8CC", "blaze": "F3ECDD", "eye": "E0262E*", "inner": "5A2440",
    "coat": "54294F", "coat light": "7C4672", "coat dark": "2C142C", "trousers": "2B2733", "boot": "231F2A", "boot light": "4A4356", "sole": "8A7762",
    "sash": "C81E2C", "sash dark": "7E0F20", "cord": "D21F35", "straw": "C6A052", "straw light": "E2C67C", "straw dark": "846231"}
TRUNK = [(.872, .148, .082, .098, .006), (.92, .149, .082, .099, .006), (.97, .138, .077, .091, .008), (1.02, .122, .072, .080, .010), (1.07, .110, .070, .072, .012),
         (1.12, .108, .072, .070, .014), (1.18, .118, .079, .074, .016), (1.25, .135, .089, .080, .018), (1.32, .152, .096, .086, .022), (1.372, .163, .095, .089, .027),
         (1.432, .161, .084, .086, .036), (1.461, .143, .070, .077, .038), (1.490, .106, .055, .064, .036), (1.512, .066, .046, .052, .028), (1.535, .042, .038, .042, .020)]
LEG = [(.12, .088, .036, .029, .034), (.20, .088, .033, .032, .037), (.30, .088, .028, .040, .048), (.40, .088, .018, .046, .054), (.47, .088, .006, .042, .047),
       (.53, .088, .000, .044, .047), (.59, .088, -.001, .049, .054), (.68, .088, .001, .058, .064), (.78, .087, .004, .067, .075), (.84, .086, .006, .075, .085)]
ARM = [(.165, .060, .064), (.21, .058, .062), (.26, .052, .056), (.32, .045, .049), (.40, .038, .040), (.466, .033, .034), (.52, .039, .039), (.58, .037, .035), (.66, .029, .026), (.715, .024, .019), (.745, .023, .017)]
LEAN = [(0, .004), (.006, .034), (.02, .066), (.05, .118), (.10, .184), (.16, .240), (.24, .286), (.32, .318), (.40, .340), (.48, .357), (.56, .372)]
HORSE = Mask([(0, -.06, 1.20, .10, 1.06, .23, 2.2), (.14, -.33, 1.11, .08, .95, .33, 2.3), (.32, -.475, .89, .05, .74, .388, 2.4), (.48, -.555, .70, .0, .55, .395, 2.4),
              (.64, -.660, .515, -.16, .41, .330, 2.5), (.79, -.765, .355, -.34, .285, .235, 2.8), (.90, -.832, .275, -.42, .215, .225, 3.1), (1, -.795, .172, -.42, .175, .205, 3.0)], .28, .44)


def hoof(a, x, turn=0, big=1.0):
    """The print of a hoof on the arm, in degrees and x."""
    line = []
    for q in np.linspace(-215, 35, 11):
        q = math.radians(q + turn)
        line.append((a + 33 * big * math.cos(q), x + .026 * big * math.sin(q)))
    scale = .045 * math.pi / 180
    return [(p / scale, y) for p, y in stroke([(p * scale, y) for p, y in line], lambda t: .0165 * big * (.75 + .45 * math.sin(math.pi * t)))]


class Horse(Robber):
    def trunk(self):
        f, b = self.on_front, self.on_back
        zs = (1.535, 1.49, 1.42, 1.34, 1.26, 1.18, 1.10, 1.03)
        wide = curve([(1.03, .020), (1.18, .040), (1.34, .052), (1.45, .050), (1.535, .030)])
        shapes = [("trousers", self.around(.872, .985))]
        shapes.append(("skin", [f(-wide(z), z) for z in zs] + [f(wide(z), z) for z in zs[::-1]]))
        shapes.append(("trousers", [f(-wide(z), z) for z in (1.225, 1.14, 1.03)] + [f(wide(z), z) for z in (1.03, 1.14, 1.225)] + [f(0, 1.200)]))
        for s in (1, -1):
            shapes.append(("coat light", stroke([f(s * (wide(z) + .006), z) for z in zs], lambda t: .013)))
            shapes.append(("skin shade", stroke([f(s * .006, 1.325), f(s * .030, 1.310), f(s * .046, 1.325)], lambda t: .007 * (1 - .6 * t))))
            shapes.append(("coat light", stroke([b(s * .060, 1.47), b(s * .092, 1.38), b(s * .080, 1.24), b(s * .060, 1.08)], lambda t: .009 * (1 - t) + .003)))
        self.skin(shapes, "coat", 120)

    def arms(self):
        self.sleeve(self.arm_rows((.178, .205)), ["skin", "skin"])
        flames = [(-90, .660)]
        for i, high in enumerate((.530, .565, .515, .555, .540)):
            a = -90 + 72 * i
            flames += [(a + 10, .628), (a + 6, .600), (a + 20, high), (a + 26, .600), (a + 42, .618), (a + 50, .596), (a + 58, .640)]
        ring = [270, 240, 210, 180, 150, 120, 90, 60, 30, 0, -30, -60, -90]
        flames += [(270, .660)] + [(a, .700) for a in ring]
        self.inked([("ink", flames), ("ink", hoof(150, .290, 10, 1.15)), ("ink", hoof(50, .340, -25, 1.1)), ("ink", hoof(165, .385, 30, 1.0))], .205, sides=(1,))
        spikes = []
        for i in range(6):
            spikes += [(-90 + 60 * i, .300), (-90 + 60 * i + 22, .352), (-90 + 60 * i + 30, .392), (-90 + 60 * i + 36, .345)]
        spikes += [(270, .300)] + [(a, .262) for a in ring]
        self.inked([("ink", spikes), ("ink", hoof(140, .560, 0, 1.1)), ("ink", hoof(60, .620, 20, .9))], .205, sides=(-1,))
        self.bare_hands(1.0, "skin", "skin", "ink")
        # red cloth around the right wrist
        self.cloth_band(.690, .735)
        # what is left of the sleeves
        rim = [(-135, .205), (-112, .250), (-90, .215), (-66, .275), (-44, .232), (-20, .262), (0, .238), (24, .292), (46, .240), (70, .268), (92, .226), (116, .252), (135, .205)]
        self.shell([("coat", fine([(-135, .150), (135, .150)] + rim[::-1], 30))], on_arm(lambda x: self.arm_size(x) + .010),
                   lambda p: {"clavicle_l": 1 - smooth(.15, .25, p[0]), "upperarm_l": smooth(.15, .25, p[0])}, .006, .008, "coat dark", scale=.001)

    def cloth_band(self, x0, x1, k=10):
        rows = []
        for x, m in ((x0, -.003), (x0 + .002, .007), ((x0 + x1) / 2, .010), (x1 - .002, .007), (x1, -.003)):
            d, t = self.arm_size(x) + m
            rows.append(((x, *ARM_AT(x)), (0, d, 0), (0, 0, t)))
        v, f = tube(rows, k, closed=True)
        self.both(v, f, "sash", {"lowerarm_l": 1}, sides=(-1,))
        for y, z in ((.10, -.12), (.15, -.07)):
            p = [(x0 + .02, .085, 1.435), (x0, .085 + y * .5, 1.425 + z * .4), (x0 - .03, .085 + y, 1.43 + z)]
            v, f = lock(p, .014, .006, lambda q: np.array((0, .4, 1.0)), (0, .4, .75, 1), peak=.4, root=.6, tip=.3)
            self.both(v, f, "sash", {"lowerarm_l": 1}, sides=(-1,))

    def tails(self):
        """The coat is torn to strips below: two broad ones at the sides, two long ones behind."""
        for side in (1, -1):
            for a0, a1, end, n in ((46, 112, .56, 6), (98, 172, .36, 6)):
                rag = (.0, .15, .03, .24, .06, .13, .0) if side > 0 else (.12, .0, .20, .05, .16, .0, .10)

                def place(s, t):
                    a = a0 + (a1 - a0) * (s + 1) / 2
                    low = end + np.interp((s + 1) / 2 * n, range(n + 1), rag) * (.8 if a1 < 150 else 1)
                    z = 1.015 + (low - 1.015) * t
                    p = self.on_trunk(a, max(z, .90))
                    far = 1.04 + .27 * smooth(.995, .90, z) + .55 * smooth(1.0, .25, z) + (.11 if a0 < 100 and a1 > 150 else 0)
                    fold = 1 + .035 * math.sin(math.radians(a * 7)) * smooth(.1, 1, t)
                    return np.array((side * p[0] * far * fold * (1 + .08 * t), p[1] * far * fold, z))
                self.sheet(place, .24, 1.015 - end, n, 7, "coat", "coat dark", hang(.12), from_axis, (), .014, rim="coat dark")

    def belt(self):
        self.ring(1.050, .050, .014, "sash")
        self.ring(1.012, .044, .018, "sash")
        self.ring(1.031, .010, .021, "sash dark")
        p = self.on_trunk(128, 1.03) + unit(from_axis(self.on_trunk(128, 1.03))) * .030
        self.knot(p, from_axis(p), {"pelvis": 1}, .078, drop=1.2)
        for dx, dy, end, w in ((.035, .13, .50, .085), (.095, .085, .66, .070)):
            self.ribbon([p, p + (dx * .5, dy * .75, -.10), p + (dx, dy * 1.0, -.28), p + (dx * 1.5, dy * 1.25, end - 1.03)], w, hang(0), "sash", "sash dark")

    def boots(self):
        self.legs()
        self.shaft([(.430, .004), (.425, .013), (.395, .014), (.392, .008), (.30, .007), (.20, .007), (.10, .010), (.075, .006)], ["boot light"] * 3 + ["boot"] * 4, (.030, .030, .026, .022))
        cut = [q for q in FOOT if q[0] > -.13]
        self.foot(lambda r, i: "sole" if i in (6, 7, 8) else "boot", cut)
        # the great toe stands apart
        for x, w, far in ((.0705, .0185, -.222), (.1125, .0225, -.206)):
            rows = [((x + (.089 + .01 - x) * .1, y, (lo + hi) / 2), (w * m, 0, 0), (0, 0, (hi - lo) / 2)) for y, m, lo, hi in ((-.095, .95, .003, .062), (-.150, 1.05, .0, .050), (far + .018, .92, .002, .042), (far, .45, .008, .030))]
            v, f = tube(rows, 8, 2.8, math.pi / 8, True)
            self.both(v, f, "boot", {"foot_l": .15, "ball_l": .85})
        # bells on a red cord
        x, y, w, d = self.leg_size(.145)
        v, f = tube([((x, y, .150 + h), (0, -(d + m), 0), (w + m, 0, 0)) for h, m in ((-.010, .006), (0, .017), (.010, .006))], 10, closed=True)
        self.both(v, f, "cord", {"calf_l": .7, "foot_l": .3})
        for a in (-45, 45, 135, 225):
            o = np.array((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0))
            at = np.array((x, y, .132)) + o * (w + .024, d + .024, 0)
            rows = [((*at[:2], at[2] + .0175 * h), (0, -.0175 * r, 0), (.0175 * r, 0, 0)) for h, r in ((1.0, .35), (.25, 1), (-.45, .9), (-1.0, .35))]
            v, f = tube(rows, 5, closed=True)
            self.both(v, f, ["gold"] * 15 + ["gold", "line"], {"calf_l": .7, "foot_l": .3})

    def cape(self):
        """No more than a collar of straw."""
        def at(a, t):
            r = math.radians(a)
            k, side = math.cos(r), math.sin(r)
            top = np.array((.074 * side, .026 - .066 * k, 1.520))
            over = np.array((.160 * side, .032 - (.108 if k > 0 else .112) * k, 1.462 + .045 * abs(side) ** 1.5))
            end = np.array((.255 * side, .034 - (.142 if k > 0 else .160) * k, 1.335 + .150 * abs(side) ** 2.2))
            return through((top, over, end), (t,))[0]
        self.sheet(lambda s, t: at(180 + 158 * s, t * .86), .9, .20, 20, 3, "straw dark", "coat dark", draped, from_axis, (), .008)
        self.straw(at, (22, 338), ((.42, 1.12, .020, 34), (.0, .62, .026, 28)), draped, 11, .036)
        self.cord([at(a, .0) + (0, 0, .006) for a in range(22, 340, 20)], .010, ("cord", "sash dark"), draped, 18, 5, turn=.5)
        self.knot(at(0, .10) + (0, -.012, -.01), (0, -1, .3), {"spine_03": 1}, .040)

    def mask(self):
        m = HORSE
        shapes = [("blaze", [m.xz(x, z) for x, z in ((0, 1.09), (.045, 1.02), (.085, .92), (.040, .80), (.038, .66), (.055, .52), (.060, .40), (.040, .330),
                                                    (-.040, .330), (-.060, .40), (-.055, .52), (-.038, .66), (-.040, .80), (-.085, .92), (-.045, 1.02))])]
        for s in (1, -1):
            x = lambda *q: [m.xz(s * a, b) for a, b in q]
            shapes.append(("mask light", x((.14, 1.00), (.215, .93), (.29, .82), (.30, .77), (.22, .84), (.15, .92))))
            shapes.append(("gold", x((.085, .600), (.16, .655), (.27, .735), (.375, .790), (.375, .69), (.335, .60), (.25, .545), (.15, .545))))
            shapes.append(("line", x((.112, .600), (.18, .642), (.27, .708), (.352, .750), (.350, .69), (.315, .615), (.24, .565), (.16, .565))))
            shapes.append(("eye", [m.xz(s * (.238 + .040 * math.cos(q)), .630 + .042 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 9)[:-1]]))
            shapes.append(("white", [m.xz(s * .238 + .012 + .012 * math.cos(q), .643 + .012 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 6)[:-1]]))
            shapes.append(("eye", x((.070, .335), (.105, .372), (.165, .375), (.195, .345), (.175, .312), (.120, .305))))
        shapes += teeth(m, lambda u: (u * .92, .930 - .215 * abs(u) ** 2.0), .070, 12, .6)
        self.wooden(m, "mask", shapes)
        for s in (1, -1):
            v, f = lock([put(q) for q in ((s * .17, -.09, 1.06), (s * .235, -.08, 1.25), (s * .215, -.10, 1.50))], .029, .020, lambda p: np.array((s * .35, -1.0, 0)), (0, .3, .62, 1), peak=.35, root=.6, tip=.75, dent=.6)
            self.f.add(v, f, "mask", HELD)
            v, f = lock([put(q) for q in ((s * .185, -.150, 1.12), (s * .238, -.150, 1.25), (s * .220, -.135, 1.42))], .015, .012, lambda p: np.array((s * .35, -1.0, 0)), (0, .4, 1), peak=.35, root=.6, tip=.8, dent=.6)
            self.f.add(v, f, "inner", HELD)

    def mane(self):
        """From between the ears over the head, and down the spine to the sash. Each tuft goes with the joint it grows from, so nothing is drawn out."""
        rng = np.random.default_rng(4)
        c = np.array((0, .06, .60))
        for i, a in enumerate(np.linspace(-14, 126, 10)):            # over the skull: 0 is straight up, 90 straight back
            q = math.radians(a)
            out = np.array((0, math.sin(q), math.cos(q)))
            root = c + out * (.36 + .05 * math.sin(q))
            go = unit(out + (0, .55, -.05 - .25 * smooth(40, 118, a)))
            long_ = (.44 + .10 * math.sin(math.pi * i / 9)) * (1.12 if i % 2 else .94)
            for x, w in ((0, .040), (.10, .032), (-.10, .032)):
                p = [root + (x * .5, 0, 0), root + (x, 0, 0) + unit(out + go) * long_ * .5, root + (x * 1.5, 0, 0) + unit(out + go) * long_ * .5 + go * long_ * (.52 - abs(x))]
                v, f = lock([put(q) for q in p], w, .024, lambda _, x=x: np.array((x * 6, .6, .4)), (0, .4, .72, 1), peak=.4, root=.8, tip=.8, dent=.9)
                self.f.add(v, f, "mane dark" if x and i % 3 == 0 else "hair", HELD)
        for i, z in enumerate(np.linspace(1.625, 1.120, 11)):
            y = max(self.on_trunk(180, min(z, 1.50))[1] + .010, .125 * smooth(1.30, 1.40, z)) * (1 - smooth(1.48, 1.62, z)) + .062 * smooth(1.48, 1.62, z)
            held = {"neck_01": .5, "Head": .5} if z > 1.57 else {"neck_01": .5, "spine_03": .5} if z > 1.52 else spine(z)
            long_ = .225 - .006 * i
            for x, w in ((0, .046), (.034, .034), (-.034, .034)):
                l = long_ * rng.uniform(.85, 1.12)
                p = [(x * .5, y - .02, z), (x, y + .048 - abs(x) * .5, z - l * .35), (x * 1.7, y + .046 - abs(x), z - l)]
                v, f = lock(p, w * (1 - .025 * i), .022, lambda _, x=x: np.array((x * 14, 1.0, .25)), (0, .45, 1), peak=.4, root=.7, tip=.7, dent=.7)
                self.f.add(v, f, "mane dark" if x and (i + (x > 0)) % 3 == 0 else "hair", held)


def shorn(h):
    """The sides of his head are shorn; the mane is made with the body."""
    first = len(h.figure.f)
    h.cap(curve([(0, 60), (50, 46), (70, 22), (80, 8), (92, 2), (108, -10), (130, -26), (180, -34)]), off=.012, crown=.03)
    h.figure.f[first:] = [(f, "hair dark") for f, _ in h.figure.f[first:]]


def grin():
    """What the wood leaves free: its shadow, and a thin smile with one tooth of gold."""
    line = lambda x: .100 + 1.9 * (x - .012) ** 2
    xs = np.linspace(-.135, .150, 13)
    shapes = [("skin shade", [(-.31, .34), (-.27, .23), (-.14, .200), (0, .190), (.14, .200), (.27, .23), (.31, .34)])]
    shapes.append(("line", stroke([(x, line(x)) for x in xs], lambda t: .034 * math.sin(math.pi * min(max(t, .03), .97)) ** .6)))
    shapes.append(("white", stroke([(x, line(x) + .001) for x in xs[1:-1]], lambda t: .021 * math.sin(math.pi * min(max(t, .04), .96)) ** .6)))
    shapes.append(("gold", [(x, line(x) + d) for x, d in ((.036, -.009), (.062, -.009), (.062, .011), (.036, .011))]))
    for s in (1, -1):
        shapes.append(("skin line", stroke([(s * .160 + .008, .185), (s * .176 + .008, .150), (s * .160 + .008, .118)], lambda t: .006 * math.sin(math.pi * min(t + .1, 1)) + .001)))
    return shapes


def character():
    body = Horse(TRUNK, LEG, ARM)
    parts = (body.trunk, body.arms, body.boots, body.tails, body.belt, body.cape, body.mask, body.mane, body.neck)
    return assemble(body, parts, Hair(body.f, Skull(LEAN), (50, 43)), shorn, grin(), lips=mouth(.030, .004, .066), thick=lambda s: .004)


make("umaji", COLOURS, character)
