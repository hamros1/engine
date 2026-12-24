"""Narai in its armour, the boss, first half of the fight. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P narai.py -- --skeleton UAL1_Standard.glb --glb narai.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from figure import ARM_AT, flat, leg_weights, spine
from kit import smooth, stroke, tube, unit
from narai_parts import Demon
from narai_tools import UP, from_axis, mirrored, open_eye, shut_eye
from person import make

COLOURS = {
    "plate": "30224C", "plate light": "4A3470", "under": "1B1129", "lace": "B01830", "bone": "F2E7CF*", "bone shade": "B79E92", "hollow": "7A3A4C", "tooth": "FFF8E6", "slit": "C4122C", "line": "0E0814",
    "flesh": "B3202F", "flesh dark": "64102A", "flesh light": "E8493F", "maw": "2A0716", "ember": "FF4A1C*", "burn": "FFD24A*", "hair": "EAE4F0", "hair dark": "9585B4", "hair light": "FFFFFF",
    "steel": "C3CAD8", "steel dark": "7F87A0", "brass": "C9963C", "cord": "8E1C30", "claw": "F2E7CF"}
TRUNK = [(.872, .185, .115, .130, .006), (.92, .188, .118, .130, .006), (.97, .180, .114, .122, .008), (1.02, .186, .122, .122, .010), (1.07, .190, .128, .120, .012), (1.12, .196, .132, .118, .014),
         (1.18, .206, .136, .120, .016), (1.25, .222, .146, .126, .018), (1.32, .232, .150, .138, .022), (1.372, .238, .150, .144, .027), (1.432, .232, .136, .148, .034), (1.461, .210, .118, .140, .036),
         (1.490, .166, .094, .122, .034), (1.512, .116, .074, .100, .026), (1.535, .080, .058, .076, .018)]
LEG = [(.12, .100, .034, .056, .058), (.20, .104, .032, .068, .072), (.30, .108, .030, .082, .090), (.40, .108, .020, .084, .092), (.47, .100, .008, .068, .074), (.53, .100, .002, .070, .074),
       (.59, .102, .000, .080, .084), (.68, .103, .002, .084, .088), (.78, .098, .004, .088, .094), (.84, .098, .006, .096, .104)]
ARM = [(.165, .086, .088), (.25, .084, .086), (.31, .080, .084), (.38, .068, .072), (.44, .060, .062), (.466, .058, .060), (.53, .066, .066), (.62, .056, .054), (.70, .040, .036), (.745, .030, .024)]
BACK = {"spine_03": .7, "spine_02": .3}
MIDDLE = np.array((0, .235, 1.215))          # of the shield
WIDE = .275


def shield_at(u, v):
    """A dome of bone that leans on the back."""
    r = math.hypot(u, v) / WIDE
    return MIDDLE + (u, .085 * (1 - r * r) - .10 * v, v)


class Narai(Demon):
    def body(self):
        """Red flesh: what shows between the plates."""
        shapes = []
        for z in (1.075, 1.125, 1.175):
            for s in (1, -1):
                shapes.append(("flesh dark", stroke(flat([(s * 5, z), (s * 25, z + .010), (s * 48, z + .040)]), lambda t: .016 * (1 - t) + .003)))
        for z in (1.36, 1.27, 1.18, 1.10):         # the back, which shows when it bends
            for s in (1, -1):
                shapes.append(("flesh dark", stroke(flat([(s * 170, z), (s * 140, z - .010), (s * 106, z - .055)]), lambda t: .026 * (1 - t) + .003)))
        shapes.append(("flesh dark", stroke(flat([(0, 1.19), (0, 1.12), (0, 1.05)]), lambda t: .010)))
        self.skin(shapes, "flesh")
        self.arm_skin(.262, .73, [("flesh dark", stroke([(.05 * a, x) for a, x in line], lambda t: .013 * (1 - t) + .003)) for line in
                                  (((2.6, .30), (2.9, .38), (2.7, .46)), ((3.6, .33), (3.7, .41), (3.4, .47)), ((.4, .31), (.2, .40), (.5, .47)))], "flesh", "flesh")
        self.legs(colour="flesh dark")
        self.neck(("flesh dark",) * 4, ((1.50, .075), (1.535, .066), (1.575, .060), (1.62, .058), (1.655, .056)))

    def breast(self):
        base = lambda u, z: self.on_trunk(math.degrees(u / .2), z, .026)
        line = mirrored([(0, 1.440), (.12, 1.478), (.25, 1.440), (.285, 1.330), (.23, 1.235), (.12, 1.205), (0, 1.135)])
        shapes = self.edged(line, .014) + open_eye(0, 1.325, .090, .040)
        for s in (1, -1):
            shapes += shut_eye(s * .155, 1.412, .045, s * .25) + shut_eye(s * .180, 1.300, .045, s * .25)
        self.slab(shapes, base, lambda p: spine(max(p[2], 1.25)), .022, None, from_axis, (.055, .05), (1,))
        # the belt, a thick cord
        for z, r, c in ((1.030, .024, "lace"), (.990, .020, "bone")):
            rows = []
            for i in range(25):
                p = self.on_trunk(15 * i, z)
                rows.append((p + unit(from_axis(p)) * .012, unit(from_axis(p)) * r, UP * r))
            v, f = tube(rows, 6)
            self.f.add(v, f, c, spine(z), lambda p: p - self.on_trunk(math.degrees(math.atan2(p[0], -(p[1] - .01))), z))

    def shoulders(self):
        eye = open_eye(.125, .250, .070, .033, .25)
        shut = shut_eye(.10, .375, .042, 0) + shut_eye(-.13, .375, .042, 0)
        self.lames([(.105, .350, .165, .275, 1.445, .12), (.255, .425, .165, .225, 1.430, .45), (.350, .500, .135, .180, 1.432, .85)], (1, -1), .016, (eye, shut), edges=("bone", "lace", "bone"))
        # spines of bone on the ridge
        held = {"clavicle_l": .85, "upperarm_l": .15}
        for x, y, z, tip, w, sides in ((.290, .058, 1.660, (.410, .070, 1.850), .032, (1,)), (.270, .190, 1.590, (.400, .290, 1.720), .028, (1, -1))):
            a, b = np.array((x, y, z)), np.array(tip)
            self.spike([a, (a + b) / 2 + (.02, 0, -.01), b], w, "bone", held, sides)

    def forearms(self):
        for x0, x1, r0, r1 in ((.500, .630, .074, .108), (.595, .745, .078, .124)):
            def base(u, x, x0=x0, x1=x1, r0=r0, r1=r1):
                a, (y, z) = u / .08, ARM_AT(x)
                r = r0 + (r1 - r0) * max((x - x0) / (x1 - x0), 0) ** 1.4
                return np.array((x, y - r * math.sin(a), z + r * .92 * math.cos(a)))
            w = .205
            line = [(-w, x0), (w, x0), (w, x1 - .03), (w * .5, x1 - .008), (0, x1 + .012), (-w * .5, x1 - .008), (-w, x1 - .03)]
            self.slab(self.edged(line, .010), base, {"lowerarm_l": 1}, .012, "under", lambda p: p - (p[0], *ARM_AT(p[0])), (.075, .06))
        for x, y, tip, w in ((.560, .140, (.400, .315, 1.480), .030), (.660, .155, (.530, .310, 1.460), .026)):
            self.spike([(x, y, 1.445), (x - .04, y + .06, 1.455), tip], w, "bone", {"lowerarm_l": 1}, (1, -1))
        self.claws("flesh dark", "plate light", "claw", 1.9, .105, "plate")

    def skirt(self):
        shut = shut_eye(0, .385, .040)
        self.panel(36, .074, 1.010, .42, 3, .120, (1,), marks=shut)
        self.panel(36, .074, 1.010, .42, 3, .120, (-1,), torn=.05)
        self.panel(85, .082, 1.010, .40, 3, .170, (1,), torn=.09)
        self.panel(85, .082, 1.010, .46, 3, .170, (-1,), torn=.03)
        self.panel(133, .076, 1.010, .56, 3, .150, torn=.05)
        self.panel(180, .062, 1.010, .62, 3, .140, (1,), torn=.08)
        self.cloth([(-.058, 0), (.058, 0), (.066, .60), (.040, .52), (.018, .68), (-.012, .56), (-.036, .66), (-.062, .50)], True)

    def shins(self):
        def base(more):
            def at(u, z):
                x, y, w, d = self.leg_size(z)
                a, m = u / .10, more + .018 * smooth(.30, .50, z)
                return np.array((x + (w + m) * math.sin(a), y - (d + m) * math.cos(a), z))
            return at
        out = lambda p: p - (*self.leg_size(p[2])[:2], p[2])
        line = mirrored([(0, .500), (.10, .450), (.19, .400), (.20, .200), (.16, .105), (0, .085)])
        self.slab(self.edged(line, .012) + shut_eye(0, .315, .050), base(.014), leg_weights, .014, None, out, (.065, .09))
        line = mirrored([(0, .640), (.09, .590), (.13, .530), (.08, .470), (0, .430)])
        self.slab(self.edged(line, .014, "lace"), base(.026), lambda p: {"thigh_l": .5, "calf_l": .5}, .022, None, out, (.065, .06))
        self.spike([(.100, -.090, .575), (.103, -.150, .610), (.110, -.165, .690)], .022, "bone", {"thigh_l": .5, "calf_l": .5}, (1, -1))
        self.spike([(.105, .095, .330), (.112, .165, .345), (.120, .205, .430)], .022, "bone", {"calf_l": 1}, (1, -1))
        self.feet("plate", "claw", 1.35, .080)

    def collar(self):
        """Plates around the neck, open in front."""
        for low, high, r0, r1 in ((1.500, 1.640, .125, .225), (1.470, 1.570, .160, .250)):
            def base(u, v, low=low, high=high, r0=r0, r1=r1):
                a, t = math.pi - u / .15, (v - low) / (high - low)
                r = r0 + (r1 - r0) * t
                return np.array((r * math.sin(a), .030 - r * .92 * math.cos(a), v + .02 * math.cos(u / .15)))
            w = .15 * 2.35
            line = [(-w, low), (w, low), (w * 1.02, high - .03), (w * .55, high), (-w * .55, high), (-w * 1.02, high - .03)]
            self.slab(self.edged(line, .012), base, {"spine_03": .8, "neck_01": .2}, .012, "lace", from_axis, (.06, .05), (1,))

    def shield(self):
        """A round bone with teeth at its edge, torn at the lower right."""
        gap = {22: .84, 23: .56, 24: .68, 25: .48, 26: .60, 27: .86}
        line = [(WIDE * gap.get(i, 1) * math.sin(-2 * math.pi * i / 36), WIDE * gap.get(i, 1) * math.cos(2 * math.pi * i / 36)) for i in range(36)]
        ring = [(math.sin(t) * .150, math.cos(t) * .150) for t in (2 * math.pi * i / 20 for i in range(20))]
        inner = [(x * .90, z * .90) for x, z in ring]
        shapes = [("bone", line), ("bone shade", ring), ("bone", inner), *shut_eye(0, .035, .105, 0, .13, 5)]
        for a in (90, 135, 180):
            s, k = math.sin(math.radians(a)), math.cos(math.radians(a))
            shapes += shut_eye(s * .205, k * .205, .040, 0, .16)
        shapes.append(("line", stroke([(.120, -.085), (.075, -.050), (.085, -.010), (.040, .010)], lambda t: .014 * (1 - t) + .002)))
        self.slab(shapes, shield_at, BACK, .026, "bone shade", lambda p: np.array((0, 1.0, 0)), (.08, .08), (1,))
        for i in range(18):
            if i in (12, 13):
                continue
            t = -2 * math.pi * i / 18
            way = np.array((math.sin(t), 0, math.cos(t)))
            a = shield_at(way[0] * WIDE * .93, way[2] * WIDE * .93) - (0, .012, 0)
            self.spike([a, a + way * .055 + (0, .010, 0), a + way * .098 + (0, .030, 0)], .026, "tooth", BACK, thick=.016, out=np.array((0, 1.0, 0)), steps=(0, .5, 1))

    def left_behind(self):
        """Weapons of those who fought it."""
        self.sword((-.115, .265, 1.330), (-.42, .50, .95), (.8, 0, .4), .30, .060, BACK)
        self.sword((.130, .265, 1.130), (.75, .60, -.30), (0, .2, 1), .26, .085, BACK, False)
        self.sword((-.12, .28, 1.09), (-.65, .70, -.30), (1, 0, .4), .20, .056, BACK)
        self.sword((-.270, .110, 1.600), (-.30, .28, .95), (.9, .3, 0), .20, .075, {"clavicle_r": .85, "upperarm_r": .15}, False)

    def mane(self):
        put = self.put
        # around the mask, away from it and up: the crown of a beast
        for u, z, end, w in ((28, .95, (.30, .55, 1.16), .045), (62, .90, (.62, .72, 1.02), .055), (84, .74, (.92, .80, .74), .060), (96, .55, (.98, .66, .34), .058), (102, .34, (.84, .56, -.04), .052)):
            for s, k in ((1, 1), (-1, .86)):
                a = math.radians(u)
                p, q = np.array((s * .36 * math.sin(a), .06 - .30 * math.cos(a), z)), np.array(end) * (s * k, 1, 1)
                self.strand([put(p), put(p * .62 + q * .38 + (s * .05, 0, .08)), put(p * .3 + q * .7 + (s * .02, 0, .05)), put(q)], w, steps=(0, .2, .45, .75, 1), root=.8, peak=.25)
        # over the crown, and down the back on both sides of the shield
        for x0, x1, x2, end, y, w, c in ((.015, .085, .165, 1.16, .340, .062, "hair"), (.045, .150, .235, .98, .335, .066, "hair light"), (.07, .200, .290, .86, .310, .066, "hair"), (.09, .235, .350, 1.05, .285, .058, "hair"),
                                         (.03, .110, .200, 1.05, .350, .058, "hair")):
            for s in (1, -1):
                low = end + (0 if s > 0 else .06)
                self.strand([(s * x0, -.05, 1.775), (s * (x0 + .03), .080, 1.762), (s * x1, y - .07, 1.60), (s * (x1 + x2) / 2, y + .015, 1.43), (s * x2, y, (1.43 + low) / 2), (s * (x2 + .045), y + .02, low)], w, colour=c)
        for x, tip in ((.0, (.015, .26, 1.90)), (.055, (.105, .27, 1.86)), (-.055, (-.09, .29, 1.87))):
            self.strand([(x, -.03, 1.765), (x * 1.3, .07, 1.815), (x * 1.5, .16, 1.83), tip], .040, steps=(0, .25, .5, .75, 1), root=.8, colour="hair light" if x == 0 else "hair")
        self.strand([(0, -.04, 1.782), (0, .09, 1.765), (.01, .25, 1.60), (-.01, .335, 1.43)], .070, steps=(0, .2, .45, .75, 1))


def character():
    b = Narai(TRUNK, LEG, ARM)
    for part in (b.body, b.breast, b.collar, b.shoulders, b.forearms, b.skirt, b.shins, b.skull, b.whole_mask, b.jaws, b.horns, b.mane, b.shield, b.left_behind):
        before = len(b.f.f)
        part()
        print("PART", part.__name__, sum(len(f) - 2 for f, _ in b.f.f[before:]))
    return b.f


make("narai", COLOURS, character)
