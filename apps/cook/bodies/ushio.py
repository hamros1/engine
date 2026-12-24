"""Ushio, the ox head of the old road, a robber. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P ushio.py -- --skeleton UAL1_Standard.glb --glb ushio.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_parts import from_axis, hang
from figure import ARM_AT, FOOT, arm_weights, spine
from hair import Hair
from head import HELD, Skull, mouth, put
from kit import curve, hoop, lock, smooth, stroke, through, tube, unit
from person import assemble, make
from road_parts import Mask, Robber, draped, teeth

COLOURS = {
    "skin": "C98E68+", "skin shade": "95604F+", "skin line": "4A2420", "line": "120B0C", "stubble": "8E6656", "scar": "E2B49A", "white": "FFFFFF+",
    "hair": "2B2527", "hair dark": "171315", "hair light": "4A3D3F",
    "mask": "8E1620", "mask light": "C63A35", "mask dark": "2A0A10", "tooth": "F2E6C8", "gold": "D9A33A", "eye": "FFD34A*", "horn": "EFE2C2", "horn dark": "5A4438",
    "paper": "D8C8A6", "paper shade": "9C8468", "rope": "B98D50", "rope dark": "6E4C2A", "iron": "5C6170", "iron light": "9AA1B2",
    "trousers": "7C3F26", "fur": "4B372F", "fur light": "6E5344", "wrap": "3A2C28", "sole": "B98D50",
    "straw": "C6A052", "straw light": "E2C67C", "straw dark": "846231"}
TRUNK = [(.872, .192, .122, .132, .004), (.92, .198, .130, .132, .004), (.97, .198, .136, .126, .005), (1.02, .196, .138, .120, .007), (1.07, .196, .138, .118, .009),
         (1.12, .200, .136, .120, .012), (1.18, .210, .138, .126, .014), (1.25, .224, .144, .134, .017), (1.32, .236, .148, .140, .021), (1.372, .242, .144, .144, .026),
         (1.432, .240, .124, .140, .034), (1.461, .230, .108, .130, .038), (1.490, .200, .090, .112, .040), (1.512, .152, .076, .094, .036), (1.535, .104, .066, .078, .028)]
LEG = [(.12, .088, .036, .036, .042), (.20, .088, .033, .042, .048), (.30, .088, .028, .050, .056), (.40, .092, .018, .056, .062), (.47, .094, .006, .060, .066),
       (.53, .096, .000, .064, .068), (.68, .100, .001, .086, .092), (.84, .102, .006, .098, .108)]
ARM = [(.165, .084, .080), (.255, .099, .092), (.30, .104, .101), (.34, .097, .098), (.40, .081, .085), (.45, .058, .060), (.49, .058, .058), (.54, .066, .064), (.60, .061, .058),
       (.66, .050, .046), (.71, .039, .034), (.745, .032, .025)]
NECK = ((1.49, .098), (1.535, .088), (1.575, .078), (1.62, .071), (1.655, .066))
JAW = [(0, .010), (.006, .070), (.02, .125), (.05, .200), (.10, .272), (.16, .318), (.24, .346), (.32, .356), (.40, .360), (.48, .364), (.56, .372)]
XS = (.255, .285, .33, .40, .444, .466, .488, .53, .60, .65, .705, .74)
OX = Mask([(0, -.17, 1.075, .10, .98, .33, 2.3), (.16, -.40, .985, .06, .86, .43, 2.5), (.36, -.505, .78, .04, .66, .475, 2.7), (.54, -.545, .57, -.02, .48, .455, 2.7),
           (.70, -.665, .42, -.16, .36, .385, 2.7), (.82, -.775, .33, -.30, .285, .315, 2.8), (.91, -.785, .265, -.36, .245, .285, 2.8), (1, -.700, .215, -.36, .222, .265, 2.7)], .32, .36)


class Ox(Robber):
    def trunk(self):
        f, b = self.on_front, self.on_back
        shapes = []
        # heavy muscles, as few lines
        for s in (1, -1):
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.012, 1.150), (.055, 1.142), (.085, 1.155))], lambda t: .010 * (1 - t) + .002)))
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.012, 1.095), (.055, 1.088), (.080, 1.100))], lambda t: .010 * (1 - t) + .002)))
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.022, 1.492), (.070, 1.478), (.135, 1.482))], lambda t: .013 * (1 - t) + .002)))
        shapes.append(("skin shade", stroke([f(0, z) for z in (1.17, 1.11, 1.06)], lambda t: .007)))
        shapes.append(("skin shade", stroke([b(0, z) for z in (1.49, 1.44, 1.41)], lambda t: .010)))
        # dirty bandages around the chest, their edges aslant
        low, high = lambda a: 1.185 + .012 * math.sin(math.radians(a * 2 + 40)), lambda a: 1.395 - .022 * math.cos(math.radians(a)) ** 2 - .030 * abs(math.sin(math.radians(a))) ** 3
        shapes.append(("paper", self.around(low, high)))
        for z, lean in ((1.225, .010), (1.265, -.012), (1.305, .013), (1.345, -.008)):
            at = lambda a, up: z + up + lean * math.sin(math.radians(a * 1 + z * 4000))
            shapes.append(("paper shade", self.around(lambda a: at(a, -.0032), lambda a: at(a, .0032))))
        # one turn goes over the right shoulder
        strap = [(-.060, 1.36), (-.085, 1.42), (-.098, 1.465), (-.100, 1.508)]
        for on in (f, b):
            shapes.append(("paper", stroke([on(*p) for p in strap], lambda t: .058)))
            shapes.append(("paper shade", stroke([on(x + .004, z) for x, z in strap], lambda t: .006)))
        shapes.append(("trousers", self.around(.872, 1.000)))
        self.skin(shapes, "skin", 120)

    def arms(self):
        self.sleeve(self.arm_rows(XS), ["skin"] * len(XS))
        self.cuff(.500, .548, .010, "iron", 4)
        self.cuff(.566, .614, .010, "iron", 4)
        self.bandage(lambda x: (x, *ARM_AT(x)), lambda x: self.arm_size(min(x, .745)), .632, .772, 5, 0, arm_weights)
        self.bare_hands(1.55, "paper", "skin", "skin")
        # the wrapping over the knuckles
        v, faces = tube([((x, .070, 1.440), (0, d, 0), (0, 0, h)) for x, d, h in ((.800, .046, .0225), (.803, .054, .028), (.838, .055, .028), (.842, .050, .023))], 10, 2.8, 0, True)
        self.both(v, faces, "paper shade", {"hand_l": 1})

    def trousers(self):
        self.legs([(.835, .106, .004, .102, .118), (.78, .113, .002, .110, .124), (.70, .122, -.002, .119, .127), (.62, .129, -.004, .126, .128), (.555, .132, -.004, .130, .128), (.52, .133, -.002, .131, .130),
                   (.47, .132, .003, .129, .132), (.42, .127, .008, .118, .124), (.385, .114, .014, .096, .104), (.360, .100, .020, .070, .076), (.340, .092, .024, .054, .060)], "trousers", .06)
        self.shaft([(.36, .006), (.30, .008), (.20, .010), (.10, .010), (.085, .006)], ["wrap"] * 4)
        self.fur([(.375, .042, .17, 8), (.265, .036, .16, 8)], ("fur", "fur", "fur light"))
        rows = [(y, w * 1.24, lo, hi * 1.12) for y, w, lo, hi in FOOT]
        self.foot(lambda r, i: "sole" if i in (6, 7, 8) else "rope" if r in (4, 6) else "wrap", rows)

    def belt(self):
        n = 30
        ring = []
        for i in range(n + 1):
            p = self.on_trunk(360 * i / n, 1.025)
            ring.append(p + unit(from_axis(p)) * .028 + (0, 0, .010 * math.sin(math.radians(360 * i / n + 60))))
        self.cord(ring, .042, ("rope", "rope dark"), lambda p: spine(1.0), 60, turn=math.pi / 6, closed=True)
        # the knot at the right hip and its two ends
        p = self.on_trunk(-38, 1.025) + unit(from_axis(self.on_trunk(-38, 1.0))) * .045
        side = np.array((.80, -.60, 0))
        self.cord([p + side * .050 + (0, 0, .055), p + (0, -.032, .020), p - side * .050 - (0, 0, .055)], .040, ("rope", "rope dark"), {"pelvis": 1}, 6, turn=.5)
        for dx, end in ((.030, .62), (-.040, .72)):
            q = [p + (dx * .3, -.005, -.03), p + (dx, -.040, -.14), p + (dx * 1.3, -.050, end - 1.025)]
            self.cord(q, .022, ("rope", "rope dark"), hang(0), 9, turn=.5)
            for a in range(5):
                t = 2 * math.pi * a / 5
                o = np.array((math.sin(t), math.cos(t), 0))
                v, f = lock([q[2] + o * .012 + (0, 0, .015), q[2] + o * .022 - (0, 0, .06), q[2] + o * .026 - (0, 0, .15)], .017, .012, lambda _: o, (0, .5, 1), root=.8, tip=.5)
                self.f.add(v, f, "rope", hang(0))

    def cape(self):
        """Over the left shoulder and the back, torn, tied under the right arm."""
        long_ = curve([(4, 1.30), (40, 1.18), (90, 1.18), (140, 1.06), (180, 1.05), (214, 1.20), (236, 1.34)])

        def at(a, t):
            r = math.radians(a)
            k, side = math.cos(r), math.sin(r)
            y = .034
            top = np.array((.118 * side, y - .086 * k, 1.528))
            over = np.array((.252 * side, y - (.158 if k > 0 else .182) * k, 1.454 + .102 * abs(side) ** 1.6))
            low = long_(a)
            end = np.array((.430 * side, y - (.232 if k > 0 else .272) * k, low + (1.548 - low) * abs(side) ** 2.4))
            return through((top, over, end), (t,))[0]
        self.sheet(lambda s, t: at(120 + 116 * s, t * (1 - .10 * abs((s + 1) * 10 % 2 - 1) * smooth(.7, 1, t))), .9, .40, 20, 4, "straw dark", "wrap", draped, from_axis, (), .008)
        self.straw(at, (2, 238), ((.50, 1.14, .022, 34), (.24, .76, .034, 30), (.0, .44, .030, 25)), draped, 5, .042)
        self.cord([at(a, .03) + (0, 0, .008) for a in range(4, 238, 18)], .014, ("rope", "rope dark"), draped, 26, turn=.5)
        # the cord that holds it, across the breast
        c = [self.on_trunk(a, z) + unit(from_axis(self.on_trunk(a, z))) * .010 for a, z in ((8, 1.50), (-10, 1.44), (-30, 1.37), (-56, 1.30), (-90, 1.26), (-122, 1.30), (-128, 1.36))]
        self.cord(c, .012, ("rope", "rope dark"), lambda p: spine(p[2]), 20, turn=.5)

    def mask(self):
        m = OX
        shapes = []
        for s in (1, -1):
            x = lambda *q: [m.xz(s * a, b) for a, b in q]
            shapes.append(("mask light", x((.06, .93), (.19, .90), (.31, .82), (.33, .74), (.20, .80), (.07, .83))))
            shapes.append(("mask dark", x((.045, .50), (.12, .56), (.24, .645), (.395, .70), (.40, .60), (.35, .47), (.23, .395), (.12, .41))))
            shapes.append(("gold", x((.075, .492), (.14, .535), (.25, .60), (.345, .632), (.345, .56), (.30, .475), (.215, .43), (.125, .44))))
            shapes.append(("line", x((.105, .492), (.16, .525), (.25, .575), (.322, .60), (.32, .55), (.28, .487), (.21, .452), (.14, .46))))
            shapes.append(("eye", [m.xz(s * (.215 + .040 * math.cos(q)), .512 + .044 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 9)[:-1]]))
            shapes.append(("line", [m.xz(s * (.213 + .013 * math.cos(q)), .512 + .030 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 7)[:-1]]))
            shapes.append(("mask dark", x((.095, .345), (.15, .360), (.205, .335), (.198, .300), (.14, .292), (.10, .308))))
        shapes.append(("mask light", [m.xz(a, b) for a, b in ((-.035, .56), (.035, .56), (.055, .42), (.03, .36), (-.03, .36), (-.055, .42))]))
        shapes += teeth(m, lambda u: (u * .86, .930 - .215 * abs(u) ** 2.2), .072, 10, .55)
        self.wooden(m, "mask", shapes, 14, 11)
        # the ring in its nose
        v, f = hoop(put((0, -.805, .235)), (.023, 0, 0), (0, -.005, -.025), .0046, .0046, 12)
        self.f.add(v, f, "gold", HELD)
        for s in (1, -1):
            self.horn(s)
            # ears of wood under the horns
            v, f = lock([put(q) for q in ((s * .42, .02, .72), (s * .62, .03, .72), (s * .84, .06, .60))], .040, .016, lambda p: np.array((0, -1.0, .2)), (0, .3, .6, 1), peak=.4, root=.6, tip=.7, dent=.8)
            self.f.add(v, f, "mask", HELD)

    def horn(self, s):
        p = [(s * .070, -.020, 1.800), (s * .160, -.026, 1.806), (s * .255, -.040, 1.786), (s * .350, -.056, 1.792), (s * .418, -.070, 1.850), (s * .438, -.084, 1.966)]
        r = curve([(0, .050), (.2, .048), (.5, .040), (.75, .027), (.92, .012), (1, 0)])
        rows = [(0, .050), (.08, .054), (.09, .060), (.18, .058), (.19, r(.19))] + [(t, r(t)) for t in (.30, .41, .52, .63, .73, .82, .91)] + [(1, 0)]
        self.pipe([(x, y, z) for x, y, z in p], rows, ["horn dark", "iron", "iron", "iron"] + ["horn"] * 6 + ["horn dark"] * 2, HELD, 10)


def mane(h):
    """Coarse and black: it stands out from under the wood like the hair of a beast, and falls on the shoulders."""
    h.cap(curve([(0, 62), (50, 50), (75, 16), (95, -6), (120, -26), (180, -36)]), off=.04, crown=.07)
    for az, el, n, w, lean in ((180, 66, .42, .26, (0, .6, .1)), (140, 56, .44, .25, (.4, .5, .0)), (-140, 56, .46, .25, (-.4, .5, .0)), (100, 48, .32, .22, (.7, .2, -.2)), (-100, 48, .34, .22, (-.7, .2, -.2)),
                               (165, 34, .48, .27, (.1, .5, -.4)), (-162, 34, .50, .27, (-.2, .5, -.4)), (125, 26, .46, .25, (.6, .3, -.5)), (-125, 26, .48, .25, (-.6, .3, -.5)),
                               (98, 14, .36, .22, (.7, -.1, -.6)), (-98, 14, .38, .22, (-.7, -.1, -.6))):
        h.spike(az, el, n, w, lean)
    for i, (az, w, far, end) in enumerate(((180, .23, 1.06, -.42), (157, .20, .92, -.20), (-157, .22, 1.04, -.30), (134, .22, 1.00, -.26), (-134, .20, .88, -.12), (112, .20, .84, -.06), (-112, .22, .94, -.18), (96, .15, .60, -.02), (-96, .15, .60, -.08))):
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        h.add([(az, 40, .05), (az, 12, .15), ("p", .62 * x, .05 + .62 * y, .14), ("p", far * x, .05 + far * y, end)], w, .10, "hair light" if i in (2, 5) else None, root=.6, peak=.45, tip=.95, shine=False, steps=(0, .2, .4, .6, .8, 1))


def jaw():
    """What the wood leaves free: its own shadow, stubble, and a scar down to the chin."""
    shapes = [("stubble", [(-.33, .27), (-.30, .16), (-.22, .07), (-.10, .012), (.10, .012), (.22, .07), (.30, .16), (.33, .27), (.21, .235), (.13, .175), (0, .180), (-.13, .175), (-.21, .235)])]
    shapes.append(("skin shade", [(-.33, .34), (-.30, .25), (-.15, .215), (0, .205), (.15, .215), (.30, .25), (.33, .34)]))
    shapes.append(("scar", stroke([(.205, .235), (.150, .150), (.120, .085), (.135, .030)], lambda t: .020 * (1 - .5 * t))))
    return shapes


def character():
    body = Ox(TRUNK, LEG, ARM)

    def neck():
        body.neck(("skin", "skin", "skin shade", "skin shade"), NECK)
    parts = (body.trunk, body.arms, body.trousers, body.belt, body.cape, body.mask, neck)
    return assemble(body, parts, Hair(body.f, Skull(JAW), (50, 43)), mane, jaw(), lips=mouth(.105, -.018, .112, .006), thick=lambda s: .011 - .006 * abs(2 * s - 1),
                    lip=((-.05, .070), (.05, .070), (.03, .058), (-.03, .058)), ears=())


make("ushio", COLOURS, character)
