# Audit 11: sound, spell visuals and the feel of combat

How WoW 3.3.5a sounds, shows spells and answers a key press, what we take from it, and how we judge whether our own fight is fun.

References: **WC** = `wow-dev/WoW/Source`, **WE** = `wow-dev/Engine/Source`, **FX** = WoW's interface files, **DBC** = the client tables. **GP**, **AR**, **SV**, **LOOK** are
our documents. `Spell_C` = WC:Magic/MagicClient/Spell_C.cpp; `Unit_C`, `UnitCombat_C`, `Missile_C`, `Player_C` are in WC:Object/ObjectClient;
`SI2…` = WC:SoundInterface/SoundInterface2…. **[guess]** marks what I did not find in a source. Audit 6 already covers tab targeting (14), camera (15),
frames and text (17), sounds (22) and visuals (23); this document adds detail and does not repeat them. RTT = the time to the server and back.

## Summary

1. **WoW predicts very little.** At the press it starts the click sound, the casting pose with its looping sound, and the global cooldown. **The cast bar, the swing of an
   instant attack, the cooldown and every result wait for the server.** GP §4 shows the cast bar at once, and LOOK wants an attack on the next frame. Both go further than WoW.
   I think both are right, but they need rules WoW has no answer for (section 5).
2. **Most mistakes are answered without the server.** Cooldown, power, range, stun and movement are checked in the client, and a refused press sends nothing.
3. **A missile never decides anything, but lands on time.** It leaves the hand late, so it flies faster, at most twice as fast.
4. **A melee number waits for the blade to touch.** Health and the combat log do not.
5. **Sound is mostly about what is *not* played:** small limits per group, three copies of one sound, no immediate repeats.
6. **Wrath could chain casts.** A second request could reach the server before the first finished. Our 400 ms window is a tuning choice. See [the build 12340 evidence](spell-queue-335a.md).

## 1. Sound engine

| Subject | WoW | Where |
|---|---|---|
| Voices | 32 mixed at once by default; warns above 64 | SI2_CVar.cpp:145-271; WE:SoundEngine/SoundEngine.cpp:3340-3374 |
| Volumes | Effects 1.0, music 0.4, ambience 0.6. Silent in the background | SI2_CVar.cpp:145-271 |
| Device buffer | 4 blocks of 1024 samples: up to 93 ms at 44.1 kHz | SoundEngine.cpp:3399-3445 |
| Listener | 2 yards behind and 4 above the **character** by default, turned as the *character* is; a setting moves it to the camera | WC:Ui/WorldFrame.cpp:2017-2061 |
| Loading | WAV up to 1 MB is kept in a 16 MB cache. Larger files and every MP3 are streamed | SoundEngine.cpp:2880-2945 |
| Volume of a voice | own × fade × group × ducking | SoundEngine.cpp:1515-1540 |
| Inaudible voices | A voice that gets no channel for 400 ms is stopped, unless it streams | SoundEngine.cpp, KillVirtualSounds |

**Limits.** There are 18 groups (SI2.cpp:38-80). At the limit the **new** sound is dropped and nothing is cut off.

| Group | At once | Group | At once |
|---|---|---|---|
| Spoken error | 1 | Weapon hit and parry | 4 |
| Weapon swing | 2 | Own footsteps | 4 |
| Others' footsteps | 6 | Music, ambience, general effects | No limit |

Besides that, **one sound kit plays at most 3 times at once** (SI2Internal.cpp:178-190); the extra ones are muted, not stopped.

**Priority** decides who keeps a channel when all 32 are used (lower wins). Ordinary 128, own footsteps 115, own combat and missiles that concern you 110. A sound
that has started moves from 128 to 127, so it beats an equal newcomer (SoundEngine.cpp:2581-2591).

**Distance** (SoundEngine.cpp:528-545). Full volume to `min`; then `min / (4 × (d − min) + min)`; a linear fade over the last tenth; silence at the cutoff. The usual spell has
min 8 and cutoff 45 yards. That is steep: 0.33 at 12 yards, 0.20 at 16, 0.14 at 20, 0.08 at 30. **A mage at 30 yards hardly hears the target being hit.**

**Variation.** A kit has up to ten files with weights. Files are drawn like cards from a bag, and the last one is not repeated at once (SI2.cpp:68-175). Flags add a random
pitch of 0.85 to 1.15, a random volume of ±0.15, looping, and "not while one is playing". In the DBC 126 kits vary pitch and 76 refuse duplicates. 9,064 of 12,941 have one
file, and 1,310 have three.

**Ducking** (SI2AdvancedKitProperties.cpp). A kit may lower effects, music and ambience while it plays, typically in 1 s and back in 3 s, within an inner and outer
radius so it does not flicker. The lowest value wins. 1,369 of 1,641 advanced rows lower effects. It is used for speech and events, never for combat.

**Music and ambience** (SI2ZoneSounds.cpp:301-311, 419-426, 576-640). Ambience crossfades in 5 s and music in 4 s. Between tracks there is a random silence from the table,
with day and night versions. A zone's opening piece has a cooldown in minutes.

**Formats.** SoundEntries names 23,543 WAV and 2,195 MP3 files. I read the headers of all 965 files in `Sound/Spells`: 932 are 16-bit mono at 22,050 Hz, 28 are stereo, and
19 use 44,100 Hz. Median length 3.0 s.

## 2. Which sound an event makes

**Footsteps** (SI2Footsteps.cpp). Footstep set of the body × ground type gives a kit: 23 sets, 12 types, 217 rows, with a second kit for shallow water. Your own are not
placed in the world and play at 0.65 volume. The moment comes from the animation.

**Weapons** (SI2Combat.cpp).
- *Swing:* light, medium or heavy × critical: six kits (233-238). Half volume when the hit is weak.
- *Impact:* weapon type × metal or not × what it struck (flesh, chain, plate, metal or wooden shield, parry on metal or wood, wood, stone, other) × critical. A dagger on flesh is
  1151, critical 1152, chain 1149, plate 1155.
- *Miss:* 7080 one-handed, 7081 two-handed, played at the attacker. *Absorbed:* 3334.

**Spell sounds** come only from the visual kits (section 3).

**Errors** (WC:Ui/GameUI.cpp:3020-3085; SI2VocalErrorSounds.cpp:33-60). Each error has a text and *either* an interface sound *or* one of 68 spoken lines, by race and sex. A new line is
dropped while one is playing. Two further limits:
- The same spell failing for the same reason within 3 s gives no text or voice, but still the fizzle (Spell_C:6360-6366).
- "Too far away" and "facing the wrong way" for auto attack repeat every 4 s while true (Player_C:1018-1027).

