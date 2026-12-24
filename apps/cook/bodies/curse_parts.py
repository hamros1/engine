"""What the curse users are made of: cloth with a lining, paper with seals, bandages, and a body to hang them on. Metres."""
import math

import numpy as np

from figure import ARM_AT, FOOT, Body, arm_weights, flat, leg_weights, spine
from kit import bands, draw, lock, rings, smooth, stroke, through, tube, unit

SHORT = (0, .35, .7, 1)
FIVE = (0, .25, .5, .75, 1)


def hang(soft):
    """What hangs from the hips: pelvis at the belt, then the thighs, and below the knee partly the calves.
    soft: how wide the cloth between the legs is that belongs to both."""
    def weights(p):
        leg, low = smooth(1.03, .82, p[2]) * .96, smooth(.62, .32, p[2]) * .75
        left = smooth(-soft, soft, p[0]) if soft else float(p[0] >= 0)
        return {"pelvis": 1 - leg, "thigh_l": leg * (1 - low) * left, "calf_l": leg * low * left,
                "thigh_r": leg * (1 - low) * (1 - left), "calf_r": leg * low * (1 - left)}
    return weights


def from_axis(p):
    return np.array((p[0], p[1] - .02, 0))


SEAL = [    # x from -1 to 1, y from 0 at the top to 1. Strokes of a brush, not writing
    ([(-.86, .10), (-.40, .02), (.30, .06), (.90, .00)], .22), ([(-.90, .32), (-.40, .17), (.35, .16), (.88, .29)], .19),
    ([(-.90, .32), (-.45, .44), (.30, .46), (.92, .27)], .15), ([(-.02, .23), (.05, .30), (-.03, .39)], .30),
    ([(.04, .50), (-.12, .64), (.14, .78), (-.04, 1.0)], .24), ([(-.30, .56), (-.82, .62), (-.72, .78), (-.50, .90)], .18), ([(.36, .54), (.80, .66), (.46, .76), (.84, .92)], .18)]


def seal(place, brush, only=None):
    """The red strokes that all of the order wear. place: from the seal's x and y to the drawing. brush: how thick, in metres."""
    shapes = []
    for i in only or range(len(SEAL)):
        points, thick = SEAL[i]
        line = through(points, [k / 5 for k in range(6)])
        width = lambda t, w=thick: brush * w * (.35 + .75 * math.sin(math.pi * min(t * .8 + .22, 1))) + .0008
        shapes.append(("seal", stroke([place(*q) for q in line], width)))
    return shapes


