"""The living weapon (melee), ours, modelled wholly by these scripts: no picture, no model of others but the skeleton it moves with.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P apps/cook/bodies/living_weapon.py -- \
        --skeleton local/import/UAL1_Standard.glb --glb apps/cook/bodies/living_weapon.glb

To look at it: --pictures DIR [--more local/import/UAL2_Standard.glb] [--only NAME,...] [--style long]"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import figure as figures
import head as heads
from hair import STYLES, Hair
from kit import Figure

COLOURS = {     # as light falls on them. The shadow is the renderer's
    "skin": "FFE3D2", "skin shade": "D59DB0", "skin line": "7A3B4C", "line": "120C1C", "white": "FFFFFF", "white shade": "BDB0D6", "brow": "2A1230",
    "iris dark": "1C2A12", "iris": "93BF2A", "iris light": "E6F27A", "hair": "632C55", "hair dark": "2A1230", "hair light": "E0455F",
    "suit": "3A3150", "trousers": "575C7C", "strap": "8C4A46", "boot": "332B47", "glove": "3A3150", "cloth": "5A1830",
    "flesh": "9A1C30", "flesh light": "E0455F", "flesh dark": "5E162C",
    "outfit": "E0E6C7"}
HEAD_SIZE, HEAD_AT = .268, (0, -.014, 1.560)


def linear(code):
    c = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return (*(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c), 1)


def character(style):
    figure = Figure()
    body = figures.Body(figure)
    for part in (body.trunk, body.arms, body.legs, body.hands, body.boots, body.clothes, body.growths, body.neck):
        before = len(figure.f)
        part()
        print("PART", part.__name__, sum(len(f) - 2 for f, _ in figure.f[before:]))
    put = lambda p: np.array(p, float) * HEAD_SIZE + HEAD_AT
    held = {"Head": 1}
    skull = heads.Skull()
    make, band = STYLES[style]
    hair = Hair(figure, skull, put, held, band)
    before = len(figure.f)
    make(hair)
    print("PART hair", sum(len(f) - 2 for f, _ in figure.f[before:]))
    before = len(figure.f)
    heads.add_head(figure, skull, heads.EYE, hair.shadows, put, held, style != "long")
    print("PART head", sum(len(f) - 2 for f, _ in figure.f[before:]))
    return figure


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=opt("--skeleton"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in [o for o in bpy.data.objects if o != rig]:
        bpy.data.objects.remove(o)
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    figure = character(opt("--style", "wild"))
    materials = {}
    for name, code in COLOURS.items():
        m = materials[name] = bpy.data.materials.new(name)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = linear(code)
    body, v, f, n = figure.build("living_weapon", rig, materials, {k: linear(c) for k, c in COLOURS.items()})
    print("TRIS", sum(len(q) - 2 for q, _ in f), "CORNERS", len(v), "TALL", v[:, 2].max(), v[:, 2].min(), flush=True)
    if "--glb" in args:
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        rig.select_set(True)
        bpy.ops.export_scene.gltf(filepath=opt("--glb"), use_selection=True, export_vertex_color="ACTIVE", export_animations=False, export_yup=True)
    if "--pictures" in args:
        import pictures
        pictures.take(rig, body, v, f, n, {k: linear(c) for k, c in COLOURS.items()}, opt("--pictures"), opt("--more"), opt("--only"))
    if "--blend" in args:
        bpy.ops.wm.save_as_mainfile(filepath=opt("--blend"), compress=True)


main()
