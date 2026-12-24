"""Faces and hair of the people of Tomoshibi. Unit as in head.py: 1 = chin to crown."""
import math

import numpy as np

from curse_heads import flat_eye
from hair import Hair
from head import CENTRE, SIZE, put
from kit import curve, hoop, stroke, tube, unit

LINE = [(0, 40), (30, 39), (52, 26), (66, 8), (80, 2), (100, -4), (130, -24), (180, -34)]       # where hair begins, at each angle from the face
HIGH = [(0, 54), (18, 50), (32, 56), (46, 44), (60, 16), (76, 6), (92, 0), (110, -14), (140, -28), (180, -34)]      # an old man's
LOOSE = [(0, 38), (40, 34), (62, 14), (80, 0), (100, -8), (130, -28), (180, -36)]
OLD = [(0, .006), (.006, .050), (.02, .092), (.05, .154), (.10, .226), (.16, .280), (.24, .320), (.32, .342), (.40, .352), (.48, .362), (.56, .372)]
WAY = (0, .2, .4, .6, .8, 1)


def direction(az, el):
    a, e = math.radians(az), math.radians(el)
    return np.array((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))


def swell(a=.1):
    return lambda t: math.sin(math.pi * min(t + a, 1))


def combed(h, az, tie, width, off=.10, colour=None, low=None, end=None, thick=.055, **k):
    """A strand drawn over the skull from the edge of the hair to where it is tied. tie: angles. end: the knot itself."""
    low = curve(LINE)(abs(az)) if low is None else low
    a, b = direction(az, low), direction(*tie)
    points = []
    for t, up in ((0, .012), (.12, off * .7), (.42, off), (.74, off)):
        d = unit(a * (1 - t) + b * t)
        points.append((math.degrees(math.atan2(d[0], -d[1])), math.degrees(math.asin(d[2])), up))
    points.append(end or (*tie, off))
    h.add(points, width, thick, colour, **{"root": .75, "peak": .35, "tip": .35, "shine": False, "steps": WAY, **k})


# ------------------------------------------------------------------ faces
def smile(half=.056, z=.136, deep=.036):
    """An open mouth with teeth. Its upper line is given to add_head as the lips."""
    us = (-1, -.6, -.2, .2, .6, 1)
    top = lambda u: z - .012 * (1 - u * u)
    low = lambda u: z - .012 - deep * (1 - u * u) ** .7 + .012 * u * u
    return [("mouth", [(half * u, top(u)) for u in us] + [(half * u, low(u)) for u in us[-2:0:-1]]),
            ("white", [(half * u * .86, top(u) - .001) for u in us] + [(half * u * .80, top(u) - .013) for u in us[::-1]])]


def freckles():
    """A few strokes over each cheek."""
    shapes = []
    for s in (1, -1):
        for x, z in ((.105, .292), (.140, .270), (.176, .288), (.205, .264), (.236, .286)):
            shapes.append(("freckle", stroke([(s * x - .006, z + .007), (s * x, z), (s * x + .006, z - .007)], lambda t: .010 * swell()(t) + .002)))
    return shapes


def old_face(e):
    """The left eye is open, the right one closed by a scar. Lines of his years."""
    line = lambda c, p, w: (c, stroke(p, lambda t: w * swell(.12)(t) + .001))
    shapes = [line("skin shade", [(-.262, .60), (-.225, .50), (-.195, .40), (-.185, .30), (-.200, .225)], .034), line("scar", [(-.258, .59), (-.225, .50), (-.195, .40), (-.188, .31), (-.200, .235)], .014)]
    for s in (1, -1):
        shapes.append(line("skin line", [(s * .078, .232), (s * .112, .195), (s * .128, .150)], .009))
        shapes.append(line("skin line", [(s * .100, .338), (s * .150, .318), (s * .215, .322)], .007))
        for k, (x, z) in enumerate(((.300, .43), (.302, .40), (.296, .37))):
            shapes.append(line("skin line", [(s * (x - .012), .405 + (z - .40) * .5), (s * (x + .016), z)], .007))
    for z, w in ((.665, .17), (.625, .20), (.588, .12)):
        shapes.append(line("skin line", [(w * t, z - .014 * abs(t)) for t in (-1, -.5, 0, .5, 1)], .008))
    shut = [(-e["x"] + e["half"] * u, e["z"] - .030 + .016 * u * u) for u in (-1, -.6, -.2, .2, .6, 1)]
    shapes.append(line("line", shut, .022))
    shapes.append(line("skin line", [(x, z - .030) for x, z in shut[1:-1]], .007))
    return shapes + [s for s in flat_eye(e, 1) if s[0] != "brow"]


