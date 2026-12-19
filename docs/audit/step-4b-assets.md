# Step 4b · Free assets for the first match without WoW

Research on 19 December 2026 against `1a7cf2f`. This is a shortlist for [Step 4b](../ROADMAP.md#4-the-steps).
This records the original shortlist. See the [subsequent implementation](step-4b.md) and [files adopted](../../assets/CREDITS.md).

## The smallest useful set

Start with **one unarmed caster**. Both players can use the same test body. This exercises the cast pose, launch, cancellation,
hit response and movement without introducing equipment fitting. The hero, rules and arena layout are ours.
Use the [neutral look](../../LOOK.md) and review the body at gameplay distance before accepting it.

| Need | Free download and what to take | Licence and evidence |
|---|---|---|
| Body and motion | Quaternius [Universal Animation Library 1, Standard](https://quaternius.itch.io/universal-animation-library). Use `Unreal-Godot/UAL1_Standard.glb`. It includes a skinned mannequin and clips in one file. | CC0. Creator page and included licence checked. |
| Arena | Kay Lousberg [Dungeon Remastered](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/tree/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/gltf). Start with `floor_tile_large.gltf.glb`, `wall.gltf.glb` and `pillar.gltf.glb`. Arrange them by hand in Blender. | CC0. [Asset licence](https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/blob/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/addons/kaykit_dungeon_remastered/Assets/LICENSE.txt) checked. All three imported into Blender. |
| Action slots and selection | Kenney [UI Pack 2.0](https://kenney.nl/assets/ui-pack). Under `PNG/Grey/Double/`, try `button_square_flat.png`, `button_rectangle_flat.png`, `icon_cross.png` and `icon_outline_circle.png`. | CC0. Included licence checked. The square is 128 × 128, the circle only 32 × 32. Check ring legibility on the ground. These are indexed PNGs. |
| Text | Braille Institute of America [Atkinson Hyperlegible](https://github.com/google/fonts/tree/main/ofl/atkinsonhyperlegible), original Regular and Bold TTF. Use the existing font renderer. | [SIL OFL 1.1](https://openfontlicense.org/open-font-license-official-text/). Checked both TTF files and [OFL.txt](https://raw.githubusercontent.com/google/fonts/main/ofl/atkinsonhyperlegible/OFL.txt). Distribute that file with the unchanged fonts. |
| Spell and interface sounds | artisticdude [RPG Sound Pack](https://opengameart.org/content/rpg-sound-pack). Audition `battle/magic1.wav`, `battle/spell.wav`, `battle/swing.wav` and the six interface cues. | Creator lists CC0. Inspected 96 WAVs in the archive by filename. No bundled licence found. Keep the creator's page as evidence and confirm at intake. |
| Steps and short cues | Kenney [RPG Audio](https://kenney.nl/assets/rpg-audio). Try `footstep00.ogg` through `footstep09.ogg`, `knifeSlice.ogg` and `metalClick.ogg`. | Creator lists CC0. Tested two files from the [audio mirror](https://github.com/Mcamento8/open-game-sfx-index/tree/main/audio/rpg-audio). Check the original ZIP licence at intake. |

The mannequin is a jointed training dummy. Its two surfaces can share a matte grey material. Check the visible joints,
proportions and shading against LOOK before settling on it. If a continuous human surface is essential, use the realistic
Blender body below and budget for skinning. The KayKit architecture is stylised. Use plain pieces and omit decoration,
embedded colours and textures. Author collision, sight blockers and spawn markers separately. Verify that cover lines up
with what players see from both sides of each wall.

## What was tested on the rigs

The [creator’s animation viewer](https://quaternius.com/animviewer.html) previews the libraries. Check clip names against
the free **Standard** downloads before choosing them. Both
[Library 1](https://quaternius.com/packs/universalanimationlibrary.html) and
[Library 2](https://quaternius.itch.io/universal-animation-library-2) contain one non-root-motion GLB and an `_RM` variant
of the same actions. Start with the former. The simulation owns movement. The two free files have 43 actions each,
including a shared `A_TPose`. That gives 84 distinct action names besides the T-pose, many irrelevant to this fight.
Library 1 alone is sufficient to test a caster.

| Motion to try | Exact clip names in Standard |
|---|---|
| Stand, walk, run, sprint | `Idle_Loop`, `Walk_Loop`, `Jog_Fwd_Loop`, `Sprint_Loop` |
| Jump, air, land | `Jump_Start`, `Jump_Loop`, `Jump_Land` |
| Prepare, hold, release, recover | `Spell_Simple_Enter`, `Spell_Simple_Idle_Loop`, `Spell_Simple_Shoot`, `Spell_Simple_Exit` |
| React, die | `Hit_Chest`, `Hit_Head`, `Death01` |
| Optional attacks | `Punch_Jab`, `Punch_Cross`, `Sword_Idle`, `Sword_Attack` |
| Library 2 additions | `Sword_Block`, `Sword_Regular_A`, `Sword_Regular_A_Rec`, `Shield_Dash`, `Hit_Knockback` |

- Inspected both GLBs. Each has one skinned mannequin, 65 joints, 8,546 imported vertices, 13,743 polygons,
  two materials and no image files. Joint names, order, parents and all inverse bind matrices match exactly.
- Imported both into Blender 4.5.17 LTS with factory settings and auto-execution disabled. Muted the animation tracks
  and assigned each Library 2 action and its action slot to both rigs. Compared all 65 pose matrices at 0, 25, 50, 75
  and 100 percent of each action. Maximum absolute component difference was zero over 215 sampled poses.
  In this Blender version assigning just the action left the other rig's slot empty. Select the slot too.
- Also sampled deformed meshes for locomotion, casting, hits and death. This establishes that the clips load and move
  the mesh in Blender. It does not measure foot sliding, visual quality, combat timing or rendering in our engine.
- The free sets lack dedicated backpedal, left/right strafe, turn-in-place and stunned clips. Author short motions on
  this rig in Blender or retarget and test selected alternatives. A knockback that ends on the ground is a poor stun loop.
  Keep hit, step and release markers in data. The clips supply no ready-made mapping for our event names.

## Alternatives and additions

| Candidate | What the free files actually provide |
|---|---|
| [Quaternius Universal Animation Library 2](https://quaternius.com/packs/universalanimationlibrary2.html) | CC0. Add if melee is needed. Its separate `Mannequin_F.glb` has 65 joints and no actions. Bind matrices differ from the animated mannequin. Retarget and check contact. |
| [Quaternius Universal Base Characters](https://quaternius.itch.io/universal-base-characters) | CC0. Only the two **Superhero** full bodies occur in the Standard glTF set checked. Both have 65 matching joint names but different bind matrices and no actions. The advertised Regular bodies are absent in this download. |
| [Blender Studio Human Base Meshes](https://download.blender.org/demo/asset-bundles/human-base-meshes/) | Best fit for neutral anatomy. The bundle README and per-asset metadata mark the realistic adult male by Julien Kaspar and female by Dan Ulrich CC0. The file has zero armatures. Fit and weight a skeleton, then validate bends and hands. A separate text block refers to the CC BY Rain Rig. Do not apply the mesh licence to that rig. |
| [MakeHuman / MPFB](https://static.makehumancommunity.org/about/license.html) | Core artwork is CC0. Code and third-party additions have separate terms. No individual file verified here. Given LOOK's restriction on generated models, prefer an existing hand-authored mesh. |
| [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/tree/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures) | [CC0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/blob/672074b73ba276876a19e8816ecdc5241817ab47/addons/kaykit_character_pack_adventures/LICENSE.txt). Imported `Knight.glb`, 41 joints and 76 actions including `Walking_Backwards`, `Running_Strafe_Left` and `Running_Strafe_Right`. Useful motion donors after retargeting. The stylised knight does not match our neutral body. Imported `staff.gltf` and `sword_1handed.gltf` with their BIN and PNG sidecars. |
| [KayKit Character Animations](https://kaylousberg.itch.io/kaykit-character-animations) | Author offers free CC0 FBX and glTF animations. Blender source costs extra. Page checked only. Use if the previous options lack a needed motion. |
| [Kenney Nature Kit 2.1](https://kenney.nl/assets/nature-kit) | CC0 in the archive. Optional outdoor cover such as `Models/GLTF format/rock_largeA.glb`. Check silhouettes in grey. |
| [Game-icons.net](https://game-icons.net/about.html) | For distinct ability buttons, Lorc's [Fireball](https://game-icons.net/1x1/lorc/fireball.html), [Ice bolt](https://game-icons.net/1x1/lorc/ice-bolt.html) and [Sword clash](https://game-icons.net/1x1/lorc/sword-clash.html) are [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Keep titles, author, source links, licence, notices and changes in distributed credits. Use text labels initially if avoiding attribution work. |

## Gaps found before implementation

1. [Studio startup](../../apps/studio/source/engine/apps/studio/main.d#L63) still requires `local/wow.txt`. Even online,
   [skyOf](../../apps/studio/source/engine/apps/studio/world.d#L125) reads light tables. Supply sky, fog and light as our own data.
2. [loadFighter](../../apps/studio/source/engine/apps/studio/world.d#L193) assumes WoW's human model, clothing, grips, eye
   position and circle data. Let a body record select mesh, skin, skeleton, eye height, sockets and ring. Import glTF offline
   through `formats` and `cook` as [planned](../../ARCHITECTURE.md). Preserve the bind pose, convert axes and units once,
   and map joint roles. Start with `root`, `pelvis`, `spine_01`, `Head`, `hand_l` and `hand_r`. Check the upper-body mask
   while the legs run. A glTF node index is not our bone index.
3. [MotionSet](../../client/source/engine/client/view/motions.d#L57) requires all 36 motion entries. Give unused motions
   explicit fallbacks for the test body. Measure foot travel for `groundSpeed` and tune contact markers by hand.
   Normalise playback to the simulation. The 0.5 s `Spell_Simple_Shoot` clip must not add 0.5 s of spell delay.
4. [Screen loading](../../apps/studio/source/engine/apps/studio/screen.d#L30) assumes BLP and reads fonts from the same
   file source. Replace all referenced art including portraits, icons and target ring. Provide PNG decoding at import.
5. [Audio loading](../../apps/studio/source/engine/apps/studio/sound.d) already accepts [PCM WAV](../../formats/source/engine/formats/wav.d).
   The two sampled magic WAVs were 24-bit and both Kenney samples were Ogg Vorbis. Converted copies of `magic1.wav`,
   `spell.wav`, `footstep00.ogg` and `knifeSlice.ogg` to mono 48 kHz signed 16-bit PCM WAV. The engine's `readWav`
   decoded all four. Audition them in context before choosing cues.

**Proof for Step 4b.** Run two clients and the server on a computer with no WoW installation, no `local/wow.txt` and
no cached imports. Play one round with the new hero, body and map. Exercise running while casting, interrupted and
refused casts, hits, death and a new round. Check the hidden dependencies above and record every code change the swap required.

## Licence and download record

[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) allows modification, commercial use and redistribution
without a credit requirement. It does not settle trademark or personal rights. Keep a credit record even for CC0.
The three Quaternius listings and the [KayKit character](https://kaylousberg.itch.io/kaykit-adventurers) and
[environment](https://kaylousberg.itch.io/kaykit-dungeon-pack) listings declare no generative AI. Keep authorship evidence
with the selected files. Do not assume a licence proves how art was made.

At intake, download the chosen version from the creator. Compare it with the inspected copy, save the original licence
and record each adopted file, author, source, version, licence and edits in `assets/CREDITS.md` per [LOOK](../../LOOK.md#where-assets-come-from).
If the hash differs, inspect that version again. Keep required notices in the shipped credits.

The Quaternius and Nature ZIPs came from the [Atelier mirror](https://github.com/WaviestSun/atelier-packs).
The UI ZIP came from the [Kenney 2D mirror](https://github.com/bill2432/kenney-2d-mirror). All five SHA-256 values matched
their mirror manifests. This checks which files were tested, independently of the creator pages used for permission.
The Blender and artisticdude archives came directly from their listed sources. The shortlist itself contained no media.

| Archive as inspected | SHA-256 |
|---|---|
| Universal-Animation-Library-Standard.zip | `cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724` |
| Universal-Animation-Library-2-Standard.zip | `4008ea208a604773a2b2177d965f0f5d3195498b5bf838c3f5785d68e95f2a68` |
| Universal-Base-Characters-Standard.zip | `fdbf1804c90dfc1ea03e992bff7da2dfd1a79318e13270a660180f9308455f40` |
| kenney_nature-kit.zip | `fa7974a0d342bfe63c38664ba9f8ec1a4aab8ea25f099bdc56870e33588c4d9d` |
| ui-pack.zip | `a8a14a234911eb648c062622915c93e79e94e97cb7f9f375a70f6617f1174318` |
| human-base-meshes-bundle-v1.0.0.zip | `46a912c0524072ac3b78c35d5d2471df7b8df102394a050ca8cd7184e3393648` |
| rpg_sound_pack.zip | `f80754a9c04854e30c9da89d0186540ad097309d98b41387b6e83029e2601421` |
