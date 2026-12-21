# What made Bind and Impale look ready?

> [Research guide](../guide.md) · Historical study. See [current rules](../../STATUS.md) before using any example. Recordings and traces remain outside Git.

**Both refusals were correct. Both had earlier warning signals.** Bind compared a predicted attacker with an opponent drawn in the past. Impale trusted a balance from before Lash spent Energy. Keep instant submission and the server decisions. The strongest first candidate for review is to expose the already confirmed escape earlier, without using that warning to reject attacks.

Frozen main `d5a833d903f7ebc776af4190d3baa3b85e3eaa5e`, free Court, 60 Hz. Each picture **k** is the last rendered before key **k**. The server processes step **k** after the key. Its outputs and the client read in that step can first appear in picture **k+1**. The pictures are new renders of a matched replay. The original controller read feet and HUD values, without looking at pixels.

## 1 · Nine yards, both Lunges

Seed 901, melee first, line 31/32 delayed. Both race and racehold agree on the first attempt. On the server melee never reached five yards in the stop-on-press run. Minimum gap was nine.

| Picture or event | What happened |
|---|---|
| 0–7 | Both press 7 at 0. Melee immediately predicts closing. At 6, 4.80 yd locally, the red range warning on key 4 clears. At 7, 4.10 crosses the controller’s 4.6 trigger. Server accepts both on step 7, still nine yards apart. |
| 15 | First evidence of the escape. The client has received the caster’s launch, travel start and snapshot 87. In that snapshot the two bodies are about 8.99 yd apart. The drawn caster is still at the starting point. |
| 20 | First visible retreat. Compared with the successful backpedal control, melee PNGs match exactly at 6, 7 and 14–19. The first different incoming melee message was already in read 14. |
| 22 | The controller reacts 15 steps after the trigger, with no second range gate. Rendered feet are 2.236 yd apart. Button and actual press both use 2.204. Key 4 is normal, usable, no cooldown. Local validation passes, predicts an instant and sends request 2, spell 56, target 2, latest tick 93, stop input 0. Server tick 101 already has a gap of 11.533. |
| 23–26 | Predicted global sweep shows 0.983 s remaining at 23. Key 4 goes red at 26 in race, 27 in racehold. |
| Step 29 | At tick 109 before movement the server checks −1.21667 against +14, gap **15.21667**, and refuses for range. B’s 15.175 is after movement. No root or spend. |
| 36 | Read 35 removes the predicted sweep and shows “Out of range”, 14 pictures or 233 ms after the key. |

**Where the yards went.** Starting at the rendered 2.236, remove owner smoothing (−0.032), substitute server melee for predicted melee (+0.933), move the target from its interpolated point to the newest received sample (+2.802), then account for remote travel since that sample (+5.594). That gives 11.533 at press. The remaining +3.683 occurs before evaluation, with the caster moving +4.50 and melee +0.817. This last travel was still ahead of the press. The attack was already out of reach. The caster’s own window showed 21.78 yd separation at the same instant.

Camera X was −6.597, following the smoothed owner at −1.132. Neither the camera nor screen projection enters eligibility. The server clock estimate was 95. Track drew tick 89, six ticks behind the estimate. Latest remote tick 93 had X 3.90625, owner physical X −1.1. Simply swapping to that remote sample gives 5.00625, precariously close to the limit with quantised positions. On line 97 it gives 4.073 and still misleads. No evidence before the first delayed range cue could distinguish the successful walk control. By frame 15 there was evidence to warn, without proof of the future outcome. A stop, obstruction or another interruption could still change it.

### Controls

* Direct also clears red at 6. The opponent’s travel was already known by picture 2. Range goes red again at 13. At key 22 the check sees 10.706, refuses locally and sends nothing. Picture 23 shows the error.
* Caster just backpedals. Same key 22 and same command, gap 2.083 on the server, 1.792 at evaluation, root on 29. Waiting to Lunge until 15 steps after seeing escape also worked on delayed 31. Lunge started on 42, Bind pressed on 74 and rooted on 80.
* Swapping seats with links fixed preserved the critical metrics in all 12 paired controls and all 12 with links reversed. Normal lines 31/59/97 refused at 29/29/31. Swapping 97/98 independently delayed the caster. At step 9 its attempted Lunge was inside the eight-yard minimum at 7.6. Bind succeeded at 29. The schedule can change legality.
* Pursuit. The second key at 40 failed locally. The caster reached the wall by picture 132. Holding W brought melee into reach at step 182. The third key at 192 rooted at 198. Fixed inputs without Slash isolated the causes. Stopping at 22 failed with or without extra presses. Holding without extra presses reached but never rooted. Holding with extra presses rooted. Starting both nine yards farther from the same wall left 8.425 yd at 192, so the third key failed locally. Wall contact moved to picture 252 and first reach to step 259. Holding helps close. The root at 198 also needed the later press and the wall.

