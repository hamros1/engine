"""The living weapon (melee), ours, modelled wholly by these scripts: no picture, no model of others but the skeleton it moves with.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P apps/cook/bodies/living_weapon.py -- \
        --skeleton local/import/UAL1_Standard.glb --glb apps/cook/bodies/living_weapon.glb

To look at it: --pictures DIR [--more local/import/UAL2_Standard.glb] [--only NAME,...]"""
import math
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from figure import arm_weights, bent, flat
from hair import Hair
from head import EYE, Skull, eyes
from kit import curve, lock, smooth, stroke
from living_parts import Kin
from person import assemble, make

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "FFE3D2+", "skin shade": "D59DB0+", "skin line": "7A3B4C", "line": "120C1C", "white": "FFFFFF+", "white shade": "BDB0D6+", "brow": "2A1230",
    "iris dark": "1C2A12", "iris": "93BF2A*", "iris light": "E6F27A*", "hair": "632C55", "hair dark": "2A1230", "hair light": "E0455F",
    "suit": "3A3150", "trousers": "575C7C", "strap": "8C4A46", "boot": "332B47", "glove": "3A3150", "cloth": "5A1830",
    "flesh": "9A1C30", "flesh light": "E0455F", "flesh dark": "5E162C",
    "outfit": "E0E6C7"}


class Melee(Kin):
    def trunk(self):
        shapes = self.vest() + self.ribs()
        # what lives in the lower back creeps around the waist, further on the right
        for way in (((176, 1.12), (150, 1.155), (122, 1.135), (95, 1.175), (72, 1.155)), ((174, 1.08), (145, 1.085), (118, 1.060), (90, 1.085)),
                    ((-176, 1.14), (-150, 1.175), (-120, 1.150), (-92, 1.200), (-64, 1.165), (-38, 1.190), (-22, 1.150)),
                    ((-174, 1.09), (-146, 1.095), (-115, 1.070), (-84, 1.115), (-55, 1.085), (-30, 1.105)), ((-172, 1.16), (-150, 1.215), (-126, 1.200), (-108, 1.250))):
            shapes.append(("flesh", stroke(flat(way), lambda t: .024 * (1 - t) ** .8 + .001)))
        shapes.append(("strap", bent([(-180, 1.005), (180, 1.005), (180, 1.036), (-180, 1.036)])))
        shapes.append(("trousers", bent([(-180, .872), (180, .872), (180, 1.005), (-180, 1.005)])))
        self.skin(shapes)

    def arms(self):
        # the left arm is bare above the growth, the right one is taken up to the shoulder
        self.sleeve(self.arm_rows(), ["outfit"] * 2 + ["suit"] * 3 + ["skin"] * 3 + ["flesh dark"] * 7, (1,), {4: .020, 7: .018})
        self.sleeve(self.arm_rows(), ["outfit"] * 2 + ["suit"] * 2 + ["flesh dark"] * 11, (-1,), {3: .022})

    def clothes(self):
        self.collar()
        self.knees(far=.006)
        # half a coat: three panels at the left hip, which go with the leg
        ts = (0, .2, .45, .7, .88, 1)
        for a, width, end, turn in ((38, .052, .60, 6), (82, .060, .50, 4), (128, .056, .56, -4)):
            p = [self.on_trunk(a, 1.030) * (1.02, 1.02, 1)]
            for z, far in ((.95, 1.12), (.80, 1.24), (end, 1.42)):
                q = self.on_trunk(a + turn * (1.03 - z), max(z, .90))
                p.append(np.array((q[0] * far, q[1] * far, z)))
            v, f = lock(p, width, .010, lambda q: np.array((q[0], q[1], 0)), ts, peak=.55, root=.80, tip=.8, flat=1.5, dent=.2)
            self.f.add(v, f, "cloth", lambda q: {"pelvis": 1 - smooth(1.0, .84, q[2]) * .92, "thigh_l": smooth(1.0, .84, q[2]) * .92})
        # plates of bone over the left shoulder
        ts = (0, .25, .5, .75, 1)
        for x, far, lift, width in ((.225, .345, .006, .046), (.180, .300, .014, .054), (.130, .245, .022, .056)):
            p = [(x - .03, .048, 1.488 + lift), (x + .015, .055, 1.503 + lift), ((x + far) / 2 + .02, .062, 1.498 + lift), (far, .066, 1.500 + lift)]
            v, f = lock(p, width, .014, lambda q: np.array((0, 0, 1.0)), ts, peak=.35, root=.75, tip=.8, flat=7, dent=-.35)
            self.f.add(v, f, "outfit", lambda q: {"clavicle_l": 1 - smooth(.10, .20, q[0]), "upperarm_l": smooth(.10, .20, q[0])})

    def growths(self):
        """What is alive."""
        ts = (0, .15, .32, .5, .68, .85, 1)
        # strands that wind around the forearm, from behind the elbow to the back of the hand
        for i, (start, end, way, width) in enumerate(((.415, .775, .9, .022), (.430, .735, 1.1, .020), (.420, .755, 1.0, .022), (.435, .725, 1.1, .020))):
            self.winding(start, end, 2 * math.pi * i / 4, way / 2, width, "flesh light" if i == 2 else "flesh", (1, -1), .007, .013, (0, .25, .5, .75, 1), ts, root=.45, flat=9)
        # and on the right one, up to the shoulder
        for i, (start, end, way) in enumerate(((.175, .47, .8), (.20, .45, 1.0), (.185, .46, .9))):
            self.winding(start, end, .6 + math.pi * 2 / 3 * i, way / 2, .023, "flesh light" if i == 1 else "flesh", (-1,), .006, .014, (0, .33, .66, 1), ts, peak=.35, root=.2)
        # spurs of bone behind the elbows, two more on the right shoulder
        for x, y, end, width, sides in ((.455, .092, (.405, .185, 1.452), .015, (1, -1)), (.495, .094, (.462, .160, 1.450), .012, (1, -1)), (.235, .100, (.215, .185, 1.500), .016, (-1,)),
                                        (.285, .098, (.270, .160, 1.490), .013, (-1,))):
            v, f = lock([(x, y - .015, 1.4408), ((x * 2 + end[0]) / 3, (y + end[1]) / 2, 1.445), end], width, width, lambda p: np.array((0, 0, 1.0)), (0, .35, .7, 1), peak=.1, root=1, tip=.9, dent=1)
            self.both(v, f, "outfit", arm_weights, sides=sides)
        # a ridge along the spine, larger towards the waist where it lives
        self.ridge(((1.40, .026, .011), (1.33, .034, .013), (1.26, .042, .015), (1.19, .050, .017), (1.12, .056, .019)))
        # four arms of it hang from the lower back
        for x, side, down, long_ in ((.018, .075, 1.0, .29), (.040, .150, .9, .24)):
            for s in (1, -1):
                y = self.on_trunk(180, 1.07)[1]
                p = [(s * x, y - .025, 1.085), (s * (x + side * .35), y + .055, 1.105), (s * (x + side * .8), y + .095, 1.105 - long_ * .35), (s * (x + side), y + .070, 1.105 - long_ * .75),
                     (s * (x + side * .7), y + .115, 1.105 - long_ * down)]
                v, f = lock(p, .021 if x < .03 else .018, .020, lambda q: np.array((0, 1.0, .4)), ts, peak=.15, root=.9, tip=.75, dent=.9)
                self.f.add(v, f, "flesh", {"pelvis": .5, "spine_01": .5})


