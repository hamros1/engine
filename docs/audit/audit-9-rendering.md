# Audit 9: rendering and world file formats

Written 18 December 2026. Subject: how the 3.3.5a client builds a picture, which files it reads, and how we do the same in our modules.

Sources: the client decompilation (paths are under its root; `WC/` = `WoW/Source/WorldClient/`, `M2/` = `Engine/Source/Model2/`,
`CC/` = `WoW/Common/ComponentCore/`, `Unit_C.cpp` is in `WoW/Source/Object/ObjectClient/`), the DBC files, and real files from the
developer's client, parsed with our own Python reader. **Measured** = counted or drawn from real files. **Guess** = not confirmed.
Everything else was read in the decompilation.

**Proof.** A small software renderer built on the descriptions in section 3 drew Nagrand Arena with its terrain, building and props, and two
human males inside it: one in underwear, one in plate, both with hair, beard and a sword. Textures, scale, placement and back-face culling
looked right. The figures stand in the bind pose; animation is audit 7. The pictures contain Blizzard art, so they are not in the repository.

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

About 36,000 triangles are in view. Any GPU that runs OpenGL 4.5 does this without effort. **No level of detail, occlusion or streaming is
needed for an arena.** The largest memory user will be our own shadow map (2048², 32 bit: 16 MB), not WoW's data. A composed character skin,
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

Importers therefore need **no axis conversion**, only the placement formulas. Triangles keep their file order. Use a view matrix that is a
proper rotation and OpenGL's default front face. The client's own view space is left-handed with +z forward
(`Engine/Source/Gxu/Gxu.cpp:331`), which we need not copy.

## 3. The formats we must read

To show a human male standing in an arena: **MPQ, DBC, BLP, WDT, ADT, WMO (root and group), M2 with its skin file**. Nothing else. WDL
(distant mountains), `.anim` (audit 7), liquids and lights come later.

All are little-endian. Chunked files (WDT, ADT, WMO) repeat: 4-byte tag stored **reversed** (`REVM` = MVER), u32 size, data.
Offsets and counts must be checked against the file; the client trusts them (our rule A2).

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
| 0x1C, 0x2C | Sequences, bones | Audit 7 |
| 0x3C | Vertices | 48 bytes: float3 position, 4 × u8 weight (sum 255), 4 × u8 bone, float3 normal, 2 × float2 uv |
| 0x44 | Number of skin files (a count only) | |
| 0x48, 0x58, 0x60 | Colours, transparency, texture movement | Animated tracks |
| 0x50 | Textures | u32 type, u32 flags (1 wrap u, 2 wrap v), name as a list |
| 0x70 | Materials | u16 flags, u16 blend |
| 0x80 | Texture lookup | u16 |
| 0xA0, 0xBC | Boxes for drawing; for collision | float6 + float radius |
| 0xD8, 0xE0 | Collision indices, points | u16, float3 |
| 0xF0 | Attachments | 40 bytes: u32 id, u16 bone, u16, float3 position, track |
| 0x108, 0x120, 0x128 | Lights, ribbons, particles | Later (audit 11) |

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

A request is mixed and, if the setting is on, BC1-compressed on one worker thread, and only changed regions are uploaded.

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

| Flaw | Where | We do |
|---|---|---|
| Parsing and uploading on the main thread, up to 100 ms | `AsyncFile.cpp` | Decode on workers; the main thread uploads within a fixed budget of 1 to 2 ms |
| A blocking wait if something is needed now | `AsyncFileReadWait` | No such function; placeholder |
| Dependencies are found only after parsing | `Map.cpp:2303` | `cook` writes the full list per map; the loading bar is exact |
| Render state inherited between draws | `GxRsSet` everywhere | Complete pipelines (R4) |
| One draw per chunk, section and prop | | Merge, instance, texture arrays |
| Entity code draws its own selection circle | `Unit_C.cpp:23180` | `scene.Frame` has a list of ground marks |
| Body regions, section groups and arena plates fixed in C++ | Section 4, `Unit_C.cpp:20417` | Tables |

## 7. What OpenGL 4.5 should do differently

