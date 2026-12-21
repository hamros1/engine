# Which motion library could fix the failed cuts?

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Proposals need a separate decision.

20 December 2026 · Research only · Frozen engine 943c940 · Swedish storefront

**Hold the purchase.** Vanilla Loop has the strongest documented reversal inventory. Its most useful run clips have a substantial speed mismatch. G-R is the better armed comparison, with explicit paired brakes and uncertain pivot feet. None of the reviewed material establishes a clean planted reversal at our speed while keeping the target in front and taking an attack on the same input frame.

[Evaluation checklist](animation-evaluation.md) · [Failed and successful cuts](movement.md)

## Ranked for the failed cuts

The ranking prioritises changes of travel with facing held, followed by armed posture, recovery and practical access to editable files. I inspected creator video samples and public inventories. A named clip establishes the seller’s intended coverage. No seller file was acquired, retargeted or timed on our rig.

| Rank | Source | Braking and direction changes | Main unresolved issue |
|---|---|---|---|
| 1 | [Vanilla Loop · Male Locomotion Set](https://www.fab.com/listings/ad171f97-21c2-40c1-a9ad-1e474e9b2ae2) · full Classic set | Ten run variants, 20 starts, 20 stops, 20 opposite-direction pivots. Both starting legs named on every pivot. | Neutral performance. True planted interval, yaw and speed after retargeting unknown. |
| 2 | [G-R Sword Movement & Combat Pack](https://www.fab.com/listings/dd2ecb35-bab1-455a-b6dd-ef05330cfc3e) | Eight run and walk directions, 16 running brakes with feet named. Twelve cardinal strafe changes per gait. | No paired support labels on pivots or diagonal reversals in that list. Single long sword. |
| 3 | [MoCap Online · Mobility Pro FBX](https://mocaponline.com/products/mobility?variant=31536237772871) | Eight directions including diagonal strafes. Idle transitions, turn starts and split jumps. | The seller’s pivot tag does not establish a moving left-to-right cut from either foot. |
| Style only | [Oedo TIME · Edo Samurai Basic Motions](https://www.fab.com/listings/10ebeacd-5233-41e2-b3c8-e88c42556122) | One ninja run loop among five actions. | No braking, directional transitions, landings or attack entries. |

### 1 · Vanilla Loop

**Inventory.** In the [creator’s full list](https://vanillaloop.com/docs/male-locomotion-set/), search the Classic section for `A_Run_Fwd_to_Bwd_Pivot_LFoot`. The table pairs forward ↔ backward, forward-left ↔ backward-right, forward-right ↔ backward-left, and lateral travel with two hip orientations each way. That gives ten ordered paths × two feet. The separate turn clips rotate the actor. Those would answer a different input. Forward-to-back takes last 3.37 and 2.97 s end to end. These lengths include movement around the cut. Neither is a measured response delay. The sprint list has starts, stops and turns but no equivalent pivot bank.

**Observed.** The creator shows [running strafe in play at 0:35](https://www.youtube.com/watch?v=RQpIc0gwHzs&t=35s), [the Classic run grid at 2:12](https://www.youtube.com/watch?v=RQpIc0gwHzs&t=132s) and [the narrower sprint grid at 2:17](https://www.youtube.com/watch?v=RQpIc0gwHzs&t=137s). The run grid separates pivot, start, stop and loop groups. It is too wide to judge sole contact. The creator attributes gameplay to a separate motion-matching system. Its selection and blending do not come with the animation pack.

**Fit.** The [game’s 7 yd/s forward speed](../../../data/baseline/movement.txt) is 6.4008 m/s. Against the seller’s forward loops, cadence-only matching would require approximately **1.98× run, 1.16× sprint or 3.33× crouch**, before any change in stride length. Those ratios cannot be applied blindly to a cut. Backpedalling is 4.5 yd/s and each lateral approach needs its own calibration. The buyer would be combining faster sprint shapes with slower run cuts, or reauthoring them. No armed entries are documented.

**Delivery.** The [source inventory, section 7](https://vanillaloop.com/docs/male-locomotion-set/) specifies 601 Classic motions in both travelling and in-place FBX, plus 1,130 motion-matching takes with root motion. UE5 Manny, 30 fps. Use travelling takes to examine support and stopping distance. In-place playback must follow the unchanged simulation. No supplied sync markers. The engine-specific curves and their survival in converted clips remain unverified.

### 2 · G-R

**Inventory.** The [seller’s run-stop section](https://www.fab.com/listings/dd2ecb35-bab1-455a-b6dd-ef05330cfc3e?lang=en) names left and right feet for the four cardinal and four diagonal brakes. The strafe pivot section lists each cardinal origin to the other three cardinals. It lists forward ↔ backward and left ↔ right once per direction. “Left” in a direction name does not identify a planted left foot. Eight turn pivots are a separate category. Two jump types, two three-hit combinations and two special attacks give useful references. A matched transition from either running support leg into a brief thrust and back to strafe is undocumented.

**Observed.** [At 1:10](https://www.youtube.com/watch?v=9ossMFicZIg&t=70s) the weapon hangs low and outside the right hand as the other arm moves across the torso. [At 2:44](https://www.youtube.com/watch?v=9ossMFicZIg&t=164s) the rear view shows the sword crossing behind the hips. [At 3:32](https://www.youtube.com/watch?v=9ossMFicZIg&t=212s) the feet are spread with the sword low. None of these samples identifies pivot support. The rear sweep is a clearance concern for the intended lower-back tendrils.

**Delivery.** FBX for UE5 Manny. Root travel, in-place duplicates, frame rate, contact markers and split landing availability are unconfirmed. Keep as an armed movement reference. Reject as a proven source of paired planted reversals.

### 3 · MoCap Online

The [Mobility listing](https://mocaponline.com/products/mobility) describes 223+ motions and 527 files for Pro, including 21 split jumps. It advertises matched transitions, diagonal strafes and both travelling and in-place motion. The [creator’s index](https://mocaponline.com/pages/animlist/mobility-pro) exposes a clip sheet, but the individual sheet rows were inaccessible here. The [highlight reel](https://vimeo.com/472813155) opens with an unarmed upright mannequin. I could not verify paired reversal clips from the preview. Alternate jump feet or turning from standing cannot establish paired running cuts. The FBX rig is MotusMan v55. Separate Blender and engine editions are offered. The file count includes variants.

**Reject the adjacent [Ninja Pro](https://mocaponline.com/products/ninja) as a shortcut.** The creator advertises four-way combat and relaxed strafing, left/right turn loops, a split jump and attacks. Neither opposite diagonals nor two support feet per running reversal were established. MotusMan v55 FBX, travelling and in-place advertised. The FBX description also contains BIP copy, so verify the actual contents before relying on them.

### Style references and exclusions

[Oedo TIME’s demonstration near 0:01](https://www.youtube.com/watch?v=ARzIBfXdTBk&t=1s) shows the forward lean on a samurai and a humanoid robot. The trailing arms make a clear silhouette, but leave less margin behind the hips than the compact guard. The [creator’s inventory](https://oedo-time.itch.io/edo-samurai-basic-motions-humanoid) lists idle, walk, run, bow and hit. The latter two return to idle. Planned sliding and sneaking steps are excluded. In-place FBX, authored at 24 fps and delivered at 96 fps, tested as Unity Humanoid with foot IK recommended. The exact bind rig is unknown. A licence is bundled on itch and its text was unavailable. The Fab route has clearer public rights.

Also reject [Vanilla Loop Basic](https://www.fab.com/listings/e58b4f97-1cf9-4d3e-899e-deca44d77828) for this job. The seller expressly limits starts and stops to the right foot and omits pivots. The [separate Unreal system](https://www.fab.com/listings/0a959228-92f5-4853-bea3-28317b80977c) does not solve clip selection for our D runtime.

## Prices and commercial use

I opened the live licence selectors on 20 December. Fab showed Swedish kronor including VAT. The prices below are display observations, with no checkout. Listing links above lead to the relevant selectors.

| Product | Personal, SEK | Professional, SEK |
|---|---:|---:|
| Vanilla Loop full | 724.56 | 1,449.27 |
| G-R | 526.92 | 1,317.51 |
| Oedo TIME | 65.75 | 131.62 |

All three listed **Fab Standard**. Under [Fab’s published licence summary and EULA](https://www.fab.com/eula), either source tier permits compatible tools, adaptation and commercial distribution in a game, including a custom D engine. Keep sources private to collaborators and prevent standalone reuse. Avoid Reference-Only. Do not redistribute a source pack or assume the existing public CC0 asset route is suitable. The [tier rules](https://dev.epicgames.com/documentation/fab/licenses-and-pricing-in-fab?lang=en-US) use USD 100,000 in the previous 12 months. Personal applies at or below the threshold, Professional above it. The live selector also mentions funding. Confirm eligibility under the binding terms before any transaction. No tier was assumed. No assumption about redistributing Epic’s mannequin is needed.

[Oedo on itch](https://oedo-time.itch.io/edo-samurai-basic-motions-humanoid) was USD 4.99 minimum. Its proposed USD 9.99 price requires ten motions. Do not infer Fab terms for that edition.

[Mobility Pro FBX](https://mocaponline.com/products/mobility) showed **SEK 1,069.74** on the Swedish store and **USD 99.99** on the US listing. [Ninja Pro](https://mocaponline.com/products/ninja) showed **USD 139.99**. These are before the advertised cart promotion. Tax and final discount were not verified. Pro is the content tier. [Standard](https://mocaponline.com/pages/standard-license) is included. The [licensing guide](https://mocaponline.com/pages/licensing) permits incorporated commercial game use subject to limits, with no engine restriction identified. Reusable clips must be protected against extraction, including modified versions. For client work or anticipated or actual USD 1 million gross or 1 million end users, use the stricter agreement wording and require [Commercial](https://mocaponline.com/pages/commercial-license), separately quoted per project. That page assigns larger projects above USD 30 million or at 10 million active users to Enterprise. Check exact boundaries before reliance. No commercial quote was sought.

## What warrants custom animation

1. **Commission first if approved later** — short target-facing cut and brake takes on our actual rig, from either support foot, covering forward ↔ back, both lateral paths and opposite diagonals. Specify entry speed, outgoing speed, contact intervals, pelvis travel and first recovery step. Include the airborne approach into the next legal plant. A foot cannot already be planted at every input phase.
2. **Then armed transitions** — sustain the low posture with the current sword and dagger through moving Slash, an off-hand recovery and an instant thrust into either strafe. Supply reference envelopes for the forearms and lower back. Keep all existing hit and release frames. The sprint silhouette and flat landing already justify retaining the local references.
3. **Defer terrain promises.** A shorter landing and a blocked stance may help when collisions halt travel. An authored flat loop alone cannot know which slope or wall the player struck. Evaluate the contact geometry separately before commissioning more terrain footage.

Any future commission should include editable source, an in-place bake, a travelling reference, a contact sheet with named support frames, and express rights to modify, retarget, package and ship in the custom engine. No purchase, contact, import or implementation is proposed for this review.
