"""The curse user (melee), an executioner. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P curse_melee.py -- --skeleton UAL1_Standard.glb --glb curse_melee.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import MAN, curtain, flat_eye, frown
from curse_parts import FIVE, SHORT, Order, from_axis, hang, seal
from figure import ARM_AT, ROUND, arm_weights, trunk_weights
from hair import Hair
from head import Skull, eyes
from kit import curve, lock, smooth, stroke, tube, unit
from person import assemble, make

COLOURS = {
    "skin": "F3DCD2+", "skin shade": "B98FA6+", "skin line": "6E3448", "line": "0E0A14", "white": "FFFFFF+", "white shade": "B9AECB+", "brow": "17131F",
    "iris dark": "C1152B", "iris": "D3C48C", "iris light": "F1E8C2*", "hair": "2B2838", "hair dark": "14121C", "hair light": "6B6A8C", "hair bone": "EDE6D6", "scar": "8E2F45",
    "coat": "2C2936", "coat light": "4A4559", "lining": "B3122A", "trousers": "3E3A4C", "boot": "211E29", "sole": "6B5F63",
    "paper": "EFE4CC", "paper shade": "B59F8C", "seal": "C1152B", "cord": "D21F35", "iron": "8D93A6", "straw": "D9B266", "straw dark": "9C7437"}
TRUNK = [(.872, .152, .086, .104, .006), (.92, .154, .086, .106, .006), (.97, .146, .082, .096, .008), (1.02, .132, .078, .084, .010), (1.07, .122, .076, .078, .012),
         (1.12, .120, .077, .076, .014), (1.18, .127, .082, .078, .016), (1.25, .141, .091, .083, .018), (1.32, .154, .098, .089, .022), (1.372, .164, .097, .092, .027),
         (1.432, .163, .086, .088, .036), (1.461, .144, .072, .078, .038), (1.490, .108, .057, .066, .036), (1.512, .068, .048, .054, .028), (1.535, .044, .038, .042, .020)]
ARM = [(.165, .061, .066), (.225, .057, .060), (.30, .048, .051), (.42, .044, .046), (.50, .045, .046), (.58, .036, .034), (.66, .030, .027), (.715, .025, .021), (.745, .024, .018)]
EYE = dict(x=.166, z=.420, half=.112, up=.062, down=.050, tilt=.022, iris=.056, tall=1.16, lash=.032, brow=.020, brow_z=.104, brow_tilt=.20)


class Executioner(Order):
    def coat(self):
        f = self.on_front
        shapes = [("trousers", self.around(.872, .955))]
        # it closes over to the left, with a red edge and three knots of cord
        edge = [(-.030, 1.500), (.030, 1.42), (.062, 1.32), (.066, 1.20), (.060, 1.10), (.052, 1.035)]
        shapes.append(("lining", stroke([f(*p) for p in edge], lambda t: .013)))
        for x, z in ((.044, 1.37), (.066, 1.265), (.064, 1.16)):
            shapes.append(("paper", stroke([f(x - .040, z + .004), f(x, z), f(x + .036, z + .006)], lambda t: .013)))
        # seams of the shoulders
        for s in (1, -1):
            shapes.append(("coat light", stroke([f(s * .070, 1.475), f(s * .098, 1.41), f(s * .108, 1.35)], lambda t: .008 * (1 - t) + .002)))
        self.skin(shapes, "coat", 120)
        self.sleeve(self.arm_rows((.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .53, .56, .60)), ["coat"] * 11 + ["paper"] * 2)
        # the turned cuff, open enough to show its lining
        rows = []
        for x, more in ((.500, .000), (.462, .004), (.458, .009), (.552, .030), (.556, .022), (.520, .004)):
            deep, tall = self.arm_size(x)
            y, z = ARM_AT(x)
            rows.append(((x, y + more * .3, z), (0, -(deep + more), 0), (0, 0, tall + more)))
        v, g = tube(rows, 12)
        g += [(5 * 12 + i, 5 * 12 + (i + 1) % 12, (i + 1) % 12, i) for i in range(12)]
        self.both(v, g, ["lining"] * 72, arm_weights)

    def collar(self):
        """Up to the ears, open in front, wide behind."""
        def place(s, t):
            a = math.radians(180 - 156 * s)
            back = (1 - math.cos(a)) / 2
            low = np.array((.098 * math.sin(a), .030 - .066 * math.cos(a), 1.478 + .012 * back - .02 * (1 - back)))
            high = np.array((.168 * math.sin(a), .030 - (.150 + .012 * back) * math.cos(a), 1.606 + .040 * math.sin(a) ** 2 + .016 * back))
            return low + (high - low) * t + unit((low[0], low[1] - .03, 0)) * (-.018 * math.sin(math.pi * t))
        self.sheet(place, .62, .15, 14, 3, "coat", "lining", {"neck_01": .45, "spine_03": .55}, from_axis, (), .009, rim="lining")

    def tails(self):
        """Two long tails, split behind. Each goes with its own leg."""
        end = curve([(56, .60), (90, .42), (125, .25), (150, .15), (176, .24)])
        for side in (1, -1):
            def place(s, t):
                a = 56 + (121 - 16 * smooth(.12, 1, t)) * (s + 1) / 2        # the split widens downwards
                z = 1.035 + (end(a) - 1.035) * t
                p = self.on_trunk(a + 4 * t * (1 if a < 90 else 0), max(z, .90))
                far = 1.03 + .12 * smooth(1.03, .90, z) + .72 * smooth(1.0, .2, z)
                fold = 1 + .035 * math.sin(math.radians(a * 9)) * smooth(.15, 1, t)
                return np.array((side * p[0] * (far - .16 * smooth(.7, .2, z)) * fold, p[1] * far * fold, z))
            # the lining is turned out along the split
            edge = [("lining", [(.21, .80 * i / 8) for i in range(9)] + [(.21 - .004 - .040 * i / 8, .80 * i / 8) for i in range(8, -1, -1)])]
            self.sheet(place, .42, .80, 12, 8, "coat", "lining", hang(.2), from_axis, edge, .012, rim="lining")

    def back_paper(self):
        """The great talisman, nailed between the shoulders."""
        def place(s, t):
            z = 1.450 - .37 * t
            x = s * .098
            lo = self.on_back(x, z)[0] / ROUND
            p = self.on_trunk(math.degrees(lo), z)
            return p + (0, .010 + .012 * t * t + .010 * t * abs(s), .012 * s)
        marks = seal(lambda x, y: (x * .082, .030 + .315 * y), .125)
        self.sheet(place, .196, .37, 6, 8, "paper", "paper shade", trunk_weights, lambda p: np.array((0, 1.0, 0)), marks, .004)
        self.nail((0, .185, 1.436), (0, .110, 1.432), .0075, trunk_weights)

    def nail(self, head, tip, r, weights):
        head, tip = np.array(head, float), np.array(tip, float)
        along = unit(tip - head)
        side = unit(np.cross(along, (.3, .2, 1) if abs(along[2]) < .8 else (1, 0, 0)))
        up = np.cross(along, side)
        v, f = tube([(head + along * d, side * w, up * w) for d, w in ((0, r * 2.3), (r * 1.4, r * 2.3), (r * 1.5, r), (np.linalg.norm(tip - head) * .7, r * .9), (np.linalg.norm(tip - head), r * .12))], 4, phase=.4, closed=True)
        self.f.add(v, f, "iron", weights)

    def belt(self):
        self.ring(1.030, .044, .012, "cord")
        w = hang(0)
        # nails in a bundle at the left behind
        for x, long_, lean in ((.050, .21, -.02), (.076, .25, .0), (.102, .22, .025), (.126, .18, .05)):
            y = .128 - .25 * max(x - .06, 0)
            self.nail((x, y + .010, 1.035), (x + lean, y + .062, 1.035 - long_), .0072, lambda p: w((.1, p[1], .93 if p[2] > .9 else .88)))
        self.doll((-.082, .160, .985), lambda p: w((-.1, 0, .90)))
        # two papers at the right hip, as all of the order carry
        for a, long_ in ((-48, .27), (-72, .22)):
            p = [self.on_trunk(a, max(z, .90)) * (1, 1, 0) + unit(from_axis(self.on_trunk(a, .95))) * far + (0, 0, z)
                 for z, far in ((1.015, .018), (1.0 - long_ * .4, .030), (1.0 - long_, .045))]
            self.paper(p, .072, hang(.09), from_axis, only=(0, 1, 2, 3, 4))
        p = self.on_trunk(35, 1.03)
        self.knot(p + unit(from_axis(p)) * .016, from_axis(p), {"pelvis": .8, "thigh_l": .2}, .055)

    def doll(self, at, held):
        """Bundles of straw, tied with red cord: head, body, arms and legs."""
        at = np.array(at, float)

        def bundle(a, b, r, ends=1.25):
            a, b = at + a, at + b
            along = unit(b - a)
            side = unit(np.cross(along, (0, 1, 0)))
            rows = [(a + (b - a) * t, side * r * s, np.array((0, 1.0, 0)) * r * .75 * s) for t, s in ((0, ends * .8), (.16, .80), (.5, 1.05), (.84, .80), (1, ends))]
            v, f = tube(rows, 6, closed=True)
            self.f.add(v, f, ["straw"] * 24 + ["straw dark"] * 2, held)
        bundle((0, 0, .040), (0, 0, -.022), .026, .9)
        bundle((0, .002, -.020), (0, .008, -.100), .026, .9)
        bundle((-.068, .002, -.052), (.068, .002, -.036), .014)
        bundle((.013, .008, -.092), (.030, .016, -.168), .014)
        bundle((-.013, .008, -.092), (-.026, .016, -.160), .014)
        for z, r in ((-.021, .024), (-.092, .025)):
            v, f = tube([(at + (0, .004, z + d), (r, 0, 0), (0, r * .85, 0)) for d in (-.006, .006)], 6, closed=True)
            self.f.add(v, f, "cord", held)
        v, f = lock([at + (0, 0, .030), at + (.004, -.010, .055), at + (.0, -.030, .070)], .006, .006, lambda p: np.array((0, 1.0, 0)), SHORT, dent=1, tip=.2)
        self.f.add(v, f, "cord", held)
        self.nail(at + (.004, .062, -.045), at + (0, .0, -.050), .0055, held)

    def wrappings(self):
        self.forearms(.545)
        self.hands("paper", "skin")

    def boots(self):
        super().boots("boot", "sole", "lining")

    def loose_ends(self):
        for x, (dy, dz), w, sides in ((.70, (.17, -.10), .013, (1, -1)), (.60, (.12, -.14), .012, (1,)), (.735, (.10, -.17), .012, (-1,))):
            y, z = ARM_AT(x)
            p = [(x, y + .02, z - .012), (x - .02, y + dy * .45, z + dz * .25), (x - .05, y + dy * .7, z + dz * .75), (x - .10, y + dy, z + dz)]
            v, f = lock(p, w, .005, lambda q: np.array((0, .5, 1.0)), FIVE, peak=.3, root=.9, tip=.25, dent=.6)
            self.both(v, f, "paper", {"lowerarm_l": 1}, sides=sides)


def ringed(shapes):
    """Dead eyes: the iris lies in the middle of its dark part, so that this is an even ring around it."""
    ring = next(np.array(s) for c, s in shapes if c == "iris dark")
    done = []
    for colour, s in shapes:
        if colour == "iris dark":
            ring = np.array(s)
        done.append((colour, [tuple(p) for p in ring.mean(0) + (ring - ring.mean(0)) * .76] if colour == "iris" else s))
    return done


def scars(e):
    """Shadows of too many nights, and a scar sewn from the cheek to the jaw."""
    shapes = [("skin shade", stroke([(s * (e["x"] + e["half"] * u), e["z"] - .062 - .012 * (1 - u * u)) for u in (-.9, -.4, .1, .6, .95)], lambda t: .034 * math.sin(math.pi * min(t + .1, 1)) + .002)) for s in (1, -1)]
    shapes += [("scar", stroke([(.250, .325), (.215, .270), (.165, .215), (.125, .150)], lambda t: .009))]
    for x, z in ((.236, .303), (.207, .259), (.172, .223), (.144, .182)):
        shapes.append(("scar", stroke([(x - .022, z + .016), (x, z), (x + .022, z - .016)], lambda t: .007)))
    return shapes


def character():
    body = Executioner(TRUNK, arm=ARM)
    parts = (body.coat, body.collar, body.legs, body.wrappings, body.boots, body.tails, body.back_paper, body.belt, body.loose_ends, body.neck)
    return assemble(body, parts, Hair(body.f, Skull(MAN), (49, 42)), curtain, scars(EYE) + ringed(eyes(EYE, flat_eye)), **frown(-.4, .120))


make("curse_melee", COLOURS, character)
