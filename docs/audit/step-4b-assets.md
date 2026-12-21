# Step 4b · Free assets: sources, licences and alternatives

Where the content set `free` comes from, what was checked on the downloads, and which other free assets were looked at. Used today: the mannequin with clips from three sources, the court's
tile, wall and pillar, sword, dagger, icons, font and sounds. [CREDITS](../../assets/CREDITS.md) lists every adopted file and how to rebuild it; this keeps the evidence.

## Adopted

| Need | Source | Licence and evidence |
|---|---|---|
| Body and motion | Quaternius [Universal Animation Library 1](https://quaternius.itch.io/universal-animation-library) and [2](https://quaternius.itch.io/universal-animation-library-2), Standard, the GLBs without root motion | CC0. Creator page and included licence checked |
| Two more strikes, sword and dagger | Kay Lousberg [Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/tree/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures) | [CC0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/LICENSE.txt) |
| Court | Kay Lousberg [Dungeon Remastered](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/tree/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/gltf) | CC0. [Asset licence](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/blob/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/LICENSE.txt) checked |
| Button frame | Kenney [UI Pack 2.0](https://kenney.nl/assets/ui-pack) | CC0. Included licence checked |
| Target ring | [Tabler](https://github.com/tabler/tabler-icons) circle. Kenney's filled circle hid the target's feet | MIT |
| Ability pictures | [Game-icons.net](https://game-icons.net/about.html), Lorc and Delapouite | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Titles, authors, links, licence and changes must stay in distributed credits |
| Text | Braille Institute [Atkinson Hyperlegible](https://github.com/google/fonts/tree/main/ofl/atkinsonhyperlegible) | [SIL OFL 1.1](https://openfontlicense.org/open-font-license-official-text/). Distribute OFL.txt with the unchanged font |
| Spell and interface sounds | artisticdude [RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack) | The creator lists CC0. **No licence file in the archive**, so keep the page as evidence |
| Steps and short cues | Kenney [RPG Audio](https://kenney.nl/assets/rpg-audio) and Impact Sounds | The creator lists CC0. Files came from an [audio mirror](https://github.com/Mcamento8/open-game-sfx-index/tree/main/audio/rpg-audio) |

## What was tested on the rigs

- Both Quaternius GLBs have one skinned mannequin with 65 joints, 8,546 vertices, 13,743 polygons and no images. Joint names, order, parents and inverse bind matrices match exactly,
  so clips of one play on the other without retargeting. 43 actions each, 84 different ones besides the T-pose.
- In Blender 4.5.17 assigning an action is not enough: select its action slot too.
- **The free sets lack** a backpedal, left and right strafe, turning on the spot and a stunned clip. `data/free/motions.txt` names stand-ins. A knockback that ends on the ground is a poor stun loop.
- Not used yet: `Shield_Dash`, `Hit_Knockback` and `Sword_Regular_A_Rec` in Library 2.

## Alternatives

| Candidate | What the free files actually provide |
|---|---|
| `Mannequin_F.glb` in Quaternius Library 2 | CC0. 65 joints and no actions. Bind matrices differ from the animated mannequin, so retarget and check contact. |
| [Quaternius Universal Base Characters](https://quaternius.itch.io/universal-base-characters) | CC0. Only the two **Superhero** full bodies occur in the Standard glTF set checked. Both have 65 matching joint names but different bind matrices and no actions. The advertised Regular bodies are absent in this download. |
| [Blender Studio Human Base Meshes](https://download.blender.org/demo/asset-bundles/human-base-meshes/) | Best fit for neutral anatomy. The bundle README and per-asset metadata mark the realistic adult male by Julien Kaspar and female by Dan Ulrich CC0. The file has zero armatures. Fit and weight a skeleton, then validate bends and hands. A separate text block refers to the CC BY Rain Rig. Do not apply the mesh licence to that rig. |
| [MakeHuman / MPFB](https://static.makehumancommunity.org/about/license.html) | Core artwork is CC0. Code and third-party additions have separate terms. No individual file verified here. Given LOOK's restriction on generated models, prefer an existing hand-authored mesh. |
| KayKit Adventurers, `Knight.glb` | CC0. 41 joints and 76 actions including `Walking_Backwards`, `Running_Strafe_Left` and `Running_Strafe_Right`. Useful donors for the missing motions after retargeting. |
| [KayKit Character Animations](https://kaylousberg.itch.io/kaykit-character-animations) | Author offers free CC0 FBX and glTF animations. Blender source costs extra. Page checked only. Use if the previous options lack a needed motion. |
| [Kenney Nature Kit 2.1](https://kenney.nl/assets/nature-kit) | CC0 in the archive. Optional outdoor cover such as `Models/GLTF format/rock_largeA.glb`. Check silhouettes in grey. |

## Licence and download record

[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) allows changing, selling and redistributing without credit. It does not settle trademark or personal rights. Keep a credit record even for CC0.
The three Quaternius listings and the KayKit [character](https://kaylousberg.itch.io/kaykit-adventurers) and [environment](https://kaylousberg.itch.io/kaykit-dungeon-pack) listings declare no generative AI.
A licence does not prove how art was made, so keep authorship evidence too.

The Quaternius and Nature ZIPs came from the [Atelier mirror](https://github.com/WaviestSun/atelier-packs), the UI ZIP from the [Kenney 2D mirror](https://github.com/bill2432/kenney-2d-mirror).
All five SHA-256 values matched their mirror manifests. The Blender and artisticdude archives came directly from their listed sources. If a new download has another hash, inspect that version again.

| Archive as inspected | SHA-256 |
|---|---|
| Universal-Animation-Library-Standard.zip | `cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724` |
| Universal-Animation-Library-2-Standard.zip | `4008ea208a604773a2b2177d965f0f5d3195498b5bf838c3f5785d68e95f2a68` |
| Universal-Base-Characters-Standard.zip | `fdbf1804c90dfc1ea03e992bff7da2dfd1a79318e13270a660180f9308455f40` |
| kenney_nature-kit.zip | `fa7974a0d342bfe63c38664ba9f8ec1a4aab8ea25f099bdc56870e33588c4d9d` |
| ui-pack.zip | `a8a14a234911eb648c062622915c93e79e94e97cb7f9f375a70f6617f1174318` |
| human-base-meshes-bundle-v1.0.0.zip | `46a912c0524072ac3b78c35d5d2471df7b8df102394a050ca8cd7184e3393648` |
| rpg_sound_pack.zip | `f80754a9c04854e30c9da89d0186540ad097309d98b41387b6e83029e2601421` |
