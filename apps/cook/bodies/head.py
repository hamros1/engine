"""The head: its shape, and the face drawn on it. Unit: 1 = chin to crown."""
import math

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from kit import curve, draw, rings, smooth, stroke, unit

EYE = dict(x=.168, z=.412, half=.110, up=.090, down=.082, tilt=.014, iris=.068, tall=1.34, lash=.030, brow=.0135, brow_z=.146, brow_tilt=.12)
CENTRE = np.array((0, .04, .55))
SIZE, AT = .268, (0, -.014, 1.560)
HELD = {"Head": 1}

WIDTH = [(0, .004), (.006, .036), (.02, .070), (.05, .130), (.10, .208), (.16, .266), (.24, .312), (.32, .338), (.40, .350), (.48, .361), (.56, .372)]
# the profile: a round chin, a dent under the lip, two lips, and the bridge of the nose in one soft hollow
FRONT = curve([(0, .286), (.006, .304), (.02, .318), (.042, .325), (.066, .319), (.084, .315), (.104, .322), (.118, .320), (.134, .327), (.165, .329), (.20, .340),
               (.28, .362), (.36, .364), (.42, .366), (.50, .388), (.56, .400)])
BACK = curve([(0, -.284), (.006, -.258), (.02, -.215), (.05, -.110), (.085, .030), (.12, .130), (.16, .205), (.24, .300), (.32, .365), (.40, .418), (.48, .452), (.56, .470)])
MIDDLE = curve([(0, -.285), (.006, -.280), (.02, -.262), (.05, -.205), (.10, -.110), (.16, -.045), (.24, .010), (.32, .040), (.40, .050), (.56, .040)])


SPREAD = .35        # how wide an angle is on the drawing
NOSE = ((.002, .210), (.024, .217), (.004, .240))       # the shadows beside the nose and under the lip
LIP = ((-.013, .084), (.013, .084), (.006, .079), (-.006, .079))


def put(p):
    """From the head's own space to the body's."""
    return np.array(p, float) * SIZE + AT