def shy(e):
    """A blush under both eyes."""
    return [("blush", stroke([(s * (e["x"] - .05 + .03 * i) - .010, .290), (s * (e["x"] - .05 + .03 * i) + .010, .262)], lambda t: .009 * swell()(t) + .002)) for s in (1, -1) for i in range(4)]


def knowing(e):
    """Shaded lids, dark lips, and a mole under the left eye."""
    shapes, X = [], lambda s, u: s * (e["x"] + e["half"] * u)
    for s in (1, -1):
        rise = [(-.9, .010), (-.4, .064), (.2, .076), (.8, .066), (1.30, .072)]
        shapes.append(("lid", [(X(s, u), e["z"] + z) for u, z in rise] + [(X(s, u), e["z"] + z) for u, z in ((1.0, .0), (.4, -.004), (-.4, -.008))]))
    lip = lambda half, up, down, z: [(-half, z + .008), (-half * .35, z + up), (0, z + up * .72), (half * .35, z + up), (half, z + .014), (half * .45, z - down), (0, z - down * 1.15), (-half * .45, z - down)]
    shapes.append(("lips", lip(.068, .017, .024, .122)))
    return shapes + [("line", [(.222 + .0085 * math.cos(a), .292 + .0085 * math.sin(a)) for a in np.arange(0, 6.2, 1.05)])]


def spectacles(figure, skull, held={"Head": 1}):
    """Round, too large for him, with the light on them."""
    for s in (1, -1):
        o = np.array((s * .178, -.404, .398))
        a, b = unit((1, s * .34, 0)), np.array((0, 0, 1.0))
        v, f = hoop(o, a * .138, b * .138, .012, .012, 18)
        figure.add([put(p) for p in v], f, "rim", held)
        front = unit(np.cross(a, b))
        front = front if front[1] < 0 else -front
        # what shines: a crescent at the upper edge, and a stroke across
        rim = lambda r, t: (r * math.cos(math.radians(t)), r * math.sin(math.radians(t)))
        crescent = [rim(.122, t) for t in range(62, 183, 20)] + [(-.080, .030), (-.040, .066), (.010, .092)]
        bar = [(.028, -.112), (.062, -.104), (.112, -.026), (.112, .012)]
        for shape in (crescent, bar):
            k = len(shape)
            v = [o + a * x + b * z + front * d for d in (-.004, .004) for x, z in shape]
            figure.add([put(p) for p in v], [tuple(range(k)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)], "shine", held)
        for p, q in (((s * .312, -.355, .420), (s * .392, .030, .440)), ((s * .050, -.440, .420), (0, -.452, .428))):
            p, q = np.array(p), np.array(q)
            side = unit(np.cross(q - p, (0, 0, 1)))
            v, f = tube([(put(c), side * .011 * SIZE, np.array((0, 0, .013 * SIZE))) for c in (p, q)], 4, closed=True)
            figure.add(v, f, "rim", held)


# ------------------------------------------------------------------ hair
def under_hair(figure, line=LINE, deep=5):
    """Takes away the skin that lies under the cap of the hair, where nobody can see it. line: as given to the cap."""
    low, kept = curve(line), []
    for f, colour in figure.f:
        if colour in ("skin", "skin shade") and figure.group[f[0]] == "head":
            d = (np.mean([figure.v[i] for i in f], 0) - put(CENTRE)) / SIZE
            if math.degrees(math.atan2(d[2], math.hypot(d[0], d[1]))) > low(abs(math.degrees(math.atan2(d[0], -d[1])))) + deep:
                continue
        kept.append((f, colour))
    figure.f = kept


