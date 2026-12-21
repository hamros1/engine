# Status

**Combined solo playtest on main at `2923396`.** [Start a rematch](#practice-in-one-window). Both Lunges, Dash,
instant Pin, the shared tendril and Impale knockback are active. Both types
of travel use the same ordered transitions. Camera and smoothing are unchanged.

See [gameplay TODOs](ROADMAP.md#gameplay-todos), [the research guide](research/guide.md),
[playtest evidence](research/README.md) and [the technical review](research/technical/README.md#coverage).
[Strain and Overgrowth](research/Strain.md) have a separate baseline and two isolated comparisons.
None of those builds ships in this documentation merge. The [Dash and Lunge review](ROADMAP.md#dash-and-lunge)
separates the tactical choice from the visual treatment.

**Shared tendril in the playtest.** Launching Lash gives
up the attacker's Bind, even on a miss or against a different enemy. Both still
cost 25 Energy. Loading now rejects mixed-target holds and a releasing
spell that refunds on a miss. Compare [the rematches](audit/living-weapon-numbers.md#shared-tendril-at-ordinary-cost)
with `b556010`. A scripted exchange cannot settle whether this choice is fun.

**Action bar.** An accepted action outside the global cooldown keeps the
running [sweep](audit/audit-14-prediction.md#the-global-cooldown-sweep-across-other-actions)
on its original interval, including when both answers arrive together for
a queued cast. Server timers and submission are unchanged.

**Travel review on b556010.** The server keeps both serials at a same-step turnaround.
A confirmed move can send a disputed range check to the server once without
predicting a hit. See [the timing case](audit/audit-14-prediction.md#a-press-behind-confirmed-travel).

See [the three alignments](audit/audit-8-connection.md#same-step-replacement).

**Impale review.** Count queued direct force only at zero effective cast time.
See [same-step order](audit/living-weapon-numbers.md#same-step-cast-order).
Ground sweeps report geometry only. Travel and landing decide how to respond.
[Exact wall contact](audit/movement-foundation.md#forced-endpoint-contact) releases force on the contact step.

**Impale in the combined playtest.** Rebuild both ends. See
[the instructions](#playing-the-living-weapon), [rules](audit/living-weapon-numbers.md#part-4-impale-knockback-in-shared-simulation),
[wire](audit/audit-8-connection.md#forced-movement) and [both views](../apps/studio/test/engine/apps/studio/test/forceonline.d).
Both versions move the victim up to five yards. The original Pin stays.
Under simulated loss the victim can see the whole shove in a single picture.
After an open shove from 4.75 yards, try 7 as soon as the target stops.
The first legal Lunge uses the existing travel submission check, even
while the displayed target is still too close. At a wall it can stay too
close in the simulation too. There is no automatic retry.

**Directional Dash on main.** Both Living Weapon specs use F with a movement direction.
See [the rules](audit/living-weapon-numbers.md#part-4-dash) and
[the delayed queue and Pin measurements](audit/audit-14-prediction.md#directional-dash).
Rebuild both ends for CastSpell. Against `d5a833d`, the 42,000 movement records,
528 timing and 80 ordering cases matched. All 254 comparisons passed with
[only the calculated wire differences](audit/audit-8-connection.md#directional-cast-check).
See also [facing during remote travel](audit/audit-14-prediction.md#facing-during-remote-travel) for the narrow exception to local refusal.

**Step 4d1 part 4 adds both Lunges on button 7.** Hampus played `202100a` and approved
the Lunge merge after the direct stop fix. The [play guide](#playing-the-living-weapon)
covers both specs and the temporary Sprint picture and sound. See the [rules](audit/living-weapon-numbers.md#part-4-both-lunges-21-december-2026),
[ground checks](audit/audit-3-world.md#grounded-travel-21-december-2026),
[owner replay](audit/audit-14-prediction.md#grounded-self-displacement-ours) and
[original duel measurements](audit/movement-foundation.md#first-two-lunge-duels).
A target running away from 25 yards can still escape melee range.

The [interruption fix in `e951ef1`](audit/movement-foundation.md#owner-interruption-follow-up-to-202100a)
stops local travel when the matching reliable end arrives. Direct Pin corrected
0.7 yards physically and 0.105 in one picture. With 100 ms delay each way and 2% simulated
loss, the end and snapshot arrived together. The owner still reversed 8.836 yards in one
picture. Keep immediate prediction and the existing smoothing.
Landing association, animation experiments and smoothing changes remain separate.

Against main `5649513`, all 42,000 movement records, 528 timing and 80 ordering
cases match. Of the 254 comparisons, 246 match directly and eight traces match
after independently deriving the two Hello prefixes in each. See
[audit 8](audit/audit-8-connection.md). The 40 effect streams exclude HUD.
The seventh button was checked separately in both sets. Original lists retained.

Last updated 21 December 2026. Change this file in the same commit as the work it describes.

**Grounded stride merged in `5649513`.** The owner uses fresh horizontal travel after collision, the observer
estimates travel on Track and offline feet follow the displayed interval. A blocked runner settles
into ready or idle. A picture containing takeoff keeps the preceding grounded contacts. See
[travel for the feet](audit/movement-foundation.md#travel-for-the-feet) and
[the comparison](audit/audit-7-animation.md#grounded-stride-checks).
Against `fbec893`, extraction `ac917bd` matched all 254 files. The stride change matches 244,
including all 40 effect streams. Seven pictures and three offline files differ. Both changes
preserve 42,000 movement records, 528 timing cases and 80 ordering cases. Baselines retained.

**Step 4d1 part 3 is merged.** The button and aura widgets are in `client.buttons`, motion and visual rows
in `client.view.motiontables` and `client.view.kits`, and the server's event queries in `server.results`.
No rule or playback changes in this move.

Part 3 rules. Both training passives can grant stacks. Three give instant Impale or half-time Beam.
Stored Shards regenerate in series. Infest can pass to another ally on death. See the [five measured
cases](audit/living-weapon-numbers.md#part-3-measurements-20-december-2026). Rebuild both ends for the
new cooldown fields. The currently displayed global cooldown can trail the press by a round trip. For a
spell with a wind-up the client checks the input step since the last acknowledged movement snapshot before
predicting a bar or an instant. The server still decides when to start and which version to use.

Part 3 display. Both players see the hand lights. At three stacks the owner's matching button also
lights up, even on cooldown or with no target. A refresh keeps the moving highlights in phase. The
button goes dark on consumption or expiry. The stored count includes zero. See the [comparison and
recorder checks](audit/audit-11-feel.md#stored-uses-and-the-connection-header).

**Part 3 review, repeated presses.** A second instant press used to restart a pending thrust and
could cancel it on refusal. Only the original request now owns the animation and trail. The server
still receives both presses. In both sets with 100 ms delay each way and 2% loss, a second press
four or eleven ticks later leaves contact on frame 13 for the owner and 18 for the observer.
The motion tests use both sets’ real clips. Separate tests check [request identity](audit/audit-11-feel.md#which-press-owns-a-timed-strike)
across reads, target refreshes and re-entry.
At the part 3 review all 254 files matched `rhythm.sha256`.

**Ability tooltips.** Hover an action button or a player or target aura in either set. The box
updates even while the pointer stays still. It stays at bottom right unless it would cover the
action bar, in which case it sits just above the bar. Leaving the window or switching focus hides
it. Returning to the focused window shows the tooltip for the current pointer position.

At three stacks the button describes instant Impale or the faster Beam. Interrupting a fast
Beam leaves the bonus active.
Its school lock appears as remaining cooldown. The button rounds seconds up and the tooltip
uses WoW's whole seconds. Both use the same end time before the global cooldown.

The [text rows](../data/classes/spell_texts.txt) name effects. See the [audit](audit/tooltips.md)
for how to check the damage of a caster out of sight. Rogue and Mage have fixed lines only.
There are no packet, movement or balance changes. Full checks passed. All 254 files matched
`docs/audit/rhythm.sha256` exactly, including the 40 effect streams. Both sets were exercised
through the in-memory server directly and with 100 ms delay each way and 2% loss.
Two Studio clients on the local server verified pointer exit, re-entry and focus changes in both
sets. At 960×1080 Stealth, Slash and Shard cleared the bar. The shorter Stealth aura tooltip still
fit beside it. At 1920×1080 the Stealth button tooltip also fit at bottom right.

World clicks use the coordinates from the button press itself. Focus controls hover visibility
separately. Two clients in each set confirmed that clicking the enemy selects it and clicking
empty sky leaves no target, whether the press arrives before or after focus returns.

**Movement foundation, reviewed.** From the tooltip merge at `71f9dc7`. The foundation commit
extracts horizontal air input into private `airVelocity` inside the same movement step.
The [audit](audit/movement-foundation.md) records five baseline cases, current defects and the state
needed for future movement. No steering, new action, animation, packet or gameplay change.
Full checks passed before and after. All 254 reference files and all 42,000 server and prediction
pairs matched their baselines. Twelve players ran in simulation. Two Studio clients ran in both
sets, direct and with loss. One delayed Beam press after jumping was refused as moving and did
not repeat on either build. No movement tuning has been approved.

**Focus loss, reviewed.** Focus loss discards an unsampled jump. An input already taken
still runs once. On Linux, keys held when focus returns must be released before a new press
counts. See the [two-window checks and X11 repeat limitation](audit/movement-foundation.md#follow-up-to-the-focus-case).
Both sets passed directly and with loss. Full checks passed and all 254 files matched
`rhythm.sha256`. Jump replay and cast ordering are unchanged. The original Beam recording
remains unresolved.

**Movement preparation.** Snapshot construction moved to `server.snapshots`. The area still decides
visibility and delivery. `client.predict.snapshots` decodes the owner body and movement limits.
`client.view.showing` holds the same inputs to the animator.
The packet format, movement and server combat are unchanged.
Cast feedback now accepts an explicit indication of uncertain movement. Jump reconciliation supplies the signal for a disputed flight or exhausted history. Ordinary input in flight keeps immediate prediction. Escape gives a visible
cast priority over the outstanding uncertain requests. The original Beam recording remains unresolved.
World clicks use the last rendered camera after shake, viewport and displayed candidate positions at
button-down. Only a click commits a selection. Renumbering carries the winning unit through release
and the command step. A vanished winner means no hit, even with another enemy behind it.
Camera placement and smoothing stay on the ordinary render and update path.

**Change 2 F.** Jump outcomes are owner-only. Rebuild both ends for the new protocol.
Server and owner share the takeoff decision. The owner retains at most 660 samples and reconciles
against a report that covers the outcome. Spell checks and button range use the physical prediction.
The displayed body, camera, effects and picking retain smoothing. The original Beam recording remains
unresolved. Casting order, movement rules and the existing queue stay unchanged.

**Change 2 G.** The owner shows a flight’s takeoff and landing once, including a late continuation
after provisional landing. The two content sets use their existing clips and foot markers.
See the [jump measurements and comparison](audit/movement-foundation.md#change-2-jump-identity).

**Change 2 review, server.** Late inputs keep their recovery window but no longer displace
[buffered steering or jumps](audit/audit-14-prediction.md#late-inputs-and-steering-slots).
Tests cover both arrival orders, repeats and overlapping jumps, including a future input.

**Change 2 review, owner.** A delayed jump result no longer replays a whole turn of movement
under an old root, stun or slow. The input history keeps [reported restrictions](audit/audit-14-prediction.md#jump-reconciliation).
Tests inspect physical movement and the actual Beam and Slash requests before another local step.
With the original Rehearse delivery, the 7.201-yard peak at step 13,910 falls to 0.547 yards.

**Change 2 review, Rehearse.** Empty slots consume the same simulated delay draws without
blocking jump results. The [controlled runs](audit/movement-foundation.md#change-2-review)
separate individual, net and displayed movement. The previous 4.554-yard event was stale
replay. At 15% loss all four copies of 17246 were lost. The [confirmed later takeoff](audit/movement-foundation.md#restoring-the-takeoff-at-17325)
now restores 17292 at step 17325, two steps earlier. Press 17246 remains eligible for late
recovery. With real outcomes at 15% loss the largest physical correction increases from
4.564 to 4.639 yards and displayed frame movement from 4.631 to 4.705. The separate
3.695-yard running jump remains unchanged. No change to casting or tuning.

**Change 2 review, independent disputes.** A continuation of flight 54 no longer clears
the earlier dispute at input 1. Slash still goes to the server immediately. Its predicted
global cooldown waits for applicable evidence. [All 56 cases](audit/movement-foundation.md#independent-jump-disputes)
cover both sets and both delivery orders. The 42,000 movement records and the controlled
runs match `c5e552e`. All 254 comparisons passed the existing Hello procedure.

**Change 3, takeoff eligibility.** The movement step and the cast eligibility query
share the ground and water checks. Collision, gravity and jump speeds stay unchanged.

**Change 3, game step.** A legal stationary wind-up can start on the landing tick.
An accepted jump refuses a new wind-up and stops an active one, including on completion.
[Admission after movement](audit/movement-foundation.md#change-3-cast-admission)
preserves interrupt order for impossible jumps and leaves instants in command order.

**Change 3, client.** A possible landing or unsampled takeoff sends the wind-up
with immediate press feedback. [Prediction](audit/audit-14-prediction.md#change-3-predicting-a-cast-near-takeoff-and-landing)
still refuses a settled ascent and preserves grounded bars and instant attacks.
[Live checks](audit/movement-foundation.md#live-cast-timing) admitted Beam on the
actual landing tick in both sets, directly and with loss. Change 4 will investigate
[eight predicted bars before refusal](audit/movement-foundation.md#predicted-beam-bars-before-refusal)
lasting 19–37 ms directly and 235–383 ms with delay and loss. Cross-step
association and the original Beam recording remain open.
The 42,000 server and owner records and controlled profiles matched `e4ac02a`.
All 254 comparisons passed the existing Hello procedure. No new packets or tuning.

**Change 4, section 1.** A grounded cast refused locally for movement just
after the last direction goes up now submits immediately, without a predicted
bar or cooldown. Pending jumps retain their existing handling. In the
[release measurements](audit/movement-foundation.md#release-measurements)
all 48 presses reached the server. Pair started 24 direct casts and refused
24 with delay and loss. Live, even direct requests could beat the stopped
input. All eight uncancelled release attempts were refused. All four live
controls after a sampled stop launched. Landing association remains open.

**Change 4, section 2, preparation.** Moved the server's per-player state,
outgoing messages and cast answers from Area into server.player. The grounded
stop rule is specified in GAMEPLAY §4. This extraction preserves command order.

**Change 4, stop identification on the wire.** Rebuild both ends. CastSpell now
ends with a four-byte stopInput, initially zero. See audit 8 §4 for the byte costs.

**Change 4, client.** An eligible wind-up sent during a deliberate grounded
release now identifies the last sampled direction or the first neutral sample.
Press feedback, prediction, cancellation and send time are unchanged.

**Change 4, stop admission.** The server can keep a grounded movement refusal
until one verified neutral input. Command order, cancellation and queue ownership
are described in [the movement audit](audit/movement-foundation.md#grounded-stop-admission).
The preserved schedules recovered 40 of 42 delayed movement refusals. In
both remaining cases the server guessed the named successor before its arrival.
Live, all eight releases launched. All four matching cancellations prevented
launch. Landing across steps and the original Beam recording remain unresolved.

## Playing without WoW's files

`data/content_sets.txt` lists what the programs load together: `wow` reads pictures, bodies and sounds from the developer's own client, `free` uses what lies in
`data/free` ([licences](../assets/CREDITS.md)). The line in `local/content.txt` chooses, for the server and for Studio. Without that file it is `wow`. There is no option for it.

```sh
echo free > local/content.txt
source ~/dlang/dmd-2.114.0/activate
(cd apps/server && dub --skip-registry=all build --build=release)
(cd apps/studio && dub --skip-registry=all build --build=release)
apps/server/server --all                    # each of these in its own terminal
apps/studio/studio online Erna/rogue
apps/studio/studio online Olaf/rogue
```

Both sets have the same Rogue and Mage with WoW's numbers. In `free` the Rogue holds a sword and a dagger.
All eleven abilities have individual pictures and launch sounds. Six strikes also play an impact at the target
on hits and critical hits. Misses and dodges leave only the launch. Parries add a metallic sound.
The Mage remains unarmed and shares the
unarmed hook with Slice and Dice. Use `Olaf/mage` for the other class. Two Rogues completed direct and
delayed rounds without the client's files. See [Step 4c measurements and proof](audit/step-4c.md).

### Playing the living weapon

Build as above. From this checkout run each command in its own terminal. Omit both `--loss` options for a direct game.

```sh
apps/server/server --all
apps/studio/studio online Erna/living_weapon_melee --loss
apps/studio/studio online Olaf/living_weapon_caster --loss
```

Press Tab to select the other player. Keys 1–5 give melee Slash, Rend, Impale, Bind and Lash, and caster Shard,
Infest, Beam, Burst and Pin. Both have Harden on 6 and **Lunge on 7**.

To try Impale, start facing a stationary enemy just inside melee reach. Press
3. The cast lasts 1.5 s. On an open hit from 4.75 yards the new gap is 9.75.
Try 7 once as the shove ends. From two yards the new
gap is seven. Try backing the victim against the wall, then 3 and 5 against a
new Beam. Repeat during an actual jump. For an earned instant use Rend and
three qualifying Slashes before 3. Your own Rend must still be active
when each Slash lands. A dodge gives no stack. Look for the lit button
on your own bar.

To try Dash alone, run the server and both clients above. Leave one window idle.
In the other window, without selecting anyone, hold W, S, Q or E and tap F.
Release the movement key to see the endpoint. Try W and Q together after the
15 s cooldown. Both specs travel 8 yards in 0.25 s on clear ground, even backwards.
Turning during the move leaves the direction unchanged. A wall or ledge stops it.
There is no Dash button or cooldown indicator yet. A stationary press fails.

For Lunge, stand on solid ground and face a visible enemy 8–25 yards away with clear sight. Press 7.
Melee rushes toward the enemy's position at launch, stopping 1.5 yards short. The caster
springs 15 yards away. Neither follows a moving target. Walls and ledges can stop either
move early. Both are free, have a 15 s cooldown and use no global cooldown.

Both Lunges temporarily use Sprint's picture and launch sound. See the other
[stand-ins](audit/living-weapon-numbers.md#9-what-is-missing). In `free` the caster looks unarmed like the Mage
but hits with the Mage's dagger. The original eleven abilities have their own pictures, red for melee,
blue for the caster and grey for Harden. In `wow` the outfit names for offline play are `melee` and `caster`.

To see the procs, select the opponent. On melee press 2, then land 1 three times while Rend is up.
Press 3 while moving for the instant thrust. On caster press 2, then 3, then land three uses of 1
while Infest is up. This clears Beam's cooldown. Press 3 again for half the usual cast time.
Look for the main hand lighting up, then both, then the larger lights. Count Shards at the bottom
right of button 1. An empty button counts down to the next use. The lights and the aura end at launch.

For the two big hits, press 3 on the caster at range, then 3 on the melee within five yards.
Look for the dark interval before the ray, and the red light moving down the main-hand sword before the thrust.
At close range press 5 on the melee during Beam to see the charge break. Try 6 before Beam lands
and again after the cooldown without taking damage to compare a shield breaking and expiring.
To reduce shake, put a percentage from 0 to 100 in `local/shake.txt` before starting Studio. Without it Studio uses 100.

**Shortcuts are refused now.** `tools/checkdeps` fails on folders of `data` in code, on options, classes, abilities, maps and sets that are not in `tools/approved.txt`, and on
files past 500 lines, five of which are on a list and may only shrink. Run on commit `ba65a3c`, it refuses the invented class, its five abilities and each `--trial`.
It does not see every shortcut: a new command word without dashes, or a `bool` for a mode, is for the review to find.

## Where the work stands

| Part | State |
|---|---|
| `core`, `tools/checkdeps`, `tools/check.sh` | Done for what exists. Tested on Linux only; **Windows has never been built** |
| `game`: fight | Frost mage, combat rogue and the living weapon's first eleven abilities, both Lunges and Dash, with any number of sides. Missing: healing, silence, forms, stack groups, respawn |
| `game`: movement, collision, line of sight | Done on one small arena: running, jumping, steps, slopes, swimming. Missing: falling damage, doors, moving platforms |
| `client`: world from messages | `ClientState` follows a match through the generated dispatcher. Visible units, auras by slot, casts, vitals, cooldowns and match results come from the server. The client rounds facing before predicting, replays inputs, tracks others and takes back a refused cast by request number. Studio's online mode draws that picture. The offline fight and script remain available |
| `client`: screens | Player and target with health, power, cast bar, auras and combo points; twelve buttons with cooldown, range, power, stored uses and stack alerts; own auras; error lines; numbers over whoever is hit; nameplates, with the target's cast (V: enemies, Shift+V: friends). Places, sizes and pictures are WoW's, as rows in `data/ui`; names and icons of spells in `data/look`. Missing: mouse-over and clicks on nameplates, clicks on frames and buttons, the bar's art, the flash when a cooldown ends, the fade of combo points, the second ring when an attack begins |
| `client`: animation, camera, keys and mouse | Standing, walking, running, sideways, backwards, jumping, landing, turning on the spot, stun and death; camera and mouse by WoW's numbers; strikes and casts over running legs. `data/look/motions.txt` says which clip shows what. Strikes queue, parries, dodges and flinches come at the marker of the hit. Missing: fidgets in between are by weight only, blocking, two-handed weapons, sheathing, key bindings (the keys are WoW's and fixed) |
| `client`: targeting | Tab, click, clear, and the nearest enemy for an ability without a target. Missing: friends, assist, focus |
| `server` | The order of a player's inputs, and the **area**: it runs the rules for a fixed list of players and decides what each is told (audit 8 §4.6): stealth, answers to every press, the queue, interrupts with locked schools, auras in their places, health and power, snapshots, coming back. Whole fights are checked by a client that only reads the messages. **The gate** (audit 8 §4.7): login with a ticket, refusals, states, rates, silence, a second login that takes over; and matches of whoever waits longest. `apps/server` runs all of it behind TLS, for this machine only, with tickets that prove nothing. Missing: `auth` and real tickets, `characters`, taking a leaver out of the match, map rotation |
| `formats` | Reads WoW's archives, tables, pictures, models, buildings, ground, light, skeletons, clips and bodies with armour, cape, helm, shoulders and weapons, dressed by the client's rules. Missing: guild tabards, glowing eyes, the shine and glow on items, quivers, sheathed weapons, water, particles |
| `platform` | Window, OpenGL, keyboard and mouse, files, letters from font files (FreeType), loudspeakers (ALSA), TCP sockets (epoll), private files, on Linux with X11. Missing: threads, all of Windows |
| `gpu`, `scene`, `render` | Nagrand Arena and moving humans in season 8 armour (`data/look/outfits.txt`), with sun, sky and fog, the interface over it and the circle under the target. Missing: shadows |
| `assets` | Plain structs, a bounded reader for our own meshes, animation and RGBA files. Missing: shipping packs and background loading |
| `apps/studio` | Two windows can fight through the local server on the small arena, with optional line simulation. Offline in Nagrand the other human stands, or comes and uses what it may at random. What happens is also written in the terminal. Also walks a human through a map with the real rules of movement and real walls, or looks at it, straight from the client's files. `apps/cook/import_scene.py` imports the free meshes offline. The D command still inspects maps |
| `ui`, `uimodel` | Widgets from rows, WoW's anchors, strata and layers, text with outline and shadow, bars, sweeps. Missing: mouse, focus, text input, templates, Lua. **The rows are for now:** with `uiscript` the layout becomes Lua tables (ARCHITECTURE 3.3) |
| `protocol` | The 27 messages of the slice (audit 8 §4.5): serializer, hash and dispatch are generated from the structs. The client handles all messages sent to it. The gate enforces the rates |
| `audio` | Mixes 32 sounds by WoW's curve of distance, with limits for groups and copies; the player's own come first. The fight has clicks, casts, launches, impacts, swings, hits, parries, cries, steps and fizzles, as rows in `data/look` (audit 11 §10). Missing: missiles in flight, music, places, voices for errors, volume settings. **Nobody has judged it by ear yet** |
| `net` | In-memory and TLS 1.3 connections, stream framing and acceptance limits, batched writes, a last write at close, packet statistics and seeded line simulation. Linux loopback tested with OpenSSL 3.0.13. Development builds support certificate creation and pins. The gate uses it. The client has been exercised through the in-memory pair, simulated line and Linux TLS loopback |

**To look:** put the folder of a 3.3.5a client in `local/wow.txt`, run `dub --skip-registry=all build --build=release` in `apps/studio`, then from the repository
`apps/studio/studio fight pvpzone05 4055 2921 14 rogue mage` (yours, then the other's). W, A, S, D, Q, E and space move; the right mouse button turns the body, the left one only the camera; the wheel zooms;
1 to 0, - and = use the bar of `data/look/bars.txt`, Tab and clicks select, T attacks, P makes the other one fight, Ctrl+S turns the sound off and on, R begins again, escape stops the cast, then clears the
target, then ends. `studio script` plays the same from a list of keys and saves pictures and the sound. Started without arguments it lists its other commands. Without that file the tests that need WoW's files are skipped, and say so.

**To play through the server.** Build both programs in this checkout. From the repository, start
`apps/server/server --all`, then `apps/studio/studio online Erna/mage --loss` and
`apps/studio/studio online Olaf/rogue --loss` in separate terminals. Omit `--loss` for a direct connection.
An optional port goes after `--all` and after each ticket, before `--loss`. Use different names, since the same name takes over
an existing connection. The gate accepts development tickets on 127.0.0.1 only. Studio pins the certificate in
`local/server/fingerprint.txt`. The match starts with the second arrival. Strafe past the pillar and close the distance before using Tab.
P and R apply only offline. The server puts both players back in the queue ten seconds after the result.

**Step 4c2.** Studio's `fight.d` went from 799 to 399 lines and is off the long-file list.
Both paths use `client.play` for actions and selection and `client.view.presentation` for the stage, sounds and HUD.
Studio supplies the connection to `client.online`, which drives `ClientState` and applies the results of `client.predict.feedback`.
The app takes commands on the same key press or click. Only notices for reporting wait in a queue.
A deliberate change of target plays its cue immediately and puts `SetTarget` ahead of dependent commands on the connection.
The offline test selects a target before each action and counts zero deselection cues on R and one on Escape.

**Still missing from ARCHITECTURE §3.2.** Solo play through the in-memory connection. Studio still steps its own offline world
with the local opponent, handles P and R and supplies positions between steps. It gives the same presentation the events of each step.

**Comparison with `40e6c6c`.** A temporary harness replayed two offline Nagrand scripts and four two-player fights per content
set through the in-memory gate and matches. All 214 files matched byte for byte, including 184 pictures, 20 sound files and
10 traces. The traces include the frame, key, cast prediction, outgoing message bytes, press cue, bar on return and events.
The delayed runs include a refused Frostbolt after Stealth, repeated presses and an interrupt. The first extraction of
`Play` sounded a deselection on restart. Recording the player's choice in `changed()` fixed it with the original comparison unchanged.
Separate live checks used two Studio windows through the local server with each set, directly and with 100 ms each way and
2% simulated loss. Both windows drew the fight and produced audio in each run. Judging the sound by ear is still open.

**Step 3, `6202780`.** The user approved merging with the existing checks. Reviewed afterwards, on 19 December 2026; see below.
Online Studio sends the reply returned by `ClientState.read` on each area entry. It waits for the owner's
movement state before accepting input. It counts elapsed steps through pauses and uses `ClientState.move` for the facing on the wire and in prediction.
`client/source/engine/client/view/matchview.d` gives the existing controls and displays a dense list of the units still in sight. The online world is never stepped.
The player's cast bar, pose, sound and global cooldown follow the prediction. A press before the first answer or inside the
400 ms queue leaves a running bar alone. The next cast starts at zero when the server starts it. Instant motions are tagged with the request so that
a refusal can also remove a queued strike. The HUD uses the server's names. In narrow online windows it shrinks to fit the action bar.
The development view draws the server map's collision surface in one material. It has no water surface or separate scenery.

**Spell queuing, 19 December.** Audits 2, 11 and 13 now distinguish early casts in Wrath from Cataclysm's adjustable
GCD queue. The original cast bar checks the cast ID on failure. Our one waiting request per caster, 400 ms window
and replacement by a newer eligible queued request are project choices. The research changed documentation only.

**Review of steps 2 and 3, 19 December 2026.** Eight faults were put in on purpose and five were caught. Found and repaired:
everybody's animation, sounds, cooldown sweeps and plates began again whenever somebody came into sight or left it, because units are numbered without
gaps and everything was rebuilt (`client/view/moves.d` now carries it over); a number over somebody whom the hit had just revealed flew over the middle of
the map; and a server that says nothing was not noticed. The player is now told after 3 s, and it ends after 10 s (audit 8 §5.3). Tests were added for these,
and for the three faults that nothing had caught.

**A stall of more than 2 s disconnected the player; repaired too.** A client goes on sending 60 inputs a second while the server or the line stands still,
and the gate took what then came at once for a flood. After a silence of more than 1 s it now also allows what an honest client sends in that time, for 10 s at
most. The input queue drops what is more than a quarter of a second old (ours), so nobody walks behind their own keys afterwards.

**Checks.** `apps/studio/test/engine/apps/studio/test/online.d` drives two Studio fights through the gate and matches, directly and with
100 ms delay each way and 2% simulated loss. It checks the first displayed running step, the distance and both views after stopping,
a paused window, disappearance during a cast request, a refusal while another cast is running, cancellation, haste, damage and cooldowns.
The direct run covers seven yards in 60 inputs. On the seeded delayed line the server holds one input for an extra step and covers
61 × 7/60 yards. Deliberately omitting AreaReady, showing an empty cast prediction or sending the whole backlog after a pause each failed a test.

**Two-window check.** A temporary driver outside the repository sent key events to two visible Studio windows on Linux against
`apps/server` over loopback TLS with `--loss` (100 ms each way, 2% loss and 100 ms retry).
In a run through death and the next match, the longest observed single running step on either owner was 0.1342 yards.
The first Frostbolt showed a bar and 1210 ms global cooldown before the answer. Stealth hid the target. The server returned
`cannotSee` for request 1, and both timers were gone in that sample. Pictures before and after showed the error, no lingering bar or target,
and unchanged mana. Both players later dealt damage and saw the same winner. A separate refusal with the target still visible
returned `outOfRange`. The client cleared the pose, sent the stop cue for the loop, and showed the error with the target still selected.
In another run a replacement login during a cast
resumed with 58% of the bar filled and the old window received `replaced`. The offline script also produced two pictures and a WAV, with the target losing 2788 health.
In a separate run with `--loss`, pressing Frostbolt every 100 ms for 43 presses gave three launches and three hits.
Bar progress never went backwards within a cast across 355 samples. The gate tests also check that replacing a queued Frostbolt
with Fireball leaves the first Frostbolt's launch on tick 112 after its start, on both connections.
The Linux run of `tools/check.sh` ended with `all checks passed` without skips. These were scripted runs.
Nobody has judged the feel or sound of the online fight.

**Step 2 checks.** The tests in `apps/rehearse/test/engine/apps/rehearse/test/world.d` play whole fights through `Gate` and `Matches`.
They compare both views against the rules at each server tick once its last packet arrives, including on a seeded line with 100 ms delay each way and 2% loss.
They also cover stealth and return, replacement login during a cast, and the next match on the same connections.
A match with 92 players checks that each client receives all 91 other poses when the server splits a snapshot across two packets.
A gate test checks the welcome rates, two ping replies with the current area tick and removal of both clients' views on server shutdown.
Rehearsals check names even when logins arrive in reverse order. Each hit, cast answer and cast end must add exactly one matching event
to the client's list for that step. The lists must be empty at the start of the next step.
Three deliberate faults each failed a test. They used unrounded facing, kept a removed unit, or answered the newest press regardless of request number.
The last fault needed two presses of the same spell a tick apart to expose it.
A backward jump checks the buttons sent, the local rise of 0.129912 yards before any reply, and replay after only the first
backward step was acknowledged. Dropping the jump from prediction or the backward button from the packet each fails this test.
Each movement button is also checked separately in the replay history and the outgoing packet.

**Step 2 review.** A delayed input could start the next match's queue at the previous match's number. The new `AreaReady` reply separates commands
on the ordered stream (audit 8 §4.5). Both ends need rebuilding because the protocol hash changed. Casts surviving a disconnect now lose their request numbers
and a snapshot at the tick of a spawn updates the pose used for interpolation. Rehearsal tests exercise running after a delayed rematch, reusing a request
while a previous cast finishes, jumping out of stealth, replay after a root and bar timing after confirmation.
The rematch test checks the interpolation clock on entry. With no network delay, the observer sees 6.3 yards of a
seven-yard run after one second because motion is shown 100 ms behind. Retaining the old clock fails the test.

**Movement after a pause.** The server can guess up to six inputs while a client is paused (audit 14). Prediction now accepts
a newer snapshot even if it acknowledges more inputs than the client sent. The next press follows the last guess. A rehearsal checks
that the server takes that press immediately and the client smooths the correction without resending guessed inputs.
If only the replies pause, the input ring grows to preserve all pending steps. A three-second run checks that draining 60 snapshots
together leaves both the predicted and displayed positions 21 yards from the start.
Checks cover the 15% fade each step and corrections just below and above three yards. The updated audit 14 measurements
show fewer corrections but a larger worst jump at 300 ms ping, 150 ms jitter and 15% loss. The caller must count local steps through pauses.

**Cast timing after packet loss.** When several server ticks arrive together, the newest one limits the time left on the confirmed
cast bar and global cooldown (audit 11 §5). A rehearsal delivers the start at tick 62 and a refusal at tick 68 together.
The bar keeps its progress and fills by tick 174. The global cooldown shows 1116 ms left instead of 1216.
A second test delivers damage on the launch tick or one tick earlier in a burst. The 500 ms pushback uses the rate at
confirmation even if the remaining part of the bar has to fill in less than a frame.
A ping reply between snapshots also advances the area clock. Its tick bounds both timers and dates the next press.
With simulated jitter and loss a full bar can still wait for a late launch packet (up to 150 ms in 336 casts).

**Interrupts.** A rehearsal checks that Counterspell immediately clears the interrupted player's cast bar and global cooldown.
The eight-second frost lock survives a refused second cast, leaves fire available and preserves Ice Barrier's longer cooldown.

**Dropped requests.** Cancelling a queued Fireball or replacing it with Ice Lance must reveal the running Frostbolt at
its original progress. Both cases check the bar and global timer immediately after the dropped request and the outcome at launch.

**Requests out of order.** A new press can start a cast on the first ready tick before the server tries the older queue.
The confirmed cast and global timer now take precedence while it runs. A rehearsal checks request 3 starting at tick 75
and request 2 starting at tick 187. Its bar resumes from the progress visible at the newer press, even if the intervening
cast ran longer than the entire predicted duration of the older one.
A second case checks three successive instants taking the global cooldown ahead of a queued cast. An instant outside
the global cooldown leaves the queued prediction alone.

**Queued casts on reconnect.** `Cooldowns` now carries the global time as well. A reconnect gets the time left and learns of a new cooldown if the old
queue starts a cast or launches an instant. Neither gets a reply with the old request number. The new field changes the protocol hash again.

**Rejoining a running match.** The first step after rejoining sends a movement snapshot even between scheduled updates.
A replacement connection waits for this snapshot before predicting, even if the spawn arrives first. Its first input respects a jump or stun. The server sends the owner's combo points and resumes visible casts with their elapsed time. The `CastStarted` layout
has changed. The server determines who is visible before sending aura caster ids. A delayed refusal reporting the same global deadline cannot restart
an expired timer. Both views are checked for power type and maximum as well as current power.

**Corrections after review.** Each snapshot gives the owner the facing accepted by the server, including turns refused during a stun. This changes
the protocol hash. A stop followed by a queued cast in the same step preserves the new global cooldown. When a unit enters sight, the server supplies
casts already in progress and identifies previously hidden aura sources and cast targets. A third player crossing the sight distance tests both stages.

**Movement on entering sight.** A jump out of stealth between snapshots used to leave a ground pose in the interpolation history.
`SpawnUnit` now carries the same movement flags as a snapshot, including the alive flag. That adds two bytes and changes the
protocol hash. A rehearsal checks jumps and swimming on each tick of the snapshot interval and again after the next snapshot.
An observer entering sight on tick 4 can tell a root from a stun before the next snapshot. Removing the held flag from the
first pose now fails that test.
The server keeps the owner's full position and rounds other units to the snapshot grid on spawn. A stationary player
leaving stealth no longer drifts when the next update is late. The rehearsal checks the first facing as well as position.
Forcing that facing to zero fails the test.

**Leaving sight and ending a match.** Live aura casters and cast targets become unknown on removal. Past hits keep their participants.
A match result stops local cast bars, including a confirmed cast still recorded in the final server state. Whole fights now check damage totals
against health lost and cover jitter reversing login order or separating the result from the last snapshot.
A second press refused during a confirmed cast must restore the first bar with its elapsed time and original cooldown. A deliberate fault
that erased the bar now fails the rehearsal test.

**Death during a running match.** Zero health ends the owner's steering and cast predictions immediately. Viewers receive a snapshot
on a visible death even between scheduled ticks. Four-player fights check death while running, swimming and jumping. A late move cannot
make the body slide after death, and a fall continues without steering.
A result that precedes the final snapshot keeps the death flags,
and other players stop extrapolating a run or swim as soon as zero health arrives. They still interpolate to the death pose
when its snapshot arrives. An observer who loses sight of a jumping player during Vanish gets the airborne pose on the tick
death reveals that player. Zero health also clears the owner's remaining movement correction before the snapshot arrives.

**Power from effects.** Owners and anyone targeting them now receive power gains from spells and refunds on the same tick.
Only regeneration may wait six steps for those viewers. A rehearsal checks that Combat Potency raises 61 energy to 76 on tick 91,
even though the last report was 60 on tick 86. It also checks the first report after 15 steps for an unselected unit and
the immediate health update on selecting an injured unit. Delaying the first report by one step fails that test.
The area remembers the last gain by unit. A viewer who selects the unit one tick after the gain gets its new power
on selection, even if the previous report was just three steps ago.

**Final movement.** The server sends a snapshot on every match's last tick. The result ends input replay and smoothing for the owner.
Other units show their last pose immediately, without the usual 100 ms delay or extrapolation. Tests check final positions on arrival and two
seconds later. They also check whether each unit is alive, held, allowed to turn, airborne or in water.
The last tick also reports all changed health and power, including visible units that nobody selected. A duel with neither player selecting
a target checks that both know the final values while combo points remain private.
The match clock is checked at the tick of each result or status. A 90,000-step draw covers a login after one minute and both sides still alive at timeout.

**TLS check.** A separate local probe ran two instances of `ClientState` against `House` on Linux loopback with a temporary development certificate.
It measured 7.00001 yards in 60 running inputs, saw an aura on both clients, replaced a connection with the aura and cooldown active, and checked
that closing the server cleared both views. A second Linux loopback probe reused the rehearsal comparison across 180 matches with
100 ms delay each way, 20 ms jitter and 2% simulated loss. Clearing consumed samples lowered peak resident memory from 679 to 16 MiB
for the same 583,824 player ticks. After the changes to power updates, the probe at `22c2b34` checked gains separately
from regeneration. It passed 180 accelerated matches covering 590,576 player ticks on the same simulated line.
These were manual checks outside the repository.

**Limits.** The owner receives the number of combo points but the protocol omits their target (audit 8 §4.5).
Online Studio prints changes to the count in the owner's terminal. The target frame leaves the points off because it cannot assign them reliably.
The client takes predicted cast times from the caller. Studio uses the shared calculation in `game/cast_.d` with the current baseline loadout and received auras. A separate server
issue found during review predates the client work. A unit disconnected while running can keep moving at its previous speed.

**Step 4d1, first part.** Both sets load two temporary classes from `data/classes`. A duplicate there fails,
as does a patch for a nonexistent row. Each class gets its own training passive. Melee regenerates 20 energy
per second and deals half damage with both auto attacks. Caster keeps full dagger damage. Physical criticals
add 50% on both, the same bonus spells already had. Shard now has three stored uses in addition to its damage row.

**Two play tests, 19 December 2026.** The user found fights too slow, damage too small and the fight dead. Resilience is gone from both specs and Slash costs 35 energy.
Then the caster's damage went up by half, and Impale does twice as much with a 6 s cooldown. [What it gives](audit/living-weapon-numbers.md#7-what-it-comes-to). At that point in `free` the caster showed only a cast bar. The user asked for visible effects next and procs before ultimates.

The [tests](../apps/studio/test/engine/apps/studio/test/livingweapon.d) check all eleven abilities and four
critical hits against the real rows. The Step 4c2 Rogue and Mage comparison still matches all 214 files byte for byte.
Two Studio windows played through the server on each set, directly and with 100 ms delay each way and 2% simulated loss.

**Step 4d1, part 2A, is merged.** Beam and Impale use three tables in `data/classes`.
The client draws the charge, ray or sword trail and the hit. It pauses only the two bodies' clips and shakes
only their players' cameras. See [the timings and measurements](audit/audit-11-feel.md#living-weapon-step-4d1-part-2a)
and [real-row checks](../apps/studio/test/engine/apps/studio/test/effects.d). The server and rules are unchanged.
Both the separate `client.view.channel` extraction and the completed effects match all 214 Rogue and Mage files
byte for byte. Offline events reach the animation, model and sound listeners in the original batches. The test
for each new hit checks the target's drawn head against `flinchCritical` from the contact frame through 200 ms.
Both sets ran through the server directly and with 100 ms delay each way and 2% simulated loss.

**Impale wind-up.** In both sets the `spell_motions` row now asks for `aimMarker = swing` on
`strikeDagger`. Studio checks the swing precedes the hit in every variation before joining a fight.
The sword draws back to that frame and holds silently until the final 100 ms. The same variation
continues into the stab. Only the wait for contact has a 500 ms limit. Auto attacks during the hold
keep their sound and number. Moving cancels the cast, glow and pose. Starting while running is refused.
The two functions that renumber pending damage moved unchanged from `client.view.stage` to `client.view.moves`.

Both sets ran through the server directly and with 100 ms each way and 2% simulated loss. All 214 Rogue
and Mage files match byte for byte. Beam's frames and audio match the merged part 2A in both views of both sets.

**Play test, 19 December 2026.** Hampus played Beam and Impale. Both feel heavy. Keep their style
and values. The other nine abilities feel slightly useless, partly because nothing shows when they hit.

**Step 4d1 part 2B, merged.** Slash and Rend follow their own swing and contact,
including while queued. Shard flies from the release marker. Rend and Infest pulse on server ticks.
Burst takes its ten-yard radius from the targeting data. Infest, Pin, Bind, the slow and Harden follow
aura slots on re-entry. Lash scatters an interrupted charge in its own colours. An exhausted shield
breaks, an expired one fades. The [measurements and sources](audit/audit-11-feel.md#living-weapon-step-4d1-part-2b)
include both views. All 214 Rogue and Mage files and both views of Beam and Impale still match.

**Part 2B review.** Slash and Rend fill the blade sweep, with a torn rim on Rend. Both flash at contact.
Infest stays bright between ticks. Shard has a larger crystal and tail. Harden fits the dressed model
when it loads. Bind winds from the ankles to the knees. Both draw front faces in depth order. Unanswered
predictions and missing melee results retain the one-second limit. Missile release names are translated
on import. See [measurements](audit/audit-11-feel.md#living-weapon-step-4d1-part-2b).

**Shard review.** Renumbering keeps the last drawn hand and chest of each unit still visible.
Confirmed missiles get the flight time from `game.launch.flightTime` plus the existing second for
a missing result. A new matching launch retires an overdue shot, even when the second trip is shorter.
At 19 yards the release and path match through entry and removal. At 30 yards with `--loss`, both views
show the crystal on frame 60 and impact on frame 61. The 214 Rogue and Mage files still match.

**Batched delivery.** The client now presents hits and cast endings in receive order, including within
one server tick. In both views a delayed hit from tick 89 delivered with the next launch at 117 leaves
the second Shard in flight until tick 165. If the first hit never arrives, only the second impact shows.

**Receive order accepted, 20 December 2026.** Kick and Lash now land before the interrupted cast
stops on the same frame. [Audit 11](audit/audit-11-feel.md#receive-order-and-interrupt-comparisons)
records the two changed traces, eight changed audio streams and their cause. The original comparisons
remain available. The separate receive-order baseline checks all 214 Rogue and Mage files and all
40 effect streams exactly.

## Next

Hampus approved the free-set playtest of the melee and caster on 20 December 2026.
[Part 3](audit/living-weapon-numbers.md#part-3-decisions-20-december-2026) is merged.
The [two Lunges](audit/living-weapon-numbers.md#part-4-both-lunges-21-december-2026) are the first
piece of part 4. Hampus approved their merge. Try Dash and both versions of Impale
in the combined playtest. Compare the damage measurements in §7 before changing any numbers.
Step 4c still awaits the user's play test of the Rogue.

**The bot fights say nothing about balance.** With season 8 gear, poisons and talents the mage wins 17 of 800 against the rogue; before, it won about 95%. The
mage's bot stands still: it never kites, has no Blink, Deep Freeze or Water Elemental, and nobody has the PvP trinket. Judge balance with people.

The order of the whole game is in [GAMEPLAY-AUDIT.md](GAMEPLAY-AUDIT.md), section 4.

## Research

*Yes*: read in detail in several sources, written down with a plan. *Partly*: we have a design, but did not study how WoW or others do it, or did not
finish. *No*: at most mentioned. **A subject that is not *yes* gets researched before its code is written.**

| Subject | Done? | Where, or what is missing | Needed before |
|---|---|---|---|
| Stats, ratings, powers, health | Yes | audit 1 §2-4 | done |
| Weapons, swing timers, hit tables, armour, resilience | Yes | audit 1 §5-8 | done |
| Spells, auras, procs, stacking, diminishing returns | Yes | audit 2 | done |
| Early casts in 3.3.5a | Partly | [Client, timing evidence and emulators](audit/spell-queue-335a.md). Build 12340 can send during a longer cast once local cooldowns allow. The original server cutoff and replacement policy remain unverified | Before claiming exact Wrath timing |
| Movement, collision, maps, visibility, stealth | Yes | audit 3, [movement foundation](audit/movement-foundation.md) | baseline only |
| Creatures, threat, encounters, quests, loot | Yes | audit 4. Pathfinding only in outline | Creatures |
| Items, slots, sockets, enchantments, trade, mail, auction | Yes | audit 5 | Items |
| A real set of level 80 PvP gear, as numbers | Yes | audit 12: season 8 totals, in `data/baseline`. Procs of trinkets and enchantments are left out. No 2010 character sheet found to compare with | Balance |
| Queues, matchmaking, battlegrounds, arena rating | Yes | audit 6 §8-10. Alterac, Strand and Isle in one emulator only | Public matches |
| Chat, groups, guilds, moderation | Yes | audit 6 §1-7, 13 | Public matches |
| What the interface shows: frames, bars, tooltips, targeting, macros | Yes | audit 6 §14-21 | Client slice |
| Combat UI, inspection and a social zone between matches | Partly | [Audit 28](audit/audit-28-ui-and-social-hub.md) and [recommended order](ROADMAP.md#combat-ui-and-the-social-zone). Inspection permissions, duel boundaries, reset and transfer rules remain open. | Plan ally selection before healer testing. New proposals await approval. |
| The interface toolkit: layout, text, fonts, input, focus | Yes | audit 10. Text input for East Asian languages and small text are untested | `ui` |
| Animation: states, blending, upper body while running, timing of hits | Yes | audit 7, measured on the human male, and built. Only single pictures were looked at | `render`, client slice |
| Assets that are free to use | Yes | [Intake](audit/step-4b-assets.md), [credits](../assets/CREDITS.md) and [body and court](audit/step-4b.md), [Rogue](audit/step-4c.md). Check each later addition separately | Step 4c |
| Rendering and WoW's file formats | Partly | audit 9: enough for a human in Nagrand Arena, and built. Untested: shaders, interiors with portals, water, transparent models, particles | `render` |
| Camera and mouse | Yes | audit 6 §15, read again in the client and built | Client slice |
| Sound, spell visuals, what happens at the key press | Yes | audit 11. Sound is built. Beam and Impale have visuals | `audio`, client slice |
| Prediction and other players' motion | Yes | audit 14, with measurements. Sources mostly as search summaries; no real network tried | done |
| Opcodes and messages | Yes | audit 8 §4.5 lists the 26 current messages. The original estimates in §§4.2–4.3 were 23 for the slice and 46 for a first public arena | `protocol` |
| Authentication | Yes | audit 8. The emulators' login servers were not available to read | `server` |
| Encryption | Yes | audit 8: TLS 1.3 over TCP with OpenSSL. QUIC was dropped from the plan | `net` |
| Server structure, services, failures | Yes | SERVER.md | `server` |
| Storage: schema, migrations, backups | Partly | PostgreSQL is chosen and transactions are designed (SERVER.md); the rest is not | `store` |
| Cheating: bots, aim, modified clients | Partly | audit 3 §2 covers movement | Public matches |
| Launcher, patching, crash reports | **No** | | First outside tester |
| Watching matches and replays | **No** | Replays follow from determinism; viewing them is not designed | After arena |
| Accessibility: colours, text size, key remapping, gamepad | Partly | audit 10 has the minimum; gamepad is not studied | Client slice, at least colours and keys |
| Teaching a new player | Partly | audit 11, half a page | First outside tester |
| Privacy, age and legal duties when strangers have accounts | **No** | | Public test |
| How we judge "fun": who plays, what we measure | Yes | audit 11 §7. The pass lines are guesses | End of the client slice |
| Hero games: roles, ultimates, objectives, respawn, changing hero, time to die, movement; and what depth remains without aiming | Partly | [Audit 16](audit/audit-16-hero-games.md): builds, readability and the shows behind the living weapon. Missing: objectives, respawn, ultimates, time to die | Roadmap step 4g |
| NPC spells as ideas for our classes | Yes | [Audit 17](audit/audit-17-npc-spells.md): boss scripts joined with Spell.dbc. Not their looks, and not creatures without a script | Each new class |
| Modern WoW's abilities as ideas for our classes | Yes | [Audit 18](audit/audit-18-modern-spells.md): active abilities and PvP talents of client 12.1.5, with its PvP numbers. Not how they look or feel | Each new class |
| How modern WoW makes a hit feel heavy | Partly | [Audit 20](audit/audit-20-modern-hits.md): shake, trails, body and timing from client 12.1.5's tables. Not sounds, and the game was not run | Tuning of effects |
| Buttons that light up | Partly | [Audit 21](audit/audit-21-button-glow.md): when, how and how long, from client 12.1.5. 90 rows of an unknown type, and the game was not run | Glow on a ready Impale and Beam |
| WildStar's telegraphs and abilities | Partly | [Audit 19](audit/audit-19-wildstar.md): shapes, warning times and ideas from build 16042. Not tried in our game, later tiers and talents not read | Shapes on the ground; each new class |
| Anime powers, ninja movement and combat warnings | Partly | [Powers and counterplay](audit/audit-22-anime-powers.md), [movement and WildStar follow-up](audit/audit-23-ninja-movement.md). Research only. | References for review |
| Weapon silhouettes and movement | Partly | [Visual directions for all ten specs](ROADMAP.md#weapon-silhouettes-and-movement). The Living Weapon melee's sword and dagger remain test equipment. | Review forearm blades and stance before choosing final animations. No new assets or implementation approved. |
| Anime fight rhythm, impact and burst | Partly | [Audit 26](audit/audit-26-combat-rhythm.md) covers five scene studies, attack cues, recovery and casting. The eight-yard duel is calculated and awaits replay. | [Comparisons and rejection criteria](ROADMAP.md#combat-rhythm-and-impact). No prototype or implementation approved. |
| Living Weapon biological resources | Partly | [Audit 27](audit/audit-27-biological-resources.md) compares melee commitments, caster ammunition and what opponents can read. The timing examples are calculated. The Energy waiver differs from the paid release now playable. | [Experiments and rejection criteria](ROADMAP.md#living-weapon-resources). Energy and Mana remain. No primary resource replacement approved. |
| Anime scenes, village life, missions and progression | Partly | [Audit 29](audit/audit-29-anime-scenes.md) connects specific scenes to player choices and [rejection criteria](ROADMAP.md#anime-scenes-and-playable-rules). | Design research. No new mode, map or progression system approved. |
| Experimental gameplay mechanics | Partly | [Proposals and rejection criteria](ROADMAP.md#experimental-gameplay-mechanics) for combat rhythm, movement, duels and team fights. | Review [tendril and Pin outcomes](ROADMAP.md#living-weapon-duel) and [isolated Strain comparisons](ROADMAP.md#strain-and-overgrowth). |
| Living Weapon, casting while moving and skill through rematches | Partly | [Duel calculations, alternatives and rejection tests](audit/audit-24-living-weapon.md). No gameplay change. Human comparisons remain open. | [Roadmap playtests](ROADMAP.md#living-weapon-playtests) during 4d1 and 4d2 |
| Class weaknesses, talent pairs and team play | Partly | [Roster research and source index](audit/audit-25-classes-and-talents.md). Draft kits remain unapproved. | Compare existing choices first, team tests when supported |
| Movement and cast timing | Partly | [Original investigation](audit/movement-investigation.md) at `eae1f41` and [later branch evidence](audit/movement-investigation.md#the-running-jump-at-step-7000) through `e4ac02a`. | Same-step casting is merged. Late direction and cross-step association remain separate. |
| What WoW changed after 3.3.5a, and why | Yes | audit 13, from public sources, some seen only as search summaries | Tuning |

**Limits of the references.** Emulators can share mistakes. The WoW rules research used client data and code without a recording comparison. For our own design, distinguish scene references, calculations, deterministic replays and human experience. Read the limitations in each study.

## Open decisions

**Client imports.** ARCHITECTURE requires separate dependency checks for `client.state`, `client.predict`, `client.view` and the
other parts of `client`. The current `checkdeps` applies one rule to the entire `client` directory.

**Open:** does melee need more reach when both run, as in WoW (audit 14)? Decide with people playing.

Older ones are in GAMEPLAY-AUDIT.md, section 5. Audits 7 to 13 each end with smaller ones.

**Decided by the user on 18 December 2026:**

| Question | Decision |
|---|---|
| Respond at the key press: cast on press, show the cast bar and own instant attacks before the server answers (WoW does neither) | Yes |
| Keep our 400 ms spell queue window in `data/tuning` | Yes, done. [Wrath timing evidence](audit/spell-queue-335a.md) |
| Season 8 gear, and a frost mage with legal talents | Yes, done |
| Rogue: combat with a sword, or subtlety with daggers | Combat first |
| Copy WoW's widget model, or run its interface files | Copy the model |
| First real map | Nagrand Arena |
| Transport | Encrypted TCP, as WoW. Audit 14 has measured what it costs on a lossy line; reconsider when testers suffer from it |

**Decided by the user on 19 December 2026:** PostgreSQL; and what our own game will be, in [DESIGN.md](DESIGN.md): like the old Overwatch or Marvel Rivals, with an MMO's tab
targeting. 6v6 over an objective, equal gear, arena as the smaller mode. Later that day: our own classes with specs and talents in the style of sci-fi horror anime,
instead of fixed heroes and instead of starting from WoW's Rogue. The living weapon comes first.

ARCHITECTURE, SERVER, GAMEPLAY §4 and LOOK say the same as the table since 18 December. They still describe large battlegrounds, creatures and item trade, which are not being built.

**Where the audits disagree:** audit 11 lets a damage number wait 200 ms, a guess; audit 7 measured the hit at 266 to 900 ms into the clip. Use audit 7.

## Practice in one window

From this checkout, build Studio and run the existing fight command.

```sh
source ~/dlang/dmd-2.114.0/activate
(cd apps/studio && dub build --build=release --skip-registry=all)
apps/studio/studio fight small_arena -5 -3 0 living_weapon_melee living_weapon_caster
```

Use Tab to select the caster and P to start. Try 5 to interrupt a committed
cast. If the bar disappears early, keep your interrupt and follow the retreat
with W. Once in reach, press 4 to root and 1 to strike. R rematches in the same
window and clears the previous errors and notices. Press Tab again. P turns the opponent off and on. There is no advance
warning of a feint. The [practice row](../data/classes/practice.txt) and
[decision timing](audit/living-weapon-numbers.md#studio-practice-opponent)
belong only to the Studio partner. Launching Lash releases your existing
Bind. Try the reverse order too. Each costs 25 Energy.

For a configured area, fight and script use the set in local/content.txt and
take class names. Original WoW maps still take outfits as before. Practice
uses local steps with ordinary commands. It does not simulate network delay.

For a controlled shove, leave P off and walk forward until just inside
melee reach. Compare 3 alone, 4 then 3 while rooted, and 4 then 5 then 3.
Lash must launch before the wind-up to free the target. For a wall
comparison start at x = 10.42 in free or 28.42 in wow, keeping y = −3
and z = 0. The caster starts about 1.25 yards from the wall. The shorter
gap after impact keeps Lunge out of range.
