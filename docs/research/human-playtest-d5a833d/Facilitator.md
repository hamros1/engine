# Two-person Living Weapon playtest

Give both people [Players.md](Players.md). Keep these notes and the [results sheet](Results.csv) separate. Hampus can play and organise. No third person is necessary. Aim for **60 minutes** including logging. Prioritise contact, casting, then routes. Use the short session below if time is tight.

## Can two people play?

**Both programs use 127.0.0.1.** A second computer cannot join normally. Both clients need the same local server and pinned fingerprint. On a normal Linux desktop, losing focus clears held inputs. A second keyboard or window alone cannot solve this. Two people need an existing same-host arrangement with independently focused displays, keyboards and mice. Availability here is unverified.

- **Solo check, 3 min.** Join both windows. Switch focus to check targeting, movement, bars and hover. Stop at setup evidence if this is all that works.
- **Two-person gate, 2 min.** Both hold different directions, turn independently and tap Tab concurrently. Check uninterrupted movement, no shared keys and no view of the other player's screen or hands. Recheck after swaps. If focus fails, do not score duels.

### Launch from the build root

Frozen test on `d5a833d` with the free set. For the current build use [the playtest instructions](../../STATUS.md#practice-in-one-window).

From the same root in each terminal, check the tree and content. Expected output is `ee18ea85a6d358d277c6c0d0602e075991151172` and `free`. A missing content file defaults to WoW. The existing free selection needs no extra flag. For a build that needs refreshing, use the documented release build before the session.

```bash
git rev-parse 'HEAD^{tree}'
cat local/content.txt
```

```bash
source ~/dlang/dmd-2.114.0/activate
(cd apps/server && dub --skip-registry=all build --build=release)
(cd apps/studio && dub --skip-registry=all build --build=release)
```

Use one terminal per process. Start the server, wait for the listening message, then launch the west client first. Wait for its queue message before launching east. Confirm actual unit numbers in the Studio terminals. Unit 1 starts west, 2 east. Swap launch order where indicated. Keep the two distinct tickets attached to their specs. Reusing the same name can take over a connection.

```bash
apps/server/server --all
```

Direct clients

```bash
apps/studio/studio online Erna/living_weapon_melee
apps/studio/studio online Olaf/living_weapon_caster
```

Delayed clients, both with 100 ms each way and 2% simulated loss

```bash
apps/studio/studio online Erna/living_weapon_melee --loss
apps/studio/studio online Olaf/living_weapon_caster --loss
```

In online play P and R do not pause or reset. Finish the fight for a clean round. The server requeues connected players about ten seconds after the result. Wait at fresh spawns while writing notes. For a new block, close both clients, stop only your test server with Ctrl+C, wait for it to exit and use the same server command again, then join in the listed order. Reconnecting to an unfinished match can put you back in it. New matches change rolls. Simulated lines are seeded by ticket. Keep them stable, record both seats and avoid claims about isolated network causation.

## Run order

Allow 5 minutes for checks, 6 for practice, four blocks of 11 minutes and 5 for review. Try both specs, learn the enhanced 3 and play a free duel per assignment. Keep practice unscored.

| Block | Link | West, unit 1 | East, unit 2 | Route order |
|---|---|---|---|---|
| 1 | Direct | A melee | B caster | Lane, pillar |
| 2 | Loss | B melee | A caster | Pillar, lane |
| 3 | Loss | B caster | A melee | Lane, pillar |
| 4 | Direct | A caster | B melee | Pillar, lane |

Verify actual units after relaunch. Everyone plays both specs on both links. Side and person are coupled within each link. Mirror sides and reverse link order if repeating.

**One fresh match per row.** Count in, score the opening through the next response, then play freely to the result. Mark long fights unresolved at roughly 30 seconds, then finish without scoring the cleanup. At fresh spawn both privately note what they saw, intended and pressed before discussion, terminal checks or revealing choices.

### 1 · Contact, two rounds per block

On the line between spawns, caster walks to the midpoint of the four pillars. Melee steps a quarter floor tile toward centre from spawn. Spawn to centre is 10 yd and tiles repeat every 4 yd. This gives **roughly nine yards** with space behind caster. Face, target, stand still and check 7 ready. Compare its key colour to spawn. Step apart slightly if too close. Colour only indicates local range. Mark uncertain spacing.

- **C1** Both try 7 on “go.” Melee tries Bind at first apparent opportunity. Count-in cannot prove same-step inputs.
- **C2** Same landmarks. Let both choose whether and when to Lunge, continue, stop, Bind or Pin. Invite one change each. Log retries separately. Claim no single cause if several choices changed.

Classify first contact and recatch separately. If a wall had stopped the caster, mark wall-assisted. Record reaching, rooting and maintaining pressure independently.

### 2 · Beam, Impale and Lash, five rounds per block

Start close, stationary, facing, with full bars. Both apply 2 then land three 1s while their own effect lasts. Give a brief ready call when both 3s glow and cooldowns allow. Check glows at decision time, approximate Energy and cooldowns. Glow alone cannot confirm affordability. Keep missed preparation separate.

Give each person only their role’s prompt. Choose starting orders privately. Reverse each person's starting choice next time they have that role.

- **Caster B1–B4** Alternate committing enhanced Beam and deliberately cancelling then trying again. Choose which comes first.
- **Melee B1–B4** Spend earned Impale at the intended opening twice and reserve Energy for possible Lash twice. Choose which pair comes first. Choose one Lash timing habit and repeat it when possible.
- **B5** Both repeat B4's Beam and Energy intentions. Melee privately changes Lash timing if possible. Ask caster what they expected before disclosing the habit.

Leave timing, replies and follow-up free. Compare B1/B2 and B3/B4 for Beam, B1/B3 and B2/B4 for Energy, B4/B5 for the switch. Note whether Lash was available and actually used. This structured drill cannot establish surprise.

### 3 · Manual routes, two rounds per block

Start at the untouched 20-yard spawns. Use the centre lane once and approach matching pillars on the same side once. Allow free manual pathing. Keep openers similar. Note sight breaks, voluntary turns, collision and whether pressure returned before the next Beam. Mark a reset if both report enough space to choose a new action for about three seconds.

## Log and decide

One row per match. A and B are people. Correct seat changes. Copy both accounts before shared notes. Use “?” for unknown, a dash for irrelevant. Name the earlier row when recording a reversal.

- **Repeat once** for lost focus, wrong link or target, bad geometry, failed preparation or misunderstood prompt. Keep the original with its reason and append a row. Leave uncertain pairs unmatched. Retain genuine refusals, misses and unexpected movement.
- **After both accounts**, check Studio terminals for match/unit, press number, matching answer, failure text, damage, absorb or miss. A successful answer alone cannot prove contact. A bare failure may be local. No line alone proves a missed key.
- **Classify** apparent contact plus a range refusal as possible feedback mismatch, prior visible separation or turning as possible tactical error, and dodge, parry or miss as a roll. Distinguish cancellation, interrupt, failed retry and completed Beam. Exact distance, authoritative Energy at press, packet timing and correction size need instrumentation.
- **Investigate** a specific mismatch after two clean occurrences covering both people in that role, or a repeated reversal surviving a role swap. Separate direct and delayed evidence. Check station, wall, proc expiry and refusal first.
- **Reject tuning based on this session** if the advantage vanishes after separating those factors, if a player choice already reverses it or if only wins support it. Too few clean pairs means inconclusive. No balance verdict.

**15-minute fallback.** With the build ready, take two minutes for simultaneous control, three for practice and free play, then run C1 and C2 in blocks 1 and 2 with the spec swap. Reserve two minutes for notes. Link and person change together, so report incidents only. Defer Beam and routes until the complete session.

Source checks on `d5a833d` used docs/STATUS.md, apps/server house and main, Studio main, online and fight, server matches, client play, input controls, actions, models and buttons, the Court markers, solids and scenery, and the class bars and spells. The tracked changes from the earlier `e951ef1` study are documentation only. This plan has not been run.