**Interface sounds.** Press accepted: 906 for spells, 905 for abilities, the same quiet click. Target chosen: 873; lost: 684. Refused: a fizzle per school, 1424-1428, volume 0.69.

## 3. Spell visuals

**Structure.** A spell names a visual. A visual names a kit for each moment, and a missile. A kit has a start animation, an animation, effects on head, chest, base, hands,
breath, weapons and three free points, a sound, a camera shake and up to four special procedures.

| Moment | Starts | Ends |
|---|---|---|
| Precast | **At the press** for yourself; when the server's start arrives for others | The launch or failure |
| Cast | The server's launch | The animation's end |
| Impact | At launch if speed is 0; otherwise when the missile arrives | By itself |
| State, state end | The aura is shown | The aura ends |
| Channel | The channel begins | The channel ends |
| Area | Delayed by distance ÷ speed (Unit_C:2099-2150) | Duration |

DBC counts: 9,406 visuals, 8,663 kits (4,680 with sound, 336 with shake), 3,965 effects, 1,803 visuals with a missile, 204 scripted flight paths, 78 shakes.

**Missile.**
1. Created when the launch arrives, but held until the animation's release event. If that does not come, it leaves after 2 s, or as soon as no cast animation runs (Unit_C:833-850).
2. On release: time left = distance ÷ speed − time since the launch. Speed = distance ÷ time left, at most double (Missile_C:2065-2085).
3. Each frame it turns towards a point on the target, or 0.75 of its height, leading by half the target's velocity (Missile_C:591-694).
4. A dodge or block animation starts early, so that its middle meets the missile.
5. On arrival: flinch, impact kit, state kit if the aura is there, and "Miss" or "Resist" if it failed (Missile_C:1519-1565, 1862-).

**The damage number is not tied to the missile.** It comes with the server's damage packet. Both use the same distance and speed, so they usually meet, but a target that moves
or uneven latency separates them. With our `Damaged` event we can join them properly.

**Camera shake** (WC:UIUtil/Camera.cpp:4031-4105). A decaying sine per axis, weaker with distance; only the strongest per direction counts. **None of our 21 spells shakes the camera.**
WoW makes these fights readable without it, which supports LOOK.

### Living weapon, step 4d1 part 2B

`Unit_C.cpp`, `HandleAnimEvent` and `UpdateDisplay` release missiles on a casting event or on fallback.
`Missile_C.cpp`, `FireMissiles`, `UpdateImpactPos` and `HitTarget` account for release delay, lead the target
and play impact. The free clip starts extended. Its left hand reaches 0.772 yards forward at frame 3,
the first sample after the 90 ms blend, so our release is at 100 ms. WoW keeps its own 200 ms marker.
Our hit message ends flight even on a moving target. A miss flies on and fades over the crystal and tail length.

`Spell_C.cpp`, `PendingSpellCast::OnSpellGo` plays zero-speed impacts at launch. For ordinary swings
`UnitCombat_C.cpp`, `HandleCombatAnimEvent` calls `PlayVictimRound` at contact. Our marked abilities
reserve their own swing and hit by a per-body serial. The earlier of contact and confirmation waits for
the other for the landing cue, flash and reaction alone. Losing the motion releases a confirmed result.
`Unit_C.cpp`, `AddAuraEffect` and `RemoveAuraEffect` use the state and state-done kits. The periodic
message in `UnitCombatLog_C.cpp`, `CombatLog::HandlePeriodicAuraLog` supplies feedback. Our tick flashes
and crystal lighting use actual periodic hits. All our visual dimensions and times are in the kit rows.

Our launch kit for a ring reads the rule's radius once. Only the affected body's foot crystals scale
on a critical hit. The client's existing aura slots determine which shapes survive a refresh or an
arrival in sight. Ten plates close in 200 ms. The existing removal reason chooses 24 fragments for
a spent shield or a 300 ms fade on expiry. A stop caused by the matching interrupt launch scatters
20 fragments only if there was a charge kit. They use that charge's colours.

**Revisions after review.** On load, `formats.motion` translates the three missile events in
`CGUnit_C::HandleAnimEvent` to `releaseLeft`, `releaseRight` and `releaseChest`. The free import
uses `releaseLeft` at frame 3. Comparing the cooked bytes found only the marker string and its
length changed. The one-second limit still applies to unanswered predictions and missing melee results.
For a confirmed missile the client first allows the launch flight time from `game.launch.flightTime`,
including the five-yard minimum and rounding up to whole ticks. That wait is ours. It never delays a result.
The last drawn landmarks follow the unit when its number changes, before the next picture fills them again.

The sweep interpolates the hand and tip with four extra points per interval, keeping the blade
length through the turn. Only the outer edge tears. Both strikes use the same contact flash.
The 0.8 × 0.24 yard crystal trails 1.2 yards. Attached crystals draw at full light and on each
tick use 1.5 times the light and 1.2 times the size for 200 ms. These values are ours.

The load-time fit uses the strongest bone weight of each visible vertex, the hand attachment
chains and the torso roles. It includes the worn shape selection and separate shoulder meshes.
Both sets supplied all ten parts. Each plate rises 0.02 yards at its centre, comes from 0.5 yards
out over 200 ms and keeps 0.05 yards of clearance from its measured surface. The five tendrils
follow the posed ankles and knees, rising over 150 ms and sinking over 200 ms. Plate and segment
centres sort together by camera depth before flashes. Only front faces go to the renderer.

One six-sided tendril takes 15 × 6 × 6 vertices plus 6 × 3 at the point. Ten bodies with five each,
ten six-triangle plates each, five upper and three foot crystals each and one tick flash each give
10 × (2,790 + 180 + 192 + 288) = 34,500 vertices before culling. With three simultaneous sets
of upper crystals and their tick flashes the count is 42,660. Further ticks can still add flashes.

**After review, ten bodies in both views.** Same free setup as below, alternating the two builds
over three runs each. The 540 samples per build include four simultaneous auras and one tick flash
per body in the test driver's snapshot. Before, at `468e603`, median and 95th percentile were
21.046 and 23.659 ms. After, 22.214 and 24.470 ms. The revised pass submitted 19,800 to 19,965
effect vertices per view after culling. Slash and Rend were also checked at 30 and 60 frames
per second. Both views of Beam, Impale, Pin, Burst and Lash matched `468e603` byte for byte in
both sets, including audio. All 214 Rogue and Mage files still matched.

