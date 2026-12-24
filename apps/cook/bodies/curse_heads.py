"""Faces and hair of the curse users. Unit as in head.py: 1 = chin to crown."""
import math

import numpy as np

from head import SIZE, eye, mouth, put
from kit import curve, tube, unit

MAN = [(0, .004), (.006, .040), (.02, .078), (.05, .136), (.10, .202), (.16, .252), (.24, .292), (.32, .322), (.40, .343), (.48, .358), (.56, .372)]


def flat_eye(e, side):
    """The eye of the example, but no light on it reaches over the lid."""
    shapes = eye(e, side)
    lid = max(z for _, z in shapes[0][1]) - .012
    for i in (6, 7):
        shapes[i] = ("white", [(x, min(z, lid)) for x, z in shapes[i][1]])
    return shapes


def frown(sad=1, z=.118):
    """Mouth, nose and lip of these faces, for add_head."""
    return dict(lips=mouth(.044, .006 * sad, z), nose=((.002, .205), (.026, .214), (.006, .250)), lip=((-.016, .084), (.016, .084), (.007, .078), (-.007, .078)))


def curtain(h):
    """The executioner: black, to the jaw, parted at the left. One wing of it hides the right eye. That lock and two more at its side are white as bone."""
    h.cap(curve([(0, 42), (40, 38), (62, 14), (80, 2), (100, -8), (130, -28), (180, -34)]), crown=.085)
    top = (28, 74, .10)
    # behind: a close layer that stays inside the collar, and over it blades of uneven length that turn outwards
    for az, w, end in ((180, .20, .12), (150, .20, .08), (-150, .20, .10), (120, .19, .06), (-120, .19, .08), (96, .15, .10), (-96, .16, .10)):
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        h.add([top, (az, 50, .09), (az, 12, .09), ("p", .43 * x, .05 + .43 * y, .28), ("p", .40 * x, .05 + .42 * y, end)], w, .05, root=.05, peak=.5, tip=.75)
    for az, end, far, w in ((168, .30, .66, .15), (-166, .20, .60, .17), (138, .24, .62, .14), (-136, .34, .70, .16), (110, .32, .60, .13), (-108, .32, .56, .15)):
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        h.add([top, (az, 60, .13), (az, 26, .155), ("p", .54 * x, .05 + .54 * y, end + .16), ("p", far * x, .05 + far * y, end)], w, .06, "hair bone" if az == -108 else None, root=.05, peak=.5, tip=.9)
    for az, el, n, w, lean in ((160, 52, .30, .17, (.0, .5, -.3)), (-140, 48, .34, .18, (-.4, .4, -.3)), (110, 50, .26, .16, (.5, .2, -.3)), (-172, 72, .26, .16, (-.1, .5, .0))):
        h.spike(az, el, n, w, lean)
    h.add([top, (-78, 54, .12), (-84, 20, .12), ("p", -.43, .0, .30), ("p", -.42, -.04, .14)], .16, root=.05, peak=.5, tip=.75)
    h.add([top, (52, 60, .09), (53, 45, .08), (57, 30, .07), (62, 10, .05), ("p", .36, -.13, .30)], .13, .09, root=.3, peak=.3, tip=.6, dent=1)     # under the others, so that no light comes through
    # the left side, behind and before the ear
    h.add([top, (66, 52, .115), (74, 18, .115), ("p", .43, -.06, .32), ("p", .40, -.11, .20)], .11, root=.1, peak=.5, tip=.85)
    h.add([top, (44, 54, .11), (54, 26, .10), ("p", .365, -.26, .28), ("p", .33, -.36, .00)], .080, root=.1, peak=.5, tip=.85, shadow=True)
    h.add([top, (30, 56, .11), (33, 38, .09), (40, 12, .09), (50, -4, .11)], .055, root=.2, peak=.5, tip=.9, shadow=True)
    # the wing over the right eye, in three
    h.add([top, (10, 58, .15), (-14, 36, .15), (-19, 4, .085), ("p", -.125, -.43, .30), ("p", -.09, -.44, .06)], .12, colour="hair bone", shadow=(.45, .75), root=.2, peak=.5, tip=.8)
    h.add([top, (-14, 62, .15), (-36, 36, .15), (-38, 2, .12), ("p", -.28, -.39, .18), ("p", -.24, -.46, -.10)], .14, root=.2, peak=.5, tip=.8)
    h.add([top, (-46, 62, .15), (-64, 32, .15), (-64, 0, .13), ("p", -.45, -.18, .14), ("p", -.46, -.32, -.08)], .15, colour="hair bone", root=.2, peak=.5, tip=.85)
    h.add([top, (18, 62, .15), (0, 44, .14), (-3, 16, .12), ("p", -.03, -.48, .36)], .035, root=.1, tip=1.0, shine=False)


