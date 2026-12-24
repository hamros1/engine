"""Hair as a few large locks over a close cap. Unit as in head.py."""
import math

import numpy as np

from head import CENTRE, HELD
from kit import lock, rings, smooth, through, unit

STEPS = (0, .12, .26, .40, .54, .68, .82, .93, 1)


class Hair:
    def __init__(self, figure, skull, band, weights=HELD):
        """band: between which heights in degrees the light lies on it."""
        self.figure, self.skull, self.put, self.band, self.weights, self.shadows = figure, skull, skull.put, band, weights, []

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

    def add(self, points, width, thick=.055, colour=None, shadow=None, shine=True, steps=STEPS, flat=1.0, follow=.45, **k):
        points = [self.at(q) for q in points]
        ts = list(steps)
        bright = None
        if shine:
            # two rings lie on the edges of the band of light, wherever it crosses this lock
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
        if colour:
            colours = [colour] * len(f)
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
        f = rings(len(rows) - 1, k)
        f += [((len(rows) - 1) * k + i, (len(rows) - 1) * k + (i + 1) % k, len(v) - 1) for i in range(k)]
        colours = ["hair dark" if i < 2 * k and abs(-180 + 360 * (i % k + .5) / k) < 115 else "hair" for i in range(len(f))]
        self.figure.add([self.put(p) for p in v], f, colours, self.weights, lambda p: p - self.put(CENTRE))
