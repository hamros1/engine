# Audit 9: rendering and world file formats

What it answers: how the 3.3.5a client builds a picture, which files it reads, byte by byte, and what one arena costs.
**Used today:** `formats` reads the parts of these files that a still, dry outdoor scene and its bodies need, and `render` draws Nagrand Arena with humans in armour, sky, fog, ground circles and spell effects (9b). **Not built:** shadows, water, particles, interiors with portals, light by place, loading in the background.
Which of it our game uses is in [LOOK.md](../../LOOK.md) and [ARCHITECTURE.md](../../ARCHITECTURE.md).

**Sources.** The client decompilation (`WC/` = `WoW/Source/WorldClient/`, `M2/` = `Engine/Source/Model2/`, `CC/` = `WoW/Common/ComponentCore/`, `Unit_C.cpp` is in `WoW/Source/Object/ObjectClient/`), the DBC files, and real files from the developer's client.
**Measured** = counted or drawn from real files. **Guess** = not confirmed. Everything else was read in the decompilation. Sections 8, 10 and 11, a port plan and settled questions, were removed.

## 1. Budget: what one arena costs (measured)

| | Nagrand Arena (map 559) | Blade's Edge Arena (562) |
|---|---:|---:|
| Map folder | `PVPZone05` | `bladesedgearena` |
| Tiles / chunks | 9 / 2,304 | 9 / 2,304 |
| Terrain triangles, whole map | 585,696 | 585,440 |
| Chunks with no texture layer | 1,679 | 1,706 |
| Terrain within 150 yd of the arena | 65 chunks, 12,512 triangles, 183 layers | 64 chunks, 12,000 triangles, 238 layers |
| Arena building (WMO) | 8,217 triangles, 12 batches, 1 group | 7,719 triangles, 18 batches, 1 group |
| Other WMO | none | rock bridge, 1,426 triangles, 3 batches |
| Doodads (M2 props), whole map | 35, 3,774 triangles, 44 batches | 530, 98,428 triangles, 573 batches |
| Doodads within 150 yd | the same | 107, 18,904 triangles, 150 batches |
| Different models / their batches | 12 / 14 | 29 / 45 |
| Particle emitters on the props | 18 | 22 |
| Textures | 32, **1.22 MB** compressed | 66, **2.24 MB** compressed |
| The same textures as RGBA8 | 7.6 MB | 15.1 MB |
| Building triangles that block movement | 4,117, of which 3,853 invisible | 3,544, of which 3,022 invisible; bridge 1,426 |
| Prop collision triangles, whole map | 170 | 87,178, nearly all in distant rocks |

Neither building has portals, lights or liquid. All texture sizes include mip levels.

**Human male** (`character/human/male/humanmale.m2`, measured): 5,264 vertices, 6,356 triangles, 61 sections and 61 batches in the file,
138 bones, 39 attachment points, 156 sequences, 12 collision triangles, 3 skin files for hardware with 64, 53 or 21 bones per draw.
One character shows only **11 sections, 1,110 triangles, 979 vertices** (without robe, cape or shaped gloves and boots). They use two
textures, skin and hair, so two draws are enough. The one-handed sword tested has 44 triangles and 3 batches.

**Draw calls** for Nagrand with ten armed characters, everything visible:

| | Draws |
|---|---:|
| As the files are cut: 65 chunks + 12 + 44 + 10 × (11 + 3) | about 260 |
| Merged by material, props instanced, terrain textures in one array: 1 + 12 + 14 + 10 × (2 + 3) | about 77 |
| Shadow pass on top of the second row | about 40 (estimate) |

About 36,000 triangles are in view. **No level of detail, occlusion or streaming is needed for an arena.** A shadow map of 2048² at 32 bit would take 16 MB. A composed character skin,
512² with mips, is 0.17 MB as BC1 or 1.33 MB as RGBA8. Alpha maps as RGBA8, 64² per chunk: 1 MB near the arena, 9.7 MB for the whole map.

## 2. Coordinates, units, winding