def tied(h):
    """The one who commands: straight, a fringe cut in one line, two locks cut at the jaw, the rest tied low."""
    h.cap(curve([(0, 40), (40, 36), (62, 14), (80, 0), (100, -8), (130, -30), (180, -40)]), crown=.12)
    whorl = (180, 80, .135)
    for az, w in ((180, .19), (154, .18), (-154, .18), (128, .18), (-128, .18), (104, .16), (-104, .16)):
        x, y = math.sin(math.radians(az)), -math.cos(math.radians(az))
        h.add([whorl, (az, 52, .135), (az, 10, .115), ("p", .36 * x, .14 + .42 * y, .16), ("p", .04 * x, .52, .02)], w, .05, root=.05, peak=.45, tip=.35)
    for s in (1, -1):
        h.add([whorl, (s * 84, 50, .135), (s * 86, 10, .115), ("p", s * .425, -.02, .20), ("p", s * .435, -.03, .04)], .145, .045, root=.05, peak=.4, tip=.16)
        h.add([whorl, (s * 62, 50, .135), (s * 65, 8, .105), ("p", s * .405, -.17, .16), ("p", s * .42, -.20, -.13)], .085, .045, root=.05, peak=.4, tip=.13)
    for az, w in ((49, .085), (35, .085), (21, .085), (7, .085), (-7, .085), (-21, .085), (-35, .085), (-49, .085)):
        h.add([whorl, (az, 64, .145), (az, 36, .135), (az, 14, .10), (az * 1.02, 1 - abs(az) * .08, .075)], w, .035, root=.05, peak=.45, tip=.14, shadow=True)
    # the tail down the back
    for x, w, end in ((0, .16, -2.05), (.105, .11, -1.80), (-.105, .11, -1.92)):
        h.add([("p", x * .3, .48, .06), ("p", x, .66, -.14), ("p", x * 1.5, .76, -.60), ("p", x * 1.6, .81, -1.20), ("p", x * .8, .80, end)], w, .085, root=.6, peak=.3, tip=.4, shine=False)


def knotted(h):
    """The warden: drawn up into a loose knot, streaked with grey, some of it fallen out."""
    h.cap(curve([(0, 40), (30, 40), (52, 26), (66, 8), (80, 4), (100, -4), (130, -24), (180, -34)]), off=.035, crown=.07)
    tie = ("p", 0, .20, 1.085)
    line = curve([(0, 40), (30, 39), (52, 25), (66, 8), (80, 4), (100, -4), (130, -24), (180, -34)])
    grey = (1, 4, 9, 12)
    angles = [-172, -146, -120, -96, -76, -56, -37, -19, 0, 19, 37, 56, 76, 96, 120, 146, 172]
    for i, az in enumerate(angles):
        low = line(abs(az))
        h.add([(az, low - 1, .012), (az, low + 10, .055), (az * .97, (low + 82) / 2, .105), (az, 78, .085), tie], .115 if abs(az) > 60 else .085, .06, "hair grey" if i in grey else None,
              root=.75, peak=.25, tip=.45, shine=False)
    # the knot: thick strands folded over each other
    for i in range(6):
        a = 2 * math.pi * i / 6
        x, y = math.sin(a), math.cos(a)
        h.add([("p", .03 * x, .21 + .03 * y, 1.04), ("p", .155 * x, .22 + .155 * y, 1.10), ("p", .13 * x + .05 * y, .23 + .13 * y - .05 * x, 1.24), ("p", -.06 * x, .23 - .06 * y, 1.27)], .095, .075,
              "hair grey" if i == 2 else None, root=.6, peak=.4, tip=.5, shine=False, steps=(0, .25, .5, .75, 1))
    for end, w in (((.24, .36, 1.32), .05), ((-.20, .42, 1.27), .055), ((-.02, .46, 1.12), .05)):
        h.add([("p", 0, .24, 1.17), ("p", end[0] * .6, .24 + (end[1] - .24) * .6, end[2] + .02), ("p", *end)], w, .05, root=.8, tip=1, shine=False, steps=(0, .35, .7, 1))
    # what has fallen out
    h.add([(24, 44, .03), (38, 38, .12), (52, 12, .11), ("p", .355, -.26, .22), ("p", .33, -.31, -.05)], .055, shadow=True, root=.5, tip=.9, shine=False)
    h.add([(-14, 44, .03), (-30, 40, .12), (-47, 14, .11), ("p", -.345, -.30, .26), ("p", -.31, -.35, .06)], .05, colour="hair grey", shadow=True, root=.5, tip=.9, shine=False)
    h.add([(8, 42, .03), (15, 38, .11), (19, 20, .11), (17, 2, .08)], .035, shadow=True, root=.5, tip=1, shine=False)
    for az, x, y, end in ((150, .20, .44, -.16), (-155, -.18, .46, -.22), (180, .02, .50, -.10)):
        h.add([(az, -22, .02), ("p", x * 1.1, y - .02, .16), ("p", x, y + .04, end)], .07, root=.7, tip=.9, shine=False, steps=(0, .3, .6, .85, 1))
    pin(h)


def pin(h):
    """A long pin through the knot, with a red ball."""
    a, b = np.array((-.40, .15, 1.13)), np.array((.34, .30, 1.22))
    along = unit(b - a)
    side = unit(np.cross(along, (0, 0, 1)))
    up = np.cross(side, along)
    v, f = tube([(put(a + (b - a) * t), side * r * SIZE, up * r * SIZE) for t, r in ((0, .006), (.12, .015), (.95, .019), (1, .012))], 5, closed=True)
    h.figure.add(v, f, "wood", h.weights)
    v, f = tube([(put(b + along * (d - .02)), side * r * SIZE, up * r * SIZE) for d, r in ((-.030, .02), (-.012, .046), (.02, .046), (.045, .02))], 6, closed=True)
    h.figure.add(v, f, "cord", h.weights)