class Order(Body):
    # -------------------------------------------------------------- cloth
    def sheet(self, place, wide, long_, nu, nv, outer, inner, weights, out=from_axis, shapes=(), thick=.006, closed=False, rim=None):
        """Cloth with a lining. place: from s (-1 to 1 across) and t (0 to 1 down) to the body. shapes: in metres, across and down."""
        clamp = lambda x, lo: min(max(x, lo), 1)

        def normal(s, t, e=.004):
            a, b = place(clamp(s + e, -1), t) - place(clamp(s - e, -1), t), place(s, clamp(t + e, 0)) - place(s, clamp(t - e, 0))
            return unit(np.cross(a, b))
        way = 1 if np.dot(normal(0, .5), out(place(0, .5))) >= 0 else -1
        us, vs = [wide * (i / nu - .5) for i in range(nu + 1)], [long_ * j / nv for j in range(nv + 1)]
        points = [(u, v) for v in vs for u in us]
        edge = [j in (0, nv) or i in (0, nu) for j in range(nv + 1) for i in range(nu + 1)]
        flat, faces, colours, _ = draw(points, edge, shapes, lambda u, v: (u, v, 0), .007)
        turned = []
        for f in faces:
            a, b, c = (flat[i] for i in f[:3])
            turned.append(f if ((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])) * way > 0 else f[::-1])
        at = lambda u, v: (np.array(place(clamp(2 * u / wide, -1), clamp(v / long_, 0)), float), normal(clamp(2 * u / wide, -1), clamp(v / long_, 0)) * way)
        v, n = (list(x) for x in zip(*(at(p[0], p[1]) for p in flat)))
        colours = [outer if c == "ground" else c for c in colours]
        ground = [at(*p) for p in points]
        first, k = len(v), nu + 1
        v += [p - m * thick for p, m in ground]
        n += [-m for _, m in ground]
        for j in range(nv):
            for i in range(nu):
                q = (first + j * k + i, first + j * k + i + 1, first + j * k + k + i + 1, first + j * k + k + i)
                turned.append(q[::-1] if way > 0 else q)
                colours.append(inner)
        loop = [(i, i + 1) for i in range(nu)] + [(nv * k + i + 1, nv * k + i) for i in range(nu)]
        if not closed:
            loop += [(j * k + nu, j * k + k + nu) for j in range(nv)] + [(j * k + k, j * k) for j in range(nv)]
        again = len(v)
        v += [p for p, _ in ground]
        n += [m for _, m in ground]
        for a, b in loop:
            q = (again + b, again + a, first + a, first + b)
            turned.append(q if way > 0 else q[::-1])
            colours.append(rim or outer)
        self.f.add(v, turned, colours, weights, None, n)

    def paper(self, path, width, weights, out, brush=.9, only=None, nv=5):
        """A strip of paper along a path, a little bent across, with a seal on it. It is stiff: all of its width goes with its middle."""
        heights = np.array([p[2] for p in through(path, [i / 40 for i in range(41)])])
        line = through(path, [i / 40 for i in range(41)])
        held = lambda p: weights(line[int(np.argmin(abs(heights - p[2])))])
        long_ = sum(np.linalg.norm(np.subtract(b, a)) for a, b in zip(path, path[1:]))

        def place(s, t):
            p, q = through(path, (max(t - .02, 0), min(t + .02, 1)))
            up = unit(out((p + q) / 2))
            side = unit(np.cross(q - p, up))
            return through(path, (t,))[0] + side * s * width / 2 - up * .06 * width * s * s
        marks = seal(lambda x, y: (x * width * .40, long_ * (.06 + .86 * y)), width * brush, only)
        self.sheet(place, width, long_, 2, nv, "paper", "paper shade", held, out, marks, .005)

    def ring(self, z, tall, lift, colour):
        """A belt that stands off the body."""
        rows, k = [], 24
        for up, far in ((-.5, -.004), (-.5, lift), (.5, lift), (.5, -.004)):
            rows.append([self.on_trunk(math.degrees(2 * math.pi * i / k), z) + (0, 0, up * tall) for i in range(k)])
            rows[-1] = [p + unit(from_axis(p)) * far for p in rows[-1]]
        v = [p for r in rows for p in r]
        f = [(r * k + i, r * k + (i + 1) % k, (r + 1) % 4 * k + (i + 1) % k, (r + 1) % 4 * k + i) for r in range(4) for i in range(k)]
        self.f.add(v, f, colour, lambda p: spine(p[2]))

    def knot(self, at, out, weights, size, drop=2.2):
        """The knot of the order: two loops and two ends of a red cord."""
        at, up = np.array(at, float), unit(out)
        side = unit(np.cross((0, 0, 1), up))
        for s in (1, -1):
            loop = [at, at + side * s * size * .7 + up * size * .22 + (0, 0, size * .55), at + side * s * size * 1.35 + up * size * .2 + (0, 0, size * .05), at + side * s * size * .3 + (0, 0, -size * .22)]
            v, f = lock(loop, size * .17, size * .15, lambda p: up, FIVE, peak=.4, root=.7, tip=.35, dent=.8)
            self.f.add(v, f, "cord", weights)
            end = [at, at + side * s * size * .35 + up * size * .20 + (0, 0, -size * .7), at + side * s * size * (.5 + .2 * s) + up * size * .12 + (0, 0, -size * (drop + .4 * s))]
            v, f = lock(end, size * .17, size * .14, lambda p: up, SHORT, peak=.2, root=.7, tip=.3, dent=.8)
            self.f.add(v, f, "cord", weights)
        self.ball(at + up * size * .12, size * .28, "cord", weights)

    def ball(self, at, r, colour, weights, k=6):
        rows = [((*at[:2], at[2] + r * math.sin(a)), (0, -r * math.cos(a), 0), (r * math.cos(a), 0, 0)) for a in (-1.25, -.45, .45, 1.25)]
        v, f = tube(rows, k, closed=True)
        self.f.add(v, f, colour, weights)

    # -------------------------------------------------------------- the drawing on the trunk. Its seam is behind the left arm, so front and back are free
    def on_front(self, x, z, back=False):
        lo, hi = 0.0, 90.0
        for _ in range(24):
            m = (lo + hi) / 2
            lo, hi = (m, hi) if self.on_trunk(180 - m if back else m, z)[0] < abs(x) else (lo, m)
        a = math.copysign(lo, x)
        return flat([(180 - a if back else 360 + a, z)])[0]

    def on_back(self, x, z):
        return self.on_front(x, z, True)

    @staticmethod
    def around(low, high):
        """A band all the way around, between two heights, or two functions of the angle."""
        low, high = (h if callable(h) else (lambda a, h=h: h) for h in (low, high))
        angles = range(120, 481, 15)
        return flat([(a, low(a)) for a in angles] + [(a, high(a)) for a in reversed(angles)])

    # -------------------------------------------------------------- limbs
    def bandage(self, centre, size, start, end, turns, axis, weights, lean=.35, lift=.007):
        """Wound cloth: every turn lies with its edge over the one before. centre and size: functions of the way along the axis (0: x, 2: z)."""
        rows, step, k = [], (end - start) / turns, 8
        for i in range(turns):
            tilt = step * lean * (1 if i % 2 else -1)
            rows += [(start + step * i, lift * (1.25 if i % 3 == 1 else .8), tilt), (start + step * (i + .93), .001, -tilt * .6)]
        v = []
        for at, up, tilt in rows:
            for i in range(k):
                t = 2 * math.pi * i / k
                a, b = size(at)
                p = np.array(centre(at), float)
                p[1] -= (a + up) * math.cos(t)
                p[2 - axis] += (b + up) * math.sin(t)
                p[axis] += tilt * math.cos(t + .7)
                v.append(p)
        f = rings(len(rows) - 1, k)
        colours = bands(["paper" if r % 2 == 0 else "paper shade" for r in range(len(rows) - 1)], k)
        f += [tuple(range(k)), tuple(range(len(v) - k, len(v)))]
        self.both(v, f, colours + ["paper", "paper"], weights)

    def forearms(self, start, end=.765, turns=8):
        self.bandage(lambda x: (x, *ARM_AT(x)), lambda x: self.arm_size(min(x, .745)), start, end, turns, 0, arm_weights)

    def shins(self, start, end, turns):
        self.bandage(lambda z: (*self.leg_size(max(z, .12))[:2], z), lambda z: self.leg_size(max(z, .12))[:1:-1], start, end, turns, 2, leg_weights, lift=.009, lean=.3)

    def feet(self):
        rows = [list(r) for r in FOOT]
        rows[2][1], rows[2][3], rows[3][1], rows[3][3] = .042, .118, .040, .112
        self.foot(lambda r, i: "sole" if i in (6, 7, 8) else "boot", rows)
