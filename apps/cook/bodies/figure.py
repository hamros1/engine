"""A slender body on the mannequin's skeleton: its measures, and its skins with a drawing on them. Metres."""
import math

import numpy as np

from kit import Figure, bands, curve, draw, fine, folded, rings, smooth, tube, unit, without_ground

ROUND = .13         # how wide an angle around the trunk is on the drawing
HEIGHTS = [.872, .905, .945, .985, 1.03, 1.08, 1.13, 1.18, 1.24, 1.30, 1.34, 1.372, 1.402, 1.432, 1.461, 1.490, 1.512, 1.535]
# where an arm leaves the trunk: degrees and height
LOOP = [(a, 1.372) for a in (60, 75, 90, 105, 120)] + [(120, z) for z in (1.402, 1.432, 1.461)] + [(a, 1.490) for a in (120, 105, 90, 75, 60)]
LOOP += [(60, z) for z in (1.461, 1.432, 1.402)]
ALONG = (.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .52, .58, .65, .705, .74)         # the rings of an arm
# the measures of a body, each a row of numbers for curve
# half width, depth in front, depth behind, middle
TRUNK = [(.872, .158, .086, .104, .006), (.92, .160, .086, .106, .006), (.97, .148, .080, .096, .008), (1.02, .130, .074, .082, .010), (1.07, .114, .070, .072, .012),
               (1.12, .108, .070, .068, .014), (1.18, .112, .075, .070, .016), (1.25, .126, .086, .076, .018), (1.32, .140, .096, .082, .022), (1.372, .149, .096, .086, .027),
               (1.432, .150, .084, .084, .036), (1.461, .138, .070, .076, .038), (1.490, .104, .055, .064, .036), (1.512, .066, .046, .052, .028), (1.535, .042, .038, .042, .020)]
# middle x and y, half width, half depth
LEG = [(.12, .088, .036, .028, .033), (.20, .088, .033, .032, .037), (.30, .088, .028, .040, .046), (.40, .088, .018, .046, .053), (.47, .088, .006, .044, .049),
             (.53, .088, .000, .045, .048), (.59, .088, -.001, .051, .055), (.68, .088, .001, .062, .067), (.78, .087, .004, .072, .078), (.84, .086, .006, .079, .088)]
# half depth and half height of the arm, along x
ARM = [(.165, .055, .060), (.195, .054, .058), (.225, .049, .053), (.26, .043, .046), (.34, .036, .039), (.42, .032, .034), (.466, .031, .032), (.52, .035, .035),
             (.58, .033, .032), (.66, .027, .025), (.715, .023, .019), (.745, .023, .017)]
ARM_AT = curve([(.165, .050, 1.434), (.225, .062, 1.438), (.34, .067, 1.4408), (.466, .069, 1.4408), (.745, .066, 1.4408)])
# along the foot: how far back, half width, from which height to which
FOOT = ((.086, .020, .016, .070), (.074, .034, .0, .100), (.036, .040, .0, .112), (-.01, .038, .0, .108), (-.060, .042, .0, .080), (-.112, .045, .0, .060),
        (-.160, .043, .0, .050), (-.198, .032, .002, .041), (-.216, .014, .008, .030))
NECK = ((1.50, .042), (1.535, .036), (1.575, .034), (1.62, .034), (1.655, .036))        # height, radius


def other(name):
    return name[:-2] + "_r" if name.endswith("_l") else name


def spine(z):
    """Which joints of the back hold this height."""
    names = ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01")
    share = [1.0] + [smooth(a, b, z) for a, b in ((.99, 1.10), (1.12, 1.23), (1.26, 1.37), (1.475, 1.53))]
    return {n: share[i] - (share[i + 1] if i < 4 else 0) for i, n in enumerate(names)}


def trunk_weights(p):
    x, z = abs(p[0]), p[2]
    s = "_l" if p[0] >= 0 else "_r"
    arm = smooth(1.33, 1.42, z) * smooth(.06, .15, x)
    leg = smooth(.955, .845, z) * (.35 + .65 * smooth(0, .07, x))
    w = {n: v * (1 - arm * .75) * (1 - leg * .75) for n, v in spine(z).items()}
    reach = smooth(.105, .175, x) * arm
    w["clavicle" + s] = arm * .75 * (1 - reach * .65)
    w["upperarm" + s] = arm * .75 * reach * .65
    w["thigh" + s] = leg * .75
    return w


