"""What both halves of Narai share: the mask, the horns, plates in layers, claws. Metres; the mask in its own unit, 1 = chin to crown."""
import math

import numpy as np

from figure import ARM_AT, FOOT, fingers, palm_weights
from kit import curve, smooth, stroke, tube, unit
from narai_tools import UP, Tools, from_axis, hang, inset, mirrored, open_eye, shut_eye

HEAD = {"Head": 1}
WIDE = curve([(-.12, .09), (-.02, .15), (.08, .205), (.18, .255), (.30, .310), (.45, .390), (.60, .430), (.75, .405), (.88, .31), (.98, .18)])
DEEP = curve([(-.12, .44), (-.02, .47), (.08, .47), (.18, .455), (.30, .43), (.45, .415), (.60, .46), (.75, .445), (.88, .35), (.98, .22)])
BEND = .40          # how wide an angle around the mask is on its drawing


def mask_at(u, z):
    """The outer side of the mask: a ridge for a nose, hollow cheeks, brows that stand out and rise."""
    a, w, d = u / BEND, WIDE(z), DEEP(z)
    s, k = math.sin(a), math.cos(a)
    r = (abs(s / w) ** 2.3 + abs(k / d) ** 2.3) ** (-1 / 2.3)
    x, y = r * s, .04 - r * k
    if k > 0:
        y -= .055 * math.exp(-(x / .045) ** 2) * smooth(.16, .28, z) * smooth(.62, .50, z)
        y += .050 * math.exp(-((abs(x) - .20) / .08) ** 2 - ((z - .27) / .08) ** 2)
        y += .045 * math.exp(-((abs(x) - .17) / .10) ** 2 - ((z - .47) / .055) ** 2)
        y -= .085 * math.exp(-((z - .55 - .55 * abs(x)) / .045) ** 2) * smooth(.01, .09, abs(x))
    return np.array((x, y, z))


UPPER = [(0, .96), (.20, .94), (.40, .88), (.60, .80), (.70, .62), (.66, .40), (.56, .20), (.50, .02), (.40, .15), (.24, .20), (.10, .215), (0, .20)]
LOWER = [(0, .055), (.16, .045), (.32, .02), (.46, .00), (.40, -.08), (.22, -.12), (.08, -.15), (0, -.19)]


def marks(side, more=0.0):
    """The closed lids of one half of the mask, and the hollows they lie in. more: how far they are moved to the side."""
    s = side
    made = [("hollow", [(s * (x + more), z) for x, z in ((.060, .435), (.13, .520), (.24, .600), (.355, .690), (.365, .580), (.27, .455), (.15, .395))])]
    made.append(("slit", stroke([(s * (.150 + more), .425), (s * (.165 + more), .345), (s * (.140 + more), .245)], lambda t: .030 * (1 - t) + .004)))
    for x, z, a, tilt, thick, n in ((.215, .520, .135, .62, .17, 3), (.265, .345, .080, .50, .15, 2), (.300, .800, .070, .55, .15, 2)):
        made += shut_eye(s * (x + more), z, a, s * tilt, thick, n, .22)
    return made