def bushy_tail(h):
    """Chestnut, thrown to one side over the brow, the rest in a short thick tail that stands off like a brush."""
    h.cap(curve(LINE), off=.034, crown=.075)
    tie, knot = (-170, 32), ("p", -.08, .55, .82)
    for i, az in enumerate((-172, -146, -120, -97, -76, 76, 97, 120, 146, 172)):
        combed(h, az, tie, .125, .085, end=knot)
    for i, az in enumerate((-54, -34, -14, 8, 28, 50)):
        combed(h, az, tie, .115, .115, end=knot, low=52, shine=True, tip=.4)
    v, f = hoop((-.08, .570, .83), (.150, 0, 0), np.array((0, -.080, .128)), .030, .045, 10)
    h.figure.add([h.put(p) for p in v], f, "cord", h.weights)
    # the brush: an outer ring of fat locks, then the middle
    for x, z, far, w in ((.02, .42, .40, .17), (.34, .30, .40, .16), (-.36, .34, .42, .17), (.46, .02, .34, .16), (-.52, .06, .40, .17), (.34, -.26, .34, .16), (-.40, -.26, .36, .17), (-.04, -.40, .36, .17),
                         (-.02, .02, .62, .20), (.18, .14, .56, .16), (-.22, -.10, .56, .17)):
        o = np.array((-.08, .58, .84))
        way = np.array((x, far, z))
        h.add([("p", *(o + (x * .15, -.02, z * .15))), ("p", *(o + way * (.55, .42, .75) + (0, 0, .06))), ("p", *(o + way * (1.1, .85, 1.0))), ("p", *(o + way * (1.05, 1.30, 1.15) + (x * .15, 0, -.18)))], w, w * .62, root=.45, peak=.45, tip=.80,
              dent=.8, flat=.3, steps=WAY, shine=z > .15)
    # before the ears
    for s, end, w in ((1, .06, .085), (-1, -.04, .090)):
        h.add([(s * 40, 58, .06), (s * 58, 40, .115), (s * 66, 14, .115), ("p", s * .395, -.20, .26), ("p", s * .40, -.25, end)], w, shadow=True, root=.4, peak=.5, tip=.85)
    # the fringe, from a parting over the left eye, no two of the same length
    part = (26, 62, .10)
    for az, el, mid, w in ((50, -4, 44, .075), (36, 14, 34, .060), (20, 19, 22, .066), (5, 6, 10, .088), (-9, 17, -2, .070), (-24, -3, -14, .100), (-37, 12, -28, .075), (-48, -12, -36, .095)):
        h.add([part, (mid, 48, .130), ((mid + az) / 2, 30, .135), (az * .98, el + 12, .115), (az * 1.10, el, .100)], w, .050, root=.35, peak=.42, tip=1.15, shadow=True)
    h.add([(20, 72, .06), (8, 74, .22), (-10, 66, .36), (-20, 56, .34)], .045, .04, root=.6, tip=1.0, shine=False, steps=WAY)
    h.add([(60, 60, .06), (70, 62, .20), (88, 56, .30)], .045, .04, root=.6, tip=1.0, shine=False, steps=WAY)


def swept_back(h):
    """White, high at the brow, tied low behind."""
    h.cap(curve(HIGH), off=.030, crown=.060)
    tie, knot, low = (180, -12), ("p", 0, .56, .36), curve(HIGH)
    for i, az in enumerate((-170, -145, -118, -92, -70, -52, -36, -20, -6, 8, 22, 38, 54, 72, 94, 120, 146, 172)):
        combed(h, az, tie if abs(az) > 60 else (180, 6), .110 if abs(az) > 60 else .095, .085 + .02 * (i % 2), "hair dark" if i in (3, 11) else None, low(abs(az)) - 1, knot, shine=abs(az) < 80, tip=.4)
    v, f = hoop((0, .575, .36), (.085, 0, 0), (0, .045, .072), .028, .040, 8)
    h.figure.add([h.put(p) for p in v], f, "cord", h.weights)
    for x, y, z, w in ((0, .70, .04, .12), (.10, .68, .12, .09), (-.10, .66, .06, .09)):
        h.add([("p", 0, .57, .36), ("p", x * .8, .70, .30), ("p", x * 1.2, y, z)], w, .08, root=.6, peak=.45, tip=.9, shine=False, steps=WAY)