**Original B2 measurements at `468e603`.** For one set per body we drew 5 × 24 upper crystals, 3 × 24 foot crystals, 5 × 8 × 6 tendril vertices
and 10 × 6 plate vertices. That makes 492 vertices per body or 4,920 for ten. A simultaneous tick
adds 32 × 9 per body, for 7,800. If all shields break on the tick, replacing each set of plates with
24 × 6 fragment vertices gives 8,640. These counts describe the stated combination. Additional
attackers can add up to two more sets of upper crystals per body and each tick still plays.

**Client checks.** Both Studio views used the gate and matches over the in-memory connection in each
content set, directly and with 100 ms delay each way and 2% simulated loss. All eleven casts were accepted.
The 214 Rogue and Mage files matched byte for byte. Both views of Beam and Impale matched `8b49412`
in both sets, picture and audio. In the full free duel all ability results and the winning step matched.
Some auto-attack results appeared on different frames around the changed motions and reserved markers.
The auto-attack outcomes and amounts were the same.

**Original B2 frame time in milliseconds per view, free set.** Release builds on the same private display at
960 × 540 with four llvmpipe workers. Times include client update, mixing, HUD, rendering and pixel
readback. The duel uses the clip's inputs, with 2,670 samples from the first press through both views
of the win. The stress tests add Infest, Bind, Harden and the slow to every visible body in the test
driver and keep the tick flashes lit. Three runs of 90 frames from two views give 540 samples per case.
Both measured views contained ten bodies in every ten-player run and drew 7,800 effect vertices each
after the change. The stress combinations are synthetic. Tail times varied between runs.

| Case | Median at `8b49412` | Median with B | 95th at `8b49412` | 95th with B |
|---|---:|---:|---:|---:|
| Full duel | 11.994 | 11.555 | 17.662 | 20.705 |
| Two players with all four auras | 11.491 | 11.770 | 14.539 | 14.106 |
| Ten players with all four auras | 21.214 | 22.051 | 34.566 | 24.363 |

#### Receive order and interrupt comparisons

**Accepted 20 December 2026.** WoW's `NETEVENTQUEUE::Poll` visits queued messages in order.
`NetClient::HandleData` passes each to `ProcessMessage` in `Net/NetClient/NetClient.cpp`. In our
protocol `CombatHit` and `CastEnded` share the ordered reliable channel. Through `f9cfef6`,
`MatchView.events` emitted every cast ending before any hit in the same read. Now `ClientState`
records how many hits precede each ending in `Picture.hitsBeforeEnd` and clears it with `ended`
at each step. The view emits those hits before that ending and the remaining hits afterwards.
A sort by tick alone would lose the order within a tick.

At 30 yards Shard takes 48 ticks. The launches in the regression test are at 41 and 117.
If hit 89 arrives with launch 117, it must finish the first flight before the new launch can
retire an overdue missile. Otherwise the first hit consumes the new flight. Both views keep the
second flight through tick 164 and show its impact at 165. With hit 89 omitted, only the second
impact plays. A separate test interleaves three hits and two endings on one tick and checks the next read.

**Why the interrupt recordings changed.** In `game/launch.d`, `land` emits `SpellLanded` before
running effects. In `game/effects.d`, `interrupt` calls `stopCast`, which emits `CastStopped`.
The previous replay showed the stop before the hit. Receive order puts the hit first, as the rules do.
The landing cue now precedes stopping the cast loop and playing the fizzle. The reviewer independently
confirmed the same sounds play on the same frame. `Mixer.fill` adds voices into floating-point samples.
Changing the order of addition changes rounding. The largest absolute sample difference was
2⁻²³ (−138.47 dBFS, or −138 dBFS rounded). This measurement sets no tolerance.

| Replay | Files that changed from the original in each set | Differing float samples in views 0 and 1 | Peak difference |
|---|---|---:|---:|
| Kick against Frostbolt, `free-interrupt/` | `trace`, `0.f32`, `1.f32` | 5,534 and 5,215 | −144.49 dBFS |
| Kick against Frostbolt, `wow-interrupt/` | `trace`, `0.f32`, `1.f32` | 18,834 and 16,659 | −138.47 dBFS |
| Lash against Beam, `effects/free-prooflash/` | `0.f32`, `1.f32` | 4,198 and 5,885 | −144.49 dBFS |
| Lash against Beam, `effects/wow-prooflash/` | `0.f32`, `1.f32` | 15,541 and 18,282 | −138.47 dBFS |

Only frame 86 of each Kick trace changed, in both views. The other 208 of 214 Rogue and Mage files
matched. All 20 effect picture streams and all 16 audio streams for Beam, Impale, Pin and Burst matched.
These ten files are the entire accepted difference.

**Separate baseline.** The [receive-order manifest](receive-order.sha256) lists all 214 Rogue and Mage
files and all 40 effect streams. The local copies are in `local/compare/original-order/` and
`local/compare/receive-order/`. The original `before/`, `all.sha` and effect manifests are unchanged.
Compare the full file list and every SHA-256 digest, including both interrupt traces and every audio
sample. A fresh replay must match exactly. Recordings stay local.

#### Which press owns a timed strike

In 3.3.5a `Spell_C.cpp`, `PendingSpellCast::OnSpellGo` calls `HandleSpellFailedOrGo`, which
checks both cast count and spell before clearing the current cast. Predicting an instant
strike is ours. Only the press that started the prediction may undo it.

Our `area.d`, `tell` sends the owner's successful answer just before the start or the instant
launch on the same ordered channel. Associate these on receipt, before separating a batch
into answers and events. Keep the request on a running cast through a target refresh in
`refresh`. Re-entry starts with no associations. Inherited casts have request zero.
A repeated press still reaches the server. It cannot restart a pending timed strike or
take over its trail. The server alone decides whether the second press gets a launch.

#### Stored uses and the connection header

The [rhythm manifest](rhythm.sha256) records the 254 files from the part 3 rules before the display
change. Adding `uses` and `rechargeMs` to `Cooldown` changes the eight protocol bytes in `Hello`.
In the old direct, delayed, close and interrupt traces of each set, replacing only bytes 0–7 of both
`Hello` sends from `53 f9 ba 22 6b e9 a6 db` to `21 29 49 c8 7d 2d 5b dc` reproduces each complete new
trace's SHA-256. The other 206 files and all 40 freshly recorded effects streams match the receive-order
manifest exactly. Keep both sets of recordings and manifests. Use the complete new hashes without any
substitution for future comparisons.