class Skull:
    def __init__(self, width=WIDTH, put=put):
        """width: half of the face at each height, for curve."""
        self.width, self.put = curve(width), put
        k, zs = 48, [.01 + .98 * i / 40 for i in range(41)]
        v = [self.surface(2 * math.pi * i / k, z, False) for z in zs for i in range(k)]
        self.tree = BVHTree.FromPolygons([Vector(p) for p in v], rings(40, k) + [tuple(40 * k + i for i in range(k))])

    def section(self, z):
        if z <= .56:
            return self.width(z), FRONT(z), BACK(z), MIDDLE(z)
        s = max(1 - ((z - .56) / .44) ** 2.25, 1e-6) ** (1 / 2.05)
        return .372 * s, -.040 + .440 * s, .040 + .430 * s, .040

    def surface(self, angle, z, bumps=True):
        """The skin at this angle around the middle, 0 at the front."""
        w, f, b, c = self.section(z)
        n = 2 + .42 * smooth(.12, .34, z) * (1 - smooth(.55, .8, z))
        s, k = math.sin(angle), math.cos(angle)
        deep = f + c if k > 0 else b - c
        r = (abs(s / w) ** n + abs(k / deep) ** n) ** (-1 / n)
        x, y = r * s, c - r * k
        if k > 0 and bumps:
            up = smooth(.415, .246, z) if z > .246 else smooth(.200, .246, z)
            side = .012 + .020 * smooth(.32, .22, z)
            y -= .050 * up ** 1.45 * math.exp(-(x / side) ** 2)
            y += .006 * math.exp(-((abs(x) - .16) / .10) ** 2 - ((z - .45) / .06) ** 2)
            y -= .018 * math.exp(-((abs(x) - .20) / .09) ** 2 - ((z - .235) / .075) ** 2)
        return np.array((x, y, z))

    def angle_at(self, x, z):
        """Which angle has this x, on the front half."""
        lo, hi = 0.0, math.pi / 2
        for _ in range(30):
            m = (lo + hi) / 2
            lo, hi = (m, hi) if self.surface(m, z)[0] < abs(x) else (lo, m)
        return math.copysign(lo, x)

    def on(self, az, el, off=0.0):
        """Over the skull: az 0 = face, 90 = the left; el 90 = crown."""
        a, e = math.radians(az), math.radians(el)
        d = np.array((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
        return np.array(self.tree.ray_cast(Vector(CENTRE + 3 * d), Vector(-d))[0]) + off * d

    def shadow(self, strip, fade=None):
        """A lock drawn on the skin, moved along the light. fade: from and to which share of it the shadow draws back under its edge."""
        d = Vector((-1.1 * np.mean([(a[0] + b[0]) / 2 for a, b in strip]), .62, -.52)).normalized()
        left, right = [], []
        for i, (a, b) in enumerate(strip):
            if fade:
                outer, inner = (a, b) if a[0] < b[0] else (b, a)
                inner = outer + (inner - outer) * (1 - smooth(*fade, i / (len(strip) - 1)))
                a, b = outer, inner
            hits = [self.tree.ray_cast(Vector(p) - d * .02, d) for p in (a, b)]
            if all(h[0] is not None and h[3] < .30 and h[1].y < -.2 and .06 < h[0].z < .90 for h in hits):
                left.append((hits[0][0].x, hits[0][0].z))
                right.append((hits[1][0].x, hits[1][0].z))
        return left + right[::-1] if len(left) > 1 else None


def eye(e, side):
    """Outlines in x and z, the lowest first."""
    half = e["half"]
    X = lambda u: side * (e["x"] + half * u)
    U = lambda x: (side * x - e["x"]) / half
    mid = lambda u: e["z"] + e["tilt"] * u - .012
    bound = lambda u: min(max(u, -1), 1)
    top = lambda u: mid(u) + e["up"] * max(1 - abs(bound(bound(u) + .02)) ** 2.7, 0) ** .62
    low = lambda u: mid(u) - e["down"] * max(1 - abs(bound(bound(u) - .06)) ** 2.3, 0) ** .75
    us = [-math.cos(math.pi * i / 10) for i in range(11)]
    shapes = [("white", [(X(u), top(u)) for u in us] + [(X(u), low(u)) for u in us[-2:0:-1]]),
              ("white shade", [(X(u), top(u) + .004) for u in us[1:-1]] + [(X(u), max(top(u) - .036 * (1 - u ** 4), low(u))) for u in us[-2:0:-1]])]

    def round_(colour, x, z, rx, rz, n, clipped=True):
        p = []
        for i in range(n):
            a = 2 * math.pi * (i + .5) / n
            px, pz = x + rx * math.cos(a), z + rz * math.sin(a)
            if clipped:
                pz = min(max(pz, low(U(px))), top(U(px)))
            p.append((px, pz))
        shapes.append((colour, p))
    x, z, r = X(-.04), e["z"] + .003, e["iris"]
    t = r * e["tall"]
    round_("iris dark", x, z, r, t, 16)
    round_("iris", x, z - t * .20, r * .83, t * .72, 14)
    round_("iris light", x, z - t * .50, r * .60, t * .36, 10)
    round_("line", x, z + t * .02, r * .34, t * .40, 10)
    round_("white", x - r * .40, z + t * .27, r * .33, t * .26, 9, False)
    round_("white", x + r * .42, z - t * .46, r * .14, t * .11, 6, False)
    upper = [(X(u), top(u) + .004) for u in (-1, -.9, -.7, -.4, 0, .4, .7, .92)] + [(X(1.05), mid(1) + .020), (X(1.21), mid(1) + .040)]
    shapes.append(("line", stroke(upper, lambda s: e["lash"] * (.22 + .95 * smooth(0, .55, s)) * (1 - smooth(.78, 1, s)) + .001)))
    shapes.append(("line", stroke([(X(u), low(u)) for u in (1.03, .92, .75, .5, .2)], lambda s: .013 * (1 - s) ** 1.3 + .001)))
    shapes.append(("skin line", stroke([(X(u), low(u) - .001) for u in (.2, -.1, -.45, -.75)], lambda s: .0045 * math.sin(math.pi * min(s + .15, 1)) + .0006)))
    shapes.append(("skin line", stroke([(X(u), top(u) + .030) for u in (-.6, -.25, .1, .45, .8)], lambda s: .005 * math.sin(math.pi * s) + .0006)))
    z = e["z"] + e["brow_z"]
    shapes.append(("brow", stroke([(X(u), z + half * e["brow_tilt"] * (u + .2) + .018 * (1 - (u - .25) ** 2)) for u in (-.8, -.5, -.1, .3, .7, 1.12)],
                                  lambda s: e["brow"] * (.55 + .65 * smooth(0, .3, s)) * (1 - smooth(.45, 1.05, s) * .97))))
    return shapes


def eyes(e, one=eye):
    """Both. one: draws the eye of a side."""
    return [s for side in (1, -1) for s in one(e, side)]


def mouth(half=.036, bend=.006, z=.118, slant=0):
    """bend: how far its middle lies below the corners. slant: how far the left one is lifted, and the right one lowered."""
    return [(half * t, z - bend * math.cos(t * math.pi / 2) + slant * t) for t in (-1, -.5, 0, .5, 1)]


def add_head(figure, skull, shadows, features, lips=mouth(), thick=lambda s: .0048 + .003 * abs(2 * s - 1), nose=NOSE, lip=LIP, ears=(1, -1)):
    """features: outlines in x and z with their colours, the lowest first: the eyes, and what else is drawn on the face. lips: the line of the mouth, thick: its width."""
    shapes = [("skin shade", s) for s in shadows if s] + list(features)
    shapes += [("skin shade", nose), ("skin line", stroke(lips, thick)), ("skin shade", lip)]
    shapes = [(c, [(SPREAD * skull.angle_at(x, z), z) for x, z in s]) for c, s in shapes]
    angles = [0, 5, 11, 19, 28, 38, 50, 64, 80, 98, 118, 140, 162, 180]
    angles = [-a for a in angles[:0:-1]] + angles
    heights = [.006, .020, .042, .066, .085, .104, .120, .140, .165, .200, .222, .246, .270, .300, .345, .40, .46, .52, .60, .68, .76, .84, .90]
    points = [(SPREAD * math.radians(a), z) for z in heights for a in angles]
    edge = [z in (heights[0], heights[-1]) or abs(a) == 180 for z in heights for a in angles]
    v, f, colours, _ = draw(points, edge, shapes, lambda u, z: skull.surface(u / SPREAD, z), .008)
    colours = ["skin" if c == "ground" else c for c in colours]
    # the normals of a smooth egg, so that nose, lips and sockets make no spots in two hard tones
    egg = [unit((p[0] / .40 ** 2, (p[1] - .02) / .46 ** 2, (p[2] - .52) / .75 ** 2)) for p in v]
    put = skull.put
    figure.add([put(p) for p in v], f, colours, HELD, lambda p: p - put((0, 0, .45)), egg, "head")
    rim = [skull.surface(math.radians(a), heights[0]) for a in angles]
    figure.add([put(p) for p in rim] + [put((0, -.283, 0))], [(i, i + 1, len(rim)) for i in range(len(rim) - 1)], "skin", HELD, lambda p: np.array((0, 0, -1)), None, "head")
    for side in ears:
        ear(figure, side, put)


def ear(figure, side, put):
    line = [(0, .10), (.035, .118), (.066, .105), (.078, .07), (.070, .03), (.046, -.012), (.024, -.045), (.004, -.050), (-.008, .02)]
    o = np.array((side * .346, .050, .372))
    k = len(line)
    v = []
    for r, h in ((.86, -.03), (1, .018), (.90, .034), (.66, .026)):
        for y, z in line:
            y, z = .030 + (y - .030) * r, .034 + (z - .034) * r
            lobe = .30 + .70 * smooth(-.05, .07, z)
            v.append(put(o + (side * ((h + .45 * y) * (lobe if h > 0 else 1)), y * .92, z)))
    v.append(put(o + (side * .020, .034, .034)))
    f = rings(3, k) + [(3 * k + i, 3 * k + (i + 1) % k, 4 * k) for i in range(k)]
    f.append(tuple(range(k)))
    figure.add(v, f, ["skin"] * (3 * k) + ["skin shade"] * k + ["skin"], HELD)
