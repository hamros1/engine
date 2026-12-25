"""The four pieces of clothing that Narai's forms give, on the skeleton of every body: --piece says which of them. Agreed to by the user on 24 December 2026 from pictures. Metres."""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True

from figure import ARM, LEG, TRUNK, spine
from kit import curve, smooth, tube, unit
from narai_parts import Demon
from narai_tools import UP, from_axis, inset, mirrored, open_eye, shut_eye
from person import make, option

COLOURS = {
    "plate": "30224C", "plate light": "4A3470", "under": "1B1129", "lace": "B01830", "bone": "F2E7CF*", "bone shade": "B79E92", "hollow": "7A3A4C", "tooth": "FFF8E6", "slit": "C4122C", "line": "0E0814",
    "flesh": "B3202F", "flesh dark": "64102A", "maw": "2A0716", "ember": "FF4A1C*", "burn": "FFD24A*", "brass": "C9963C", "cord": "D8C9A4", "paper": "FBF6EA*", "cloth": "241A3A", "cloth light": "34265A"}


def coat_weights(p):
    """A coat to the calves: above the hips it goes with the back. Below the knee it goes with the calf, so that a heel thrown up behind takes the cloth along."""
    if p[2] > 1.0:
        return spine(p[2])
    leg, low = smooth(1.02, .82, p[2]) * .97, smooth(.74, .60, p[2])
    thigh, calf = smooth(-.12, .12, p[0]), smooth(-.075, .075, p[0])
    return {"pelvis": 1 - leg, "thigh_l": leg * (1 - low) * thigh, "calf_l": leg * low * calf, "thigh_r": leg * (1 - low) * (1 - thigh), "calf_r": leg * low * (1 - calf)}