- **Textures:** upload BC1/BC2/BC3 directly. Ground textures in one texture array; measured, all of them in the two arenas are 256² DXT1.
- **Terrain:** one vertex buffer per tile and one indirect draw; alpha maps in an array, one layer per chunk; mix four layers in one pass.
- **Skinning** in the vertex shader from one buffer with all bones of the frame, so one draw per material.
- **Character:** one index list per visible set of sections, sorted by material. Compose the skin in a worker, which can be tested without a window.
- **Sun shadow:** one 2048² map fitted to about 60 yd round the camera, soft edges. Cascades only when maps grow.
- **Ground circles:** WoW's way (changed 18 December 2026; before, the plan was to project from the depth buffer). `client` takes the few solid triangles round the unit and puts them
  in `scene.Frame.marks`; `render` draws them again with the picture laid over them. Units are never painted, samples stay smooth and no depth has to be copied.
  The numbers: half the diagonal of the box in CreatureModelData times the scale, and the root of that, is the radius (`Unit_C.cpp:8403`), 0.85 yd for a human man. The box is as
  high as it is wide, and the circle fades in the outer sixths of its height (`shadow.cpp:96`, `ProjectTex.cpp:9`). It turns with the camera, and is added to what is behind it.
- **Depth:** 32-bit float, reversed, near plane 0.2.
- **Colour:** I believe WoW lights, blends and fogs stored values without gamma correction (*guess*; its shaders were not read). Start that way to look the same.

## 8. Port plan by module

| Module | Work | Size (lines, guess) |
|---|---|---:|
| `formats` | `mpq` (a `FileSource`), `dbc`, `blp`, `wdt`/`adt`, `wmo`, `m2`/`skin`: each a pure function from bytes to our structs | 2,000 |
| `assets` | `TextureData` (format, mips), `MeshData` (vertices, indices, parts with material and section id), `SkeletonData`, `TerrainData` per tile, `MapData` (placements, dependency list), `CollisionData` | 900 |
| `cook` | Follows map → tiles → buildings → props → textures; makes loose files; writes collision; joins look tables | 600 |
| `gpu` | Buffers, BC textures, arrays, pipelines, indirect draws, GPU timing | 1,200 |
| `scene` | `Frame`: camera, sun and fog values, instances with a part mask and bones, ground marks, 2D lists | 200 |
| `render` | Passes: shadow, opaque, alpha test, sky, ground marks, transparent, 2D; frustum culling; GPU asset cache | 1,800 |
| `client` | From a unit's look ids to sections, skin request and attachments; plates; light curve lookup | 700 |

- WoW's formats end in `formats`. After import there are only our structs and tables, which is what makes the files replaceable.
- Skin regions, section groups and the order of armour belong to WoW's body and stay inside `formats` (`body_.d`, `armour.d`). Changed on 18 December
  2026: the plan was a table `body_layout`. Nothing after `formats` knows them, so our own body, with another layout, replaces the reader and not the engine.
- Collision: terrain triangles (minus holes), WMO by the flag rule, and props' own collision meshes, as `Triangle{a, b, c, blocksSight}`. Leave out
  what lies outside the playable area: most of Blade's Edge's 87,000 prop triangles are distant rock. Our 4-yard grid (audit 3) can hold the rest.
- `render` gets the skin as a finished texture and never learns what armour is.

**Order of work**
1. `formats`: MPQ, DBC, BLP, with tests.
2. M2 and skin → a still human with one section set, one texture, the sun (build step 3).
3. Skin composition, hair, a sword in the hand.
4. WMO → the Nagrand building and its props.
5. WDT and ADT → ground, holes, alpha layers; collision data to `game`.
6. `cook`, dependency list, loading on workers (build step 4).
7. Shadow, sky colours, fog, ground circles. Then animation (audit 7).
8. Later: water, transparent sorting and particles, light curves, Blade's Edge, interiors with portals, streaming, WDL.

**Depends on:** audit 7 (bones; without it there are only statues), audit 10 (2D pass, plates), audit 12 (gear → display ids), audit 3 (collision map).

## 9. Tests that need no window

| Test | Expected |
|---|---|
| Counts in section 1, for both arenas and the human | Exact numbers; run only when the developer's client is present |
| Small hand-made files of each format, kept in the repository | Every field; every shortened file gives an error, never a crash |
| Placement formula | WMO box after the transform = the box in MODF, within 0.01 |
| Winding | Over 98 % of triangles agree with their normals; terrain 100 % |
| Alpha | Packed maps give 4,096 values; edges of neighbouring chunks match |
| BLP | Sizes add up; one block of each kind against values worked out by hand |
| Skin composition | Each region on its rectangle; armour over skin in the right order |
| Sections | Human without gear shows 11 sections and 1,110 triangles |
| Floor | A ray down at (4055.5, 2935.0) in Nagrand hits 13.57 |
| Culling, sorting, draw list | `render` builds the list without GL: 12 building draws, 14 prop draws |

