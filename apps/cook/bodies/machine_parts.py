"""What both machine bodies are built of: plates that lie over the body, turned steel, cables, and the arm of steel. Metres."""
import math

import numpy as np

from figure import ARM_AT, Body, fingers, palm_weights, spine
from kit import bands, curve, draw, fine, rings, through, tube, unit, without_ground

UP = np.array((0, 0, 1.0))
# half depth and half height of the plates along the arm. HEAVY is the fighter's, SLIM the hacker's
HEAVY = dict(upper=curve([(.24, .070, .074), (.31, .069, .073), (.38, .062, .065), (.44, .054, .056)]),
             fore=[(.490, .046, .048), (.496, .062, .066), (.545, .078, .082), (.60, .080, .084), (.655, .073, .077), (.700, .063, .067), (.706, .050, .054)],
             dome=.110, core=.010, elbow=.047)
SLIM = dict(upper=curve([(.24, .050, .054), (.31, .046, .049), (.38, .041, .043), (.44, .038, .039)]),
            fore=[(.496, .034, .035), (.502, .040, .041), (.545, .046, .047), (.60, .044, .045), (.655, .036, .036), (.690, .031, .030), (.696, .027, .026)],
            dome=.080, core=.0, elbow=.033)


def on_arm(profile):
    """Angle 0 is above, 90 in front, 180 below."""
    def at(a, x):
        deep, tall = profile(x)
        y, z = ARM_AT(min(x, .74))
        return np.array((x, y - deep * math.sin(math.radians(a)), z + tall * math.cos(math.radians(a))))
    return at


def ring(rows):
    """A standing collar: height, half width, half depth, middle."""
    c = curve(rows)

    def at(a, z):
        w, d, y = c(z)
        return np.array((w * math.sin(math.radians(a)), y - d * math.cos(math.radians(a)), z))
    return at


