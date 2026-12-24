"""What the living weapon who heals wears and has grown: a mantle of petals, vines, blossoms, and a long robe that ends in roots."""
import math

import numpy as np

from figure import ARM_AT, arm_weights, bent, flat, spine
from head import put
from kit import curve, folded, smooth, stroke, tube
from living_parts import Kin

HEM = (.36, .20, .33, .15, .30, .19, .36, .13, .27, .17, .34, .15, .31)       # how low the robe reaches, from its front edge to the middle of the back


def mantle_weights(p):
    """A mantle rests on the back and follows the shoulder half of the way."""
    s = "_l" if p[0] >= 0 else "_r"
    out = smooth(.05, .16, abs(p[0]))
    arm = smooth(.15, .27, abs(p[0])) * .60
    return {"spine_03": 1 - out * .8, "clavicle" + s: out * .8 * (1 - arm), "upperarm" + s: out * .8 * arm}


class Healer(Kin):
    def trunk(self):
        low = [(-70, 1.27), (-48, 1.235), (-30, 1.300), (-14, 1.225), (0, 1.285), (14, 1.225), (30, 1.300), (48, 1.235), (70, 1.27)]
        shapes = [("outfit", bent(low + [(70, 1.535), (-70, 1.535)]))]
        shapes += self.ribs()
        shapes.append(("trousers", bent([(-40, .872), (40, .872), (40, 1.03), (-40, 1.03)])))
        # the robe: all round but for the front
        edge = [(46, 1.52), (50, 1.42), (42, 1.32), (32, 1.22), (27, 1.12), (27, 1.03), (30, .872)]
        shapes.append(("cloth", bent(edge + [(180, .872), (180, 1.535), (46, 1.535)])))
        shapes.append(("cloth", bent([(-a, z) for a, z in edge] + [(-180, .872), (-180, 1.535), (-46, 1.535)])))
        # dark flesh under the mantle, so that its petals stand out
        yoke = [(100 + 16 * i, 1.300 - .055 * (i % 2) - .014 * i) for i in range(6)]
        yoke = [(a, z) for a, z in yoke if a < 180] + [(180, 1.210), (180, 1.52), (125, 1.52), (122, 1.37), (100, 1.36)]
        shapes += [("flesh dark", bent([(s * a, z) for a, z in yoke])) for s in (1, -1)]
        for s in (1, -1):
            shapes.append(("flesh", stroke(flat([(s * a, z) for a, z in edge]), lambda t: .011)))
        shapes.append(("strap", bent([(-180, 1.030), (180, 1.030), (180, 1.085), (-180, 1.085)])))
        self.skin(shapes)

    def arms(self):
        self.sleeve(self.arm_rows(), ["cloth"] * 3 + ["skin"] * 3 + ["flesh dark"] * 9, (1,), {2: .02})
        self.sleeve(self.arm_rows(), ["cloth"] * 3 + ["skin"] * 12, (-1,))

    def hands(self):
        super().hands(1)

    def boots(self):
        """Wrappings of linen, and bare toes."""
        super().boots("wrap", toe="skin")

    # -------------------------------------------------------------- clothes
    def robe(self):
        """Open in front and behind, each half with its leg. Roots run down over it."""
        def place(u, t):
            i = min(int(u * 12), 11)
            hem = HEM[i] + (HEM[i + 1] - HEM[i]) * (u * 12 - i)
            z = 1.055 + (hem - 1.055) * t
            fall = smooth(1.06, .15, z)
            a = math.radians(27 + 14 * fall + (153 - 14 * fall) * u)
            w, front, back, y = self.trunk_size(max(z, .90))
            fold = 1 + .05 * fall * math.cos(u * 12 * math.pi)
            deep = (front if math.cos(a) > 0 else back) + .010 + .115 * fall
            return (w + .010 + .105 * fall) * math.sin(a) * fold, y - deep * math.cos(a) * fold, z

        def held(p):
            hip, knee = smooth(1.03, .80, p[2]) * .92, smooth(.62, .40, p[2]) * .72
            return {"pelvis": 1 - hip, "thigh_l": hip * (1 - knee), "calf_l": hip * knee}
        self.sheet(place, 12, 7, lambda t: "cloth" if t < .84 else "flesh dark", "cloth dark", held, .012, (1, -1))
        for side, us, end, width in ((1, (.96, .90, .80, .84, .74), .86, .026), (1, (.93, .74, .60, .62, .52), .62, .020), (-1, (.96, .88, .92, .80, .84), .74, .024), (-1, (.94, .72, .66, .54, .56), .48, .018)):
            p = [np.array(place(u, end * i / 4)) + (np.array(place(u, end * i / 4)) - (0, 0, place(u, end * i / 4)[2])) * .03 for i, u in enumerate(us)]
            self.vine(p, width, held, "flesh", (side,), lambda q: np.array((q[0], q[1], 0)), (0, .17, .34, .5, .67, .84, 1))

    def wide_sleeve(self):
        """The right sleeve is whole and wide. The left one is gone where the vines run."""
        rows, k = [], 12
        for x, more, drop in ((.20, .008, 0), (.27, .016, .004), (.36, .028, .016), (.45, .042, .034), (.54, .058, .056), (.535, .042, .050), (.45, .024, .028), (.37, .012, .012)):
            (deep, tall), (y, z) = self.arm_size(x), ARM_AT(x)
            rows.append(((x, y + drop * .4, z - drop), (0, deep + more, 0), (0, 0, tall + more + drop * .6)))
        v, f = tube(rows, k)
        colours = ["cloth"] * (3 * k) + ["flesh"] * k + ["cloth dark"] * (3 * k)
        self.both(v, f, colours, arm_weights, folded(v, f, 4 * k, lambda p: p - (p[0], *ARM_AT(p[0]))), sides=(-1,))

    def clasps(self):
        for z, a in ((1.215, 33), (1.150, 30)):
            for s in (1, -1):
                p = [self.on_trunk(b, z + dz) * (1.02, 1, 1) - (0, .008, 0) for b, dz in ((a + 14, .012), (a, .004), (a * .4, -.004), (-4, -.010 * s))]
                self.petal([q * (s, 1, 1) for q in p], .020, np.array((0, -1.0, 0)), spine(z), -6, "outfit", "outfit")

    def mantle(self):
        """Three layers of petals from the collar out over the shoulders, longest behind and at the sides."""
        for layer, (many, reach, lift) in enumerate(((13, 1.0, .000), (10, .72, .016), (6, .42, .030))):
            for i in range(many):
                a = 180 + (-132 + 264 * i / (many - 1))
                way = math.radians(a)
                side, back = abs(math.sin(way)), max(-math.cos(way), 0)
                far = reach * (.09 + .125 * side ** 2 + .095 * back)
                drop = reach * (.035 + .270 * back ** 1.3 + .055 * (1 - side) * (back == 0))
                go = np.array((math.sin(way), -math.cos(way), 0))
                a0 = np.array((0, .026, 1.500 + lift)) + go * (.062, .050, 0)
                p = [a0, a0 + go * far * .45 + (0, 0, .012 - drop * .10), a0 + go * far * .85 - (0, 0, drop * .45), a0 + go * (far * 1.05 + .02 * side) - (0, 0, drop + .010)]
                # behind they lie along the back
                lie = smooth(.15, .60, back)
                for n, (deep, off) in enumerate(((.0, .010), (.30, .030), (.70, .036), (1.0, .026))):
                    z = 1.500 - deep * .27 * reach
                    p[n] = p[n] * (1 - lie) + (self.on_trunk(a, z) + go * (off + lift * .8) + np.array((0, 0, lift * (1 - deep)))) * lie
                self.petal(p, .034 + .030 * reach * max(back, side), go * (.5 + lie) + np.array((0, 0, 1.0 - .7 * lie)), mantle_weights, -4, "petal" if layer != 1 else "outfit", "outfit", foot=.80)

    def clothes(self):
        self.collar()
        self.knees()
        self.robe()
        self.wide_sleeve()
        self.clasps()
        self.mantle()

    # -------------------------------------------------------------- what has flowered
    def vines(self):
        back = lambda p: {"spine_01": smooth(1.25, 1.08, p[2]), "spine_03": 1 - smooth(1.25, 1.08, p[2])}
        # up along the spine, twisted, then parting over the shoulders
        for s, x, w in ((1, .030, .030), (-1, .030, .028), (1, .072, .022), (-1, .070, .022)):
            p = [(s * x * .8, .105, 1.06), (-s * x * .5, .125, 1.16), (s * x * 1.2, .185, 1.27), (s * (x + .055), .225, 1.40), (s * (x + .075), .130, 1.540), (s * (x + .070), .020, 1.545),
                 (s * (x + .060), -.055, 1.500), (s * (x + .035), -.085, 1.42)]
            self.vine(p, w, lambda q: mantle_weights(q) if q[2] > 1.44 else back(q), "flesh light" if x > .05 else "flesh")
        # down the left arm to the hand
        for i, (first, turns, colour, w) in enumerate(((.3, 1.1, "flesh", .034), (2.4, 1.0, "flesh light", .026), (4.4, 1.1, "flesh", .032))):
            self.winding(.20, .76 - .03 * i, first, turns, w, colour, lift=.012, thick=.022)
        # from the hip around the waist
        self.vine([(-.02, .112, 1.05), (.075, .110, 1.075), (.142, .040, 1.050), (.140, -.050, 1.020), (.080, -.100, .985), (.060, -.115, .90)], .026, {"pelvis": 1}, "flesh")

    def flowers(self):
        self.blossom((.185, -.010, 1.550), (.55, -.60, .80), .125, {"clavicle_l": .85, "upperarm_l": .15}, 7, .3)
        self.blossom((-.01, .225, 1.345), (-.05, 1, .30), .135, {"spine_03": 1}, 7, .1)
        self.blossom((.165, -.030, 1.010), (1, -.45, .1), .095, {"pelvis": .9, "thigh_l": .1}, 6, .5, (0, .4, .75, 1))
        for at, way, size, held in (((-.140, .080, 1.545), (-.5, .4, 1), .062, {"clavicle_r": 1}), ((-.105, -.020, 1.555), (-.2, -.5, 1), .050, {"clavicle_r": 1}),
                                    ((-.060, .150, 1.20), (-.5, 1, .1), .055, {"spine_02": 1}), (self.on_arm(.36, 1.3, .010), (.1, .1, 1), .058, {"upperarm_l": 1}),
                                    (self.on_arm(.56, .6, .010), (.2, .9, .6), .052, {"lowerarm_l": 1}), (self.on_arm(.66, 2.2, .008), (.3, -.5, .8), .038, {"lowerarm_l": 1})):
            self.bud(at, way, size, held)
        self.blossom(put((.455, -.10, .56)), (1, -.75, .35), .052, {"Head": 1}, 5, .2, (0, .25, .65, 1))


