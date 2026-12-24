"""What the two robbers of the old road share: masks of lacquered wood, straw capes, rope, bells and bare hands. Metres; heads in the unit of head.py."""
import math

import numpy as np

from curse_parts import Order, from_axis
from figure import ARM_AT, LOOP, arm_weights, fingers, palm_weights, spine
from head import CENTRE, HELD, put
from kit import curve, draw, lock, rings, smooth, through, tube, unit
from machine_parts import Machine, on_arm


class Mask:
    """A hollow face of wood. Each row: share of the way down, y and z of its ridge, y and z of its edge at the side, half its width, and how square it is."""
    def __init__(self, rows, wide, long_):
        self.rows, self.wide, self.long = curve(rows), wide, long_

    def head(self, s, t):
        y, z, back, low, w, n = self.rows(t)
        a = math.pi / 2 * min(max(s, -1), 1)
        x, q = abs(math.sin(a)) ** (2 / n), 1 - max(math.cos(a), 0) ** (2 / n)
        return np.array((math.copysign(w * x, s), y + (back - y) * q, z + (low - z) * q))

    def place(self, s, t):
        return put(self.head(s, t))

    def st(self, s, t):
        """From shares of the mask to its drawing."""
        return self.wide * s / 2, self.long * t

    def xz(self, x, z):
        """What is seen from the front at this place, on the drawing."""
        def across(t):
            w, n = self.rows(t)[4:]
            return math.copysign(math.asin(min(abs(x) / w, 1) ** (n / 2)) / (math.pi / 2), x)
        lo, hi = 0.0, 1.0
        for _ in range(26):
            t = (lo + hi) / 2
            lo, hi = (t, hi) if self.head(across(t), t)[2] > z else (lo, t)
        return self.st(across(t), t)


def teeth(mask, line, tall, n, ends=.45):
    """A drawn grin. line: from -1 to 1 across to the share down the mask, s and t; tall: of a tooth, in shares. Pale teeth with dark gaps, on dark gums."""
    row = lambda up, lo=-1, hi=1, k=24: [mask.st(line(u)[0], line(u)[1] + up * tall * (ends + (1 - ends) * (1 - u * u))) for u in np.linspace(lo, hi, k)]
    shapes = [("mask dark", row(-.82) + row(.80)[::-1])]
    for i in range(n):
        a, b = -.95 + 1.9 * i / n, -.95 + 1.9 * (i + 1) / n
        gap = (b - a) * .07
        shapes.append(("tooth", row(-.56, a + gap, b - gap, 4) + row(.52, a + gap, b - gap, 4)[::-1]))
    return shapes


def draped(p):
    """Lies on the shoulders and goes with the arms where it covers them."""
    x, s = abs(p[0]), "_l" if p[0] >= 0 else "_r"
    high = smooth(1.20, 1.44, p[2])            # what hangs below the arm stays with the body, or it would swing in through it
    arm, reach = smooth(.06, .21, x) * (.35 + .65 * high), smooth(.15, .30, x) * high
    w = {n: v * (1 - arm) for n, v in spine(max(p[2], 1.24)).items()}
    w["clavicle" + s] = arm * (1 - reach)
    w["upperarm" + s] = arm * reach
    return w


