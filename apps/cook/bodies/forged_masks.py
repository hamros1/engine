"""Half Mask Plate, in three materials: over mouth and nose, the eyes stay free. A plate on the brow has room for a sign. Metres."""
import math

import numpy as np

from forged_kit import Forge, half_eye, inset, tears
from head import AT, SIZE, Skull
from kit import smooth, stroke, tube, unit
from narai_tools import UP, mane_weights

HEAD = {"Head": 1}
FACE = Skull()


def skin_at(degrees, z, off):
    """On the face. z: its own height, 0 at the chin and 1 at the crown."""
    p = FACE.put(FACE.surface(math.radians(degrees), min(max(z, .012), .9), False))
    p[2] = AT[2] + z * SIZE
    return p + unit((p[0], p[1] - AT[1] - .01, (z - .30) * .02)) * off


ahead = lambda p: np.array((p[0], p[1] - .03, .0))


def brow_at(u, v, off):
    """On the brow, metres to the left and up from the middle of its plate."""
    p = skin_at(math.degrees(u / .115), .690 + v / SIZE, off)
    return p + (0, -.004 * math.cos(u / .115), 0)


class Masks(Forge):
    def half(self, top, low, colour, off=.010, rim=.018, more=(), thick=.008):
        """The plate. top and low: rows of degrees from the middle and height, for the left half. The drawing is in degrees / 800 and heights of a head / 4, about metres."""
        flat = lambda rows: [(a / 800, z / 4) for a, z in rows]
        line = flat([(a, z) for a, z in top] + [(a, z) for a, z in low[::-1]])
        line = line + [(-x, y) for x, y in line[::-1] if x > 1e-6]
        nose = lambda u, v: .012 * math.exp(-(u * 800 / 15) ** 2 - ((v * 4 - .21) / .13) ** 2)
        base = lambda u, v: skin_at(u * 800, v * 4, off + nose(u, v))
        self.fabric([("edge", line), (colour, inset(line, rim * .75)), *more], base, HEAD, thick, "lining", ahead, (.011, .011), near=.003, egg=.5)

    def cord_round(self, z, colour, r=.0055, rise=.10, off=.012):
        rows = []
        for i in range(33):
            a = 360 * i / 32
            c = skin_at(a, z + rise * (.5 - .5 * math.cos(math.radians(a))), off)
            o = unit((c[0], c[1] - .03, 0))
            rows.append((c, o * r, UP * r * 1.5))
        v, f = tube(rows, 6)
        self.f.add(v, f, colour, HEAD, lambda p: p - (0, .03, p[2]))

    def brow(self, line, colour, more=(), off=.034, thick=.014):
        """A small plate over the hair. line: its outline in metres round its middle."""
        self.fabric([("edge", line), (colour, inset(line, .006)), *more], lambda u, v: brow_at(u, v, off), HEAD, thick, "lining", ahead, (.03, .03), near=.004, egg=.4)

    # ---------------------------------------------------------------- Road Cloth: wound against the dust, with two long ends in the wind
    def road_mask(self):
        slits = [("lining", stroke([((s * a) / 800, .150 / 4 + .004), ((s * a * 1.04) / 800, .062 / 4)], lambda t: .0065 * math.sin(math.pi * min(max(t, .1), .9)))) for s in (1, -1) for a in (8, 19, 30)]
        self.half([(0, .315), (22, .285), (48, .272), (78, .315), (110, .36)], [(0, -.06), (26, -.05), (55, -.02), (84, .06), (110, .13)], "cloth", .012, .016, slits)
        # round the neck and up behind
        for z, r, thick, tall, colour in ((1.545, .066, .020, .030, "cloth shade"), (1.516, .080, .024, .026, "edge")):
            rows = []
            for i in range(25):
                a = 2 * math.pi * i / 24
                c = np.array((r * math.sin(a), .008 - r * 1.02 * math.cos(a), z + .012 * math.sin(a + z * 40) - .008 * math.cos(a)))
                rows.append((c, unit((math.sin(a), -math.cos(a), 0)) * thick * (1 + .12 * math.sin(3 * a)), UP * tall))
            v, f = tube(rows, 7)
            self.f.add(v, f, colour, {"neck_01": .7, "Head": .3}, lambda p, r=r, z=z: p - np.array((r * unit(p - (0, .008, p[2]))[0], .008 + r * unit(p - (0, .008, p[2]))[1], z)))
        rows = []
        for i in range(17):                                     # the band that goes round behind the ears
            a = 100 + 160 * i / 16
            rows.append((skin_at(a, .27, .020), unit(skin_at(a, .27, 1) - skin_at(a, .27, 0)) * .008, UP * .030))
        v, f = tube(rows, 6, closed=True)
        self.f.add(v, f, "cloth", HEAD)
        self.ball(np.array((-.045, .135, 1.625)), .026, "edge", HEAD)
        # the two ends
        for long_, wide, x1, y1, seed, turn in ((.88, .055, -.300, .30, 3, 0), (.62, .048, -.150, .27, 7, 1.4)):
            def tail(u, v, long_=long_, x1=x1, y1=y1, turn=turn):
                t = max(v, 0) / long_
                c = np.array((-.045 + (x1 + .045) * smooth(0, 1.0, t ** .8) + .035 * math.sin(t * 7 + turn), .140 + (y1 - .14) * smooth(0, .55, t) + .02 * math.sin(t * 9 + turn), 1.625 + .035 * math.sin(math.pi * min(t * 3, 1)) - long_ * .80 * t ** 1.25))
                return c + np.array((.80, -.25, .45)) * u * (.55 + .45 * smooth(0, .3, t)) + np.array((0, .5, 0)) * 1.6 * u * u
            line = [(wide, 0), (-wide, 0), (-wide * 1.05, long_ * .5), (-wide * 1.15, long_ * .93)] + tears((-wide * 1.1, long_ * .98), (wide * 1.1, long_ * .86), 3, .09, seed) + [(wide * 1.1, long_ * .5)]
            line = line[::-1]
            self.fabric([("cloth", line), ("edge", inset(line, .011)), ("edge shade", stroke([(.012, .06), (.004, long_ * .4), (.012, long_ * .75)], lambda t: .010 * math.sin(math.pi * min(max(t, .05), .95)) + .001))],
                        tail, lambda p: mane_weights((p[0], p[1], max(p[2], 1.05))), .007, "edge shade", lambda p: np.array((-.3, 1.0, .1)), (.04, .05))
        self.cord_round(.66, "edge", .0065, .03, .016)
        self.brow([(-.056, -.024), (.056, -.024), (.060, .0), (.054, .027), (-.054, .027), (-.060, 0)], "cloth", [("thread", stroke([(x - .003, y - .006), (x + .003, y + .006)], lambda t: .004)) for x in (-.047, .047) for y in (-.010, .012)])

    # ---------------------------------------------------------------- Lantern Paper: the beak of a bird, and two fans behind the ears
    def paper_mask(self):
        tip, bridge, under = np.array((0, -.226, 1.584)), skin_at(0, .335, .012), np.array((0, -.098, 1.532))
        for s in (1, -1):
            m = np.array((s, 1, 1))
            beside, cheek, ear, jaw = skin_at(26, .305, .011) * m, skin_at(58, .285, .012) * m, np.array((.100, .000, 1.655)) * m, np.array((.066, -.050, 1.545)) * m
            back = np.array((.090, .012, 1.590)) * m
            self.facet([bridge, beside, tip], "cloth light")
            self.facet([beside, cheek, tip], "cloth")
            self.facet([cheek, jaw, tip], "cloth shade")
            self.facet([jaw, under, tip], "cloth")
            self.facet([cheek, ear, back], "cloth")
            self.facet([cheek, back, jaw], "cloth shade")
            for a, b, w in ((cheek, tip, .0050), (jaw, tip, .0040), (cheek, back, .0040), (cheek, jaw, .0035)):
                self.seam(a, b, w)
            # the rim, so that the beak has an edge of its own
            for a, b in ((bridge, beside), (beside, cheek), (cheek, ear), (ear, back), (back, jaw), (jaw, under)):
                self.seam(a, b, .0055, "edge")
            root = np.array((.094, .004, 1.622)) * m
            ends = ((.150, .080, 1.832), (.186, .110, 1.812), (.196, .112, 1.752), (.232, .135, 1.728), (.215, .128, 1.676), (.236, .140, 1.640), (.200, .120, 1.604), (.204, .124, 1.562), (.160, .095, 1.542))
            lines = []
            for i, e in enumerate(ends):
                e = root + (np.array(e) * m - root) * 1.32
                deep = np.array((s * .5, -.85, 0)) * (.012 if i % 2 == 0 else -.010)
                lines.append([root + (e - root) * t * (1 if i % 2 == 0 else .92) + deep * t for t in (.10, .45, .84, 1)])
            self.folds(lines, HEAD, lambda p, s=s: np.array((s * .5, -.85, 0)), hem=1, wide=.0040, inner="cloth shade")
        self.seam(bridge, tip, .0030, "edge")
        self.cord_round(.27, "cord two", .0045, .09, .004)
        self.cord_round(.66, "cord two", .0045, .03, .016)
        self.brow([(0, -.034), (.052, -.024), (.062, .004), (.050, .028), (0, .036), (-.050, .028), (-.062, .004), (-.052, -.024)], "cloth", thick=.010)

    def facet(self, corners, colour, thick=.004):
        v = [np.array(p) for p in corners]
        n = unit(np.cross(v[1] - v[0], v[2] - v[0]))
        n = n if np.dot(n, sum(v) / 3 - (0, -.03, 1.59)) >= 0 else -n
        self.f.add(v, [(0, 1, 2)], colour, HEAD, [n], [n] * 3)
        self.f.add([p - n * thick for p in v], [(0, 1, 2)], "lining", HEAD, [-n], [-n] * 3)

    def seam(self, a, b, r, colour="glow"):
        along = unit(b - a)
        out = unit((a + b) / 2 - (0, -.02, 1.59))
        side = unit(np.cross(along, out))
        out = np.cross(side, along)
        v, f = tube([(a, side * r, out * r * .7), ((a + b) / 2, side * r * 1.1, out * r * .7), (b, side * r * .6, out * r * .5)], 4, closed=True)
        self.f.add(v, f, colour, HEAD)

    # ---------------------------------------------------------------- Learned Shell: the jaws of something that dug
    def shell_mask(self):
        eyes = [q for s in (1, -1) for q in [(c, [(s * (52 / 800 + x), y) for x, y in p]) for c, p in half_eye(0, .185 / 4, .0125, .0095, .25)]]
        self.half([(0, .335), (14, .300), (30, .262), (56, .285), (86, .37), (104, .42)], [(0, .02), (28, .03), (58, .06), (86, .15), (104, .24)], "cloth", .011, .012, eyes, .010)
        flat = lambda rows: [(a / 800, z / 4) for a, z in rows]
        line = flat([(0, .185), (24, .165), (44, .105), (40, .0), (22, -.075), (0, -.095)])
        line = line + [(-x, y) for x, y in line[::-1] if x > 1e-6]
        teeth = [("lid", stroke([(x, .128 / 4 + .001), (x * 1.05, -.035 / 4)], lambda t: .0045)) for x in (-.034, -.017, 0, .017, .034)]
        self.fabric([("edge", line), ("cloth light", inset(line, .009)), *teeth], lambda u, v: skin_at(u * 800, v * 4, .026), HEAD, .012, "under", ahead, (.016, .03), near=.003, egg=.5)
        # two jaws that close in front of it
        for points, wide in (([(.072, -.050, 1.582), (.122, -.135, 1.560), (.020, -.268, 1.508)], .036), ([(.060, -.060, 1.548), (.084, -.115, 1.516), (.018, -.186, 1.474)], .024)):
            self.spike(points, wide, "edge" if wide > .03 else "edge shade", HEAD, (1, -1), wide * .8, lambda p: np.array((1.0, -.2, .5)), (0, .22, .5, .78, 1), root=.8, peak=.45)
        # shells that lie back along the cheeks
        for tip, wide, colour in (((.158, .150, 1.782), .030, "cloth light"), ((.176, .160, 1.706), .032, "cloth"), ((.158, .142, 1.632), .028, "cloth light")):
            a, b = np.array((.092, -.020, 1.620 + (tip[2] - 1.706) * .25)), np.array(tip)
            along = unit(b - a)
            side = unit(np.cross(along, (1.0, -.35, 0)))
            out = np.cross(side, along) * (1 if np.cross(side, along)[0] > 0 else -1)
            long_ = np.linalg.norm(b - a)
            line = [(-wide * .5, 0), (wide * .5, 0), (wide, long_ * .45), (wide * .55, long_ * .80), (0, long_), (-wide * .55, long_ * .72), (-wide, long_ * .42)]
            self.fabric([("edge", line), (colour, inset(line, .007))], lambda u, v, a=a, side=side, along=along, out=out: a + along * v + side * u - out * 6.0 * u * u + out * .020 * math.sin(math.pi * v / .2), HEAD, .009, "cloth shade", lambda p: np.array((p[0] / abs(p[0]), -.3, 0)), (.025, .05), (1, -1), near=.004)
        self.cord_round(.66, "under light", .0075, .03, .016)
        self.brow([(0, -.034), (.040, -.024), (.064, .008), (.044, .030), (0, .040), (-.044, .030), (-.064, .008), (-.040, -.024)], "cloth light", off=.036, thick=.016)
        # a crest of two blades, as on the helmet of a lord, but these have grown
        def blade(u, v):
            return np.array((u, -.140 + .30 * (v - .02) + .5 * max(u - .03, 0) ** 1.2, 1.742 + v))
        line = [(.008, .004), (.044, .006), (.092, .040), (.128, .088), (.146, .150), (.148, .205), (.122, .162), (.088, .112), (.050, .070), (.012, .046)]
        self.fabric([("edge", line), ("cloth", inset(line, .0075))], blade, HEAD, .010, "cloth shade", lambda p: np.array((0, -1.0, 0)), (.02, .02), (1, -1), near=.004, egg=.2)