| | Rule | Checked |
|---|---|---|
| Unit | 1 = one yard, in every file | Human collision box is 2.03 high |
| World axes | Right-handed, z up, +x north, +y west. The same as our `game` | |
| Model axes | Faces +x, left is +y, z up | Right-hand attachment is at y = −0.48 |
| Map size | Half the map is 17,066.6667; a tile 533.3333; a chunk 33.3333; a cell 4.1666667 | All arena tiles |
| Tile file `map_X_Y.adt` | Corner is x = (32 − Y) × 533.3333, y = (32 − X) × 533.3333. **The letters are swapped** against world axes | 25_23 gives 4800, 3733.33 |
| ADT placement (a, b, c) | world = (17066.6667 − c, 17066.6667 − a, b) | 3 WMOs: transformed box equals the stored box to 0.00 |
| ADT rotation in degrees (rx, ry, rz) | T · Rz(ry + 180°) · Ry(rx) · Rx(rz) · scale, column vectors (`WC/Map.cpp:2589-2800`) | The same test |
| `Light.dbc` positions and radii | As placement, but divide by 36 first (inches). No 17,066 offset on dungeon maps (`WoW/Source/DB/DBClient/Lights.cpp:74-96`) | Code only |
| Fog distance, float band 0 | Divide by 36 (`Lights.cpp:123-140`) | 18,000 gives 500 yd |
| Front face | Counter-clockwise seen from outside, in terrain, WMO and M2 | Agrees with stored normals: terrain 36 of 36, WMO 98.5–99.9 %, human 98.5 % |
| Texture origin | u right, v down, first row on top. Upload rows as stored; do not flip | Picture |

So importers need **no axis conversion**, only the placement formulas, and triangles keep their file order. The client's own view space is left-handed with +z forward (`Engine/Source/Gxu/Gxu.cpp:331`); we do not copy that.

## 3. The formats we must read

All are little-endian. Chunked files (WDT, ADT, WMO) repeat: 4-byte tag stored **reversed** (`REVM` = MVER), u32 size, data.
The client trusts offsets and counts; ours are checked against the file.

### 3.1 DBC

Header 20 bytes: `WDBC`, u32 rows, u32 columns, u32 row size, u32 string block size. Then the rows, then the strings. In the tables used here
each column is 4 bytes: integer, float, or an offset into the strings. The file holds no names or types; the importer must.

### 3.2 BLP2 (textures)

| Offset | Field |
|---:|---|
| 0 | `BLP2`; u32 version = 1 |
| 8 | u8 encoding: 1 palette, 2 DXT, 3 raw BGRA |
| 9 | u8 alpha bits: 0, 1, 4, 8 |
| 10 | u8 DXT kind: 0 DXT1, 1 DXT3, 7 DXT5 |
| 11 | u8 has mips |
| 12 | u32 width, u32 height |
| 20 | 16 × u32 mip offset, then 16 × u32 mip size; 0 = absent |
| 148 | 256 × BGRA palette (its alpha byte is unused) |

- DXT1, DXT3 and DXT5 are OpenGL's BC1, BC2 and BC3 blocks, byte for byte. Copy them; do not decompress.
- Palette: one index byte per pixel, then the alpha plane: 8 bits, 4 bits (low half first) or 1 bit (lowest first) per pixel.
- Measured: world and hair textures are DXT. **Character skins, faces and armour pieces are palettized**, because the client mixes them on the CPU.

### 3.3 WDT (map index)

`MPHD` 32 bytes: u32 flags: 1 the map is one WMO without terrain, 2 vertex colours, **4 alpha maps are 8-bit**, 8 doodads sorted by size.
`MAIN`: 64 × 64 entries of 8 bytes at index Y × 64 + X; bit 0 of the first u32 = the tile exists. A map with flag 1 has its `MWMO` and one
`MODF` here. Measured: Nagrand and Blade's Edge have flags 0; Dalaran and Orgrimmar arenas 0xE, with flat empty terrain and one WMO.

### 3.4 ADT (one tile)

`MVER`, then `MHDR`: u32 flags, then u32 offsets **from the start of the MHDR data** to MCIN, MTEX, MMDX, MMID, MWMO, MWID, MDDF, MODF,
MFBO, MH2O, MTXF (0 = absent).

| Chunk | Contents |
|---|---|
| MCIN | 256 × {u32 offset in the file, u32 size, flags, unused} → the MCNK chunks |
| MTEX | Texture names, zero-ended, in order |
| MMDX + MMID | M2 names; MMID gives the offset of name *n* |
| MWMO + MWID | The same for WMO names |
| MDDF, 36 bytes | u32 name, u32 unique id, float3 position, float3 rotation, u16 scale / 1024, u16 flags |
| MODF, 64 bytes | u32 name, u32 unique id, float3 position, float3 rotation, float6 box, u16 flags, u16 doodad set, u16 name set, u16 unused |