Printing a whole `SlotView` would change every bar and return line just because the type gained fields.
The local recorder now writes `there`, `picture`, `usable`, `lacksPower`, `tooFar`, `cooldownLeft` and
`cooldownTotal` by name in the original order and format. Before adding the guard it reproduced all 214
files on `a6da852` against `receive-order.sha256`, then all 214 on `6d43f0b` against `rhythm.sha256`.
For the display run it also checks all twelve slots on every frame in each view. A lit button or a
non-default stored count on Rogue or Mage stops the recorder. Nothing edits the recorded traces.

### Living weapon, step 4d1 part 2A

Read in `Magic/MagicClient/Spell_C.cpp`. `SpellVisualsHandleCastStart` starts the precast kit.
`HandleSpellFailedOrGo` checks the cast count and spell before `ClearSpellCastState` removes it.
`PendingSpellCast::OnSpellGo` plays the cast kit and `PlayImpactVisual` picks the caster or target impact kit.
In `Object/ObjectClient`, `CGObject_C::PlaySpellVisualKit` in `Object_C.cpp` uses chest attachment 34 and
`CGUnit_C::PlaySpellVisualKit_HandleWeapons` in `Unit_C.cpp` uses 1 for the right weapon.
`UIUtil/Camera.cpp`, `CGCamera::RunShakes` and `AddShakeOffset`, keep the strongest per axis and decay a sine.
The user's version confines shake to the two participants and adds the brief animation pause. The client
does not wait for a marker to change health or accept input. The agreed 100 ms swing and 500 ms maximum hold
are ours. Attack1HPierce has swing and contact at 200 and 300 ms (audit 7). The free sword thrust
uses frames 10 and 13 at 30 Hz, or 333 and 433 ms. Both use the sword hand.

The [effect rows](../../data/classes/kit_effects.txt) use the user's colours and our dimensions. Beam grows from
0.25 to 1.1 yards, goes dark for the last 100 ms and fires a 0.7-yard ray for 400 ms. Impale trails the blade
for 200 ms at 0.35 yards wide. Both use a two-yard flash for 150 ms and 20 fragments. A critical hit scales
the impact size and light by 1.3. The [kit rows](../../data/classes/visual_kits.txt) restart an 80 ms pause
and give both participants 150 ms of shake with a 0.05-yard peak amplitude before decay and local scaling.

A shield leaves the hit event intact. A miss, dodge, parry or immunity shows the attempt alone.
For a timed strike the marker releases the landing cue, flash and target's flinch together. The
[Studio checks](../../apps/studio/test/engine/apps/studio/test/effects.d) compare the actual head position
against the existing critical flinch at contact and on each of the next twelve frames at 60 Hz. At 200 ms
the target's head must still differ from the idle pose. Offline animation, model and sound keep their
batch order, including for spells without any kit.

**Frame time, measured on the development machine.** Both clients used a real match over the in-memory
connection, three runs per build and set. The caster started at step 46, the melee at 78. Beam and a critical
Impale landed together at step 169. Each sample covers one Studio view, including update, audio mixing,
HUD, drawing and pixel readback. The renderer used 960 × 540 with four samples and llvmpipe software rendering on
a private X display with four worker threads. These times describe this test setup. The capture for judging
timing used the same 60 Hz simulation and omitted the HUD.

Milliseconds per view, before at `641366c` and after with both kits. Full runs include steps 46–225
(1,080 samples per cell). The 400 ms from impact includes steps 169–192 (144 samples per cell).
The 95th percentile uses the nearest rank.

| Set and interval | Median before | Median after | 95th before | 95th after |
|---|---:|---:|---:|---:|
| free, full | 14.51 | 14.52 | 24.18 | 26.11 |
| wow, full | 15.49 | 17.72 | 27.04 | 33.48 |
| free, from impact | 14.62 | 13.97 | 19.20 | 18.22 |
| wow, from impact | 15.74 | 19.77 | 23.83 | 37.17 |

Keep the slow third `wow` run in the result. Its median was 23.84 ms, compared with 16.16 and
16.84 ms for the other two after the change. These measurements include machine load and readback.

### The 21 spells of the slice

All visual kits here have shake 0. Sounds have min 8, cutoff 45 and volume 0.8 unless noted. `a` = animation id, `s` = sound kit, `L` = looping, `×n` = variants. "–" = nothing.

| Spell | WoW id | Speed | Visual | Precast kit | Cast kit | Impact kit | State, missile, other |
|---|---|---|---|---|---|---|---|
| fireball | 42833 | 24 | 67 | 30: a51 s702 L | 38: a53 s1484 | 286: a9 s1507 ×4 | Missile model 365, s3011 L |
| frostbolt | 42842 | 28 | 13 | 194: a51 s20 L | 202: a53 s2559 | 4991: a9 s7 ×6, vol 0.6 | Missile 4807, s3013 L. State 3531: head, tint |
| ice_lance | 42914 | 38 | 7906 | – | 202: a53 s2559 | 6769: s10009, min 10, cutoff 50 | Missile 3074, s3256 (silent) |
| fire_blast | 42873 | 0 | 143 | – | 38: a53 s1484 | 728: a9 s1507 ×4 | – |
| frost_nova | 42917 | 0 | 17 | 195: a52 s703 | 160: a54 s3076 | – | State 285: s1502, ice at feet |
| counterspell | 2139 | 0 | 239 | 266: a52 s3136 | 730: a53 s1641 | 381: s3227 | – |
| ice_barrier | 43039 | 0 | 4302 | 199: a52 | 207: a54 s2559 | – | State 3672: s6616 |
| arcane_power | 12042 | 0 | 4370 | 223: a52 s3087 L, vol 0.6 | 224: a54 s2560 | – | State 3769: s35 |
| icy_veins | 12472 | 0 | 10148 | – | – | – | State 10991: s12221 ×6 |
| ice_block | 45438 | 0 | 4325 | 195: a52 s703 | 203: a54 s2559 | – | State 3709: s29, animation frozen |
| sinister_strike | 48638 | 0 | 253 | – | 399: a17 s3091 ×5, trail | 3049: s5530 | – |
| eviscerate | 48668 | 0 | 671 | – | 733: a57 s3091, trail | 393: s3133 | – |
| rupture | 48672 | 0 | 250 | – | 394: a57 s4474 | 220: s3134 | – |
| kidney_shot | 8643 | 0 | 679 | – | 738: a85 s3091, trail | 423: s3323 | State 349: a14 (stunned), swirl |
| cheap_shot | 1833 | 0 | 266 | – | 411: a17 s3091 | 423: s3323 | State 33: a14 (stunned) |
| kick | 1766 | 0 | 90 | – | 162: a95 s48 | 133: a10 s7674, min 20, cutoff 60 | – |
| stealth | 1784 | 0 | 184 | – | – | – | State 312: s3325, opacity 0.3 |
| vanish | 26889 | 0 | 255 | – | 404: a54 s10895 | – | State 312 |
| sprint | 11305 | 0 | 6 | – | 395: s3339 | – | State 697: ribbon |
| evasion | 26669 | 0 | 72 | 266: a52 s3136 | 425: a54 s2560 | 130: s10010 | State 3450: opacity 0.5 |
| slice_and_dice | 6774 | 0 | 254 | – | 416: a16 s3112, trail | – | – |

