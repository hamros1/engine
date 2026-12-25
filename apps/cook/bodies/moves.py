"""How a clip of our own is posed: joints of the common skeleton from a few numbers, and the feet by where they stand.
Metres and degrees. Of a place: forwards, to the left, up. Of a turn: yaw to the left, pitch forwards, roll to the left."""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

FPS = 30
YARDS = 1.0936132983377078
AHEAD, LEFT, UP = np.array((0, -1, 0.)), np.array((1, 0, 0.)), np.array((0, 0, 1.))


def place(p):
    return AHEAD * p[0] + LEFT * p[1] + UP * p[2]


def about(axis, degrees):
    return np.array(Matrix.Rotation(math.radians(degrees), 3, axis))


def turn(yaw=0, pitch=0, roll=0):
    return about(UP, yaw) @ about(LEFT, pitch) @ about((0, 1, 0), roll)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def frame(along, hinge):
    along = unit(along)
    hinge = unit(hinge - along * np.dot(hinge, along))
    return np.array((along, hinge, np.cross(along, hinge))).T


def ease(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def keyed(rows):
    """A smooth line through (when, value) that never goes beyond its rows."""
    def at(x):
        for (a, v), (b, w) in zip(rows, rows[1:]):
            if x <= b:
                return v + (w - v) * ease(a, b, x)
        return rows[-1][1]
    return at


def blend(a, b, share):
    """Between two poses, number by number."""
    if isinstance(a, dict):
        return {k: blend(a[k], b[k], share) for k in a}
    if isinstance(a, (tuple, list)):
        return tuple(blend(x, y, share) for x, y in zip(a, b))
    return a + (b - a) * share


class Skeleton:
    def __init__(self, path):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        bpy.ops.import_scene.gltf(filepath=path)
        self.rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        for o in [o for o in bpy.data.objects if o != self.rig]:
            bpy.data.objects.remove(o)
        self.rig.animation_data_clear()
        for action in list(bpy.data.actions):
            bpy.data.actions.remove(action)
        self.bones = [b.name for b in self.rig.data.bones]
        self.parent = {b.name: b.parent.name if b.parent else None for b in self.rig.data.bones}
        self.pivot = {b.name: np.array(b.head_local) for b in self.rig.data.bones}
        self.rest = {b.name: b.matrix_local.copy() for b in self.rig.data.bones}
        self.short = 0

    def posed(self, pose):
        """The turn and the place of each joint. pose: hips, hip, back, head, and for "l" and "r" arm, leg."""
        turns, at = {}, {}

        def set_(name, rotation, where=None):
            up = self.parent[name]
            turns[name] = rotation
            at[name] = where if where is not None else at[up] + turns[up] @ (self.pivot[name] - self.pivot[up]) if up else self.pivot[name]
        set_("root", np.eye(3))
        set_("pelvis", turn(*pose["hip"]), self.pivot["pelvis"] + place(pose["hips"]))
        hip, back = np.array(pose["hip"], float), np.array(pose["back"], float)
        for name, share in (("spine_01", .3), ("spine_02", .65), ("spine_03", 1)):      # back: how the chest stands in the world
            set_(name, turn(*(hip + (back - hip) * share)))
        head = np.array(pose["head"], float)
        set_("neck_01", turn(*(back + (head - back) * .45)))
        set_("Head", turn(*head))
        for side, s in (("_l", 1), ("_r", -1)):
            self.arm(pose["arm" + side], side, s, turns, set_)
            self.leg(pose["leg" + side], side, s, turns, at, set_)
        for name in self.bones:         # what nobody moves goes along
            if name not in turns:
                set_(name, turns[self.parent[name]])
        return turns, at

    def arm(self, arm, side, s, turns, set_):
        """swing: how far the upper arm is before the body, out: how far beside it, bend: of the elbow, inwards: of the forearm, lift: of the shoulder, roll: of the fist, fist: how closed."""
        chest = turns["spine_03"]
        set_("clavicle" + side, chest @ about((0, 1, 0), -s * arm["lift"]) @ about(UP, -s * arm.get("reach", 0)))
        a, b = math.radians(arm["swing"]), math.radians(arm["out"])
        mirrored = lambda f, o, u: AHEAD * f + LEFT * o * s + UP * u
        upper = mirrored(math.sin(a) * math.cos(b), math.sin(b), -math.cos(a) * math.cos(b))
        i = math.radians(arm["inwards"])
        ahead = mirrored(math.cos(a) * math.cos(i), -math.sin(i), math.sin(a) * math.cos(i))
        ahead = unit(ahead - upper * np.dot(ahead, upper))
        e = math.radians(arm["bend"])
        fore = upper * math.cos(e) + ahead * math.sin(e)
        rest = frame(LEFT * s, np.cross(LEFT * s, AHEAD))
        hinge = np.cross(upper, ahead)
        set_("upperarm" + side, chest @ frame(upper, hinge) @ rest.T)
        low = frame(fore, hinge) @ rest.T
        set_("lowerarm" + side, chest @ low @ about(LEFT, arm["roll"] * .5))
        hand = chest @ low @ about(LEFT, arm["roll"]) @ about((0, 1, 0), s * arm["wrist"])
        set_("hand" + side, hand)
        for finger in ("index", "middle", "ring", "pinky"):
            for k in (1, 2, 3):
                set_(f"{finger}_0{k}{side}", hand @ about((0, 1, 0), s * arm["fist"] * (85, 175, 235)[k - 1]))
        for k in (1, 2, 3):
            set_(f"thumb_0{k}{side}", hand @ about(UP, s * arm["fist"] * (10, 45, 80)[k - 1]) @ about((0, 1, 0), s * arm["fist"] * 40))

    def leg(self, leg, side, s, turns, at, set_):
        """ball: where the ball of the foot is, yaw and heel: how the foot is turned and how far its heel is up, knee: how far the knee points outwards, toe: 1 if the toes lie flat."""
        foot = turn(s * leg["yaw"], leg["heel"])
        ankle = place((leg["ball"][0], s * leg["ball"][1], leg["ball"][2])) + foot @ (self.pivot["foot" + side] - self.pivot["ball" + side])
        up = self.parent["thigh" + side]
        hip = at[up] + turns[up] @ (self.pivot["thigh" + side] - self.pivot[up])
        thigh, shin = self.pivot["calf" + side] - self.pivot["thigh" + side], self.pivot["foot" + side] - self.pivot["calf" + side]
        a, b = np.linalg.norm(thigh), np.linalg.norm(shin)
        line = ankle - hip
        far = np.linalg.norm(line)
        if leg["ball"][2] < .05:        # one in the air may stay behind
            self.short = max(self.short, far - (a + b))
        far = min(far, (a + b) * .9995)
        pole = turn(s * leg["knee"]) @ AHEAD
        hinge = unit(np.cross(pole, line))
        out = unit(np.cross(unit(line), hinge)) * -1
        out = out if np.dot(out, pole) > 0 else -out
        k = (a * a - b * b + far * far) / (2 * far)
        knee = hip + unit(line) * k + out * math.sqrt(max(a * a - k * k, 0))
        set_("thigh" + side, frame(knee - hip, hinge) @ frame(thigh, LEFT).T)
        set_("calf" + side, frame(ankle - knee, hinge) @ frame(shin, LEFT).T)
        set_("foot" + side, foot)
        set_("ball" + side, turn(s * leg["yaw"], leg["heel"] * (1 - leg["toe"])))

    def clip(self, name, frames, pose):
        """pose: from the share of the clip that is over to a pose. frames: how many thirtieths it takes."""
        action = bpy.data.actions.new(name)
        self.rig.animation_data_create().action = action
        self.short = 0
        for bone in self.rig.pose.bones:
            bone.rotation_mode = "QUATERNION"
        last = {}
        for f in range(frames + 1):
            turns, at = self.posed(pose(f / frames))
            made = {n: Matrix.Translation(at[n]) @ Matrix(turns[n].tolist()).to_4x4() @ Matrix.Translation(-self.pivot[n]) @ self.rest[n] for n in self.bones}
            for n in self.bones:
                bone, up = self.rig.pose.bones[n], self.parent[n]
                rest = self.rest[up].inverted() @ self.rest[n] if up else self.rest[n]
                basis = rest.inverted() @ (made[up].inverted() @ made[n] if up else made[n])
                q = basis.to_quaternion()
                if n in last and q.dot(last[n]) < 0:
                    q.negate()
                last[n] = q
                bone.rotation_quaternion, bone.location = q, basis.to_translation()
                bone.keyframe_insert("rotation_quaternion", frame=f)
                if n == "pelvis":
                    bone.keyframe_insert("location", frame=f)
        print("CLIP", name, frames, "a leg is short of its foot by %.3f m" % max(self.short, 0), flush=True)

    def save(self, path):
        """With one triangle that nobody sees, since the importer wants a mesh."""
        mesh = bpy.data.meshes.new("moves")
        mesh.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
        body = bpy.data.objects.new("moves", mesh)
        bpy.context.scene.collection.objects.link(body)
        body.vertex_groups.new(name="root").add([0, 1, 2], 1, "REPLACE")
        body.parent = self.rig
        body.modifiers.new("Armature", "ARMATURE").object = self.rig
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        self.rig.select_set(True)
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_yup=True, export_animations=True, export_animation_mode="ACTIONS",
                                  export_force_sampling=False, export_optimize_animation_size=True, export_anim_single_armature=True)