class Clothes(Demon):
    size, at = .268, (0, -.022, 1.556)

    def lined(self, shapes, base, weights, thick, inner, out, step, sides=(1, -1), egg=0.0):
        """Cloth that bends: its other side is cut like this one and moves with it corner by corner, so that neither comes through the other."""
        made, keep = [], self.both
        self.both = lambda *a: made.append(a)
        self.slab(shapes, base, weights, thick, None, out, step, sides, egg=egg)
        self.both = keep
        v, faces, paint, held, look, group, sides, normals = made[0]
        m = len(v) // 2
        outer = [k for k, f in enumerate(faces) if max(f) < m]
        faces = faces + [tuple(i + 2 * m for i in faces[k]) for k in outer]
        look = look + [-look[k] for k in outer]
        joints = [held(p) if callable(held) else held for p in v[:m]]
        self.both(v + v[m:], faces, paint + [inner] * len(outer), joints * 3, look, group, sides, normals + [-n for n in normals[:m]])

    def undercoat(self):
        """The body is not drawn under what is worn on it, so the plates bring the cloth between them."""
        size = curve([(z, w + .012, front + .014, back + .014, y) for z, w, front, back, y in TRUNK])
        self.skin([], "under", size=size)
        cuff = .748
        rows = [(x, *(self.arm_size(x) + .010 + .008 * smooth(.45, .70, x))) for x in (.168, .192, .218, .25, .30, .36, .415, .444, .466, .488, .52, .58, .65, .70, cuff)]
        self.sleeve(rows + [(cuff - .004, .026, .024)], ["under"] * 14 + ["lace", "under"], size=size, outer=15)

    # ---------------------------------------------------------------- a rope around the neck with folded paper, and two teeth
    def shrine_collar(self):
        for low, high, r0, r1 in ((1.505, 1.592, .080, .128), (1.482, 1.545, .100, .160)):
            def base(u, v, low=low, high=high, r0=r0, r1=r1):
                a, t = math.pi - u / .10, (v - low) / (high - low)
                r = r0 + (r1 - r0) * t
                return np.array((r * math.sin(a) * 1.08, .032 - r * .95 * math.cos(a), v + .016 * math.cos(u / .10)))
            w = .10 * 2.35
            line = [(-w, low), (w, low), (w * 1.02, high - .02), (w * .55, high), (-w * .55, high), (-w * 1.02, high - .02)]
            self.slab(self.edged(line, .008), base, {"spine_03": .8, "neck_01": .2}, .008, "lace", from_axis, (.045, .035), (1,))
        rope = lambda a: np.array((.140 * math.sin(a), .018 - .128 * math.cos(a), 1.468 + .030 * math.cos(a) * (-1 if math.cos(a) > 0 else -.6)))
        for turn in (0, math.pi):                   # two strands wound around each other
            rows = []
            for i in range(73):
                a = 2 * math.pi * i / 72
                p, out = rope(a), unit((math.sin(a), -math.cos(a), 0))
                q = p + (out * math.cos(9 * a + turn) + UP * math.sin(9 * a + turn)) * .012
                rows.append((q, out * .0145, UP * .0145))
            v, f = tube(rows, 7)
            self.f.add(v, f, "cord", {"spine_03": 1}, lambda p: p - rope(math.atan2(p[0], -(p[1] - .018))))
        for a in (-.62, 0, .62):                    # paper folded as at a shrine
            p = rope(a) + unit((math.sin(a), -math.cos(a), 0)) * .034 - UP * .012
            across = np.array((math.cos(a), math.sin(a), 0))
            # three leaves, each hanging from half of the one above it
            line = [(-.020, 0), (.012, 0), (.012, -.038), (.026, -.038), (.026, -.088), (.012, -.088), (.012, -.142), (-.020, -.130), (-.020, -.088), (-.006, -.088), (-.006, -.038), (-.020, -.038)]
            self.slab([("paper", line)], lambda u, v, p=p, across=across: p + across * u + UP * v, {"spine_03": 1}, .004, "bone shade",
                      lambda q, a=a: np.array((math.sin(a), -math.cos(a), 0)), (.02, .02), (1,), .003)
        for a in (.31, .95):
            p = rope(a) + unit((math.sin(a), -math.cos(a), 0)) * .014
            self.spike([p, p + (0, -.012, -.035), p + (0, -.004, -.075)], .013, "tooth", {"spine_03": 1}, (1, -1), out=np.array((0, -1.0, 0)), steps=(0, .5, 1))

    # ---------------------------------------------------------------- his armour, cut down to a person
    def shed_shell(self):
        self.undercoat()
        base = lambda u, z: self.on_trunk(math.degrees(u / .13), z, .040)
        line = mirrored([(0, 1.425), (.085, 1.455), (.165, 1.420), (.185, 1.320), (.150, 1.225), (.080, 1.195), (0, 1.130)])
        shapes = self.edged(line, .010) + open_eye(0, 1.318, .062, .028)
        for s in (1, -1):
            shapes += shut_eye(s * .100, 1.400, .030, s * .25) + shut_eye(s * .118, 1.292, .030, s * .25)
        self.slab(shapes, base, lambda p: spine(max(p[2], 1.25)), .016, None, from_axis, (.04, .04), (1,))
        back = lambda u, z: self.on_trunk(180 + math.degrees(u / .13), z, .040)
        for k, (top, low, w) in enumerate(((1.440, 1.320, .150), (1.335, 1.225, .140), (1.240, 1.130, .125))):
            line = mirrored([(0, top), (w, top - .01), (w * .96, low + .03), (0, low - .012)])
            self.slab(self.edged(line, .009, "plate" if k % 2 == 0 else "plate light") + (shut_eye(0, (top + low) / 2, .045) if k == 0 else []), back, lambda p: spine(p[2]), .014 + .004 * (2 - k), None, from_axis, (.04, .04), (1,))
        eye, shut = open_eye(.075, .185, .044, .021, .25), shut_eye(.06, .285, .026, 0)
        self.lames([(.090, .245, .096, .150, 1.440, .12), (.185, .315, .088, .122, 1.436, .45), (.265, .375, .074, .100, 1.438, .85)], (1, -1), .010, (eye, shut), edges=("bone", "lace", "bone"), half=1.7)
        self.spike([(.175, .055, 1.560), (.215, .060, 1.630), (.255, .070, 1.700)], .018, "bone", {"clavicle_l": .85, "upperarm_l": .15}, (1,))
        for z, r, c in ((1.030, .015, "lace"), (1.004, .012, "bone")):
            rows = []
            for i in range(25):
                p = self.on_trunk(15 * i, z)
                rows.append((p + unit(from_axis(p)) * .026, unit(from_axis(p)) * r, UP * r))
            v, f = tube(rows, 6)
            self.f.add(v, f, c, spine(z), lambda p: p - self.on_trunk(math.degrees(math.atan2(p[0], -(p[1] - .01))), z))
        mark = shut_eye(0, .235, .028)
        for angle, wide, long_, torn, sides, m in ((38, .050, .27, 0, (1,), mark), (38, .050, .27, .035, (-1,), ()), (92, .056, .27, .05, (1, -1), ()), (145, .054, .32, .03, (1, -1), ())):
            self.panel(angle, wide, 1.000, long_, 3, .075, sides, torn=torn, marks=m, lift=.026)
        self.cloth([(-.040, 0), (.040, 0), (.046, .42), (.026, .36), (.010, .48), (-.012, .39), (-.028, .46), (-.044, .34)], True, .010)

    # ---------------------------------------------------------------- a long coat, whose eyes open one after the other
    def living_coat(self):
        long_, top = 1.06, 1.475

        def cloak(more):
            def base(u, v):
                t = max(v, 0) / long_
                z = top - v
                p = self.on_trunk(180 + math.degrees(u / .16), min(max(z, .93), 1.45), .030 + more)
                out = unit((p[0], p[1] - .02, 0))
                fold = .016 * math.sin(u / .16 * 7) * smooth(.35, 1, t)
                behind = .052 * smooth(0, .10, v) * smooth(-.1, .6, math.cos(u / .16))      # over the jackets that a body has on its back
                return np.array((p[0], p[1], z)) + out * (.20 * smooth(.30, 1.1, t) + fold + behind)
            return base
        w = .16 * 1.80
        hem = [(w * 1.02 * (1 - 2 * i / 12), long_ + (.060 if i % 2 else -.045) * (1 if i % 3 else .6)) for i in range(13)]
        line = [(-w * .84, 0), (w * .84, 0), (w, .16), (w * 1.02, .5)] + hem + [(-w * 1.02, .5), (-w, .16)]
        shapes = [("lace", line), ("cloth", inset(line, .014))]
        for i, (x, y, a) in enumerate(((0, .22, .070), (.105, .36, .050), (-.105, .36, .050), (0, .50, .058), (.145, .62, .046), (-.145, .62, .046), (.055, .76, .042), (-.055, .76, .042))):
            shapes += open_eye(x, y, a, a * .46, 0, "flesh dark") if i < 3 else [(("bone shade" if c == "slit" else c), p) for c, p in shut_eye(x, y, a, math.pi, .10, 3)]
        self.lined(shapes, cloak(0), coat_weights, .010, "flesh dark", lambda p: np.array((p[0], p[1] - .02, 0)), (.05, .07), (1,), .006)
        # the two edges in front
        for s in (1, -1):
            def front(u, v, s=s):
                z = top - v
                p = self.on_trunk(s * (52 + 95 * u / .30), min(max(z, .93), 1.45), .036)
                out = unit((p[0], p[1] - .02, 0))
                return np.array((p[0], p[1], z)) + out * (.10 * smooth(.35, 1.0, max(v, 0) / long_))
            edge = [(-.085, .03), (.075, 0), (.100, .30), (.105, .84), (.040, .92), (.000, .80), (-.045, .90), (-.060, .50), (-.030, .28)]
            self.lined([("lace", edge), ("cloth light", inset(edge, .012))], front, coat_weights, .009, "flesh dark", lambda p: np.array((p[0], p[1] - .02, 0)), (.04, .06), (1,), .005)
        # a high collar with teeth, open in front

        def neck(u, v):
            a, t = math.pi - u / .10, (v - 1.455) / .175
            r = .098 + .070 * t
            return np.array((r * math.sin(a) * 1.12, .030 + .040 * t - r * .98 * math.cos(a), v + .022 * math.cos(u / .10)))
        w = .10 * 2.15
        line = [(-w, 1.455), (w, 1.455), (w * 1.05, 1.590), (w * .6, 1.630), (-w * .6, 1.630), (-w * 1.05, 1.590)]
        self.lined([("lace", line), ("cloth", inset(line, .010))], neck, {"spine_03": .85, "neck_01": .15}, .009, "lace", from_axis, (.04, .04), (1,))
        for u in (.03, .09, .15, .20):
            a = neck(u, 1.612 - (.022 if u > .16 else 0))
            self.spike([a, a + unit(from_axis(a)) * .016 + UP * .026, a + unit(from_axis(a)) * .010 + UP * .056], .013, "tooth", {"spine_03": .85, "neck_01": .15}, (1, -1), out=from_axis(a), steps=(0, .5, 1))
        self.lames([(.085, .235, .088, .122, 1.440, .15), (.180, .300, .082, .102, 1.437, .5)], (1, -1), .010, edges=("lace", "lace"), half=1.6)

    # ---------------------------------------------------------------- his mask, in the size of a face
    def horned_mask(self):
        self.whole_mask()
        self.jaws()
        self.horns(.62)
        rows = []
        for i in range(25):                         # the cord that holds it
            a = 2 * math.pi * i / 24
            rows.append(((.108 * math.sin(a), .022 - .124 * math.cos(a), 1.675 + .010 * math.cos(a)), np.array((math.sin(a), -math.cos(a), 0)) * .006, UP * .009))
        v, f = tube(rows, 6)
        self.f.add(v, f, "lace", {"Head": 1}, lambda p: p - np.array((.108 * unit(p - (0, .022, p[2]))[0], .022 + .124 * unit(p - (0, .022, p[2]))[1], 1.675)))


PIECES = {"shrine_collar": Clothes.shrine_collar, "shed_shell": Clothes.shed_shell, "coat_that_learned": Clothes.living_coat, "horned_mask": Clothes.horned_mask}


def character():
    body = Clothes(TRUNK, LEG, ARM)
    PIECES[option("--piece")](body)
    return body.f


if __name__ == "__main__":
    make(option("--piece"), COLOURS, character)