## 9b. Built on 18 December 2026

`formats`, `gpu`, `render` and the viewer `studio` draw Nagrand Arena and humans in season 8 armour. Steps 1 to 5 of section 8 are done. The tests in `apps/cook` repeat the counts of section 1 for Nagrand and the human with the new
readers: all agree. For Blade's Edge the new reader finds 60 textures instead of 66; some of those 66 are one name in two spellings, the rest was not checked.

- **The gaps in the ground beside the walls are in WoW's data.** Holes are squares of 8 1/3 yards under a round building, so some stick out. Nagrand's water lies
  elsewhere, outside the arena.
- **Sunlight does not come from the sun's disc.** Its direction is always diagonal, towards +x +y, 37 degrees above the horizon at noon and midnight, 20 at six and
  eighteen o'clock (`WC/DayNight.cpp:1184`).
- **Sky:** colour bands 2 to 7 lie at 0, 0.17, 0.2, 0.23, 0.24 and 0.25 of a full circle from straight above (`DayNight.cpp:185`).
- All files needed so far are packed with zlib and none is encrypted.
- Arenas draw in about 120 to 270 draws. Ground chunks are drawn one by one for now.

## 10. Contradictions with our documents

1. **ARCHITECTURE.md section 3.1** calls WoW formats "useful test input". They are now the main source; section 5, steps 3 to 6, still speaks of the grey
   human and glTF. Both need changing. glTF stays for our own art.
2. **CLAUDE.md** says WoW files are never *packed*, while ARCHITECTURE.md has the game load cooked packs. Resolve: `cook` writes loose cooked files to
   a folder outside the repository, read through the directory source; the pack step refuses anything marked as imported from WoW.
3. **LOOK.md** wants metres for bodies and yards for maps. All WoW files are in yards; converting one of them puts two scales in one scene.
4. **LOOK.md** forbids fog. Without it the end of the terrain shows: in Nagrand 1,679 of 2,304 chunks are empty.
5. **LOOK.md** says collision never comes from a model. WoW's collision shapes are inside the WMO and M2 files, though separate from what is drawn.
   Say "never from the *drawn* mesh".

## 11. Open decisions

| Question | Suggestion |
|---|---|
| Unit in `scene`, `render` and assets | **Yards everywhere.** Convert our own later art on import |
| Plain distance fog now? | **Yes**, as part of the world, not as an effect; colour from light 1 |
| Where do cooked WoW files go? | A folder named in a local setting, outside the repository |
| Colour handling | WoW's way first, so errors are visible by comparison; decide again with our own art |
| First map | **Nagrand Arena**: one building, no portals, 35 props |
| Particles on torches and the like | Leave them out until step 8 |
| WoW's horizon buffer, distance lists, skin files for few bones | Leave them out |

## 12. Not checked

- **No comparison with the running client.** The pictures were judged by eye. Their light was invented, so colours from the tables are untested.
- Ground texture repeat (one per cell) is a guess. The shader files were not read: specular, window and reflection materials are unknown.
- M2: transparent batches, second texture layers, colour and transparency tracks, billboards, particles and ribbons were read but not drawn. The
  section's "level" (believed to extend the first index past 65,535) is unverified; the human does not use it.
- WMO: interiors, portals, lights, vertex colours and two-texture materials were read, not tested: both arenas are single outdoor groups. Dalaran,
  Orgrimmar and Lordaeron were only listed.
- Water was not drawn. Nagrand has old-style water in 14 chunks; where it lies was not looked at. MH2O was only parsed.
- Prop rotation inside WMOs was judged from the picture only. `Light.dbc` positions were not compared with a known place.
- Armour: one mixed plate set; no robe, cape, helm, shoulders, tabard or shaped gloves. Only the human male was parsed.
- Glow, weather, grass, world text and most of the shadow code were skimmed. Line counts and the shadow draw count are estimates.
- The decompilation may contain errors: 4-bit alpha in armour is indexed there (`CharacterComponent.cpp:1021`) in a way that looks wrong. The client used
  is a repack; its map and model files are presumed original.