A prop or building that crosses a border is listed in several tiles. **Load each unique id once per map.** M2 names often end in `.mdx`;
the file is `.m2`.

**MCNK**, one chunk. After its tag and size comes a 128-byte header. Field offsets below count from the header; the offsets stored in it count
from the tag:

| At | Field |
|---:|---|
| 0x00 | flags: 1 has shadow, 0x8000 alpha maps use all 64 columns |
| 0x04, 0x08 | index x (grows to −y), index y (grows to −x) |
| 0x0C, 0x10 | number of layers, number of doodad references |
| 0x14 … 0x24 | offsets of MCVT, MCNR, MCLY, MCRF, MCAL |
| 0x28, 0x2C, 0x30 | size of MCAL, offset of MCSH, its size |
| 0x34, 0x38 | area id, number of WMO references |
| 0x3C | u16 holes |
| 0x60, 0x64 | offset and size of old liquid (MCLQ) |
| 0x68 | float3: the corner with the highest x and y, and the base height |

- **Heights, MCVT:** 145 floats added to the base height. Row *r* has 9 corners, then 8 cell centres: corner (r, k) is number 17r + k, centre
  (r, k) is 17r + 9 + k. Position: x = corner.x − r × 4.16667, y = corner.y − k × 4.16667; centres half a cell further.
- **Normals, MCNR:** 145 × 3 signed bytes / 127, in order x, y, z. *Measured:* this order beats every other by a factor of ten. The stated
  size is 435, but 13 more bytes follow. Go by offsets, never by walking the chunk.
- **Triangles:** four per cell round the centre: (C, TL, BL), (C, TR, TL), (C, BR, TR), (C, BL, BR); T is the smaller row, L the smaller column.
- **Holes:** bit (r/2) × 4 + (k/2) removes a block of 2 × 2 cells, 16 triangles. Buildings stand in them.
- **Layers, MCLY,** 16 bytes: u32 texture, u32 flags (0x100 has an alpha map, 0x200 it is packed), u32 offset in MCAL, u32 ground effect.
  At most four; layer 0 has no alpha map.
- **Texture coordinates** are not stored: one repeat per cell, u along columns, v along rows. *Guess from the picture.*
- **Alpha, MCAL,** 64 × 64, row by row. Three forms: 2,048 bytes of 4 bits, low half first (WDT flag 4 clear); 4,096 bytes; or packed. Packed:
  byte *n*; if its top bit is set, repeat the next byte (n & 127) times, otherwise copy the next n bytes, until 4,096 are out. *Measured:* 3,352
  packed maps from Northrend all end exactly at 4,096 and no run crosses a row; edges of neighbouring chunks match in this orientation and
  not in the other. Without flag 0x8000 the last row and column are copied from the one before (`WC/MapRenderChunk.cpp:862-1600`).
- **Blend:** start with layer 0, then mix in layers 1 to 3 in order, each by its own alpha.
- **Shadow, MCSH:** 64 × 64 bits, baked sun shadows of buildings. The arenas have none.

### 3.5 WMO (buildings)

Root file, the chunks that matter:

| Chunk | Contents |
|---|---|
| MOHD | u32 textures, groups, portals, lights, doodad names, doodads, doodad sets; BGRA ambient; u32 id; float6 box; u16 flags |
| MOTX | Texture names; materials point to byte offsets |
| MOMT, 64 bytes | u32 flags (1 unlit, 2 no fog, 4 two-sided, 0x10 glows at night, 0x40/0x80 clamp u/v), u32 shader 0–6, u32 blend (0 opaque, 1 alpha test, 2 and up blended), u32 first texture at +0x0C, second at +0x18 |
| MODS, 32 bytes | 20 characters name, u32 first doodad, u32 count, unused. **Set 0 always shows**, plus the set chosen in MODF |
| MODN, MODD (40 bytes) | Names; u32 (low 24 bits name offset), float3 position, quaternion x y z w, float scale, BGRA light. World = WMO matrix × this |
| MOPV, MOPT, MOPR | Portals: corner points, planes, and which group is behind which side |
| MOLT, MFOG, MOSB | Lights, fog volumes, its own sky model |

Group files `name_000.wmo` …: `MVER`, then `MOGP` with a 68-byte header (flags at +8, portal range at +0x24, three u16 batch counts at
+0x28: transparent, interior, exterior), then inside it:

