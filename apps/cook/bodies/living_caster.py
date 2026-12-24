"""What the living weapon who casts wears and has grown: crystal on the right arm, on the back and at the temple."""
import math

import numpy as np

from figure import bent, flat
from head import put
from kit import curve, smooth, stroke
from living_parts import Kin

BACK = {"spine_03": 1}
# where each blade of the crest stands on the back, how far its point is from there, its width. The right is grown over, the left has begun
CREST = [((-.030, 1.415), (-.13, .17, .47), .040, False), ((-.062, 1.400), (-.33, .20, .43), .050, False), ((-.088, 1.365), (-.47, .22, .22), .048, False),
         ((-.092, 1.320), (-.42, .20, .00), .040, True), ((.040, 1.395), (.15, .16, .29), .036, False), ((.070, 1.350), (.22, .13, .10), .030, True)]
# along the arm, around it, length, how far the point lifts, width
SHARDS = [(.700, 25, .33, .085, .026), (.670, 80, .27, .070, .026), (.620, 45, .42, .190, .036), (.640, -25, .32, .120, .028), (.560, 5, .36, .200, .034),
          (.590, 110, .27, .110, .028), (.650, 150, .17, .040, .022), (.610, -75, .20, .050, .022), (.530, 70, .26, .160, .028)]


class Caster(Kin):
    def trunk(self):
        shapes = self.vest() + self.ribs()
        # torn open around the right shoulder: skin, and flesh that creeps over it
        torn = [(-60, 1.512), (-50, 1.470), (-56, 1.440), (-47, 1.405), (-58, 1.375), (-52, 1.325), (-72, 1.350), (-88, 1.300), (-104, 1.345), (-126, 1.290), (-134, 1.345),
                (-158, 1.330), (-146, 1.390), (-166, 1.430), (-140, 1.455), (-140, 1.512), (-100, 1.520)]
        shapes.append(("suit", bent([(-90 + (a + 90) * 1.13, 1.42 + (z - 1.42) * 1.10) for a, z in torn])))
        shapes.append(("skin", bent(torn)))
        for way in (((-176, 1.36), (-150, 1.375), (-128, 1.355), (-100, 1.360), (-74, 1.335)), ((-178, 1.42), (-155, 1.425), (-135, 1.415), (-121, 1.430)),
                    ((-176, 1.30), (-148, 1.305), (-120, 1.270), (-90, 1.255), (-62, 1.215)), ((-176, 1.22), (-150, 1.225), (-126, 1.180), (-100, 1.170), (-70, 1.120)),
                    ((176, 1.34), (150, 1.350), (128, 1.320), (112, 1.330)), ((176, 1.25), (152, 1.250), (130, 1.215))):
            shapes.append(("flesh", stroke(flat(way), lambda t: .030 * (1 - t) ** .8 + .001)))
        shapes.append(("trousers", bent([(-180, .872), (180, .872), (180, 1.005), (-180, 1.005)])))
        shapes.append(("strap", bent([(-180, 1.005), (180, 1.005), (180, 1.040), (-180, 1.040)])))
        self.skin(shapes)

    def arms(self):
        self.sleeve(self.arm_rows(), ["outfit"] * 2 + ["suit"] * 10 + ["glove"] * 3, (1,), {11: .014})
        self.sleeve(self.arm_rows(), ["skin"] + ["suit"] * 2 + ["skin"] * 3 + ["flesh dark"] * 9, (-1,), {2: .016, 5: .022})

    def crest(self):
        for (x, z), go, width, broken in CREST:
            way = 180 - math.copysign(math.degrees(math.asin(min(abs(x) / self.trunk_size(z)[0], 1))), x)
            a = self.on_trunk(way, z) - (0, .030, 0)
            self.crystal(a, a + go, width, BACK, (0, 1, .15), broken=broken)
            # flesh climbs a little way up on it
            a = a + (0, .026, 0)
            for s in (-1, 1):
                root = self.on_trunk(180 + (way - 180) * .3, z - .075 - .02 * s) - (0, .008, 0)
                up = a + np.array(go) * .30 + np.array((s * width * .5, .018, 0))
                self.vine([root, (root + a) / 2 + (s * .012, .024, 0), a + np.array(go) * .10 + (s * width * .7, .020, 0), up], .017, BACK, "flesh light" if s > 0 else "flesh",
                          out=lambda p: np.array((0, 1.0, .1)), steps=(0, .3, .6, .85, 1))
        self.ridge(((1.25, .040, .015), (1.18, .048, .017), (1.11, .054, .019)))

    def shards(self):
        for i, (first, turns, colour) in enumerate(((0, .55, "flesh"), (1.6, .5, "flesh light"), (3.1, .55, "flesh"), (4.7, .5, "flesh"))):
            self.winding(.36 + .02 * (i % 2), .745 - .02 * (i % 2), first, turns, .024, colour, (-1,))
        self.winding(.20, .43, .5, .5, .020, "flesh", (-1,), .006)
        self.winding(.17, .40, 3.4, .45, .018, "flesh light", (-1,), .006)
        for x, turn, length, lift, width in SHARDS:
            t = math.radians(turn)
            a, out = self.on_arm(x, t, -.012), np.array((0, math.cos(t), math.sin(t)))
            self.crystal(a, a + out * lift + (-math.sqrt(length ** 2 - lift ** 2), 0, 0), width, {"lowerarm_l": 1}, out, (-1,))

    def temple(self):
        for (x, y, z), go, width in (((-.300, -.20, .62), (-.13, -.13, .27), .050), ((-.335, -.13, .56), (-.27, -.10, .16), .054), ((-.315, -.15, .47), (-.19, -.09, .00), .038),
                                     ((-.33, -.06, .66), (-.24, .04, .34), .052)):
            a = np.array((x, y, z))
            self.crystal(put(a), put(a + go), width * .268, {"Head": 1}, (-1, -.4, 0), thick=.7)

    def coat(self):
        """Two long narrow tails behind, each with its leg. The left one is longer."""
        for side, first, low in ((1, 108, .20), (-1, 126, .40)):
            self.tail(side, first, low)

    def tail(self, side, first, low):
        def place(u, t):
            a = first + (180 - first) * u
            hem = low + .34 * abs(u - .45) ** 1.2 * 1.6
            z = 1.045 + (hem - 1.045) * t
            q = self.on_trunk(a, max(z, .90))
            away = 1.04 + .27 * smooth(1.045, .93, z) + .55 * smooth(.95, .30, z)
            slim = 1 - .34 * smooth(.95, .30, z)
            return q[0] * min(away, 1.1) * slim + (.012 * smooth(.8, .3, z)), q[1] * away + .02 * math.cos(u * 9) * t, z

        def held(p):
            hip, knee = smooth(1.0, .80, p[2]) * .85, smooth(.60, .36, p[2]) * .45
            return {"pelvis": 1 - hip, "thigh_l": hip - knee * hip, "calf_l": knee * hip}
        self.sheet(place, 6, 8, "cloth", "cloth dark", held, sides=(side,))

    def clothes(self):
        self.collar()
        self.knees(2.6)
        # the left arm carries only bone: a guard that ends in a spur behind the elbow
        p = [self.on_arm(x, .9, lift) for x, lift in ((.715, .004), (.62, .010), (.52, .014))] + [self.on_arm(.43, .5, .075)]
        self.petal(p, .034, np.array((0, .6, .8)), {"lowerarm_l": 1}, 4, "outfit", "outfit", steps=(0, .2, .45, .7, .88, 1))
        self.coat()
        # a clasp of bone holds the tails on each side
        for s, drop, turn in ((1, .15, 104), (-1, .19, 122)):
            a = self.on_trunk(turn, 1.045) * (1.05, 1, 1)
            self.crystal_plate(a, drop, s)

    def crystal_plate(self, a, drop, side):
        self.petal([a + (0, 0, .012), a + (.014, .002, -drop * .3), a + (.018, .004, -drop * .7), a + (.020, .006, -drop)], .044, np.array((1.0, 0, 0)), {"pelvis": .75, "thigh_l": .25},
                   -3, "outfit", "outfit", sides=(side,))


