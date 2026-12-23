"""A slender body on the mannequin's skeleton, and what the living weapon wears and has grown. Metres."""
import math

import numpy as np

from kit import curve, draw, lock, smooth, stroke, through, tube, unit

ROUND = .13         # how wide an angle around the trunk is on the drawing
# half width, depth in front, depth behind, middle
TRUNK = curve([(.872, .158, .086, .104, .006), (.92, .160, .086, .106, .006), (.97, .148, .080, .096, .008), (1.02, .130, .074, .082, .010), (1.07, .114, .070, .072, .012),
               (1.12, .108, .070, .068, .014), (1.18, .112, .075, .070, .016), (1.25, .126, .086, .076, .018), (1.32, .140, .096, .082, .022), (1.372, .149, .096, .086, .027),
               (1.432, .150, .084, .084, .036), (1.461, .138, .070, .076, .038), (1.490, .104, .055, .064, .036), (1.512, .066, .046, .052, .028), (1.535, .042, .038, .042, .020)])
# middle x and y, half width, half depth
LEG = curve([(.12, .088, .036, .028, .033), (.20, .088, .033, .032, .037), (.30, .088, .028, .040, .046), (.40, .088, .018, .046, .053), (.47, .088, .006, .044, .049),
             (.53, .088, .000, .045, .048), (.59, .088, -.001, .051, .055), (.68, .088, .001, .062, .067), (.78, .087, .004, .072, .078), (.84, .086, .006, .079, .088)])
# half depth and half height of the arm, along x
ARM = curve([(.165, .055, .060), (.195, .054, .058), (.225, .049, .053), (.26, .043, .046), (.34, .036, .039), (.42, .032, .034), (.466, .031, .032), (.52, .035, .035),
             (.58, .033, .032), (.66, .027, .025), (.715, .023, .019), (.745, .023, .017)])
ARM_AT = curve([(.165, .050, 1.434), (.225, .062, 1.438), (.34, .067, 1.4408), (.466, .069, 1.4408), (.745, .066, 1.4408)])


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


def leg_weights(p):
    z = p[2]
    hip, knee, ankle = smooth(.945, .80, z), smooth(.585, .480, z), smooth(.145, .080, z)
    ball = smooth(-.095, -.135, p[1]) * (z < .10)
    return {"pelvis": 1 - hip, "thigh_l": hip - knee, "calf_l": knee - ankle, "foot_l": ankle - ankle * ball, "ball_l": ankle * ball}


def trunk(angle, z):
    w, front, back, y = TRUNK(z)
    s, k = math.sin(angle), math.cos(angle)
    d = front if k > 0 else back
    r = (abs(s / w) ** 2.3 + abs(k / d) ** 2.3) ** (-1 / 2.3)
    return np.array((r * s, y - r * k, z))


