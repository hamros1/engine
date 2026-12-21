# Step 4b · A match without an installed game

How the free body and court are imported, and the measurements behind them. In use as the content set `free`: rows in `data/free`, the recipe in `data/free/import.json`, the importer `apps/cook/import_scene.py`.
The class of the original trial is gone. See [how to play](../STATUS.md#how-to-play), [sources and licences](step-4b-assets.md) and [credits and commands](../../assets/CREDITS.md).

Blender reads the glTF offline, and `import_scene.py` writes our mesh format, which `assets/cooked.d` checks and reads. No Blender, glTF or Python at play time. The server sees separately authored
solids, water and markers, never the meshes.

## Import and measurements

- **Axes and units.** The source faces Blender −Y. A turn of 90 degrees about Z makes that +X. Divide body metres by 0.9144 for yards.
- **Pose.** Use the same world basis on bind and posed joints. Multiply the pose by the inverse bind, remove the parent's skin transform, and express the result about the bind pivot for `bodypose.toMatrices`.
- **Skin.** Rigid joints, up to four influences for each vertex, sampled at 30 Hz with the action slot selected and NLA tracks muted. 8,546 vertices and 13,743 triangles. The GLB's extra sphere is left out.
- **Court.** One yard for each module unit. The tile top is 0.05 above its origin, and the placement puts it at zero. The long walls cover 44 yards, the ends 34 including both corners.
  The four columns block a circle of 3 yards, measured at the base, so the narrower shafts leave a small margin. One flat ground, no slopes or water.

**Foot speeds**, from the left ball joint near contact, in yards. They drive playback only:

| Clip | Frames | Forward position | Speed |
|---|---|---|---:|
| Walk | 6 and 20 | +0.241, −0.259 | 1.07 yd/s |
| Jog | 2 and 4 | +0.253, −0.177 | 6.45 yd/s |
| Sprint | | +0.148, −0.501 | 9.74 yd/s |

The 90 ms blend, clip roles and step markers are our choices. Turning uses idle, backpedal the reversed walk, stun a held hit. Strafing turns the hips.

## Not checked

How these stand-ins look in motion, and a human's judgement of the sounds.