What the rows teach:
- **Reuse.** Kits 38, 202, 195, 266, 312 and 423 serve several spells; sound 3091 serves four attacks. About 45 kits and 35 sounds cover everything.
- **Every control effect shows on the body:** the stunned pose, ice at the feet, a frozen animation. Those are rules made visible, not decoration.
- **Interrupts sound different from everything else**, and kick is heard furthest. That is worth keeping.
- Precast pose by kind: a51 with a target, a52 without; release a53 and a54.

**Original neutral proposal, superseded by LOOK for the living weapon.** Keep the kit, with its animation, sound and state pose. Put effects and procedures behind one switch, off. The missile needs a shape, or fireball's 1.5 seconds of flight
cannot be seen: one plain grey sphere. Freezing, tinting and opacity stay, because they tell the player a rule.

## 4. From key press to answer

Time 0 is the action, with RTT 100 ms. The default WoW action button acts on key release (audit 10 §6). Studio acts on key down.

| Time | Fireball in WoW | Sinister strike in WoW | Ours, proposed |
|---|---|---|---|
| 0: refused here | Text or voice, fizzle, **no packet** | Same | Same |
| 0: accepted | Click, casting pose and loop, global cooldown, request sent | Click, global cooldown, request sent. **No swing** | The same, **plus cast bar, plus the swing** |
| ~50 + tick | The server starts the cast | The server hits | Same |
| ~100 + tick | **The cast bar appears** | **The swing starts**, cooldown starts, power changes | The bar's end is corrected; the real cooldown starts |
| ~300 | | The impact sound; the number | The blade touches: sound, number, flinch |
| 100 + cast | Launch; the missile leaves the hand a little later | | Same |
| + flight | Missile lands; the number arrives with the packet | | One moment: both together |

**Checks before sending** (Spell_C:8168-8546; Unit_C:15866-16130): alive and in control; a pending repeat can be rejected on cooldown or for specific spell flags; reagents, combo points, range; then cooldown and global
cooldown, power, stun, silence, fear, movement, form, stealth. **Line of sight and facing are not checked here**; I found only the server's answer for them. Ours has one function for both
sides, so it can check them too (GP §4).

**Sending** (Spell_C:7627-7865). Dismounts or stands up, sends a counted request, starts the precast kit and the global cooldown, 1.0 to 1.5 s after haste (6048-6088).

**The server's start** (Spell_C:919-1105). The bar begins when the packet arrives, with the server's duration. It is therefore one RTT late but **ends when the launch arrives**, give or take uneven latency, so it hardly
ever fills and then waits. **The launch** (1745-2400) starts the cooldown, plays the cast kit, and sets power to the server's value. Between packets, power regenerates locally (Unit_C:17890-17945).

**Refusal** (Spell_C:1638–1676, 6251–6695, 1249–1316). A failure can give an error and fizzle. Server refusal can clear the attempted
spell's start cooldown. The default bar checks the cast ID before showing failure or interruption (FX:CastingBarFrame.lua:119–152).
A failed follow-up leaves the first bar running. A successful cast ends with a green flash.

**Cancelling by moving** is local: the cast ends at once and the server is told (Spell_C:5600-5615). Pushback sends the new delay, and the bar jumps back.

**Early requests.** A matching global cooldown can block sending. Once it expires, the client can send another request
while a longer cast is still running [W1]. A too-early request can fail. The next visible timed cast starts its own bar on the server's start.
See [the spell queue audit](spell-queue-335a.md) for what Blizzard confirmed, the timing estimates and the later Cataclysm change.

**Auto attack** (Player_C:4599-4675, 8266-8330; Unit_C:17151-17342). Pressing attack, or any melee ability, sends "attack" and selects the target. With no target, the nearest enemy is
chosen. Nothing swings until the server reports a swing. An enemy that attacks you becomes your target if you have none.

**A swing arriving** (UnitCombat_C:525-690). The result is stored and the animation starts. The swoosh, the parry pose and the hit each wait for their own event in the animation; the hit releases
sound, flinch and number. If another swing arrives first, the old number is shown at once. Health and the log do not wait.

**Movement.** Your own character starts and stops on the next frame and is never corrected. Others are moved towards their reported path, and guessing ahead fades after 500 ms (audit 3 §1; WC:Object/Movement.cpp:520-605).
Ours also moves at once, but is corrected (SV "Movement").

**Latency shown.** The average of the last 16 pings, one every 30 s (WC:Net/NetClient/NetClient.cpp:313-341, 634-659); the bar is green, yellow above 300 ms and red above 600
(FX:mainmenubarmicrobuttons.xml:338-358). The cast bar shows nothing about it. Latency otherwise only corrects some thrown missiles (Spell_C:7598-7605).

**Floating text**

| | Over the enemy | Beside your own character |
|---|---|---|
| Where | WC:Game/GameClient/WorldText.cpp:36-58; Unit_C:15041-15112 | WoW's combat text addon |
| Shows | Only damage from you or your pet | Damage taken, healing, control; each kind can be turned off |
| Life | 1.5 s; in 150 ms; fades from 760 ms | 1.9 s; fades from 1.3 s |
| Ordinary | Rises 2 yards. White for auto attacks, yellow (FFDE00) for spells | Scrolls; red for melee, purple for spells |
| Critical | Does not rise, font 1.5 times larger, swells to double at 150 ms and back by 300 ms | 30 to 60 points in 50 ms, back by 200 ms |
| Crowding | Placed on a grid so numbers do not cover each other | At most 20 lines |