class Body:
    def __init__(self, figure):
        self.f = figure

    def both(self, v, faces, colour, weights, out=None, group=None, sides=(1, -1), other_colour=None):
        """Made for the left, and mirrored."""
        for s in sides:
            place = [np.array(p) * (s, 1, 1) for p in v]
            mirrored = (lambda q: out(np.array(q) * (-1, 1, 1)) * np.array((-1, 1, 1))) if out and s < 0 else out
            if s > 0:
                held = weights
            elif callable(weights):
                held = lambda q: {other(n): w for n, w in weights(np.array(q) * (-1, 1, 1)).items()}
            else:
                held = {other(n): w for n, w in weights.items()}
            self.f.add(place, faces, (other_colour or colour) if s < 0 else colour, held, mirrored, None, group)

    # -------------------------------------------------------------- trunk, arms and legs are one skin
    def trunk(self):
        deg = lambda a: ROUND * math.radians(a)
        angles = list(range(-180, 181, 15))
        heights = [.872, .905, .945, .985, 1.03, 1.08, 1.13, 1.18, 1.24, 1.30, 1.34, 1.372, 1.402, 1.432, 1.461, 1.490, 1.512, 1.535]
        points = [(deg(a), z) for z in heights for a in angles]
        hole = [(60 <= abs(a) <= 120 and 1.37 < z < 1.495) for z in heights for a in angles]
        edge = [h or z in (heights[0], heights[-1]) or abs(a) == 180 for h, (z, a) in zip(hole, ((z, a) for z in heights for a in angles))]
        shapes = []

        def at(rows):
            """Long edges get corners on the way, or they would cut through the body instead of going round it."""
            line = []
            for (a, z), (b, y) in zip(rows, rows[1:] + rows[:1]):
                n = max(math.ceil(abs(a - b) / 16), 1)
                line += [(deg(a + (b - a) * i / n), z + (y - z) * i / n) for i in range(n)]
            return line
        open_ = lambda rows: [(deg(a), z) for a, z in rows]
        # the vest: bone, with an edge like ribs
        low = [(0, 1.285), (14, 1.225), (30, 1.300), (48, 1.235), (66, 1.315), (90, 1.270), (118, 1.325), (140, 1.235), (160, 1.320), (180, 1.215)]
        shapes.append(("outfit", at([(-a, z) for a, z in low[:0:-1]] + low + [(180, 1.535), (-180, 1.535)])))
        for s in (1, -1):
            for z, end in ((1.425, 44), (1.385, 47), (1.345, 45)):
                shapes.append(("suit", stroke(open_([(s * 11, z), (s * 24, z - .004), (s * 36, z - .018), (s * end, z - .045)]), lambda t: .0095 * (1 - t) + .001)))
        shapes.append(("suit", stroke(open_([(0, 1.535), (2, 1.45), (-1, 1.38), (1, 1.30), (0, 1.25)]), lambda t: .017 - .006 * t)))
        shapes.append(("flesh light", stroke(open_([(0, 1.49), (2, 1.45), (-1, 1.38), (1, 1.31)]), lambda t: .008 * math.sin(math.pi * min(t + .1, 1)) + .0006)))
        # what lives in the lower back creeps around the waist, further on the right
        for way in (((176, 1.12), (150, 1.155), (122, 1.135), (95, 1.175), (72, 1.155)), ((174, 1.08), (145, 1.085), (118, 1.060), (90, 1.085)),
                    ((-176, 1.14), (-150, 1.175), (-120, 1.150), (-92, 1.200), (-64, 1.165), (-38, 1.190), (-22, 1.150)),
                    ((-174, 1.09), (-146, 1.095), (-115, 1.070), (-84, 1.115), (-55, 1.085), (-30, 1.105)), ((-172, 1.16), (-150, 1.215), (-126, 1.200), (-108, 1.250))):
            shapes.append(("flesh", stroke(open_(way), lambda t: .024 * (1 - t) ** .8 + .001)))
        shapes.append(("strap", at([(-180, 1.005), (180, 1.005), (180, 1.036), (-180, 1.036)])))
        shapes.append(("trousers", at([(-180, .872), (180, .872), (180, 1.005), (-180, 1.005)])))
        for s in (1, -1):
            rim = [(60, z) for z in (1.372, 1.402, 1.432, 1.461, 1.490)] + [(a, 1.490) for a in (75, 90, 105)] + [(120, z) for z in (1.490, 1.461, 1.432, 1.402, 1.372)]
            rim += [(a, 1.372) for a in (105, 90, 75)]
            shapes.append((None, at([(s * a, z) for a, z in rim])))
        v, f, colours, normals = draw(points, edge, shapes, lambda u, z: trunk(u / ROUND, z), .010)
        colours = ["suit" if c == "ground" else c for c in colours]
        rim = [z == heights[0] or (abs(abs(p[0]) - abs(trunk(math.radians(90), p[2])[0])) < .03 and 1.37 < p[2] < 1.495) for p in v for z in (round(p[2], 3),)]
        # along the edges of the drawing its own normals cannot see the limbs, so those come from the triangles
        self.f.add(v, f, colours, trunk_weights, lambda p: p - (0, TRUNK(p[2])[3], p[2]), None, "body")

    def arms(self):
        loop = [(a, 1.372) for a in (60, 75, 90, 105, 120)] + [(120, z) for z in (1.402, 1.432, 1.461)] + [(a, 1.490) for a in (120, 105, 90, 75, 60)]
        loop += [(60, z) for z in (1.461, 1.432, 1.402)]
        turns = [math.atan2((z - 1.431) / .059, (a - 90) / 30) for a, z in loop]
        k = len(loop)
        for side in (1, -1):
            # where one material ends in points. The left arm is bare above the growth, the right one is taken up to the shoulder
            xs = [.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .52, .58, .65, .705, .74]
            cut = {4: .020, 7: .018} if side > 0 else {3: .022}
            v = [trunk(math.radians(a), z) for a, z in loop]
            for r, x in enumerate(xs):
                deep, tall = ARM(x)
                y, z = ARM_AT(x)
                for i, t in enumerate(turns):
                    far = x + (cut.get(r, 0) * (1 if i % 4 < 2 else -1))
                    v.append(np.array((far, y + deep * math.cos(t), z + tall * math.sin(t))))
            f, colours = [], []
            for r in range(len(xs)):
                for i in range(k):
                    f.append((r * k + i, r * k + (i + 1) % k, r * k + k + (i + 1) % k, r * k + k + i))
                    if side > 0:
                        colours.append("outfit" if r < 2 else "suit" if r < 5 else "skin" if r < 8 else "flesh dark")
                    else:
                        colours.append("outfit" if r < 2 else "suit" if r < 4 else "flesh dark")
            self.both(v, f, colours, lambda p: trunk_weights(p) if p[0] < .1505 else arm_weights(p), lambda p: p - (p[0] - .02, *ARM_AT(p[0])), "body", (side,))

    def legs(self):
        front, back = trunk(0, .872), trunk(math.pi, .872)
        top = [trunk(math.radians(a), .872) for a in range(0, 181, 15)]
        top += [back + (front - back) * t - (0, 0, .012 * math.sin(math.pi * t)) for t in (.25, .5, .75)]
        v, k = list(top), 16
        zs = [.835, .79, .72, .64, .585, .555, .530, .505, .47, .41, .345]
        for z in zs:
            x, y, w, d = LEG(z)
            for i in range(k):
                t = math.radians(-45 + 22.5 * i)
                v.append(np.array((x + w * math.sin(t), y - d * math.cos(t), z)))
        f = [(r * k + i, r * k + (i + 1) % k, r * k + k + (i + 1) % k, r * k + k + i) for r in range(len(zs)) for i in range(k)]
        self.both(v, f, "trousers", lambda p: trunk_weights(p) if p[2] > .871 else leg_weights(p), lambda p: p - (LEG(p[2])[0], LEG(p[2])[1], p[2]), "body")

    # -------------------------------------------------------------- hands and feet
    def hands(self):
        rows = [((.728, .066, 1.4408), .023, .017), ((.752, .067, 1.4405), .028, .016), ((.785, .068, 1.440), .036, .0155), ((.825, .069, 1.440), .039, .014), ((.862, .070, 1.440), .037, .010)]
        v, f = tube([(c, (0, a, 0), (0, 0, b)) for c, a, b in rows], 8, 2.6, math.pi / 8)
        f += [tuple(range(8)), tuple(range(32, 40))]
        self.both(v, f, "glove", lambda p: arm_weights(p) if p[0] < .78 else {"hand_l": 1}, sides=(1,))
        self.both(v, f, "flesh dark", lambda p: arm_weights(p) if p[0] < .78 else {"hand_l": 1}, sides=(-1,))
        fingers = {"index": ((.8588, .0345), (.8995, .0345), (.9343, .0345), 1.439, .0088, .024), "middle": ((.8605, .0602), (.9028, .0622), (.9367, .0637), 1.441, .0090, .028),
                   "ring": ((.858, .0825), (.8973, .0839), (.9282, .085), 1.441, .0086, .025), "pinky": ((.8466, .1062), (.8868, .1089), (.9144, .1108), 1.439, .0076, .020)}
        for name, (a, b, c, z, r, last) in fingers.items():
            a, b, c = (np.array((*p, z)) for p in (a, b, c))
            along = unit(c - b)
            # the palm is a little narrower than the joints lie apart
            self.finger([a - along * .020, a + along * .006, b, c, c + along * last], [name + "_0%d_l" % i for i in (1, 2, 3)], r, np.array((0, 1, 0)), np.array((0, 0, 1)))
        a, b, c = (np.array(p) for p in ((.7662, .0318, 1.418), (.8004, .0141, 1.3988), (.8394, -.0061, 1.3769)))
        along = unit(c - b)
        across = unit(np.cross(along, (0, 0, 1)))
        self.finger([a + np.array((-.004, .016, .008)), a + along * .008, b, c, c + along * .024], ["thumb_0%d_l" % i for i in (1, 2, 3)], .0105, across, np.cross(along, across))

    def finger(self, at, names, r, across, up):
        size = (1.1, 1.05, 1, .92, .45)
        v, f = tube([(p, across * r * s, up * r * s) for p, s in zip(at, size)], 5, 2.0, math.pi / 2)
        f += [tuple(range(5)), tuple(range(20, 25))]
        rows = [{"hand_l": 1}, {"hand_l": .4, names[0]: .6}, {names[0]: .5, names[1]: .5}, {names[1]: .5, names[2]: .5}, {names[2]: 1}]
        lookup = {tuple(np.round(p, 6)): rows[i // 5] for i, p in enumerate(v)}
        held = lambda p: lookup[tuple(np.round(p, 6))]
        self.both(v, f, "glove", held, sides=(1,))
        tips = ["flesh dark"] * 15 + ["outfit"] * 5 + ["flesh dark", "outfit"]
        claw = list(v)
        for i in range(20, 25):         # the right hand has claws
            claw[i] = at[4] + unit(at[4] - at[3]) * .012 + (claw[i] - at[4]) * .15
            lookup[tuple(np.round(claw[i], 6))] = rows[4]
        self.both(claw, f, tips, held, sides=(-1,))

    def boots(self):
        k, rows = 14, []
        for z, more in ((.385, .014), (.372, .012), (.33, .009), (.25, .007), (.18, .006), (.165, .011), (.135, .012), (.120, .008), (.075, .010)):
            x, y, w, d = LEG(max(z, .12))
            rows.append(((x, y, z), (0, -(d + more), 0), (w + more, 0, 0)))
        v, f = tube(rows, k)
        colours = ["outfit"] * k + ["boot"] * (4 * k) + ["strap"] * k + ["boot"] * (2 * k)
        for i in range(k):              # the rim rises to a point in front of the shin
            front = max(math.cos(2 * math.pi * i / k), 0) ** 3
            for r in (0, 1, 2):
                v[r * k + i][2] += (.050, .046, .018)[r] * front
        f += [tuple(range(k)), tuple(range(len(v) - k, len(v)))]
        self.both(v, f, colours + ["boot", "boot"], leg_weights)
        rows = []
        for y, w, lo, hi in ((.086, .020, .016, .070), (.074, .034, .0, .100), (.036, .040, .0, .112), (-.01, .038, .0, .108), (-.060, .042, .0, .080), (-.112, .045, .0, .060),
                             (-.160, .043, .0, .050), (-.198, .032, .002, .041), (-.216, .014, .008, .030)):
            rows.append(((.089 + .006 * smooth(0, -.2, y), y, (lo + hi) / 2), (w, 0, 0), (0, 0, (hi - lo) / 2)))
        v, f = tube(rows, 10, 2.8, math.pi / 10)
        # the under side is a sole of the same bone, pressed flat, with the toe cap in front
        colours = ["outfit" if i % 10 in (6, 7, 8) or i // 10 >= 6 else "boot" for i in range(len(f))]
        for i in range(len(v)):
            if i % 10 in (6, 7, 8, 9) and math.sin(math.radians(18 + 36 * (i % 10))) < -.5:
                v[i] = v[i] * (1, 1, 0) + (0, 0, rows[i // 10][0][2] - rows[i // 10][2][2])
        f += [tuple(range(10)), tuple(range(80, 90))]
        self.both(v, f, colours + ["boot", "outfit"], lambda p: {"foot_l": 1 - smooth(-.095, -.135, p[1]), "ball_l": smooth(-.095, -.135, p[1])})

    # -------------------------------------------------------------- clothes that stand off
    def clothes(self):
        # a stiff collar, higher behind
        rows, k = [], 16
        for z, w, d, y in ((1.488, .080, .058, .026), (1.522, .062, .056, .020), (1.566, .060, .062, .016), (1.564, .054, .056, .016), (1.520, .048, .046, .020)):
            rows.append(((0, y, z), (0, -d, 0), (w, 0, 0)))
        v, f = tube(rows, k)
        for r in (2, 3):
            for i in range(k):
                v[r * k + i][2] += .012 * (1 - math.cos(2 * math.pi * i / k)) - .014 * max(math.cos(2 * math.pi * i / k), 0) ** 6
        self.f.add(v, f, ["outfit"] * (2 * k) + ["suit"] * (2 * k), {"neck_01": .55, "spine_03": .45}, self.ring_out(v, k, 2))
        # knee plates: broad above, one long point down the shin
        for z, h, w in ((.535, .064, .043),):
            v = []
            for r, (up, wide, far) in enumerate(((1, .22, .004), (.50, 1, .014), (0, .86, .020), (-.75, .46, .014), (-1.75, .04, .006))):
                x, y, _, d = LEG(z + up * h)
                for s in (-1, -.5, 0, .5, 1):
                    v.append(np.array((x + s * wide * w, y - d - far + .55 * d * (s * wide * w / .045) ** 2, z + up * h)))
            f = [(r * 5 + i, r * 5 + i + 1, r * 5 + 6 + i, r * 5 + 5 + i) for r in range(4) for i in range(4)]
            back = [p + np.array((0, .012, 0)) for p in v]
            ring = [0, 1, 2, 3, 4, 9, 14, 19, 24, 23, 22, 21, 20, 15, 10, 5]
            f += [tuple(i + 25 for i in reversed(q)) for q in f] + [(ring[i], ring[i - 1], ring[i - 1] + 25, ring[i] + 25) for i in range(16)]
            self.both(v + back, f, "outfit", {"calf_l": .62, "thigh_l": .38})
        # half a coat: three panels at the left hip, which go with the leg
        ts = (0, .2, .45, .7, .88, 1)
        for a, width, end, turn in ((38, .052, .60, 6), (82, .060, .50, 4), (128, .056, .56, -4)):
            way = math.radians(a)
            p = [trunk(way, 1.030) * (1.02, 1.02, 1)]
            for z, far in ((.95, 1.12), (.80, 1.24), (end, 1.42)):
                q = trunk(way + math.radians(turn * (1.03 - z)), max(z, .90))
                p.append(np.array((q[0] * far, q[1] * far, z)))
            v, f = lock(p, width, .010, lambda q: np.array((q[0], q[1], 0)), ts, peak=.55, root=.80, tip=.8, flat=1.5, dent=.2)
            self.f.add(v, f, "cloth", lambda q: {"pelvis": 1 - smooth(1.0, .84, q[2]) * .92, "thigh_l": smooth(1.0, .84, q[2]) * .92})
        # plates of bone over the left shoulder
        ts = (0, .25, .5, .75, 1)
        for x, far, lift, width in ((.225, .345, .006, .046), (.180, .300, .014, .054), (.130, .245, .022, .056)):
            p = [(x - .03, .048, 1.488 + lift), (x + .015, .055, 1.503 + lift), ((x + far) / 2 + .02, .062, 1.498 + lift), (far, .066, 1.500 + lift)]
            v, f = lock(p, width, .014, lambda q: np.array((0, 0, 1.0)), ts, peak=.35, root=.75, tip=.8, flat=7, dent=-.35)
            self.f.add(v, f, "outfit", lambda q: {"clavicle_l": 1 - smooth(.10, .20, q[0]), "upperarm_l": smooth(.10, .20, q[0])})

    @staticmethod
    def ring_out(v, k, outer):
        """Outwards of a folded ring: the first rings look out, the rest look in."""
        lookup = {}
        for r in range(len(v) // k - 1):
            for i in range(k):
                q = [v[r * k + i], v[r * k + (i + 1) % k], v[r * k + k + (i + 1) % k], v[r * k + k + i]]
                lookup[tuple(np.round(np.mean(q, 0), 5))] = r < outer
        return lambda p: (p - np.array((0, .018, p[2]))) * (1 if lookup[tuple(np.round(p, 5))] else -1)

    # -------------------------------------------------------------- what is alive
    def growths(self):
        ts = (0, .15, .32, .5, .68, .85, 1)

        def around(x, turn, lift):
            deep, tall = ARM(min(x, .74))
            y, z = ARM_AT(min(x, .74))
            return np.array((x, y + (deep + lift) * math.cos(turn), z + (tall + lift) * math.sin(turn)))
        axis = lambda p: np.array((0, p[1] - ARM_AT(min(p[0], .74))[0], p[2] - 1.4408))
        # strands that wind around the forearm, from behind the elbow to the back of the hand
        for i, (start, end, way, width) in enumerate(((.415, .775, .9, .022), (.430, .735, 1.1, .020), (.420, .755, 1.0, .022), (.435, .725, 1.1, .020))):
            first = 2 * math.pi * i / 4
            p = [around(start + (end - start) * t, first + way * t * math.pi, .001 + .007 * math.sin(math.pi * t)) for t in (0, .25, .5, .75, 1)]
            v, f = lock(p, width, .013, axis, ts, peak=.3, root=.45, tip=.8, flat=9, dent=.6)
            self.both(v, f, "flesh light" if i == 2 else "flesh", arm_weights)
        # and on the right one, up to the shoulder
        for i, (start, end, way) in enumerate(((.175, .47, .8), (.20, .45, 1.0), (.185, .46, .9))):
            p = [around(start + (end - start) * t, .6 + math.pi * 2 / 3 * i + way * t * math.pi, .001 + .006 * math.sin(math.pi * t)) for t in (0, .33, .66, 1)]
            v, f = lock(p, .023, .014, axis, ts, peak=.35, root=.2, tip=.8, flat=8, dent=.6)
            self.both(v, f, "flesh light" if i == 1 else "flesh", arm_weights, sides=(-1,))
        # spurs of bone behind the elbows, two more on the right shoulder
        short = (0, .35, .7, 1)
        for x, y, end, width, sides in ((.455, .092, (.405, .185, 1.452), .015, (1, -1)), (.495, .094, (.462, .160, 1.450), .012, (1, -1)), (.235, .100, (.215, .185, 1.500), .016, (-1,)),
                                        (.285, .098, (.270, .160, 1.490), .013, (-1,))):
            v, f = lock([(x, y - .015, 1.4408), ((x * 2 + end[0]) / 3, (y + end[1]) / 2, 1.445), end], width, width, lambda p: np.array((0, 0, 1.0)), short, peak=.1, root=1, tip=.9, dent=1)
            self.both(v, f, "outfit", arm_weights, sides=sides)
        # a ridge along the spine, larger towards the waist where it lives
        for z, far, width in ((1.40, .026, .011), (1.33, .034, .013), (1.26, .042, .015), (1.19, .050, .017), (1.12, .056, .019)):
            a = trunk(math.pi, z)
            v, f = lock([a - (0, .012, 0), a + (0, far * .55, .004), a + (0, far, -.022)], width, width * 1.3, lambda p: np.array((1.0, 0, 0)), short, peak=.1, root=1, tip=.9, dent=1)
            self.f.add(v, f, "outfit", spine(z))
        # four arms of it hang from the lower back
        for x, side, down, long_ in ((.018, .075, 1.0, .29), (.040, .150, .9, .24)):
            for s in (1, -1):
                y = trunk(math.pi, 1.07)[1]
                p = [(s * x, y - .025, 1.085), (s * (x + side * .35), y + .055, 1.105), (s * (x + side * .8), y + .095, 1.105 - long_ * .35), (s * (x + side), y + .070, 1.105 - long_ * .75),
                     (s * (x + side * .7), y + .115, 1.105 - long_ * down)]
                v, f = lock(p, .021 if x < .03 else .018, .020, lambda q: np.array((0, 1.0, .4)), ts, peak=.15, root=.9, tip=.75, dent=.9)
                self.f.add(v, f, "flesh", {"pelvis": .5, "spine_01": .5})

    def neck(self):
        k = 12
        v, f = tube([((0, .024 - .16 * (z - 1.50), z), (0, -r * 1.05, 0), (r, 0, 0)) for z, r in ((1.50, .042), (1.535, .036), (1.575, .034), (1.62, .034), (1.655, .036))], k)
        self.f.add(v, f, ["skin"] * k + ["skin shade"] * (3 * k), lambda p: {"neck_01": 1 - smooth(1.55, 1.61, p[2]), "Head": smooth(1.55, 1.61, p[2])}, lambda p: p - (0, .01, p[2]))