| Chunk | Contents |
|---|---|
| MOPY | Per triangle: u8 flags, u8 material (255 = invisible, collision only) |
| MOVI, MOVT, MONR, MOTV | u16 indices; float3 positions; float3 normals; float2 texture coordinates |
| MOBA, 24 bytes | int16 × 6 box, u32 first index, u16 index count, u16 first and last vertex, u8 flags, u8 material: one draw each |
| MOBN, MOBR | Collision tree: 16-byte nodes, and the triangle lists of the leaves |
| MOCV | Baked light per vertex (group flag 4) |
| MLIQ | Water inside (group flag 0x1000) |

**Which triangles block movement:** flag 0x08, or flag 0x20 without 0x04 (`WC/MapObj.cpp:3388-3410`). Most drawn triangles of both arenas are
marked 0x04, which means *detail, walk through it*, and hidden simple shapes replace them. Using the visible mesh as collision would be wrong.

### 3.6 M2 and skin (models)

Header `MD20`, version 264. Lists are {u32 count, u32 offset in the file}:

| Offset | List | Element |
|---:|---|---|
| 0x1C, 0x2C | Sequences, bones | [Audit 7](audit-7-animation.md) |
| 0x3C | Vertices | 48 bytes: float3 position, 4 × u8 weight (sum 255), 4 × u8 bone, float3 normal, 2 × float2 uv |
| 0x44 | Number of skin files (a count only) | |
| 0x48, 0x58, 0x60 | Colours, transparency, texture movement | Animated tracks |
| 0x50 | Textures | u32 type, u32 flags (1 wrap u, 2 wrap v), name as a list |
| 0x70 | Materials | u16 flags, u16 blend |
| 0x80 | Texture lookup | u16 |
| 0xA0, 0xBC | Boxes for drawing; for collision | float6 + float radius |
| 0xD8, 0xE0 | Collision indices, points | u16, float3 |
| 0xF0 | Attachments | 40 bytes: u32 id, u16 bone, u16, float3 position, track |
| 0x108, 0x120, 0x128 | Lights, ribbons, particles | [Audit 11](audit-11-feel.md) |

Texture type 0 uses the name; the game fills in every other type: **1 body skin, 2 cape or weapon texture, 6 hair, 8 extra skin, 11–13 creature skins**.

`name00.skin`: `SKIN`, then lists: u16 vertex numbers, u16 triangle indices **into that list**, bone sets, sections, batches.

| Record | Fields |
|---|---|
| Section, 48 bytes | u16 id (0 = always, otherwise group × 100 + choice), u16 level, u16 first vertex, count, first index, count, bone count, first bone, …; centre and radius for sorting |
| Batch, 24 bytes | u8 flags, i8 priority, u16 shader, **section** (+4), again, colour, **material** (+10), layer, texture count, **texture lookup** (+16), uv lookup, weight lookup, movement lookup |

Vertices use bone numbers of the whole skeleton, so with all bones in a buffer we ignore the bone sets and the other skin files.

| Blend | Meaning | Source, destination factor (`CGxDeviceOpenGl.cpp:89-92`) |
|---:|---|---|
| 0 | Opaque | one, zero |
| 1 | Alpha test at 224/255 | one, zero |
| 2 | Alpha | src alpha, 1 − src alpha |
| 3 | Add, ignoring alpha | one, one |
| 4 | Add | src alpha, one |
| 5 | Multiply | dst colour, zero |
| 6 | Multiply × 2 | dst colour, src colour |

Material flags: 1 unlit, 2 no fog, 4 two-sided, 8 no depth test, 0x10 no depth write.

## 4. Character composition

**Which sections show** (`CC/CharacterComponent.cpp:3425`, defaults `WoW/Source/Glue/ComponentData.cpp:5`). Hide everything, show section 0, then one per group:

| Group | Default | Chosen by |
|---|---:|---|
| Hair 1–99 | 1 (bald) | `CharHairGeosets`: race, sex, style → section |
| Beard 1xx, sideburns 2xx, moustache 3xx | 101, 201, 301 | `CharacterFacialHairStyles`: columns 3, 5, 4 (from 0) + 100, 200, 300 |
| Gloves 4xx, boots 5xx | 401, 501 | Item geoset 0, + 401 or + 501 |
| Ears 7xx | 702; some helms switch to 701 | Helm |
| Sleeves 8xx | 801 | Chest geoset 0 if the gloves have no shape of their own; else the shirt's |
| Legs 9xx | 901 | Trousers geoset 1 |
| Chest 10xx, trousers 11xx, tabard 12xx | 1001, 1101, 1201 | Shirt geoset 1 (no robe, no tabard); trousers geoset 0 (no robe; up to 2 only without a tabard, above 2 also hides 13xx); tabard geoset 0 (no robe or skirt) |
| Robe 13xx | 1301 | Chest geoset 2, else trousers geoset 2: hides all boots 5xx, 902–999, 11xx |
| Cape 15xx, belt 18xx | 1501, 1801 | Cape and belt geoset 0 |
| Eye glow 17xx | 1701; 1703 for death knights | Class |

Item geosets 0–2 are columns 7–9 of `ItemDisplayInfo`. Many defaults do not exist in the file (for the human 601, 801, 901, 1001, 1101, 1201
and others); that is normal.

**The body texture** is one 512 × 512 image. Regions as x, y, width, height (`CharacterComponent.cpp:171`):

| Left half | | Right half | |
|---|---|---|---|
| Upper arm | 0, 0, 256, 128 | Upper torso | 256, 0, 256, 128 |
| Lower arm | 0, 128, 256, 128 | Lower torso | 256, 128, 256, 64 |
| Hand | 0, 256, 256, 64 | Upper leg | 256, 192, 256, 128 |
| Upper face | 0, 320, 256, 64 | Lower leg | 256, 320, 256, 128 |
| Lower face | 0, 384, 256, 128 | Foot | 256, 448, 256, 64 |

1. Base: `CharSections` (columns: id, race, sex, kind, 3 textures, flags, variation, colour), kind 0 = skin colour.
2. Face: kind 1 (lower, upper), then beard, kind 2 (lower, upper), then scalp, kind 3 textures 2 and 3. Texture 1 of kind 3 is the hair, M2 type 6.
3. Underwear, kind 4: texture 1 on the upper leg if trousers and chest leave it bare, texture 2 on the upper torso if shirt and chest do.
4. Armour: `ItemDisplayInfo` columns 15–22: upper arm, lower arm, hand, upper torso, lower torso, upper leg, lower leg, foot. File
   `Item/TextureComponents/{Part}Texture/{name}_U.blp`; if that is missing, `_M` or `_F`. Pieces are often smaller than their region: scale up.
5. Each piece has a layer in its region (table at `CharacterComponent.cpp:53`, exceptions at `:4324`), 0 next to the skin. One layer holds one piece:

| Region | Layers |
|---|---|
| Upper arm | 0 shirt, 1 chest |
| Lower arm | 0 shirt, 1 chest, 2 bracers, 3 gloves, 5 chest with geoset 0, 6 gloves with geoset 0 |
| Hand, foot | 0 gloves; 0 boots |
| Upper torso | 0 shirt, 1 chest, 4 tabard |
| Lower torso | 0 shirt, 1 chest, 4 tabard, 5 belt |
| Upper leg | 0 trousers, 1 chest, 2 belt |
| Lower leg | 0 trousers, 1 chest, 2 boots, 3 boots with geoset 0, 4 chest or trousers with geoset 2 (trousers 3 if the chest has it too) |

   A chest piece with flag 4 in `ItemDisplayInfo` column 10 hides the trousers, their shapes and the belt on the upper leg, and the underwear shows
   (`:3425`, `:4850-4910`). Wide sleeves (801 + chest geoset 0) need gloves without a shape of their own.
6. A helm hides by `HelmetGeosetVisData`, named in columns 13 (male) and 14 (female) of the item: columns 1–7 are masks of races (bit = race
   number) for hair, beard, sideburns, moustache, ears, jewellery and eyes. What is hidden gets its plain section: 1, 101, 201, 301, 701, 1601, 1701 (`:3843`).

**Attached models** (`CharacterComponent.cpp:460-531, 2125`): folder `Item/ObjectComponents/` + `Weapon`, `Shield`, `Shoulder` or `Head`, model in columns
1–2, texture in 3–4 (type 2). Helms add `_` + race prefix + sex letter. Points: 1 right hand, 2 left hand, 0 shield, 11 helm; shoulders 6 (left, first
model and texture) and 5 (right, second; `:4049`); sheathed 26/27, back 30/31, hip 32/33, shield 28. World matrix = body × bone × move to the point. A weapon in the
hand also closes the fingers with a separate pose. A cape is a texture on section 15xx. Creatures: `CreatureDisplayInfo` names the model row and up to
three textures, types 11–13, in the folder of the model (`:5395`).