def beard(h):
    """To the breast, in broad locks. h: a Hair of its own, whose lower end goes with the breast."""
    for s in (1, -1):
        # from the ear along the jaw
        for x, y, z, ex, ez, w in ((.355, -.02, .36, .30, -.20, .10), (.325, -.14, .24, .25, -.40, .12), (.265, -.22, .14, .18, -.62, .13), (.170, -.27, .07, .10, -.80, .13)):
            h.add([("p", s * x, y, z), ("p", s * x * 1.12, y - .09, z - .12), ("p", s * (x + ex) / 1.9, -.40, (z + ez) / 2), ("p", s * ex, -.47, ez)], w, .085, root=.5, peak=.5, tip=.7, shine=False, steps=WAY, colour="hair shade" if x in (.325,) else None)
        # the moustache
        h.add([("p", s * .004, -.365, .185), ("p", s * .075, -.400, .165), ("p", s * .150, -.375, .085), ("p", s * .215, -.40, -.08)], .052, .055, root=.7, peak=.4, tip=.9, shine=False, steps=WAY, dent=.8)
        # the brows
        h.add([("p", s * .050, -.385, .505), ("p", s * .150, -.410, .560), ("p", s * .270, -.345, .545), ("p", s * .365, -.285, .430), ("p", s * .400, -.26, .24)], .034, .045, root=.6, peak=.35, tip=.85, shine=False, steps=WAY, dent=.8)
    h.add([("p", 0, -.29, .075), ("p", 0, -.42, -.10), ("p", .01, -.47, -.50), ("p", -.02, -.46, -1.0)], .17, .11, root=.5, peak=.45, tip=.75, shine=False, steps=WAY)
    for x, z in ((.09, -.86), (-.10, -.78)):
        h.add([("p", x * .8, -.29, .07), ("p", x * 1.1, -.43, -.10), ("p", x * 1.2, -.50, -.46), ("p", x, -.50, z)], .075, .085, "hair shade" if x > 0 else None, root=.5, peak=.45, tip=.8, shine=False, steps=WAY)


def uncombed(h):
    """Nearly black, with green in its light: it hangs as it dried, turns up at its ends, and falls into his eyes."""
    h.cap(curve(LOOSE), crown=.10)
    top = (-30, 80, .10)
    # a long layer to the nape, a shorter one over it, every end in its own direction
    for i, (az, end, far, w, lean) in enumerate(((180, .04, .52, .18, 8), (150, .12, .54, .17, -10), (-150, -.02, .55, .18, 10), (122, .02, .52, .17, 8), (-122, .14, .53, .16, -12), (98, .16, .52, .14, -6), (-98, .06, .54, .15, 8),
                                                 (166, .34, .70, .17, -14), (-164, .28, .66, .17, 12), (136, .30, .66, .16, 14), (-136, .38, .70, .17, -10), (110, .36, .62, .15, -12), (-110, .30, .64, .15, 12))):
        def ring(r, z, turn, a=az):
            way = math.radians(a + turn)
            return "p", r * math.sin(way), .05 - r * math.cos(way), z
        up = .03 if i > 6 else 0
        h.add([top, (az, 52, .130 + up), (az - lean * .5, 16, .135 + up * 1.5), ring(.50 + up, end + .16, lean), ring(far, end, lean * 1.6)], w, .070, root=.1, peak=.5, tip=.9, shine=i % 3 != 1, steps=WAY)
    # what stands up from the pillow
    for az, el, n, w, lean in ((-150, 62, .34, .16, (-.5, .3, .1)), (140, 60, .30, .15, (.6, .3, .0)), (60, 72, .28, .14, (.5, -.1, .1)), (-70, 58, .30, .15, (-.7, .0, -.1))):
        h.spike(az, el, n, w, lean)
    top = (-20, 78, .09)
    for s, end, w in ((1, .10, .095), (-1, .02, .100)):
        h.add([(s * 50, 60, .06), (s * 64, 38, .13), (s * 70, 12, .13), ("p", s * .42, -.14, .30), ("p", s * .47, -.18, end)], w, shadow=True, root=.4, peak=.5, tip=.9, shine=False)
    for start, az, el, w, off in ((46, 60, -12, .095, .13), (32, 42, 4, .070, .15), (20, 24, -13, .100, .16), (5, 8, 8, .070, .15), (-6, -5, -17, .090, .16), (-20, -22, -2, .090, .15), (-34, -36, -16, .105, .14), (-52, -60, -6, .090, .12)):
        h.add([top, (start, 54, .135), ((start + az) / 2, 32, .150), (az * .96, el + 16, off), (az * 1.08, el, off - .015)], w, .050, root=.3, peak=.45, tip=1.05, shadow=True, steps=WAY)


