# Evaluation sheet for a later approved comparison

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

[Source ranking](animation-shortlist.md) · [Findings from the movement trials](movement.md)

These are proposed diagnostics, not gameplay rules or approval for a prototype. All distances are yards. Samples are local to the named shot at 60 Hz. Compare each candidate with both current and the previous compact prototype.

## What the public inventories establish

| Required path | Vanilla Loop Classic Run | G-R running strafe | Mobility Pro | Oedo TIME |
|---|---|---|---|---|
| Forward ↔ backward | Both starting feet each way | Each way, feet unknown | Unverified | Absent |
| Left ↔ right | Both feet, with two hip orientations each way | Each way, feet unknown | Unverified | Absent |
| Forward-left ↔ backward-right | Both feet each way | Diagonal loops and brakes only verified | Diagonal strafes advertised | Absent |
| Forward-right ↔ backward-left | Both feet each way | Diagonal loops and brakes only verified | Diagonal strafes advertised | Absent |
| Cardinal ↔ perpendicular cardinal | Longer motion-matching takes worth checking separately | All eight ordered changes, feet unknown | Unverified | Absent |
| Running stop | 20 entries across ten travel variants | 16 across eight directions | Idle transitions, foot coverage unknown | Absent |
| Running landing | Segmented components listed | Run jump, segmentation unknown | Split jumps listed | Absent |
| Armed cut into and out of our hits | Unverified | Sword actions, specific transitions unverified | Unverified | Absent |

Evidence comes from [Vanilla Loop’s Classic Run and Motion Matching sections](https://vanillaloop.com/docs/male-locomotion-set/), [G-R’s named lists](https://www.fab.com/listings/dd2ecb35-bab1-455a-b6dd-ef05330cfc3e), [Mobility’s Pro specifications](https://mocaponline.com/products/mobility) and [Oedo’s five actions](https://oedo-time.itch.io/edo-samurai-basic-motions-humanoid). A starting-foot label is still a hypothesis about the load-bearing foot.

## Retargeting gate

The local [CC0 mannequin](../../../assets/CREDITS.md) is Quaternius UAL1 Standard, Unreal-Godot GLB. The existing skin has 65 joints, a separate root and pelvis, three spine links, thigh, calf, foot and ball chains on both sides. The [import recipe](../../../data/free/import.json) uses the hand bones for both attachments, 1.0936133 yd/m and a 90 ms blend. Keep the character, grip offsets, camera and equipment unchanged.

- [ ] Obtain evidence of one complete left/right pair with travel and in-place versions, two orthogonal views, contact times and facing. Confirm the licence permits the necessary private adaptation and shipping arrangement. Do not mix restricted clips into the free distribution.
- [ ] Compare bind pose, handedness, axes, scale, leg lengths and toe pivots. Manny shares familiar names but needs an explicit rest-pose and chain comparison. Bake helper, twist and IK motion onto the deform bones where needed. MotusMan needs a separate map. Oedo requires checking its stylised proportions, hand pose and 24-to-96 fps sampling.
- [ ] Inspect each native travelling take first. Keep horizontal root displacement and yaw for measurement only. Preserve local pelvis compression and vertical motion in the target pose. Compare native, retargeted and final blended contacts separately.
- [ ] Check the actual [Blender conversion path](../../../apps/cook/import_scene.py#L39). It imports glTF and samples at 30 Hz. Its mapped donor path transfers orientation and [writes zero local translations](../../../apps/cook/import_scene.py#L126). FBX requires conversion. A target-rig GLB bake retaining pelvis travel is the lower-risk evaluation route. Confirm pose data after resampling. A seller curve is useful evidence only if its values survive or can be measured again.

## Replay the hardest cases first

- [ ] **Reversal phase sweep.** Reuse forward-to-back cuts at 35, 40, 42, 45, 50, 55, 60, 65, 70 and 75. For each, follow the lower foot from one frame before the input through two after. Reuse the study’s diagnostic of continuous contact below 0.01 and maximum horizontal toe excursion below 0.01 from the initial position. Current passed 0/10. The prototype passed 45 on right and 70 on left. At 50 and 75 the foot stayed low but moved 0.143 and 0.284. Keep both successes. Record first contact latency and slide after contact separately for airborne entries. Check the full recovery for a late snap. Reversal records
- [ ] **Strafe and diagonal.** At lateral 44 and 91 the low toe travelled 0.404 and 0.257. At 54 and 126 both feet began off the floor. Reuse diagonal cuts at 57 and 84, then check the opposite diagonal pair with mirrored inputs in a separately identified pass. Check facing throughout. A 180° body turn is a failure for target-facing travel. Close cuts
- [ ] **Steady stride and braking.** For drive 24–102 and lateral 20–151 log contact frames, penetration, median and 95th-percentile horizontal movement of each same sole vertex within 0.01 on consecutive frames. Include the drive 108 reversal and release at 142. Lateral contact fell from 38 to 28 frames. A low slip number with fewer planted frames can hide floating. Compare peak lateral knee movement against 0.275 current and 0.442 prototype. Joint samples
- [ ] **Wall and ramp.** While pressing into the east wall, compare approach 270–284 and blocked 285–301. Check maximum x of body and both weapons against 22. The compact take still crossed by 0.124 at the feet and 0.253 at a weapon while blocked. On the west ramp compare each sole vertex against the actual 3-in-8 slope. Grounded penetration rose from 0.121 to 0.170 uphill and 0.092 to 0.175 downhill. Keep modelling errors separate from unmodified collision. Surface replay
- [ ] **Jumps and corrections.** Check stationary and running contacts at direct attacker samples 67 and 191. Compare each other view at its own displayed landing. Preserve the compact running recovery reference of 0.0055 peak slip over 12 intervals versus 0.1704 current. Check takeoff, first weight-bearing step and next stride. Reuse 235 and 7000 traces for one takeoff each, no airborne steps, no phase reset or acceleration from correction distance. The 3.677 yd horizontal jump at 7000 is a replayed correction. Inspection reel
- [ ] **Attack entry and exit.** Reuse chase 98–120 into moving Slash, 145 during off-hand recovery, ordinary Impale 168–269, and burst 260–328 through instant Impale and opposite strafe. Compare residual slide of 0.381 at 145 and 0.363 at 303, wind-up hover of 0.034, grip and clearance against torso, thighs and lower back. Keep the 0.009 moving Slash improvement. Attack inspection
- [ ] **Control.** Review at normal speed with sound in both views, direct and 100 ms each way with 2% loss. Match logged movement, cameras, cooldowns, cast bars, ordered server outcomes, markers, reactions and non-step cues. Ordinary and instant damage remained 5,100 and 5,177 in the corresponding recorded runs. Check step timing separately. Reject any improvement that relies on delaying input, moving the root, obscuring feet or changing combat. Prior audit

**Decision test.** Advance a source only if both support feet work in the failed lateral and fore–aft cases, the first available post-flight plant is believable, and armed recovery improves without sacrificing the two successful cuts or the landing. Retain the checklist even for bespoke motion. These tests have not been run on any commercial pack.