## 5. How a frame is drawn

`CGWorldFrame::OnWorldRender` (`WoW/Source/Ui/WorldFrame.cpp:1668-1810`) and `CWorldScene::Render` (`WC/CWorldSceneRender.cpp:71`):

1. Find what is visible; animate models on two threads; find shadow casters; set light and fog.
2. Terrain, then buildings, then the distant horizon (WDL), then **the sky last among these**, so hidden sky costs nothing.
3. Ground marks: selection circles, blob shadows, footprints.
4. Opaque and alpha-tested models; grass.
5. If the camera is above water: transparent models below the surface, water, weather, transparent models above it. Below water, the reverse.
6. Spell visuals, trajectories, world text, glares, chat bubbles; full-screen glow; then the interface.

**Transparent sorting** (`M2/M2Scene.cpp:1263`): per batch, far to near, then the batch's priority, then layer. Particles and ribbons are in the
same list. A fading model is first written to depth only, so its far side does not shine through. Opaque batches are sorted by state.

**Culling.** Frustum boxes; 64 lists by distance, 33 yd each (`WC/World.cpp:1871`); a software horizon buffer for hills
(`WC/CWorldOcclusion.cpp`). Inside a building the client walks from the camera's group through portals and shrinks the screen rectangle at each
(`WC/MapObj.cpp:1166`). Props fade at 30, 100, 200 and 750 yd by size, up to 1, 4, 15 and 100 yd (`WC/WorldScene.cpp:25-37`). View
distance is 350 by default, at most 791, or 1,583 in the expansions.

**Light.** `Light.dbc` has a default row per map and local spheres blended by distance. Each points to a set (clear, underwater, storm …) of 18 colour
curves and 6 number curves over the day, 2,880 half minutes: sun, ambient, sky bands, fog colour, clouds, water; fog end and start. Rows are found by
arithmetic: set × 18 − 17 + band, set × 6 − 5 + band. *Measured:* **both arenas have no row and fall back to light 1.** At noon that is an
orange sun (ff8800), blue-grey ambient (68829a) and fog from 125 to 500 yd. Models get sun, ambient and up to 4 point lights. Interiors
use baked vertex colours instead of the sun.

**Fog** goes by distance, on everything not marked otherwise, in a colour that belongs to the sky bands, so the world fades into the sky. It also
hides the edge of the loaded terrain.

**Shadows** (`Engine/Source/ShaderEffect/ShadowCache.cpp:20-35, 863`): baked terrain bits plus six quality levels: none, two with characters only, two with
everything, and cascades of 40, 160 and 640 yd. Maps are 1024² or 2048². The default is the lowest, with a round blob under each unit.

**Liquid.** Old MCLQ (81 heights per chunk) or MH2O: 256 × {offset, layers, offset of attributes}; each layer: u16 type, u16 vertex format, float lowest and
highest, u8 x, y, width, height, offset of the tile mask, offset of vertices. No vertices means flat; no mask means all tiles. *Measured* on seven
Northrend tiles: 687 of 1,092 layers had no vertices; 7 of 120 height lists left the stated range, so clamp them.

**Things drawn on the ground.** The client collects the triangles of terrain, WMO and near props inside a box and draws them again with the circle
texture projected from above, depth-biased, fading with height (`WC/shadow.cpp:480-728`). The circle is additive, coloured by reaction, with the unit's
selection radius (`Unit_C.cpp:23180`). It rebuilds the triangles every frame.

**Names.** Plates are ordinary interface frames placed at the projected point 0.67 yd above the name position (`Unit_C.cpp:20035`), sorted by
distance from the screen centre and pushed apart unless overlap is allowed. **They show up to 41 yd (`:156`) except in arenas, where there is no
limit (`:20417`).** Names without plates are text drawn in the world.

**Model extras.** Bones can face the camera, wholly or round one axis (bone flags 8, 16, 32, 64; `M2/M2Model.cpp:5424`). Texture movement rotates and
scales round (0.5, 0.5), and shifts (`:4445`).

