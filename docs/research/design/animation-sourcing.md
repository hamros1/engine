# Ninja movement • Animation sourcing

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

20 December 2026  /  Research only  /  No purchases or implementation approved

## What to look for

A player should recognise a ninja from behind during an ordinary fight. Try a low, compact stance with the lead shoulder down, head steady, elbows close and arms free to attack. Reserve the broad arms-back pose for sustained forward travel in the comparison. Look for an outside foot catching a direction change, a quick drop of the hips and a clean first stride out of a landing. Those are the moments a player sees hundreds of times.

The [free motion table](../../../data/free/motions.txt) currently assigns the same clip to standing and running landings. Both turn rows point to the idle clip. Start the comparison there. A spectacular flip will tell us very little about either problem.

## Where to look

Prices are advertised snapshots in the seller’s currency. I sampled frames from three public reels. I did not test any downloaded animation on our character.

| Source | Evidence and price | What I would use it for | Main risk |
| --- | --- | --- | --- |
| [Toei Zukun Laboratory #146](https://booth.pm/en/items/6353619) · [Watch](https://www.youtube.com/watch?v=i2Gvg4lLjUw) | Preview sampled. ¥2,200 for one optical mocap loop. HumanIK FBX at 60 and 24 fps. | Compare the forward pitch and swept arms against our jog at the same speed. [Free sample](https://zukun-lab.booth.pm/items/5942446) for rig conversion first. | Marketed for background characters. The arms spread wide. Check the blades, especially from behind. The sample is a standing motion and cannot validate the run. |
| [Vanilla Loop Male Locomotion Set](https://www.fab.com/listings/ad171f97-21c2-40c1-a9ad-1e474e9b2ae2) · [Documentation](https://vanillaloop.com/docs/male-locomotion-set/) · [Reel](https://www.youtube.com/watch?v=RQpIc0gwHzs) | Inventory reviewed. Price unverified. Classic Approach has 601 motions with in-place and root-motion variants. Source FBX in Additional Files. | Ask for a sample of a left/right running pivot and a running landing. Starts and stops on either foot, multi-directional running and separate jump phases make this the strongest technical shortlist. | Realistic style needs an art pass. The promotional gameplay uses a separate Unreal system. Evaluate individual clips on our rig. |
| [RamsterZ Ultimate Ninja Anims](https://www.ramsterzanimations.com/store-buy/p/ultimate-ninja-anims-fbx-only) · [Watch around 2:34](https://www.youtube.com/watch?v=V_5rKJ4QP7M&t=154s) | Preview sampled. $34.99 direct FBX. [Pack details](https://assetstore.unity.com/packages/3d/animations/ultimate-ninja-anims-244069). | Study compact guarded footwork, shuffles, forward lean and recoveries. Strongest broader stylised reference among the reels sampled. | Much of the body language assumes a sword. Verify how the legs read with the arms masked, and which clips need root travel removed. |
| [Oedo TIME! Edo Samurai Basic Motions](https://oedo-time.itch.io/edo-samurai-basic-motions-humanoid) · [Fab listing](https://www.fab.com/listings/10ebeacd-5233-41e2-b3c8-e88c42556122) | Listing reviewed. $4.99 early access. Hand-keyed Ninja Run in an in-place FBX set. | Cheap way to compare an exaggerated keyed loop with captured movement. | One relevant loop. No evidence yet that the contact poses work at our speed. |
| [MoCap Online Ninja](https://mocaponline.com/products/ninja) · [Watch](https://player.vimeo.com/video/403846296) | Preview sampled. Starter $14.99, Basic $44.99, Pro $139.99. | Reference for weight, grounded martial arts and landing recovery. | Check the exact tier before budgeting. I would skip Pro for the first comparison. |

## If commissioning original animation

[Vanilla Loop](https://vanillaloop.com/) offers custom locomotion, stylised animation and retargeting. [Buhistar](https://www.buhistar.com/?lang=en) is a Japanese team specialising in game character animation and action direction. Its portfolio requires access. Ask both for comparable playable movement examples and a quote for a small paid test before discussing a full set. Availability, price and deliverable rights are unconfirmed.

### Brief ready to send

> We are evaluating human-authored movement for an original third-person ninja PvP game. Could you quote a small paid animation test on our supplied humanoid rig? We want a compact low run at 7 yards per second (6.40 m/s), a reversal planted off either foot, and a running jump landing that flows straight back into the stride. The character fights while moving. Please show the motion from behind at gameplay distance and from the side, including a pass with the upper body occupied by an attack.
>
> Our simulation controls position, rotation, takeoff and ground contact. Inputs can reverse instantly. Please supply in-place clips, editable source, an agreed export baked onto our skeleton, foot-contact frames and the intended travel speed for each loop. Please identify all third-party dependencies and specify rights to edit, retarget, ship commercially and redistribute the agreed source and converted game files. Please quote the test separately from a full set and include one revision round.

## Acceptance test for a later approved comparison

1. **Same fight, same camera.** Record the current baseline and each candidate from behind, from the side and through the opponent’s view. Use identical input and world movement. Review at normal speed first.
2. **Feet.** Run forward, cut left and right, then reverse at two points in the stride. Track contact feet in world space. Reject if a foot visibly skates, if the character briefly runs backwards through the turn, or if the pose requires delayed controls. Check that the engine’s existing hip rotation and the clip are not both turning the legs.
3. **Landing.** Jump from a run and keep moving. Compare against a jump ending stationary. At actual ground contact, the landing foot should catch weight. The next stride should carry through without a standing pause. A decorative opening pose cannot extend the flight.
4. **Combat.** Fire Shard during a running landing and Slash on a reversal. Verify blade clearance, hand position, first response, contact frame, continuing leg motion and sounds. Reject any clip that needs a delayed hit, slower steering or a camera trick to work.
5. **Opponent readability.** With effects muted, can a second player tell sprinting away from strafing, landing from stopping, and movement from attack preparation? Reject a pose that looks fast close up but hides direction or casts at normal distance.

## Import and rights

The [Blender importer](../../../apps/cook/import_scene.py#L26) currently reads glTF and samples at 30 Hz. Its [mapped donor path](../../../apps/cook/import_scene.py#L127) writes rotations with zero translation. A low run can lose its hip drop. Compare the donor and a version baked to our exact skeleton before judging quality. Remove travel from the root while retaining the vertical weight shift in the pelvis. No gameplay timing should come from the source clip.

The [project’s asset policy](../../../LOOK.md#where-assets-come-from) prefers CC0 and requires permission to ship, change and redistribute. Review the actual download terms and repository distribution separately. A commercial game licence alone does not establish rights to share standalone sources or extracted clips. Keep restricted files outside the shared repository until resolved.

- [Toei terms](https://drive.google.com/file/d/1On-pn4uy5xGpplFies8exPiJFPPNEXaa/view?usp=sharing) and [Japanese original](https://drive.google.com/file/d/1_kRn7uJpXhXw3shG3J67PKpCPDhlkuDf/view?usp=sharing) distinguish incorporation in software from standalone redistribution, including edits.
- [RamsterZ direct EULA](https://www.ramsterzanimations.com/end-user-license-agreement) and [Fab Standard License](https://www.fab.com/eula?lang=en) have restrictions on standalone sharing. Confirm the licence selected at the actual storefront.
- [MoCap Online terms](https://mocaponline.com/pages/licensing) have licence tiers and usage restrictions. Check Oedo’s download terms separately.
