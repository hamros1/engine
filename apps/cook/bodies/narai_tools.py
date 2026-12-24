"""What Narai is built with: plates with a drawing on them, eyes shut and open, limbs with a drawing, horns, coarse hair, stuck weapons. Metres."""
import math

import numpy as np

from figure import LOOP, Body, arm_weights, spine
from kit import bands, draw, lock, rings, smooth, stroke, through, tube, unit, without_ground

UP = np.array((0, 0, 1.0))


def from_axis(p):
    return np.array((p[0], p[1] - .02, 0))


def dense(line, step):
    """An outline with corners enough to follow a bent surface."""
    made = []
    for a, b in zip(line, line[1:] + line[:1]):
        n = max(math.ceil(max(abs(b[0] - a[0]) / step[0], abs(b[1] - a[1]) / step[1]) - 1e-6), 1)
        made += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    return made


def inset(line, d):
    """The outline moved inwards, for a plate inside its own edge."""
    p = np.array(line, float)
    after, before = np.roll(p, -1, 0), np.roll(p, 1, 0)
    turn = 1 if np.sum(p[:, 0] * after[:, 1] - p[:, 1] * after[:, 0]) > 0 else -1
    made = []
    for a, b, c in zip(before, p, after):
        m, n = unit(b - a), unit(c - b)
        m, n = np.array((-m[1], m[0])) * turn, np.array((-n[1], n[0])) * turn
        h = unit(m + n)
        made.append(tuple(b + h * d / max(np.dot(h, n), .45)))
    return made


def mirrored(line):
    """The right half of an outline from its upper middle to its lower middle, and the left one."""
    return line + [(-x, y) for x, y in line[::-1] if abs(x) > 1e-6]


def turned(points, at, tilt):
    s, k = math.sin(tilt), math.cos(tilt)
    return [(at[0] + x * k - y * s, at[1] + x * s + y * k) for x, y in points]


def almond(a, b, n=5):
    up = [(a * (2 * i / n - 1), b * (1 - abs(2 * i / n - 1) ** 1.7)) for i in range(n + 1)]
    return up + [(x, -y * .85) for x, y in up[-2:0:-1]]


def open_eye(x, y, a, b, tilt=0.0, lid="flesh dark"):
    """An eye that burns. a and b: half its width and height."""
    slit = [(b * .20 * math.sin(t), b * .74 * math.cos(t)) for t in (math.pi * i / 3 for i in range(6))]
    ring = [(b * .80 * math.sin(t), b * .80 * math.cos(t)) for t in (math.pi * i / 5 for i in range(10))]
    return [(c, turned(p, (x, y), tilt)) for c, p in ((lid, almond(a * 1.42, b * 1.75)), ("ember", almond(a * 1.14, b * 1.25)), ("burn", almond(a, b)), ("ember", ring), ("line", slit))]


def shut_eye(x, y, a, tilt=0.0, thick=.13, lashes=3, sag=.36):
    """An eyelid that is closed: a hanging line with lashes."""
    line = [(a * t, -a * sag * (1 - t * t)) for t in (-1, -.6, -.2, .2, .6, 1)]
    made = [("slit", stroke(turned(line, (x, y), tilt), lambda t: a * thick * 2 * (.25 + math.sin(math.pi * min(max(t, .02), .98)))))]
    for i in range(lashes):
        t = (i - (lashes - 1) / 2) * 1.05 / max(lashes - 1, 1)
        top = (a * t, -a * sag * (1 - t * t))
        made.append(("slit", stroke(turned([top, (top[0] + a * .22 * t, top[1] - a * .42)], (x, y), tilt), lambda q: a * thick * 1.3 * (1 - q) + a * .02)))
    return made


def crack(points, width):
    """A black crack with red light in it."""
    line = [tuple(p) for p in points]
    return [("line", stroke(line, lambda t: width * (1.15 - t) + .002)), ("glow", stroke(line, lambda t: width * .48 * (1.1 - t) + .0006))]


def hang(soft):
    """What hangs from the hips. soft: how wide the part between the legs is that belongs to both."""
    def weights(p):
        leg, low = smooth(1.02, .82, p[2]) * .97, smooth(.60, .30, p[2]) * .55
        left = smooth(-soft, soft, p[0])
        return {"pelvis": 1 - leg, "thigh_l": leg * (1 - low) * left, "calf_l": leg * low * left, "thigh_r": leg * (1 - low) * (1 - left), "calf_r": leg * low * (1 - left)}
    return weights


def mane_weights(p):
    """Long hair goes with the head at its root, and lies along the back below."""
    h = smooth(1.46, 1.66, p[2])
    w = {n: s * (1 - h) for n, s in spine(p[2]).items()}
    w["Head"] = h
    return w


