"""What the people of Tomoshibi share: indigo cloth, warm lights, cords, sandals, and the sign of the lantern. Metres."""
import math

import numpy as np

import pictures
from curse_parts import FIVE, Order, from_axis, hang
from figure import ARM_AT, FOOT, spine, trunk_weights  # the last one also for the scripts of the four
from kit import bands, lock, rings, smooth, stroke, through, tube, unit

VILLAGE = {     # as light falls on them. The shadow is the renderer's
    "line": "120E1C", "white": "FFFFFF+", "white shade": "BDB2D2+", "glow": "FFB02E*", "glow light": "FFE28A*", "glow dark": "F0801A",
    "paper": "F3E6CC", "paper shade": "B8A48E", "wood": "4A2C22", "wood light": "8E5B38", "sole": "8A5C3A"}
FLAME = [(.02, 1.0), (.20, .62), (.30, .40), (.40, .62), (.62, .18), (.66, -.25), (.42, -.68), (0, -.85), (-.42, -.70), (-.68, -.28), (-.56, .14), (-.34, .40), (-.16, .66)]
# they only walk in the game, so walking is looked at too
pictures.CLIPS += [("walk1", 0, "Walk_Loop", 1), ("walk2", 0, "Walk_Loop", 9), ("walk3", 0, "Walk_Loop", 17)]


def circle(place, x, y, r, n=14, tall=1.0):
    return [place(x + r * math.cos(2 * math.pi * i / n), y + r * tall * math.sin(2 * math.pi * i / n)) for i in range(n)]


def hem(wide, lo, hi, n=20, wave=lambda s: 0):
    """A band across a sheet, from one height to another. wave: how far its upper edge is moved, at -1 to 1."""
    line = [2 * i / n - 1 for i in range(n + 1)]
    return [(wide * s / 2, hi) for s in line] + [(wide * s / 2, lo + wave(s)) for s in line[::-1]]


def sign(place, r, light="glow", dark="coat"):
    """The sign of the village: a round lantern between two bars, with a flame cut out of it. place: from x and y, y upwards, to the drawing."""
    bar = lambda y, w: [place(x * r, z * r) for x, z in ((-w, y - .09), (0, y - .09), (w, y - .09), (w, y + .09), (0, y + .09), (-w, y + .09))]
    return [(light, circle(place, 0, 0, r, 18)), (light, bar(1.24, .46)), (light, bar(-1.24, .46)),
            (dark, [place(x * r * .72, y * r * .74) for x, y in FLAME]), ("glow dark", [place(x * r * .36, y * r * .36 - r * .22) for x, y in FLAME])]


