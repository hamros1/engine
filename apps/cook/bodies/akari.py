"""Akari of Tomoshibi, who keeps the lanterns by the gate and greets whoever comes. Ours: modelled wholly by these scripts, no picture, no model of others but the skeleton.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P akari.py -- --skeleton UAL1_Standard.glb --glb akari.glb

To look at it: --pictures DIR [--more UAL2_Standard.glb] [--only NAME,...]"""
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from figure import arm_weights
from head import Skull, eyes, mouth
from kit import curve, unit
from person import assemble, make
from village_heads import bushy_tail, freckles, Hair, LINE, smile, under_hair
from village_parts import VILLAGE, Villager, from_axis, hang, hem, on_back, sign, trunk_weights

COLOURS = {**VILLAGE,
    "skin": "FFDDC2+", "skin shade": "D9957F+", "skin line": "7D3A32", "brow": "5A2A1C", "freckle": "C9775A", "mouth": "8E2B37",
    "iris dark": "7A3208", "iris": "F09A1C", "iris light": "FFE07A*", "hair": "8A4526", "hair dark": "4E2218", "hair light": "D9824A",
    "coat": "34479E", "coat dark": "1E2A66", "shirt": "3D3260", "trousers": "3A3552", "trousers dark": "25213A", "cord": "FF7A1C"}
TRUNK = [(.872, .158, .086, .106, .006), (.92, .160, .086, .108, .006), (.97, .148, .082, .097, .008), (1.02, .130, .076, .083, .010), (1.07, .120, .073, .076, .012),
         (1.12, .119, .075, .075, .014), (1.18, .124, .082, .078, .016), (1.25, .133, .094, .082, .018), (1.32, .142, .101, .086, .022), (1.372, .149, .096, .088, .027),
         (1.432, .149, .080, .084, .036), (1.461, .137, .066, .075, .038), (1.490, .103, .053, .063, .036), (1.512, .064, .045, .051, .028), (1.535, .041, .037, .041, .020)]
EYE = dict(x=.170, z=.414, half=.114, up=.090, down=.076, tilt=.010, iris=.069, tall=1.28, lash=.030, brow=.016, brow_z=.172, brow_tilt=.0)
SLEEVE = curve([(.165, .002), (.22, .010), (.29, .028), (.345, .036), (.40, .036)])