def arm_weights(p):
    x = p[0]
    a, b, c = smooth(.125, .245, x), smooth(.425, .507, x), smooth(.705, .765, x)
    return {"clavicle_l": 1 - a, "upperarm_l": a - b, "lowerarm_l": b - c, "hand_l": c}


def palm_weights(p):
    return arm_weights(p) if p[0] < .78 else {"hand_l": 1}


def leg_weights(p):
    z = p[2]
    hip, knee, ankle = smooth(.945, .80, z), smooth(.585, .480, z), smooth(.145, .080, z)
    ball = smooth(-.095, -.135, p[1]) * (z < .10)
    return {"pelvis": 1 - hip, "thigh_l": hip - knee, "calf_l": knee - ankle, "foot_l": ankle - ankle * ball, "ball_l": ankle * ball}


def flat(rows):
    """From degrees and height to the drawing on the trunk."""
    return [(ROUND * math.radians(a), z) for a, z in rows]


def bent(rows, step=16, tall=math.inf):
    """An outline on the trunk, with corners enough to go round it."""
    return flat(fine(rows, step, tall))


def fingers():
    """Of the left hand: name, five places from inside the palm to the tip, radius, and which ways are across and up."""
    for name, a, b, c, z, r, last in (("index", (.8588, .0345), (.8995, .0345), (.9343, .0345), 1.439, .0088, .024), ("middle", (.8605, .0602), (.9028, .0622), (.9367, .0637), 1.441, .0090, .028),
                                      ("ring", (.858, .0825), (.8973, .0839), (.9282, .085), 1.441, .0086, .025), ("pinky", (.8466, .1062), (.8868, .1089), (.9144, .1108), 1.439, .0076, .020)):
        a, b, c = (np.array((*p, z)) for p in (a, b, c))
        along = unit(c - b)
        # the palm is a little narrower than the joints lie apart
        yield name, [a - along * .020, a + along * .006, b, c, c + along * last], r, np.array((0, 1.0, 0)), np.array((0, 0, 1.0))
    a, b, c = (np.array(p) for p in ((.7662, .0318, 1.418), (.8004, .0141, 1.3988), (.8394, -.0061, 1.3769)))
    along = unit(c - b)
    across = unit(np.cross(along, (0, 0, 1)))
    yield "thumb", [a + np.array((-.004, .016, .008)), a + along * .008, b, c, c + along * .024], .0105, across, np.cross(along, across)


