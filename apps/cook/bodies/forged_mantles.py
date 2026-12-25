"""Mantle, in three materials: over the left shoulder, with a torn hem. It is worn over the body's own clothes, so it lies further off. Metres."""
import math

import numpy as np

from figure import ARM_AT, spine
from forged_kit import Forge, half_eye, inset, lid, patch, tears
from kit import smooth, stroke, through, tube, unit
from narai_tools import UP, from_axis, hang

BOSS, ON_BOSS = np.array((.100, .236, 1.415)), {"spine_03": .8, "clavicle_l": .2}


def falls(p):
    """From the shoulders down the back, and from the hips on with both legs."""
    return hang(.22)(p) if p[2] < 1.03 else spine(min(p[2], 1.46))


def over_shoulder(p):
    """What lies over the left arm goes with it, more the further out it is."""
    far = smooth(.10, .26, p[0]) * smooth(1.10, 1.36, p[2])
    w = {n: s * (1 - far) for n, s in falls(p).items()}
    w["clavicle_l"] = w.get("clavicle_l", 0) + far * (1 - smooth(.16, .30, p[0]))
    w["upperarm_l"] = far * smooth(.16, .30, p[0])
    return w


def off_shoulder(p):
    """Outwards for the drape: from the arm under it, or from the back."""
    return np.array((0, p[1] - .065, p[2] - 1.40)) if p[0] > .16 and p[2] > 1.20 else from_axis(p) + UP * .06 * smooth(1.40, 1.50, p[2])


