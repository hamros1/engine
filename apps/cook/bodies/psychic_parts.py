"""What the two psychics wear and what their power lifts. Metres, over the slender body of figure.py."""
import math
from functools import partial

import numpy as np

import figure
from figure import ARM_AT, LOOP, ROUND, Body, arm_weights, flat, leg_weights, trunk_weights
from kit import bands, curve, draw, hoop, rings, sheet, smooth, stroke, through, tube, unit

ROLL = .036         # how wide an angle around a limb is on the drawing
bent = partial(figure.bent, step=14)
FOOT = ((.086, .020, .016, .070), (.074, .034, .0, .100), (.036, .038, .0, .112), (-.01, .036, .0, .108), (-.060, .040, .0, .080), (-.112, .043, .0, .060),
        (-.160, .040, .0, .050), (-.198, .029, .002, .041), (-.220, .012, .008, .028))
# our own digits: corners cut, never quite closed. Across and up, 0 to 1
DIGITS = {"5": ([(1, 1), (.06, 1), (0, .56), (.72, .56), (1, .40), (1, .16), (.80, 0), (.0, 0)],), "7": ([(0, 1), (1, 1), (.98, .80), (.42, .0)], [(.42, .46), (.94, .46)])}
JACKET = curve([(1.00, .168, .124, .124, .010), (1.08, .160, .114, .112, .012), (1.18, .158, .108, .104, .016), (1.30, .166, .114, .106, .022), (1.372, .170, .112, .106, .027),
                (1.432, .166, .100, .104, .036), (1.461, .153, .086, .096, .038), (1.490, .122, .072, .086, .036), (1.512, .096, .066, .076, .030)])


def line(rows, width, taper=True):
    """A drawn line on the trunk."""
    return stroke(flat(rows), (lambda t: width * (1 - t) ** .7 + .0012) if taper else (lambda t: width))


def number(text, z, high, colour):
    """The number of a subject, drawn across the back."""
    wide, gap, shapes = high * .62, high * .24, []
    x = math.pi * ROUND - (len(text) * wide + (len(text) - 1) * gap) / 2
    for digit in text:
        for part in DIGITS[digit]:
            shapes.append((colour, stroke([(x + a * wide, z + b * high) for a, b in part], lambda t: high * .155)))
        x += wide + gap
    return shapes


