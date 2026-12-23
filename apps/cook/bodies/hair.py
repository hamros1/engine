"""Hair as a few large locks over a close cap. Unit as in head.py."""
import math

import numpy as np

from head import CENTRE
from kit import curve, lock, smooth, unit

STEPS = (0, .12, .26, .40, .54, .68, .82, .93, 1)


class Hair:
    def __init__(self, figure, skull, put, weights, band):
        self.figure, self.skull, self.put, self.weights, self.band, self.shadows = figure, skull, put, weights, band, []

    def at(self, q):
        """(az, el, off) over the skull, or ("p", x, y, z)"""
        return np.array(q[1:], float) if q[0] == "p" else self.skull.on(*q)

    @staticmethod
    def out(p):
        axis = CENTRE.copy()
        axis[2] = min(axis[2], p[2])
        return p - axis

    @staticmethod
    def height(p):
        d = p - CENTRE
        return math.degrees(math.atan2(d[2], math.hypot(d[0], d[1])))

    def add(self, points, width, thick=.055, shadow=None, shine=True, steps=STEPS, flat=1.0, follow=.45, **k):
        points = [self.at(q) for q in points]
        ts = list(steps)
        bright = None
        if shine:
            # two rings lie on the edges of the band of light, wherever it crosses this lock
            from kit import through
            fine = [i / 60 for i in range(61)]
            heights = [self.height(p) for p in through(points, fine)]
            peak = int(np.argmax(heights))
            cross = []
            for limit in (self.band[0], self.band[1]):
                below = [i for i in range(peak, 61) if heights[i] <= limit]
                cross.append(fine[below[0]] if below and heights[peak] > limit else None)
            if None not in cross and .03 < cross[0] < cross[1] < .9:
                ts = sorted([t for t in ts if min(abs(t - c) for c in cross) > .05 or t in (0, 1)] + cross)
                bright = ts.index(cross[0])
        v, f = lock(points, width, thick, self.out, ts, flat=flat, **k)
        colours = ["hair"] * len(f)
        if bright is not None:
            low = (bright + 1) * 4
            colours[bright * 4] = colours[bright * 4 + 1] = "hair light"
            v[low + 1] = v[low + 1] + (v[low + 5 if low + 5 < len(v) else -1] - v[low + 1]) * .35     # its lower edge is a point
        geometry = np.zeros((len(v), 3))
        for q in f:
            n = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]])
            for i in q:
                geometry[i] += n
        middle = np.mean(v[:4], 0)
        if np.dot(geometry[1], v[1] - middle) < 0:
            geometry = -geometry
        normals = [unit((1 - follow) * unit(g) + follow * unit(self.out(p)) * (-1 if i % 4 == 3 else 1)) for i, (g, p) in enumerate(zip(geometry, v))]
        self.figure.add([self.put(p) for p in v], f, colours, self.weights, None, normals)
        if shadow:
            strip = [(v[i], v[i + 2]) for i in range(0, len(v) - 1, 4)] + [(v[-1], v[-1])]
            self.shadows.append(self.skull.shadow(strip, None if shadow is True else shadow))

    def spike(self, az, el, length, width, lean, **k):
        """A fat cone that stands off the skull and bends towards lean."""
        a = self.skull.on(az, el, -.05)
        out = unit(a - CENTRE)
        go = unit(.55 * out + np.array(lean, float))
        b = a + out * length * .42
        c = b + unit(out * .5 + go) * length * .38
        d = c + go * length * .45
        k = {"root": .9, "peak": .22, "tip": 1.05, "steps": (0, .22, .42, .62, .82, 1), "thick": width * .7, "dent": 1, "flat": 0, "follow": .25, "shine": False, **k}
        self.add([("p", *q) for q in (a, b, c, d)], width, **k)

    def cap(self, line, off=.030, crown=.080):
        """Close to the skull, so that no skin shows between the locks. line: how low it reaches at each angle from the face."""
        k, rows = 26, (0, .08, .3, .62, .86)
        v = []
        for q in rows:
            for i in range(k):
                az = -180 + 360 * i / k
                lo = line(abs(az))
                v.append(self.skull.on(az, lo + (88 - lo) * q, off * smooth(0, .08, q) + .002 + (crown - off) * smooth(.4, .9, q)))
        v.append(self.skull.on(0, 89.9, crown))
        f = [(r * k + i, r * k + (i + 1) % k, r * k + k + (i + 1) % k, r * k + k + i) for r in range(len(rows) - 1) for i in range(k)]
        f += [((len(rows) - 1) * k + i, (len(rows) - 1) * k + (i + 1) % k, len(v) - 1) for i in range(k)]
        colours = ["hair dark" if i < 2 * k and abs(-180 + 360 * (i % k + .5) / k) < 115 else "hair" for i in range(len(f))]
        self.figure.add([self.put(p) for p in v], f, colours, self.weights, lambda p: p - self.put(CENTRE))


