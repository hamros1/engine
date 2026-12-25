"""Blender 4.5, offline. See assets/CREDITS.md for the recipe and inputs."""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

source, recipe, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
ours = Path(__file__).resolve().parent / "bodies"
fps = 30
skeletons = {}      # of the meshes with clips of their own, by output


def original(name):
    """What we made ourselves lies beside its scripts, everything else in the folder of downloads."""
    return str(ours / name if (ours / name).exists() else source / name)


def check_joints(item, joints):
    """joints: name, parent and rest pose of each. Clips fit only a body with exactly the same ones."""
    where = f'{item["output"]} cannot take the clips of {item["clipsOf"]}: '
    if item.get("clips"):
        raise ValueError(where + "it has clips of its own")
    if item["clipsOf"] not in skeletons:
        raise ValueError(where + "no earlier mesh of that name has clips of its own")
    others = skeletons[item["clipsOf"]]
    if len(joints) != len(others):
        raise ValueError(where + f"it has {len(joints)} joints and not {len(others)}")
    for (name, parent, rest), (other, its_parent, its_rest) in zip(joints, others):
        if (name, parent) != (other, its_parent):
            raise ValueError(where + f"the joint {name} under {parent} stands where {other} under {its_parent} should")
        if any(abs(a - b) > 0.001 for row, its_row in zip(rest, its_rest) for a, b in zip(row, its_row)):
            raise ValueError(where + f"the joint {name} rests in another place or turned another way")


def skin_weights(mesh, vertex, indices):
    if not indices:
        return [0] * 8
    groups = sorted(((g.weight, indices[mesh.vertex_groups[g.group].name])
                     for g in vertex.groups if g.weight > 0), reverse=True)
    if not 1 <= len(groups) <= 4:
        raise ValueError("expected one to four joints per vertex")
    groups += [(0, 0)] * (4 - len(groups))
    total = sum(w for w, _ in groups)
    weights = [round(w * 255 / total) for w, _ in groups]
    weights[0] += 255 - sum(weights)
    return [i for _, i in groups] + weights


def load_actions(path):
    before = set(bpy.data.actions)
    objects = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=original(path))
    rig = next(o for o in bpy.data.objects if o not in objects and o.type == 'ARMATURE')
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    return rig, {a.name: a for a in bpy.data.actions if a not in before}


def retarget(donor, bones, mapping, reflected):
    # The source and destination bind in a T pose, facing -Y. Transfer the change
    # in absolute orientation, keeping the destination's bone lengths and pivots.
    mirror = Matrix.Diagonal((-1, 1, 1)) if reflected else Matrix.Identity(3)
    turns = {}
    for bone in bones:
        parent = turns[bone.parent.name] if bone.parent else Matrix.Identity(3)
        if bone.name in mapping:
            other = donor.pose.bones[mapping[bone.name]]
            rotation = (other.matrix @ other.bone.matrix_local.inverted()).to_quaternion()
            turns[bone.name] = mirror @ rotation.to_matrix() @ mirror
        else:
            turns[bone.name] = parent
        yield parent.transposed() @ turns[bone.name]


