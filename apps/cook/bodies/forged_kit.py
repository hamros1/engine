"""What the forged pieces share: cloth with torn hems, paper in folds, shells in layers, and which colours can be dyed. Metres."""
import math

import numpy as np

from figure import ARM_AT, TRUNK, spine
from kit import bands, curve, smooth, stroke, through, tube, unit
from narai_tools import UP, Tools, almond, from_axis, inset, turned
from village_parts import Villager

# The first word says what a colour is on: the cloth, its edges, or else the material's own, which nobody can change.
COLOURS = {
    "road": {"cloth": "7A5F46", "cloth shade": "5E4836", "cloth light": "92755A", "edge": "C9B48C", "edge shade": "9C8763", "lining": "33262A", "under": "28222E", "under light": "3A3342", "rope": "D9C493", "rope shade": "A98F5E",
             "patch": "4B5D82", "patch two": "8A4A3C", "thread": "E0452F", "wrap": "D8CDB6", "wrap shade": "A99C88", "wood": "5A3826"},
    "paper": {"cloth": "F1E6CF", "cloth shade": "D3C2A6", "cloth light": "FFF8EA", "edge": "C63A2E", "edge shade": "8F2430", "lining": "8A5A48", "under": "2C1F33", "under light": "44304A", "glow": "FFC04A*", "glow light": "FFE79A*",
              "cord": "F4EEE0", "cord two": "D8402F"},
    "shell": {"cloth": "3D4668", "cloth shade": "2A3150", "cloth light": "59658F", "edge": "8C7BB8", "edge shade": "5E5088", "lining": "1C1830", "under": "191626", "under light": "2B2540", "lid": "141022", "cloth shed": "3A3054", "cloth shed light": "5D4F82", "eye": "D9603A+", "eye light": "FFC27A+", "line": "0B0812"},
}


def coat_weights(p):
    """A coat to the calves: above the hips it goes with the back. Below the knee it goes with the calf, so that a heel thrown up behind takes the cloth along."""
    if p[2] > 1.0:
        return spine(p[2])
    leg, low = smooth(1.02, .82, p[2]) * .97, smooth(.74, .60, p[2])
    thigh, calf = smooth(-.12, .12, p[0]), smooth(-.075, .075, p[0])
    return {"pelvis": 1 - leg, "thigh_l": leg * (1 - low) * thigh, "calf_l": leg * low * calf, "thigh_r": leg * (1 - low) * (1 - thigh), "calf_r": leg * low * (1 - calf)}


def own_leg(p):
    """What hangs beside the other half and not together with it: each with its own leg."""
    leg, low = smooth(1.02, .82, p[2]) * .97, smooth(.74, .60, p[2])
    s = "_l" if p[0] >= 0 else "_r"
    return {"pelvis": 1 - leg, "thigh" + s: leg * (1 - low), "calf" + s: leg * low} if p[2] < 1.02 else spine(p[2])


def tears(a, b, n, deep, seed=1.0):
    """A torn edge from a to b, without b: n rags of different length. deep: how far they hang."""
    a, b = np.array(a, float), np.array(b, float)
    across = b - a
    down = np.array((0, 1.0))
    made = [tuple(a)]
    for i in range(n):
        wild = math.sin(seed * 12.9898 + i * 78.233) * 43758.5453
        wild -= math.floor(wild)
        made.append(tuple(a + across * (i + .30 + .25 * wild) / n + down * deep * (.45 + .55 * wild)))
        made.append(tuple(a + across * (i + .92) / n - down * deep * .30 * (1 - wild)))
    return made[:-1]