## 5. What we should do about prediction

**Cast bar: predict, then correct the end, never the start.** On `CastStarted`, keep the filled part and stretch the rest so the bar is full when the launch is due to *arrive*. At 100 ms that makes a 3 s cast
about 3% slower, which nobody sees, and the bar still never waits when full. Without the stretch it is full one RTT early, and a player who then moves cancels their own spell.

**Repeated presses (ours).** In `Spell_C.cpp`, `StartSpellCastVisuals` (919–972) sets the UI cast for a positive cast time on
the start packet. The check for a pending spell (8358–8370) can discard a repeat during cooldown. Our first bar is visible even
before that packet. While it runs, send a permitted follow-up with its own request number but wait for acceptance before showing
it. This also applies to the 400 ms queue. A dropped or refused follow-up leaves the running cast alone.

**A press on the first ready tick (ours).** The server handles new commands before it tries the queue (`game.step`).
A client can predict a ready press that the server queues because their clocks disagree. If a newer request starts
a cast first, show that confirmed bar and global timer ahead of the older queued prediction. Keep the older request until its own answer arrives.
Pause its bar at the progress shown when the newer key was pressed. Otherwise a longer intervening cast could leave the queued bar full at the start.
An instant that starts a global cooldown can also keep the older request waiting. Pause the prediction once, even across several such instants.
An instant outside the global cooldown leaves it alone.

**Several ticks at once (ours).** After a retransmission the same read can bring the start and several later server ticks. Shorten the confirmed bar and global cooldown
to at most the time left at the newest tick. Keep the filled part. A repeated deadline cannot extend either timer. Leave unanswered presses alone.
Damage can still push the cast back on its launch tick. WoW shifts both times (WC:Object/ObjectClient/Unit_C.cpp:15637, `DelayCast`).
Our bar can change speed after confirmation. Measure the progress lost to pushback at the rate set on confirmation, even when only a fraction of a frame
remains. Then fill the rest by the new deadline.

**Instant attack: predict the animation and swoosh, never the result.** Start on the next frame if the local check passes.
- *Answer before contact* (normal): impact sound, flinch and number at contact.
- *Answer after contact:* the swing finishes without impact; the impact plays when the answer comes.
- *Refused:* blend back within 100 ms [guess], with the error. If refusals after a passed check exceed 2% of presses at 100 ms, the local check is wrong.

**Truth is never delayed.** Health, death, auras and the log follow the event at once. Only number, sound and flinch wait for contact, for at most 200 ms [guess]. Otherwise a player decides on old health.

**Two things at one tick.** The old servers handled actions between players in 400 ms groups, so two mages could polymorph each other [W2, W3]. Classic shortened that to 10 ms "to behave in a more
responsive way" [W2]. We never group. Within one tick the order must be fixed and fair, not the order of unit ids.

## 6. Why it feels responsive: evidence and opinion

**Evidence**
- Third-person avatar games lose little performance up to about 500 ms of latency, first-person ones only to about 100 ms [W4]. Choosing a target, not aiming, is what makes WoW tolerant.
  This concerns *performance*, not how it feels.
- People notice a difference of about 49 ms between a press and its sound when there is no other delay (37 people) [W5]. WoW's sound buffer alone may use more than that.
- Close fights are enjoyed more: 69% wanted to replay the game they won narrowly, not the one they won easily [W6]. A working paper on millions of League of Legends
  matches found that suspense raises the chance of playing again [W7, summary only].
- Extra visual effects: mixed results. Too many are reported as tiring [W8, summary only]. This does not contradict testing without effects.

**Blizzard's own statements** (not measurements)
- "Control is king": Rob Pardo kept mounts appearing at once and refused an animation where the horse runs up, because it took control away [W9].
- A Warcraft developer: answer with sound and animation at once, and leave the simulation alone [W10]. The click and the casting pose are the same idea.

**My reading** [guess], in order of importance: movement obeys instantly; every press is answered at once, also when refused; a steady 1.0 to 1.5 s beat hides 100 ms of latency;
number, sound and flinch arrive together; instant spells can be used while running. Cast bar prediction is not on the list, because WoW lacks it.

## 7. Is the fight fun?

LOOK's "When this ends" has five points. Point 5 is tested by machine. The rest, made measurable:

**Who.** Never the author as a subject. Round A: **6 people who have played arena in WoW or similar**. Round B: 6 who have not. Six finds most problems; opinions as percentages need about 100 [W11],
so we count behaviour and read the answers as reasons, not statistics.

**How.** Pairs with equal gear. 5 practice rounds, then 20 counted, changing class every fifth round. Then say: "We are done. The room is yours for 20 minutes." Other games are open on the
same computers. Nobody asks for another round. Six people give 60 counted rounds.

**Before any of this,** a feel check with 3 people, blind, at 0, 50, 150 and 250 ms of added latency: "did it obey you?", 1 to 7. It must not fall by more than 1 at 150 ms.

| LOOK | Measured | Pass | Fail: stop and change the rules |
|---|---|---|---|
| 1. Another round | Rounds started in the free 20 minutes | At least 4 of 6 play 3 or more | 2 or fewer |
| 2. Know why they lost | After each loss: "Why?" in one sentence. Someone else compares it with the last 10 s of events | 70% right | Under 50% |
| 3. Real choices | Share of the most common first four abilities, per class | Under 50% | Over 70% |
| 3. Real choices | Most common next ability in one situation (own and enemy control, health thirds) | Under 70% | Over 85% |
| 4. After 20 rounds | "I want to keep playing", 1 to 7, at rounds 5, 10 and 20 | Median at 20 is 5 or more, and at most 1 below round 5 | Below 4 |
| Fair | Wins of one class in 60 rounds | 35 to 65% | Outside 25 to 75% |
| Close | Rounds won by the one who had less health halfway | At least 25% | Under 10% |
| Length | Median round | 30 to 120 s | Under 15 s or over 4 min |
| Control | Share of a round when the loser could not act | Under 35% | Over 50% |
| Answers | Press to first changed frame, 95th percentile | 50 ms | 100 ms |
| Clear | Refused presses, without global cooldown | Under 10% | Over 25% |

The lines are my suggestions **[guess]**; fix them before the first test, and do not move them afterwards. With 60 rounds a true 50% lands between about 37 and 63%, so a smaller imbalance cannot be seen.
Rounds by the same pair are not independent, so it is really less certain than that.

