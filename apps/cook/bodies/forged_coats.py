"""Long Coat, in three materials: open in front, with a high collar. The body under it is not drawn, so each brings a shirt. Metres."""
import math

import numpy as np

from figure import ARM_AT, HEIGHTS, TRUNK, arm_weights, flat, spine
from forged_kit import Forge, coat_weights, half_eye, inset, lid, own_leg, patch, tears
from kit import curve, fine, smooth, stroke, tube, unit
from narai_tools import UP, from_axis

NECK = {"spine_03": .85, "neck_01": .15}
UPPER = [1.0, *(z for z in HEIGHTS if z > 1.0)]        # the skirts hang from the waist on their own


def wider(more):
    return curve([(z, w + more, front + more, back + more, y) for z, w, front, back, y in TRUNK])


def round_neck(a, r, z, y=.030):
    """0 in front, 90 at the left."""
    t = math.radians(a)
    return np.array((r * 1.04 * math.sin(t), y - r * .98 * math.cos(t), z))


def with_the_head(p):
    """A tall collar: it leans a little with the head, so that the hair stays inside."""
    far = .7 * smooth(1.50, 1.62, p[2])
    return {"spine_03": .85 * (1 - far), "neck_01": .15 * (1 - far) + far}


class Coats(Forge):
    def open_front(self, line):
        """Both halves of the hole in front, for a trunk that is cut open there. line: degrees and height from below."""
        half = [(0, line[0][1])] + line + [(0, line[-1][1])]
        return [(None, flat(fine(half, 8, .05))), (None, flat(fine([(360 - a, z) for a, z in half], 8, .05)))]

    def band(self, line, width, colour, sides=(1, -1)):
        return [(colour, stroke(flat(fine_line([(a if s > 0 else 360 - a, z) for a, z in line])), lambda t: width)) for s in sides]

    # ---------------------------------------------------------------- Road Cloth: walked in for years, torn, and mended by whoever had thread
    def road_coat(self):
        self.shirt(.748, (.55, "wrap", "wrap shade"))
        size = wider(.032)
        gap = [(14, 1.0), (13, 1.03), (17, 1.18), (30, 1.36), (46, 1.50), (46, 1.60)]
        self.skin(self.open_front(gap) + self.band([(20, 1.0), (19, 1.03), (23, 1.18), (36, 1.36), (50, 1.48)], .030, "edge")
                  + [("lining", stroke(flat(fine_line([(228, 1.225), (205, 1.17), (180, 1.12), (150, 1.075)])), lambda t: .013 * math.sin(math.pi * min(max(t, .06), .94)) + .003))]
                  + [("thread", stroke(flat([(a - 4, z + .026), (a + 5, z - .022)]), lambda t: .0085)) for a, z in ((222, 1.213), (208, 1.178), (194, 1.147), (180, 1.12), (167, 1.099), (155, 1.082))],
                  "cloth", 0, size, UPPER)
        rows = [(.168, .080, .086), (.192, .080, .084), (.218, .077, .081), (.25, .073, .077), (.30, .069, .074), (.36, .067, .073), (.415, .069, .075), (.444, .071, .078), (.466, .072, .080), (.488, .074, .083), (.52, .077, .088), (.560, .080, .093)]
        self.sleeve(rows + [(.545, .066, .078), (.46, .055, .060)], ["cloth"] * 11 + ["edge", "lining", "lining"], cut={11: .022, 12: .022}, size=size, outer=12)
        top, w = 1.035, math.radians(150) * .17

        def skirt(u, v):
            z, t = top - v, max(v, 0) / .9
            p = self.on_trunk(180 + math.degrees(u / .17), max(z, .93), .038)
            o = unit((p[0], p[1] - .02, 0))
            return np.array((p[0], p[1], z)) + o * (.15 * smooth(.05, 1.1, t) + .015 * math.sin(u / .17 * 6 + .6) * smooth(.15, .9, t))
        hem = tears((-w, .66), (-.30, .80), 2, .07, 3) + tears((-.30, .80), (-.10, .86), 2, .08, 5) + tears((-.10, .86), (0, .52), 1, .05, 2) + tears((0, .52), (.12, .74), 2, .06, 7) + tears((.12, .74), (.30, .58), 2, .07, 4) + tears((.30, .58), (w, .44), 2, .06, 9)
        outline = [(w, 0), (-w, 0)] + hem + [(w, .42)]
        shapes = [("edge", outline), ("cloth", inset(outline, .017))]
        shapes += patch("patch", .165, .34, .125, .13, .12) + patch("patch two", -.255, .52, .11, .10, -.2) + patch("cloth light", -.07, .30, .09, .075, .3)
        # folds, and where it tore and nobody has mended it yet
        for line, thick, colour in (([(-.36, .10), (-.39, .30), (-.41, .56)], .016, "cloth shade"), ([(-.21, .06), (-.225, .25), (-.22, .46), (-.20, .70)], .020, "cloth shade"), ([(-.03, .05), (-.02, .16), (.0, .27)], .014, "cloth shade"),
                                    ([(.05, .14), (.055, .32), (.05, .52)], .018, "cloth shade"), ([(.25, .05), (.27, .22), (.28, .44)], .018, "cloth shade"), ([(.37, .04), (.39, .16), (.40, .30)], .012, "cloth shade"),
                                    ([(-.135, .56), (-.122, .64), (-.128, .73)], .018, "lining"), ([(.215, .40), (.222, .46), (.218, .52)], .014, "lining")):
            shapes.append((colour, stroke(fine_line(line), lambda t, thick=thick: thick * math.sin(math.pi * min(max(t, .05), .95)))))
        self.fabric(shapes, skirt, coat_weights, .010, "lining")
        self.rope(1.035, .016, ("rope", "rope shade"), lift=.046)
        self.rope(1.004, .012, ("rope", "rope shade"), lift=.050)
        p = self.on_trunk(28, 1.02, .070)
        self.ball(p, .026, "rope", spine(1.02))
        for dx, long_ in ((.012, .30), (-.016, .22)):
            self.end([p, p + (dx, -.012, -.08), p + (dx * 2.4, -.020, -long_)], .0095, ("rope", "rope shade"), lambda q: coat_weights((.2, 0, q[2])), tip=1.9)
        # his name on a piece of wood, as pilgrims have it
        q = self.on_trunk(62, .96, .080)
        self.box(q, (.020, -.006, 0), (.002, .006, 0), (0, 0, .036), "wood", {"pelvis": .6, "thigh_l": .4})
        # a scarf wound twice, up to the chin, and its end over the shoulder
        for z, r, thick, tall, lean, colour, k in ((1.488, .118, .038, .034, .012, "edge shade", 0), (1.540, .112, .034, .036, .026, "edge", 1.7)):
            rows = []
            for i in range(29):
                a = 2 * math.pi * i / 28
                puff = 1 + .13 * math.sin(3 * a + k) + .07 * math.sin(7 * a + 2 * k)
                c = round_neck(math.degrees(a), r, z - lean * math.cos(a) * 1.0 + .016 * math.sin(a + k))
                rows.append((c, unit((math.sin(a), -math.cos(a), 0)) * thick * puff, UP * tall * puff))
            v, f = tube(rows, 8)
            self.f.add(v, f, [colour if i % 8 not in (2, 6) else "edge shade" for i in range(len(f))], NECK, lambda p, r=r, z=z: p - round_neck(math.degrees(math.atan2(p[0], -(p[1] - .03))), r, z))
        tail = [(-.030, 0), (.035, 0), (.045, .16), (.052, .27), (.030, .245), (.016, .31), (-.004, .25), (-.022, .285), (-.040, .235), (-.036, .12)]

        def falls(u, v):
            p = self.on_trunk(-38 + math.degrees(u / .15), 1.50 - v, .062 + .012 * math.sin(v * 16))
            return p - (0, .010 * smooth(0, .3, v), 0)
        self.fabric([("edge shade", tail), ("edge", inset(tail, .007))], falls, lambda p: spine(p[2]), .008, "edge shade")

    # ---------------------------------------------------------------- Lantern Paper: one sheet, folded, with the light still in it
    def paper_coat(self):
        self.shirt()
        size = wider(.026)
        gap = [(16, 1.0), (15, 1.03), (18, 1.16), (30, 1.34), (48, 1.50), (48, 1.60)]
        creases = [("glow", stroke(flat(fine_line(q)), lambda t: .006)) for s in (1, -1) for q in
                   ([(180 + s * 20, 1.03), (180 + s * 34, 1.44)], [(180 + s * 52, 1.03), (180 + s * 60, 1.34)], [(180 + s * 118, 1.03), (180 + s * 106, 1.34)])]
        self.skin(self.open_front(gap) + self.band([(22, 1.0), (21, 1.03), (24, 1.16), (36, 1.34), (52, 1.48)], .026, "edge") + creases, "cloth", 0, size, UPPER)
        # sleeves like a lantern that was pulled long, open at the end
        ends = [(.215, .062, .062), (.245, .076, .080), (.270, .064, .066), (.300, .084, .090), (.328, .070, .074), (.360, .094, .101), (.390, .078, .084), (.424, .104, .112), (.456, .087, .094), (.492, .115, .124), (.526, .096, .104), (.562, .126, .136), (.574, .128, .138)]
        rings = []
        for x, deep, tall in ends:
            y, z = ARM_AT(x)
            rings.append([np.array((x, y + deep * math.cos(t), z - .012 * smooth(.3, .6, x) + tall * math.sin(t))) for t in (2 * math.pi * i / 14 for i in range(15))])
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            colour = "edge" if i == len(rings) - 2 else ("cloth", "cloth shade")[i % 2]
            self.ring_of(a, b, colour, "glow light" if i > 7 else "lining")
            if i % 2 == 1 and i < len(rings) - 2:
                deep = [np.array((p[0] - .0045, *(ARM_AT(p[0]) + (p[1:] - ARM_AT(p[0])) * 1.02))) for p in b]
                self.ring_of(deep, [p + (.009, 0, 0) for p in deep], "glow", "glow")
        # the skirt stands off like a bell of folds
        top, n = 1.035, 27
        lines = []
        for i in range(n):
            a = 24 + (360 - 48) * i / (n - 1)
            ahead, line = math.cos(math.radians(a)), []
            for z in (top, .93, .78, .60, .42, .33 if i % 2 == 0 and 0 < i < n - 1 else .395, .300 if i % 2 == 0 and 0 < i < n - 1 else .365):
                t = (top - z) / .72
                p = self.on_trunk(a, max(z, .93), .036)
                o = unit((p[0], p[1] - .02, 0))
                room = np.array((0, .034 * smooth(.35, .85, -ahead) * smooth(0, .16, t) - .078 * smooth(.40, .85, ahead) * smooth(0, .42, t) * (1 - .75 * smooth(.55, .88, t)), 0))      # for a thigh that is lifted, and one that is thrown back
                line.append(np.array((p[0], p[1], z)) + room + o * (.140 * t ** .95 + (.026 if i % 2 == 0 else -.012) * (.25 + .75 * min(t * 1.6, 1))))
            lines.append(line)
        self.folds(lines, coat_weights, hem=1, ends=True)
        # wings over the shoulders, as on the coats of a court
        for s in (1, -1):
            lines = []
            for i in range(10):
                x = .082 + (.183 * i / 8 if i < 9 else .196)
                up = .010 if i % 2 == 0 else -.008
                rise = .075 * (i / 8) ** 1.7
                low = .02 * i / 8
                path = [(-.130, 1.238 + low), (-.134, 1.262 + low), (-.140, 1.36 + low), (-.100, 1.468), (-.02, 1.516), (.050, 1.526), (.126, 1.482), (.166, 1.37 + low), (.160, 1.258 + low), (.157, 1.234 + low)]
                lines.append([np.array((s * (x + .012 * math.sin(math.pi * k / 9)), y * (1 - .15 * i / 8) + .012 * (i / 8), z + rise + up)) + unit((0, y - .02, .06 if 2 < k < 7 else 0)) * up for k, (y, z) in enumerate(path)])
            self.folds(lines, self.wing_weights, lambda p: np.array((0, p[1] - .02, p[2] - 1.38)), hem=1, top=1, wide=.0045, ends=True, thick=.006)
        # a fan behind the neck
        lines = []
        for i in range(21):
            a = 52 + (360 - 104) * i / 20
            back = .5 - .5 * math.cos(math.radians(a))                    # 1 behind, 0 in front
            deep = .009 if i % 2 == 0 else -.006
            tall = (.095 + .115 * back) * (1.0 if i % 2 == 0 else .93)
            lines.append([round_neck(a, .108 + .050 * back + (.036 + .006 * back) * smooth(0, .5, t) + (.028 - .004 * back) * t + deep * (.3 + t), 1.474 - .036 * back + (tall + .051 * back) * t) for t in (0, .22, .48, .86, 1)])        # wide enough for the hair inside it
        self.folds(lines, with_the_head, hem=1, inner="cloth shade", wide=.004)
        # a band, and the cord of a gift
        self.sash(.998, 1.072, .046, "edge", 2, ((1.022, 1.030, .050, "cord"), (1.036, 1.044, .050, "cord two"), (1.050, 1.058, .050, "cord")))
        p = self.on_trunk(0, 1.036, .060)
        for s in (1, -1):
            for w, tall, colour, off in ((.070, .034, "cord", 0), (.052, .022, "cord two", -.004)):
                self.end([p, p + (s * w * .5, -.010 + off, tall), p + (s * w, -.004 + off, tall * .6), p + (s * w * .9, off, -tall * .4), p + (s * w * .35, -.006 + off, -tall * .3), p + (0, off, 0)], .0052, (colour,), spine(1.04), n=16)
            for dx, long_, colour in ((.030, .15, "cord"), (.044, .12, "cord two")):
                self.end([p, p + (s * dx * .6, -.012, -.05), p + (s * dx, -.012, -long_)], .0052, (colour,), {"pelvis": 1}, n=8)

    @staticmethod
    def wing_weights(p):
        s = "_l" if p[0] >= 0 else "_r"
        far = .60 * smooth(.09, .20, abs(p[0])) * smooth(1.28, 1.42, p[2])
        return {"spine_03": 1 - far, "clavicle" + s: far}

    def ring_of(self, a, b, colour, inner):
        """One fold of a sleeve, with its inside, at both arms."""
        k = len(a) - 1
        v = [*a[:k], *b[:k]]
        f = [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)]
        way = lambda p: np.array((0, *(p[1:] - ARM_AT(p[0]))))
        self.both(v, f, colour, arm_weights, way)
        self.both([p - unit(way(p)) * .004 for p in v], f, inner, arm_weights, lambda p: -way(p))

    # ---------------------------------------------------------------- Learned Shell: plates in layers, wing cases behind, and eyes that have seen enough
    def shell_coat(self):
        self.shirt()
        trim = .011
        # rings of the trunk, each under the one above it
        for k, (top, low, a0) in enumerate(((1.130, 1.020, 25), (1.235, 1.105, 27), (1.345, 1.210, 31))):
            def base(u, v, top=top, low=low, k=k):
                t = (top - v) / (top - low)
                return self.on_trunk(math.degrees(u / .14), v, .020 + .016 * max(t, 0) + .003 * k)
            across = [(180 + (180 - a0) * (2 * i / 16 - 1)) for i in range(17)]
            line = [(math.radians(a) * .14, top) for a in across[::-1]] + [(math.radians(a) * .14, low - (.018 if i % 2 == 0 else -.004)) for i, a in enumerate(across)]
            self.fabric([("edge", line), ("cloth" if k != 1 else "cloth shade", inset(line, trim))], base, lambda p: spine(p[2]), .010, "under", step=(.05, .05))
        # the breast, two plates that leave the middle free
        front = lambda u, v: self.on_trunk(math.degrees(u / .14), v, .040)
        line = [(math.radians(a) * .14, z) for a, z in ((30, 1.300), (62, 1.318), (66, 1.40), (58, 1.468), (40, 1.485), (27, 1.40))]
        self.fabric([("edge", line), ("cloth light", inset(line, trim)), *lid(math.radians(47) * .14, 1.385, .024)], front, lambda p: spine(p[2]), .012, "under", sides=(1, -1), step=(.04, .04))
        back = lambda u, v: self.on_trunk(180 + math.degrees(u / .14), v, .040 + .010 * smooth(1.40, 1.25, v))
        line = [(.075, 1.490), (.138, 1.462), (.150, 1.38), (.118, 1.275), (0, 1.215), (-.118, 1.275), (-.150, 1.38), (-.138, 1.462), (-.075, 1.490)]
        self.fabric([("edge", line), ("cloth", inset(line, trim))], back, lambda p: spine(p[2]), .012, "under", step=(.04, .04))
        self.domes()
        self.wing_cases()
        # leaves of shell round the neck, the tallest behind
        for a, tall in ((180, .215), (142, .195), (106, .165), (72, .130), (218, .195), (254, .165), (288, .130)):
            def leaf(u, v, a=a):
                t = v / .2
                return round_neck(a + math.degrees(u / (.100 + .07 * t)), .112 + (.034 + .052 * smooth(90, 160, 180 - abs(180 - a))) * smooth(0, .45, t) + .026 * max(t, 0) - 1.2 * u * u, 1.466 + .012 * (1 - math.cos(math.radians(a))) + v)
            line = [(-.024, 0), (.024, 0), (.037, tall * .42), (.026, tall * .76), (0, tall), (-.026, tall * .76), (-.037, tall * .42)]
            self.fabric([("edge", line), ("cloth" if a in (180, 106, 254) else "cloth light", inset(line, .008))], leaf, NECK, .009, "edge shade", step=(.03, .04))
        # lower arms with a fin at the elbow
        for x0, x1, more in ((.50, .60, .016), (.58, .665, .014), (.645, .725, .013)):
            def guard(u, x, x0=x0, more=more):
                deep, tall = self.arm_size(x) + more + .06 * (x - x0)
                a = u / .05
                y, z = ARM_AT(x)
                return np.array((x, y + deep * math.sin(a), z + tall * math.cos(a)))
            w = .05 * 2.2
            line = [(-w, x0), (w, x0), (w * .8, x1 - .012), (0, x1 + .012), (-w * .8, x1 - .012)]
            self.slab([("edge", line), ("cloth", inset(line, .008))], guard, arm_weights, .009, None, lambda p: np.array((0, *(p[1:] - ARM_AT(p[0])))), (.035, .04))
        self.spike([(.505, .095, 1.452), (.470, .150, 1.462), (.415, .205, 1.470)], .024, "edge", {"lowerarm_l": .8, "upperarm_l": .2}, (1, -1), .012, UP)
        self.sash(1.000, 1.040, .044, "edge shade", 1, ((1.012, 1.028, .049, "cloth light"),))

    def domes(self):
        """Two smooth shells over each shoulder, the upper with a point that looks outwards."""
        for x0, x1, r0, r1, z, arm, tip, colour in ((.150, .320, .080, .104, 1.436, .62, .030, "cloth"), (.080, .262, .092, .132, 1.436, .22, .052, "cloth light")):
            def base(u, x, x0=x0, x1=x1, r0=r0, r1=r1, z=z):
                t, a = (x - x0) / (x1 - x0), u / .13
                r = r0 + (r1 - r0) * math.sin(min(max(t, 0), 1) * math.pi * .62)
                return np.array((x, .056 - r * .92 * math.sin(a), z + r * math.cos(a) + .020 * max(t - .6, 0)))
            w, long_ = .13 * 1.72, x1 - x0
            line = [(-w * .8, x0), (w * .8, x0), (w, x0 + long_ * .45), (w * .74, x1 - long_ * .10), (w * .30, x1 - .004), (0, x1 + tip), (-w * .30, x1 - .004), (-w * .74, x1 - long_ * .10), (-w, x0 + long_ * .45)]
            eye = [(c, [(b, a) for a, b in s]) for c, s in half_eye(x0 + long_ * .60, 0, .034, .024)] if colour == "cloth light" else []
            self.slab([("edge", line), (colour, inset(line, .012)), *eye], base, {"clavicle_l": 1 - arm, "upperarm_l": arm}, .013, "under", lambda p, z=z: p - (p[0], .056, z - .02), (.045, .045), (1, -1))

    def wing_cases(self):
        """What a beetle folds over its wings: two long tails, each of five shells, and short ones over the hips."""
        for a, wide, v0, v1, lift, colour in ((94, .074, .18, .42, .040, "cloth light"), (54, .062, .13, .34, .046, "cloth"), (94, .078, 0, .25, .052, "cloth"), (54, .068, 0, .20, .058, "cloth light")):
            def hip(u, v, a=a, v0=v0, lift=lift):
                p = self.on_trunk(a + math.degrees(u / .17), max(1.03 - v, .93), lift)
                return np.array((*p[:2], 1.03 - v)) + unit(from_axis(p)) * (.050 * smooth(0, .25, v) + .04 * smooth(.2, .45, v) + .05 * (v - v0))
            long_ = v1 - v0
            line = [(-wide, v0), (wide, v0), (wide * 1.06, v0 + long_ * .55), (0, v1), (-wide * 1.06, v0 + long_ * .55)]
            self.fabric([("edge", line), (colour, inset(line, .010))], hip, own_leg, .011, "under", sides=(1, -1))
        rows = ((0, .24, .150, .165), (.17, .40, .150, .160), (.33, .56, .140, .145), (.49, .71, .120, .115), (.64, .90, .092, .0))
        for k, (v0, v1, w0, w1) in list(enumerate(rows))[::-1]:
            def case(u, v, v0=v0, v1=v1, k=k):
                z = 1.035 - v
                q = u + .012 + .030 * smooth(.2, .9, v)
                p = self.on_trunk(180 - math.degrees(q / .17), max(z, .93), .040)
                o = unit((p[0], p[1] - .02, 0))
                return np.array((*p[:2], z)) + o * (.055 * smooth(0, .35, v) + .075 * smooth(.35, 1, v) + .022 * (v - v0) / (v1 - v0) - .004 * k + .010 * math.sin(math.pi * min(max(u / .17, 0), 1)))
            line = [(0, v0), (w0 * .96, v0), (w0 * 1.10, v0 + (v1 - v0) * .55), (w0 * 1.24, v1 + .006), (w1 * .86, v1 - .022), (w1 * .45, v1 + .010), (.004, v1 - .010)] if w1 else [(0, v0), (w0, v0), (w0 * 1.02, v0 + .11), (w0 * .62, v1 - .05), (.030, v1), (.004, v1 - .10)]
            eye = half_eye(.082, v0 + .125, .036, .024, .08) if k == 1 else lid(.072, v0 + .135, .028, .1) if k in (0, 2) else []
            if k == 3:
                eye = half_eye(.058, v0 + .125, .024, .016, .08)
            eye = [(c, [(x, 2 * (v0 + .125) - y) for x, y in s]) for c, s in eye]
            self.fabric([("edge", line), (("cloth", "cloth light")[k % 2], inset(line, .011)), *eye], case, own_leg, .011, "under", sides=(1, -1), step=(.045, .05))


def fine_line(rows, step=10):
    """As fine, for a line that is open."""
    made = []
    for (a, z), (b, y) in zip(rows, rows[1:]):
        n = max(math.ceil(abs(a - b) / step), math.ceil(abs(z - y) / .05), 1)
        made += [(a + (b - a) * i / n, z + (y - z) * i / n) for i in range(n)]
    return made + [rows[-1]]