def as_outer(v, weights):
    """Both sides of a sheet follow the same joints."""
    return [weights(v[i % (len(v) // 2)]) for i in range(len(v))]


class Esper(Body):
    """What both have: skins made to their own measures, light drawn on them, the collar and the number."""
    hole = LOOP

    def limb(self, place, weights, turns, along, shapes, ground, axis):
        """A drawing on an arm or a leg. place: from degrees around it and the way along it. shapes: in the same two."""
        flat = lambda rows: [(ROLL * math.radians(a), t) for a, t in rows]
        points = flat([(a, t) for t in along for a in turns])
        edge = [t in (along[0], along[-1]) or a in (turns[0], turns[-1]) for t in along for a in turns]
        v, f, colours, _ = draw(points, edge, shapes, lambda u, t: place(math.degrees(u / ROLL), t), .006)
        self.both(v, f, [ground if c == "ground" else c for c in colours], weights, lambda p: p - axis(p), "body")

    def forearm(self, start, shapes, ground):
        def place(a, x):
            deep, tall = self.arm_size(x)
            y, z = ARM_AT(x)
            return np.array((x, y + deep * math.cos(math.radians(a)), z + tall * math.sin(math.radians(a))))
        along = [start] + [x for x in (.30, .36, .415, .444, .466, .488, .52, .58, .65, .705, .74) if x > start + .01]
        self.limb(place, arm_weights, [-90 + 22.5 * i for i in range(17)], along, shapes, ground, lambda p: np.array((p[0], *ARM_AT(p[0]))))

    def thighs(self, shapes, ground, low):
        """Legs, with the crotch, down to a height."""
        def place(a, z):
            x, y, w, d = self.leg_size(z)
            return np.array((x + w * math.sin(math.radians(a)), y - d * math.cos(math.radians(a)), z))
        self.legs([(.835, *self.leg_size(.835))], ground)
        along = [z for z in (.835, .79, .72, .64, .585, .555, .530, .505, .47, .41, .345, .30, .25) if z > low + .01] + [low]
        self.limb(place, leg_weights, [-90 + 22.5 * i for i in range(17)], along, shapes, ground, lambda p: np.array((*self.leg_size(p[2])[:2], p[2])))

    def feet(self, upper, sole, toe):
        self.foot(lambda r, i: sole if i >= 5 else toe if r >= 5 else upper, FOOT)

    # -------------------------------------------------------------- what both were given in the same place
    def collar(self, colour, start=0, end=360, broken=0, tilt=0.0):
        """A ring of metal round the neck, with a lamp in front."""
        middle, held = np.array((0, .012, 1.526)), {"neck_01": .5, "spine_03": .5}
        a, b = np.array((0, -.070, -.012)), np.array((.070, 0, tilt))
        v, f = hoop(middle, a, b, .0085, .0155, 20, start, end, broken)
        self.f.add(v, f, colour, held)
        return middle, a, b, held

    def panel(self, a, path, width, tear, colours, weights, cols=(-1, -.84, -.4, 0, .4, .84, 1), rows=6, twist=0.0, bow=.0):
        """A broad stiff piece round the hips. path: distance from the middle and height. width: half of it at shares of the way.
        tear: how much of the way is missing at each column. colours: outside, lining, edge."""
        wide, grid = curve(width), []
        for r in range(rows + 1):
            row = []
            for s, gone in zip(cols, tear):
                t = r / rows * (1 - gone)
                far, z = through(path, (t,))[0]
                turn = math.radians(a + twist * t) + s * wide(t) / far
                far -= bow * s * s * t
                row.append((far * math.sin(turn), .010 - far * .80 * math.cos(turn), z))
            grid.append(row)
        v, outer, inner, rim = sheet(grid, .007, lambda p: np.array((p[0], p[1], .15)))
        n, last = len(cols) - 1, len(outer) // 2 - len(cols) + 1
        paint = [colours[2] if n > 4 and (i // 2 % n in (0, n - 1) or i // 2 >= last) else colours[0] for i in range(len(outer))]
        self.f.add(v, outer + inner + rim, paint + [colours[1]] * len(inner) + [colours[2]] * len(rim), as_outer(v, weights) if callable(weights) else weights)


class Caster(Esper):
    """Subject 57: broke out. A torn jacket over a black suit, and nothing about him keeps lying down."""
    def body(self):
        shapes = [("light", line([(0, 1.500), (3, 1.44), (-3, 1.385), (2, 1.32), (-2, 1.25), (3, 1.17), (0, 1.09)], .0105))]
        for s, z in ((1, 1.41), (-1, 1.355), (1, 1.29), (-1, 1.22)):
            shapes.append(("light", line([(0, z), (s * 13, z - .024), (s * 20, z - .012), (s * 40, z - .040)], .0075)))
        shapes.append(("trousers", bent([(-180, .872), (180, .872), (180, .985), (-180, .985)])))
        shapes.append(("strap", bent([(-180, .985), (180, .985), (180, 1.018), (-180, 1.018)])))
        for s in (1, -1):               # nothing is needed under the jacket
            shapes.append((None, bent([(s * 62, 1.10), (s * 180, 1.10), (s * 180, 1.46), (s * 122, 1.46), (s * 62, 1.36)])))
        self.skin(shapes)

    def jacket(self):
        # torn below, open in front, wider to the left
        hem = [(28, 1.045), (44, 1.075), (62, 1.030), (84, 1.062), (108, 1.022), (131, 1.066), (152, 1.028), (171, 1.060), (194, 1.020), (214, 1.064), (238, 1.026), (262, 1.070),
               (286, 1.030), (308, 1.058), (334, 1.036)]
        front = [(330, 1.14), (326, 1.26), (322, 1.36), (318, 1.44), (314, 1.505)], [(48, 1.505), (44, 1.44), (38, 1.36), (34, 1.26), (30, 1.14)]
        rim = hem + front[0] + [(a, 1.505) for a in (285, 240, 180, 120, 75)] + front[1]
        shapes = [("jacket", bent(rim))]
        lapel = lambda rows, s: bent(rows + [(a + s * w, z) for (a, z), w in zip(rows[::-1], (2, 9, 13, 10, 3))])
        shapes += [("lining", lapel(front[1], 1)), ("lining", lapel(front[0], -1))]
        shapes += number("57", 1.232, .150, "mark")
        shapes += [("mark", line([(143, 1.204), (180, 1.204), (217, 1.204)], .012, False))]
        shapes += [("light", line(way, .012)) for way in ([(196, 1.02), (190, 1.07), (201, 1.11), (194, 1.16), (208, 1.185)], [(108, 1.02), (114, 1.08), (104, 1.13), (112, 1.20)],
                                                          [(250, 1.03), (244, 1.10), (254, 1.16), (246, 1.23), (252, 1.29)])]
        self.skin(shapes, None, 0, JACKET, [1.00, 1.03, 1.08, 1.13, 1.18, 1.24, 1.30, 1.34, 1.372, 1.402, 1.432, 1.461, 1.490, 1.512])
        # its edge goes in to the suit, all the way round
        rim = rim + rim[:1]
        v = [self.on_trunk(a, z, 0, JACKET) for a, z in rim] + [self.on_trunk(a, z, -.004) for a, z in rim]
        n = len(rim)
        mid = np.array([self.on_trunk(a, z, 0, JACKET) for a, z in rim]).mean(0)
        self.f.add(v, [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], "lining", trunk_weights, lambda p: p - mid if p[2] < 1.12 or p[2] > 1.48 else np.array((-p[0], -.02, 0)))
        rows = [(.185, .070, .072), (.225, .068, .070), (.265, .060, .062), (.300, .066, .067), (.335, .057, .058), (.365, .069, .069), (.392, .058, .058), (.418, .068, .068), (.440, .060, .060),
                (.436, .040, .041), (.40, .030, .032)]
        self.sleeve(rows, ["jacket"] * 3 + ["strap", "jacket", "jacket"] + ["lining"] * 5, size=JACKET, outer=10)
        # five pieces of it are lifted
        for a, path, width, tear in ((46, ((.150, 1.035), (.185, .950), (.255, .890), (.335, .895), (.385, .970)), .062, (.34, .12, .30, .0, .24)),
                                     (133, ((.150, 1.035), (.225, .900), (.350, .815), (.485, .830), (.590, .960)), .100, (.30, .0, .22, .06, .34)),
                                     (181, ((.150, 1.035), (.235, .870), (.365, .755), (.515, .745), (.640, .860)), .112, (.22, .04, .26, .0, .30)),
                                     (228, ((.150, 1.035), (.225, .910), (.345, .845), (.480, .885), (.570, 1.050)), .100, (.36, .08, .24, .0, .20)),
                                     (314, ((.150, 1.035), (.185, .945), (.260, .880), (.345, .890), (.405, .985)), .062, (.24, .0, .28, .14, .36))):
            self.panel(a, path, [(0, width * .80), (.45, width), (1, width * .72)], tear, ("jacket", "lining", "jacket edge"), {"pelvis": 1}, cols=(-1, -.5, 0, .5, 1), bow=.02, rows=8)

    def limbs(self):
        veins = []
        for way, w in (([(100, .452), (118, .50), (92, .55), (116, .60), (96, .66), (108, .738)], .0085), ([(92, .55), (58, .585), (66, .625), (40, .69)], .0065),
                       ([(116, .60), (150, .635), (140, .675), (160, .725)], .0065), ([(20, .455), (34, .50), (8, .545), (18, .60), (-8, .655)], .0075),
                       ([(196, .455), (178, .51), (205, .56), (188, .62), (212, .68)], .0075), ([(178, .51), (150, .54), (158, .57)], .005)):
            veins.append(("light", stroke([(ROLL * math.radians(a), x) for a, x in way], lambda t, w=w: w * (1 - t) ** .6 + .0012)))
        self.forearm(.425, veins, "skin")
        self.hands("skin")
        side = [("light", stroke([(ROLL * math.radians(a), z) for a, z in way], lambda t, w=w: w * (1 - t) ** .6 + .0012))
                for way, w in (([(92, .83), (82, .74), (100, .66), (86, .57), (98, .47), (90, .40)], .012), ([(100, .66), (128, .61), (120, .55), (140, .50)], .008))]
        self.thighs(side, "trousers", .272)
        self.ankles()
        self.feet("shoe", "sole", "shoe")

    def throat(self):
        """The suit goes high up the neck."""
        self.neck(["suit"] * 3 + ["skin shade"] * 2, ((1.50, .043), (1.535, .040), (1.572, .039), (1.574, .034), (1.62, .034), (1.655, .036)))

    def ankles(self):
        """Wrapped from the calf to the shoe, one end loose."""
        rows = []
        for i, z in enumerate((.292, .270, .262, .225, .217, .180, .172, .137, .129, .085)):
            x, y, w, d = self.leg_size(min(max(z, .12), .25))
            more = .006 if i % 2 else .001
            rows.append(((x, y, z), (0, -(d + more), .010), (w + more, 0, .004)))
        v, f = tube(rows, 12, closed=True)
        self.both(v, f, ["wrap" if (i // 12) % 2 or i < 12 else "wrap dark" for i in range(108)] + ["wrap", "wrap"], leg_weights)

    def irons(self):
        """The collar has burst at his right cheek. One cuff is left, and its chain hangs upwards."""
        self.collar("metal", 28, 322, 7, .010)
        y, z = ARM_AT(.69)
        v, f = hoop((-.690, y, z), (0, .036, 0), (0, 0, .034), .0065, .015, 14, 115, 420, 9)
        self.f.add(v, f, "metal", {"lowerarm_r": 1})
        at = np.array((-.690, y + .010, z + .046))
        for i, (go, side) in enumerate((((-.06, .25, 1), (1, 0, 0)), ((-.30, .20, 1), (.2, 1, 0)), ((.10, .45, .9), (1, .3, 0)))):
            go = unit(go)
            side = unit(np.cross(go, side))
            at = at + go * .019
            v, f = hoop(at, go * .0215, side * .012, .0045, .0045, 8, 0, 360 if i < 2 else 270)
            self.f.add(v, f, "metal", {"lowerarm_r": 1})
            at = at + go * .015


class Support(Esper):
    """Subject 75: never locked in, and she went after him. A white coat that opens like a flower."""
    def body(self):
        # the coat stands open over a dark dress, from the collar to the belt
        rows = [(1.535, 26), (1.49, 25), (1.44, 23), (1.38, 21), (1.30, 17), (1.20, 13), (1.09, 11)]
        side = lambda extra: [(a + extra, z) for z, a in rows]
        shapes = [("gold", bent([(0, 1.535)] + side(4.5) + [(0, 1.09)])), ("gold", bent([(360, 1.535)] + [(360 - a, z) for a, z in side(4.5)] + [(360, 1.09)]))]
        shapes += [("dress", bent([(0, 1.535)] + side(0) + [(0, 1.09)])), ("dress", bent([(360, 1.535)] + [(360 - a, z) for a, z in side(0)] + [(360, 1.09)]))]
        shapes += [("light", line([(s, 1.44), (s + (9 if s < 9 else -9), 1.40), (s + (3 if s < 9 else -3), 1.35), (s + (8 if s < 9 else -8), 1.29), (s, 1.20)], .009)) for s in (4, 356)]
        shapes += number("75", 1.282, .145, "mark") + [("mark", line([(142, 1.256), (180, 1.256), (218, 1.256)], .011, False))]
        shapes += [("sash", bent([(0, 1.045), (360, 1.045), (360, 1.100), (0, 1.100)])), ("gold", bent([(0, 1.040), (360, 1.040), (360, 1.050), (0, 1.050)])),
                   ("gold", bent([(0, 1.095), (360, 1.095), (360, 1.105), (0, 1.105)]))]
        shapes += [("dress", bent([(0, .872), (360, .872), (360, 1.040), (0, 1.040)]))]
        self.skin(shapes, "coat", 0)

    def limbs(self):
        rows = [(.195, .052, .056), (.26, .043, .046), (.34, .036, .039), (.375, .033, .036)]
        self.sleeve(rows, ["coat"] * 4)
        lines = [("light", stroke([(ROLL * math.radians(a), x) for a, x in way], lambda t, w=w: w * (1 - t) ** .6 + .0012))
                 for way, w in (([(100, .40), (118, .47), (92, .53), (114, .60), (96, .66), (104, .738)], .0085), ([(92, .53), (55, .58), (64, .625), (36, .69)], .0065),
                                ([(114, .60), (150, .635), (142, .675), (165, .725)], .0065), ([(200, .41), (184, .48), (206, .54), (190, .60)], .0075))]
        self.forearm(.37, lines, "glove")
        self.hands("glove")
        self.cuff((((.352, .043, .046), "gold"), ((.360, .050, .053), "gold"), ((.374, .049, .052), "glove"), ((.430, .036, .037), "glove")))
        self.thighs([], "dress", .40)

    def cuff(self, rows):
        """The wide mouth of a glove."""
        at = [((x, *ARM_AT(x)), (0, d, 0), (0, 0, h)) for (x, d, h), _ in rows]
        v, f = tube(at, 14, closed=True)
        self.both(v, f, bands([c for _, c in rows[:-1]], 14) + ["gold", "glove"], arm_weights)

    def boots(self):
        """High ones, with a rim that rises to a point under the knee."""
        self.shaft([(.470, .013), (.452, .017), (.440, .010), (.36, .007), (.25, .005), (.185, .006), (.165, .010), (.140, .010), (.120, .006), (.080, .009)],
                   ["gold"] * 2 + ["boot"] * 3 + ["gold"] * 2 + ["boot"] * 2, (.050, .046, .040, .010), "dress")
        self.feet("boot", "sole", "gold")

    def petals(self):
        def held(p):
            # in front a panel goes with its own leg, behind it hangs between both
            fore = smooth(.10, -.06, p[1])
            down = smooth(1.02 - .02 * fore, .66 + .16 * fore, p[2]) * (.42 + .54 * fore)
            side = smooth(-.16 + .14 * fore, .16 - .14 * fore, p[0])
            return {"pelvis": 1 - down, "thigh_l": down * side, "thigh_r": down * (1 - side)}
        tear = (.14, .085, .02, .0, .02, .085, .14)
        for a, far, low, width, twist in ((54, .330, .47, .125, -4), (-54, .330, .47, .125, 4), (118, .385, .40, .135, 0), (-118, .385, .40, .135, 0), (180, .430, .34, .145, 0)):
            path = ((.128, 1.045), (.176, .94), (.232, .78), (far - .095, low + .16), (far + .045, low + .035))
            self.panel(a, path, [(0, .058), (.30, .098), (.68, width), (.90, width * .78), (1, width * .30)], tear, ("coat", "lining", "gold"), held, twist=twist, bow=.035, rows=7)

    def cape(self):
        """Over each shoulder a puffed piece that opens like a bell."""
        rows, turns = (0, .18, .42, .68, .90, 1), [-48 + 276 * i / 12 for i in range(13)]
        far = curve([(0, .040), (.18, .062), (.42, .082), (.68, .096), (.90, .108), (1, .116)])
        grid = []
        for t in rows:
            row = []
            for i, a in enumerate(turns):
                x = .098 + (.205 + .022 * abs(math.sin(math.pi * i / 4))) * t
                y, z = ARM_AT(max(x, .165))
                row.append((x, y + far(t) * math.cos(math.radians(a)), z + .010 + far(t) * .96 * math.sin(math.radians(a))))
            grid.append(row)
        v, outer, inner, rim = sheet(grid, .006, lambda p: p - (p[0], *ARM_AT(max(p[0], .165))))
        paint = ["gold" if i >= 96 else "coat" for i in range(len(outer))] + ["lining"] * len(inner) + ["gold"] * len(rim)

        def held(p):
            back, arm = .35 * (1 - smooth(.10, .18, p[0])), .75 * smooth(.12, .24, p[0])
            return {"spine_03": back, "clavicle_l": 1 - back - arm, "upperarm_l": arm}
        self.both(v, outer + inner + rim, paint, as_outer(v, held))

    def shield(self):
        """The knot of the sash: a lens in a ring, two loops and two ends."""
        o, held = np.array((0, .150, 1.090)), {"pelvis": .45, "spine_01": .55}
        up, k = unit((0, .16, 1)), 20
        out = unit(np.cross((1, 0, 0), up)) * -1
        out = out if out[1] > 0 else -out
        v = []
        for r, h in ((.122, -.022), (.122, .004), (.086, .022), (.052, .032)):
            v += [o + np.array((1.0, 0, 0)) * r * math.sin(2 * math.pi * i / k) + up * r * math.cos(2 * math.pi * i / k) + out * h for i in range(k)]
        v.append(o + out * .036)
        f = rings(3, k) + [(3 * k + i, 3 * k + (i + 1) % k, 4 * k) for i in range(k)] + [tuple(range(k))]
        self.f.add(v, f, ["lining"] * k + ["sash"] * k + ["light"] * k + ["lens"] * k + ["lining"], held)
        v, f = hoop(o, (.126, 0, 0), up * .126, .010, .014, 24)
        self.f.add(v, f, "gold", held)
        for s in (1, -1):
            for way, wide, shares in ((((.05, .125, 1.10), (.13, .160, 1.165), (.235, .150, 1.150)), .060, (.35, .75, 1, .95, .55)),
                                      (((.04, .125, 1.06), (.110, .190, .96), (.165, .205, .83)), .046, (.5, .8, 1, 1.05, .8))):
                grid, way = [], [np.array(p) * (s, 1, 1) for p in way]
                for t, w in zip((0, .25, .5, .75, 1), shares):
                    p, q, o = through(way, (t, min(t + .02, 1), max(t - .02, 0)))
                    side = unit(np.cross(unit(q - o), (0, 1, 0)))
                    grid.append([p + side * w * wide * c + np.array((0, .016 * (1 - c * c), 0)) for c in (-1, 0, 1)])
                v, outer, inner, rim = sheet(grid, .007, lambda p: np.array((0, 1.0, 0)))
                self.f.add(v, outer + inner + rim, ["sash"] * len(outer) + ["lining"] * len(inner) + ["gold"] * len(rim), held)

    def ring(self):
        middle, a, b, held = self.collar("gold")
        v, f = tube([(middle + a * r, (s, 0, 0), (0, 0, s)) for r, s in ((1.08, .015), (1.17, .015), (1.23, .008))], 8, closed=True)
        self.f.add(v, f, ["gold"] * 8 + ["light"] * 8 + ["gold", "light"], held)
