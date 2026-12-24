"""Hotaru of Tomoshibi, who brings oil for the lamps with a cart. His name means firefly. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P hotaru.py -- --skeleton UAL1_Standard.glb --glb hotaru.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from curse_heads import MAN
from head import Skull, eyes, mouth
from kit import curve, smooth, through, tube, unit
from person import assemble, make
from village_heads import Hair, LOOSE, shy, spectacles, uncombed, under_hair
from village_parts import VILLAGE, Villager, circle, from_axis, hang, hem, spine, trunk_weights

COLOURS = {**VILLAGE,
    "skin": "F7DCC6+", "skin shade": "C98F8C+", "skin line": "6E3A3C", "brow": "16291F", "blush": "E58A7C",
    "iris dark": "1E4A2A", "iris": "63B04A", "iris light": "D6F08A*", "hair": "1E3230", "hair dark": "0F1C1C", "hair light": "3F7A62",
    "coat": "33448F", "coat dark": "1D2759", "shirt": "D9D2C4", "trousers": "57506A", "trousers dark": "35304A", "firefly": "D8FF5A*", "firefly dark": "7FB03A",
    "scarf": "C4EC3C", "scarf dark": "7FA82A", "apron": "8A5430", "apron dark": "583220", "glove": "5E3A28", "glass": "9CC9C4", "cord": "D98A2C", "rim": "D9A83C", "shine": "F4FFE0*"}
TRUNK = [(.872, .148, .082, .098, .006), (.92, .148, .082, .098, .006), (.97, .138, .077, .090, .008), (1.02, .124, .072, .080, .010), (1.07, .116, .070, .074, .012),
         (1.12, .114, .070, .073, .014), (1.18, .117, .074, .075, .016), (1.25, .126, .080, .080, .020), (1.32, .136, .086, .086, .025), (1.372, .143, .086, .090, .030),
         (1.432, .143, .076, .088, .038), (1.461, .132, .064, .080, .040), (1.490, .100, .052, .067, .037), (1.512, .064, .045, .053, .028), (1.535, .041, .037, .041, .020)]
ARM = [(.165, .055, .060), (.225, .052, .055), (.30, .046, .048), (.40, .042, .043), (.47, .041, .041), (.52, .040, .038), (.60, .036, .034), (.66, .031, .028), (.715, .025, .021), (.745, .025, .019)]
EYE = dict(x=.170, z=.402, half=.104, up=.070, down=.064, tilt=-.014, iris=.058, tall=1.26, lash=.024, brow=.016, brow_z=.150, brow_tilt=-.22)
LIGHTS = ((-.062, 1.395, .017), (.040, 1.345, .012), (-.028, 1.300, .010), (-.080, 1.262, .013), (.010, 1.228, .019), (-.050, 1.178, .011), (.062, 1.262, .010), (-.082, 1.120, .010), (.058, 1.165, .014))


class Firefly(Villager):
    def jacket(self):
        f, b = self.on_front, self.on_back
        line = [(.040, 1.505), (.052, 1.44), (.064, 1.34), (.066, 1.22), (.062, 1.10), (.060, 1.02)]
        shapes = [("trousers", self.around(.872, .99)), ("shirt", [f(x, z) for x, z in line] + [f(-x, z) for x, z in line[::-1]])]
        shapes += self.collar_bands(line, .024, "coat dark")
        for x, z, r in LIGHTS:
            shapes += [("firefly dark", circle(b, x, z, r * 1.75, 8)), ("firefly", circle(b, x, z, r, 6))]
        self.skin(shapes, "coat", 120)
        # sleeves turned up at the elbow, a shirt under them, gloves over the wrist
        more = lambda x: .004 + .012 * smooth(.25, .44, x)
        rows = [(x, *(self.arm_size(x) + more(x))) for x in (.168, .195, .23, .30, .415)]
        rows += [(.418, *(self.arm_size(.42) + .024)), (.476, *(self.arm_size(.47) + .024)), (.470, *(self.arm_size(.47) + .004))]
        rows += self.arm_rows((.50, .61)) + [(.612, *(self.arm_size(.61) + .010)), (.65, *(self.arm_size(.65) + .008)), (.74, *self.arm_size(.74))]
        self.sleeve(rows, ["coat"] * 5 + ["coat dark"] * 3 + ["shirt"] * 2 + ["glove"] * 3)
        self.hands("glove")

    def tail(self):
        """The jacket ends just below the waist."""
        spots = lambda wide, long_: [("coat dark", hem(wide, long_ - .020, long_))]
        self.hanging(180, 132, 1.05, lambda s: .930 - .012 * math.cos(3 * s), .55, "coat", "coat dark", hang(.08), spots, .004, 14, 3, waves=6)

    def apron(self):
        """Of leather, from the breast to the knees, with pockets."""
        wide, long_, top, end = .30, .72, 1.350, .600
        width = curve([(end, .150), (.80, .146), (.98, .118), (1.06, .092), (1.16, .078), (top, .062)])

        def place(s, t):
            z = top + (end - top) * t
            x = s * width(z)
            a = math.degrees(math.asin(min(abs(x) / (self.trunk_size(max(z, .93))[0] + .02), .95)))
            p = self.on_trunk(math.copysign(a, x), max(z, .93))
            fall = smooth(1.0, end, z)
            y = p[1] - .012 - .055 * fall + .010 * abs(s) * fall
            return np.array((x, y, z))

        def held(p):
            low = smooth(1.02, .94, p[2])
            back, leg = spine(p[2]), hang(.09)(p)
            return {**{n: w * (1 - low) for n, w in back.items() if n != "pelvis"}, **{n: w * low for n, w in leg.items() if n != "pelvis"}, "pelvis": back["pelvis"] * (1 - low) + leg["pelvis"] * low}
        frame = lambda x0, x1, z0, z1, w=.010: [("apron dark", [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]), ("apron", [(x0 + w, z0 + w * 1.6), (x1 - w, z0 + w * 1.6), (x1 - w, z1 - w), (x0 + w, z1 - w)])]
        shapes = frame(-.118, -.014, .42, .575) + frame(.014, .118, .42, .575) + frame(-.075, .075, .075, .185)
        shapes.append(("glow", circle(lambda x, y: (x, y), -.022, .130, .019, 10)))
        self.sheet(place, wide, long_, 8, 7, "apron", "apron dark", held, lambda p: np.array((0, -1.0, 0)), shapes, .010, rim="apron dark")
        self.sash(1.012, 1.046, .020, "apron dark", 1)
        self.knot(self.on_trunk(180, 1.03) + (0, .020, 0), (0, 1, 0), {"pelvis": .8, "spine_01": .2}, .046, 1.8)
        for s in (1, -1):
            p = [np.array(place(s * .9, .01)) + (0, -.002, 0)] + [self.on_trunk(s * a, z) + (0, -.010, 0) for a, z in ((38, 1.42),)] + [np.array((s * .088, .010, 1.512))]
            self.cord(p, .011, "apron dark", trunk_weights, 6, 4, .5, lambda q: from_axis(q) + (0, 0, max(q[2] - 1.46, 0) * 3))

    def flasks(self):
        """Two of glass at the belt behind, and the oil in them gives light."""
        for x, tall in ((-.012, 1.22), (-.128, 1.05)):
            q = np.array((x, .190, .720 + .04 * (x < -.1)))
            up, held = unit((-x * .3, -.12, 1)), hang(0)((-.1, 0, .90))
            held = {"pelvis": .55, **{n: w * .45 for n, w in held.items() if n != "pelvis"}}
            self.turned(q, up, [(0, .034), (.010, .050), (.055 * tall, .056), (.105 * tall, .052), (.125 * tall, .040), (.150 * tall, .020), (.180 * tall, .019), (.182 * tall, .025), (.205 * tall, .023)],
                        ["glow dark", "glow", "glow light", "glass", "glass", "glass", "wood light", "wood light"], held, 10)
            for h in (.030, .112):
                self.turned(q + up * h * tall, up, [(-.006, .050 if h > .1 else .056), (-.006, .0605 if h < .1 else .053), (.006, .0605 if h < .1 else .053), (.006, .050 if h > .1 else .056)], ["cord"] * 3, held, 10)
            top = self.on_trunk(180 - x * 420, 1.03)
            self.cord([q + up * .165 * tall, (q + up * .19 + top) / 2 + (0, .030, .02), top + (0, .024, 0)], .008, "cord", held, 4, 4)

    def scarf(self):
        """Twice around the neck, and one long end behind."""
        held = lambda p: {"spine_03": .60, "neck_01": .40}
        for r, d, z, lean, thick, tone in ((.128, .108, 1.500, .022, .040, "scarf"), (.104, .096, 1.546, -.024, .035, "scarf"), ):
            p = [(r * math.sin(a), .020 - d * math.cos(a) * (1.06 if math.cos(a) > 0 else 1), z + lean * math.sin(a) + .018 * math.sin(a * 2 + 1) - .012 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 13)]
            n, k = 18, 7
            line = through(p, [i / n for i in range(n)])
            rows = []
            for i, c in enumerate(line):
                out = unit(np.array(c) - (0, .02, c[2]))
                swell = 1 + .14 * math.sin(i * 2.4)
                rows.append((c, out * thick * .82 * swell, np.array((0, 0, thick * swell))))
            v, f = tube(rows, k, phase=.3)
            f += [((n - 1) * k + j, (n - 1) * k + (j + 1) % k, (j + 1) % k, j) for j in range(k)]
            self.f.add(v, f, ["scarf dark" if (i // k) % 6 == 4 else tone for i in range(len(f))], held)
        # the end, thrown over the left shoulder
        path = [(.085, .085, 1.545), (.105, .150, 1.490), (.124, .185, 1.36), (.158, .215, 1.18), (.186, .250, 1.00), (.235, .285, .82), (.262, .330, .70)]

        def place(s, t):
            p, q = through(path, (max(t - .02, 0), min(t + .02, 1)))
            side = unit(np.cross(unit(q - p), (.25, 1, 0)))
            w = .050 + .034 * smooth(0, .8, t)
            return through(path, (t,))[0] + side * s * w + np.array((0, .014 * math.cos(s * 2.6) + .010 * math.sin(t * 9) * s, 0))
        long_ = .96
        band = lambda a, b: [(-.07, a), (0, a), (.07, a), (.07, b), (0, b), (-.07, b)]
        fringe = [("scarf dark", band(.74, .775)), ("scarf dark", band(.81, .845)), ("glow", band(.885, .955))]
        low = lambda p: {"spine_03": smooth(1.10, 1.36, p[2]), "spine_01": (1 - smooth(1.10, 1.36, p[2])) * smooth(.74, 1.10, p[2]), "pelvis": 1 - smooth(.74, 1.10, p[2])}
        self.sheet(place, .14, long_, 2, 10, "scarf", "scarf dark", low, lambda p: np.array((0, 1.0, 0)), fringe, .012, rim="scarf dark")

    def legs(self):
        self.short_trousers(.40, .022, "trousers", "trousers dark", .02)
        x, y, w, d = self.leg_size(.42)
        # turned up
        self.shaft([(.452, .020), (.450, .034), (.398, .036), (.394, .012)], ["trousers dark"] * 3)
        self.bare_shins(.42, "skin", .085)
        self.sandals("skin", "cord", "wood light", .058, .036)


def character():
    body, skull = Firefly(TRUNK, arm=ARM), Skull(MAN)

    def glasses():
        spectacles(body.f, skull)

    def covered():
        under_hair(body.f, LOOSE)
    parts = (body.jacket, body.tail, body.apron, body.flasks, body.scarf, body.legs, body.neck)
    return assemble(body, parts, Hair(body.f, skull, (54, 46)), uncombed, shy(EYE) + eyes(EYE), (covered, glasses), lips=mouth(.026, .003, .122, .002))


make("hotaru", COLOURS, character)