**Ask, in this order:** What happened in that round? What did you want to do but could not? Was anything unfair? When were you bored? What would you try next time? Never "was it fun?" first.

**If it fails**, the reason decides the work: control too long is a number, one best order is a missing choice, "I did not see it" is readability. **Effects are never the answer to a failed test.**

**What the events lack.** `GameEvent` has no tick, no request id, no match start, no health after the hit, and no refused presses, since those never reach the server. The recorder therefore writes `(tick, event)`, and the client
writes its own log: press time, spell, local result, first frame, answer time. Keep inputs too, so a round can be replayed. Use no names, only a number per person.

## 8. Teaching a new player

WoW shows numbered tips when something happens for the first time: first combat, first death, out of mana (`TriggerTutorial`, for example Spell_C:6285, Player_C:3214-3225). A study of 45,000 players found that tutorials raised play
time by up to 29% in the most complex of three games, and gave nothing significant in the two simple ones [W12]. Ours is complex, so it should teach, but by playing.

1. **Five short steps against a training partner, about 6 minutes.** Each is won by doing it once, and can be skipped.
   Move and turn the camera. Choose a target and attack. Cast standing still, then see that moving breaks it. Interrupt a cast. Get out of a stun and use a defence.
2. **Four abilities first.** The bar starts with a filler, a strong one, a control and a defence. The next appear after rounds 1, 2 and 3 against bots. The rules stay the same; only the bar is shorter.
3. **The game explains a loss.** After each round: the last 10 seconds as a list with who, what, how much, and which defence was ready. It also serves point 2 of the test.
4. **Errors teach.** "Too far away: 34 of 30 yards" beats "Out of range".
5. **Tips react, once.** Third refused press for the same reason, or killed with every defence unused. Never a window over a fight.
6. **Bots before people**, in three strengths, using the same action requests as a player.

All steps are rows: `lessons` (step, map, bar, goal as a condition on `GameEvent`, text) and `tips` (condition, text, how often). No code per lesson.

## 9. Flaws to avoid

| WoW | Ours |
|---|---|
| Ducking and intervals are timed with the *game's* clock, so changing the time of day affects them | Real time only |
| A voice filter for class id 6 in code (SI2VocalErrorSounds.cpp:54) | A column in `voice_sets` (C8) |
| Group limits, the 0.65 footstep volume and the underwater sound are in code | `sound_groups`, `audio_settings` |
| At a full group the new sound is dropped, even your own hit for a stranger's | Own sounds first: take the place of the least important |
| The same data is wrong in places: a dagger's critical parry is silent, a two-handed mace uses sword sounds, one footstep set has shifted splashes | `cook` refuses empty references and lists gaps |
| Precast sounds can loop for ever if an end is missed | A loop belongs to a cast or aura and ends with it |
| The number and the missile come from two packets | One event, shown once |
| Flight paths are script text in a table | A fixed list of path kinds |
| Enemy hits fade to 8% at 30 yards | Keep the curve, but raise your own hits and interrupts against you |
| Left and right follow the character, not the view: turn the camera and they disagree | Place at the character, turned as the camera |
| The bar starts late and hides latency | Section 5; show RTT as a number |

## 10. Port plan

**Built on 19 December 2026**, after reading the client's functions again (`audio`, `client/sounds.d`, `client/speaker.d`, tables in `data/look`). What that added or corrected:
- A swing is heard at the animation's `$CSS` marker, and not at all for a miss or a dodge: those play the miss sound at the attacker when the result shows (UnitCombat_C.cpp:422-535, 625-643). A blow that a
  shield took whole plays the absorb sound and the miss. A parry has the sound of weapon on weapon, at the target.
- Whoever is hit by an auto attack cries out 60 times in 100, and always at a critical hit (UnitSound_C.cpp:21).
- A step at `$FSD` also rustles with the material of the chest armour: leather, mail and plate do, cloth does not (Material.dbc). Nobody hears a stealthed unit's steps.
- A spell without an own school sound, that is every physical one, fails without a fizzle. Everybody near hears the fizzle of an interrupted cast.
- The mixer does not convert sounds when they are read; it plays each at its own rate.

**Ours:** when a group is full, the player's own sounds replace others. The listener stands where WoW's does but is turned as the camera. One kind of ground (dirt) and one voice (a human man). Loud
moments are limited softly. A press is heard when the cast begins, which without a server is the next step of the simulation.
**Missing:** missiles in flight, the thud of a body, sheathing, spoken errors, music, places' own sounds, water, volume settings beyond on and off, silence while the window is in the background.

The plan as it was written:

**Audio** (`audio`)
- 32 voices, mixed at 48 kHz in 32-bit float; import converts. Device blocks of at most 10 ms, and 2 of them. Equal-power panning; distance as above.
- Commands through the queue: `play(id, sound, group, priority, gain, pitch, place)`, `move`, `fade`, `stop`, `listener`. The mixer never knows what a spell is.
- Voice choice: group limit, copies of the same sound, then priority with the quietest losing. Every gain change is smoothed over 5 ms, against clicks.
- WAV in memory now. Streaming, music and an MP3 or Ogg reader later.

**Client**
- `client.predict`: the press record (request id, time, spell, what was shown), bar correction, global cooldown, refusal.
- `client.cues`: a pure function `(event, tables, view, random) → list of cues`, such as sound, animation, text, effect. No device, no window.
- `client.moments` (new): holds number, sound and flinch until contact or 200 ms, whichever is first.
- `client.errors` (new): one place for refusal text, sound and repeat limits.
- `client.recorder` (new): section 7.

**Scene** (`scene`): missiles with position from time, not speed; attachment points; animation events for contact, release and step. Audit 7 decides the events themselves.

**Tables** (read by `client` only)

| Table | Holds |
|---|---|
| `sounds`, `sound_files` | Group, gain, min, cutoff, loop, pitch and volume range; weighted files |
| `sound_groups` | Limit, priority, volume setting |
| `spell_visuals`, `visual_kits`, `kit_effects` | Moment to kit; animation, sound, shake; attachment and model |
| `missiles` | Model, sound, path kind, attachment |
| `weapon_sounds`, `footstep_sounds`, `materials` | Section 2 |
| `error_cues`, `voice_sets` | Failure to text, sound, voice line, repeat limit |
| `combat_text` | Style by kind: life, rise, size, colour |
| `lessons`, `tips` | Section 8 |

Speed stays in `SpellDef` because it is a rule. `cook` needs an importer for WAV, and a check that every slice spell has a kit for each moment it uses.