def patch(colour, x, y, wide, tall, tilt):
    """Sewn on with stitches that can be seen."""
    s, k = math.sin(tilt), math.cos(tilt)
    at = lambda a, b: (x + a * k - b * s, y + a * s + b * k)
    w, h = wide / 2, tall / 2
    shapes = [(colour, [at(-w, -h), at(w * .9, -h * 1.06), at(w, h * .94), at(-w * .94, h)])]
    for a, b, c, d in ((-w, -h, w, -h), (w, -h, w, h), (w, h, -w, h), (-w, h, -w, -h)):
        for t in (.2, .5, .8):
            p, o = np.array((a + (c - a) * t, b + (d - b) * t)), unit((d - b, a - c))
            shapes.append(("thread", stroke([at(*(p - o * .010)), at(*(p + o * .012))], lambda q: .006)))
    return shapes


def half_eye(x, y, a, b, tilt=0.0):
    """An eye that has learnt and does not open: a lid over its upper half, and what glows below it."""
    low = [(a * math.cos(t), -b * .82 * math.sin(t) - b * .02) for t in (math.pi * i / 8 for i in range(9))]
    pupil = [(b * .20 * math.cos(t), -b * .60 * math.sin(t) - b * .02) for t in (math.pi * i / 4 for i in range(5))]
    core = [(a * .52 * math.cos(t), -b * .62 * math.sin(t) - b * .02) for t in (math.pi * i / 6 for i in range(7))]
    return [(c, turned(p, (x, y), tilt)) for c, p in (("lid", almond(a * 1.35, b * 1.45)), ("eye", low), ("eye light", core), ("line", pupil))]


def lid(x, y, a, tilt=0.0):
    """One that is shut."""
    line = [(a * t, -a * .36 * (1 - t * t)) for t in (-1, -.6, -.2, .2, .6, 1)]
    return [("lid", turned(almond(a * 1.25, a * .55), (x, y), tilt)), ("eye", stroke(turned(line, (x, y), tilt), lambda t: a * .24 * (.25 + math.sin(math.pi * min(max(t, .02), .98)))))]