class Villager(Order):
    # -------------------------------------------------------------- shapes
    def cord(self, points, r, colour, weights, n=16, k=5, flat=1.0, out=None):
        """A round cord through the points. flat: how thick it is away from the body, out: which way that is."""
        c, rows = through(points, [i / n for i in range(n + 1)]), []
        for i, p in enumerate(c):
            along = unit(c[min(i + 1, n)] - c[max(i - 1, 0)])
            up = np.array(out(p) if out else (.13, .31, .94), float)
            up = unit(up - along * np.dot(up, along))
            rows.append((p, np.cross(along, up) * r, up * r * flat))
        v, f = tube(rows, k, closed=True)
        self.f.add(v, f, colour, weights)

    def box(self, middle, a, b, c, colours, weights):
        """middle and three half axes. colours: a name, or one for each side: -a, a, -b, b, -c, c."""
        middle, axes = np.array(middle, float), [np.array(q, float) for q in (a, b, c)]
        v = [middle + axes[0] * x + axes[1] * y + axes[2] * z for z in (-1, 1) for y in (-1, 1) for x in (-1, 1)]
        self.f.add(v, [(0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)], colours, weights)

    def turned(self, foot, up, profile, colours, weights, k=10, side=None):
        """Something from the lathe. profile: how far up, and the radius."""
        up = unit(up)
        a = unit(np.cross(up, side if side is not None else (0, 1, 0)))
        b = np.cross(up, a)
        v, f = tube([(np.array(foot, float) + up * h, a * r, b * r) for h, r in profile], k, closed=True)
        self.f.add(v, f, bands(colours, k) + [colours[0], colours[-1]], weights)

    def lantern(self, at, r, weights, up=(0, 0, 1), k=12):
        """Of paper on thin hoops, lit from inside. at: its middle."""
        profile = [(-1.02, .34), (-.88, .44), (-.84, .50), (-.52, .87), (-.18, 1.0), (.18, 1.0), (.52, .87), (.84, .50), (.88, .44), (1.02, .34)]
        self.turned(np.array(at, float), up, [(h * r, w * r) for h, w in profile], ["wood", "wood", "glow dark", "glow", "glow light", "glow", "glow dark", "wood", "wood"], weights, k)

    # -------------------------------------------------------------- cloth
    def hanging(self, middle, half, top, end, flare, outer, inner, held, shapes=None, lift=.0, nu=14, nv=6, rim=None, wave=.03, waves=8, narrow=.0, thick=.010):
        """Cloth that falls from the waist, over the angles middle - half to middle + half. end: how low it reaches, or a function of -1 to 1 across it.
        shapes: a function of its width and length that gives the drawing."""
        low = end if callable(end) else lambda s: end
        wide, long_ = 2 * half * math.pi / 180 * .17, top - min(low(i / 10) for i in range(-10, 11))

        def place(s, t):
            a, z = middle + half * s, top + (low(s) - top) * t
            p = self.on_trunk(a, max(z, .90))
            far = 1.03 + flare * smooth(top + .02, .20, z)
            fold = 1 + wave * math.sin(math.radians(a * waves)) * smooth(.1, 1, t)
            q = np.array((p[0] * (far - narrow * smooth(.85, .25, z)) * fold, p[1] * far * fold, z))
            return q + unit(from_axis(q)) * lift * (.3 + .7 * smooth(0, .3, t))
        self.sheet(place, wide, long_, nu, nv, outer, inner, held, from_axis, shapes(wide, long_) if shapes else (), thick, rim=rim or inner)

    def wide_sleeve(self, outer, inner, start=.375, long_=.30, drop=.275, open_=.023, shapes=(), sides=(1, -1), lift=.0):
        """Hangs back and down from the forearm, so that it falls behind it when the arm is lowered. shapes: on .50 by .32 metres."""
        for side in sides:
            joint = "_l" if side > 0 else "_r"

            def place(s, t):
                a = math.pi * s
                x = start + long_ * t
                y, z = ARM_AT(min(x, .74))
                deep, tall = (max(q, .044) for q in self.arm_size(min(x, .47)))
                grow = smooth(0, .95, t)
                low = max(math.cos(a), 0) ** .8 * drop * grow
                round_ = np.array((0, math.cos(a) * .70 - math.sin(a) * .71, -math.cos(a) * .71 - math.sin(a) * .70))
                p = np.array((x + .03 * grow * max(math.cos(a), 0), y, z)) + round_ * (deep + lift + open_ * t) * (1, 1, tall / deep)
                return (p + np.array((0, .70, -.71)) * low) * (side, 1, 1)

            def held(p):
                far = smooth(.425, .507, abs(p[0]))
                return {"upperarm" + joint: 1 - far, "lowerarm" + joint: far}
            self.sheet(place, .5, .32, 12, 4, outer, inner, held, lambda p: np.array((0, p[1] - .10, p[2] - 1.41)), shapes, .007, closed=True, rim=inner)

    def sash(self, low, high, lift, colour, n=3, more=(), k=24):
        """A broad band around the waist that follows the body. more: (from, to, how far off, colour) of cords on it."""
        for lo, hi, far, paint in ((low, high, lift, colour), *more):
            steps = n if paint == colour else 1
            rows = [(lo, -.004)] + [(lo + (hi - lo) * i / steps, far) for i in range(steps + 1)] + [(hi, -.004)]
            v = []
            for z, off in rows:
                for i in range(k):
                    p = self.on_trunk(360 * i / k, z)
                    v.append(p + unit(from_axis(p)) * off)
            f = rings(len(rows) - 1, k) + [((len(rows) - 1) * k + i, (len(rows) - 1) * k + (i + 1) % k, (i + 1) % k, i) for i in range(k)]
            self.f.add(v, f, paint, lambda p: spine(p[2]))

    def collar_bands(self, line, width, colour, edge=None, thin=.010, sides=(1, -1)):
        """The bands along an open front, for the drawing on the trunk. line: x and height, from the neck down. edge: the colour of a thin line on its inner side."""
        shapes = []
        for s in sides:
            shapes.append((colour, stroke([self.on_front(s * x, z) for x, z in line], lambda t: width)))
            if edge:
                shapes.append((edge, stroke([self.on_front(s * max(x - width / 2, .001), z) for x, z in line], lambda t: thin)))
        return shapes

    # -------------------------------------------------------------- legs and feet
    def bare_shins(self, top, colour, low=.075):
        rows = [(top, .0)] + [(z, .001) for z in (.36, .30, .24, .18, .13) if low + .02 < z < top - .02] + [(low, .004)]
        self.shaft(rows, [colour] * (len(rows) - 1))

    def sandals(self, foot, strap, sole="sole", high=.018, teeth=0):
        """The foot stands on a board. high: its upper side. teeth: how tall the two bars under it are."""
        self.foot(lambda r, i: foot, [(y, w * .92, high, max(hi, high + .026) + high * .35) for y, w, _, hi in FOOT])
        held = lambda p: {"foot_l": 1 - smooth(-.095, -.135, p[1]), "ball_l": smooth(-.095, -.135, p[1])}
        rows = [(.092, .026), (.080, .040), (.02, .044), (-.10, .049), (-.19, .044), (-.218, .028)]
        v, f = tube([((.089 + .006 * smooth(0, -.2, y), y, (teeth + high) / 2), (w, 0, 0), (0, 0, (high - teeth) / 2)) for y, w in rows], 8, 5, math.pi / 8, True)
        self.both(v, f, sole, held)
        for s, y in ((s, y) for s in (1, -1) for y in ((.035, -.115) if teeth else ())):
            side = "_l" if s > 0 else "_r"
            self.box((s * .092, y, teeth / 2 + .002), (.043, 0, 0), (0, .013, 0), (0, 0, teeth / 2 + .002), sole, {("foot" if y > -.1 else "ball") + side: 1})
        # two straps that meet between the toes
        for s in (1, -1):
            lift = high * 1.35
            p = [(.092 + s * .043, -.045, high + .008), (.092 + s * .036, -.085, .050 + lift), (.093 + s * .012, -.135, .054 + lift), (.095, -.178, .040 + lift)]
            v, f = lock(p, .012, .008, lambda q: np.array((s * .3, -.2, 1.0)), FIVE, peak=.1, root=1, tip=.3, dent=1)
            self.both(v, f, strap, held)

    def short_trousers(self, end, wide, colour, dark, pleat=.03, gathered=None):
        """To the knee or below it, open at the end, where a dark ring closes them. wide: how far off the leg they end. gathered: how far, if a band draws them in."""
        rows, colours = [], []
        for z in [q for q in (.835, .77, .68, .59, .545, .505, .46, .42) if q > end + .02] + [end]:
            x, y, w, d = self.leg_size(z)
            far = wide * smooth(.86, end + (.05 if gathered else 0), z)
            if gathered and z < end + .05:
                far = gathered if z == end else wide * .8
            rows.append((z, x + far * .4, y, w + far, d + far))
            colours.append(colour)
        x, y, w, d = self.leg_size(end)
        super().legs(rows + [(end + .010, x, y, w - .004, d - .004)], colours + [dark], pleat)


def robe(soft):
    """Like hang, for skirts to the feet: below the knee they go wholly with the calves, so that no heel comes through behind."""
    def weights(p):
        leg, low = smooth(1.03, .82, p[2]) * .97, smooth(.60, .42, p[2]) * .95
        left = smooth(-soft, soft, p[0])
        return {"pelvis": 1 - leg, "thigh_l": leg * (1 - low) * left, "calf_l": leg * low * left, "thigh_r": leg * (1 - low) * (1 - left), "calf_r": leg * low * (1 - left)}
    return weights


def on_back(p):
    """For stiff things carried between the shoulders."""
    return {"spine_03": 1}