## 2 · Pin while travelling

At 20 yd, melee starts locally at 0 and on the server at 7. Caster pre-times Pin at 7, before seeing melee move at 20. Server Pin lands at 14 and stops travel at −5.1. The owner receives the launch confirmation and a +0.7 replay adjustment in read 14. Snapshot 93 arrives in read 19, still travelling at −5.1. Key 4 briefly looks in range at 21. **Read 21 already supplies hit and stun at tick 94.** Picture 22 shows the stun and disables Bind. The movement report is separate. The reliable travel end itself drew 200 ms instead of 100 ms and held the following snapshots behind it.

Immediately before read 21, physical X was +5.4. Prediction covers **another 3.1 yd** to +8.5 through picture 26. The displayed position goes from +5.176 to +8.400. At read 26 the end and snapshots 96 and 99 arrive together. Picture 27 moves −13.600 physically and **−13.500 displayed**, including the following camera. The caster already saw melee at −5.094 on 26. The later Bind key at 37 fails locally while stunned. With Pin omitted, that same key roots at 43. No attack was attempted during the brief frame 21 window.

The stun proved a movement restriction earlier than the precise end. The previous position happens to equal the stop here. An aura alone carries no final position or travel serial. Pausing further travel at the known restriction would still leave **10.5 yd physical error** at that instant, a calculated bound for a hold at +5.4. No alternate playback was run.

Earlier 18-yard study had different input phase, target motion and link history. Its first stun and end evidence arrived together on 81, with 9.1 physical and 8.836 visible reversal. Here seven steps of launch lead, seven more through picture 21 and one replay step account for 10.5 yd, followed by 3.1 to the endpoint. Direct 20-yard control peaked at 0.105 visible backwards movement. Delayed 59 and 97 peaked at 10.309 and 10.811.

## 3 · Energy after Lash

Seed 1004, melee first. At 348 the player sees 45 Energy and presses Lash. The server has 49. Outgoing movement input 420 had drawn 200 ms on line 97. Lash’s own delay was 100 ms, but the ordered stream held it until 359. Lash interrupts Beam, spending 25 from 52 before regeneration. The server ends the step at 28 and sends that balance immediately.

Picture 361 shows **51**, from tick 434, before the spend at 439. At key 363 the server has 29. The HUD, slot and press all use 51. The three-stack glow is genuine, the icon looks usable, and the enemy’s Beam still appears active. Lash is still unconfirmed. The instant Impale sends request 6, spell 55, target 2, tick 435, stop input 0. The picture at 364 shows the predicted global sweep. At 366 Lash’s answer, interrupted Beam and 28 arrive together. The icon darkens for power while the bonus glow stays. At step 369 the server has 31 against a cost of 35. Picture 376 clears the sweep and shows “Not enough energy”, 217 ms after the press. The bonus remains.

All five seeds in both seats agree per line. **31 and 59 succeeded on a later key.** Lash executed at 354 and was known by 361. Both showed 26 at 363, so the original policy waited until 392, with 36 shown, 38 actual and 40 at launch on 398. Forcing the key at 363 instead failed locally on both. Direct pressed at 380 and launched at 381. The client knew a 25-cost request was outstanding, but could not yet know it had landed. A pending spend was a useful warning even as the pre-spend balance increased.

## Ranked options for review

1. **Show the confirmed escape earlier.** Use received travel direction and matched position samples to signal rapid separation while the remote picture catches up. Preserve current submission and authoritative validation. Test successful backpedal, reversed link 97, a wall, interrupted travel and the return to range. A definitive red lockout from extrapolation would reject some legal attacks. A warning can still be wrong and needs a visual decision.
2. **Distinguish confirmed Energy from a pending spend.** First investigate an affordability warning tied to the outstanding request. Keep the bonus glow independent. Do not silently subtract per press. Queues, refusals, refunds, regeneration and a Vitals update arriving ahead of an answer can otherwise charge twice or discourage a legal attack. Verify split delivery and multiple outstanding actions.
3. **Investigate earlier proven control restrictions separately.** Test applying confirmed restriction evidence to ongoing predicted travel before the end packet, with ordering and identity safeguards. Risk includes stopping a later move, using an already cleared stun or moving the correction earlier. This cannot remove the original delayed reversal.

These are untested choices. No change to attack permission, server rules, smoothing or timing is warranted from these runs alone. The tests establish displayed cues, not what a human noticed or heard.
