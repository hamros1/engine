"""Pictures of the character in the look of the game: two hard tones and an ink line. Not needed to build it."""
import math
import os

import bpy
import numpy as np
from mathutils import Vector

INK, PAPER = (.004, .003, .008, 1), (.62, .60, .72, 1)
SHADE = (.36, .30, .56)                 # what is left of a colour in shadow
SUN = (-.55, .62, .62)                  # seen from the camera: right, up, to the viewer
LIGHTS = []


def toon(name, colour):
    m = bpy.data.materials.new("toon " + name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    nodes.clear()
    g, d, s = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeVectorMath"), nodes.new("ShaderNodeMath")
    sun, mix, e, o = nodes.new("ShaderNodeCombineXYZ"), nodes.new("ShaderNodeMix"), nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
    d.operation, s.operation, mix.data_type = "DOT_PRODUCT", "GREATER_THAN", "RGBA"
    s.inputs[1].default_value = .17
    LIGHTS.append(sun)
    links.new(g.outputs["Normal"], d.inputs[0])
    links.new(sun.outputs[0], d.inputs[1])
    links.new(d.outputs["Value"], s.inputs[0])
    links.new(s.outputs[0], mix.inputs[0])
    mix.inputs[6].default_value = (*(c * k for c, k in zip(colour, SHADE)), 1)
    mix.inputs[7].default_value = colour
    links.new(mix.outputs[2], e.inputs[0])
    links.new(e.outputs[0], o.inputs[0])
    return m


def ink():
    m = bpy.data.materials.new("ink")
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    nodes.clear()
    g, t, e = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeBsdfTransparent"), nodes.new("ShaderNodeEmission")
    x, o = nodes.new("ShaderNodeMixShader"), nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = INK
    links.new(g.outputs["Backfacing"], x.inputs[0])
    links.new(t.outputs[0], x.inputs[1])
    links.new(e.outputs[0], x.inputs[2])
    links.new(x.outputs[0], o.inputs[0])
    return m


def aim(cam, az, target, height, lift):
    dist = 12
    a = math.radians(az)
    to = np.array((math.sin(a), -math.cos(a), lift))
    cam.location = Vector(np.array(target) + to / np.linalg.norm(to) * dist)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle_y = 2 * math.atan(height / 2 / dist)
    l = SUN[0] * np.array((math.cos(a), math.sin(a), 0)) + SUN[1] * np.array((0, 0, 1)) + SUN[2] * np.array((math.sin(a), -math.cos(a), 0))
    l /= np.linalg.norm(l)
    for sun in LIGHTS:
        for i in range(3):
            sun.inputs[i].default_value = l[i]


# name, library (0 or 1), clip, frame, camera angle, height of the picture, its middle
CLIPS = [("idle", 0, "Idle_Loop", 1), ("run1", 0, "Sprint_Loop", 2), ("run2", 0, "Sprint_Loop", 7), ("run3", 0, "Sprint_Loop", 12), ("swing1", 1, "Sword_Regular_A", 5),
         ("swing2", 1, "Sword_Regular_A", 9), ("chop", 0, "Sword_Attack", 13), ("hit", 0, "Hit_Chest", 6), ("jump1", 0, "Jump_Start", 8), ("jump2", 0, "Jump_Loop", 5),
         ("crouch", 0, "Crouch_Idle_Loop", 1), ("scratch", 1, "Zombie_Scratch", 17)]


def take(rig, body, v, n, colours, folder, more, only):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_adaptive_sampling, scene.cycles.use_denoising = 24, False, False
    scene.cycles.max_bounces, scene.cycles.transparent_max_bounces = 0, 64
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("paper")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = PAPER
    cam = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    for slot in body.material_slots:
        slot.material = toon(slot.material.name, colours[slot.material.name])
    hull = body.copy()
    hull.data = body.data.copy()
    scene.collection.objects.link(hull)
    for i, p in enumerate(hull.data.vertices):
        p.co = Vector(np.array(v[i]) + n[i] * (.0011 if p.co.z > 1.60 and p.co.y < -.05 else .0021))
    hull.data.materials.clear()
    hull.data.materials.append(ink())
    libraries = [dict(bpy.data.actions.items())]
    if more:
        known, objects = set(bpy.data.actions), set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=more)
        libraries.append({a.name.split(".")[0]: a for a in bpy.data.actions if a not in known})
        for o in [o for o in bpy.data.objects if o not in objects]:
            bpy.data.objects.remove(o)
    wanted = only.split(",") if only else None

    def shoot(name, az, height, z, w=800, h=1000, at=(0, 0), lift=0.0):
        if wanted and not any(name.startswith(x) for x in wanted):
            return
        aim(cam, az, (*at, z), height, lift=lift)
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)
    for name, az in (("front", 0), ("quarter", 38), ("side", 90), ("back", 180), ("behind", 142), ("far", -42)):
        shoot("bind_" + name, az, 2.05, .95, 1100)
        shoot("head_" + name, az, .62, 1.66, 1000)
    for name, library, clip, frame in CLIPS:
        if library >= len(libraries):
            continue
        action = libraries[library][clip]
        rig.animation_data.action = action
        rig.animation_data.action_slot = action.slots[0]
        scene.frame_set(frame)
        middle = rig.matrix_world @ rig.pose.bones["pelvis"].head
        for view, az in (("a", 38), ("b", 150)):
            shoot("clip_" + name + "_" + view, az, 2.15, middle.z + .03, at=(middle.x, middle.y))