**Streaming.** One disk thread reads whole files by priority. Finished files are handled on the main thread, at least one per frame and for up to
100 ms (`Engine/Source/Services/AsyncFile.cpp`). Texture reads in flight are limited to 4 MB. Chunks are kept in a rectangle round the player; WMO
groups load within 150 yd. Unused models and buildings are freed after 10 s, textures when the cache passes 16–128 MB. A texture that is not
ready skips its draw. The loading screen loops four times, because files name further files only after they are parsed (`WC/Map.cpp:2303-2453`).

## 6. Flaws to avoid

- **Parsing and uploading on the main thread**, up to 100 ms, and a blocking wait when something is needed now (`AsyncFile.cpp`, `AsyncFileReadWait`). Ours should decode on workers and upload within a fixed time.
- **Files name further files only once they are parsed** (`Map.cpp:2303`). A complete list for each map makes an exact loading bar.
- Render state inherited between draws (`GxRsSet`); one draw for each chunk, section and prop.
- Entity code that draws its own selection circle (`Unit_C.cpp:23180`). Ours is a list in the frame.

## 7. What OpenGL 4.5 should do differently

Built: BC1 to BC3 uploaded directly; all bones of the frame in one buffer and skinning in the vertex shader; props and bodies in instanced batches; alpha maps in an array; reversed 32-bit depth with the near plane at 0.2 and no far plane; colours without gamma correction, as WoW is believed to do (*guess*; its shaders were not read).
**Not built, for when it is slow:** ground chunks are still one draw each with four separate textures. All ground textures of the two arenas are 256² DXT1 (*measured*), so one array and one indirect draw would do.

**Ground circles** follow WoW. `client` takes the solid triangles round the unit, `render` draws them again with the picture laid over them, so units are never painted. The radius is the root of half the diagonal of the box in CreatureModelData times the scale (`Unit_C.cpp:8403`), 0.85 yd for a human man.
The box is as high as it is wide, and the circle fades in the outer sixths of its height (`shadow.cpp:96`, `ProjectTex.cpp:9`). It turns with the camera, and is added to what is behind it.

## 9b. What our readers and renderer confirmed

The tests in `apps/cook` repeat the counts of section 1 for Nagrand and the human, and all agree. A ray straight down at (4055.5, 2935.0) hits the floor at 13.57. For Blade's Edge the reader finds 60 textures instead of 66: some are one name in two spellings, the rest was not looked into.

- **`cook` only reads a map and prints what it found.** It writes no files; Studio reads the client's own files each time it starts.
- **The gaps in the ground beside the walls are in WoW's data.** Holes are squares of 8 1/3 yards under a round building, so some stick out.
- **Sunlight does not come from the sun's disc.** It is always diagonal, towards +x +y, 37 degrees above the horizon at noon and midnight, 20 at six and eighteen o'clock (`WC/DayNight.cpp:1184`).
- **Sky:** colour bands 2 to 7 lie at 0, 0.17, 0.2, 0.23, 0.24 and 0.25 of a full circle from straight above (`DayNight.cpp:185`).
- We use light 1 at noon everywhere. Fog starts at a share of its end distance: end = band 0 / 36, start = end × band 1.
- All files needed so far are packed with zlib and none is encrypted. Arenas draw in about 120 to 270 draws.

## 12. Not checked

- **No comparison with the running client.** The pictures were judged by eye.
- Ground texture repeat (one per cell) is a guess. The shader files were not read: specular, window and reflection materials are unknown.
- M2: transparent batches, second texture layers, colour and transparency tracks, billboards, particles and ribbons were read but not drawn. The
  section's "level" (believed to extend the first index past 65,535) is unverified; the human does not use it.
- WMO: interiors, portals, lights, vertex colours and two-texture materials were read, not tested: both arenas are single outdoor groups. Dalaran,
  Orgrimmar and Lordaeron were only listed.
- Water was not drawn. Nagrand has old-style water in 14 chunks; where it lies was not looked at. MH2O was only parsed.
- Prop rotation inside WMOs was judged from the picture only. `Light.dbc` positions were not compared with a known place.
- Bodies: only the human male was counted here.
- Glow, weather, grass, world text and most of the shadow code were skimmed. The shadow draw count is an estimate.
- The decompilation may contain errors: 4-bit alpha in armour is indexed there (`CharacterComponent.cpp:1021`) in a way that looks wrong. The client used
  is a repack; its map and model files are presumed original.