class Machine(Body):
    def on_leg(self, more):
        """Angle 0 is in front, 90 outside. more: how far off the leg at this height."""
        def at(a, z):
            x, y, w, d = self.leg_size(z)
            return np.array((x + (w + more(z)) * math.sin(math.radians(a)), y - (d + more(z)) * math.cos(math.radians(a)), z))
        return at

    # -------------------------------------------------------------- tools
    def shell(self, shapes, base, weights, lift=.010, thick=.008, lining=None, step=(20, .045), scale=.0018, sides=(1, -1)):
        """A plate over a surface. shapes: the first is its outline, later ones are drawn on it, or cut out of it (None).
        base: from (degrees, metres along) to the surface. lift: how far its top lies above that. lining: the colour inside, or nothing there."""
        far = lift if callable(lift) else lambda a, z: lift
        shapes = [(c, [(a * scale, z) for a, z in s]) for c, s in shapes]
        first = np.array(shapes[0][1])
        (a0, z0), (a1, z1) = first.min(0), first.max(0)
        points = [(a, z) for a in np.arange(a0, a1, step[0] * scale) + step[0] * scale / 2 for z in np.arange(z0, z1, step[1]) + step[1] / 2]
        flat, faces, colours, _ = draw(points, [False] * len(points), shapes, lambda u, z: (u, z, 0), .009)
        flat, faces, colours = without_ground(flat, faces, colours)
        top, normals, e = [], [], .02
        for u, z, _ in flat:
            a = u / scale
            n = unit(np.cross(base(a + e * 20, z) - base(a - e * 20, z), base(a, z + e / 20) - base(a, z - e / 20)))
            p = np.asarray(base(a, z), float)
            n = n if np.dot(n, p - self.inside(base, z)) >= 0 else -n
            top.append(p + n * far(a, z))
            normals.append(n)
        count = {}
        for f in faces:
            for i, j in zip(f, f[1:] + f[:1]):
                count.setdefault(frozenset((i, j)), []).append(f)
        rim = [(tuple(k), v[0]) for k, v in count.items() if len(v) == 1]
        outward = np.zeros((len(top), 3))
        for (i, j), f in rim:
            o, d = (top[i] + top[j]) / 2 - np.mean([top[q] for q in f], 0), unit(top[j] - top[i])
            for q in (i, j):
                outward[q] += unit(o - d * np.dot(o, d))
        outward = [unit(o) if np.linalg.norm(o) > .01 else o for o in outward]
        k = len(top)
        v = top + [p - n * thick for p, n in zip(top, normals)]
        every, paint = list(faces), list(colours)
        look = [np.mean([normals[i] for i in f], 0) for f in faces]         # which way each face looks
        for (i, j), f in rim:
            every.append((i, j, j + k, i + k))
            paint.append(lining or colours[faces.index(f)])
            look.append(outward[i] + outward[j])
        if lining:
            every += [tuple(i + k for i in f) for f in faces]
            paint += [lining] * len(faces)
            look += [-n for n in look[:len(faces)]]
        own = [unit(n + (.2 if lining else .6) * o) for n, o in zip(normals, outward)] + [unit(o - (.8 if lining else .0) * n + 1e-6 * n) for n, o in zip(normals, outward)]
        self.both(v, every, paint, weights, look, None, sides, own)

    @staticmethod
    def inside(base, z):
        return np.mean([base(a, z) for a in (0, 90, 180, 270)], 0)

    def turned(self, at, along, rows, colours, weights, k=12, flat=1.0, side=None, sides=(1, -1), phase=0.0):
        """Steel from the lathe. rows: how far along, radius. It is closed when it begins and ends at radius 0.
        flat: how much of the radius is left across side."""
        along = unit(along)
        a = unit(np.cross(along, side if side is not None else (UP if abs(along[2]) < .9 else (0, 1.0, 0))))
        b = np.cross(a, along)
        v, f = tube([(np.array(at, float) + along * x, a * max(r, 1e-7), b * max(r, 1e-7) * flat) for x, r in rows], k, 2.0, phase)
        self.both(v, f, colours if isinstance(colours, str) else bands(colours, k), weights, sides=sides)

    def pipe(self, points, rows, colours, weights, k):
        """A tube along a curve. rows: share of the way (it may turn back, for the inside), radius."""
        ts = [t for t, _ in rows]
        c = through(points, ts)
        tangent = [unit(np.array(through(points, [min(t + .01, 1)])[0]) - through(points, [max(t - .01, 0)])[0]) for t in ts]
        side = unit(np.cross(tangent[0], (.31, .17, .93) if abs(tangent[0][2]) < .8 else (1.0, .2, 0)))
        made = []
        for p, t, (_, r) in zip(c, tangent, rows):
            side = unit(side - t * np.dot(side, t))
            made.append((p, side * max(r, 1e-7), np.cross(t, side) * max(r, 1e-7)))
        v, f = tube(made, k)
        self.f.add(v, f, bands(colours, k), weights)

    def block(self, at, x, y, z, colour, weights, bevel=.004, top=1.0, sides=(1,)):
        """A box with broken edges. x, y, z: half its sides. top: how much narrower its far end is."""
        x, y, z, at = (np.array(q, float) for q in (x, y, z, at))
        lx, ly, lz = (np.linalg.norm(q) for q in (x, y, z))
        v = []
        for h, s, cut in ((-1, 1, 1), (-1 + bevel / lz, 1, 0), (1 - bevel / lz, top, 0), (1, top, 1)):
            for i, j in ((1, -1), (1, 1), (-1, 1), (-1, -1)):
                p, q = 1 - bevel * cut / lx, 1 - bevel * cut / ly
                a, b = (i * p, j * (q - bevel / ly)), (i * (p - bevel / lx), j * q)
                for u, w in ((a, b) if i * j > 0 else (b, a)):
                    v.append(at + z * h + (x * u + y * w) * s)
        self.both(v, rings(3, 8) + [tuple(range(8)), tuple(range(24, 32))], colour, weights, sides=sides)

    # -------------------------------------------------------------- the arm of steel
    def steel_arm(self, kind, sides=(1, -1)):
        xs = [.168, .192, .218, .25, .30, .36, .42, .444, .466, .488, .50, .60, .695, .700, .714, .74]
        self.sleeve(self.arm_rows(xs, lambda x: kind["core"]), ["frame"] * 13 + ["glow", "frame", "frame"], sides)
        upper, fore = {"clavicle_l": .30, "upperarm_l": .70}, {"lowerarm_l": 1}
        big = kind["dome"]
        # the ball over the shoulder, with a lip, and a band of light under it
        at, way = np.array((.196, .058, 1.434)), (.70, 0, .72)
        self.turned(at, way, [(-big * .20, 0), (-big * .20, big * .84), (-big * .16, big * .97), (big * .06, big * 1.02), (big * .09, big * .93), (big * .46, big * .80), (big * .72, big * .52), (big * .86, 0)],
                    ["frame", "steel dark", "steel dark", "steel dark", "steel", "steel", "steel"], upper, 12, sides=sides)
        # plates around the upper arm, which leave it open below
        at = on_arm(kind["upper"])
        cut = lambda a, b, lo, hi: fine([(a, lo), (b, lo), (b, hi), (a, hi)], 24, .06)
        self.shell([("steel", fine([(-120, .292), (120, .292), (132, .330), (60, .362), (0, .346), (-60, .362), (-132, .330)], 24, .06))], at, {"upperarm_l": 1}, .000, .014, sides=sides, scale=.0012)
        self.shell([("steel dark", fine([(-95, .366), (0, .352), (95, .366), (80, .412), (0, .424), (-80, .412)], 24, .06)),
                    ("glow", cut(-52, -20, .380, .390)), ("glow", cut(20, 52, .380, .390))], at, {"upperarm_l": 1}, .0, .012, sides=sides, scale=.0012)
        # the elbow: a hub on each side of the joint and a cap behind
        r = kind["elbow"]
        self.turned((.466, .068, 1.4408 - r * 1.32), UP, [(0, 0), (0, r * .62), (r * .10, r * .78), (r * 2.54, r * .78), (r * 2.64, r * .62), (r * 2.64, 0)], ["glow", "steel dark", "steel dark", "steel dark", "glow"],
                    {"upperarm_l": .5, "lowerarm_l": .5}, 10, sides=sides)
        # the forearm: one heavy sleeve in two halves, with light in the gap
        rows = []
        for x, d, t in kind["fore"]:
            rows.append(((x, *ARM_AT(x)), (0, d, 0), (0, 0, t)))
        x, d, t = .5685, *[kind["fore"][3][i] * .93 for i in (1, 2)]
        gap = [((q, *ARM_AT(q)), (0, d * s, 0), (0, 0, t * s)) for q, s in ((.568, 1.05), (.570, .98), (.582, .98), (.584, 1.07))]
        rows = rows[:3] + gap + rows[3:]
        k = 10
        v, f = tube(rows, k, 2.9, math.pi / 10, True)
        colours = bands(("steel dark", "steel", "steel", "steel dark", "glow", "steel dark", "steel", "steel", "steel", "steel dark"), k)
        self.both(v, f, colours + ["frame", "frame"], fore, sides=sides)

    def steel_hand(self, big, sides=(1, -1)):
        """big: 0 for a hand of human weight, 1 for a fist of steel. The joints stay where they are."""
        g = lambda a, b: a + (b - a) * big
        rows = [((.728, .066, 1.4408), g(.023, .032), g(.017, .026)), ((.752, .067, 1.4405), g(.028, .040), g(.016, .027)), ((.785, .068, 1.440), g(.036, .047), g(.0155, .027)),
                ((.825, .070, 1.440), g(.039, .051), g(.014, .025)), ((.862, .070, 1.440), g(.037, .049), g(.011, .020))]
        v, f = tube([(c, (0, a, 0), (0, 0, b)) for c, a, b in rows], 8, 2.8, math.pi / 8, True)
        self.both(v, f, "steel dark" if big > .5 else "frame", palm_weights, sides=sides)
        t = g(.017, .030)
        self.block((.795, .070, 1.440 + t), (0, g(.030, .042), 0), (g(.030, .036), 0, 0), (0, 0, g(.005, .009)), "steel", {"hand_l": 1}, g(.003, .004), .86, sides)
        for name, at, _, across, up in fingers():
            along = unit(at[4] - at[3])
            if name == "thumb":
                at[4] = at[4] + along * .002
                wide = tall = g(.0108, .0165)
            else:
                r = dict(index=.0090, middle=.0092, ring=.0088, pinky=.0080)[name]
                at[4] = at[4] + along * .004 * big
                wide, tall = r * (1 + .32 * min(big, 1)), r * g(1, 1.75)
            self.finger(name, at, across * wide, up * tall, ["frame"] * 6 + ["steel dark"] * 20, sides, (1.05, 1.05, 1, .94, .60), 6, 2.8, math.pi / 6)
            if big > .5 and name != "thumb":
                self.block(at[1] - along * .010 + UP * r * (1 + .75 * big), (0, .0118, 0), along * .015, UP * .011, "steel", {"hand_l": .5, name + "_01_l": .5}, .003, .8, sides)

    # -------------------------------------------------------------- feet
    def shoe(self, upper, sole, fat=1.0, toe=None):
        rows = ((.092, .022, .020, .070), (.080, .037, .0, .104), (.036, .042, .0, .116), (-.01, .041, .0, .112), (-.060, .044, .0, .086), (-.112, .047, .0, .066),
                (-.160, .045, .0, .056), (-.200, .035, .002, .046), (-.220, .018, .008, .034))
        self.foot(lambda r, i: sole if 6 <= i <= 10 else toe if toe and r >= 5 else upper, [(y, w * fat, lo, hi) for y, w, lo, hi in rows], 12, 3.0)

    def vertebrae(self, heights, wide, off):
        """The spine of steel. The light between its parts is drawn on what lies below."""
        for i, z in enumerate(heights):
            p = self.on_trunk(180, z)
            slope = unit(self.on_trunk(180, z + .02) - self.on_trunk(180, z - .02))
            back = unit(np.cross((1.0, 0, 0), slope)) * (1 if np.cross((1.0, 0, 0), slope)[1] > 0 else -1)
            w = wide * (1 - .25 * abs(2 * i / (len(heights) - 1) - .7))
            half = (heights[0] - heights[1]) * .36
            self.block(p + back * off, (w, 0, 0), slope * half, back * .020, "steel", spine(z), .005, .62)
