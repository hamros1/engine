"""What the two machine bodies wear: the fighter's plates, jacket and exhausts, the hacker's coat, cables and box."""
import math

import numpy as np

from figure import ARM_AT, ROUND, bent, flat, trunk_weights
from head import HELD, put
from kit import curve, fine, lock, smooth, stroke, tube, unit
from machine_parts import HEAVY, SLIM, Machine, on_arm, ring

BACK = {"spine_03": 1}
NECK = ((1.50, .046), (1.535, .040), (1.575, .037), (1.62, .036), (1.655, .037))


def line(points, w0, w1=None):
    """A line on the trunk, given in degrees and metres; its width is in metres."""
    return stroke(flat(points), lambda t: w0 + ((w0 if w1 is None else w1) - w0) * t)


class Fighter(Machine):
    def trunk(self):
        shapes = []
        for s in (1, -1):
            for z, a, b in ((1.255, 8, 40), (1.195, 8, 38), (1.135, 8, 36), (1.075, 8, 30)):
                shapes.append(("steel dark", bent([(s * a, z - .021), (s * b, z - .012), (s * (b + 5), z + .021), (s * a, z + .024)], tall=.05)))
            shapes.append(("glow", line([(s * 58, 1.10), (s * 66, 1.17), (s * 58, 1.25)], .007)))
        shapes.append(("trousers", bent([(-180, .872), (180, .872), (180, 1.004), (-180, 1.004)], tall=.05)))
        shapes.append(("strap", bent([(-180, 1.004), (180, 1.004), (180, 1.044), (-180, 1.044)], tall=.05)))
        self.skin(shapes)

    def arms(self):
        self.steel_arm(HEAVY)

    def hands(self):
        self.steel_hand(2.5)

    def neck(self):
        super().neck(["frame", "steel dark", "frame", "frame"], NECK)

    def boots(self):
        self.shaft([(.455, .010), (.440, .020), (.40, .028), (.33, .032), (.25, .030), (.19, .028), (.165, .024), (.160, .012), (.146, .012), (.141, .030), (.105, .034), (.090, .026)],
                   ["steel dark"] * 7 + ["glow"] * 2 + ["steel", "steel dark"])
        self.shoe("steel dark", "frame", 1.22, "steel")
        shin = self.on_leg(curve([(.12, .025), (.25, .034), (.34, .034), (.50, .024)]))
        self.shell([("steel", fine([(-64, .195), (0, .172), (64, .195), (72, .40), (34, .438), (0, .425), (-34, .438), (-72, .40)], 20, .06)),
                    ("glow", fine([(-34, .325), (-12, .312), (-12, .300), (-34, .313)], 20)), ("glow", fine([(12, .312), (34, .325), (34, .313), (12, .300)], 20)),
                    ("glow", fine([(-34, .295), (-12, .282), (-12, .270), (-34, .283)], 20)), ("glow", fine([(12, .282), (34, .295), (34, .283), (12, .270)], 20))],
                   shin, {"calf_l": 1}, .004, .014, scale=.0011)
        # the knee: a cap that stands out over the shin
        self.turned((.088, -.030, .520), (0, -1, .10), [(-.02, 0), (-.02, .058), (.020, .062), (.032, .054), (.046, .034), (.052, 0)], ["frame", "steel dark", "steel", "steel", "steel"],
                    {"calf_l": .5, "thigh_l": .5}, 8, 1.25, (1.0, 0, 0), phase=math.pi / 8)

    def clothes(self):
        # the breast: two plates, and the heart between them
        for s in (1, -1):
            self.shell([("steel", fine([(s * 9, 1.300), (s * 40, 1.292), (s * 56, 1.330), (s * 54, 1.415), (s * 20, 1.448), (s * 9, 1.430)]))], self.on_trunk, trunk_weights, .010, .012, sides=(1,))
        p = self.on_trunk(0, 1.372)
        self.turned(p + (0, .006, 0), (0, -1, .12), [(0, 0), (0, .046), (.022, .046), (.026, .040), (.026, .034), (.020, .031), (.022, .020), (.026, 0)],
                    ["steel dark"] * 4 + ["glow", "core", "core"], BACK, 12, sides=(1,))
        # the jacket: open in front, no sleeves, short
        hem = [(34, 1.175), (62, 1.150), (105, 1.165), (150, 1.185), (166, 1.215), (194, 1.215), (210, 1.185), (255, 1.165), (298, 1.150), (326, 1.175)]
        edge = [(332, 1.36), (328, 1.498), (270, 1.508), (180, 1.512), (90, 1.508), (32, 1.498), (28, 1.36)]
        shapes = [("jacket", fine(hem + edge))]
        shapes.append(("trim", fine(hem + [(a, z + .020) for a, z in hem[::-1]])))
        for s in (1, -1):
            shapes.append(("trim", fine([(180 + s * 19, 1.24), (180 + s * 25, 1.24), (180 + s * 27, 1.47), (180 + s * 21, 1.47)])))
        shapes.append(("glow", fine([(173, 1.235), (187, 1.235), (187, 1.480), (173, 1.480)])))
        for s in (90, 270):
            shapes.append((None, fine([(s - 36, 1.375), (s, 1.350), (s + 36, 1.375), (s + 38, 1.440), (s + 32, 1.486), (s - 32, 1.486), (s - 38, 1.440)], 14)))
        flare = lambda a, z: .024 + .030 * smooth(1.30, 1.16, z)
        self.shell(shapes, self.on_trunk, trunk_weights, flare, .010, "lining", (17, .05), ROUND * math.pi / 180, (1,))
        # its collar stands up, away from the neck
        rows = [(1.488, .098, .072, .030), (1.52, .092, .078, .026), (1.575, .106, .098, .026), (1.62, .118, .112, .028)]
        self.shell([("jacket", fine([(48, 1.488), (312, 1.488), (306, 1.560), (270, 1.572), (180, 1.592), (90, 1.572), (54, 1.560)])),
                    ("trim", fine([(306, 1.560), (270, 1.572), (180, 1.592), (90, 1.572), (54, 1.560), (53, 1.547), (90, 1.558), (180, 1.578), (270, 1.558), (307, 1.547)]))],
                   ring(rows), {"neck_01": .3, "spine_03": .7}, .0, .009, "lining", (17, .04), .0019, (1,))
        # plates at the hips
        side = self.on_leg(lambda z: .002 + .024 * smooth(1.02, .76, z))
        self.shell([("steel", fine([(34, 1.012), (142, 1.012), (132, .850), (96, .770), (54, .835)])), ("glow", fine([(62, .955), (118, .955), (117, .940), (63, .940)]))],
                   side, {"pelvis": .5, "thigh_l": .5}, .010, .012, "frame", scale=.0013, sides=(1,))
        # and at the right one a cloth, burnt at its end
        held = lambda q: {"pelvis": 1 - smooth(1.0, .82, q[2]) * .80, "thigh_r": smooth(1.0, .82, q[2]) * .80}
        for a, width, end, colour in ((-70, .062, .58, "jacket"), (-104, .070, .50, "jacket"), (-143, .078, .44, "trim")):
            p = [self.on_trunk(a, 1.034) * (1.03, 1.03, 1)]
            for z, far in ((.95, 1.14), (.78, 1.26), (end, 1.40)):
                q = self.on_trunk(a, max(z, .90))
                p.append(np.array((q[0] * far, q[1] * far, z)))
            v, f = lock(p, width, .010, lambda q: np.array((q[0], q[1], 0)), (0, .2, .45, .7, .88, 1), peak=.6, root=.8, tip=.7, flat=1.5, dent=.2)
            self.f.add(v, f, colour, held)

    def growths(self):
        self.vertebrae([1.470, 1.408, 1.346, 1.284, 1.222, 1.160, 1.098], .040, off=.032)
        # two exhausts out of the shoulder blades
        for s, n in ((1, .92), (-1, 1.0)):
            foot = np.array((s * .074, .120, 1.335))
            p = [foot, foot + (s * .026, .056, .042), foot + (s * .125 * n, .096, .140 * n), foot + (s * .262 * n, .118, .278 * n)]
            self.pipe(p, [(0, 0), (0, .052), (.24, .056), (.25, .046), (.38, .044), (.39, .050), (.45, .050), (.46, .044), (.78, .047), (.79, .057), (.985, .061), (1, .056), (1, .046), (.80, .038), (.80, 0)],
                      ["steel dark"] * 3 + ["steel"] + ["glow"] * 3 + ["steel"] + ["steel dark"] * 3 + ["steel", "glow", "core"], BACK, 10)
        # short ones on the forearms, which drive the blow
        at = (.612, ARM_AT(.6)[0] + .012, 1.4408 + .072)
        self.turned(at, (-1, .12, .30), [(0, 0), (0, .020), (.03, .028), (.118, .031), (.122, .027), (.122, .022), (.095, .019), (.095, 0)], ["steel dark"] * 5 + ["glow", "core"], {"lowerarm_l": 1}, 8)


