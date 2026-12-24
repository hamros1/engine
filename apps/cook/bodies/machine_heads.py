"""The heads of the machine bodies: eyes, seams, and the hair of both."""
import math

import numpy as np

from hair import Hair
from head import eye
from kit import curve, stroke, unit


def jaw_plate(side):
    """Steel from the ear to the chin, with one slit of light. It ends below the ear, where x can go no further."""
    top = [(1, .335), (.300, .262), (.235, .190), (.165, .135), (.105, .098), (.058, .062), (.040, .034)]
    low = [(.036, .010), (.050, .010), (1, .010)] + [(1, z) for z in (.05, .10, .15, .20, .25, .30)]
    turn = lambda p: [(side * x, z) for x, z in p]
    return [("steel dark", turn(top + low)), ("frame", stroke(turn([(.338, .335)] + top[1:]), lambda s: .010)),
            ("glow", stroke(turn([(.180, .088), (.225, .122), (.262, .160), (.290, .202)]), lambda s: .017))]


def look(e, seams=(), jaw=False):
    """Both eyes with a white of their own (sclera), seams: (colour, points, width) on the left, and a jaw of steel if asked for."""
    face = []
    for side in (1, -1):
        shapes = eye(e, side)
        shapes[0], shapes[1] = ("sclera", shapes[0][1]), ("sclera shade", shapes[1][1])
        face += jaw_plate(side) if jaw else []
        face += [(c, stroke(p, lambda s, w=w: w)) for c, p, w in seams] if side > 0 else []
        face += shapes
    return face


class TwoTone(Hair):
    """Hair whose locks have another colour below, but not at their roots, where it would show at the crown."""
    below = "hair"

    def add(self, *points, under=None, ember=False, **k):
        first = len(self.figure.f)
        super().add(*points, **k)
        for i in range(first, len(self.figure.f)):
            f, c = self.figure.f[i]
            if under == "all":
                c = "hair dark"
            elif len(f) == 4 and (i - first) % 4 > 1 and i - first > 7 and i < len(self.figure.f) - 5:
                c = self.below
            if ember and i >= len(self.figure.f) - 9:      # the last ring glows darkly, the point after it brightly
                c = "ember dark" if len(f) == 4 and i < len(self.figure.f) - 5 else "ember" if len(f) == 3 else c
            self.figure.f[i] = (f, c)


def mane(h):
    """Shaved at the sides, one heavy mane from the forehead to the nape, blown backwards. Its ends glow like coal."""
    first = len(h.figure.f)
    h.cap(curve([(0, 40), (25, 39), (46, 32), (60, 18), (76, 4), (92, -2), (108, -20), (130, -32), (180, -38)]), off=.034, crown=.060)
    h.figure.f[first:] = [(f, "shaved") for f, _ in h.figure.f[first:]]
    h.below = "hair dark"
    wind = np.array((0, 1.0, .05))

    def blade(way, lat, long_, width, up):
        """way: how far over the head, 0 the face, 90 the crown, 180 the back. lat: degrees to the side."""
        w, s = math.radians(way), math.radians(lat)
        out = np.array((math.sin(s), -math.cos(s) * math.cos(w), math.cos(s) * math.sin(w)))
        a = h.skull.on(math.degrees(math.atan2(out[0], -out[1])), math.degrees(math.asin(out[2])), -.03)
        go = unit(np.array((0, math.sin(w), math.cos(w))) + .9 * wind)
        b = a + out * long_ * up + go * long_ * .10
        c = b + out * long_ * up * .35 + go * long_ * .42
        d = c + go * long_ * .50 + (.10 * math.sin(s), 0, 0)
        h.add([("p", *q) for q in (a, b, c, d)], width, .085, ember=True, tip=.85, peak=.38, root=.75, shine=False, follow=.35, steps=(0, .22, .45, .64, .80, 1))
    for i, (way, long_, up) in enumerate(((42, .56, .40), (60, .62, .40), (80, .64, .34), (102, .62, .32), (124, .58, .30), (148, .52, .28), (176, .46, .24))):
        for lat in (-25, 0, 25) if i % 2 else (-13, 13, 30 if i % 4 else -30):
            blade(way + (lat % 7), lat, long_ * (1 if lat else 1.12), .185 if lat else .20, up)
    # one lock hangs over the forehead
    h.add([(-6, 44, .0), (-10, 42, .13), (-15, 27, .12), (-12, 6, .06)], .070, .04, ember=True, root=.5, peak=.35, tip=.9, shine=False, shadow=True, steps=(0, .22, .45, .64, .80, 1))


