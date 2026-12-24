"""Narai without its armour, the boss, second half of the fight. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P narai_bare.py -- --skeleton UAL1_Standard.glb --glb narai_bare.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from figure import arm_weights, flat, leg_weights, spine
from kit import smooth, stroke
from narai_parts import HEAD, UPPER, Demon, marks, mask_at
from narai_tools import crack, long_mane, open_eye
from person import make

COLOURS = {
    "skin": "E9DFF5*", "skin shade": "A98CC4+", "plate": "30224C", "plate light": "4A3470", "under": "1B1129", "lace": "B01830", "bone": "F2E7CF*", "bone shade": "B79E92", "hollow": "7A3A4C",
    "tooth": "FFF8E6", "slit": "C4122C", "line": "0E0814", "glow": "FF2A2A*", "white": "FFFFFF+",
    "flesh": "C01C30", "flesh dark": "64102A", "flesh light": "F05048", "maw": "2A0716", "ember": "FF4A1C*", "burn": "FFD24A*", "hair": "EAE4F0", "hair dark": "9585B4", "hair light": "FFFFFF",
    "claw": "C4122C", "lash": "F6EAF0"}
TRUNK = [(.872, .112, .066, .076, .006), (.92, .118, .066, .078, .006), (.97, .104, .058, .068, .008), (1.02, .080, .046, .056, .012), (1.07, .066, .038, .050, .016), (1.12, .066, .038, .050, .018),
         (1.18, .090, .062, .058, .018), (1.25, .124, .088, .074, .018), (1.32, .148, .098, .086, .022), (1.372, .160, .096, .092, .027), (1.432, .162, .080, .090, .036), (1.461, .150, .062, .080, .038),
         (1.490, .100, .046, .062, .036), (1.512, .052, .036, .046, .026), (1.535, .034, .032, .036, .018)]
LEG = [(.07, .088, .040, .024, .028), (.12, .088, .036, .024, .029), (.20, .088, .034, .027, .033), (.30, .088, .028, .034, .044), (.38, .088, .020, .038, .048), (.47, .088, .004, .036, .042),
       (.52, .088, -.002, .043, .047), (.58, .088, .000, .037, .043), (.68, .087, .002, .046, .054), (.78, .084, .004, .056, .068), (.84, .080, .006, .064, .078)]
ARM = [(.165, .052, .056), (.21, .044, .048), (.28, .034, .038), (.36, .030, .033), (.42, .026, .028), (.466, .033, .034), (.52, .031, .033), (.60, .026, .026), (.69, .020, .018), (.745, .022, .016)]


def split(p, s):
    """Each half of the mask is torn outwards, most at the crown."""
    hinge = np.array((s * .30, .06, 0))
    x, y, z = p - hinge
    t = s * math.radians(30)
    return hinge + (x * math.cos(t) - y * math.sin(t) + s * (.02 + .10 * smooth(.1, 1, z)), x * math.sin(t) + y * math.cos(t), z - .04 * smooth(.3, 1, z))


class Bare(Demon):
    size, at = .290, (0, -.070, 1.575)

    def body(self):
        shapes = []
        for s in (1, -1):
            shapes.append(("skin shade", flat([(s * a, z) for a, z in ((3, 1.165), (24, 1.185), (48, 1.180), (70, 1.10), (52, 1.05), (20, 1.045), (4, 1.09))])))     # the hollow under the ribs
            for z, a, b in ((1.395, 12, 58), (1.345, 10, 74), (1.295, 10, 84), (1.245, 12, 84), (1.200, 18, 74)):
                shapes.append(("skin shade", stroke(flat([(s * a, z), (s * (a + b) * .4, z + .010), (s * b, z - .028)]), lambda t: .019 * math.sin(math.pi * min(t + .12, 1)) + .002)))
            for z in (1.36, 1.29, 1.22):
                shapes.append(("skin shade", stroke(flat([(s * 162, z), (s * 135, z - .004), (s * 104, z - .035)]), lambda t: .018 * (1 - t) + .002)))
        shapes += crack(flat([(2, 1.43), (-5, 1.36), (6, 1.30), (-4, 1.23), (3, 1.17), (-8, 1.10), (2, 1.04)]), .026)
        shapes += crack(flat([(6, 1.300), (22, 1.345), (34, 1.350), (52, 1.415)]), .020)
        shapes += crack(flat([(-4, 1.235), (-24, 1.215), (-38, 1.165), (-66, 1.150)]), .020)
        shapes += crack(flat([(178, 1.44), (172, 1.36), (-176, 1.28), (174, 1.20), (-178, 1.10), (178, 1.00)]), .030)
        self.skin(shapes, "skin")
        self.limbs()
        self.neck(("skin", "skin", "skin shade", "flesh dark"), ((1.50, .046), (1.545, .034), (1.59, .029), (1.64, .031), (1.68, .034)))

    def limbs(self):
        eye = lambda angle, x, a: open_eye(.05 * angle, x, a, a * .62, math.pi / 2)
        round_ = lambda rows: [(.05 * a, x) for a, x in rows]
        shapes = crack(round_([(1.0, .235), (1.5, .30), (1.0, .36), (1.4, .43), (1.0, .50), (1.5, .58), (1.1, .69)]), .022)
        shapes += crack(round_([(3.9, .25), (3.7, .33), (4.1, .40), (3.8, .47)]), .018) + crack(round_([(3.9, .52), (3.7, .59), (4.0, .68)]), .016)
        for a, x, size in ((2.6, .285, .036), (2.6, .400, .032), (2.6, .545, .034), (2.6, .645, .028), (.05, .340, .034), (.05, .455, .028), (.05, .590, .030)):
            shapes += eye(a, x, size)
        self.arm_skin(.205, .735, shapes, "skin", "skin")
        leg = lambda rows: [(a * .001, z) for a, z in rows]
        shapes = [("skin shade", stroke(leg(line), lambda t: .024 * math.sin(math.pi * min(t + .1, 1)) + .002)) for line in
                  (((62, .80), (72, .70), (50, .60)), ((-40, .78), (-30, .68), (-22, .59)), ((130, .43), (120, .34), (140, .24)), ((215, .43), (225, .34), (210, .24)))]
        shapes += crack(leg([(8, .81), (42, .73), (5, .66), (38, .575), (-5, .48), (36, .38), (0, .28), (28, .17)]), .032)
        shapes += crack(leg([(165, .81), (200, .71), (160, .61), (196, .50), (160, .39), (198, .28), (172, .16)]), .032) + crack(leg([(38, .575), (75, .545), (100, .575)]), .018)
        self.leg_skin(.075, shapes, "skin", leg_weights)
        self.claws("skin", "flesh dark", "claw", 1.12, .075)
        self.feet("skin", "claw", .92, .085)
        # spurs where the bones are too long for the skin
        self.spike([(.470, .085, 1.4408), (.455, .135, 1.447), (.415, .205, 1.462)], .016, "bone", arm_weights, (1, -1))
        self.spike([(.088, .035, .400), (.090, .110, .415), (.094, .150, .490)], .017, "bone", {"calf_l": 1}, (1, -1))
        self.spike([(.088, -.035, .530), (.088, -.075, .560), (.092, -.090, .620)], .017, "bone", {"thigh_l": .5, "calf_l": .5}, (1, -1))

    def lashes(self):
        """What it fights with: bundles of long whips that begin at the elbow, stiff beside the hand."""
        out = lambda p: p - (p[0], .066, 1.4408) + (0, .001, 0)
        for i, (a, far, end, wave, w) in enumerate(((20, .075, 1.14, .05, .020), (62, .095, 1.02, -.04, .017), (100, .085, 1.17, .06, .021), (140, .080, .98, -.05, .016), (212, .090, 1.08, .05, .019),
                                                    (255, .110, 1.12, -.06, .020), (300, .095, .96, .05, .016), (338, .100, 1.09, -.05, .019))):
            a = math.radians(a)
            way, turn = np.array((0, math.cos(a), math.sin(a))), np.array((0, -math.sin(a), math.cos(a)))
            at = lambda x, r, t: np.array((x, .068, 1.4408)) + way * r + turn * t
            p = [at(.465 + .012 * (i % 3), .018, 0), at(.560, .050, .01), at(.700, far, wave * .3), (at((.700 + end) / 2, far, -wave * .4)), at(end, far * .85, wave)]
            colour = "flesh" if i % 3 == 1 else "lash"
            self.strand(p, w, {"lowerarm_l": 1}, w, colour, (0, .15, .32, .5, .68, .85, 1), (1, -1), out, peak=.3, root=.7, flat=0, dent=.9, under="flesh dark" if colour == "flesh" else "flesh")

    def face(self):
        """The mask is torn open, and what was behind it looks out: one eye from the forehead to the chin."""
        def wet(u, z):
            p = mask_at(u, z) * (.90, .84, 1)
            return self.put(p - (0, .10 * math.exp(-(u / .13) ** 2 - ((z - .50) / .30) ** 2), 0))
        line = [(0, .93), (.20, .90), (.34, .74), (.36, .50), (.28, .22), (.14, .02), (0, -.05), (-.14, .02), (-.28, .22), (-.36, .50), (-.34, .74), (-.20, .90)]
        shapes = [("flesh", line)]
        for s in (1, -1):
            for x, z, y, to in ((.17, .72, .30, .80), (.20, .55, .33, .60), (.20, .42, .30, .36), (.14, .27, .23, .17)):
                shapes.append(("flesh dark", stroke([(s * x, z), (s * (x + y) / 2, (z + to) / 2 + .02), (s * y, to)], lambda t: .028 * (1 - t) + .004)))
        shapes += open_eye(0, .50, .285, .118, math.pi / 2)
        shapes[-1] = ("line", [(.026 * math.sin(t), .50 + .100 * math.cos(t)) for t in (math.pi * i / 4 for i in range(8))])      # its slit stands upright
        shapes.append(("white", [(x, z) for x, z in ((-.062, .575), (-.034, .595), (-.030, .560), (-.056, .545))]))
        self.slab(shapes, wet, HEAD, .03, None, lambda p: p - self.put((0, .04, .45)), (.10, .10), (1,), .02, egg=.85)
        torn = [(.030, .955), (.085, .84), (.030, .72), (.090, .60), (.040, .47), (.095, .36), (.045, .235)]
        for s in (1, -1):
            edge = [(s * x, z) for x, z in torn[::-1] + UPPER[1:9]]
            self.slab([("bone", edge), *marks(s, .055)], lambda u, z, s=s: self.put(split(mask_at(u, z), s)), HEAD, .018, "flesh dark", lambda p: p - self.put((0, .10, .45)), (.12, .10), (1,), .025)
            for i, z in enumerate((.86, .73, .61, .49, .37)):
                a = split(mask_at(s * .06, z), s)
                self.spike([self.put(q) for q in (a + (s * .03, .02, 0), a + (-s * .05, -.01, -.01), a + (-s * (.105, .12, .10, .12, .09)[i], .01, -.035))], .0105, "tooth", HEAD, out=np.array((0, -1.0, 0)), steps=(0, .5, 1))
        self.jaws(split, False)

    def torn_horns(self):
        self.horns(.86, split)

    def remains(self):
        """What is left of the armour: one shoulder, some plates at the hips, a rag."""
        eye = open_eye(.095, .235, .050, .024, .2)
        self.lames([(.110, .300, .092, .150, 1.440, .25), (.225, .370, .088, .120, 1.436, .7)], (1,), .011, (eye,), .22, 1.7, ("bone", "lace"))
        self.spike([(.215, .060, 1.555), (.265, .070, 1.620), (.330, .085, 1.720)], .022, "bone", {"clavicle_l": .8, "upperarm_l": .2})
        self.panel(82, .058, .985, .34, 2, .130, (1,), torn=.09, lift=.020)
        self.panel(68, .055, .985, .20, 1, .070, (-1,), torn=.08, lift=.020)
        self.panel(142, .052, .985, .28, 2, .110, (-1,), torn=.10, lift=.020)
        belt = lambda u, z: self.on_trunk(math.degrees(u / .13), z, .014)
        for start in (-180, -60, 60):
            line = [((start + a) * math.pi / 180 * .13, z) for a, z in ((0, .965), (120, .965), (120, 1.000), (0, 1.000))]
            self.slab([("lace", line)], belt, lambda p: spine(p[2]), .016, None, lambda p: p - (0, .006, p[2]), (.035, .06), (1,))
        self.cloth([(-.050, .01), (.050, .01), (.056, .42), (.030, .32), (.010, .52), (-.022, .36), (-.040, .47), (-.054, .30)], True, .010)
        self.cloth([(-.055, .01), (.055, .01), (.060, .36), (.024, .50), (.004, .34), (-.030, .56), (-.058, .32)], False, .010)

    def mane(self):
        put = self.put
        for u, z, end, w in ((34, .93, (.42, .62, 1.26), .042), (66, .86, (.86, .86, 1.10), .048), (88, .70, (1.16, .90, .76), .052), (100, .48, (1.16, .74, .30), .050), (106, .26, (.86, .60, -.22), .044)):
            for s, k in ((1, .86), (-1, 1)):
                a = math.radians(u)
                p, q = np.array((s * .34 * math.sin(a), .10 - .26 * math.cos(a), z)), np.array(end) * (s * k, 1, 1)
                self.strand([put(p), put(p * .62 + q * .38 + (s * .04, 0, .10)), put(p * .3 + q * .7 + (0, 0, -.03)), put(q)], w, steps=(0, .2, .45, .75, 1), root=.8, peak=.25, tip=1)
        # loose, long, every lock its own way
        for x, y, low, w, c, wave in ((.05, .20, .70, .052, "hair", .06), (.13, .23, .52, .056, "hair light", -.05), (.23, .26, .62, .052, "hair", .07), (.33, .24, .80, .046, "hair", -.06), (.42, .20, 1.02, .040, "hair light", .06),
                                      (-.02, .24, .56, .050, "hair light", .05), (-.10, .21, .46, .054, "hair", -.06), (-.20, .25, .66, .054, "hair", .05), (-.30, .27, .50, .048, "hair light", -.07), (-.40, .22, .86, .044, "hair", .07)):
            top = np.sign(x) * .025 + x * .25
            p = [(top, -.02, 1.845), (top * 1.3, .10, 1.825), (x * .45, .185, 1.62), (x * .62 + wave * .5, y - .01, 1.34), (x * .85 - wave, y + .03, (1.34 + low) / 2), (x + wave, y + .06, low)]
            self.strand(p, w, long_mane, colour=c, steps=(0, .13, .28, .45, .62, .78, .9, 1), tip=1.0)
        for x, tip in ((.01, (.03, .30, 1.965)), (.06, (.15, .31, 1.93)), (-.05, (-.12, .33, 1.945))):
            self.strand([(x, -.01, 1.825), (x * 1.3, .10, 1.875), (x * 1.6, .20, 1.885), tip], .042, steps=(0, .25, .5, .75, 1), root=.8, tip=1.0, colour="hair light" if x < 0 else "hair")
        # one falls in front of the shoulder
        self.strand([(-.085, -.05, 1.73), (-.125, -.10, 1.58), (-.115, -.120, 1.40), (-.140, -.115, 1.18)], .030, steps=(0, .2, .45, .75, 1))


def character():
    b = Bare(TRUNK, LEG, ARM)
    b.skull_red = lambda: b.skull("flesh dark", .80)
    b.skull_red.__name__ = "skull"
    for part in (b.body, b.lashes, b.skull_red, b.face, b.torn_horns, b.remains, b.mane):
        before = len(b.f.f)
        part()
        print("PART", part.__name__, sum(len(f) - 2 for f, _ in b.f.f[before:]))
    return b.f


make("narai_bare", COLOURS, character)