class Stride:
    """Going on two feet. While a foot is down it moves straight back at one speed, so it stands still on the ground whenever the clip runs at the speed of the way.
    frames: of a whole round. down: the share of it that a foot stands. reach: the metres that it goes meanwhile. front: where it comes down."""
    def __init__(self, frames, down, reach, front, wide, lift, kick, backwards=False):
        self.frames, self.down, self.reach, self.front, self.wide, self.lift, self.backwards = frames, down, reach, front, wide, lift, backwards
        off = down * .52                # the heel stays down for the first half: heavy
        self.heel = keyed([(0, 0), (off, 0), (down, kick), (down + (1 - down) * .22, kick * 1.15), (down + (1 - down) * .62, 6), (1 - (1 - down) * .12, -9), (1, 0)])

    def speed(self):
        return self.reach * YARDS / (self.down * self.frames / FPS)

    def foot(self, u):
        u %= 1
        if self.backwards:              # the same round, played from its end
            u = 1 - u if u else 0
        rate, back = self.reach / self.down, self.front - self.reach
        if u <= self.down:
            return dict(ball=(self.front - rate * u, self.wide, .0152), yaw=8, heel=self.heel(u), knee=8, toe=1)
        t = (u - self.down) / (1 - self.down)
        slope = -rate * (1 - self.down)
        x = ((1 + 2 * t) * (1 - t) ** 2 * back + t * (1 - t) ** 2 * slope + t * t * (3 - 2 * t) * self.front + t * t * (t - 1) * slope)
        z = .0152 + self.lift * math.sin(math.pi * t ** .95)       # still high just before it comes down, since the way between two keys dips
        return dict(ball=(x, self.wide * (1 - .25 * math.sin(math.pi * t)), z), yaw=8, heel=self.heel(u), knee=6, toe=1 - ease(0, .12, t) * (1 - ease(.9, 1, t)))

    def middle(self):
        """The moment at which the left foot is under the body."""
        return self.front / self.reach * self.down


def option(name):
    args = sys.argv[sys.argv.index("--") + 1:]
    return args[args.index(name) + 1]