class Demon(Tools):
    size, at = .315, (0, -.085, 1.482)

    def put(self, p):
        return np.array(p, float) * self.size + self.at

    def arm_middle(self, x):
        return ARM_AT(x)

    # -------------------------------------------------------------- head
    def jaws(self, move=lambda p, s: p, lower=True):
        """Teeth of the mask, and its lower half."""
        for i, u in enumerate((.055, .15, .245, .335)):
            for s in (1, -1):
                long_ = (.12, .17, .10, .13)[i] * (1 if s > 0 or i != 1 else .55)
                a, b = mask_at(s * u, .22), mask_at(s * u, .20 - long_)
                p = [self.put(move(q, s)) for q in (a, (a + b) / 2 + (0, -.02, 0), b)]
                self.spike(p, .0125, "tooth", HEAD, out=np.array((0, -1.0, 0)), steps=(0, .5, 1))
        if lower:
            self.slab([("bone", mirrored(LOWER)), *[("slit", stroke([(s * .10, -.02), (s * .13, -.10)], lambda t: .022 * (1 - t) + .004)) for s in (1, -1)]],
                      lambda u, z: self.put(mask_at(u, z)), HEAD, .012, None, lambda p: p - self.put((0, .04, .1)), (.12, .10), (1,), .025)
            for i, u in enumerate((.10, .20, .30)):
                for s in (1, -1):
                    a = mask_at(s * u, .03)
                    self.spike([self.put(a), self.put(a + (0, -.02, .05)), self.put(a + (s * .01, -.015, (.09, .16, .08)[i]))], .011, "tooth", HEAD, out=np.array((0, -1.0, 0)), steps=(0, .5, 1))

    def whole_mask(self):
        shapes = [("bone", mirrored(UPPER)), *marks(1), *marks(-1)]
        shapes += open_eye(0, .735, .150, .072, math.pi / 2)
        shapes += [("line", stroke([(-.10, .86), (-.17, .81), (-.19, .73)], lambda t: .022 * (1 - t) + .004)), ("line", stroke([(.42, .30), (.36, .24), (.37, .17)], lambda t: .018 * (1 - t) + .004))]
        self.slab(shapes, lambda u, z: self.put(mask_at(u, z)), HEAD, .012, None, lambda p: p - self.put((0, .04, .45)), (.12, .10), (1,), .025)

    def skull(self, colour="maw", squeeze=.86):
        """What the mask sits on; the mane grows out of it."""
        rows = []
        for z in (-.02, .10, .28, .46, .64, .80, .90, .955):
            w = WIDE(z) * squeeze
            front, back = DEEP(z) * squeeze - .02, min(w * 1.15, .42)
            rows.append((self.put((0, .04 + (back - front) / 2, z)), (0, -(front + back) / 2 * self.size, 0), (w * self.size, 0, 0)))
        v, f = tube(rows, 12, closed=True)
        self.f.add(v, f, colour, HEAD)

    def horns(self, low=1.0, move=lambda p, s: p):
        """The left one whole, the right one broken off. low: how much of their height is left."""
        low = np.array((1, 1, low))
        lower = lambda p: (np.array(p) - (0, 0, .8)) * low + (0, 0, .8)
        whole = [(.30, -.10, .80), (.56, -.10, .98), (.92, .14, 1.10), (1.16, .48, 1.26), (1.20, .74, 1.52)]
        torn = [(-.30, -.10, .80), (-.56, -.12, .97), (-.88, .06, 1.08), (-1.02, .26, 1.24)]
        fat = ((0, .040), (.06, .050), (.12, .044), (.16, .037), (.24, .043), (.34, .040), (.39, .033), (.47, .037), (.58, .032), (.64, .026), (.72, .027), (.86, .017), (1, .002))
        self.horn([self.put(move(lower(p), 1)) for p in whole], fat, HEAD)
        self.horn([self.put(move(lower(p), -1)) for p in torn], [(min(t * 1.25, 1), r * 1.08) for t, r in fat if t <= .8], HEAD, broken=.022)

    # -------------------------------------------------------------- plates in layers
    def lames(self, rows, sides, trim=.014, marks=(), jag=0.0, half=1.95, edges=("bone",)):
        """Over the shoulder and down the arm. rows: from which x to which, radius at both, how high its middle, how much of it goes with the arm."""
        for n, (x0, x1, r0, r1, z, arm) in enumerate(rows):
            def base(u, x, x0=x0, x1=x1, r0=r0, r1=r1, z=z):
                t, a = (x - x0) / (x1 - x0), u / .15
                r = r0 + (r1 - r0) * max(t, 0) ** 1.6 + .012 * math.cos(3 * a) * t
                return np.array((x + .10 * (r - r0) * math.cos(a), .058 - r * .95 * math.sin(a), z + r * math.cos(a) * (1.0 if math.cos(a) > 0 else .9)))
            w, long_ = half * .15, x1 - x0
            line = [(-w * .92, x0), (w * .92, x0), (w, x1 - long_ * .34), (w * .62, x1 - long_ * .04), (0, x1 + long_ * .10), (-w * .62, x1 - long_ * .04), (-w, x1 - long_ * .34)]
            if jag:
                line = [(-w * .7, x0), (w * .92, x0), (w, x1 - long_ * .5), (w * .72, x1), (w * .45, x1 - long_ * .45), (w * .15, x1 + long_ * jag), (-w * .20, x1 - long_ * .2), (-w * .36, x1 - long_ * .7), (-w * .6, x1 - long_ * .35)]
            shapes = self.edged(line, trim, "plate", edges[min(n, len(edges) - 1)]) + (list(marks[n]) if n < len(marks) else [])
            self.slab(shapes, base, {"clavicle_l": 1 - arm, "upperarm_l": arm}, .014, "under", lambda p, z=z: p - (p[0], .058, z - .02), (.075, .08), sides)

    def panel(self, angle, wide, top, long_, n, flare, sides=(1, -1), torn=0.0, marks=(), lift=.042, held=None):
        """A row of plates that hangs from the belt. wide: half its width at the top."""
        h = long_ / n
        for k in range(n):
            def base(u, v, k=k):
                z = top - v
                p = self.on_trunk(angle + math.degrees(u / .19), max(z, .90))
                out = unit((*p[:2], 0))
                return np.array((*p[:2], z)) + out * (lift + flare * max(v / long_, 0) ** .8 + .020 * (v - k * h) / h)
            a, b = k * h - .008, (k + 1) * h + .010
            w0, w1 = wide * (1 + .45 * k / n), wide * (1 + .45 * (k + 1) / n)
            line = [(-w0, a), (w0, a), (w1, b - .012), (w1 * .5, b), (0, b + (.020 if k == n - 1 else 0)), (-w1 * .5, b), (-w1, b - .012)]
            if torn and k == n - 1:
                line = [(-w0, a), (w0, a), (w1, b - .5 * h), (w1 * .55, b + torn), (w1 * .2, b - .6 * h), (-w1 * .3, b + torn * .4), (-w1 * .6, b - .5 * h), (-w1, b - .2 * h)]
            shapes = self.edged(line, .010, "plate" if k % 2 == 0 else "plate light", "bone" if k == n - 1 else "lace")
            self.slab(shapes + (list(marks) if k == n - 1 else []), base, held or hang(.035), .012, "under", from_axis, (.08, .14), sides, coarse=1)

    def cloth(self, line, front, lift=.012):
        """A torn cloth between the legs. line: its outline, across and down."""
        s = -1 if front else 1

        def base(u, v):
            z = 1.0 - v
            p = self.on_trunk((0 if front else 180) + math.degrees(u / .13), max(z, .92), lift)
            return np.array((p[0], p[1] + s * .06 * min(max(v, 0) / .4, 1), z))
        self.slab([("lace", line)], base, hang(.13), .008, "flesh dark", lambda p: np.array((0, float(s), 0)), (.06, .12), (1,))

    # -------------------------------------------------------------- hands and feet
    def claws(self, palm, skin, claw, fat=1.0, long_=.045, plate=None, sides=(1, -1)):
        rows = [((.725, .066, 1.4408), .026, .020), ((.752, .067, 1.4405), .032, .020), ((.785, .068, 1.440), .040, .019), ((.825, .069, 1.440), .043, .017), ((.864, .070, 1.440), .040, .012)]
        v, f = tube([(c, (0, a * (1 + (fat - 1) * .7), 0), (0, 0, b * fat)) for c, a, b in rows], 8, 2.6, math.pi / 8, True)
        self.both(v, f, palm, palm_weights, sides=sides)
        for name, at, r, across, up in fingers():
            along = unit(at[4] - at[3])
            wide = r * (1 + (fat - 1) * (.7 if name != "thumb" else 1))
            self.finger(name, at, across * wide, up * r * fat, [skin] * 22, sides, (1.1, 1.12, 1, .95, .62))
            tip = at[4] - along * .010
            self.spike([tip, tip + along * long_ * .5 + up * r * .5, tip + along * long_ - up * long_ * .22], wide * 1.05, claw, {name + "_03_l": 1}, sides, r * fat * .9, up, (0, .5, 1))
        if plate:
            def base(u, x):
                return np.array((x, .069 + u, 1.440 + .023 * fat + .010 * math.cos(min(abs(u) / .06, 1.5)) - 3.0 * u * u))
            line = [(-.040, .745), (.040, .745), (.056, .800), (.046, .862), (.018, .880), (-.018, .880), (-.044, .862), (-.052, .800)]
            shapes = [("bone", line), (plate, inset(line, .008)), *[(c, [(y, x) for x, y in s]) for c, s in shut_eye(.812, 0, .030, math.pi / 2, .15)]]
            self.slab(shapes, base, {"hand_l": 1}, .010, None, lambda p: UP, (.04, .05), sides, .005)

    def feet(self, skin, claw, fat=1.0, long_=.075, toes=3):
        rows = [(y * (1.04 if y < 0 else 1), w * fat * (1.12 if y < -.1 else 1), lo, hi) for y, w, lo, hi in FOOT[:-1]]
        self.foot(lambda r, i: skin, rows, 10, 2.6)
        spread = (-.030, 0, .032) if toes == 3 else (-.016, .016)
        held = lambda p: {"foot_l": 1 - smooth(-.095, -.135, p[1]), "ball_l": smooth(-.095, -.135, p[1])}
        for x in spread:
            x *= fat
            p = [(.094 + x * .7, -.165, .034), (.094 + x * 1.15, -.215, .042), (.094 + x * 1.35, -.215 - long_, .004)]
            self.spike(p, .020 * fat, claw, held, (1, -1), .022, UP, (0, .3, .65, 1), root=.9)
        self.spike([(.092, .07, .05), (.094, .115, .05), (.096, .150, .012)], .016 * fat, claw, held, (1, -1))