def long_mane(p):
    """The same for hair that reaches the thighs."""
    return mane_weights(p) if p[2] > .9 else hang(.12)((p[0], p[1], .5 * (p[2] + .9) + .05))


class Tools(Body):
    def slab(self, shapes, base, weights, thick=.012, inner="under", out=from_axis, step=(.05, .05), sides=(1, -1), near=.008, coarse=2, egg=0.0):
        """A plate on any surface. shapes: the first is its outline, later ones are drawn on it. base: from the drawing to its outer side.
        inner: the colour of its other side, or None where nobody can see it. coarse: how much wider the corners lie there, 1 for what bends.
        egg: how much of its light it takes from the way out instead of from its own shape, so that a drawing gets no spots."""
        shapes = [(c, dense(list(s), step) if i < 2 else s) for i, (c, s) in enumerate(shapes)]
        first = np.array(shapes[0][1])
        (a0, b0), (a1, b1) = first.min(0), first.max(0)
        e = step[0] * .05

        def cut(shapes, k):
            """The faces of a drawing, their places on the surface and which way it looks there. k: how much wider the corners lie."""
            points = [(a, b) for a in np.arange(a0, a1, step[0] * k) + step[0] * k / 2 for b in np.arange(b0, b1, step[1] * k) + step[1] * k / 2]
            plane, faces, colours, _ = draw(points, [False] * len(points), shapes, lambda u, v: (u, v, 0), near * k)
            plane, faces, colours = without_ground(plane, faces, colours)
            normals = [unit(np.cross(np.subtract(base(u + e, v), base(u - e, v)), np.subtract(base(u, v + e), base(u, v - e)))) for u, v, _ in plane]
            top = [np.array(base(u, v), float) for u, v, _ in plane]
            return top, faces, colours, [n if np.dot(n, out(p)) >= 0 else -n for n, p in zip(normals, top)]
        top, faces, colours, normals = cut(shapes, 1)
        edges = {}
        for k, f in enumerate(faces):
            for i, j in zip(f, f[1:] + f[:1]):
                edges.setdefault((min(i, j), max(i, j)), []).append(k)
        rim = [(i, j, k[0]) for (i, j), k in edges.items() if len(k) == 1]
        away = np.zeros((len(top), 3))
        for i, j, k in rim:
            o, d = (top[i] + top[j]) / 2 - np.mean([top[q] for q in faces[k]], 0), unit(top[j] - top[i])
            for q in (i, j):
                away[q] += unit(o - d * np.dot(o, d))
        away = [unit(o) if np.linalg.norm(o) > .01 else o for o in away]
        m = len(top)
        look = [np.mean([normals[i] for i in f], 0) for f in faces]
        every, paint = list(faces), list(colours)
        for i, j, k in rim:
            every.append((i, j, j + m, i + m))
            paint.append(colours[k])
            look.append(away[i] + away[j])
        own = [unit(n * (1 - egg) + unit(out(p)) * egg + .25 * o) for n, o, p in zip(normals, away, top)] + [unit(.6 * o - n) for n, o in zip(normals, away)]
        v = top + [p - n * thick for p, n in zip(top, normals)]
        if inner:
            under, faces, _, turn = cut(shapes[:1], coarse)
            every += [tuple(i + 2 * m for i in f) for f in faces]
            paint += [inner] * len(faces)
            look += [-np.mean([turn[i] for i in f], 0) for f in faces]
            v += [p - n * thick for p, n in zip(under, turn)]
            own += [-n for n in turn]
        self.both(v, every, paint, weights, look, None, sides, own)

    def edged(self, line, trim, inner="plate", edge="bone"):
        """A plate with a pale edge."""
        return [(edge, line), (inner, inset(line, trim))]

    # -------------------------------------------------------------- limbs with a drawing
    def limb(self, place, us, vs, shapes, ground, weights, out, sides=(1, -1), near=.007):
        """A closed tube with a drawing: us go round it and end where they begin, vs along it."""
        spots = [(u, v) for v in vs for u in us]
        edge = [v in (vs[0], vs[-1]) or u in (us[0], us[-1]) for u, v in spots]
        v, f, colours, _ = draw(spots, edge, shapes, place, near)
        self.both(v, f, [ground if c == "ground" else c for c in colours], weights, out, "body", sides)

    def arm_skin(self, start, end, shapes, ground, joint, sides=(1, -1), held=arm_weights, n=9):
        """From the trunk to the wrist. shapes: (round the arm in metres of a radius of .05, along x). Round: 0 behind, a quarter is above, a half in front."""
        self.sleeve(self.arm_rows((start,)), [joint], sides)
        ts = sorted((math.atan2((z - 1.431) / .059, (a - 90) / 30) + math.pi / 2 + 1e-9) % (2 * math.pi) - math.pi / 2 for a, z in LOOP)
        ts = [t - 1e-9 for t in ts] + [ts[0] - 1e-9 + 2 * math.pi]

        def place(u, x):
            (deep, tall), (y, z) = self.arm_size(x), self.arm_middle(x)
            return np.array((x, y + deep * math.cos(u / .05), z + tall * math.sin(u / .05)))
        self.limb(place, [t * .05 for t in ts], [start + (end - start) * i / n for i in range(n + 1)], shapes, ground, held, lambda p: p - (p[0], *self.arm_middle(p[0])), sides)

    def leg_skin(self, end, shapes, ground, held, n=9, sides=(1, -1)):
        """shapes: (degrees round the leg times .001, height). 0 in front, 90 outside, from -90 to 270."""
        top = .835
        x, y, w, d = self.leg_size(top)
        self.legs([(top, x, y, w, d)], ground)

        def place(u, z):
            x, y, w, d = self.leg_size(z)
            t = math.radians(u * 1000)
            return np.array((x + w * math.sin(t), y - d * math.cos(t), z))
        self.limb(place, [(-90 + 22.5 * i) * .001 for i in range(17)], [top + (end - top) * i / n for i in range(n + 1)], shapes, ground, held, lambda p: p - (*self.leg_size(p[2])[:2], p[2]), sides, .012)

    # -------------------------------------------------------------- what grows and what sticks
    def spike(self, points, width, colour, weights, sides=(1,), thick=None, out=UP, steps=(0, .4, .75, 1), **k):
        k = {"peak": .1, "root": .95, "tip": .9, "dent": 1, **k}
        v, f = lock(points, width, thick or width, out if callable(out) else lambda p: out, steps, **k)
        self.both(v, f, colour, weights, sides=sides)

    def horn(self, points, rows, weights, k=8, broken=0, stripe="bone shade", colour="bone"):
        """rows: share of the way, radius. broken: how far its torn end reaches up and down."""
        ts = [t for t, _ in rows]
        c = through(points, ts)
        side, made = np.array((.3, .8, .2)), []
        for i, (p, (_, r)) in enumerate(zip(c, rows)):
            along = unit(c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)])
            side = unit(side - along * np.dot(side, along))
            made.append((p, side * r, np.cross(along, side) * r))
        v, f = tube(made, k, closed=True)
        along = unit(c[-1] - c[-2])
        for i in range(k if broken else 0):
            v[-k + i] = v[-k + i] + along * broken * (1, -.5, .5, -.9, .2, -.3, .9, -.6)[i % 8]
        colours = bands([stripe if i % 3 == 2 and i < len(rows) - 2 else colour for i in range(len(rows) - 1)], k)
        self.f.add(v, f, colours + [colour, "flesh" if broken else colour], weights)

    def strand(self, points, width, weights=mane_weights, thick=None, colour="hair", steps=(0, .14, .3, .5, .7, .87, 1), sides=(1,), out=None, under="hair dark", **k):
        """A coarse lock, of the mane or a whip, dark underneath."""
        k = {"peak": .35, "root": .6, "tip": .8, "flat": 1.5, "dent": .5, **k}
        v, f = lock(points, width, thick or width * .55, out or (lambda p: np.array((p[0], p[1] + .02, max(p[2] - 1.62, 0) * 1.6 + .01))), steps, **k)
        n = (len(steps) - 2) * 4
        self.both(v, f, [colour if i % 4 < 2 else under for i in range(n + 4)] + [under], weights, sides=sides)

    def sword(self, at, way, side, long_, width, weights, hilt=True, steel="steel", wrap="cord", sides=(1,)):
        """A weapon that was left in a plate. at: where it went in. way: to its handle, or to where it broke off."""
        at, way = np.array(at, float), unit(way)
        side = unit(np.array(side, float) - way * np.dot(side, way))
        up = np.cross(way, side)
        w, t = width / 2, width * .16
        ends = (-.018, long_ * .5, long_)
        v = [at + way * (x + (0 if hilt or r < 2 else (.030, -.02, -.055, .01)[i])) + d for r, x in enumerate(ends) for i, d in enumerate((side * w, up * t, -side * w, -up * t))]
        self.both(v, rings(2, 4) + [(3, 2, 1, 0), (8, 9, 10, 11)], [steel, "steel dark"] * 4 + [steel, "steel dark"], weights, sides=sides)
        if hilt:
            rows = [(long_, .4, .4), (long_, 1.35, .9), (long_ + .016, 1.35, .9), (long_ + .017, .38, .38), (long_ + .15, .34, .34), (long_ + .152, .5, .5), (long_ + .175, .42, .42)]
            v, f = tube([(at + way * x, side * width * a, up * width * b) for x, a, b in rows], 6, closed=True)
            self.both(v, f, bands(["brass", "brass", "brass", wrap, "brass", "brass"], 6) + ["brass"] * 2, weights, sides=sides)
