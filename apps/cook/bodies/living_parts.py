"""What the people of the living weapon share, and the pieces they are made of: cloth, crystals, petals, vines."""
import math

import numpy as np

from figure import ARM_AT, Body, arm_weights, bent, fingers, flat, spine
from hair import Hair
from head import eye
from kit import folded, lined, lock, stroke, tube, unit


class Kin(Body):
    """What all people of the living weapon have."""
    # -------------------------------------------------------------- the drawing on the trunk
    def vest(self):
        """Of bone, with an edge like ribs."""
        low = [(0, 1.285), (14, 1.225), (30, 1.300), (48, 1.235), (66, 1.315), (90, 1.270), (118, 1.325), (140, 1.235), (160, 1.320), (180, 1.215)]
        return [("outfit", bent([(-a, z) for a, z in low[:0:-1]] + low + [(180, 1.535), (-180, 1.535)]))]

    def ribs(self):
        """The marks on the breast."""
        shapes = []
        for s in (1, -1):
            for z, end in ((1.425, 44), (1.385, 47), (1.345, 45)):
                shapes.append(("suit", stroke(flat([(s * 11, z), (s * 24, z - .004), (s * 36, z - .018), (s * end, z - .045)]), lambda t: .0095 * (1 - t) + .001)))
        shapes.append(("suit", stroke(flat([(0, 1.535), (2, 1.45), (-1, 1.38), (1, 1.30), (0, 1.25)]), lambda t: .017 - .006 * t)))
        shapes.append(("flesh light", stroke(flat([(0, 1.49), (2, 1.45), (-1, 1.38), (1, 1.31)]), lambda t: .008 * math.sin(math.pi * min(t + .1, 1)) + .0006)))
        return shapes

    # -------------------------------------------------------------- what they wear
    def hands(self, grown=-1):
        """One in a glove, the grown one with claws. grown: its side."""
        self.palm("glove", (-grown,))
        self.palm("flesh dark", (grown,))
        for name, at, r, across, up in fingers():
            self.finger(name, at, across * r, up * r, "glove", (-grown,))
            claw = at[:4] + [at[4] + unit(at[4] - at[3]) * .012]
            self.finger(name, claw, across * r, up * r, ["flesh dark"] * 15 + ["outfit"] * 5 + ["flesh dark", "outfit"], (grown,), (1.1, 1.05, 1, .92, .0675))

    def collar(self):
        """Stiff, higher behind."""
        rows, k = [], 16
        for z, w, d, y in ((1.488, .080, .058, .026), (1.522, .062, .056, .020), (1.566, .060, .062, .016), (1.564, .054, .056, .016), (1.520, .048, .046, .020)):
            rows.append(((0, y, z), (0, -d, 0), (w, 0, 0)))
        v, f = tube(rows, k)
        for i in range(2 * k, 4 * k):
            turn = 2 * math.pi * (i % k) / k
            v[i][2] += .012 * (1 - math.cos(turn)) - .014 * max(math.cos(turn), 0) ** 6
        self.f.add(v, f, ["outfit"] * (2 * k) + ["suit"] * (2 * k), {"neck_01": .55, "spine_03": .45}, folded(v, f, 2 * k, lambda p: p - (0, .018, p[2])))

    def knees(self, long_=1.75, far=.008):
        """Plates: broad above, one long point down the shin."""
        v, h, w, z = [], .064, .043, .535
        for up, wide, off in ((1, .22, .004), (.50, 1, .014), (0, .86, .020), (-.75, .46, .014), (-long_, .04, far)):
            x, y, _, d = self.leg_size(z + up * h)
            v += [np.array((x + s * wide * w, y - d - off + .55 * d * (s * wide * w / .045) ** 2, z + up * h)) for s in (-1, -.5, 0, .5, 1)]
        f = [(r * 5 + i, r * 5 + i + 1, r * 5 + 6 + i, r * 5 + 5 + i) for r in range(4) for i in range(4)]
        ring = [0, 1, 2, 3, 4, 9, 14, 19, 24, 23, 22, 21, 20, 15, 10, 5]
        f += [tuple(i + 25 for i in reversed(q)) for q in f] + [(ring[i], ring[i - 1], ring[i - 1] + 25, ring[i] + 25) for i in range(16)]
        self.both(v + [p + np.array((0, .012, 0)) for p in v], f, "outfit", {"calf_l": .62, "thigh_l": .38})

    def ridge(self, rows):
        """Bone along the spine. rows: height, how far it stands out, width."""
        for z, far, width in rows:
            a = self.on_trunk(180, z)
            v, f = lock([a - (0, .012, 0), a + (0, far * .55, .004), a + (0, far, -.022)], width, width * 1.3, lambda p: np.array((1.0, 0, 0)), (0, .35, .7, 1), peak=.1, root=1, tip=.9, dent=1)
            self.f.add(v, f, "outfit", spine(z))

    # -------------------------------------------------------------- pieces
    def sheet(self, place, wide, deep, colour, inner, held, thick=.006, sides=(1,)):
        """Cloth or bone of even thickness. place: from two shares (across, along) to where its outer side is, wide and deep: how many fields."""
        e, top, normals = 1e-3, [], []
        for j in range(deep + 1):
            for i in range(wide + 1):
                u, t = i / wide, j / deep
                top.append(np.array(place(u, t), float))
                normals.append(-unit(np.cross(np.array(place(min(u + e, 1), t)) - place(max(u - e, 0), t), np.array(place(u, min(t + e, 1))) - place(u, max(t - e, 0)))))
        v, outer, under, rim = lined(top, normals, wide + 1, thick)
        colours = [colour(q // (2 * wide) / deep) if callable(colour) else colour for q in range(len(outer))]
        self.both(v, outer + under + rim, colours + [inner] * (len(under) + len(rim)), held, sides=sides)

    def crystal(self, a, b, width, held, up, sides=(1,), thick=.5, broken=False):
        """A blade with six faces. Each face has one colour, so that it looks cut and the ink line round it still closes."""
        a, b = np.array(a, float), np.array(b, float)
        along = unit(b - a)
        up = unit(np.array(up, float) - along * np.dot(up, along))
        side = np.cross(along, up)
        rows = [(a + (b - a) * t, side * width * w, up * width * w * thick) for t, w in ((0, .62), (.30, 1.0), (.74, .74))]
        v, f = tube(rows, 6, 2.0, math.pi / 2)
        paint = ["crystal", "crystal light", "crystal dark", "crystal", "crystal light", "crystal dark"]
        colours = [paint[i % 6] for i in range(12)]
        if broken:
            for i in range(12, 18):
                v[i] = v[i] + along * np.dot(v[i] - rows[2][0], side) * .9
            f.append(tuple(range(12, 18)))
            colours.append("crystal light")
        else:
            v.append(b + side * width * .35)
            f += [(12 + i, 12 + (i + 1) % 6, 18) for i in range(6)]
            colours += ["crystal light", "crystal", "crystal", "crystal light", "crystal dark", "crystal"]
        f.append(tuple(range(6)))
        self.both(v, f, colours + ["crystal dark"], held, sides=sides)

    def petal(self, points, width, out, held, bend=2.5, colour="petal", root="flesh", steps=(0, .3, .6, .85, 1), sides=(1,), foot=.35):
        """Broad and hollow, red where it has grown out."""
        v, f = lock(points, width, .006, lambda p: out, steps, peak=.62, root=foot, tip=.55, flat=-bend, dent=.6)
        self.both(v, f, [root if i < 4 else colour for i in range(len(f) - 1)] + [root], held, sides=sides)

    def blossom(self, at, way, size, held, count=7, turn=0.0, steps=(0, .3, .6, .85, 1)):
        """Two rings of petals around a red heart."""
        at, way = np.array(at, float), unit(way)
        u = unit(np.cross(way, (.12, .2, 1)))
        w = np.cross(way, u)
        for ring, (many, far, lift) in enumerate(((count, 1.0, .20), (count - 2, .62, .52))):
            for i in range(many):
                a = turn + 2 * math.pi * (i + .5 * ring) / many
                go = u * math.cos(a) + w * math.sin(a)
                lift_ = lift + .05 * (i % 2)
                far_ = far * size * (1 - .07 * ((i * 2) % 3))
                p = [at + go * far_ * .08, at + go * far_ * .42 + way * far_ * lift_ * .75, at + go * far_ * .80 + way * far_ * lift_, at + go * far_ + way * far_ * (lift_ - .10)]
                self.petal(p, far_ * .47, way, held, .20 / size, steps=steps)
        rows = [(at + way * size * h, u * size * r, w * size * r) for h, r in ((0, .14), (.16, .20), (.30, .15), (.36, .05))]
        v, f = tube(rows, 7, closed=True)
        self.f.add(v, f, ["flesh"] * 7 + ["flesh light"] * 14 + ["flesh", "flesh light"], held)

    def bud(self, at, way, size, held):
        """Half open: four petals still closed around the red."""
        at, way = np.array(at, float), unit(way)
        u = unit(np.cross(way, (.3, .2, 1)))
        w = np.cross(way, u)
        for i in range(4):
            go = u * math.cos(i * math.pi / 2 + .4) + w * math.sin(i * math.pi / 2 + .4)
            self.petal([at + go * size * .05, at + go * size * .38 + way * size * .40, at + go * size * .30 + way * size * .85, at + go * size * .16 + way * size * (1.2 + .1 * (i % 2))],
                       size * .36, go, held, -1.5, steps=(0, .35, .7, 1))

    def vine(self, points, width, held, colour="flesh", sides=(1,), out=None, steps=(0, .12, .26, .4, .55, .7, .85, 1)):
        middle = np.array((0, .02, 1.40))
        v, f = lock(points, width, width * .85, out or (lambda p: p - middle), steps, peak=.3, root=.6, tip=.7, dent=.8)
        self.both(v, f, colour, held, sides=sides)

    def on_arm(self, x, turn, lift):
        """Over the skin of the left arm. turn: 0 is behind it, a quarter of the way round is above."""
        (deep, tall), (y, z) = self.arm_size(min(x, .74)), ARM_AT(min(x, .74))
        return np.array((x, y + (deep + lift) * math.cos(turn), z + (tall + lift) * math.sin(turn)))

    def winding(self, start, end, first, turns, width, colour, sides=(1,), lift=.010, thick=.014, way=(0, .2, .4, .6, .8, 1), steps=(0, .12, .25, .38, .5, .62, .75, .88, 1), **k):
        """A strand around the arm. way: the shares of it at which its path is fixed. k: as in kit.lock."""
        p = [self.on_arm(start + (end - start) * t, first + turns * t * 2 * math.pi, .001 + lift * math.sin(math.pi * t)) for t in way]
        axis = lambda q: np.array((0, q[1] - ARM_AT(min(q[0], .74))[0], q[2] - 1.4408))
        v, f = lock(p, width, thick, axis, steps, **{"peak": .3, "root": .35, "tip": .8, "flat": 8, "dent": .6, **k})
        self.both(v, f, colour, arm_weights, sides=sides)


class Strands(Hair):
    """Hair with its own colour on the under side of the locks and at the roots. tone: another colour for a whole lock."""
    def add(self, points, width, *rest, roots=0, tone=None, **k):
        first = len(self.figure.f)
        super().add(points, width, *rest, **k)
        for i in range(first, len(self.figure.f)):
            face, colour = self.figure.f[i]
            n = i - first
            if n < 4 * roots:
                self.figure.f[i] = (face, "hair dark")
            elif n % 4 in (2, 3):
                self.figure.f[i] = (face, "hair shade")
            elif tone and colour == "hair":
                self.figure.f[i] = (face, tone)


def two_eyes(e, side):
    """The eye of the example. "changed": the side whose white is black, whose iris is pale and has a red line around it."""
    shapes = eye(e, side)
    if e.get("changed") != side:
        return shapes
    names = {"white": "sclera", "white shade": "sclera", "iris dark": "changed dark", "iris": "changed", "iris light": "changed light"}
    dark = next(s for c, s in shapes if c == "iris dark")
    glints = [i for i, (c, _) in enumerate(shapes) if c == "white"][1:]
    m = np.mean(dark, 0)
    ring = [tuple(m + (np.array(p) - m) * (1.21, 1.10)) for p in dark]
    out = []
    for i, (c, s) in enumerate(shapes):
        if c == "iris dark":
            out.append(("flesh light", ring))
        out.append((c if i in glints else names.get(c, c), s))
    return out


def smile(up, wide):
    """A mouth, for add_head. up: how far its corners lie above the middle."""
    return dict(lips=[(x * wide, .114 + up * abs(x) ** 1.7) for x in (-1, -.75, -.5, -.25, 0, .25, .5, .75, 1)], thick=lambda s: .0050 + .0035 * abs(2 * s - 1) ** 4,
                lip=((-.013, .082), (.013, .082), (.006, .077), (-.006, .077)))