## 11. Tests without window or speakers

1. **Mixer into memory.** Play commands, read samples. Gain at 8, 16, 30 and 45 yards matches the formula; 33 voices leave the right 32; no sample jump above a limit at start, steal or stop.
2. **Limits.** 20 hits in one tick give 4 sounds. With strangers filling the group, my own is still there.
3. **Variation.** 1,000 draws with a fixed seed: no immediate repeat, shares follow the weights.
4. **Cues.** Every `GameEvent` kind and `CastFailure` gives the expected list. No event is silent without being listed as silent.
5. **Prediction.** Client and server headless with 0, 100 and 300 ms, jitter and 2% loss. The bar never moves backwards except for pushback, and fills within one frame of the launch. No pose or loop remains after refusal, death or stun.
6. **Missile.** Released 0 to 400 ms late at 5, 15 and 30 yards: it arrives with the event, unless that needs more than double speed.
7. **Moments.** Health changes on the event's frame; number and sound appear once, within 200 ms, also when two hits overlap.
8. **The realtime rule.** The mixer runs `@nogc nothrow`, 32 voices under 1 ms per 10 ms block [guess].
9. **Measures.** A recorded round gives the numbers of section 7; bots make 1,000 rounds to check the calculation, not the fun.

## 12. Dependencies, size, priority

| Part | Needs | Size | When |
|---|---|---|---|
| Mixer, ALSA, WAV import | `platform`, `cook` | M | Slice, step 8 |
| `sounds`, `sound_groups`, cues | `GameEvent` | S | Slice |
| Prediction of bar and swing, refusal | Request id in the protocol, audit 8 | M | Slice; changes the packets, so early |
| Missiles and moments | Animation events, audit 7 | M | Slice |
| Kits without effects | Tables | S | Slice |
| Combat text, error cues | `ui` | S | Slice |
| Recorder and report | Tick in the recording | S | Slice, **before** the first playtest |
| Weapon and footstep tables | Materials on the map and armour | M | Core |
| Lessons, tips, loss summary | Bots | M | Core; the loss summary in the slice |
| Effects, shake, voices, music, ducking | Passed test | L | Later |

## 13. Open decisions

1. **Predict the swing of instant attacks?** WoW does not. *Suggestion: yes*, with section 5's refusal rule.
2. **Predict the cast bar (GP §4)?** WoW does not. *Suggestion: yes*, with a corrected end.
3. **The 400 ms queue.** Kept in `data/tuning` as our choice. The original server window remains unknown.
4. **A grey sphere for missiles while effects are off?** *Suggestion: yes.* Add it to LOOK, with frozen pose and stealth opacity.
5. **Sounds in the slice.** LOOK says five plain sounds and also WoW's stand-ins. *Suggestion: use the 35 of section 3* plus swings, impacts, steps, click and fizzle.
6. **Spoken errors.** *Suggestion: off*; text and fizzle, same 3 s rule.
7. **The pass lines of section 7.** *Suggestion: accept as they are*, and find 12 people now; that takes longest.
8. **LOOK forbids flashes, but AR §2 gives "a sound and a flash" as its example.** *Suggestion: change the example.*

## 14. Not checked

- WoW was not run. Everything comes from reading the decompilation and tables; delays in running code were not measured.
- Whether the server checks facing and sight first, or the client in a place I missed, is inferred from a text search of `Spell_C`.
- Animation and effect ids are given as numbers. I did not open models, confirm what they look like, or listen to any sound.
- The server's batching in 3.3.5a. The public statements are about the years before 2014 and Classic.
- SI2 vehicles, creature voices, reverb and headphone processing: only seen.
- The headers of files outside `Sound/Spells`. Whether the client's 1024 × 4 buffer is what a modern system really uses.
- Web: I opened W2, W3 (a player's repost), W4, W6, W9, W10, W11 and W12. **W5, W7 and W8 are from search summaries.** The [spell queue audit](spell-queue-335a.md) lists the sources checked for W1.
- All thresholds marked [guess], and the licences of any replacement sounds.

## Sources

- **W1** [Slouken on early casts in patch 2.3](https://www.bluetracker.gg/wow/topic/us-en/2856200919-stop-casting-question/), posts 10, 14 and 15
- **W2** [WoW Classic 1.13.7 patch notes](https://us.forums.blizzard.com/en/wow/t/942908/1)
- **W3** [Forum thread on the 2014 change](https://us.forums.blizzard.com/en/wow/t/please-find-a-way-to-reintroduce-the-spell-batching-system-that-was-changed-removed-in-2014/25038); the polymorph example: [wowisclassic.com](https://www.wowisclassic.com/en/news/spell-batching-classic-wow-confirmed/) (summary only)
- **W4** [Claypool, Latency and player actions in online games](https://ftp.cs.wpi.edu/pub/techreports/pdf/06-13.pdf)
- **W5** [Just noticeable difference of audio latency, 2024](https://epub.uni-regensburg.de/59003/1/JND_Audio_Latency.pdf)
- **W6** [Abuhamdeh and others, 2014, news summary](https://www.sciencedaily.com/releases/2014/09/140903105443.htm)
- **W7** [Suspense and surprise in League of Legends, working paper](https://docs.iza.org/dp16877.pdf)
- **W8** [Hicks, Juicy game design](https://core.ac.uk/download/492524999.pdf), and search summaries of papers citing it
- **W9** [Rob Pardo at GDC 2010, report](https://www.engadget.com/2010/03/12/rob-pardo-speaks-about-blizzard-game-design/)
- **W10** [Reducing perceived latency](https://www.codeofhonor.com/blog/reducing-perceived-latency/)
- **W11** [How many players for a playtest](https://gamesuserresearch.com/how-many-players-do-i-need-for-a-playtest/)
- **W12** [The impact of tutorials on games of varying complexity](https://grail.cs.washington.edu/projects/game-abtesting/chi2012/)

## Local eligibility and Escape

In MagicClient/Spell_C.cpp, Spell_C_CastSpell and Spell_C_SendPendingCast distinguish local checks
from sending. Spell_C_CancelSpell and Spell_C_StopCasting handle cancellation. Unit_C.cpp's
CheckAndReportSpellInhibitFlags handles local failures. Our server owns movement, so our additional
policy is to play the press sound and submit once if disputed movement can decide eligibility.
The server answers in its usual order. Escape addresses the visible cast first, otherwise each such
unresolved submission by its nonzero request number. This never undoes a launch.
