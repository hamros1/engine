# Free assets

These are the files under `data/free/files`, checked on 19 December 2026. Keep these credits and the
included licence texts with distributions. [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
means CC0 1.0 Universal. [BY](https://creativecommons.org/licenses/by/3.0/) means CC BY 3.0.
The tables, court layout and gameplay are our own. No client archive is needed.

The things of the maps are no files: their shapes are rows of `data/look/thing_pieces.txt` and our own. Those of the village that look made by hand are written by our Python scripts in
`apps/cook/scenery`: no model or picture of others, nothing generated. These are shrine_gate, shrine_stairs, shrine_wall_one, shrine_wall_two, stone_lamp_leaning, stone_lamp_mossy, stone_lamp_bare,
cherry_wide, cherry_tall, cherry_split, pine_bowed, pine_straight, slab_worn_one, slab_worn_two, upper_ground, west_ground, main_gate, house, house_mended, house_overgrown, street_lamp_leaning,
street_lamp_mended, lantern_line, banner, wall, half_eaten_meal, firewood, straw_sandals, washing_line, bridge, bank, water, moon_glade, lamp_glade, water_bucket, fishing_rod, east_ground, tall_house,
stall, stall_fruit, stall_noodles, paper_umbrella, fruit_crates, post_ground, ring_floor, north_ground, north_path, wooden_post, mended_fence, worn_practice_sword, shrine, pagoda_weathered, broom
and offering_bowl.

| File | Creator and original | Licence and changes |
|---|---|---|
| body.mesh | Quaternius, [Universal Animation Library Standard](https://quaternius.itch.io/universal-animation-library), Unreal-Godot/UAL1_Standard.glb | CC0, included License.txt. Mannequin, 65 joints, two hand sockets, 57 clips including the donors below. The parts used of each are in data/free/import.json. One flat colour, converted to yards |
| body.mesh | Quaternius, [Universal Animation Library 2 Standard](https://quaternius.itch.io/universal-animation-library-2), Unreal-Godot/UAL2_Standard.glb | CC0, included License.txt. Sword_Regular_A, B and C, Sword_Heavy_Combo, Sword_Dash, Sword_Block, Shield_Dash, Zombie_Scratch, OverhandThrow, Hit_Knockback, Melee_Hook, Sword_Regular_Combo, TreeChopping_Loop, Slide_Start, NinjaJump_Start, Idle_Shield_Break, Shield_OneShot, Idle_Rail_Call, Consume, Farm_Harvest, Idle_Lantern_Loop, Zombie_Idle_Loop sampled on the same skeleton |
| body.mesh | Kay Lousberg, [KayKit Adventurers 1.0, Rogue.glb](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Characters/gltf/Rogue.glb) | [CC0][adventurers]. Retargeted 1H_Melee_Attack_Stab in both directions, Unarmed_Melee_Attack_Kick, Spellcast_Raise, 2H_Melee_Attack_Spinning, Dualwield_Melee_Attack_Slice, Block_Attack, Cheer, Spellcast_Long, Unarmed_Idle |
| living_weapon_*.mesh, machine_*.mesh, curse_*.mesh, psychic_*.mesh, narai.mesh, narai_bare.mesh, training_post.mesh and the people of data/free/people.txt | Our own, modelled wholly by our Python scripts in Blender 4.5.17 (`apps/cook/bodies`): no picture, no model of others, nothing generated | Ours. The skeleton is that of body.mesh above, CC0, and it moves with the clips in body.mesh |
| machine_moves.mesh | Our own clips, no body: every pose is written in numbers in `apps/cook/bodies/machine_moves.py` and `moves.py`, nothing recorded, nothing of others, nothing generated | Ours. The skeleton is that of body.mesh above, CC0 |
| sword_1handed.mesh | Kay Lousberg, [Adventurers, sword_1handed.gltf](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Assets/gltf/sword_1handed.gltf) | [CC0][adventurers]. Oriented in the grip, scaled, geometry only |
| dagger.mesh | Kay Lousberg, [Adventurers, dagger.gltf](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/Assets/gltf/dagger.gltf) | [CC0][adventurers]. Oriented in the grip, scaled, geometry only |
| forearm_blade.mesh | Our own, written point by point by a short Python script, no source | Ours |
| tile.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], floor_tile_large.gltf.glb | [CC0][kay]. Geometry only |
| wall.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], wall.gltf.glb | [CC0][kay]. Geometry only |
| pillar.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], pillar.gltf.glb | [CC0][kay]. Geometry only |
| icon_outline_square.rgba | Kenney, [UI Pack 2.0](https://kenney.nl/assets/ui-pack), PNG/Grey/Double/icon_outline_square.png | CC0, included License.txt. Resampled RGBA |
| circle.rgba | Paweł Kuna, [Tabler circle](https://github.com/tabler/tabler-icons/blob/main/icons/outline/circle.svg), [white SVG](https://api.iconify.design/tabler/circle.svg?color=white&width=128&height=128) | MIT, rasterised to RGBA |
| data/auth/common_passwords.txt | Mark Burnett and Daniel Miessler, [SecLists](https://github.com/danielmiessler/SecLists), xato-net-10-million-passwords-1000000.txt | MIT. The first 10,000 of at least twelve signs, in small letters |
| tabler-license.txt | Paweł Kuna, [Tabler Icons](https://github.com/tabler/tabler-icons/blob/main/LICENSE) | MIT notice, unchanged |
| bolt-shield.rgba | Lorc, [Bolt shield](https://game-icons.net/1x1/lorc/bolt-shield.html) | BY, resampled RGBA |
| fireball.rgba | Lorc, [Fireball](https://game-icons.net/1x1/lorc/fireball.html) | BY, resampled RGBA |
| ice-bolt.rgba | Lorc, [Ice bolt](https://game-icons.net/1x1/lorc/ice-bolt.html) | BY, resampled RGBA |
| shield-reflect.rgba | Lorc, [Shield reflect](https://game-icons.net/1x1/lorc/shield-reflect.html) | BY, resampled RGBA |
| sword-clash.rgba | Lorc, [Sword clash](https://game-icons.net/1x1/lorc/sword-clash.html) | BY, resampled RGBA |
| vine-whip.rgba | Lorc, [Vine whip](https://game-icons.net/1x1/lorc/vine-whip.html) | BY, resampled RGBA |
| quick-slash.rgba | Lorc, [Quick slash](https://game-icons.net/1x1/lorc/quick-slash.html) | BY, resampled RGBA |
| internal-injury.rgba | Lorc, [Internal injury](https://game-icons.net/1x1/lorc/internal-injury.html) | BY, resampled RGBA |
| kidneys.rgba | Delapouite, [Kidneys](https://game-icons.net/1x1/delapouite/kidneys.html) | BY, resampled RGBA |
| high-kick.rgba | Delapouite, [High kick](https://game-icons.net/1x1/delapouite/high-kick.html) | BY, resampled RGBA |
| knocked-out-stars.rgba | Delapouite, [Knocked out stars](https://game-icons.net/1x1/delapouite/knocked-out-stars.html) | BY, resampled RGBA |
| bleeding-wound.rgba | Lorc, [Bleeding wound](https://game-icons.net/1x1/lorc/bleeding-wound.html) | BY, resampled RGBA |
| crossed-swords.rgba | Lorc, [Crossed swords](https://game-icons.net/1x1/lorc/crossed-swords.html) | BY, resampled RGBA |
| dodging.rgba | Lorc, [Dodging](https://game-icons.net/1x1/lorc/dodging.html) | BY, resampled RGBA |
| sprint.rgba | Lorc, [Sprint](https://game-icons.net/1x1/lorc/sprint.html) | BY, resampled RGBA |
| dust-cloud.rgba | Lorc, [Dust cloud](https://game-icons.net/1x1/lorc/dust-cloud.html) | BY, resampled RGBA |
| hood.rgba | Lorc, [Hood](https://game-icons.net/1x1/lorc/hood.html) | BY, resampled RGBA |
| tentacle-strike-bone.rgba | Lorc, [Tentacle strike](https://game-icons.net/1x1/lorc/tentacle-strike.html) | BY, resampled RGBA, recoloured |
| silenced-hex.rgba | Delapouite, [Silenced](https://game-icons.net/1x1/delapouite/silenced.html) | BY, resampled RGBA, recoloured |
| atkinson.ttf | Braille Institute of America, Inc., [Atkinson Hyperlegible Regular][font] | SIL OFL 1.1, original TTF under a shorter file name |
| OFL.txt | Braille Institute of America, Inc., [font licence][font] | SIL OFL 1.1, one trailing space removed |
| magic1.wav | artisticdude, [RPG Sound Pack][rpg], battle/magic1.wav | CC0 on the download page, converted to PCM |
| spell.wav | artisticdude, [RPG Sound Pack][rpg], battle/spell.wav | CC0 on the download page, converted to PCM |
| swing.wav | artisticdude, [RPG Sound Pack][rpg], battle/swing.wav | CC0 on the download page, converted to PCM |
| interface1.wav | artisticdude, [RPG Sound Pack][rpg], interface/interface1.wav | CC0 on the download page, converted to PCM |
| interface2.wav | artisticdude, [RPG Sound Pack][rpg], interface/interface2.wav | CC0 on the download page, converted to PCM |
| footstep00.wav | Kenney Vleugels, [RPG Audio](https://kenney.nl/assets/rpg-audio), [footstep00.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/main/audio/rpg-audio/footstep00.ogg) | [CC0][step]. Decoded to PCM |
| sinister-strike.wav | Kenney Vleugels, [RPG Audio][audio], [knifeSlice.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/knifeSlice.ogg) | CC0, PCM, peak adjusted |
| eviscerate.wav | Kenney Vleugels, [RPG Audio][audio], [chop.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/chop.ogg) | CC0, PCM, peak adjusted |
| kidney-shot.wav | Kenney Vleugels, [Impact Sounds][impact], [impactWood_medium_001.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/impact-sounds/impactWood_medium_001.ogg) | CC0, PCM, peak adjusted |
| kick.wav | Kenney Vleugels, [Impact Sounds][impact], [impactPunch_heavy_001.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/impact-sounds/impactPunch_heavy_001.ogg) | CC0, PCM, peak adjusted |
| cheap-shot.wav | artisticdude, [RPG Sound Pack][rpg], inventory/metal-ringing.wav | CC0, PCM, peak adjusted |
| rupture.wav | artisticdude, [RPG Sound Pack][rpg], NPC/slime/slime7.wav | CC0, PCM, peak adjusted |
| slice-and-dice.wav | artisticdude, [RPG Sound Pack][rpg], battle/sword-unsheathe2.wav | CC0, PCM, peak adjusted |
| evasion.wav | artisticdude, [RPG Sound Pack][rpg], inventory/armor-light.wav | CC0, PCM, peak adjusted |
| sprint.wav | Kenney Vleugels, [RPG Audio][audio], [footstep03.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/footstep03.ogg), [footstep06.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/footstep06.ogg), [footstep08.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/footstep08.ogg) | CC0, joined, PCM, peak adjusted |
| vanish.wav | artisticdude, [RPG Sound Pack][rpg], inventory/cloth-heavy.wav, battle/swing3.wav | CC0, joined, PCM, peak adjusted |
| stealth.wav | Kenney Vleugels, [RPG Audio][audio], [cloth1.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/cloth1.ogg) | CC0, PCM, peak adjusted |
| sword-swing.wav | artisticdude, [RPG Sound Pack][rpg], battle/swing.wav | CC0, PCM, peak adjusted |
| dagger-swing.wav | artisticdude, [RPG Sound Pack][rpg], battle/swing2.wav | CC0, PCM, peak adjusted |
| sword-impact.wav | Kenney Vleugels, [Impact Sounds][impact], [impactPunch_medium_003.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/impact-sounds/impactPunch_medium_003.ogg) | CC0, PCM, peak adjusted |
| dagger-impact.wav | Kenney Vleugels, [RPG Audio][audio], [metalClick.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/rpg-audio/metalClick.ogg) | CC0, PCM, peak adjusted |
| parry.wav | Kenney Vleugels, [Impact Sounds][impact], [impactMetal_light_003.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/34bbe8b525b5ceff3804915ea745532af11f6055/audio/impact-sounds/impactMetal_light_003.ogg) | CC0, PCM, peak adjusted |

[adventurers]: https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/LICENSE.txt
[audio]: https://kenney.nl/assets/rpg-audio
[impact]: https://kenney.nl/assets/impact-sounds
[kit]: https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/tree/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/gltf
[kay]: https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/blob/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/LICENSE.txt
[font]: https://github.com/google/fonts/tree/main/ofl/atkinsonhyperlegible
[rpg]: https://opengameart.org/content/rpg-sound-pack
[step]: https://github.com/euuuuuuan/moonshard-warden-public/blob/main/LICENSES/Kenney-RPG-Audio-1.0-LICENSE.txt

## Libraries beside the Windows game

Their licence texts are in `apps/studio/windows/licences` and go with the program. How they are built and where they come from: [the Windows notes](../docs/audit/windows.md).

| Library | From | Licence |
|---|---|---|
| libssl-3-x64.dll, libcrypto-3-x64.dll | OpenSSL 3.5.10, [openssl-library.org](https://openssl-library.org) | Apache 2.0, unchanged source |
| libfreetype-6.dll | FreeType 2.15.0, [freetype.org](https://freetype.org) | FreeType licence (FTL). Portions of this software are copyright © The FreeType Project (www.freetype.org). All rights reserved |
| inside the program | D 2.114.0, runtime and Phobos | Boost 1.0 |
| inside the program and the libraries | small parts of MinGW-w64 and LLVM's compiler-rt | their own, free |

## Rebuilding the assets

The cooked files are included. For provenance and archive hashes see the [intake notes](../docs/audit/step-4b-assets.md).
The step recording's Ogg SHA-256 matches the [independent inventory](https://github.com/euuuuuuan/moonshard-warden-public/blob/main/CREDITS.md)
at `6fe61ef1fc3bcf0e253bf2eb64759db6cb69e2fe452f4d88cc597ecf78a3d601`. That inventory carries the pack licence.
The RPG Sound Pack archive has no separate licence text. Its creator marked the download CC0.

Place the three court GLBs, both Standard animation GLBs (without root motion), Rogue.glb and
the two Adventurers weapons in `local/import`. Include both .bin files, knight_texture.png and
rogue_texture.png beside the glTFs. The weapon origins are the grips. Orient the blades in
the bind hands before conversion. These are our art transforms, as are the scales, socket
positions and animation markers in [the recipe](../data/free/import.json).

Run this in Python from the repository root.

```python
import json
from pathlib import Path

for name in ("sword_1handed", "dagger"):
    folder = Path("local/import")
    model = json.loads((folder / (name + ".gltf")).read_text())
    model["nodes"][0]["rotation"] = [0.5, -0.5, -0.5, 0.5]
    (folder / (name + "_held.gltf")).write_text(json.dumps(model))
```

Our own bodies are modelled by a script each in `apps/cook/bodies`, and the model lies beside it, where the importer finds it. The living weapon's melee is `living_weapon.py`.
The four pieces of clothing that Narai's forms give, `shrine_collar.mesh`, `shed_shell.mesh`, `coat_that_learned.mesh` and `horned_mask.mesh`, are ours too. `narai_clothes.py` makes them all: it takes `--piece` with one of
those names beside the options below, and the file is called after the piece.
They need only UAL1_Standard.glb, for the skeleton. After a change to the scripts run this first for each, from the repository with Blender 4.5.17:

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
    -P apps/cook/bodies/$name.py -- \
    --skeleton local/import/UAL1_Standard.glb --glb apps/cook/bodies/$name.glb
```

Then, for every mesh but `forearm_blade.mesh`, run

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
    -P apps/cook/import_scene.py -- local/import data/free/import.json data/free/files
```

For each icon use the white-on-black PNG from its page, the Kenney PNG or the white Tabler SVG linked above.
Use FFmpeg with librsvg for the SVG. The conversion commands for a picture and the original Step 4b sounds are

```sh
ffmpeg -i "$picture" -s 128x128 -pix_fmt rgba -f rawvideo "data/free/files/$name.rgba"
ffmpeg -i "$recording" -ac 1 -ar 48000 -c:a pcm_s16le "data/free/files/$name.wav"
```

The 276 pictures `ink-*.rgba` are ours, drawn by code from shapes of numbers: `python3 apps/cook/icons/SPEC.py data/free/files`, with a file for each spec. So are the nine `sign-*.rgba` of the spellbook, from `book_signs.py` in the same folder, and the eight of the small buttons (character, bags, spellbook, talents, people, shows, door, build), from `button_signs.py`.

The other 32, `ink-frame-*`, `ink-seal-*`, `ink-piece-*`, `ink-socket.rgba` and `ink-unknown.rgba` are ours in the same way: `python3 apps/cook/icons/goods.py data/free/files`.
And so are the 11 in the window of the forge, eight `ink-sign-*` and three `ink-material-*`: `python3 apps/cook/icons/forge.py data/free/files`.

The ten test pieces of clothing `test_*.mesh` are ours: plain shapes made by `apps/cook/bodies/test_clothes.py`, which takes `--piece` (hood, hat, veil, coat, long_coat, gloves, sash, trousers, boots, cloak) beside the options above.

The 33 forged pieces `forged_*.mesh` are ours, nine of clothing (coat, mantle and mask of road, paper and shell) and the 24 signs for them (`forged_sign_*.mesh`), modelled wholly by scripts in the same way, without a picture, a model of others or anything generated:
`apps/cook/bodies/forged.py` with `--piece coat_road`, and `forged_signs.py` with `--piece sign_moon_coat`.

The first pictures of the living weapon come from the white-on-black SVG of the same pages. White becomes the first
colour and black the second, the steps between in proportion. Red is FF5A50 on 1C0508, blue 9FE2FF on 06121C and
grey D8D8D0 on 141414. The colours are ours, close to those of the abilities' effects.

`alarm.wav` and `shutdown.wav` are ours, made by a few lines of code: a horn of the odd partials 1, 3, 5 and 7, each at one part in its number.
The alarm changes between 880 and 660 Hz every quarter of a second for 2 s. The other falls from 420 Hz at a rate of 2.2 a second and fades at 1.6 a second over 1.4 s.

`piston.wav` is ours, made in the same way: 0.15 s of noise between about 3 and 10 kHz that fades at 1 / 0.036 a second, over a sine of 74 Hz that fades at 1 / 0.02. By `apps/cook/bodies/piston.py`.

`clang.wav` is ours, made in the same way: a hammer on an anvil. Six partials from 742 to 6620 Hz that are no multiples of each other and fade at 5.5 to 16 a second,
with 6 ms of noise and a low blow of 156 to 96 Hz. By `apps/cook/bodies/clang.py`.

`count.wav`, `fight.wav`, `victory.wav` and `defeat.wav` are ours, made by code in the same way: a drum is a sine of 46 to 88 Hz that begins 2.4 times as high
and falls within a twentieth of a second, with a short click of noise. A gong has the partials 1, 1.48, 1.93, 2.55, 3.17 and 4.1. The victory adds four plucked notes, D, A, D and A.

For the sixteen Step 4c cues, decode each source with FFmpeg using `-ac 1 -ar 48000 -f s16le`.
Concatenate in the order above for Sprint and Vanish. For each result, scale signed samples by
`32768 × 10^(-4/20) / max(abs(samples))`, round to the nearest integer and write a mono 48 kHz
16-bit PCM WAV. The −4 dBFS peak is ours, as in the audition files. The gain in the table
is the existing swing gain. See [measurements and checks](../docs/audit/step-4c.md).