class Forge(Villager, Tools):
    # -------------------------------------------------------------- cloth, whatever its outline
    def fabric(self, shapes, base, weights, thick=.008, inner="lining", out=from_axis, step=(.05, .06), sides=(1,), near=.006, egg=.35):
        """As slab, but its other side is cut like this one and moves with it corner by corner, so that neither comes through the other."""
        made, keep = [], self.both
        self.both = lambda *a: made.append(a)
        try:
            self.slab(shapes, base, weights, thick, None, out, step, sides, near, egg=egg)
        finally:
            self.both = keep
        v, faces, paint, held, look, group, sides, normals = made[0]
        m = len(v) // 2
        outer = [k for k, f in enumerate(faces) if max(f) < m]
        joints = [held(p) if callable(held) else held for p in v[:m]]
        self.both(v + v[m:], faces + [tuple(i + 2 * m for i in faces[k]) for k in outer], paint + [inner] * len(outer), joints * 3, look + [-look[k] for k in outer], group, sides, normals + [-n for n in normals[:m]])

    # -------------------------------------------------------------- paper in folds
    def folds(self, lines, held, out=from_axis, outer=("cloth", "cloth shade"), inner="lining", glow="glow", wide=.006, thick=.004, hem=1, top=0, sides=(1,), lit=1, ends=False):
        """Stiff paper between fold lines, each a row of as many places. Every second fold lies deeper, and there light shines through.
        wide: half of the width of that light. hem and top: how many of the last and first steps along the lines have the colour of the edge. lit: which folds glow, 0 or 1 for even or odd. ends: the first and the last strip have it too."""
        lines = [np.array(q, float) for q in lines]
        n, m = len(lines), len(lines[0])

        def towards(i, j):
            d = lines[j] - lines[i]
            far = np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
            return lines[i] + d * np.minimum(wide / far, .4)
        for i in range(n - 1):
            a = towards(i, i + 1) if i % 2 == lit and i > 0 else lines[i]
            b = towards(i + 1, i) if (i + 1) % 2 == lit and i + 1 < n - 1 else lines[i + 1]
            rim = lambda k: k >= m - 1 - hem or k < top or ends and i in (0, n - 2)
            self.strip(a, b, [("edge shade", "edge")[i % 2] if rim(k) else outer[1 - i % 2] for k in range(m - 1)], inner, held, out, thick, sides)
            if (i + 1) % 2 == lit and i + 1 < n - 1 and glow:
                self.strip(towards(i + 1, i), towards(i + 1, i + 2), [glow] * (m - 1), glow, held, out, thick, sides)

    def strip(self, a, b, colours, inner, held, out, thick, sides=(1,)):
        """Flat paper between two lines, with its other side and its end."""
        m = len(a)
        n = sum(np.cross(b[k] - a[k], a[k + 1] - a[k]) + np.cross(b[k + 1] - b[k], b[k + 1] - a[k + 1]) for k in range(m - 1))
        middle = (a.mean(0) + b.mean(0)) / 2
        n = unit(n) if np.dot(n, out(middle)) >= 0 else -unit(n)
        v = [*a, *b, *(a - n * thick), *(b - n * thick)]
        f = [(k, m + k, m + k + 1, k + 1) for k in range(m - 1)]
        faces = f + [tuple(i + 2 * m for i in q) for q in f] + [(m - 1, 2 * m - 1, 4 * m - 1, 3 * m - 1), (0, m, 3 * m, 2 * m)]
        look = [n] * len(f) + [-n] * len(f) + [unit(a[-1] - a[-2]), unit(a[0] - a[1])]
        self.both(v, faces, list(colours) + [inner] * len(f) + [colours[-1], colours[0]], held, look, None, sides)

    # -------------------------------------------------------------- what the body wears under a coat
    def shirt(self, cuff=.748, wrap=None, more=.010):
        """The body is not drawn under a coat, so the coat brings what shows between its edges. wrap: from which place on the arm a bandage goes, and its two colours."""
        size = curve([(z, w + more, front + more, back + more, y) for z, w, front, back, y in TRUNK])
        self.skin([], "under", size=size)
        rows = [(x, *(self.arm_size(x) + .007)) for x in (.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .52, .56, .60, .64, .68, .72, cuff)]
        colours = ["under"] * 17
        if wrap:
            colours = ["under" if x < wrap[0] else wrap[1 + i % 2] for i, (x, *_) in enumerate(rows)]
        self.sleeve(rows + [(cuff - .004, .020, .018)], colours + ["under"], size=size, outer=17)
        self.legs([(z, x, y, w + .006, d + .006) for z, (x, y, w, d) in ((z, self.leg_size(z)) for z in (.835, .79, .74, .70))], "under")

    def rope(self, z, r, colours, weights=None, lift=.045, n=36, twist=16, a0=0, sides=1):
        """A rope of two strands around the waist."""
        for turn, colour in zip((0, math.pi), colours):
            rows = []
            for i in range(2 * n + 1):
                a = 360 * i / (2 * n)
                p = self.on_trunk(a, z, lift)
                o = unit(from_axis(p))
                t = math.radians(a) * twist + turn
                rows.append((p + (o * math.cos(t) + UP * math.sin(t)) * r * .62, o * r * .72, UP * r * .72))
            v, f = tube(rows, 6)
            self.f.add(v, f, colour, weights or spine(z), lambda p: p - self.on_trunk(math.degrees(math.atan2(p[0], -(p[1] - .01))), z, lift))

    def end(self, points, r, colours, weights, n=12, k=5, tip=1.0):
        """A cord that hangs, thicker at its end by tip."""
        c, rows = through(points, [i / n for i in range(n + 1)]), []
        for i, p in enumerate(c):
            along = unit(c[min(i + 1, n)] - c[max(i - 1, 0)])
            a = unit(np.cross(along, (.2, 1, .1)))
            w = r * (1 + (tip - 1) * smooth(.75, 1, i / n))
            rows.append((p, a * w, np.cross(along, a) * w))
        v, f = tube(rows, k, closed=True)
        self.f.add(v, f, bands([colours[i % len(colours)] for i in range(n)], k) + [colours[0]] * 2, weights)