def wild(h):
    """Asymmetrical: a sweep hides the right eye, a mane thrown to the right, short at the left."""
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 0), (92, -4), (108, -20), (130, -34), (180, -38)]))
    # the mane, down to the shoulders
    for az, m, t, w in ((172, (.10, .54, .12), (.05, .64, -.30), .19), (-160, (-.24, .54, .08), (-.40, .58, -.42), .20), (140, (.30, .44, .18), (.36, .56, -.06), .16),
                        (-128, (-.44, .34, .12), (-.68, .38, -.26), .20), (-102, (-.50, .12, .14), (-.76, .04, -.06), .16)):
        h.add([(az, 66, .02), (az, 35, .11), ("p", *m), ("p", *t)], w, .085, tip=.85)
    for az, el, n, w, lean in ((172, 14, .42, .20, (-.1, .5, -.1)), (-140, 12, .50, .21, (-.4, .4, -.1)), (-100, 14, .44, .20, (-.6, .1, -.1)), (130, 16, .32, .17, (.1, .4, .0)),
                               (-165, 44, .48, .21, (-.4, .4, .2)), (-118, 40, .52, .21, (-.6, .2, .15)), (-95, 60, .40, .19, (-.6, .1, .3)), (145, 46, .34, .19, (.0, .4, .2)),
                               (-160, 74, .40, .20, (-.4, .4, .3)), (100, 58, .26, .17, (.1, .4, .3))):
        h.spike(az, el, n, w, lean)
    # the short side, swept back over the ear
    for az, el, w in ((62, 30, .10), (74, 14, .10), (90, 6, .10)):
        h.add([(az * .7, 60, .02), (az, 38, .08), (az + 18, el, .09), (az + 44, el - 16, .14)], w)
    # falls the other way from the parting
    h.add([(36, 58, .02), (48, 42, .11), (60, 20, .10), (64, -16, .06)], .085, shadow=True)
    h.add([(34, 52, .02), (36, 42, .11), (46, 26, .11), (52, 2, .08)], .075, shadow=True)
    h.add([(30, 60, .02), (12, 48, .11), (18, 30, .115), (34, 8, .085)], .085, shadow=True)
    # the great sweep
    h.add([(38, 46, .01), (14, 50, .10), (-12, 36, .13), (-19, 6, .075), ("p", -.105, -.425, .35), ("p", -.145, -.42, .14), ("p", -.13, -.40, -.08)], .17, shadow=(.42, .70), peak=.5, tip=.8)
    h.add([(38, 58, .02), (0, 58, .13), (-36, 38, .15), (-42, 4, .12), ("p", -.255, -.41, .16), ("p", -.20, -.42, -.18)], .16, peak=.5, tip=.8)
    h.add([(36, 70, .02), (-40, 64, .15), (-66, 34, .16), (-66, 0, .14), ("p", -.43, -.20, .06), ("p", -.42, -.30, -.32)], .16, peak=.5, tip=.8)
    # one that will not lie down
    h.add([(40, 66, .02), (22, 68, .20), (2, 62, .34)], .05, tip=1.1, shine=False)


def character():
    body = Melee()
    parts = (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.growths, body.neck)
    return assemble(body, parts, Hair(body.f, Skull(), (50, 43)), wild, eyes(EYE))


make("living_weapon", COLOURS, character)