class Mantles(Forge):
    def drape(self, a, v, lift=.055, arm=.182, sleeve=0):
        """A cloth from the neck over the shoulder. a: 0 in front, 90 along the left arm, 180 behind. v: how far down it, from the root of the neck. arm: how far from the bone of the arm. sleeve: further off behind, where a wide sleeve hangs."""
        out = smooth(28, 78, a) * smooth(152, 102, a)            # along the arm, or down the body
        t = math.radians(a)
        root = np.array((.078 * math.sin(t), .032 - .084 * math.cos(t), 1.530))
        edge = self.on_trunk(a, 1.445, lift)                    # where it leaves the shoulder
        edge[2] += .035 + .040 * out
        first = .13
        if v < first:
            q = v / first
            return root + (edge - root) * q + UP * .030 * math.sin(math.pi * q)
        v = v - first
        down = self.on_trunk(a, max(1.445 - v, 1.08), lift + .012)
        down = np.array((*down[:2], 1.480 - v)) + unit(from_axis(down)) * (.080 * smooth(.35, 1.0, v) + .066 * smooth(-.02, .24, v) * smooth(95, 150, a) + .034 * smooth(.16, .95, v) * smooth(70, 120, a) * smooth(170, 130, a) + sleeve * (.17 * smooth(88, 105, a) * smooth(0, .12, v) + smooth(.22, .42, v) * smooth(92, 118, a) * smooth(180, 140, a)))      # over whatever a body has on its back
        side = math.sin(math.radians(min(max((a - 90) * 1.55, -88), 88)))
        x = edge[0] + v
        y, z = ARM_AT(min(x, .7))
        r = arm + .016 * v
        along = np.array((x, y + r * side * 1.1, z + r * math.sqrt(max(1 - side * side, 0)) - .10 * abs(side) ** 3 * (.5 + v)))
        return down * (1 - out) + along * out

    def boss(self, rings, k=16):
        """Round, on the left shoulder blade, at the same place in every material: there is room for a sign on it. rings: radius, how far back, and the colour from there inwards."""
        v = [BOSS + np.array((r * math.sin(t), y, r * math.cos(t))) for r, y, _ in rings for t in (2 * math.pi * i / k for i in range(k))]
        paint = [c for _, _, c in rings]
        self.f.add(v, [(r * k + i, r * k + (i + 1) % k, r * k + k + (i + 1) % k, r * k + k + i) for r in range(len(rings) - 1) for i in range(k)] + [tuple(range((len(rings) - 1) * k, len(rings) * k))],
                   [c for c in paint[:-1] for _ in range(k)] + [paint[-1]], ON_BOSS, lambda p: np.array((p[0] - BOSS[0], .5 * .05 + (.2 if p[1] > BOSS[1] - .001 else 0), p[2] - BOSS[2])))

    # ---------------------------------------------------------------- Road Cloth: half a blanket with a hood, pinned at the shoulder
    def road_mantle(self):
        k = .16

        def base(u, v):
            a = 90 + math.degrees(u / k)
            p = self.drape(a, v, sleeve=.105)
            return p + unit(from_axis(p) if not 60 < a < 120 else p - (p[0], .06, 1.40)) * .012 * math.sin(a / 11) * smooth(.12, .5, v)
        deg = lambda a: math.radians(a - 90) * k
        hem = (tears((deg(18), .34), (deg(62), .42), 2, .05, 3) + tears((deg(62), .42), (deg(112), .44), 3, .05, 8) + tears((deg(112), .50), (deg(150), .86), 2, .08, 5) + tears((deg(150), .92), (deg(190), 1.12), 3, .09, 2)
               + tears((deg(190), 1.02), (deg(222), .62), 2, .07, 6) + [(deg(224), .55)])
        line = [(deg(a), 0) for a in range(224, 17, -14)] + [(deg(18), 0)] + hem
        shapes = [("edge", line), ("cloth", inset(line, .016))]
        for points, thick, colour in (([(deg(160), .20), (deg(164), .50), (deg(170), .88)], .020, "cloth shade"), ([(deg(198), .18), (deg(200), .45), (deg(196), .80)], .017, "cloth shade"), ([(deg(136), .22), (deg(134), .42), (deg(139), .62)], .016, "cloth shade"),
                                      ([(deg(44), .14), (deg(46), .32)], .014, "cloth shade"), ([(deg(100), .18), (deg(104), .38)], .014, "cloth shade")):
            shapes.append((colour, stroke([tuple(np.array(points[0]) * (1 - t) + np.array(points[-1]) * t) if len(points) == 2 else tuple(sum(np.array(p) * w for p, w in zip(points, ((1 - t) ** 2, 2 * t * (1 - t), t * t)))) for t in (i / 8 for i in range(9))],
                                          lambda t, thick=thick: thick * math.sin(math.pi * min(max(t, .05), .95)))))
        shapes += patch("patch", deg(182), .72, .12, .13, .15) + patch("patch two", deg(208), .47, .085, .09, -.25)
        self.fabric(shapes, base, over_shoulder, .010, "lining", off_shoulder, step=(.045, .05))
        # a hood that was thrown back
        for z, y, r, thick, tall, lean, colour in ((1.500, .034, .112, .036, .030, .016, "cloth shade"), (1.535, .040, .110, .034, .036, .034, "cloth")):
            rows = []
            for i in range(29):
                a = 2 * math.pi * i / 28
                behind = .5 - .5 * math.cos(a)
                fat = .50 + 1.05 * behind + .08 * math.sin(4 * a + z * 9)
                c = np.array((r * math.sin(a), y - r * math.cos(a) * (1 + .22 * behind), z - lean * behind))
                rows.append((c, unit((math.sin(a), -math.cos(a), 0)) * thick * fat, UP * tall * fat))
            v, f = tube(rows, 8)
            self.f.add(v, f, [colour if i % 8 not in (1, 2) else "edge" for i in range(len(f))], {"spine_03": .9, "neck_01": .1}, lambda p, y=y, r=r, z=z: p - np.array((r * unit(p - (0, y, p[2]))[0], y + r * unit(p - (0, y, p[2]))[1], z)))
        self.across(("rope", "rope shade"), .0125)
        self.boss(((.050, -.075, "wood"), (.074, -.012, "wood"), (.074, 0, "edge"), (.064, .002, "cloth shade")))          # sewn over a disc of wood
        p = self.on_trunk(30, 1.43, .085)                        # a wooden pin
        self.end([p + (-.055, -.004, .030), p, p + (.060, .002, -.032)], .0095, ("wood",), {"spine_03": .8, "clavicle_l": .2}, n=5, k=6)

    def across(self, colours, r, lift=.048):
        """A cord from the left shoulder over the breast to the right side and back up behind."""
        points = [self.on_trunk(a, z, lift if -120 < a < 70 else .020) for a, z in ((62, 1.47), (30, 1.42), (0, 1.335), (-32, 1.24), (-66, 1.17), (-100, 1.15), (-134, 1.19), (-162, 1.27), (172, 1.36), (142, 1.44), (118, 1.47))]
        for turn, colour in zip((0, math.pi), colours):
            rows, n = [], 60
            c = through(points, [i / n for i in range(n + 1)])
            for i, p in enumerate(c):
                along, o = unit(c[min(i + 1, n)] - c[max(i - 1, 0)]), unit(from_axis(p))
                up = np.cross(along, o)
                t = i * .9 + turn
                rows.append((p + (o * math.cos(t) + up * math.sin(t)) * r * .6, o * r * .75, up * r * .75))
            v, f = tube(rows, 5, closed=True)
            self.f.add(v, f, colour, lambda p: spine(p[2]))

    # ---------------------------------------------------------------- Lantern Paper: one folded wing of a crane
    def paper_mantle(self):
        root = np.array((.105, .150, 1.415))
        # degrees from straight down towards the left, length, half width, how far back its tip stands
        feathers = ((-13, .80, .050, .060), (0, .98, .058, .075), (11, .93, .058, .100), (22, .76, .056, .125), (37, .55, .054, .150), (60, .37, .048, .165), (120, .38, .046, .120), (143, .52, .050, .090), (163, .47, .044, .055))
        for n, (turn, long_, wide, back) in enumerate(feathers):
            t = math.radians(turn)
            way, side = np.array((math.sin(t), 0, -math.cos(t))), np.array((math.cos(t), 0, math.sin(t)))
            lift = .008 * n if turn < 90 else .030 - .008 * (n - 6)
            sleeve = .085 if 0 <= turn < 60 else 0
            start = root + way * (.02 if turn < 90 else .0) + (0, lift, 0)

            def place(s, q, way=way, side=side, long_=long_, wide=wide, back=back, start=start, turn=turn, sleeve=sleeve):
                w = wide * (.35 + .65 * smooth(0, .35, q)) * (1 if q < .72 else 1 - .9 * (q - .72) / .28)
                return start + way * long_ * q + side * w * s + np.array((0, back * q ** 1.3 + (.045 * smooth(0, .25, q * long_) if turn < 90 else 0) + sleeve * smooth(.22, .46, q * long_) + (.018 if abs(s) > .5 else -.004) * (-1 if abs(s) > .5 else 1) * (1 - .6 * q), 0))
            qs = (0, .16, .34, .54, .72, .80 if n % 3 else .76)
            tip = .88 if n % 3 == 1 else 1.0                      # some have lost theirs
            lines = [[place(s, q) for q in qs] + [place(s * .8, min(tip, .93) - (.05 if s < 0 else 0)) if abs(s) > .5 else place(0, tip)] for s in (-1, 0, 1)]
            weights = falls if turn < 90 else {"spine_03": .8, "clavicle_l": .2}
            self.folds(lines, weights, lambda p: np.array((0, 1.0, 0)), hem=2, wide=.005, inner="cloth shade")
        # folds over the shoulder
        lines = []
        for i in range(13):
            a = 22 + 128 * i / 12
            deep = .010 if i % 2 == 0 else -.008
            line = []
            for v in (.035, .10, .17, .25, .325 if i % 2 == 0 else .305, .350 if i % 2 == 0 else .325):
                p = self.drape(a, v, .058, .166)
                line.append(p + unit((0, p[1] - .05, p[2] - 1.36)) * deep * (.4 + 2.2 * v))
            lines.append(line)
        self.folds(lines, over_shoulder, lambda p: np.array((p[0] * .3, p[1] - .05, p[2] - 1.36)), hem=1, wide=.0045)
        self.boss(((.076, -.030, "edge shade"), (.076, 0, "edge"), (.058, .002, "glow"), (.052, .004, "cloth")), 6)       # a knot of paper where the wing begins
        self.across(("cord", "cord two"), .0105)

    # ---------------------------------------------------------------- Learned Shell: a shoulder like a beetle's, and a long body of many joints down the back
    def shell_mantle(self):
        # skin that was shed, under everything
        k = .16
        deg = lambda a: math.radians(a - 90) * k
        line = [(deg(a), 0) for a in range(204, 27, -14)] + [(deg(28), 0)] + tears((deg(28), .20), (deg(112), .30), 3, .05, 3) + tears((deg(112), .40), (deg(152), .66), 2, .16, 4) + tears((deg(152), .74), (deg(204), .46), 3, .17, 7) + [(deg(204), .30)]
        self.fabric([("cloth shed light", line), ("cloth shed", inset(line, .010))], lambda u, v: self.drape(90 + math.degrees(u / k), v, .046, .118), over_shoulder, .007, "lining", off_shoulder, step=(.05, .06))
        # three shells over the shoulder, the last one next to the neck
        for n, (x0, x1, r0, r1, z, arm, tip) in enumerate(((.260, .430, .088, .112, 1.438, .92, .026), (.165, .345, .100, .136, 1.436, .60, .034), (.070, .262, .108, .160, 1.432, .20, .046))):
            def base(u, x, x0=x0, x1=x1, r0=r0, r1=r1, z=z):
                t, a = (x - x0) / (x1 - x0), u / .13
                r = r0 + (r1 - r0) * math.sin(min(max(t, 0), 1) * math.pi * .62)
                return np.array((x, .056 - r * .95 * math.sin(a), z + r * math.cos(a) + .022 * max(t - .6, 0)))
            w, long_ = .13 * 1.86, x1 - x0
            line = [(-w * .85, x0), (w * .85, x0), (w, x0 + long_ * .45), (w * .74, x1 - long_ * .08), (w * .30, x1 - .004), (0, x1 + tip), (-w * .30, x1 - .004), (-w * .74, x1 - long_ * .08), (-w, x0 + long_ * .45)]
            eye = [(c, [(b, a) for a, b in s]) for c, s in half_eye(x0 + long_ * .62, .030, .044, .032)] if n == 2 else [(c, [(b, a) for a, b in s]) for c, s in lid(x0 + long_ * .70, .045 * (1 if n else -1), .026)]
            self.slab([("edge", line), (("cloth", "cloth", "cloth light")[n], inset(line, .013)), *eye], base, {"clavicle_l": 1 - arm, "upperarm_l": arm}, .014, "under", lambda p, z=z: p - (p[0], .056, z - .02), (.045, .045), (1,))
        # a comb of thorns on it
        for x, y, tall, lean in ((.115, -.020, .115, -.010), (.135, .055, .170, .020), (.150, .130, .120, .060)):
            a = np.array((x, y, 1.560 - abs(y - .055) * .45))
            self.spike([a, a + (lean * .3 + .008, .006, tall * .5), a + (.045, lean, tall)], .026, "edge", {"clavicle_l": .8, "upperarm_l": .2}, (1,), .016, np.array((0, 1.0, .2)), (0, .3, .65, 1))
        self.boss(((.080, -.060, "edge"), (.074, -.018, "cloth light"), (.066, 0, "cloth light"), (.058, .002, "cloth shade")), 9)
        # joints down the back, each with two legs of its own
        n = 9
        path = lambda t: np.array((.085 * (1 - t) ** 2 + .050 * math.sin(t * math.pi * 1.5) * t, 0, 1.440 - .98 * t))
        for i in range(n)[::-1]:
            t0, t1 = i / n, (i + 1.35) / n
            half = (.105 if i else .085) * (1 - .62 * (i / (n - 1)) ** 1.3)

            def joint(u, v, i=i, t0=t0, t1=t1):
                t = t0 + (t1 - t0) * v
                c = path(t)
                p = self.on_trunk(180 - math.degrees(c[0] / .13), max(c[2], .98), .074)
                return np.array((c[0] + u, p[1] + .062 * smooth(.02, .24, t) + .05 * smooth(.45, 1, t) + .016 * v - 1.9 * u * u, c[2]))
            shape = [(-half * .72, 0), (half * .72, 0), (half, .40), (half * 1.42, .92), (half * .62, .80), (0, 1.0), (-half * .62, .80), (-half * 1.42, .92), (-half, .40)]
            small = [(x * (1 - .010 / max(half, .03)), .07 + v * .82) for x, v in shape]
            eye = [(c, [(x, -y / .145) for x, y in s]) for c, s in (half_eye(0, -.062, .036, .024) if i == 3 else lid(0, -.062, .024) if i in (1, 5) else [])]
            self.fabric([("edge", shape), (("cloth", "cloth light")[i % 2], small), *eye], joint, falls, .012, "under", lambda p: np.array((0, 1.0, 0)), (.04, .25), near=.004, egg=.2)
        end = path(1.02)
        p = self.on_trunk(180, .98, .074)
        for s in (1, -1):
            self.spike([(end[0] + s * .008, p[1] + .10, end[2] + .02), (end[0] + s * .045, p[1] + .13, end[2] - .06), (end[0] + s * .012, p[1] + .16, end[2] - .16)], .020, "edge", falls, (1,), .013, np.array((0, 1.0, 0)), (0, .3, .65, 1))
        # small plates over the breast hold it
        for i in range(6):
            a, z = 46 - 20 * i, 1.405 - .036 * i
            def small_(u, v, a=a, z=z):
                return self.on_trunk(a + math.degrees(u / .13), z + v - .24 * u, .044 + .006 * (i % 2))
            line = [(-.034, .030), (.026, .034), (.034, -.006), (.022, -.036), (-.030, -.032), (-.040, 0)]
            self.fabric([("edge", line), (("cloth", "cloth light")[i % 2], inset(line, .008))], small_, lambda p: spine(p[2]), .010, "under", step=(.03, .03))