def wavy(h):
    """To the shoulders in waves, parted over the right eye."""
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 4), (100, -4), (130, -26), (180, -36)]), crown=.115)
    top = (-150, 80, .125)

    def fall(az, w, end, first, wave):
        """From the crown down, out and in and out again, and from side to side."""
        def ring(r, z, turn):
            way = math.radians(az + turn)
            return "p", r * math.sin(way), .06 - (r + .06) * math.cos(way), z
        h.add([top, (az, 46, .130), (az, 10, .125), ring(.47 + first, .22, wave), ring(.42 + first, .02, -wave), ring(.53, -.14, wave), ring(.46, end, -wave), ring(.56, end - .12, wave)], w, .075, root=.08, peak=.4, tip=.6, tone="hair tone" if abs(az) in (152, 101) else None,
                     steps=(0, .12, .25, .38, .5, .6, .7, .8, .9, 1))
    for i, (az, w, end) in enumerate(((180, .19, -.36), (152, .18, -.24), (-152, .18, -.32), (126, .18, -.32), (-126, .18, -.20), (101, .16, -.18), (-101, .16, -.30))):
        fall(az, w, end, .02 * (i % 2), wave=9 if i % 2 else -9)
    # shorter ones on top, whose ends turn out
    for az, w, end, turn in ((166, .15, .06, 14), (-166, .15, -.02, -10), (138, .15, .00, 12), (-138, .15, .10, -14), (112, .14, .08, 12), (-113, .14, .02, -12)):
        x, y = math.sin(math.radians(az + turn)), -math.cos(math.radians(az + turn))
        h.add([top, (az, 48, .150), (az - turn * .4, 14, .165), ("p", .50 * x, .06 + .55 * y, end + .16), ("p", .62 * x, .06 + .68 * y, end)], w, .075, root=.08, peak=.5, tip=.7)
    for s, end in ((1, -.10), (-1, -.16)):
        h.add([top, (s * 70, 46, .115), (s * 76, 14, .11), ("p", s * .43, -.08, .20), ("p", s * .37, -.17, .02), ("p", s * .43, -.17, end), ("p", s * .36, -.22, end - .16)], .11, .04, root=.08,
              peak=.45, tip=.65)
    # the fringe falls to both sides of the parting
    part = (-22, 68, .115)
    h.add([part, (-34, 48, .12), (-46, 28, .115), (-50, 8, .085), ("p", -.335, -.27, .20)], .10, .04, shadow=True, tip=.7)
    h.add([part, (-26, 48, .12), (-31, 30, .11), (-38, 12, .08)], .080, .04, shadow=True, tip=.8)
    h.add([part, (-8, 50, .12), (4, 34, .12), (6, 18, .09), (13, 4, .075)], .095, .04, shadow=True, tip=.75)
    h.add([part, (6, 52, .125), (24, 36, .125), (28, 18, .10), (37, 3, .08)], .105, .04, shadow=True, tip=.75)
    h.add([part, (20, 54, .125), (44, 36, .125), (50, 14, .11), (54, -6, .085), ("p", .335, -.25, .16)], .105, .04, shadow=True, tip=.7)