class Keeper(Villager):
    def coat(self):
        f, b = self.on_front, self.on_back
        line = [(.036, 1.515), (.050, 1.46), (.058, 1.38), (.054, 1.28), (.044, 1.16), (.034, 1.035)]
        shapes = [("trousers", [f(x, z) for x, z in ((-.075, .872), (.075, .872), (.060, 1.03), (-.060, 1.03))]),
                  ("shirt", [f(x, z) for x, z in line] + [f(-x, z) for x, z in line[::-1]])]
        shapes.append(("skin", [f(-.034, 1.515), f(-.030, 1.47), f(0, 1.425), f(.030, 1.47), f(.034, 1.515)]))
        shapes.append(("coat dark", [f(x, z) for x, z in ((-.034, 1.045), (.034, 1.045), (.040, 1.115), (-.040, 1.115))]))
        shapes += self.collar_bands(line, .034, "coat dark", "glow", .009)
        shapes += sign(lambda x, y: b(x - .006, 1.200 + y), .100)
        self.skin(shapes, "coat", 120)
        # the sleeves are tied up above the elbow, where they bunch
        rows = [(x, *(self.arm_size(x) + SLEEVE(x))) for x in (.168, .195, .235, .29, .345, .375)]
        rows += [(.372, *(self.arm_size(.37) + .003))] + self.arm_rows((.415, .444, .466, .50, .60, .74))
        self.sleeve(rows, ["coat"] * 5 + ["glow"] + ["coat dark"] + ["skin"] * 6, outer=6 + 7)
        self.hands("skin")
        self.bandage(lambda x: (x, .066, 1.4408), lambda x: self.arm_size(min(x, .745)), .655, .75, 3, 0, arm_weights)

    def flaps(self):
        """The coat below its belt, open in front and at the sides."""
        band = lambda wide, long_: [("glow", hem(wide, long_ - .036, long_ - .012))]
        front = lambda s: .815
        for side in (1, -1):
            self.hanging(side * 47, 33, 1.045, front, .42, "coat", "coat dark", hang(.03), band, .021, 6, 4, waves=5)
        self.hanging(180, 78, 1.045, lambda s: .785 + .02 * s * s, .46, "coat", "coat dark", hang(.08), band, .012, 12, 3, waves=6)

    def belt(self):
        self.sash(1.012, 1.052, .017, "cord", 1)
        p = self.on_trunk(-24, 1.03)
        self.knot(p + unit(from_axis(p)) * .018, from_axis(p), {"pelvis": .8, "spine_01": .2}, .050)

    def ties(self):
        """The cord that holds the sleeves: round both shoulders, crossed over the back."""
        cross = self.on_trunk(180, 1.392) + (0, .012, 0)
        for s in (1, -1):
            p = [cross]
            for a, z, off in ((152, 1.44, .010), (133, 1.482, .012)):
                q = self.on_trunk(s * a, z)
                p.append(q + unit(from_axis(q)) * off)
            p += [np.array((s * .122, .030, 1.514)), np.array((s * .128, -.028, 1.470))]
            for a, z, off in ((57, 1.40, .010), (66, 1.352, .010), (90, 1.335, .010), (118, 1.340, .010), (150, 1.362, .010)):
                q = self.on_trunk(s * a, z)
                p.append(q + unit(from_axis(q)) * off)
            self.cord(p + [cross], .0125, "cord", trunk_weights, 20, 4, .7, lambda q: from_axis(q) + (0, 0, max(q[2] - 1.47, 0) * 6))
        self.knot(cross + (0, .008, 0), (0, 1, 0), trunk_weights, .052, 1.5)

    def pole(self):
        """Stiff on her back, with the light above her shoulder."""
        a, b = np.array((.045, .165, .90)), np.array((.365, .205, 1.985))
        self.cord([a, a + (b - a) * .5, b], .0125, "wood light", on_back, 2, 6)
        away = np.array((0, 1.0, 0))
        for t in (.20, .47):
            p = a + (b - a) * t
            self.cord([p - (b - a) * .013, p, p + (b - a) * .013], .0195, "cord", on_back, 2, 6)
        top = b - (b - a) * .02
        hook = top + (.075, .010, -.028)
        self.cord([top, top + (.045, .004, .012), hook], .008, "wood", on_back, 4, 5)
        lamp = hook + (0, 0, -.165)
        self.cord([hook, lamp + (0, 0, .10)], .005, "cord", on_back, 2, 4)
        self.lantern(lamp, .118, on_back)
        self.cord([lamp - (0, 0, .115), lamp - (.004, 0, .160), lamp - (-.004, 0, .215)], .013, "cord", on_back, 3, 5, .8, lambda q: away)

    def legs(self):
        self.short_trousers(.47, .046, "trousers", "trousers dark", .04, .012)
        self.shaft([(.490, .014), (.488, .022), (.462, .022), (.460, .012)], ["cord"] * 3)
        self.bare_shins(.47, "skin", .375)
        self.shins(.395, .085, 6)
        self.sandals("paper", "cord")


def character():
    body = Keeper(TRUNK)

    def covered():
        under_hair(body.f, LINE)
    parts = (body.coat, body.flaps, body.belt, body.ties, body.pole, body.legs, body.neck)
    face = freckles() + smile(.066, .140, .046) + eyes(EYE)
    return assemble(body, parts, Hair(body.f, Skull(), (50, 42)), bushy_tail, face, (covered,), lips=mouth(.070, .013, .140))


make("akari", COLOURS, character)