def wild(h):
    """Asymmetrical: a sweep hides the right eye, a mane thrown to the right, short at the left."""
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 0), (92, -4), (108, -20), (130, -34), (180, -38)]))
    # the mane, down to the shoulders
    for az, m, t, w in ((172, (.10, .54, .12), (.05, .64, -.30), .19), (-160, (-.24, .54, .08), (-.40, .58, -.42), .20), (140, (.30, .44, .18), (.36, .56, -.06), .16),
                        (-128, (-.44, .34, .12), (-.68, .38, -.26), .20), (-102, (-.50, .12, .14), (-.76, .04, -.06), .16)):
        h.add([(az, 66, .02), (az, 35, .11), ("p", *m), ("p", *t)], w, .085, tip=.85)
    for az, el, n, w, lean in ((172, 14, .42, .20, (-.1, .5, -.1)), (-140, 12, .50, .21, (-.4, .4, -.1)), (-100, 14, .44, .20, (-.6, .1, -.1)), (130, 16, .32, .17, (.1, .4, .0)),
                               (-165, 44, .48, .21, (-.4, .4, .2)), (-118, 40, .52, .21, (-.6, .2, .15)), (-95, 60, .40, .19, (-.6, .1, .3)), (145, 46, .34, .19, (.0, .4, .2)),
                               (-160, 74, .40, .20, (-.4, .4, .3)), (100, 58, .26, .17, (.1, .4, .3))):
        h.spike(az, el, n, w, lean)
    # the short side, swept back over the ear
    for az, el, w in ((62, 30, .10), (74, 14, .10), (90, 6, .10)):
        h.add([(az * .7, 60, .02), (az, 38, .08), (az + 18, el, .09), (az + 44, el - 16, .14)], w)
    # falls the other way from the parting
    h.add([(36, 58, .02), (48, 42, .11), (60, 20, .10), (64, -16, .06)], .085, shadow=True)
    h.add([(34, 52, .02), (36, 42, .11), (46, 26, .11), (52, 2, .08)], .075, shadow=True)
    h.add([(30, 60, .02), (12, 48, .11), (18, 30, .115), (34, 8, .085)], .085, shadow=True)
    # the great sweep
    h.add([(38, 46, .01), (14, 50, .10), (-12, 36, .13), (-19, 6, .075), ("p", -.105, -.425, .35), ("p", -.145, -.42, .14), ("p", -.13, -.40, -.08)], .17, shadow=(.42, .70), peak=.5, tip=.8)
    h.add([(38, 58, .02), (0, 58, .13), (-36, 38, .15), (-42, 4, .12), ("p", -.255, -.41, .16), ("p", -.20, -.42, -.18)], .16, peak=.5, tip=.8)
    h.add([(36, 70, .02), (-40, 64, .15), (-66, 34, .16), (-66, 0, .14), ("p", -.43, -.20, .06), ("p", -.42, -.30, -.32)], .16, peak=.5, tip=.8)
    # one that will not lie down
    h.add([(40, 66, .02), (22, 68, .20), (2, 62, .34)], .05, tip=1.1, shine=False)


def long(h):
    """Straight, with a fringe. The locks of the crown meet in one point under the last of them, so no loose ends lie on top."""
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 4), (100, -4), (130, -26), (180, -36)]), crown=.085)
    whorl = (180, 74, .080)
    for az, w, end in ((180, .22, -1.05), (150, .21, -.95), (-150, .21, -1.0), (120, .20, -.88), (-120, .20, -.92), (96, .16, -.74), (-96, .16, -.70)):
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        h.add([whorl, (az, 44, .115), (az, 8, .12), ("p", .45 * x, .06 + .52 * y, .15), ("p", .47 * x, max(.16 + .44 * y, .40), -.35),
               ("p", .44 * x, max(.20 + .42 * y, .48), end)], w, .03, root=.05, peak=.45, tip=.7)
    for s in (1, -1):
        h.add([whorl, (s * 78, 46, .115), (s * 80, 8, .11), ("p", s * .43, -.05, .08), ("p", s * .43, -.12, -.30), ("p", s * .38, -.17, -.60)], .12, .035, root=.05, peak=.4, tip=.75)
        h.add([whorl, (s * 60, 46, .11), (s * 64, 8, .09), ("p", s * .372, -.17, .12), ("p", s * .345, -.21, -.26)], .10, .035, root=.05, peak=.4, tip=.8)
    for az, w, el in ((47, .085, -7), (-47, .085, -7), (29, .085, -1), (-29, .085, -2), (14, .085, -3), (-14, .085, -1), (-1, .085, 1)):
        h.add([whorl, (az, 62, .125), (az, 34, .125), (az, 14, .095), (az * 1.03, el, .07)], w, .035, root=.05, peak=.45, tip=.85, shadow=True)


STYLES = {"wild": (wild, (50, 43)), "long": (long, (47, 37))}
