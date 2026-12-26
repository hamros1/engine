"""The smith of Tomoshibi. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P smith.py -- --skeleton UAL1_Standard.glb --glb smith.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import flat_eye
from head import eyes, mouth, put, Skull
from kit import curve, hoop, stroke, tube, unit
from person import assemble, make
from road_parts import Robber
from village_heads import Hair, under_hair
from village_parts import VILLAGE, Villager, from_axis, hang, hem

COLOURS = {**VILLAGE,
    "skin": "D99C74+", "skin shade": "9C5C4C+", "skin line": "4E2420", "brow": "2A2026", "burn": "8E3F34+", "ember": "FF7A2A*",
    "iris dark": "4A1E10", "iris": "D9662A", "iris light": "FFC46A*", "hair": "4A424E", "hair dark": "2A2430", "hair light": "857A8C",
    "vest": "2C3A72", "vest dark": "18204A", "band": "E8DCC4", "band dark": "B49F86", "sash": "C8452A", "sash dark": "7E2418", "cord": "C8452A",
    "apron": "5C3826", "apron dark": "35201A", "apron light": "8E5C3A", "trousers": "3B3A4E", "trousers dark": "24232F", "wrap": "CDBB9E", "strap": "2E2028",
    "iron": "6E7486", "iron light": "A9B0C0", "stubble": "8E6A60+"}
TRUNK = [(.872, .176, .104, .116, .002), (.92, .178, .106, .116, .002), (.97, .172, .104, .110, .003), (1.02, .162, .100, .100, .006), (1.07, .154, .096, .092, .009),
         (1.12, .156, .096, .092, .012), (1.18, .170, .102, .098, .016), (1.25, .190, .112, .108, .020), (1.32, .207, .120, .116, .025), (1.372, .212, .118, .118, .029),
         (1.432, .202, .102, .110, .036), (1.461, .178, .086, .098, .038), (1.490, .134, .068, .080, .036), (1.512, .088, .055, .065, .028), (1.535, .060, .045, .051, .020)]
LEG = [(.12, .088, .036, .036, .042), (.20, .088, .033, .042, .049), (.30, .088, .028, .052, .058), (.40, .088, .018, .058, .064), (.47, .090, .006, .056, .061), (.53, .090, .000, .058, .061),
       (.68, .092, .001, .076, .081), (.84, .092, .006, .090, .099)]
ARM = [(.165, .078, .077), (.225, .083, .082), (.28, .084, .084), (.34, .078, .080), (.40, .066, .069), (.45, .052, .053), (.49, .053, .052), (.54, .061, .058), (.60, .055, .051), (.66, .043, .039),
       (.71, .033, .028), (.745, .029, .022)]
JAW = [(0, .012), (.006, .072), (.02, .124), (.05, .192), (.10, .258), (.16, .302), (.24, .332), (.32, .348), (.40, .356), (.48, .364), (.56, .372)]
NECK = ((1.49, .088), (1.535, .078), (1.575, .069), (1.62, .063), (1.655, .058))
EYE = dict(x=.164, z=.412, half=.098, up=.044, down=.040, tilt=.020, iris=.047, tall=1.12, lash=.027, brow=.036, brow_z=.092, brow_tilt=.34)
CROPPED = [(0, 32), (30, 31), (46, 26), (60, 12), (74, 6), (92, 0), (110, -14), (140, -30), (180, -34)]


class Smith(Villager, Robber):
    def vest(self):
        """Without sleeves and open to the belt."""
        f, b = self.on_front, self.on_back
        line = [(.070, 1.515), (.086, 1.45), (.090, 1.34), (.080, 1.22), (.062, 1.10), (.050, 1.02)]
        shapes = [("trousers", self.around(.872, .985)), ("skin", [f(x, z) for x, z in line] + [f(-x, z) for x, z in line[::-1]])]
        for s in (1, -1):
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.010, 1.300), (.048, 1.288), (.086, 1.305))], lambda t: .014 * (1 - t) + .002)))
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.018, 1.486), (.050, 1.474), (.080, 1.478))], lambda t: .011 * (1 - t) + .002)))
            shapes.append(("skin shade", stroke([f(s * x, z) for x, z in ((.010, 1.170), (.044, 1.160), (.070, 1.170))], lambda t: .009 * (1 - t) + .002)))
        shapes.append(("skin shade", stroke([f(0, z) for z in (1.255, 1.180, 1.080)], lambda t: .007 * math.sin(math.pi * min(t + .15, 1)) + .001)))
        shapes += self.collar_bands(line, .034, "band", "band dark", .006)
        # a hammer over three sparks on his back
        shapes.append(("band", [b(x, z) for x, z in ((-.062, 1.400), (.062, 1.400), (.062, 1.352), (.012, 1.352), (.012, 1.210), (-.012, 1.210), (-.012, 1.352), (-.062, 1.352))]))
        for x, z in ((-.070, 1.255), (.070, 1.255), (0, 1.165)):
            shapes.append(("ember", [b(x + .016 * u, z + .024 * v) for u, v in ((0, 1), (1, 0), (0, -1), (-1, 0))]))
        self.skin(shapes, "vest", 120)

    def arms(self):
        self.sleeve(self.arm_rows((.165, .205)), ["skin", "skin"])
        # both have been in the fire often, the right one more
        flames = [(-90, .720)]
        for i, high in enumerate((.470, .540, .420, .560, .500)):
            a = -90 + 72 * i
            flames += [(a + 10, .640), (a + 6, .600), (a + 20, high), (a + 28, .590), (a + 42, .625), (a + 50, .585), (a + 58, .650)]
        ring = [270, 240, 210, 180, 150, 120, 90, 60, 30, 0, -30, -60, -90]
        flames += [(270, .720)] + [(a, .738) for a in ring]
        self.inked([("burn", flames)], .205, sides=(-1,))
        self.inked([("burn", [(120, .500), (138, .530), (128, .585), (142, .625), (112, .600), (104, .540)]), ("burn", [(60, .585), (84, .600), (96, .640), (70, .628)])], .205, sides=(1,))
        self.bare_hands(1.25, "skin", "skin", "skin")
        self.cuff(.660, .728, .012, "strap", 0)

    def tail(self):
        spots = lambda wide, long_: [("band", hem(wide, long_ - .016, long_))]
        self.hanging(180, 118, 1.05, lambda s: .905 - .012 * math.cos(3 * s), .42, "vest", "vest dark", hang(.08), spots, .004, 14, 3, waves=6)

    def apron(self):
        """Of leather, from the belt to below the knees, split for walking, with burnt edges."""
        def marks(wide, long_):
            shapes = [("apron dark", hem(wide, long_ - .055, long_, 24, lambda s: .018 * math.sin(s * 17) + .010 * math.sin(s * 31)))]
            shapes.append(("apron light", hem(wide * .92, .085, .097)))
            for x, z, r in ((-.09, .27, .016), (.06, .36, .021), (.10, .20, .011), (-.04, .44, .013)):
                shapes.append(("apron dark", [(x + r * math.cos(t), z + r * 1.2 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]))
            return shapes
        self.hanging(0, 66, 1.035, lambda s: .47 + .02 * s * s, .34, "apron", "apron dark", hang(.05), marks, .020, 12, 7, wave=.016, waves=5, thick=.014)

    def belt(self):
        self.sash(.995, 1.066, .026, "sash", 3, ((1.022, 1.036, .034, "sash dark"),))
        p = self.on_trunk(140, 1.03)
        self.knot(p + unit(from_axis(p)) * .034, from_axis(p), {"pelvis": 1}, .062, 1.5)

    def hammer(self):
        """Through the belt behind, its head up at the left."""
        held = {"pelvis": .8, "spine_01": .2}
        foot, head = np.array((-.150, .190, .880)), np.array((.140, .200, 1.215))
        up = unit(head - foot)
        long_ = float(np.linalg.norm(head - foot))
        self.turned(foot, up, [(0, .010), (.010, .017), (.10, .016), (long_, .013)], ["wood", "strap", "wood light"], held, 7)
        across = unit(np.cross(up, (0, 1, 0)))
        out = unit(np.cross(across, up))
        self.box(head, across * .085, out * .034, up * .034, "iron", held)
        for s in (1, -1):
            self.box(head + across * .092 * s, across * .010, out * .040, up * .040, "iron light", held)

    def legs(self):
        self.short_trousers(.33, .040, "trousers", "trousers dark", .04, .010)
        self.shaft([(.345, .008), (.28, .010), (.20, .011), (.12, .010), (.085, .006)], ["wrap", "band dark", "wrap", "band dark"])
        self.sandals("wrap", "strap", "wood light", .030)

    def headband(self):
        """A towel, wound and tied behind."""
        held = {"Head": 1}
        skull, k, rows = Skull(JAW), 26, []
        middle = [skull.on(360 * i / k - 180, 22 + 5 * math.cos(math.radians(360 * i / k)), .075) for i in range(k)]
        v = []
        for i, c in enumerate(middle):
            out = unit(np.array((c[0], c[1] - .04, 0)))
            thick = .044 + .007 * math.sin(i * 2.1)
            for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
                v.append(put(c + out * math.cos(a + i * .5) * thick * .8 + np.array((0, 0, 1)) * math.sin(a + i * .5) * thick * 1.35))
        f = [(i * 6 + j, i * 6 + (j + 1) % 6, ((i + 1) % k) * 6 + (j + 1) % 6, ((i + 1) % k) * 6 + j) for i in range(k) for j in range(6)]
        self.f.add(v, f, ["band dark" if j == 2 else "band" for i in range(k) for j in range(6)], held, lambda p: p - put((0, .04, .62)))
        back = np.array(put(skull.on(180, 17, .10)))
        for x, z in ((.075, -.055), (-.060, -.085)):
            self.ribbon([back, back + (x * .6, .040, .012), back + (x * 1.2, .055, z)], .036, lambda p: held, "band", "band dark")


def cropped(h):
    """Grey as ash and short: it stands up behind the towel."""
    h.cap(curve(CROPPED), off=.022, crown=.050)
    for az, el, n, w, lean in ((-20, 62, .24, .17, (-.1, .4, .5)), (18, 64, .27, .18, (.1, .4, .5)), (55, 58, .24, .17, (.4, .4, .3)), (-58, 58, .25, .17, (-.4, .4, .3)), (0, 84, .30, .20, (0, .5, .4)),
                               (100, 56, .26, .18, (.4, .5, .1)), (-100, 56, .27, .18, (-.4, .5, .1)), (145, 58, .30, .20, (.2, .6, .1)), (-145, 58, .30, .20, (-.2, .6, .1)), (180, 62, .32, .21, (0, .6, .1)),
                               (125, 8, .16, .15, (.2, .5, -.4)), (-125, 8, .16, .15, (-.2, .5, -.4)), (160, 4, .18, .17, (.1, .5, -.5)), (-160, 4, .18, .17, (-.1, .5, -.5))):
        h.spike(az, el, n, w, lean)


def beard(h):
    """Short and square, along the jaw."""
    way = (0, .3, .6, 1)
    for s in (1, -1):
        for x, y, z, ex, ez, w in ((.345, -.04, .36, .325, .10, .075), (.315, -.15, .22, .275, -.04, .085), (.245, -.235, .12, .200, -.14, .095), (.135, -.285, .07, .110, -.20, .100)):
            h.add([("p", s * x, y, z), ("p", s * (x + .012), y - .050, (z + ez) / 2 + .02), ("p", s * ex, y - .045, ez)], w, .070, root=.7, peak=.4, tip=.65, shine=False, steps=way, colour="hair dark" if x == .315 else None)
        h.add([("p", s * .004, -.360, .182), ("p", s * .080, -.385, .168), ("p", s * .150, -.345, .085), ("p", s * .165, -.330, .000)], .046, .048, root=.8, peak=.4, tip=.8, shine=False, steps=way, dent=.8)
    h.add([("p", 0, -.290, .070), ("p", 0, -.365, -.05), ("p", 0, -.350, -.235)], .115, .075, root=.7, peak=.4, tip=.6, shine=False, steps=way)


def face():
    """Lines of one who looks into the fire, and a small burn on the cheek."""
    line = lambda c, p, w: (c, stroke(p, lambda t: w * math.sin(math.pi * min(t + .12, 1)) + .001))
    shapes = [("burn", [(-.262, .318), (-.215, .335), (-.172, .312), (-.190, .280), (-.236, .272)])]
    for s in (1, -1):
        shapes.append(line("skin line", [(s * .088, .330), (s * .135, .305), (s * .190, .305)], .008))
        shapes.append(line("skin line", [(s * .272, .428), (s * .300, .436)], .008))
        shapes.append(line("skin line", [(s * .026, .520), (s * .034, .565)], .009))
    return shapes + eyes(EYE, flat_eye)


def character():
    body, skull = Smith(TRUNK, LEG, ARM), Skull(JAW)

    def neck():
        body.neck(("skin", "skin", "skin shade", "skin shade"), NECK)

    def bearded():
        beard(Hair(body.f, skull, (50, 43)))

    def covered():
        under_hair(body.f, CROPPED)
    parts = (body.vest, body.arms, body.tail, body.apron, body.belt, body.hammer, body.legs, neck)
    return assemble(body, parts, Hair(body.f, skull, (56, 47)), cropped, face(), (covered, bearded, body.headband), lips=mouth(.050, -.004, .118, .004))


make("smith", COLOURS, character)