class Body:
    hole = LOOP[:1] + LOOP[:0:-1]       # in which order the holes for the arms are drawn

    def __init__(self, trunk=TRUNK, leg=LEG, arm=ARM):
        self.f = Figure()
        self.trunk_size, self.leg_size, self.arm_size = curve(trunk), curve(leg), curve(arm)

    def both(self, v, faces, colour, weights, out=None, group=None, sides=(1, -1), normals=None):
        """Made for the left, and mirrored."""
        turn = np.array((-1, 1, 1))
        swap = lambda w: {other(n): s for n, s in w.items()}
        for s in sides:
            if s > 0:
                self.f.add(v, faces, colour, weights, out, normals, group)
                continue
            held = (lambda q: swap(weights(q * turn))) if callable(weights) else [swap(w) for w in weights] if isinstance(weights, list) else swap(weights)
            way = (lambda q: out(q * turn) * turn) if callable(out) else out and [o * turn for o in out]
            self.f.add([p * turn for p in v], faces, colour, held, way, normals and [n * turn for n in normals], group)

    def on_trunk(self, angle, z, more=0, size=None):
        """The skin at this angle, 0 in front and 90 at the left. more: how far off it. size: other measures than the body's own."""
        w, front, back, y = (size or self.trunk_size)(z)
        s, k = math.sin(math.radians(angle)), math.cos(math.radians(angle))
        r = (abs(s / (w + more)) ** 2.3 + abs(k / ((front if k > 0 else back) + more)) ** 2.3) ** (-1 / 2.3)
        return np.array((r * s, y - r * k, z))

    # -------------------------------------------------------------- trunk, arms and legs are one skin
    def skin(self, shapes, ground="suit", start=-180, size=None, heights=HEIGHTS):
        """The trunk with a drawing on it. start: at which angle the drawing is cut open. ground: the colour between the shapes, or None for nothing there."""
        spots = [(a, z) for z in heights for a in range(start, start + 361, 15)]
        edge = [(60 <= abs((a + 180) % 360 - 180) <= 120 and 1.37 < z < 1.495) or z in (heights[0], heights[-1]) or a in (start, start + 360) for a, z in spots]
        holes = [(None, flat([(s * a + (0 if s * 90 >= start else 360), z) for a, z in self.hole])) for s in (1, -1)]
        v, f, colours, _ = draw(flat(spots), edge, [*shapes, *holes], lambda u, z: self.on_trunk(math.degrees(u / ROUND), z, 0, size), .010)
        v, f, colours = without_ground(v, f, [ground if c == "ground" and ground else c for c in colours])
        self.f.add(v, f, colours, trunk_weights, lambda p: p - (0, (size or self.trunk_size)(p[2])[3], p[2]), None, "body")

    def arm_rows(self, along=ALONG, more=lambda x: 0):
        return [(x, *(self.arm_size(x) + more(x))) for x in along]

    def sleeve(self, rows, colours, sides=(1, -1), cut={}, size=None, outer=None):
        """From the hole in the trunk along the arm. rows: x, half depth, half height. colours: one for each ring. cut: after which rings the edge ends in points, and how long.
        outer: how many rings look outwards, if it folds back into itself."""
        k = len(LOOP)
        v = [self.on_trunk(a, z, 0, size) for a, z in LOOP]
        for r, (x, deep, tall) in enumerate(rows):
            y, z = ARM_AT(x)
            for i, (a, h) in enumerate(LOOP):
                t = math.atan2((h - 1.431) / .059, (a - 90) / 30)
                v.append(np.array((x + cut.get(r, 0) * (1 if i % 4 < 2 else -1), y + deep * math.cos(t), z + tall * math.sin(t))))
        f = rings(len(rows), k)
        held = lambda p: trunk_weights(p) if p[0] < rows[0][0] - .001 else arm_weights(p)
        way = folded(v, f, (outer or len(rows)) * k, lambda p: p - (p[0] - .02, *ARM_AT(p[0])))
        self.both(v, f, bands(colours, k), held, way, "body", sides)

    def legs(self, rows=None, colour="trousers", pleat=0):
        """rows: height, middle x and y, half width, half depth. colour: a name, or one for each ring. pleat: every second corner stands out this much."""
        rows = rows or [(z, *self.leg_size(z)) for z in (.835, .79, .72, .64, .585, .555, .530, .505, .47, .41, .345)]
        front, back, k = self.on_trunk(0, .872), self.on_trunk(180, .872), 16
        v = [self.on_trunk(a, .872) for a in range(0, 181, 15)] + [back + (front - back) * t - (0, 0, .012 * math.sin(math.pi * t)) for t in (.25, .5, .75)]
        for z, x, y, w, d in rows:
            for i in range(k):
                t = math.radians(-45 + 22.5 * i)
                r = 1 + (pleat if i % 2 else -pleat) * smooth(.84, .70, z)
                v.append(np.array((x + w * r * math.sin(t), y - d * r * math.cos(t), z)))
        self.both(v, rings(len(rows), k), colour if isinstance(colour, str) else bands(colour, k), lambda p: trunk_weights(p) if p[2] > .871 else leg_weights(p),
                  lambda p: p - (.088, 0, p[2]), "body")

    # -------------------------------------------------------------- hands, feet and neck
    def hands(self, colour, tip=None):
        """Two hands alike. tip: the colour of the last joints."""
        self.palm(colour)
        for name, at, r, across, up in fingers():
            self.finger(name, at, across * r, up * r, [colour] * 10 + [tip or colour] * 10 + [colour, tip or colour])

    def palm(self, colour, sides=(1, -1)):
        rows = [((.728, .066, 1.4408), .023, .017), ((.752, .067, 1.4405), .028, .016), ((.785, .068, 1.440), .036, .0155), ((.825, .069, 1.440), .039, .014), ((.862, .070, 1.440), .037, .010)]
        v, f = tube([(c, (0, a, 0), (0, 0, b)) for c, a, b in rows], 8, 2.6, math.pi / 8, True)
        self.both(v, f, colour, palm_weights, sides=sides)

    def finger(self, name, at, across, up, colours, sides=(1, -1), sizes=(1.1, 1.05, 1, .92, .45), k=5, power=2.0, phase=math.pi / 2):
        v, f = tube([(p, across * s, up * s) for p, s in zip(at, sizes)], k, power, phase, True)
        a, b, c = (name + "_0%d_l" % i for i in (1, 2, 3))
        rows = [{"hand_l": 1}, {"hand_l": .4, a: .6}, {a: .5, b: .5}, {b: .5, c: .5}, {c: 1}]
        self.both(v, f, colours, [rows[i // k] for i in range(len(v))], sides=sides)

    def boots(self, boot="boot", bone="outfit", strap="strap", toe=None):
        self.shaft([(.385, .014), (.372, .012), (.33, .009), (.25, .007), (.18, .006), (.165, .011), (.135, .012), (.120, .008), (.075, .010)],
                   [bone] + [boot] * 4 + [strap] + [boot] * 2, (.050, .046, .018), boot)
        # the under side is a sole of the same bone, with the toe cap in front
        self.foot(lambda r, i: (toe or bone) if r >= 6 else bone if i in (6, 7, 8) else boot)

    def shaft(self, rows, colours, rise=(), top=None):
        """Around the shin. rows: height, how far off the leg. colours: one for each ring. rise: how far the first circles rise to a point in front. top: the colour inside."""
        made, k = [], 14
        for z, more in rows:
            x, y, w, d = self.leg_size(max(z, .12))
            made.append(((x, y, z), (0, -(d + more), 0), (w + more, 0, 0)))
        v, f = tube(made, k, closed=True)
        for r, up in enumerate(rise):
            for i in range(k):
                v[r * k + i][2] += up * max(math.cos(2 * math.pi * i / k), 0) ** 3
        self.both(v, f, bands(colours, k) + [top or colours[0], colours[-1]], leg_weights)

    def foot(self, paint, rows=FOOT, k=10, power=2.8):
        """paint: the colour of a face, from its ring (0 at the heel) and its place around the foot (half way round the sole begins)."""
        made = [((.089 + .006 * smooth(0, -.2, y), y, (lo + hi) / 2), (w, 0, 0), (0, 0, (hi - lo) / 2)) for y, w, lo, hi in rows]
        v, f = tube(made, k, power, math.pi / k, True)
        for i in range(len(v)):         # pressed flat
            if math.sin(math.pi / k * (1 + 2 * (i % k))) < -.5:
                v[i] = v[i] * (1, 1, 0) + (0, 0, made[i // k][0][2] - made[i // k][2][2])
        n = len(rows) - 1
        colours = [paint(r, i) for r in range(n) for i in range(k)] + [paint(0, 0), paint(n - 1, 0)]
        self.both(v, f, colours, lambda p: {"foot_l": 1 - smooth(-.095, -.135, p[1]), "ball_l": smooth(-.095, -.135, p[1])})

    def neck(self, colours=("skin", "skin shade", "skin shade", "skin shade"), rows=NECK):
        v, f = tube([((0, .024 - .16 * (z - 1.50), z), (0, -r * 1.05, 0), (r, 0, 0)) for z, r in rows], 12)
        self.f.add(v, f, bands(colours, 12), lambda p: {"neck_01": 1 - smooth(1.55, 1.61, p[2]), "Head": smooth(1.55, 1.61, p[2])}, lambda p: p - (0, .01, p[2]))