def convert(item):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = fps
    bpy.ops.import_scene.gltf(filepath=original(item["file"]))
    mesh = scene.objects[item["mesh"]]
    rig = mesh.find_armature()
    # -Y forward in Blender. The character is in metres. Prop modules have a declared grid size.
    basis = Matrix.Scale(item["yards"], 4) @ Matrix.Rotation(math.pi / 2, 4, 'Z')
    place = basis @ mesh.matrix_world
    normals = place.to_3x3().inverted().transposed()
    bones = list(rig.data.bones) if rig else []
    indices = {b.name: i for i, b in enumerate(bones)}
    actions = item.get("clips", [])
    data = bytearray(b"MSH5")

    def put(fmt, *values):
        data.extend(struct.pack("<" + fmt, *values))

    mesh.data.calc_loop_triangles()
    # As glTF has them, each corner has one normal and one colour, whose fourth part is a half if it shines by itself. They may be drawn by hand, so none is worked out here.
    corners = {loop.vertex_index: loop.index for loop in mesh.data.loops}
    paint = mesh.data.color_attributes.active_color
    # What can be dyed says so in the first word of its colour's name, and its area is the fifth part: see ColourArea in assets/cooked.d.
    on = {i: p.material_index for p in mesh.data.polygons for i in p.loop_indices}
    areas = [("own", "cloth", "edge").index(name) if name in ("cloth", "edge") else 0 for name in (s.name.split(".")[0].split(" ")[0] for s in mesh.material_slots)] or [0]
    painted = [bytes(round(c * 255) for c in paint.data[corners[v.index]].color_srgb) + bytes([areas[on[corners[v.index]]]]) for v in mesh.data.vertices] if paint else []
    colours = list(dict.fromkeys(painted))
    put("IIHH", len(mesh.data.vertices), len(mesh.data.loop_triangles) * 3, len(bones), len(actions))
    for vertex in mesh.data.vertices:
        put("6f8B", *(place @ vertex.co), *(normals @ mesh.data.corner_normals[corners[vertex.index]].vector).normalized(),
            *skin_weights(mesh, vertex, indices))
    for tri in mesh.data.loop_triangles:
        put("3I", *tri.vertices)
    # 0 of them: the whole mesh has the colour of its row
    put("H", len(colours))
    data.extend(b"".join(c[:4] for c in colours))
    data.extend(c[4] for c in colours)
    data.extend(colours.index(c) for c in painted)

    if rig:
        rest = [basis @ rig.matrix_world @ b.matrix_local for b in bones]
        joints = [(b.name, b.parent.name if b.parent else None, r) for b, r in zip(bones, rest)]
        if "clipsOf" in item:
            check_joints(item, joints)
        elif actions:
            skeletons[item["output"]] = joints
        for i, bone in enumerate(bones):
            parent = indices[bone.parent.name] if bone.parent else -1
            if parent >= i:
                raise ValueError("parents must precede children")
            put("h3fB", parent, *rest[i].translation, item["roles"].get(bone.name, 0))

    points = item.get("attachments", [])
    put("H", len(points))
    for point, bone, position in points:
        put("IH3f", point, indices[bone], *(basis @ Vector(position)))
    shared = item.get("clipsOf", "").encode()
    put(f"B{len(shared)}s", len(shared), shared)

    if rig:
        sources = {}
        if rig.animation_data:
            for track in rig.animation_data.nla_tracks:
                track.mute = True
            sources[item["file"]] = rig, dict(bpy.data.actions.items())
        for clip in actions:
            path = clip.get("file", item["file"])
            if path not in sources:
                sources[path] = load_actions(path)
            donor, library = sources[path]
            action = library[clip["action"]]
            donor.animation_data.action = action
            donor.animation_data.action_slot = action.slots[0]
            mapping = clip.get("roles")
            if mapping:
                # The bind poses face -Y. Exchanging sides in the correspondence
                # reflects the pose across the body's sagittal plane.
                flipped = sum(rig.data.bones[n].head_local.x * donor.data.bones[m].head_local.x
                              for n, m in mapping.items()) < 0
                axes = basis.to_quaternion().to_matrix()
            start, end = clip.get("frames") or map(round, action.frame_range)
            frames = range(start, end + 1)
            if clip.get("reverse"):
                frames = frames[::-1]
            markers = clip.get("markers", [])
            put("HHHH", clip["id"], item["blendMs"], len(frames), len(markers))
            for name, at in markers:
                encoded = name.encode()
                put(f"B{len(encoded)}sI", len(encoded), encoded, round(1000 * at / fps))
            for tick, frame in enumerate(frames):
                scene.frame_set(frame)
                put("I", round(1000 * tick / fps))
                if mapping:
                    for turn in retarget(donor, bones, mapping, flipped):
                        q = (axes @ turn @ axes.transposed()).to_quaternion()
                        put("7f", 0, 0, 0, q.x, q.y, q.z, q.w)
                    continue
                skin = [basis @ donor.matrix_world @ donor.pose.bones[b.name].matrix @ rest[i].inverted()
                        for i, b in enumerate(bones)]
                for i, bone in enumerate(bones):
                    # bodypose composes parent skin * T(pivot + move) * R * T(-pivot).
                    delta = skin[indices[bone.parent.name]].inverted() @ skin[i] if bone.parent else skin[i]
                    if any(abs(x - 1) > 0.0001 for x in delta.to_scale()):
                        raise ValueError("only rigid joints supported")
                    pivot = rest[i].translation
                    q = delta.to_quaternion()
                    put("7f", *(delta @ pivot - pivot), q.x, q.y, q.z, q.w)
    (output / item["output"]).write_bytes(data)


entries = json.loads(recipe.read_text())
for entry in entries:
    if "clipsOf" in entry:      # the same joints, so they do and carry the same
        giver = next(e for e in entries if e["output"] == entry["clipsOf"])
        entry = {"roles": giver["roles"], "attachments": giver["attachments"], **entry}
    convert(entry)