class Hacker(Machine):
    def trunk(self):
        shapes = []
        for s in (1, -1):
            shapes.append(("steel dark", line([(s * 42, 1.045), (s * 34, 1.14), (s * 46, 1.24)], .010, .006)))
            shapes.append(("strip", line([(s * 9, 1.10), (s * 9, 1.20)], .006)))
        shapes.append(("strap", bent([(-180, 1.000), (180, .975), (180, 1.012), (-180, 1.037)], tall=.05)))
        self.skin(shapes)

    def arms(self):
        self.steel_arm(SLIM, (-1,))
        # the left one is in a long wide sleeve
        xs = [.168, .192, .218, .25, .30, .36, .42, .466, .52, .60, .66, .690, .740, .741]
        wide = curve([(.168, .010), (.30, .014), (.42, .016), (.52, .022), (.66, .034), (.74, .044)])
        self.sleeve(self.arm_rows(xs, wide), ["coat"] * 4 + ["pale"] + ["coat"] * 5 + ["trim", "pale", "pale", "frame"], (1,))

    def hands(self):
        self.steel_hand(.12, (-1,))
        self.steel_hand(0, (1,))

    def neck(self):
        super().neck(["suit", "suit", "skin shade", "skin shade"], NECK)

    def boots(self):
        self.shaft([(.430, .010), (.420, .018), (.385, .020), (.380, .013), (.30, .014), (.20, .013), (.150, .014), (.145, .020), (.105, .022), (.090, .014)],
                   ["pale", "pale", "pale", "suit", "suit", "suit", "trim", "pale", "pale"])
        self.shoe("pale", "trim", 1.06, "steel dark")
        shin = self.on_leg(lambda z: .014)
        self.shell([("pale", fine([(-50, .185), (0, .165), (50, .185), (58, .345), (0, .372), (-58, .345)], 20, .06)), ("strip", fine([(-8, .22), (8, .22), (8, .33), (-8, .33)]))], shin, {"calf_l": 1}, .010, .014, scale=.0009)

    def clothes(self):
        # the coat: cropped in front, long behind
        front = [(20, 1.262), (52, 1.235), (88, 1.205)]
        edge = [(340, 1.36), (334, 1.498), (270, 1.508), (180, 1.512), (90, 1.508), (26, 1.498), (20, 1.36)]
        back = [(120, 1.190), (180, 1.185), (240, 1.190), (272, 1.205), (308, 1.235), (340, 1.262)]
        shapes = [("coat", fine(front + back + edge)), ("pale", fine([(20, 1.262), (52, 1.235), (88, 1.205), (88, 1.232), (52, 1.262), (20, 1.290)])),
                  ("pale", fine([(272, 1.205), (308, 1.235), (340, 1.262), (340, 1.290), (308, 1.262), (272, 1.232)])),
                  ("pale", fine([(136, 1.415), (224, 1.415), (228, 1.50), (132, 1.50)]))]
        shapes.append((None, fine([(270 - 34, 1.375), (270, 1.355), (270 + 34, 1.375), (270 + 36, 1.440), (270 + 32, 1.484), (270 - 32, 1.484), (270 - 36, 1.440)], 14)))
        shapes.append((None, fine([(70, 1.400), (90, 1.395), (110, 1.400), (112, 1.435), (108, 1.470), (72, 1.470), (68, 1.435)], 14)))
        # a cap over the seam of the sleeve
        rim = [(118, .235), (60, .262), (0, .285), (-60, .262), (-118, .235)]
        self.shell([("coat", fine([(-135, .160), (135, .160)] + rim, 24)), ("pale", fine([(a, x - .018) for a, x in rim[::-1]] + rim, 24))], on_arm(lambda x: self.arm_size(x) + .014),
                   lambda p: {"clavicle_l": 1 - smooth(.15, .25, p[0]), "upperarm_l": smooth(.15, .25, p[0])}, .008, .010, "lining", scale=.001, sides=(1,))
        self.shell(shapes, self.on_trunk, trunk_weights, lambda a, z: .016 + .016 * smooth(1.32, 1.20, z), .009, "lining", (17, .05), ROUND * math.pi / 180, (1,))
        rows = [(1.485, .096, .070, .030), (1.52, .086, .074, .024), (1.575, .100, .096, .022), (1.63, .120, .118, .024)]
        top = [(322, 1.560), (290, 1.600), (180, 1.618), (70, 1.600), (38, 1.560)]
        self.shell([("coat", fine([(36, 1.485), (324, 1.485)] + top)), ("pale", fine(top + [(a, z - .022) for a, z in top[::-1]]))],
                   ring(rows), {"neck_01": .35, "spine_03": .65}, .0, .009, "lining", (17, .04), .0019, (1,))
        # its two tails
        c = curve([(.44, .250, .235, .020), (.70, .205, .185, .016), (.95, .168, .134, .012), (1.10, .134, .110, .014), (1.23, .142, .112, .018)])

        def tail(a, z):
            w, d, y = c(z)
            return np.array((w * math.sin(math.radians(a)), y - d * math.cos(math.radians(a)), z))
        held = lambda p: {"spine_01": smooth(1.0, 1.2, p[2]), "pelvis": 1 - smooth(1.0, 1.2, p[2]) - .62 * smooth(1.0, .62, p[2]), "thigh_l": .62 * smooth(1.0, .62, p[2])}
        self.shell([("coat", fine([(174, 1.215), (92, 1.225), (84, 1.05), (88, .80), (104, .60), (140, .50), (166, .46)], 14)),
                    ("pale", fine([(88, .80), (104, .60), (140, .50), (166, .46), (166.8, .53), (138, .56), (110, .65), (92, .84)], 14))],
                   tail, held, .0, .008, "lining", (20, .09), .0026)

    def growths(self):
        # the box on her back
        p = self.on_trunk(180, 1.33)
        at = p + (0, .052, .0)
        tilt = np.array((0, -.06, 1.0))
        self.block(at, (.096, 0, 0), unit(tilt) * .118, (0, .036, 0), "steel dark", BACK, .012, .90)
        self.block(at + (0, .040, .0), (.070, 0, 0), unit(tilt) * .092, (0, .010, 0), "steel", BACK, .006, .92)
        for s in (1, -1):
            for i in range(3):
                self.block(at + (s * .034, .050, .055 - .045 * i), (.022, 0, 0), (0, 0, .008), (0, .004, 0), "strip" if (i, s) != (2, 1) else "glow", BACK, .002)
        # cables from the neck and the box to the hips
        held = lambda q: {"spine_03": smooth(1.18, 1.36, q[2]), "spine_01": smooth(1.0, 1.15, q[2]) - smooth(1.18, 1.36, q[2]), "pelvis": 1 - smooth(1.0, 1.15, q[2])}
        ts = [(0, 0), (0, .016), (.12, .015), (.26, .014), (.38, .014), (.50, .014), (.62, .014), (.74, .014), (.86, .014), (.861, .023), (.965, .023), (.97, .015), (1, .013), (1, 0)]
        paint = ["frame"] * 8 + ["glow", "glow", "steel dark", "steel", "steel"]
        for points in (((.030, .085, 1.525), (.075, .175, 1.52), (.150, .215, 1.30), (.190, .200, 1.06), (.170, .205, .90)),
                       ((-.030, .085, 1.525), (-.085, .180, 1.53), (-.175, .220, 1.32), (-.235, .200, 1.08), (-.215, .190, .84)),
                       ((.0, .090, 1.52), (.012, .205, 1.52), (.045, .245, 1.32), (.070, .240, 1.08), (.055, .235, .80)),
                       ((-.050, .150, 1.24), (-.075, .215, 1.16), (-.095, .225, 1.05), (-.100, .215, .93)),
                       ((.085, .140, 1.26), (.170, .180, 1.22), (.262, .150, 1.10), (.250, .110, .96))):
            self.pipe(points, ts, paint, held, 6)
        # bands around one thigh, with a case on them
        for z in (.735, .665):
            rows = [(z - .013, .003), (z - .012, .009), (z + .012, .009), (z + .013, .003)]
            at = [((x, y, h), (0, -(d + more), 0), (w + more, 0, 0)) for h, more in rows for x, y, w, d in (self.leg_size(h),)]
            v, f = tube(at, 12, closed=True)
            self.both(v, f, "trim", {"thigh_l": 1}, sides=(1,))
        x, y, w, d = self.leg_size(.70)
        self.block((x + w + .018, y, .700), (0, .034, 0), (0, 0, .056), (.018, 0, 0), "pale", {"thigh_l": 1}, .007, .86)
        # a plate at her steel side
        side = self.on_leg(lambda z: .004 + .020 * smooth(1.0, .82, z))
        self.shell([("steel", fine([(50, .975), (120, .985), (112, .860), (84, .820), (56, .860)])), ("glow", fine([(66, .950), (106, .952), (105, .940), (66, .938)]))],
                   side, {"pelvis": .5, "thigh_l": .5}, .010, .010, "frame", scale=.0013, sides=(-1,))

    def visor(self):
        """One band of light, pushed up over the hair, held by a strap around the head."""
        def base(a, z):
            s, k = math.sin(math.radians(a)), math.cos(math.radians(a))
            tilt = .10 * k
            r = 1 - .55 * max(z - .06, 0)
            return put((.520 * s * r, .03 - (.562 if k > 0 else .50) * k * r, .70 + z + tilt))
        box = lambda a, b, lo, hi: [(a + (b - a) * i / 14, lo) for i in range(15)] + [(b - (b - a) * i / 14, hi) for i in range(15)]
        edge = lambda more: [(-88, .02 + more), (-66, -.045 + more), (-30, -.055 + more), (-9, .015 + more), (9, .015 + more), (30, -.055 + more), (66, -.045 + more), (88, .02 + more)]
        glass = [(a * .90, z) for a, z in edge(.030)] + box(-78, 78, 0, .135)[15:]
        self.shell([("steel dark", fine(edge(0) + [(88, .165), (-88, .165)], 12)), ("glow", fine(glass, 24)),
                    ("core", fine([(14, .075), (56, .075), (50, .110), (14, .110)], 12))], base, HELD, .004, .014, "frame", (12, .06), .0022, (1,))
        self.shell([("frame", fine([(86, .045), (274, .045), (274, .115), (86, .115)], 18))], base, HELD, .0, .010, "frame", (24, .06), .0022, (1,))
        p, q = np.array(base(90, .08)), np.array(base(90, .08)) - base(270, .08)
        self.turned(p - unit(q) * .012, q, [(0, 0), (0, .030), (.020, .030), (.026, .024), (.026, .012), (.028, 0)], ["steel", "steel", "steel", "steel dark", "glow"], HELD, 10)