class Robber(Order, Machine):
    def wooden(self, mask, colour, shapes, nu=16, nv=13):
        away = lambda p: p - put(CENTRE)
        self.sheet(mask.place, mask.wide, mask.long, nu, nv, colour, "mask dark", HELD, away, shapes, .005, rim="mask dark")

    # -------------------------------------------------------------- straw
    def straw(self, at, angles, rows, weights, seed=1, wide=.030):
        """A cape of bundles that lie over each other. at: from the angle and the share of the way down to the surface.
        rows: where a row begins and ends, how far off it stands at its end, how many bundles."""
        rng = np.random.default_rng(seed)
        first, last = angles
        for t0, t1, off, n in rows:
            for i in range(n):
                a = first + (last - first) * (i + .5 + rng.uniform(-.25, .25)) / n
                end = t1 * rng.uniform(.86, 1.10)
                lean = rng.uniform(-5, 5)
                p, q = (at(a + d, t) + self.off(at, a + d, min(t, 1)) * far for d, t, far in ((0, t0, .003), (lean, end, off * rng.uniform(.7, 1.3))))
                along = unit(q - p)
                up = self.off(at, a + lean / 2, (t0 + end) / 2)
                side = unit(np.cross(along, up))
                w, cut = wide * rng.uniform(.8, 1.2), rng.uniform(-.022, .022)
                # a flat bundle, bound narrow above, its end torn in two points
                front = [p - side * w * .32, p + up * .010, p + side * w * .32,
                         q - side * w * .5 + along * cut, q + up * .008 - along * .034, q + side * w * .5 - along * cut]
                v = front + [p - up * .004, q - up * .006 - along * .034]
                f = [(0, 1, 4, 3), (1, 2, 5, 4), (0, 3, 7, 6), (6, 7, 5, 2), (3, 4, 7), (4, 5, 7), (0, 6, 1), (1, 6, 2)]
                colour = ("straw", "straw", "straw light", "straw dark")[int(rng.integers(4))]
                self.f.add(v, f, [colour] * 2 + ["straw dark"] * 6, weights)

    @staticmethod
    def off(at, a, t):
        t = min(max(t, .03), .97)
        n = unit(np.cross(at(a + 2, t) - at(a - 2, t), at(a, t + .02) - at(a, t - .02)))
        return n if np.dot(n, at(a, t) - np.array((0, .03, 1.30))) >= 0 else -n

    def cord(self, points, r, colours, weights, steps, k=6, turn=.55, closed=False):
        """A rope of three strands, laid around each other. colours: the strands, and between them."""
        ts = [i / steps for i in range(steps + 1)]
        c = through(points, ts)
        v = []
        side = None
        for i, p in enumerate(c):
            a, b = c[i - 1 if i else (-2 if closed else 0)], c[i + 1 if i < steps else (1 if closed else -1)]
            along = unit(b - a)
            side = unit(np.cross(along, (0, 0, 1) if abs(along[2]) < .8 else (0, 1, 0)))
            up = np.cross(side, along)
            for j in range(k):
                t = 2 * math.pi * j / k + i * turn
                v.append(p + (side * math.cos(t) + up * math.sin(t)) * r * (1.10 if j % 2 else .84))
        f = rings(steps, k) + ([] if closed else [tuple(range(k)), tuple(range(len(v) - k, len(v)))])
        paint = [colours[0] if (j // 2) % 3 else colours[1] for _ in range(steps) for j in range(k)] + ([] if closed else [colours[1]] * 2)
        self.f.add(v, f, paint, weights)

    def ribbon(self, path, width, weights, colour, dark, nv=6, out=from_axis):
        """A loose end of cloth along a path, frayed below. All of its width goes with its middle."""
        line = through(path, [i / 40 for i in range(41)])
        heights = np.array([p[2] for p in line])
        held = lambda p: weights(line[int(np.argmin(abs(heights - p[2])))])
        long_ = sum(np.linalg.norm(b - a) for a, b in zip(line, line[1:]))

        def place(s, t):
            t = t * (1 - .13 * (1 - abs(s)) * smooth(.7, 1, t) - .05 * smooth(.7, 1, t) * (s > 0))
            p, q = through(path, (max(t - .02, 0), min(t + .02, 1)))
            up = unit(out((p + q) / 2))
            return through(path, (t,))[0] + unit(np.cross(q - p, up)) * s * width * (.62 + .38 * smooth(0, .5, t)) / 2 + up * .012 * math.sin(t * 9 + s)
        self.sheet(place, width, long_, 2, nv, colour, dark, held, out, (), .005)

    # -------------------------------------------------------------- arms with a drawing on the skin
    def inked(self, shapes, first, ground="skin", sides=(1, -1), more=lambda x: 0):
        """The arm from the ring at first to the wrist, with a drawing on it. shapes: in degrees (0 behind, 90 above, 180 in front) and x."""
        scale = .045 * math.pi / 180
        turns = sorted(math.degrees(math.atan2((h - 1.431) / .059, (a - 90) / 30)) for a, h in LOOP)
        turns = [t for t in turns if t >= -90.01] + [t + 360 for t in turns if t <= -89.99]
        xs = [x for x in (.25, .28, .32, .36, .40, .425, .444, .466, .488, .51, .55, .60, .65, .70, .74) if x > first + .005]
        spots = [(a * scale, x) for x in [first] + xs for a in turns]
        edge = [x in (first, .74) or a in (turns[0] * scale, turns[-1] * scale) for a, x in spots]

        def place(u, x):
            t = u / scale * math.pi / 180
            y, z = ARM_AT(x)
            deep, tall = self.arm_size(x) + more(x)
            return np.array((x, y + deep * math.cos(t), z + tall * math.sin(t)))
        v, f, c, _ = draw(spots, edge, [(k, [(a * scale, x) for a, x in s]) for k, s in shapes], place, .008)
        self.both([np.array(p) for p in v], f, [ground if q == "ground" else q for q in c], arm_weights, lambda p: p - np.array((p[0], *ARM_AT(p[0]))), "body", sides)

    def bare_hands(self, big, palm, finger, tip):
        """big: 1 for a hand of the example, more for a fist. The joints stay where they are."""
        rows = [((.728, .066, 1.4408), .023, .017), ((.752, .067, 1.4405), .028, .016), ((.785, .068, 1.440), .036, .0155), ((.825, .069, 1.440), .039, .014), ((.862, .070, 1.440), .037, .010)]
        v, f = tube([(c, (0, a * (1 + .5 * (big - 1)), 0), (0, 0, b * big)) for c, a, b in rows], 8, 2.6, math.pi / 8, True)
        self.both(v, f, palm, palm_weights)
        for name, at, r, across, up in fingers():
            self.finger(name, at, across * r * (1 + .6 * (big - 1)), up * r * big, [finger] * 10 + [tip] * 10 + [finger, tip])

    def cuff(self, x0, x1, more, colour, rivets=0, k=12):
        """A band of iron around the forearm."""
        rows = []
        for x, m in ((x0, -.004), (x0, more), (x1, more), (x1, -.004)):
            d, t = self.arm_size(min(max(x, x0), x1)) + m
            rows.append(((x, *ARM_AT(x)), (0, d, 0), (0, 0, t)))
        v, f = tube(rows, k)
        f += [(3 * k + i, 3 * k + (i + 1) % k, (i + 1) % k, i) for i in range(k)]
        self.both(v, f, colour, {"lowerarm_l": 1})
        at = on_arm(lambda x: self.arm_size(x) + more)
        for i in range(rivets):
            p = at(360 * i / rivets + 20, (x0 + x1) / 2)
            out = unit(p - np.array((p[0], *ARM_AT(p[0]))))
            self.turned(p - out * .003, out, [(0, .0100), (.008, .0080), (.011, 0)], "iron light", {"lowerarm_l": 1}, 4)

    def fur(self, rows, colours, seed=3):
        """Shaggy bundles around the shin. rows: height, how far off the leg, how long, how many."""
        rng = np.random.default_rng(seed)
        for r, (z, off, long_, n) in enumerate(rows):
            x, y, w, d = self.leg_size(z)
            for i in range(n):
                a = 2 * math.pi * (i + (r % 2) * .5) / n
                out = np.array((math.sin(a), -math.cos(a), 0))
                p = np.array((x, y, z)) + out * (w + off * .5, d + off * .5, 0)
                l = long_ * rng.uniform(.85, 1.2)
                q = [p, p + out * off * 1.0 - (0, 0, l * .5), p + out * off * .65 + (rng.uniform(-.01, .01), 0, -l)]
                v, f = lock(q, (w + off) * 3.6 / n, .017, lambda _, out=out: out, (0, .5, 1), peak=.4, root=.8, tip=.8, dent=.5)
                self.both(v, f, colours[int(rng.integers(len(colours)))], {"calf_l": 1})
