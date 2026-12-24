"""The heads of the two psychics: their faces, hair that has lost its weight, and what stands behind it. Unit as in head.py."""
import math

import numpy as np

import head
from hair import Hair
from head import CENTRE
from kit import curve, hoop, lock, sheet, through, unit


def eye(e, side):
    """The shared eye, with a white ring in the iris and a smaller pupil."""
    shapes = head.eye(e, side)
    at = [c for c, _ in shapes].index("iris light") + 1
    x, z, r = side * (e["x"] - .04 * e["half"]), e["z"] + .003, e["iris"]
    round_ = lambda w: [(x + r * w * math.cos(2 * math.pi * (i + .5) / 14), z + r * w * 1.12 * math.sin(2 * math.pi * (i + .5) / 14)) for i in range(14)]
    return shapes[:at] + [("white", round_(.64)), ("iris", round_(.47)), ("line", round_(.27))] + shapes[at + 1:]


class Lifted(Hair):
    """Locks that have lost their weight: they leave the skull straight out, turn upwards, and drift."""
    def up(self, az, el, long_, width, drift, colour):
        a = self.skull.on(az, el, -.06)
        out, drift, sky = unit(a - CENTRE), np.array(drift, float), np.array((0, 0, 1.0))
        b = a + out * long_ * .36
        c = b + unit(out * .55 + sky * .75 + drift * .4) * long_ * .36
        d = c + unit(sky * 1.1 + drift * .45 - out * .10) * long_ * .30
        ts = (0, .16, .34, .54, .72, 1)
        v, f = lock([a, b, c, d], width, width * .62, self.out, ts, peak=.24, root=.66, tip=1.2, dent=.9)
        at = 4 * 4
        for i in (0, 2):                # the light eats its way down along the edges
            v[at + i] = v[at + i] + (v[at - 4 + i] - v[at + i]) * .45
        colours = ["hair tip" if i >= at else colour for i in range(len(f))]
        colours[-1] = colour
        self.figure.add([self.put(p) for p in v], f, colours, self.weights)

    def ribbon(self, points, width, tear, side):
        """A broad band of hair, on edge, so that it is seen from behind and from the side. width: half of it at shares of the way."""
        wide, rows, cols, grid = curve(width), 11, (-1, -.55, 0, .5, 1), []
        for r in range(rows + 1):
            row = []
            for s, gone in zip(cols, tear):
                t = r / rows * (1 - gone)
                p, q, o = through(points, (t, min(t + .02, 1), max(t - .02, 0)))
                across = unit(np.cross(unit(q - o), (side * .8, -.6, .25)))
                across = across if across[2] > 0 else -across
                row.append(p + across * s * wide(t) + np.array((side * .8, -.6, 0)) * .05 * (1 - s * s))
            grid.append(row)
        v, outer, inner, rim = sheet(grid, .035, lambda p: np.array((side * .8, -.6, 0)))
        colours = ["hair light" if i // 2 % 4 == 2 else "hair" for i in range(len(outer))] * 2 + ["hair"] * len(rim)
        self.figure.add([self.put(p) for p in v], outer + inner + rim, colours, self.weights)


def weightless(h):
    """Straight up and outwards, in many pointed locks."""
    h.cap(curve([(0, 37), (30, 36), (52, 28), (70, 11), (84, 2), (98, -4), (120, -22), (180, -30)]))
    for i, (az, el, n, w, drift) in enumerate((
            # along the brow
            (6, 46, .50, .13, (.35, -.15, 0)), (-20, 46, .74, .16, (-.35, -.1, 0)), (32, 43, .66, .15, (.6, 0, 0)), (-46, 40, .52, .14, (-.8, 0, 0)), (56, 33, .72, .15, (.8, 0, -.1)), (-68, 27, .74, .16, (-.9, 0, -.2)),
            # the crown
            (14, 66, .86, .17, (.15, 0, 0)), (-38, 64, .72, .16, (-.4, 0, 0)), (64, 58, .62, .16, (.5, 0, 0)), (-88, 54, .92, .18, (-.6, 0, 0)), (112, 54, .90, .18, (.5, .1, 0)), (-132, 58, .70, .17, (-.3, .2, 0)),
            (165, 58, .84, .18, (.1, .4, 0)), (-150, 80, .98, .18, (-.12, .05, 0)),
            # the sides and the back
            (78, 24, .50, .14, (.8, 0, -.2)), (-92, 24, .56, .15, (-.9, 0, -.2)), (104, 26, .82, .17, (.7, .1, -.1)), (-120, 26, .86, .18, (-.7, .2, 0)), (134, 28, .66, .16, (.3, .4, 0)), (-150, 28, .82, .18, (-.3, .5, 0)),
            (162, 24, .78, .18, (.1, .5, 0)), (96, 0, .58, .13, (.7, .1, -.2)), (-100, 0, .62, .13, (-.8, .1, -.2)), (122, -2, .74, .16, (.6, .3, -.1)), (-130, -2, .60, .15, (-.4, .4, 0)),
            (150, -4, .56, .15, (.1, .5, 0)), (-164, -2, .74, .17, (-.1, .6, 0)), (130, -24, .54, .12, (.5, .4, -.2)), (-134, -24, .60, .13, (-.5, .4, -.2)),
            (158, -26, .60, .13, (.2, .5, -.1)), (-168, -26, .48, .12, (0, .5, 0)))):
        h.up(az, el, n * (.96 if el < 50 else .78), w * (1.0, .84, .92)[i % 3], drift, "hair light" if i % 3 == 1 else "hair")
    # thin ones that have come loose over the brow
    for way, w in (((-2, 52, .02), (-6, 42, .13), (-15, 24, .16), (-20, 4, .13), (-15, -8, .16)), .085), (((-14, 52, .02), (-22, 42, .12), (-34, 26, .14), (-41, 8, .13)), .080), \
                  (((10, 52, .02), (12, 42, .13), (22, 28, .15), (30, 14, .13)), .085), (((30, 48, .02), (38, 38, .11), (46, 24, .12), (50, 6, .13)), .075), (((2, 50, .02), (4, 42, .11), (6, 30, .13), (3, 20, .12)), .055):
        h.add(list(way), w, shadow=True, shine=False)
    h.add([(58, 30, .02), (61, 18, .08), (64, 4, .10), (60, -10, .13)], .070, shadow=True, shine=False)
    h.add([(-60, 30, .02), (-62, 18, .08), (-65, 2, .10), (-62, -14, .14)], .075, shadow=True, shine=False)


def ribbons(h):
    """Parted, smooth over the crown, and behind it two broad ribbons that float."""
    h.cap(curve([(0, 42), (40, 36), (62, 14), (80, 4), (100, -4), (130, -26), (180, -34)]), crown=.125)
    whorl = (180, 78, .125)
    # behind, everything gathers in the roots of the two ribbons
    for s in (1, -1):
        for az, w, z in ((166, .20, .37), (138, .21, .41), (114, .20, .45), (92, .17, .49)):
            h.add([whorl, (s * az, 48, .130), (s * az, 14, .115), ("p", s * .25, .51, z)], w, .045, root=.05, peak=.5, tip=.45)
        along = np.array((s * .55, .72, -.28))
        v, f = hoop((s * .27, .54, .42), unit(np.cross(along, (0, 0, 1))) * .085, unit(np.cross(unit(np.cross(along, (0, 0, 1))), along)) * .135, .028, .050, 12)
        h.figure.add([h.put(p) for p in v], f, "gold", h.weights)
    for s in (1, -1):
        h.ribbon([(s * .16, .28, .52), (s * .28, .56, .42), (s * .58, .86, .20), (s * .94, 1.10, .16), (s * 1.26, 1.32, .38), (s * 1.50, 1.48, .76), (s * 1.86, 1.62, .98)],
                 [(0, .09), (.14, .11), (.34, .23), (.58, .27), (.80, .22), (1, .09)], (.24, .10, .0, .05, .20), s)
        h.add([whorl, (s * 74, 48, .115), (s * 76, 10, .10), ("p", s * .42, -.10, .10), ("p", s * .46, -.16, -.22), ("p", s * .56, -.20, -.44)], .125, .035, root=.05, peak=.4, tip=.75)
        h.add([whorl, (s * 58, 48, .11), (s * 62, 10, .09), ("p", s * .365, -.19, .14), ("p", s * .355, -.24, -.14)], .095, .035, root=.05, peak=.4, tip=.8)
    for az, w, end, el in ((7, .11, 27, 3), (-7, .075, -13, 12), (-13, .10, -33, 0), (27, .10, 46, -4), (-28, .10, -47, -6), (44, .09, 58, -14), (-44, .09, -58, -16)):
        h.add([whorl, (az, 62, .150), (az, 38, .130), ((az + end) / 2, 20, .10), (end, el, .07)], w, .035, root=.05, peak=.45, tip=.85, shadow=True)
    ornaments(h)


def ornaments(h):
    """A band over the crown, and a plain ring that stands behind the head."""
    band = [h.skull.on(az, el, .158) for az, el in [(90, 8), (90, 24), (90, 40), (90, 56), (90, 72), (90, 88), (-90, 72), (-90, 56), (-90, 40), (-90, 24), (-90, 8)]]
    v, f = [], []
    for i, p in enumerate(band):
        along, out = unit(band[min(i + 1, 10)] - band[max(i - 1, 0)]), unit(p - CENTRE)
        wide = unit(np.cross(along, out))
        v += [p - wide * .045 - out * .05, p - wide * .035 + out * .022, p + wide * .035 + out * .022, p + wide * .045 - out * .05]
    f = [(i * 4 + c, i * 4 + (c + 1) % 4, i * 4 + 4 + (c + 1) % 4, i * 4 + 4 + c) for i in range(10) for c in range(4)] + [(3, 2, 1, 0), (40, 41, 42, 43)]
    h.figure.add([h.put(p) for p in v], f, "gold", h.weights)
    v, f = hoop((0, .46, .76), (.72, 0, 0), (0, .10, .71), .022, .022, 32)
    h.figure.add([h.put(p) for p in v], f, "gold", h.weights)