def bob(h):
    """Cut on a slant: long before the left ear, short at the right, another colour below."""
    h.below = "hair dark"
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 2), (100, -4), (130, -22), (180, -30)]), crown=.12)
    whorl, few = (180, 80, .165), (0, .2, .4, .6, .8, 1)
    # how low it ends around the head: from the right cheek over the neck to the left cheek
    low = curve([(-90, .16), (-60, .10), (0, .00), (60, -.12), (90, -.26)])
    # below, seen where the locks part and under their ends
    for back in (-78, -46, -14, 18, 50, 80):
        az = 180 - back
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        end = low(back) - .13
        h.add([(az, 4, .05), ("p", .43 * x, .06 + .46 * y, end + .22), ("p", .40 * x, .06 + .44 * y, end)], .21, .03, under="all", shine=False, tip=.6, peak=.5, root=.8, steps=(0, .35, .7, 1))
    # four layers of pointed locks, each shorter than the one below it and lying further out
    h.below = "hair"
    for back, end, r, w in ((-84, .10, .49, .16), (-60, -.04, .52, .15), (-38, .06, .49, .16), (-16, -.10, .52, .16), (8, .00, .49, .16), (32, -.16, .52, .16), (57, -.06, .49, .16), (82, -.24, .52, .15),
                            (-70, .26, .58, .13), (-32, .17, .59, .14), (0, .25, .59, .13), (30, .10, .59, .14), (68, .16, .58, .13)):
        az = 180 - back
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        kick = r + .03 if r > .54 else r - .10
        h.add([whorl, (az, 46, .150 + (r - .49) * .6), (az, 14, r - .325), ("p", r * x, .06 + (r + .03) * y, max(end + .20, .16)), ("p", kick * x, .06 + (kick + .03) * y, end)],
              w, .05, root=.05, peak=.60, tip=.95, shine=False, steps=few)
    h.below = "hair dark"
    # the long points before the ears
    h.add([whorl, (74, 46, .13), (70, 14, .13), ("p", .450, -.13, .16), ("p", .455, -.22, -.14), ("p", .350, -.27, -.50)], .14, .05, root=.05, peak=.5, tip=.7, steps=few)
    h.add([whorl, (-74, 46, .13), (-72, 14, .13), ("p", -.450, -.12, .22), ("p", -.400, -.20, -.02)], .125, .05, root=.05, peak=.45, tip=.7, steps=few)
    h.below = "hair"
    # the fringe falls from a parting at the right over towards the left, lower and lower
    part = (-50, 78, .155)
    for az, el, w, side, off in ((-54, -4, .085, -60, .07), (-36, 12, .080, -44, .08), (-16, 9, .110, -30, .09), (10, 1, .125, -12, .10), (36, -8, .125, 10, .11), (56, -22, .105, 32, .10)):
        h.add([part, (side, 52, .135), ((side + az) / 2, 30, .135), (az, el + 13, .105), (az * 1.05, el, off)], w, .045, root=.05, peak=.55, tip=.75, shadow=True, steps=few)
    # a shorter tier over the back, which ends in points and breaks the long lines
    for az, turn, end, w in ((174, 14, 10, .15), (-150, -20, 18, .15), (138, 18, 16, .15), (-112, -16, 24, .13), (108, 14, 22, .13)):
        h.add([whorl, (az - turn * .5, 50, .195), (az, 28, .245), (az + turn, end, .290)], w, .05, root=.05, peak=.55, tip=.9, shine=False, steps=(0, .25, .5, .75, 1))
