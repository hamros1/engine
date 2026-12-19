"""Blender 4.5, offline. See assets/CREDITS.md for the recipe and inputs."""
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

source, recipe, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
fps = 30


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


def convert(item):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = fps
    bpy.ops.import_scene.gltf(filepath=str(source / item["file"]))
    mesh = scene.objects[item["mesh"]]
    rig = mesh.find_armature()
    # -Y forward in Blender. The character is in metres. Prop modules have a declared grid size.
    basis = Matrix.Scale(item["yards"], 4) @ Matrix.Rotation(math.pi / 2, 4, 'Z')
    place = basis @ mesh.matrix_world
    normals = place.to_3x3().inverted().transposed()
    bones = list(rig.data.bones) if rig else []
    indices = {b.name: i for i, b in enumerate(bones)}
    actions = item.get("clips", [])
    data = bytearray(b"MSH1")

    def put(fmt, *values):
        data.extend(struct.pack("<" + fmt, *values))

    mesh.data.calc_loop_triangles()
    put("IIHH", len(mesh.data.vertices), len(mesh.data.loop_triangles) * 3, len(bones), len(actions))
    for vertex in mesh.data.vertices:
        put("6f8B", *(place @ vertex.co), *(normals @ vertex.normal).normalized(),
            *skin_weights(mesh, vertex, indices))
    for tri in mesh.data.loop_triangles:
        put("3I", *tri.vertices)

    if rig:
        rest = [basis @ rig.matrix_world @ b.matrix_local for b in bones]
        for i, bone in enumerate(bones):
            parent = indices[bone.parent.name] if bone.parent else -1
            if parent >= i:
                raise ValueError("parents must precede children")
            put("h3fB", parent, *rest[i].translation, item["roles"].get(bone.name, 0))
        for track in rig.animation_data.nla_tracks:
            track.mute = True
        for clip in actions:
            action = bpy.data.actions[clip["action"]]
            rig.animation_data.action = action
            rig.animation_data.action_slot = action.slots[0]
            start, end = map(round, action.frame_range)
            frames = range(start, end + 1)
            if clip.get("reverse"):
                frames = frames[::-1]
            steps = clip.get("steps", [])
            put("HHHH", clip["id"], item["blendMs"], len(frames), len(steps))
            for step in steps:
                put("I", round(1000 * step / fps))
            for tick, frame in enumerate(frames):
                scene.frame_set(frame)
                put("I", round(1000 * tick / fps))
                skin = [basis @ rig.matrix_world @ rig.pose.bones[b.name].matrix @ rest[i].inverted()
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


for entry in json.loads(recipe.read_text()):
    convert(entry)