def put_up(h):
    """Black, drawn up high and folded over itself, held by three long pins. One strand is white."""
    h.cap(curve(LINE), off=.034, crown=.060)
    knot = ("p", 0, .16, 1.10)
    for i, az in enumerate((-170, -145, -120, -97, -77, -58, 58, 77, 97, 120, 145, 170)):
        combed(h, az, (180, 78), .125, .110 + .012 * (i % 2), "hair shade" if i % 3 == 1 else None, end=knot, thick=.07)
    # the front is thrown over from a parting at the right
    for az, colour in ((-40, None), (-22, "hair white"), (-4, None), (14, None), (32, None), (48, None)):
        combed(h, az, (180, 80), .100, .150, colour, end=knot, thick=.07, shine=colour is None, tip=.5)
    # the crown of folds
    for i in range(7):
        a = 2 * math.pi * i / 7 + .2
        x, y = math.sin(a), math.cos(a)
        h.add([("p", .08 * x, .17 + .08 * y, 1.02), ("p", .235 * x, .19 + .225 * y, 1.12), ("p", .19 * x + .10 * y, .20 + .19 * y - .10 * x, 1.32), ("p", -.05 * x + .06 * y, .20 - .05 * y - .06 * x, 1.40)], .135, .095,
              "hair white" if i in (1, 5) else "hair shade" if i % 3 == 0 else None, root=.7, peak=.4, tip=.45, shine=False, steps=WAY)
    h.add([("p", -.10, .16, 1.30), ("p", -.02, .10, 1.46), ("p", .10, .18, 1.47), ("p", .13, .26, 1.32)], .11, .085, root=.6, peak=.5, tip=.5, shine=False, steps=WAY)
    # what falls at the cheeks
    h.add([(44, 46, .06), (58, 34, .13), (66, 10, .12), ("p", .385, -.21, .24), ("p", .405, -.24, .02), ("p", .36, -.28, -.16)], .062, shadow=True, root=.5, peak=.4, tip=.8, shine=False)
    h.add([(-30, 46, .06), (-46, 40, .13), (-58, 14, .12), ("p", -.375, -.23, .26), ("p", -.385, -.26, .10)], .050, colour="hair white", shadow=True, root=.5, peak=.4, tip=.9, shine=False)
    for az, end in ((160, -.10), (-168, -.16)):
        x = .12 if az > 0 else -.08
        h.add([(az, -24, .02), ("p", x * 1.2, .43, .14), ("p", x, .47, end)], .055, root=.7, tip=.9, shine=False, steps=WAY)
    pins(h)


def pins(h):
    """Three, like rays, each with a drop of light at its end."""
    for end in ((.56, .26, 1.44), (.62, .22, 1.20), (.40, .30, 1.66)):
        b = np.array(end)
        a = np.array((-.02, .18, 1.22)) * 1.9 - b * .9
        along = unit(b - a)
        side = unit(np.cross(along, (0, 1, 0)))
        up = np.cross(side, along)
        v, f = tube([(put(a + (b - a) * t), side * r * SIZE, up * r * SIZE) for t, r in ((0, .005), (.12, .015), (1, .018))], 5, closed=True)
        h.figure.add(v, f, "gold", h.weights)
        v, f = tube([(put(b + along * d), side * r * SIZE, up * r * SIZE) for d, r in ((-.03, .016), (.0, .050), (.05, .050), (.10, .008))], 6, closed=True)
        h.figure.add(v, f, ["glow dark"] * 6 + ["glow"] * 6 + ["glow light"] * 6 + ["glow dark", "glow light"], h.weights)