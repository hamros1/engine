# Trial assets

These are the files under `data/trial/files`, checked on 19 December 2026. Keep these credits and the
included licence texts with distributions. [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
means CC0 1.0 Universal. [BY](https://creativecommons.org/licenses/by/3.0/) means CC BY 3.0.
The tables, court layout and gameplay are our own. No client archive is needed.

| File | Creator and original | Licence and changes |
|---|---|---|
| body.mesh | Quaternius, [Universal Animation Library Standard](https://quaternius.itch.io/universal-animation-library), Unreal-Godot/UAL1_Standard.glb | CC0, included License.txt. Mannequin, 65 joints, 14 actions and a reversed walk. Matte material, converted to yards |
| tile.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], floor_tile_large.gltf.glb | [CC0][kay]. Geometry only |
| wall.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], wall.gltf.glb | [CC0][kay]. Geometry only |
| pillar.mesh | Kay Lousberg, [Dungeon Remastered 1.0][kit], pillar.gltf.glb | [CC0][kay]. Geometry only |
| icon_outline_square.rgba | Kenney, [UI Pack 2.0](https://kenney.nl/assets/ui-pack), PNG/Grey/Double/icon_outline_square.png | CC0, included License.txt. Resampled RGBA |
| circle.rgba | Paweł Kuna, [Tabler circle](https://github.com/tabler/tabler-icons/blob/main/icons/outline/circle.svg), [white SVG](https://api.iconify.design/tabler/circle.svg?color=white&width=128&height=128) | MIT, rasterised to RGBA |
| tabler-license.txt | Paweł Kuna, [Tabler Icons](https://github.com/tabler/tabler-icons/blob/main/LICENSE) | MIT notice, unchanged |
| bolt-shield.rgba | Lorc, [Bolt shield](https://game-icons.net/1x1/lorc/bolt-shield.html) | BY, resampled RGBA |
| fireball.rgba | Lorc, [Fireball](https://game-icons.net/1x1/lorc/fireball.html) | BY, resampled RGBA |
| ice-bolt.rgba | Lorc, [Ice bolt](https://game-icons.net/1x1/lorc/ice-bolt.html) | BY, resampled RGBA |
| shield-reflect.rgba | Lorc, [Shield reflect](https://game-icons.net/1x1/lorc/shield-reflect.html) | BY, resampled RGBA |
| sword-clash.rgba | Lorc, [Sword clash](https://game-icons.net/1x1/lorc/sword-clash.html) | BY, resampled RGBA |
| vine-whip.rgba | Lorc, [Vine whip](https://game-icons.net/1x1/lorc/vine-whip.html) | BY, resampled RGBA |
| atkinson.ttf | Braille Institute of America, Inc., [Atkinson Hyperlegible Regular][font] | SIL OFL 1.1, original TTF under a shorter file name |
| OFL.txt | Braille Institute of America, Inc., [font licence][font] | SIL OFL 1.1, one trailing space removed |
| magic1.wav | artisticdude, [RPG Sound Pack][rpg], battle/magic1.wav | CC0 on the download page, converted to PCM |
| spell.wav | artisticdude, [RPG Sound Pack][rpg], battle/spell.wav | CC0 on the download page, converted to PCM |
| swing.wav | artisticdude, [RPG Sound Pack][rpg], battle/swing.wav | CC0 on the download page, converted to PCM |
| interface1.wav | artisticdude, [RPG Sound Pack][rpg], interface/interface1.wav | CC0 on the download page, converted to PCM |
| interface2.wav | artisticdude, [RPG Sound Pack][rpg], interface/interface2.wav | CC0 on the download page, converted to PCM |
| footstep00.wav | Kenney Vleugels, [RPG Audio](https://kenney.nl/assets/rpg-audio), [footstep00.ogg](https://github.com/Mcamento8/open-game-sfx-index/blob/main/audio/rpg-audio/footstep00.ogg) | [CC0][step]. Decoded to PCM |

[kit]: https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/tree/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/gltf
[kay]: https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/blob/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/LICENSE.txt
[font]: https://github.com/google/fonts/tree/main/ofl/atkinsonhyperlegible
[rpg]: https://opengameart.org/content/rpg-sound-pack
[step]: https://github.com/euuuuuuan/moonshard-warden-public/blob/main/LICENSES/Kenney-RPG-Audio-1.0-LICENSE.txt

## Rebuilding the assets

The cooked files are included. For provenance and archive hashes see the [intake notes](../docs/audit/step-4b-assets.md).
The step recording's Ogg SHA-256 matches the [independent inventory](https://github.com/euuuuuuan/moonshard-warden-public/blob/main/CREDITS.md)
at `6fe61ef1fc3bcf0e253bf2eb64759db6cb69e2fe452f4d88cc597ecf78a3d601`. That inventory carries the pack licence.
The RPG Sound Pack archive has no separate licence text. Its creator marked the download CC0.

Place the four GLBs above by their base names in `local/import`. From the repository with Blender 4.5.17 run

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 \
    -P apps/cook/import_scene.py -- local/import data/trial/import.json data/trial/files
```

For each icon use the white-on-black PNG from its page, the Kenney PNG or the white Tabler SVG linked above.
Use FFmpeg with librsvg for the SVG. The conversion commands for a picture and a sound are

```sh
ffmpeg -i "$picture" -s 128x128 -pix_fmt rgba -f rawvideo "data/trial/files/$name.rgba"
ffmpeg -i "$recording" -ac 1 -ar 48000 -c:a pcm_s16le "data/trial/files/$name.wav"
```