def tied(h):
    """Straight, tied high behind. Dark at the roots, all of it runs back to one knot."""
    h.cap(curve([(0, 40), (40, 37), (62, 18), (80, 8), (100, 2), (130, -20), (180, -28)]), crown=.070)
    knot = ("p", 0, .43, .93)
    for az, lo, w in ((20, 42, .13), (-20, 42, .13), (48, 34, .13), (-48, 34, .13), (76, 12, .13), (-76, 12, .13), (104, 0, .15), (-104, 0, .15), (134, -20, .16), (-134, -20, .16), (166, -28, .15),
                      (-166, -28, .15)):
        mid = 66 if abs(az) < 60 else 44 if abs(az) < 110 else 18
        h.add([(az, lo, .012), (az * 1.10, (lo + mid) / 2, .075), (az * 1.2, mid, .085), knot], w * 1.12, .045, roots=2 if abs(az) < 90 else 1, root=.75, peak=.35, tip=.5)
    # the tail, thrown up at the knot, then down to the shoulder blades
    for x, up, far, end, w in ((0, 1.10, .86, -.86, .17), (.13, 1.06, .80, -.66, .15), (-.13, 1.06, .82, -.74, .15), (.07, 1.00, .70, -.50, .15), (-.08, 1.00, .70, -.58, .15), (.21, .98, .74, -.30, .11),
                               (-.21, .98, .74, -.38, .11)):
        h.add([("p", x * .3, .40, .92), ("p", x * .7, .60, up), ("p", x, far, .84), ("p", x * 1.15, far + .06, .35), ("p", x * 1.1, far + .02, -.15), ("p", x * .8, far - .04, end)], w, .06,
              root=.45, peak=.4, tip=.7)
    # the fringe: swept to the left, one long lock on each side of the face
    h.add([(-6, 60, .03), (-16, 46, .10), (-26, 26, .085), (-31, 6, .055)], .080, .035, shadow=True)
    h.add([(-2, 62, .03), (-4, 46, .11), (-9, 24, .095), (-8, -1, .060)], .085, .035, shadow=True)
    h.add([(4, 62, .03), (12, 46, .115), (13, 26, .10), (6, 7, .060)], .080, .035, shadow=True)
    h.add([(6, 62, .03), (24, 46, .11), (31, 26, .10), (33, 2, .065)], .090, .035, shadow=True)
    h.add([(10, 64, .03), (40, 46, .11), (50, 24, .10), (52, -8, .070)], .090, .035, shadow=True)
    h.add([(14, 64, .03), (58, 44, .10), (68, 14, .09), ("p", .375, -.16, .20), ("p", .36, -.20, -.12), ("p", .31, -.22, -.42)], .095, .035, tip=.75)
    h.add([(-10, 64, .03), (-38, 48, .10), (-45, 26, .085), (-48, 0, .06)], .080, .035, shadow=True, tip=.75)
