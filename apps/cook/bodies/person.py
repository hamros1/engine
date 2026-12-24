"""What the script of every body does with its figure: the skeleton, the colours, the file, and pictures to look at it."""
import sys

import bpy

from head import add_head


def linear(code):
    """With a star behind it the colour shines by itself: no shadow falls on it. In the file its last part is then a half. With a plus only half of the shadow does, and it is three quarters."""
    c = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return (*(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c), {"*": .5, "+": .75}.get(code[6:], 1))


def option(name):
    args = sys.argv[sys.argv.index("--") + 1:]
    return args[args.index(name) + 1] if name in args else None


def assemble(body, parts, hair, style, features, after=(), **face):
    """The parts in turn, the hair, the head under it, and what comes after; prints the triangles of each. features and face: as in add_head."""
    def locks():
        style(hair)

    def head():
        add_head(body.f, hair.skull, hair.shadows, features, **face)
    for part in (*parts, locks, head, *after):
        before = len(body.f.f)
        part()
        print("PART", part.__name__, sum(len(f) - 2 for f, _ in body.f.f[before:]))
    return body.f


def make(name, colours, character):
    """colours: names to codes, as light falls on them. character: gives the finished Figure."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=option("--skeleton"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in [o for o in bpy.data.objects if o != rig]:
        bpy.data.objects.remove(o)
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    figure = character()
    materials = {}
    for colour, code in colours.items():
        m = materials[colour] = bpy.data.materials.new(colour)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = linear(code)
    light = {k: linear(c) for k, c in colours.items()}
    body, v, f, n = figure.build(name, rig, materials, light)
    print("TRIS", sum(len(q) - 2 for q, _ in f), "CORNERS", len(v), "TALL", v[:, 2].max(), v[:, 2].min(), flush=True)
    if option("--glb"):
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        rig.select_set(True)
        bpy.ops.export_scene.gltf(filepath=option("--glb"), use_selection=True, export_vertex_color="ACTIVE", export_animations=False, export_yup=True)
    if option("--pictures"):
        import pictures
        pictures.take(rig, body, v, n, light, option("--pictures"), option("--more"), option("--only"))
    if option("--blend"):
        bpy.ops.wm.save_as_mainfile(filepath=option("--blend"), compress=True)
