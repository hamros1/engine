# Implementation plans for all liked ideas

Made on 22 December 2026 by reading the code at commit 8056085, for all ideas in [IDEAS.md](IDEAS.md) and [DESIGN.md](DESIGN.md). **The user agreed to the order and to dropping four ideas on 22 December 2026.** Names and numbers were not on that page: see the last section. Nothing was built or tried, and claims about the code are checked again when a batch begins.

- **WoW numbers:** they come from `docs/IDEAS.md` and audits 17–18. I did not look them up again.
- **"Ours":** marks my suggestion. Where no number is given it is a number to decide.
- **Short names:** LW living weapon, MB machine body, PS psychic, CU curse user.
- **Approval:** each batch still needs its page, and each new spell name a line in `tools/approved.txt`.

## 1. Review

**Now** means as soon as its block and class exist. **Later** says what is missing.

| Idea | Verdict | Goes to | Why, or what is missing |
|---|---|---|---|
| **Zones** | | | |
| Sigil of Chains 202138 | Now | CU caster | Visible delay, you can walk out. Becomes Seal |
| Flame Wreath 228257 | Now | CU caster | The enemy chooses: stay or pay |
| Hole that shrinks while occupied 209168 | Later | CU caster | Needs several enemies |
| Closing or spreading ring 228877 | Now | PS caster | Becomes Shockwave |
| Blast you ride 235059 | Now | PS caster | Position decides where you land |
| Pull that grows, then erupts 328789 | Merge | PS caster | With Collapse |
| Star that returns 365030 | Now | LW caster | Two chances to dodge |
| Faster time 209166 | Merge | CU caster | A possible Domain rule. True time change is dropped: it touches every timer |
| **Walls and wind** | | | |
| Thrown into a wall 407221, 1220394 | Now | PS caster; try on LW | Best value for the work |
| Missed charge stuns the attacker 331209 | Merge | MB melee | With the straight rush |
| Wind and currents 264144, 375749, 1285732 | Now | PS caster | Good, but costly under delay |
| **Links and marks** | | | |
| Tether that snaps 1244672 | Now | LW caster | Clear answer: break the distance or stay |
| Opposite charges 1216911 | Later | CU caster | Needs 2v2 |
| Marks that cancel or explode 361989 | Merge | CU caster | With opposite charges |
| Two who must stay together 335300 | Merge | CU caster | With opposite charges |
| Chains until destroyed 349458 | Merge | LW caster | Tether plus an object with health |
| Threads that hurt when crossed 418423 | Merge | CU caster | Flame Wreath as a line |
| Pushed away, then punished for being far 350385 | Drop | – | The victim has no real answer |
| **Places and single targets** | | | |
| Phantoms that dash later 436867, 438245 | Now | MB melee | Becomes Blur's afterimages |
| Transcendence 101643 | Now | PS caster | An escape the enemy can guard |
| The Hunt 370965 | Merge | LW melee | A talent for Lunge, not a second charge |
| Touch of Karma 122470 | Now | CU melee | Becomes Guard. Answer: stop hitting |
| Everybody reeled in 441626, 450129 | Merge | LW melee | With "Overgrowth grabs" |
| **Read less closely** | | | |
| Walking walls 363116 | Later | CU caster | Moving zones, larger maps |
| Missile somebody must stand in 244761 | Later | PS support | Needs teams |
| Ball that grows 461536 | Merge | PS caster | A moving zone, option for Debris |
| Wormholes, reverse gravity | Drop | – | Already "tried and dropped" |
| **Machine body, second search** | | | |
| Blinding flash 247549 | Now | MB caster | Answer: turn away |
| Smoke 212182 | Now | MB caster | Becomes Blind spot. Answer: walk in |
| Oil that is lit 144498 | Now | MB caster | A two-step plan the enemy sees |
| Hot core to kick 134031 | Later | MB caster | Needs pushable objects |
| Closed armour cooled by hits 143593 | Merge | MB melee | With Vent |
| Shared long aim 142948 | Now | MB melee | Becomes Launcher |
| Shield that ends on touch 1253707 | Now | MB caster | Very clear answer |
| **Living weapon, second search** | | | |
| Underground mound 409293 | Now | LW melee | Visible path. A talent for Dash |
| Removed Infest hatches 218424 | Later | LW caster | Nothing removes Infest today |
| Broken Harden drops pieces 203783 | Now | LW both | Both sides want the same ground |
| **Healers and teammates** | | | |
| Cocoon 142564 | Now | LW healer | Answer: break it in time |
| Healing becomes armour 142861 | Merge | LW healer | With the armour gift |
| Health evened out 98008 | Later | PS support | 3v3 or more |
| Two stored spells 370537 | Drop | – | Hidden from the enemy, adds buttons |
| Core thrown between allies 263416 | Later | mode | The ball mode |
| Ally thrown 20 yards 64414 | Now | PS support | Becomes Pull |
| Ally returns if the killer dies 355614 | Later | CU healer | Needs lives. Joins Return |
| Spirit after death 40251 | Drop | – | Annoys the winner |
| **Hardly explored** | | | |
| Hiding, false signs | Merge | CU melee | With Feint |
| Commanded creatures | Merge | CU caster | With Beast |
| Carried objects | Later | mode | Ball mode |
| Arena that changes between rounds | Later | maps | Rounds do not exist |
| **Living weapon ideas** | | | |
| Two layers of talents | Now, then later | LW | Rows first, tree after "is it fun" |
| Lessons from famous builds | Keep as test | all | A rule for judging, not a mechanic |
| Patient armour | Now | LW melee | Agreed talent on broken Harden |
| One great blow, close-range caster, hunter, thrown blades | Later | LW | Builds for the large tree |
| Harden the body or grow blades | Later | LW melee | Overlaps growths. Judge those first |
| Talents unlock for both at once | Now | all | Fair and simple |
| Overgrowth gives reach | Merge | LW melee | With the grab |
| Open Core as a line | Now | LW caster | First zone to try |
| Beam that starts while moving | Now | LW caster | A safer form of the agreed talent |
| Break free | Now, before 2v2 | LW | Answers stun chains |
| Last stand | Later | LW | Waits by your decision |
| Fast Beam only on own infested target | Later | LW caster | Only if teams abuse it |
| **Class seeds** | | | |
| Healer's thread and armour gift | Now | LW healer | Real cost, visible |
| Healer's shared ultimate | Now | LW healer | Answer: spread them out |
| Rush that can brake | Now | MB melee | The class's core move |
| Speed with cooling owed | Merge | MB melee | With Overdrive |
| Debris that blocks, then is thrown | Now | PS caster | Same cover for both teams |
| Collapse after a delay | Now | PS caster | Readable ultimate |
| Mark spent for a circle under oneself | Now | CU caster | Answer: push him out |
| Area with one visible rule | Now | CU caster | Is Domain |
| **Sketches: machine body** | | | |
| Strike, Hamstring | Now | MB melee | Rows only |
| Blur, Launcher | Now | MB melee | See above |
| Vent | Now | MB melee | Opens the body |
| Overdrive | Now | MB melee | The top of the Heat scale |
| Reboot | Now | MB both | `removeMechanics` exists |
| Wire, Virus, Overload | Now | MB caster | Close to rows. Overload spends an aura |
| Glitch | Now | MB caster | Longer cooldowns, not a full lock |
| Blind spot | Merge | MB caster | With smoke |
| System crash | Later | MB caster | A group silence is disliked; needs a long warning |
| **Sketches: psychic** | | | |
| Debris, Shockwave, Collapse | Now | PS caster | See above |
| Crush, Grip | Now | PS caster | Need held casts. Damage frees |
| Throw | Merge | PS caster | Second press of Grip, plus walls |
| Barrier | Now | PS both | Answer: go behind |
| Pulse, Shield, Calm, Push | Now | PS support | Healing block and rows |
| Dome | Now | PS support | Answer: walk in |
| **Sketches: curse user** | | | |
| Cut, Hex, Execute, Detonate | Now | CU melee, caster | The class's basis |
| Chain | Now | CU melee | A pull |
| Guard | Merge | CU melee | With Karma |
| Feint, Decoy | Later | CU | Unclear with tab targeting |
| Cursed blade | Now | CU melee | Rows on marks |
| Beast | Later | CU caster | Needs summoning and creature behaviour |
| Seal | Merge | CU caster | With Sigil |
| Silence | Now | CU caster | One aura kind |
| Mend, Ward, Cleanse | Now | CU healer | Healing block |
| Transfer, Soul thread | Later | CU healer | After simple healing is balanced |
| Return | Later | CU healer | Needs lives |
| **Proposed in DESIGN.md** | | | |
| Harden fills Strain | Now | LW | Small. Rewards good defence |
| Overgrowth grabs | Now | LW melee | Frightening without more damage |
| Shapes as warnings | Now | all | It is the zone block |
| Last seconds after a death | Now | interface | Already in batch 3 |
| Principles 1–4 | Keep as test | all | Not mechanics |

## 2. Building blocks

**Rules for all blocks**

- **File space.** `server/area.d` has 497 lines, `view/stage.d` 492, `view/visuals.d` 490 and `client/state.d` 486. New work must go in new files.
- **Changing the list of units.** The step passes `ref Unit` into nested calls. Appending to `World.units` in the middle of a step could leave those pointing at old memory. Births must be queued.
- **Protocol.** Any new message or field changes `protocolHash` by itself, so client and server must be rebuilt together.

### B1. Moments that trigger a spell (small to medium)
- **Exists:** `procs.d`, `launch.trigger`, `AuraRemoved` with its reason.
- **Server:** more values in `ProcOn`: aura broken, expired or removed, wall hit, zone entered, zone erupted, path touched. Causes go into a `World.due` list. It runs at one fixed point after auras; what that adds waits for the next step, so nothing can loop.
- **Trap:** `reaches` uses `mayAttack`, which needs a living caster. Decide per row what happens after the owner dies.
- **Client:** nothing new; the triggered spell sends its normal messages. Kits and sounds by spell.
- **Tests:** broken Harden triggers exactly once; expiry does not.
- **Files:** `defs`, `rules`, `procs`, `step`, new `moments.d`.
- **Enables:** nearly everything below.

### B2. Pulls, area throws and wall contact (medium)
- **Exists:** `force.d` (`prepareForce`, `offerForce`, `settleForces`). `sweep` already reports `contact`, and air force reports `blocked`, but both are thrown away.
- **Server:** directions toward the caster and to or from a point, stopping at combat reach. Remember who threw and with which spell. Keep "ended against a wall" for one step, and only real contact, not a ledge or water. Run the wall spell right after movement, beside `reach`.
- **Must change:** `rules.check` allows a throw only as the single effect of a direct targeted spell, and forbids triggering it.
- **Limit today:** a rooted, stunned or already thrown unit cannot be thrown. So Pin, then a pull, does nothing.
- **Client:** `ForcedOwner` and `TravelPoint` already carry it. Draw a crack on the wall, shake, and a heavy sound.
- **Delay:** the known fault that a thrown body is drawn up to 8 yards behind shows more here. Play the wall effect when the drawn body arrives.
- **Several players:** the first throw in a step wins, as today.
- **Tests:** Impale's 5 yards beside a court pillar; a ledge gives no wall hit; pull and throw in the same step.
- **Files:** `force`, `travel`, `movement`, `space`, `unit`, `rules`.
- **Enables:** walls, Chain, Grip's throw, Shockwave, Overgrowth grab, Collapse, Break free.

### B3. Shapes and zones (large; do it in two halves)
- **Exists:** `Shape.circle` around the caster, `isClear`, `GroundMark`, `markUnder`.
- **Server:** a new table `spell_zones`: shape (circle, ring, line, cone), place, sizes at start and end, delay, duration, path, whom it affects. `World.zones` with ids in order. One pure function gives the shape at a tick, used by rules and picture. Update after projectiles and before auras; throws still settle last.
- **First half:** fixed circles and lines with a delay. **Second half:** growing, moving, crossing an edge, auras while inside.
- **Messages:** `ZoneAppeared` and `ZoneGone`, both reliable, plus all current zones on re-entry. A regular path needs no more messages. Occupancy that changes the size needs `ZoneChanged`.
- **Drawing:** circles and rings can use `GroundMark`. A line cannot: `render/ground.d` turns the picture toward the camera and it is square. It needs a direction and a length. Marks also only add light, so a dark hole needs another mode.
- **Warning:** outline at once, filling until it erupts, with a rising sound. The zone's own danger colour goes in `data/ui/colours`.
- **Delay:** draw the timer in the time of the player's own predicted body, as `feedback.d` already estimates it for the global cooldown. Drawn in ordinary server time, a player with 100 ms each way who leaves at the last moment is still hit.
- **Tests:** just inside and just outside by hand; two overlapping zones; owner dies; reconnect in the middle.
- **Files:** new `game/shapes.d`, `zones.d`, `server/zones.d`, `client/view/zones.d`; also `matchview`, `scene/frame`, `render/ground`.
- **Enables:** all zones, Open Core line, Launcher, Domain, Dome, smoke, oil, pieces.

### B4. Auras that watch (medium)
- **Exists:** auras with caster, stacks and charges; `requiresAura`; `Kind.whip` already draws a tendril from an aura's caster to its target.
- **Server:** aura columns for the distance at which it snaps, and for ending on touch. New effects: spend all stacks for an amount each, and return a share of absorbed damage. A silence aura. A modifier for cooldown length, which the property list already names.
- **Trap:** auras with more than one stack are shared by all casters. Marks need "each caster has its own".
- **Client:** aura messages are enough. Draw the line tighter near its limit, marks over the head, a snap sound.
- **Delay:** the server's distance decides, so start the "nearly snapped" look 2 yards early (ours).
- **Tests:** snap at the exact distance; two curse users on one victim.
- **Files:** `auras`, `defs`, `effects`, `damage`, `cast_`.
- **Enables:** tether, all marks, Karma, touch shield, Glitch, Silence, Overload.

### B5. Paths that touch units (medium)
- **Exists:** `Travel`, `Reaching`, `displace`, predicted Dash.
- **Server:** compare each travelling body's step with other bodies, in unit order. The row says pass through or stop. A second press ends the path early.
- **Must change:** `rules.check` refuses a cast time, extra effects and procs on self movement.
- **Client:** predict the path and the brake, never the hit. `Mover.travelEnded` can already stop a path early.
- **Delay:** the enemy is drawn about 100 ms in the past, so a rush can look like a hit and miss. Use a slightly wide body (number to decide).
- **Tests:** two victims on one path, each hit once; brake on the first and last tick.
- **Files:** `travel`, `launch`, `step`, `rules`, `predict/moving`, `protocol/messages`.
- **Enables:** rush, Blur, phantoms, The Hunt, mound.

### B6. Friends and healing (medium to large)
- **Exists:** `mayHelp`. On the wire, units have a side, and a hit has room for a "heal" flag.
- **Must change, all found in code:** `whyNot` refuses every unit of the same side. `aim` rolls a miss for everybody but the caster. `land` skips targeted effects when the target is oneself. `isHarmful` calls every non-self spell harmful.
- **Server:** target rules enemy, friend and any; effects `heal` and periodic heal; event `Healed`.
- **Client:** a friendly target or self key, ally frames that follow the player rather than a list place, green numbers, a thread from healer to patient.
- **Several players:** two heals in a step count in turn order and stop at full health.
- **Tests:** heal to exactly full; dead ally; self.
- **Files:** `space`, `cast_`, `launch`, `effects`, `rules`, `targeting`, `hud`, `models`, `area` through a new file.
- **Enables:** every healer and support.

### B7. Held casts (medium)
- **Exists:** casts, `castBreaks`, cast messages. The audit lists channels as missing.
- **Server:** pay at the start, tick while held, end by move, interrupt, damage or second press.
- **Client:** a bar that empties, a constant line to the target, a loop sound. Predict the start, not the ticks.
- **Tests:** last tick counts; interrupt in the tick's own step.
- **Files:** `cast_`, `unit`, `state`, `predict/casting`, `castbar`.
- **Enables:** Crush, Grip, Wire, Beam started while moving (partly).

### B8. Drift: a force while you still run (large)
- **Exists:** `MoveLimits` goes into `stepBody` and is replayed for each input.
- **Server:** add a drift vector. Start with the same wind everywhere in a zone. A pull toward a centre depends on position, so prediction must then receive the zones too.
- **Wire:** by my count a full `Snapshot` is 1,143 bytes of 1,148 allowed. A drift of 8 bytes in `Self` does not compile until `most` and its limit fall from 88 to 87.
- **Client:** streaks on the ground in the wind's direction, a wind loop. Others are interpolated as today.
- **Delay:** the start and end come late to the owner. Announce the wind 1 s before (ours), so both sides switch on a known tick.
- **Decide in rules:** drift alone should not break a cast or count as running for extra reach.
- **Tests:** replay equals server under 100 ms; wind along a wall; wind plus root.
- **Files:** `movement`, `space`, `control`, `predict/*`, `snapshots`, `messages`.
- **Enables:** wind, growing pull, currents.

### B9. Summoned units and cover (large)
- **Exists:** `SpawnUnit` already has kind and owner.
- **Missing:** `World.spawn` works only before the first step; the area's arrays are sized by seats; `updateMatch` would count a summoned thing as a living side, and `deaths` would count its death.
- **Server:** queued births at the end of a step, ids never reused, owner and end time.
- **Cover:** first block only shots and sight, through `space.isClear`. Bodies walk through, so prediction is untouched. Solid moving cover is a separate large job.
- **Client:** arrival and removal exist; add bodies, plates and a cracking look.
- **Tests:** summon in the last step of a match; owner dies; two casters.
- **Files:** `world`, `match`, `space`, new `server/seats.d`, `matchview`, `online`.
- **Enables:** Debris, pieces with health, chains, Beast, core.

### B10. Who can be targeted, and from where (small to medium)
- **Exists:** `faces`, `canSee`, `inRange`.
- **Server:** one function `mayTarget`, used by the cast check and attacks: underground, or smoke between inside and outside. Conditions "target faces the caster" and "hit comes from the front".
- **Client:** the same function greys buttons. Turning needs no new input. White flash with a ring that shows who will be blinded.
- **Delay:** the server's last known facing decides, so give the flash at least 0.8 s of warning (ours).
- **Tests:** 1 degree on each side; enemy enters smoke during a cast.
- **Files:** `space`, `cast_`, `step`, `swing`, `damage`.
- **Enables:** smoke, flash, mound, Barrier, Dome.

### B11. Heat (small to medium)
- **Exists:** `powers`, `power_gains`, stages shown on the body.
- **Server:** a power that rises with casts, falls with time, and gives an aura at each step. `addParts` has no lower limit today.
- **Client:** glow and steam in four steps; secondary bar.
- **Tests:** cross a step and overheat in one cast.
- **Enables:** the whole machine body.

### B12. Stored places (small)
- **Server:** a list of places per unit with spell and end time. Moving there ends any path.
- **Client:** a ghost at the place that both see. Corrections over 3 yards already jump at once.
- **Tests:** swap while thrown or rooted; place expires on the press.
- **Enables:** Transcendence, phantoms.

### B13. Lives (large)
- **Server:** a life number on units and projectiles, respawn, and a match that waits for pending returns.
- **Client:** death view, return effect.
- **Enables:** Return, 355614, control point.

### B14. Chosen talents (medium)
- **Exists:** talents are passive spells through `class_spells`; `addPassives`.
- **Server:** tables for rows and options, any number of each. A choice command, checked, and `knows` asks the choice. Tell both players.
- **Trap:** `MatchView` rebuilds passives only for one's own unit, from the class. It must use the chosen list.
- **Enables:** Hunt, mound, patient armour, all builds.

## 3. Plan for each kept idea

### Living weapon
- **Thrown into a wall** (B1, B2). *Rows:* a wall spell on Impale and Open Core; damage and 1 s stun, ours. *Shows:* crack and a stagger. *Counter:* do not stand with your back to a wall. *Risk:* strong on the small court; use stun diminishing returns.
- **Open Core as a line** (B3). *Rows:* a line locks for the last 1 s, agreed in the sketch; width 3 yards, ours. *Shows:* aim first follows, then snaps still and fills. *Counter:* step aside, or Lash. *Risk:* a casual step always avoids it; then drop it.
- **Star that returns** (B3, second half). *Rows:* moving circle, one hit each way, back to where it was thrown. *Shows:* bright crystal and its path. *Counter:* step off the line twice. *Risk:* returning to the moving caster would need more messages.
- **Tether** (B4). *Rows:* snaps at 15 yards, slows meanwhile, both ours. *Shows:* a tendril that thins. *Counter:* Dash away and take the snap, or stay. *Risk:* its own Lunge snaps it at once; that may be a nice combination.
- **Overgrowth grabs** (B1, B2). *Rows:* pulls whoever is over 8 yards away, each opponent once, while its 12 s last. Lower the 50% damage. *Shows:* tendril reaches 0.5 s before, ours. *Counter:* a pillar. *Risk:* no pull through roots.
- **The Hunt** (B5, B14). *Rows:* a talent that turns Lunge into a 1 s cast, longer, with a root. *Shows:* crouch and a line. *Counter:* wall, interrupt, sight. *Risk:* taken by everybody.
- **Mound** (B5, B10, B14). *Rows:* Dash talent, untargetable about 1.5 s, ours, then a small eruption. *Shows:* moving earth for all. *Counter:* walk away or wait. *Risk:* seen 100 ms late.
- **Harden's pieces** (B1, B3). *Rows:* broken Harden leaves three small zones; the owner gets a growth, the enemy destroys it. Numbers ours. *Shows:* glowing shards. *Counter:* step on them. *Risk:* both arrive in one step: turn order decides.
- **Patient armour** (B1, B14). *Rows:* broken Harden gives the option DESIGN.md names, Lash's cost back. *Counter:* do not break it.
- **Harden fills Strain.** *Rows:* an absorbed share in `power_gains`, half, ours. *Code:* `gainFromLoss` also reads absorbed damage. *Counter:* wait it out.
- **Break free** (B1, B2). *Rows:* usable while stunned, 50 Strain, removes stun, throws near enemies. *Shows:* tendrils burst out. *Counter:* bait it. *Risk:* throw and stun removal in one step.
- **Beam that starts moving.** *Rows:* a talent lets movement break only the second half. *Shows:* the glow changes when he must stand. *Counter:* pressure at that moment.
- **Unlocking for both** (B14). In the arena there are no rounds today, so unlock by time: 0, 45 and 90 s, ours.

### Living weapon healer
- **Thread and armour gift** (B6, B4, B2's stop rules). *Rows:* one patient; gift moves what is left of Harden. *Shows:* a thread, a bare body. *Counter:* hit the healer after the gift. *Risk:* the remaining amount is not sent today; add it to the aura.
- **Cocoon** (B6, B1). *Rows:* absorb that heals if it expires. *Shows:* shell that closes over time. *Counter:* break it.
- **Shared ultimate** (B6). *Rows:* a fixed amount divided among the wounded. *Counter:* interrupt or split them.

### Machine body
- **Strike, Hamstring** (B11). Rows, each adding heat. *Counter:* slow him, wait for overheating.
- **Rush with brake** (B5, B11, B2). Hits whoever is passed; braking costs heat; a wall stuns him 1 s, ours. *Shows:* line of light, sparks. *Counter:* back against a wall.
- **Blur's phantoms** (B12, B5). Afterimages strike 1.5 s later, ours. *Shows:* standing copies with lines. *Counter:* leave the lines.
- **Launcher** (B3, line). Damage is shared by all enemies in the line. *Shows:* a line that narrows. *Counter:* step out, or a friend steps in.
- **Vent** (B11, B3). Loses heat, burns near, takes more damage; each hit cools. *Counter:* strike then, or leave.
- **Overdrive** (B11). At full heat on purpose, then helpless for a while. *Counter:* survive it, then attack.
- **Reboot.** Removes slows and roots; rows.
- **Wire, Virus, Overload** (B7, B4). Overload spends the Virus. *Counter:* sight, interrupt.
- **Glitch** (B4). Cooldowns 2–3 s longer. *Shows:* broken icons on the victim's bar. *Counter:* use abilities early.
- **Flash** (B10). Slow and less hit chance, not a white screen for long. *Counter:* turn.
- **Smoke** (B3, B10). No targeting in or out. *Counter:* go in.
- **Oil** (B3, B1). A slow zone that a tagged spell lights. *Counter:* leave before the spark.
- **Touch shield** (B4). *Counter:* reach him.

### Psychic
- **Debris** (B9 cover, then a shot). *Rows:* health, 15 s as Ice Wall 352278. *Shows:* the same rock for both teams. *Counter:* break it or walk round. *Risk:* a doorway held for ever.
- **Crush, Grip and Throw** (B7, B2, B4). Grip lasts up to 5 s as 205630, damage frees; second press throws. *Counter:* interrupt, or an ally hits the victim.
- **Shockwave and ride** (B3, B2). A ring spreads; a delayed blast throws away from its centre. *Counter:* choose your side.
- **Collapse** (B3, B2, later B8). One pull, readable delay, blast. *Counter:* keep movement for after the pull.
- **Wind** (B8). *Counter:* run with it, or hold on behind cover.
- **Transcendence** (B12). *Counter:* stand at the ghost.
- **Barrier** (B10). Stops hits from the front. *Counter:* go behind.
- **Pulse, Shield, Calm, Push, Pull** (B6, B2). Pull moves an ally up to 20 yards; an ally must be able to refuse. *Counter:* hit the support, who is weak alone.
- **Dome** (B3, B10). 50% less damage from outside, as 354654. *Counter:* enter.

### Curse user
- **Cut, Hex, Execute, Detonate** (B4). Marks for each caster, spent for an amount each. *Shows:* marks over the head, a flare at full. *Counter:* bait the finisher, Cleanse. *Risk:* burst over a third of health.
- **Chain** (B2). *Counter:* cover.
- **Guard** (B4). Absorbs, returns a share over time. *Counter:* stop. *Risk:* returned damage must not trigger another return.
- **Cursed blade** (B4). Rows on marks. *Counter:* kite.
- **Sigil** (B3, B2). Pulls to the centre after 2 s. *Counter:* walk out.
- **Wreath and threads** (B3). Whoever crosses pays. *Risk:* one crossing counts once, also with a Dash across.
- **Circle under oneself** (B3, B4). Costs a mark; ends when he is pushed out, interrupted or unseen. *Counter:* B2.
- **Domain** (B3). One aura for all inside. *Counter:* leave, or use the rule yourself.
- **Silence** (B4). Short. *Counter:* move behind cover first.
- **Mend, Ward, Cleanse** (B6). Mark an enemy so allies heal by hitting it. *Counter:* protect or hide the marked one.

## 4. Order

| Batch | Contents | What you can play |
|---|---|---|
| 1 | Spellbook, bars, macros | As agreed |
| 2 | B1 and B2 | Wall hits on Impale and Open Core, Overgrowth grab, Harden fills Strain. **Soonest, on today's two specs** |
| 3 | B3, first half | Open Core as a line, Harden's pieces |
| 4 | B14, talents | Agreed rows, plus Beam that starts moving and patient armour |
| 5 | Fight interface | Diminishing returns, casts, "say why" |
| 6 | B4 and B5, small parts | Tether, The Hunt, Break free |
| 7 | B11, rest of B5 | **First new class: machine melee** |
| 8 | 2v2 with computer players, B6 | LW healer, ally frames |
| 9 | B3 second half, B10 | Star, smoke, flash, oil: machine caster. Mound |
| 10 | Marks, zones | Curse user melee, then caster |
| 11 | B7, B9, B12 | Psychic caster, then support |
| 12 | B13 | Control point, Return, ball mode |
| 13 | B8 | Wind |

**Changes I propose to the agreed order**
- **Walls first, zones before talents.** The first gives most for least work. Talents become choices about place rather than numbers, which you asked for.
- **Fight interface before 2v2,** as agreed.
- **Machine melee before the healer.** It can be judged in 1v1, while the healer needs friendly targeting, ally frames and 2v2 first.

**Minimum for the first new class:** Strike, Hamstring, rush with brake, Launcher as a simple cast, Vent, Reboot, Overdrive, Dash and Heat. It also needs a stand-in body, icons, sounds and a practice row. Blur's phantoms and talents can follow.

## 5. Decisions for the user

1. **Zones before talents?** Recommend yes.
2. **Machine melee before the healer?** Recommend yes.
3. **Must "is the living weapon fun?" be answered before batch 7?** Recommend yes: play after batches 2–4.
4. **May the living weapon test ideas meant for other classes, such as wall hits?** Recommend yes, removed later if bad.
5. **Is Heat one scale, where the ultimate is its top?** Recommend yes, as audit 17 suggests.
6. **Is Break free added before 2v2?** Recommend yes.
7. **Do zones stay when their owner dies?** Recommend no, except shots already on their way.
8. **Does cover block only shots and sight at first?** Recommend yes.
9. **Can an ally refuse to be moved?** Recommend yes, by a setting that is on from the start.
10. **Do you accept the drops:** spirit after death, two stored spells, punished for being far, true time change? Recommend yes.

## 6. Chosen while the user was away

On 22 December 2026 the user asked Claude to decide and build alone for some hours. Everything here can be changed or removed. **Look through it.**

**Macros.** `no` in front of a condition, `mod:shift/ctrl/alt` and lines that begin with `-` or `#`, all as in WoW. `/target` and `/focus` take `target`, `focus` or `player`, no names of players. A macro without a chosen picture shows the ability that it would use now. Of several abilities that share the global cooldown one press uses only the first that can be used.

**Walls.** Impale and Open Core against a wall: 1,200 physical damage (1,041 after a caster's armour, 4% of a health bar) and a stun of 1 s that shares its diminishing returns with Pin. It cannot miss. Whoever stands against the wall already is hit too. A step of up to one yard is no wall.

**Overgrowth.** It grabs from 8 to 20 yards, only in sight, each opponent once, at 30 yards a second. A root only delays it. Its extra damage went from 50% to 30%.

**Harden.** What it absorbs gives half as much Strain as lost health: a full one gives 10.

**Open Core.** The cast went from 5 to 4 s. The line lies still for the last second and is 4 yards wide and 35 long. The target must be in reach and in sight when it locks, not when it fires. The practice opponent steps out after its 300 ms and waits outside.

**Pieces of a broken Harden.** Three, 3.5 yards away, 1.2 yards in radius, for 8 s. They can be taken after 0.5 s. Each gives one growth. One's own side sees zones in blue, the other in red.

**Talents.** Key N, a window on the right, a line in the Escape menu, and "Choose a talent" above the bar while a row is open. Rows open for both at 0 s (attack), 20 s (defence) and 40 s (movement). A choice can be made early and changed until its row opens, then it is final. The wishes are remembered for the next match. The opponent sees your talents as icons on your frame, but not your plans. The practice opponent chooses by chance.

| Name (ours) | What it does |
|---|---|
| Swift Impale, Cruel Impale | 0.5 s shorter, or 20% more on a bleeding target |
| Mending Armour, Patient Armour | Harden heals 5%, or gives back one growth when an enemy breaks it |
| Twin Lunge, Crippling Lunge | Two uses, or a slow of 50% for 3 s |
| Walking Beam, Hungry Beam | You may move in the first half of the cast, with a mark on the bar, or 10% more on an infested target |
| Steady Armour, Rooting Burst | No interrupts while Harden holds, or Burst roots for up to 8 s and no longer slows. Damage of 10% of health frees |

The caster has only Twin Lunge in the last row until Lunge can go to an ally. Each Lunge use now comes back after 15 s by itself.

**Fight interface.** The most important thing on somebody is shown large over the portrait and over the head. The order: stun 5, root and lock 4, Harden 3, Overgrowth 2 (`importance` in `spell_looks`). Beside the frame stands how long the next stun or root would last: 1/2, 1/4 or 0, for 15 s after the last one. Casts are shown on all plates, not only the target's as in WoW, and in grey when nothing can interrupt them. One second after the end a window shows the last 10 s: at most 12 lines, what you took and dealt, and a defence that you could have used in the last 3 s. "Move the interface" in the Escape menu lets you drag your frame, the target, the focus, the cast bar and the action bar. The places are kept in `local/places.txt`. **Not built, yours to decide:** the opponent's cooldowns as icons.

**Tether** (caster, key 0). One growth, 20 s cooldown, up to 12 yards from middle to middle. It slows by 30% for 8 s, and snaps beyond 15 yards for 1,900 to 2,100 damage that cannot miss. The caster's own Lunge snaps it at once, and that is meant. The practice opponent uses it on whoever stands close.

**The Hunt** (melee, third choice in the movement row). Lunge takes 1 s to cast, standing still, and can be interrupted. It reaches 35 yards instead of 25 and roots for 2.5 s from the hook on, with diminishing returns. Whoever is rooted cannot be thrown, so it does not go together with Impale's wall. **Stand-in:** he raises his hand and a thin line creeps towards the prey. The crouch waits for an animation of our own.

**Break Free** (both, key 9). 50 Strain and no cooldown. Ends a stun and throws everybody within 8 yards 8 yards back, without damage and without a wall hit. Also usable without a stun. Everybody starts with 50 Strain, so it is ready from the first second, and costs half an ultimate. The button lights up only while you are stunned. The practice opponent uses it 0.3 s after a stun.

**Lines in `tools/approved.txt`,** for this order: `living_weapon_tether`, `living_weapon_tether_snap`, `living_weapon_the_hunt`, `living_weapon_hunt_root`, `living_weapon_break_free`, `living_weapon_wall_hit`, `living_weapon_grab`, `living_weapon_piece`, and for the talents the names above in the form `living_weapon_fast_impale`, with `living_weapon_daze`, `living_weapon_mend` and `living_weapon_burst_root`.

**Machine body, melee** (`machine_melee`, step 9 of the order). DESIGN says that only you fill in the other classes. You approved the order and gave me a free hand, so I filled this one in from its sketch. **All its names and numbers are proposals.** Health, stats and weapon numbers are copies of the living weapon's melee.

- **Heat:** 0 to 100, cools by 5 a second. From 25, 50 and 75: 10, 20 and 30% faster running, auto attacks and global cooldown (never under 1 s, since the trial 0.7). At 100: Overheated for 3 s, half speed, no abilities, no attacks, and the Heat is gone.
- **Strike** (1): weapon damage and 1,100. 20 Heat. **Hamstring** (4): 50% slower for 8 s, 10 Heat.
- **Rush** (2): 5 to 20 yards, 40 yards a second, 6 yards past the target, 2 yards to each side, weapon damage and 1,200, 15 s cooldown, 20 Heat. Steering against it stops it after the first 0.1 s for 15 more Heat. A wall stuns the machine for 1 s.
- **Launcher** (3): 1.5 s, 20 yards, weapon damage and 3,000, 8 s cooldown, 25 Heat. It can be interrupted.
- **Vent** (5): all Heat, at least 25. 30 Fire damage for each within 8 yards, 10 s cooldown, and 20% more damage taken for 2 s.
- **Reboot** (6): ends slows and roots, 25 s cooldown. Not usable while stunned or overheated.
- **Overdrive** (8): all Heat, at least 75. 8 s of 50% more speed in everything without Heat, 45 s cooldown, then Overheated.
- **No talents yet**, and nothing that interrupts, stuns or shields. In 24 fights between computers it won 9 of 12 against the caster and 8 of 12 against the melee. That says nothing about people. It first had no rows for what its stats give (attack power, critical hits, dodging). With them Strike and Launcher were too strong and went down from 1,750 and 4,500.
- **Stand-ins:** the same body in dark grey, bare fists, old sounds, and the picture of the Rogue in the set `wow`.
- **Lines in `tools/approved.txt`:** the class `machine_melee`, and `machine_` with `strike`, `rush`, `rush_hit`, `rush_wall`, `rush_brake`, `launcher`, `hamstring`, `vent`, `reboot`, `overdrive`, `overheated`, `warm`, `hot`, `glowing`.

**Living weapon, healer** (`living_weapon_healer`, step 10). The names and numbers are proposals. Health and stats are the caster's.

- **Graft** (2): 1.5 s, 30 yards, 3,300 to 3,700, 1 growth. **Thread** (3): 450 a second for 10 s on one friend, 25 yards, tears beyond 30, 1 growth.
- **Cocoon** (4): absorbs 3,000 for 5 s, and heals 4,000 if it was not broken. 30 yards, 2 growths, 20 s cooldown. **Give Armour** (0): what is left of Harden, for 8 s, 30 yards, 10 s cooldown.
- **Lunge** (7): to a friend, 5 to 30 yards, 45 yards a second, one use in 15 s. **Overflow** (8): 100 Strain, 2 s, 12,000 divided among the wounded within 40 yards. It was 16,000, and then nobody could kill a healer alone.
- Shard, Pin, Harden, Break Free, Dash and the training are the caster's. Healing gives Strain like damage: 100 for a whole life. No talents yet.
- **F1 to F5** select you and your friends, as in WoW. The small frames are the target's frame at 80%.
- **Two against two** is typed with `+` between classes. Everybody but you is a computer player. O starts and stops all of them. A computer player stays with its opponent until another is less than half as far.
- In 16 fights between computers the side with the healer won 7 of 12 against a side without one. The longest took 130 s, a healer alone against a caster. **If that is too long:** WoW's arenas slowly weaken all healing (Dampening). It is not built.
- **Lines in `tools/approved.txt`:** the class `living_weapon_healer`, and `living_weapon_` with `graft`, `thread`, `cocoon`, `cocoon_heal`, `armour_gift`, `given_armour`, `healer_lunge`, `overflow`.

**Machine body, caster** (`machine_caster`, step 11). The names and numbers are proposals. Health and stats are the living weapon's caster's, Heat is the melee's. SP is spell power, 2,984.

- **Wire** (1): 3 s, 250 + 12% SP every half second, 30% slower, 25 yards, 15 Heat. **Virus** (2): 15 s, 400 + 15% SP every 3 s, 30 yards, 10 Heat.
- **Overload** (3): 1,200 to 1,400 + 30% SP, 30 yards, 8 s cooldown, 20 Heat. With Virus on the target 2,400 to 2,600 + 50% SP more.
- **Glitch** (4): 5 s, 30 yards, 15 s cooldown, 10 Heat. **Smoke** (5): 6 yards for 6 s, 25 s cooldown, 5 Heat.
- **Oil** (7): 6 yards for 10 s, 300 damage at once, 40% slower, 25 yards, 15 s cooldown, 10 Heat. Lit by Overload: 2,800 to 3,200 + 40% SP, once.
- **System Crash** (8): all Heat, at least 75. 2 s cast, 12 yards, 3 s without abilities and attacks, 45 s cooldown. **Flash** (9): 15 yards, 4 s, 8 yards of reach, 20 s cooldown, 10 Heat.
- **Field** (0): 4,500 for 8 s, 25 s cooldown, 10 Heat. Reboot and Dash are the melee's. No talents yet.
- **Strong together:** Virus, Oil and Overload took 12,000 of 29,000 health in one press in a picture test. Look at this first when you play.
- In 18 fights between computers it won 2 of 6 against the living weapon's melee, **6 of 6 against its caster**, which does not know what to do about smoke, and 1 of 6 against the machine's melee.
- **Not built from this step:** the star that comes back, the mound, and Blur's phantoms.
- **Lines in `tools/approved.txt`:** the class `machine_caster`, and `machine_` with `wire`, `virus`, `overload`, `overload_burst`, `glitch`, `smoke`, `oil`, `oil_slow`, `oil_fire`, `flash`, `field`, `crash`.

**Curse user** (`curse_melee`, `curse_caster`, step 12). The names and numbers are proposals. Health and stats are the living weapon's. SP is spell power, 2,984.

- **Malice** is called `spite` in code and rows, because a Rogue talent already has that name.
- **Marks:** up to 5, 20 s, 70 damage every 3 s for each. Each caster has their own. **Malice:** 0 to 100, 15 for each mark that is used up. It does not fade. Both ultimates cost 100.
- **Melee.** Cut (1): weapon damage, 1.5 s global cooldown. Execute (2): 300 to 400, 15% attack power and 450 for each mark, 6 s cooldown. Chain (3): 300 damage, 8 to 25 yards, 20 s. Cursed Blade (8): 8 s, 10% more damage, and 250 for each mark with every Cut.
- **Caster.** Hex (1): 350 to 450 + 30% SP, 30 yards. Detonate (2): 500 to 600 + 30% SP and 700 for each mark, 6 s cooldown. Circle (3): one mark, 300 damage, 4 yards, 8 s, 15 s cooldown. Silence (5): 3 s, 30 yards, 25 s cooldown, no shorter the second time. WoW shortens it. Wreath (7): 7 yards, 8 s, 300 at once, 2,000 to 2,400 + 30% SP at the edge, 25 s cooldown. Domain (8): 1.5 s cast, 12 yards, 8 s, 700 + 10% SP for each ability.
- **Both.** Seal (4): 6 yards, 25 yards away, 300 at once, after 2 s 500 and 70% slower for 3 s, 20 s cooldown. Guard (6): 2,500 for 4 s, answers with 300, 20 s cooldown. Dash. No talents yet.
- **My choices where the sketch left it open:** both have Seal and Guard, though the sketch gives one to each. The Domain's rule is that every ability has a price.
- **Fights between computers:** my first numbers won 38 of 40. After three rounds of lowering, the melee won 5 of 10 against the living weapon and all 10 against the machine body. The caster won 9 of 10 against the living weapon and about half against the machine body. **Still strong. Judge it when you play.**
- **Not built:** the healer (Mend, Ward, Cleanse), Beast, Feint, Decoy, opposite charges, a hole that shrinks.
- **Lines in `tools/approved.txt`:** the classes `curse_melee` and `curse_caster`, and `curse_` with `training`, `mark`, `cut`, `execute`, `chain`, `guard`, `guard_strike`, `sigil`, `sigil_chains`, `blade`, `blade_hit`, `hex`, `detonate`, `circle`, `silence`, `wreath`, `wreath_burn`, `domain`, `domain_price`.

**Psychic, caster** (`psychic_caster`, step 13). The names and numbers are proposals. Health and stats are the living weapon's caster's. **Pressure:** 0 to 100, comes with the press, does not fade.

- **Debris** (1): 1.2 s cast, 30 yards, 1,300 to 1,500 + 55% SP. **Crush** (2): 4 s, 25 yards, 400 + 12% SP in the first second and 350 more in each one after, 10 s cooldown.
- **Throw** (3): 25 yards, 700 to 900, 15 yards back, a wall 1,500 and a stun of 1.5 s, 15 s cooldown. **Grip** (4): 20 yards, up to 4 s, any damage frees, 25 s cooldown. Shares its shortening with other stuns.
- **Shockwave** (5): 1 s, 9 yards, 700 to 900 + 20% SP, 12 yards away, 18 s cooldown. **Barrier** (6): 6,000 for 6 s, front half, 25 s cooldown.
- **Collapse** (8): 100 Pressure, 30 yards, 300 at once, pull within 12 yards after 1 s with 300, burst within 5 yards after 2 s with 3,500 to 4,000 + 60% SP.
- In 20 fights between computers it won 9: about half against the living weapon and the machine body, and none of 5 against the curse user's melee.
- **Not built:** rubble that blocks, the ghost to return to (Transcendence), wind.
- **Lines in `tools/approved.txt`:** the class `psychic_caster`, and `psychic_` with `debris`, `crush`, `throw`, `wall_hit`, `grip`, `wave`, `wave_hit`, `barrier`, `collapse`, `collapse_pull`, `collapse_blast`.

**Curse user, healer** (`curse_healer`) **and psychic, support** (`psychic_support`, step 14). The names and numbers are proposals. Health and stats are the living weapon's caster's.

- **Mend** (2): 1.8 s, 30 yards, 3,000 to 3,400. **Ward** (3): 12 s, four times 900, 8 s cooldown. **Tithe** (4): a mark, 8 s, 25%, 20 s cooldown. The plan described it without a name; the name is mine.
- **Cleanse** (5) and **Calm** (4): two effects, 8 s cooldown. **Return** (8): 100 Malice, 10 s, 40%. The table above said "needs lives", but as DESIGN.md describes it, it does not.
- **Pulse** (1): 700 to 900 + 25% SP, and 1,600 shared by the wounded within 30 yards. **Shield** (2): 3,000 for 8 s, 6 s cooldown. **Pull** (3): 5 to 20 yards, 20 s cooldown.
- **Push** (5): 400 and 10 yards, 15 s cooldown. **Dome** (8): 100 Pressure, 8 yards, 8 s, 50%. DESIGN.md says "nothing gets in or out"; the approved plan says half.
- **Not built:** a friend cannot refuse Pull, which the plan asks for. Transfer, Soul thread.
- Fights of two against two between computers, each with a living weapon's melee, against the machine's melee and a living weapon's caster: the curse healer won 4 of 10, the support 7 of 10, and the living weapon's healer 3 of 10. They lasted 17 to 65 s, and up to 124 s with the living weapon's healer.
- **Lines in `tools/approved.txt`:** the classes `curse_healer` and `psychic_support`, `curse_` with `mend`, `ward`, `tithe`, `cleanse`, `return`, and `psychic_` with `pulse`, `shield`, `rescue`, `calm`, `push`, `dome`.

**The trial** (22 December 2026). The user approved its contents ("Proceed", "I approve the new proc designs"). Names and numbers are mine; AP is attack power, SP spell power.

| New | Numbers |
|---|---|
| **Ghost** (psychic, 7) | 10 s, back from up to 40 yards after half a second, 25 s cooldown from the return on. No global cooldown |
| **Catch** (psychic, 9), **Heat Sink** (machine melee, 9) | Up for 1 s, 12 s cooldown. Catch throws the ability back and makes Crush ready. Heat Sink turns it into 30 Heat and makes Launcher ready |
| **Blur** (machine melee, 7) | 20 yards, 300, then after 1.5 s 1,100 on each of three lines, 14 yards long and 2 wide. 18 s cooldown, 20 Heat |
| **Leap** of Slash, Strike and Cut | From 8 yards. Global cooldown 1 s for the melee attacks. Weapon damage less 120, 150 and 700; Hamstring less 300 |
| **Every third** of them | Living weapon 600 within 6 yards, machine 1,200, curse user 650 |
| **Frenzy** (living weapon) | 1 in 20 for each Slash or Shard: for 8 s each is repeated for 400 or 500 |
| **Second Engine** (machine) | 1 in 20: 6 s, 30% faster, no Heat |
| **Weightless** (psychic) | 1 in 20 for each Debris: the next two need no cast, within 12 s |
| **Ruin** (curse user) | 1 in 20 for each Cut or Hex: 400, 7.5% AP and 30% SP, and two marks |
| **Casting on the move** | Always: Debris, Crush, Wire. First half: Beam, Graft, Mend. Never: Grip and the ultimates |
| **Walls** | From half of a cast on, hiding no longer saves. Not for Open Core: its line asks when it locks |
| **Shortest global cooldown** | 0.7 s for all our classes instead of 1.0, so that Heat still quickens attacks of 1 s. Pin rests 0.7 s instead of 1.0 |
| **Rooted** | No leap: only the normal reach |

Thirty fights between computers for each pair, on `main` and now: they last 14 to 20 s, where many took 20 to 40. The curse user's melee and the living weapon's melee now win all 30 against the living weapon's caster (14 and 26 before),
and the living weapon's melee all 30 against the psychic (24 before). The psychic wins 9 instead of 2 of 30 against the curse user's melee. **The leaps make it hard for a caster to get away. Look at that first when you play.**
**Lines in `tools/approved.txt`:** `psychic_` with `catch`, `caught`, `ghost`, `training`, `weightless`; `machine_` with `sink`, `sunk`, `blur`, `blur_hit`, `training`, `count`, `third`, `second_engine`; `living_weapon_` with `third`, `count`, `frenzy`, `frenzy_blade`, `frenzy_shard`; `curse_` with `count`, `third`, `ruin`.

**A third review,** of the psychic and the two who help, found six faults and no crash. All are repaired: Shockwave and Collapse moved enemies who were held. Cleanse and Calm went by the wrong
property, so the root of Burst stayed and Bind came off. Tithe paid nothing for the blow that kills. Pull on a friend who is held was wasted, and is refused now (my choice). Shockwave's description did not say that you must step off its middle. No test checked that the Dome helps only its own side.
**New key:** `dispel` on a spell, moved there from `spell_looks`. Magic, by my choice: Infest, Burst and its root, Pin, Tether, Virus, Flash, System Crash, the curse marks, Seal's chains, Silence, Tithe, Grip. **New group:** repeated silences get shorter, as in WoW.

**A second review** of the machine's caster and the curse user found eight faults. All are repaired: System Crash failed when it began near 75 Heat. New marks put off the damage of the old ones for ever. An Overload that missed lit the oil, a Circle that missed used up a mark, and a Seal that missed still pulled. The damage for each mark in the description left out bonuses. Blinded units reached too far with abilities that go all around. Field broke through walls.

**Said too little about before,** found by the review: Hamstring also does weapon damage and 200. Heat comes with the press, so a miss heats too. Reboot and Overdrive have no global cooldown. Lunge holds for at most 0.9 s instead of 0.6, and is refused while your physical school is locked. The pieces of a Harden, and Rush, count only within 2 yards of height.

**Changed after the review:** Open Core's 35 yards are now measured from middle to middle, as long as its line. A key without a name on the American keyboard can be bound. One damaged line in a file in `local` no longer costs the rest, and parts of the interface cannot be lost outside the window. The key screen has two columns.

## 7. Page: our own stats, Vows and Release (agreed on 22 December 2026)

22 December 2026. The user agreed to the direction; every name and number here waits for a yes. **Now:** each class has a WoW rogue's or mage's level 80 with season 8 gear: 23 stats, of which a player sees none.
A melee fighter avoids about a third of all blows from the front by luck, and more than a third of their own are critical. WoW does it so because gear has to be worth collecting. Here gear is equal for everyone.

**Five stats, 1 to 10. 5 is ordinary, and each spec has 25 in all.** In anime: the ratings of the fighters in *Naruto*'s data books. Read up on 22 December 2026, from secondary pages only: the data books rate every ninja in eight things (ninjutsu, taijutsu, genjutsu, intelligence, strength, speed, stamina, hand signs) from 1 to 5 in half steps. Ours is the same scale with whole numbers, and five things instead of eight.

| Stat | One point more or less than 5 |
|---|---|
| **Body** | 20,000 health. At 5: 300,000 |
| **Force** | 4% damage and healing |
| **Speed** | 2% faster running, 3% faster attacks and shorter global cooldown of melee |
| **Control** | Casts 3% shorter; stuns, roots, slows and silences on you 3% shorter |
| **Spirit** | Strain, Heat's cooling, Pressure and Malice 6% faster |

| Spec | Body | Force | Speed | Control | Spirit |
|---|---|---|---|---|---|
| Living weapon, melee | 6 | 6 | 6 | 3 | 4 |
| Living weapon, caster | 5 | 6 | 4 | 6 | 4 |
| Living weapon, healer | 6 | 4 | 4 | 6 | 5 |
| Machine body, melee | 5 | 6 | 8 | 3 | 3 |
| Machine body, caster | 4 | 5 | 6 | 6 | 4 |
| Curse user, melee | 6 | 6 | 5 | 3 | 5 |
| Curse user, caster | 4 | 6 | 4 | 5 | 6 |
| Curse user, healer | 5 | 4 | 4 | 6 | 6 |
| Psychic, caster | 3 | 7 | 3 | 7 | 5 |
| Psychic, support | 5 | 4 | 4 | 7 | 5 |

**No luck in who is hit.** No misses, dodges, parries, armour or resilience. Walls, reach, facing, shields, counters and dashes remain.
**Critical hits are earned:** a direct hit is critical, 50% more, when the target is stunned, thrown through the air or held against a wall, and otherwise never. In anime: Black Flash (*Jujutsu Kaisen*) is a hit at the perfect moment.
**Numbers ten times larger.** Each ability gets one plain number: what it does now on average, with its critical hits and what armour and avoidance took off, times ten. Each hit varies by 5%. Fights should last as long as today, and the measured fights must show it.

**Vows,** one or none, chosen before the match and shown on the frame. In anime: the vows of *Hunter x Hunter* and *Jujutsu Kaisen*.

| Vow | The limit | What it gives | After |
|---|---|---|---|
| **Rooted Vow** | No Dash | 15% more damage and healing | Chain Jail (*Hunter x Hunter*): the harsher the limit, the stronger |
| **Open Vow** | The enemy sees your cooldowns | Your cooldowns are 10% shorter | Revealing one's hand (*Jujutsu Kaisen*) |
| **Late Vow** | 10% less damage in the first 30 s of a round | 15% more after that | Overtime (*Jujutsu Kaisen*) |
| **Blood Vow** | Each ability with a cooldown costs 2% of your health; it cannot kill you | Class power comes 30% faster | Emperor Time (*Hunter x Hunter*) |

**Release,** key G, once in a match, only at half health or less. **8 s:** 20% more damage and healing, 15% faster, class power twice as fast. **Then 6 s spent:** 30% less damage, 20% slower, no class power. Nothing ends it early, and it does not free from stuns.
The answer to it: get away or counter for 8 s, then strike. On the body: armour grows over the living weapon (*Tokyo Ghoul*, Kakuja), the machine burns red and leaves a trail (*Gundam 00*, Trans-Am), the psychic's hair and stones rise (*Mob Psycho 100*), signs creep over the curse user's skin (*Naruto*, the cursed seal).

**In the code:** five stats beside WoW's, and conversions in rows. The set `wow` keeps WoW's stats for testing the rules. New rows for vows; Release is an ordinary spell. New names: `body`, `force`, `speed`, `control`, `vows`, `release`, `spent`.
**As built** (22 December 2026). In the rows the last two are called `full_release` and `release_spent`, because "release" and "spent" are everyday words in the code. Chosen by me where the page is silent:

- A Vow can be chosen until you first use an ability or are in a fight, since a match has no time before it yet. The Late Vow counts 30 s of the match, and can only be chosen in them.
- Release's and Spent's speed is for running only. Release has no global cooldown and cannot be used while stunned. The Blood Vow takes nothing for it. Together they give 2.3 times the class power, not 2.6: bonuses are added up.
- The Open Vow shows icons with seconds beside your frame on the enemy's screen, only while they see you. Release is not among them.
- A bar that you changed before has no Release on it: key P, drag it there.
- The psychic's hair does not rise, because our bodies have no hair that moves. Stones rise, the body floats and a pale fire stands around it.
- The practice opponent takes a Vow or none by chance and uses Release as soon as it can.
- **Lines in `tools/approved.txt`:** `rooted_vow`, `open_vow`, `late_vow`, `late_vow_kept`, `blood_vow`, `full_release`, `release_spent`.
- **Measured** between computers, which says little about people. One against one, 30 fights for each of ten pairs: 12 to 22 s in the middle for nine of them, 33 s for the psychic against the living weapon's caster. Four pairs are won by the same side every time.
  Two against two, 12 fights for each of six pairs: 15 to 23 s in the middle with one healer, 40 to 46 s with a healer on each side and a melee beside them, 84 to 90 s with casters beside them. **Two of these 72 fights took 5 and 8 minutes.** WoW's arenas slowly weaken all healing against that (Dampening). Yours to decide; it is not built.
**Drop it if:** a Vow is always or never taken; Release only helps whoever is already winning; nobody can tell the specs apart by their stats.

## 8. Page: the ideas from anime, first four (agreed on 22 December 2026)

The user approved the ideas for now (22 December 2026). These are their names and numbers, already ten times larger. Built after section 7.

| Name | What it does | After |
|---|---|---|
| **Second Impact** (curse user, melee) | Every Cut strikes the same place again after 0.5 s for 40%, seen as a black flash. **Replaces "every third Cut",** which has no counterpart | Divergent Fist |
| **Jackpot** (curse user, caster) | In the Domain each of your abilities has 1 chance in 4 to come back at once and for free. After three failures the fourth always does. At most three in a row | Idle Death Gamble |
| **Stored Blows** (living weapon) | Harden keeps 40% of what it takes, up to 25,000. The next Impale within 6 s adds it. The plates glow brighter the more is inside | Fat Absorption |
| **Hot Shells** (machine, melee) | Vent leaves three hot images around you for 4 s. Whoever touches one takes 8,000 and it is gone | M.E.P.E., *Gundam F91* |

**Built 22 December 2026.** Chosen on the way: Stored Blows counts in stacks of 500 and lets go of the rest. Jackpot does not count the Domain itself, gives back cost, cooldown, use and global cooldown, but no marks. The images of Hot Shells leave the front free, so that nobody is hit by one without a step.

Later, each with its own page: marks that make the enemy heavier, the circle of shared wounds, the wound-up Impale, and breaking Collapse's ball, which needs something on the ground that can be hit.

## 9. Page: extensions for the living weapon's melee (proposal, not agreed)

22 December 2026. The user agreed to have this page written, not to building it. **Every name and number here is ours and waits for a yes.** The idea is WildStar's ability tiers ([audit 19 §7](audit/audit-19-wildstar.md)): the same button, but it does something else.
In anime: *Jujutsu Kaisen*'s extension techniques, where a fighter turns their own technique into something new.

**The rule.** Before the match you choose **two** of the eight, in the window of the Vow and until you first fight. None or one is allowed. The button, key and place on the bar stay, the picture gets a mark, and your enemy sees both on your frame.
An extension **replaces** what the ability does. Each has a price, and none is only more damage.

| Ability | Extension | What changes | The price, and the answer to it | After |
|---|---|---|---|---|
| Slash | **Flying Slash** | Cuts the air up to 15 yards away. Counts for the third blow | It no longer leaps, and beyond 5 yards it does 60%. A wall stops it | Zoro's flying slashes, *One Piece* |
| Rend | **Open Vein** | When the bleeding enemy uses Dash or leaps, all that is left of the bleeding comes at once | The first bite of 2,200 is gone. Walk instead, or wait 9 s | Choso's blood, *Jujutsu Kaisen* |
| Impale | **Over the Shoulder** | Throws the enemy 5 yards **behind you** instead of away. A wall there counts as now | You must stand with your back to the wall, so everybody sees it coming | Kagune that throw people about, *Tokyo Ghoul*. The weakest comparison of the eight |
| Bind | **Severed Limb** | The limb comes off and lies in wait where you stand, for 10 s. The first enemy within 2 yards is held for 4 s | It can be seen, and walked around. It does not hold at once | Migi, who fights apart from the body, *Parasyte* |
| Lash | **Devour** | Stopping a cast gives back 2 growths and 15 Strain | If it stops nothing, its cooldown is 15 s instead of 10. So fake a cast | Samehada, the sword that eats chakra, *Naruto* |
| Lunge | **Anchor** | Without a target it pulls you to the wall or pillar in front of you, up to 25 yards | On an enemy it no longer holds them while you fly | The hooks of *Attack on Titan* |
| Harden | **Shed Skin** | Ends slows and roots on you at once | Absorbs half: 7,250 for each growth | Orochimaru sheds his skin, *Naruto* |
| Overgrowth | **Half Mask** | Ready from 50 Strain, for 5 s | The tendrils pull nobody back, and you still take 20% more damage | The Hollow mask that only lasts seconds, *Bleach* |

**How it fits the rest.** The talents during the match stay: they tune an ability, an extension changes it. Three meetings need a rule: The Hunt (Lunge with a wind-up) works only on an enemy, so with Anchor it changes nothing without a target.
Stored Blows (section 8) keeps 40% of what a Shed Skin takes, so it stores less. Swift and Cruel Impale work with Over the Shoulder.

**What it needs.** Server: a row of talents that allows two choices; a talent that puts one spell in the place of another; a leap to a wall instead of a unit; the rest of a bleeding at once. Laying a place on the ground, throwing in another direction, conditions on a hit and ending roots exist.
Client: the mark on the button, the limb on the ground, a cut that flies, the picture of a half mask. New rows: eight spells and their talents. New names: the eight above and `extensions`.

**How we see that it works.** After ten matches each of the eight was chosen at least once, and an opponent can say which two you had.
**Drop one if** it is always taken, never taken, or nobody notices it. **Drop all if** people choose once and never change. Then it is only a longer menu.
**If the page is too much at once,** the first four would be Flying Slash, Severed Limb, Devour and Anchor: they change most, and answer casters who run.

## 10. Page: animation and drama (agreed on 22 December 2026)

22 December 2026, after the user's "Animation and drama needs work". Slash, Impale, Strike, Debris and Shard were looked at in eight pictures each, 0.08 to 0.25 s apart. **Every number here is ours. The user agreed to parts 1 to 3 on four abilities; parts 4 to 7 wait until they have looked.** Only the picture changes: no rule, damage or time.

**What is wrong**

- **Impale's wind-up is one frozen pose.** Six pictures over a whole second are the same. Nothing builds up.
- **Whoever is hit hardly reacts.** A rock for 33,000 and an Impale for 44,000 leave them standing upright.
- **The blow has no end pose.** After a Slash the body is back in its ordinary stance within about 0.3 s. Strike can hardly be seen from behind at all.
- **26 abilities share one arm movement** (`launchAtOne` and `launchAround` are the same clip), Shard, Virus, Silence and the Dome among them.
- **The camera and the world do nothing** but shake.

**What changes**

| Part | Numbers |
|---|---|
| **1. Tension.** During a wind-up the body sinks, twists back and trembles at the end | Hips down by up to 0.25 yards, shoulders up to 35 degrees back, trembling in the last fifth. For every cast of 0.5 s or more |
| **2. Snap and hold.** The strike goes through faster, then the end pose stands still for a moment, as in anime | Strike twice as fast. End pose held 0.15 s, 0.3 s for ultimates. Running or the next ability ends it at once |
| **3. Being hit,** by how much of all health one blow takes | Under 5%: the upper body snaps away from the blow. 5 to 10%: a stumble, bent over. Over 10%: folded in two and slid back 0.5 yards in the picture only |
| **4. Movements of their own** for the 26 | At least eight different ones, from the libraries we have. Nothing is bought |
| **5. A stance for each of the four** | Living weapon low with its arms wide, machine with its fists up, psychic upright with an open hand, curse user bent forward |
| **6. Camera** | Closer by 10% while your ultimate winds up. The view widens by 6 degrees for 0.15 s when a blow over 10% lands. Only for the two involved |
| **7. Impact frame:** for a moment the world is black and the two fighters are white, as anime draws its greatest blows | 0.08 s, only ultimates and critical hits over 10%, at most once in 3 s. Off when `local/shake.txt` is 0, for people who cannot bear flashes |

**What it needs.** Client only. A small layer that bends the finished pose, with rows for how much. New table `body_strains` (sink, twist, tremble, hold), new columns for the camera in `visual_kits`.

**Order.** First parts 1 to 3 on Slash, Impale, Strike and Debris only. The user looks at them before the rest is made.
**As built** (parts 1 to 3 on Slash, Impale, Strike and Debris): the importer did not have to change, the knees are worked out instead. Impale's thrust already took 0.1 s and is not made faster. Only
blows of these four bend anybody yet. The table also has `effort`, `share`, `lean`, `back`, `speed`, `poseMs`, `riseMs`, `holdMs` and `fallMs`. Strike has a launch kit of its own (`strike_launch`), so that its
flash waits for the fist. No ultimate has a row yet, so the 0.3 s is not in use.
**Parts 4 to 7, and all abilities** (the user, 22 December 2026: "Take the animations and drama to the extreme. Let me look later. We will adjust"). As built, numbers ours and beyond the table above: 23 more clips from the same three free packs,
`stance` in `class_looks`; `closer`, `widen`, `widenMs` and `blackMs` in `visual_kits`, the last three also in `body_strains`; the row `shatter` for 18% and more; the kits `overdrive_launch`, `overflow_launch` and `return_launch`. Shaking is 1.8 times stronger.
The impact frame comes for every blow of 10% or more, not only critical ones. **Then the whole picture** ("Everything. Straight out of anime"): [LOOK.md](../LOOK.md). New: `ink` in `daylight`, `colour` in `bodies` and `held_items` instead of `grey`.
**Drop a part if** one can no longer see what the enemy is doing, a held pose makes an answer feel late, or it tires the eyes after ten minutes.
**What this does not solve:** the grey dummies. Bodies and clothes of our own are a separate decision.

## 11. The bite, and the machine melee's Heat (agreed on 22 December 2026)

**Lash eats the next spell.** The user: an interrupt does nothing while the caster runs anyway, and a plain silence copies WoW. After Preta Path, who absorbs jutsu (*Naruto*); in games after Diversion (*Guild Wars*), which punishes the next thing you do.
3 s, up to 12 yards. The next spell that a silence would stop does nothing, but its cost and cooldown are gone. One under way is eaten at once. Whoever bit gets 1 Growth and an Impale without wind-up, within 8 s (that time is chosen by Claude). It no longer locks a school. Ways to move without a wind-up are not eaten, nor is anything while Steady Armour holds.
**Watch:** is feeding it a cheap spell always right? Then a dear spell should pay more.

**The machine melee.** The user: "almost never has anything significant to use".

| What | Before | Now | After |
|---|---|---|---|
| Heat | Cools by 5 a second, always | Only after 4 s without making any | |
| Vent | 350 for each Heat, and 20% more damage taken for 2 s | 900 for each. From 75 Heat it throws 8 yards back. No price | Genos, *One Punch Man* |
| Launcher | Standing still | While walking, and it drags the enemy to you | *Mazinger Z*'s rocket punch |
| Overdrive | From 75 Heat, then 3 s helpless | From 50, then 1.5 s | Luffy's Gear Second, *One Piece* |

**Watch:** Launcher and Vent together may be too much at once. Then Vent comes down first. The caster's Heat is unchanged.

**Seen while testing:** in fights of two against two between computers, the curse healer's Return first comes up in the fifteenth. Its 100 Malice may come too late.

## 12. Page: machine melee and psychic caster, made again (agreed on 22 December 2026)

**The order** (the user, 22 December 2026): machine melee with a second row on the bar, then the living weapon's melee, which gets its own page first, then the psychic caster.

22 December 2026, second version. The user: "annoying", "too strict", "a lot of different spells is what's fun". The first version thought of the game first and added anime from memory; this one starts from [audit 23](audit/audit-23-talents-and-anime.md) and its lists.
**Every name and number is a proposal and ours.** A caster has about 260,000 health, a melee about 300,000. What is not named here stays as it is.
The aim: few small hits, great blows every 6 to 15 s, a breath between them, and more than one good answer at each moment.

**How sure the source is:** **A** an encyclopedia or magazine page was read, **B** only fan pages, **C** only a web search of today. No official work was read. Look a move up in the work itself before its picture is made. We take the principle, never the name or the design.

### Machine melee: a body that burns itself up (15 abilities, 5 with a second form)

**Low gear** is under 50 Heat: the plates are shut. **High gear** from 50: they open and glow, and five buttons become something else. At **100 an alarm** sounds for 2 s, which everybody hears and sees. Miss it and you **shut down:** 2 s without moving or acting, Heat 0.
After Endeavor, whose own fire makes him slower (*My Hero Academia*, A), and the machines of *Full Metal Panic!* that overheat and stop (A).

| Button | Low gear | High gear | What the source does, and what we change |
|---|---|---|---|
| **Strike** | 16,000, from 8 yards. **Three stored, one back every 3 s,** instead of without end. +14 Heat | **Barrage:** uses two. Five blows of 8,000 in 1.5 s on everybody within 8 yards in front, while walking. +20 | Genos has jets in elbows and shoulders (*One-Punch Man*, C). Ours: they drive the fists |
| **Launcher** | As now: 38,500, and the wire drags the enemy to you | **Reel:** no wind-up, 38,500, and the wire pulls **you** to the enemy | Genos' hands come off, fly with rockets and carry a restraining wire (C). Ours: the way it pulls depends on the gear |
| **Hamstring** | As now, but every 6 s | **Shock Palm:** 14,000, and a wave rings inside the enemy for 6 s. Your next Launcher, Reel, Pile Bunker or Core Shot makes it burst from within: 20,000 more. Every 10 s | Alita's first strike leaves a wave in the body, the second makes it burst (*Battle Angel Alita*, B) |
| **Rush** | As now | **Burning Rush:** leaves fire on its way for 4 s, 6,000 a second | Iida forces the engines in his legs, and they stall afterwards (*My Hero Academia*, A). Ours: the exhaust stays |
| **Vent** | 900 for each Heat, 8 yards. Throws back from 50 instead of 75 | During the alarm **Meltdown:** 1,200 for each, so 120,000, within 10 yards | Genos lets his core blow up (A). He would die of it; ours only goes cold |

| New | What it does | Source |
|---|---|---|
| **Core Shot** | A 1.5 s cast while walking, 30 yards, needs 50 Heat and uses all: 900 for each on one enemy. Then the core is empty: no Heat for 3 s. 15 s | Genos moves the core into his arm for one shot that nearly empties it (B) |
| **Missile Swarm** | Six missiles of 5,000, up to 30 yards, shared among the enemies you see. A wall stops them. 14 s, +15 | The swarms that Ichiro Itano drew for *Macross* (C) |
| **Pile Bunker** | A 1 s wind-up while walking, 5 yards, 45,000, and breaks any shield first. 12 s, +20 | The Berserga of *Armored Trooper Votoms* (C; breaking shields is ours) |
| **Wire** | Into the first wall or pillar within 25 yards in the direction you run, and pulls you there. 18 s | The gear of *Attack on Titan* (C) |

**Stay, with their source:** Blur (Sandevistan, *Edgerunners*, A), Overdrive (Trans-Am, *Gundam 00*: far stronger, then weaker than normal, A), Hot Shells (*Gundam F91*, A), Sink (Android 19 swallows attacks, *Dragon Ball Z*, A), Reboot, Dash, Release.
**So three things want the same Heat:** Vent around you, Core Shot far away, Overdrive to run. That is the choice that replaces the fixed order.

| Talents | A new button | A changed one |
|---|---|---|
| Attack | **Full Burst:** needs 50 Heat and uses all: 500 for each on every enemy you see within 30 yards. 30 s (Freedom, *Gundam SEED*, C) | **Both Fists:** Core Shot takes 2.5 s and hits everybody in a line 4 yards wide, 40% harder (Genos joins both cannons, B) |
| Defence | **Shed Armour:** 6 s, 30% faster and nothing slows you, but 15% more damage taken. 30 s (Armoured Titan, *Attack on Titan*, A) | **Attack Barrier:** whatever Sink swallows is also locked for its owner for 3 s (*Ghost in the Shell*: the defence strikes back at the intruder, B) |
| Movement | **Afterburner:** a leap of 15 yards the way you run, also in the air. 20 s (Genos' shoulders, C) | **Two Wires:** Wire is stored twice |

### Psychic caster: everything around you is a weapon (16 abilities)

**Up to five pieces of rubble float around you,** and everybody can count them. One comes every 3 s. A Shockwave that hits, or a Throw into a wall, tears two loose. After Tatsumaki, who holds things in the air and throws them (*One-Punch Man*, A), and Fujitora (*One Piece*, A).

| Ability | What it does | What the source does, and what we change |
|---|---|---|
| **Debris** (changed) | One piece, 20,000, 30 yards, **no cast** and while running, instead of 32,500 after a cast | Tatsumaki (A) |
| **New, Meteor** | A 1.5 s cast, half of it walking. All your pieces fall a second later where the enemy stood: 22,000 for each, within 6 yards. The ground shows it. 12 s | Fujitora calls meteors (A). Ours: made of what you have gathered |
| **New, Orbit** | 5 s: your pieces circle you, and each stops one ability from further than 8 yards, and is gone. Whoever is close reaches you. 20 s | Stones circle Fujitora as a wall (A) |
| **New, Float** | 4 s above the ground: nothing slows you, places on the ground do not touch you, and you cast everything while moving. 25 s | Tatsumaki flies (C) |
| **New, Gravity** | 5 s, 6 yards around the enemy: 40% slower, and nobody leaps or dashes out. **One blow of 5% of your health or more ends it.** 20 s | Fujitora presses people down, and striking him breaks his hold (A) |
| **New, Swap** | A clap that all hear, and 0.3 s later you change places with an enemy or friend within 25 yards. **Press again in between and nothing happens:** a feint, ready again after 5 s instead of 25 | Todo's clap, which sometimes swaps nothing (*Jujutsu Kaisen*, A) |

**Stay, with their source:** Throw, every 12 s instead of 15, and Shockwave (Shinra Tensei, *Naruto*, A), Crush (Fujitora, A), Grip (Lucy's unseen arms, *Elfen Lied*, A), Barrier and Catch (Tatsumaki, A), Ghost (Perona leaves her body, *One Piece*, A), Collapse (Chibaku Tensei, *Naruto*, A), Dash, Release.
**Weightless,** the lucky moment, goes: audit 23 found no real counterpart, and Debris has no cast any more.

| Talents | A new button | A changed one |
|---|---|---|
| Attack | **Breaking Point,** instead of Collapse, 100 Pressure. You also gain 1 Pressure for each percent of health lost, and **what gave you most decides:** your attacks: 60,000 to all within 12 yards, thrown 12 yards. Your wounds: 6 s of a shell for 80,000 that answers each blow with 8,000 (Mob's strongest feeling at 100% decides what breaks out, *Mob Psycho 100*, A) | **Moon:** Collapse takes your pieces in, 8,000 more for each. Three blows of 5% or more on the core before it bursts break it (three together broke Chibaku Tensei, A) |
| Defence | **Field:** 3 s in which blows under 8% of your health do nothing. One that is greater breaks it and gets through. 40 s (the A.T. Field, *Evangelion*, A) | **Recoil:** when Barrier ends, a fifth of what it took strikes everybody in front of you (the Impact Dial, *One Piece*, B) |
| Movement | **Blink:** 12 yards at once the way you run. 20 s (Shimazaki, *Mob Psycho 100*, A) | **Swap Back:** use Swap again within 4 s to return (ours) |

**Pressure has two uses** (agreed by the user on 22 December 2026): 100 for Collapse or Breaking Point as above, or **50 for a stronger Gravity**, which first presses the enemy flat to the ground for 2 s, unable to act, and then slows and holds as above. The 2 s are a stun: Break Free ends them, and they share the stuns' diminishing returns. With less than 50, Gravity is as in the table. Both numbers are ours. After Fujitora, as Gravity itself. **Watch:** if nobody saves for Collapse any more, raise the price.

**Dropped, because no source was found or it did not fit a machine:** Rising Kick, Ride and Storm after Luffy, Drop the Weights, Cool Head, Slab, Sphere, Splinters, and 100% as it was.

### What it needs, and how we judge it

- **Rules:** a button that becomes another above a level of its power, an alarm at the top of a power, a wire to a wall, pieces that are thrown, gathered or stop a shot, changing places with a feint, a place that forbids leaping, a blow that breaks shields, a field that only a great blow breaks, a count of what filled a power. WoW changes buttons by stance; its own functions for that are read before building.
- **Also:** more places on the bar, computer opponents that use all of it, and texts, pictures, movements and sounds for each.
- **Order:** machine melee first. The user plays it, then the psychic caster is built with what we learned.
- **Keep it if** nobody can write down one best order of buttons after an evening, and the user presses R once more without being asked. **Drop an ability if** it stays unused for ten fights.
- **Watch:** Shock Palm, Pile Bunker and Meltdown in a row, about 200,000, must leave the enemy a way out. Psychic now has three defences against shots: if casters despair, Orbit goes down to three pieces.
- **Not in it:** the other eight specs, new maps, the control point, the new interface.

## 13. Page: the living weapon's melee, made again (agreed on 22 December 2026)

22 December 2026. After playing the machine the user said "He actually feels very fun now", and that it was the big hits. So this page is built around **one great blow in every shape, and a choice of how big it gets**. **Every name and number is a proposal and ours.** A melee has about 300,000 health. What is not named stays as it is.
Sources are graded as in [section 12](#12-page-machine-melee-and-psychic-caster-made-again-agreed-on-22-december-2026): A encyclopedia or magazine, B fan pages, C only a resemblance. Look a move up in the work itself before its picture is made.

### The idea: your arms are three weapons (14 abilities, 3 of them in three shapes)

**Change Shape** turns both arms into the next weapon: Blades, Whip, Drill, and round again. Everybody sees which one it is. No global cooldown, stored twice, one back every 8 s, so two presses skip a shape.
**Surprise:** your first Slash, Rend or Impale within 4 s of a change needs no wind-up, and nobody can dodge, parry, catch or swallow it. Shields still work. After Kageura in *World Trigger*, whose blade changes shape so that nobody can read it (B). The user chose this over a blow that is 30% stronger but can be caught.

| Button | Blades: close and bloody | Whip: far and wide | Drill: slow and through everything |
|---|---|---|---|
| **1** | **Slash:** 16,000, leaps from up to 8 yards. Every third sweeps all around you | **Crack:** 13,000 to everybody in a line of 15 yards, and 30% slower for 3 s | **Grind:** five bites of 5,000 in 1.5 s, 5 yards, while walking |
| **2** | **Rend:** as now, 2,200 and 15,600 bleeding over 9 s | **Haul:** 10,000, up to 20 yards, and pulls the enemy 10 yards towards you. 12 s | **Rupture:** all that is left of your bleeding comes out at once, half as much again. At most 23,400. 6 s |
| **3** | **Impale:** 30,000 and 10,000 for each Growth. Throws 5 yards, and a wall counts as now | **Reap:** 20,000 and 7,000 for each Growth, to everybody within 10 yards | **Bore:** breaks any shield first, then 30,000 and 10,000 for each Growth. Keep winding for up to 3 s: up to 25,000 more |

- **Button 1** has three uses stored for all shapes, one back every 3 s, instead of without end. A hit still brings the next Growth 1 s closer.
- **Button 3 uses all your Growths** (at least one), has a 1.5 s wind-up while walking, and one cooldown of 10 s for all shapes. It is no longer tied to three Slashes on a bleeding enemy. What Lash ate still makes it instant.
- **So everything wants the same Growths:** a great blow, Harden to live, Bind and Lash to stop somebody. That is the choice instead of a fixed order.

| After | What the source does, and what we change |
|---|---|
| Three shapes | Gotou's limbs become long blades or a shield, *Parasyte* (B). Kokushibo's sword of his own flesh changes its length, and each swing throws more cuts, *Demon Slayer* (A): Crack and Reap |
| Haul | Kimimaro pulls out his spine as a whip that binds, then ends it with a bone lance, *Naruto* (A) |
| Bore | Claymore's Drill Sword: the arm is wound 21 times, then one thrust goes through hard armour (A) |
| Grind | Kars' bone blade, whose teeth run too fast to be blocked, *JoJo* (A) |
| Rupture | Nezuko's blood ignites when she closes her fist, *Demon Slayer* (A). Ours: it is the enemy's blood |

### New, and changed

| Ability | What it does | Source |
|---|---|---|
| **New, Bone Forest** | The ground shows it for 0.7 s, then bones break out within 10 yards: 30,000. They stand for 5 s. Press again in that time and you step out of the bones **behind your target**, if it is among them. 25 s | Kimimaro's forest of bone, from which he comes out in the enemy's blind spot (A) |
| **New, Shed Skin** | Ends every slow, root and bleeding on you, and an empty skin stands where you were. The next ability aimed at you within 3 s hits the skin. 30 s | Orochimaru sheds his skin, *Naruto* (from memory, to be looked up before building) |
| **Overgrowth** | Costs 100 Strain as now, 30% more damage, 20% more taken. But **it lasts as long as it is fed:** Strain runs out by 10 a second, and each ability of yours that draws blood gives back 8. A blow that only hits a shield feeds nothing. At most 20 s instead of always 12 | Denji's saws need blood: they draw in when it is gone, and come back when he drinks from the enemy in the middle of the fight, *Chainsaw Man* (A) |
| **Last Bite,** on Overgrowth's button while it lasts | Ends it: 600 for each Strain left, so up to 60,000 on one enemy within 5 yards, and half of it heals you | The same. Ours: he bites once, and it is over |

**Stay:** Bind, Lash, Lunge, Harden, Break Free, Dash, Release.

| Talents | A new button | A changed one |
|---|---|---|
| Attack | **Flying Cuts:** three cuts of 12,000, up to 30 yards. A wall stops them. 20 s (Kokushibo, A) | **Open Vein:** an enemy who bleeds from you and dashes or leaps suffers Rupture at once (Nezuko, A) |
| Defence | **Severed Limb:** a limb comes off and lies in wait for 10 s. The first enemy within 2 yards is held for 4 s. It can be seen. 25 s (Migi, *Parasyte*, C) | **Thorns:** while Harden holds, each blow from within 8 yards costs the attacker 6,000 (Kimimaro's ring of bone, A) |
| Movement | **Half Monster:** from 50 Strain, 5 s: 30% faster, and every shape counts as a surprise. Then your Strain is gone (*Claymore*: at half release the body changes, A) | **Two Lunges:** as now |

**Go:** Swift and Cruel Impale, Mending and Patient Armour, Crippling Lunge, The Hunt. They were passive, or tied to the old Impale.
**Beside your body,** as the machine has its fins: **one living blade with an eye for each Growth.** They open their eyes when all four are there, and bare their teeth in Overgrowth. Kokushibo's sword is full of eyes (A). Drawn by code.

### What it needs, and how we judge it

- **There already:** buttons that change (by power, now also by shape), stored uses, blows that grow with a power, broken shields, a second row on the bar, places on the ground, a pull, a picture beside the body.
- **New rules:** a shape as an aura that only you change; a blow that cannot be avoided; a wind-up that can be held; the rest of a bleeding at once; a form that power feeds; stepping behind an enemy; something that takes a blow for you. WoW's own functions for these are read first.
- **On the bar:** Change Shape on 0 and Bone Forest on =, the two free places of the first row. Shed Skin on Shift+1, talents after it. Q and E stay for stepping sideways.
- **Internal names:** `living_weapon_` with `change_shape`, `whip`, `drill`, `surprise`, `crack`, `grind`, `haul`, `rupture`, `reap`, `bore`, `bone_forest`, `bone_step`, `shed_skin`, `last_bite`, `flying_cuts`, `open_vein`, `severed_limb`, `thorns`, `half_monster`; the look `blades` in `sides`.
- **Watch:** Surprise with four Growths is 70,000 at once, and with Rupture and Bone Forest about 125,000 in 3 s. The enemy sees four open eyes and the change of shape before it: that must be warning enough. If not, Surprise goes down to three Growths first.
- **Keep it if** the user changes shape because of what the enemy does, not in a circle. **Drop a shape if** it is used in fewer than one fight of three.
- **Not in it:** the caster and the healer of the living weapon. [Extensions](#9-page-extensions-for-the-living-weapons-melee-proposal-not-agreed) are set aside: four of the eight are in here.

## 14. A village, people, looks and missions, on server and client (direction agreed on 22 December 2026)

22 December 2026, asked for by the user. An investigation of the code as it stands, not a design of the place. **Every name and number is a proposal and ours, unless it says WoW.** Nothing is built.
It would change two lines of [DESIGN.md](DESIGN.md#decided) ("Creatures: maybe later") and [IDEAS.md](IDEAS.md#around-the-fight) ("Village: only after 6v6 is fun"). *Equal gear* stays: **an item is a look and never a number.**
*Mission* is after *Naruto*, where a squad takes one at the mission desk ([Naruto 6](https://naruto-official.com/en/anime/naruto1/list/01_230)).

### The idea

**Everything is an area.** A match is an area that ends. A village is one that does not end, where people come and go. A mission is one made for a party, as WoW makes a dungeon copy. One kind of server code runs all three, and you go between them on the same connection. SERVER.md, "Areas", says so already.
Missions in areas of their own also keep away from copies of an *open* world, which Blizzard's patent may cover (SERVER.md, "Patent note").

### What is there, and what is missing

| Subject | There | Missing |
|---|---|---|
| Server: areas | Many matches at once, coming back to one, sight with two distances, 20 snapshots a second | `Matches` knows one plan. Seats are fixed. `World.spawn` works only before the first step, and units are never removed |
| Client: areas | `MatchView` already takes units that come, go and leave gaps in the numbers. `EnterArea` already names a map | The client loads one map when it starts and cannot change it |
| People | `SpawnUnit` already knows `creature` and a definition. The practice opponent already plays with rows (`practice_moves`) | That opponent lives in `apps/studio`, where the server cannot use it. A unit has a class and nothing else |
| Looks | Items in a hand and along the forearm, and hidden parts of WoW's bodies (`shapes`) | One body for each class, one flat colour. No clothes at all |
| Quests | Every event in a fight is a message that can be counted | Everything else |
| Saving | The design (SERVER.md, "Durable state"), and the choice of PostgreSQL | `store` and `characters` are not written. A character is gone when the server stops |

### Step 1. Coming and going (large)

**Server.** `World` gets `spawn` at any time and `leave`. A place in the list is used again only after a while and with a new *life* number, so that a shot at somebody who left cannot hit whoever came after. **The control point needs the same thing for respawn,** so this step is not lost if we never build a village.
`Matches` is divided: one part knows which session is in which area and moves it, the other makes areas. A new table `area_kinds`: does it end, how many fit in, does everybody have the same side, sight, snapshots a second. `area.d` is at 494 of 500 lines and must be divided first.
*Built in `game` (GAMEPLAY.md, "Coming, leaving and coming back"). The server does not know it yet:* `observing.d` has lists as long as the seats, so a unit that comes later has no place in them, and nothing there or in `matches.d` asks whether a unit is `gone`. `RemoveUnit` for whoever left, a new seat for a newcomer and emptying what was told about the former one come first.
**Client.** Changing area: hide the picture, load the map by its number, answer `AreaReady`, show it. The messages exist.
**Done when** two players walk in a yard, go to a match together and come back to the same yard, also with 100 ms of delay and after a lost connection.

### Step 2. The yard, and its people (medium)

**Server.** `creatures` (name, title, the class whose rules it borrows, look, what it does) and `creature_spawns` (which marker or path in the map). The practice opponent's code moves to `game`, which owns behaviour, and then serves Studio, village and missions alike. Whoever only stands and talks is not simulated while nobody is near.
In the yard everybody has the same side, so `mayAttack` already says no, and no new rule is needed. A duel is an area of two at first. A duel *in* the yard, with others watching, needs a rule of its own and comes later (audit 28).
**Talking.** `talks` and `talk_options`, each with one `condition`, as in CMaNGOS (audit 4 §7). The client says "this person, this option". The server checks distance, 5 yards as in TrinityCore's `INTERACTION_DISTANCE`, and the condition again. The client gets only the options that are allowed.
**Client.** Right click talks. A window with the person's words and choices, in our own coded style, and a mark above whoever has something for you: WoW's client asks the server for that mark, for many people at once (`Player_C.cpp:1887`).
**Crowds.** A snapshot holds 88 others today. Forty walking bots are measured before anything is decorated. Then the far ones are sent less often, as SERVER.md, "Crowds", says.

### Step 3. Looks (medium for the code, large for the art)

**How WoW does it.** Everybody near you is told the item number in each visible slot (TC `Player.cpp:11939`), and the client finds the picture in its own table. Keep that. In 3.3.5a the look *is* the item. Later versions made it a collection of looks, which fits us better, since we have no items to carry.
**Rows.** `appearances`: slot, mesh, colours, which parts of the body it hides, credit. Slots to begin with: head, hair, face, body, legs, feet, back. *Not the forearms:* they are the living weapon's weapons.
**Server.** Owned looks and worn looks. "Wear this" is checked against what is owned. `SpawnUnit` gets the list of worn looks, and one new message says that somebody changed. **`game` never hears of it.**
**Client.** `Fighter` is one body for each class, shared by all. It becomes a base and parts on the same skeleton, kept for each combination that is in sight. An unknown look shows the base. A window with a turning figure to try them on.
**In a match a spec must stay recognisable.** Weapons, power colours and the pictures beside the body always come from the spec, never from a look.
**Art is the real cost.** Quaternius has a free set (CC0) of 12 outfits in 62 parts for the family of bodies and motions that our mannequin comes from. It is fantasy, not anime, and that it fits our skeleton is not checked. Good enough to prove the code. The real clothes are a decision about our look, piece by piece.

### Step 4. Missions (medium)

**Rows.** `missions` (who gives it, who takes it back, condition, area, text), `mission_goals` (kind, what, how many), `mission_rewards` (looks, a title). Kinds of goal to begin with: *talk to, reach, defeat, protect*. A new mission is rows. A new kind of goal is code.
**Server.** Offered, taken, done, handed in. The area counts from the events of the fight. Progress belongs to the character, not to the area. Everybody in the party gets credit. **Handing in is one action:** the reward and "done" are saved together or not at all, with (character, mission) as key. In the emulators it is not one transaction, and a reward that does not fit is dropped silently (audit 4 §9).
**Client.** The offer in the talk window, a short list at the edge of the screen, a log, and a mark for where to go. It shows what the server counts and never counts by itself, as WoW's does with its own bags.
**Not in it:** kill ten wolves, experience, money, traders, daily chores.
**First mission:** take it from one person, enter alone or with a friend, protect somebody while two opponents attack from different sides, come back, and wear what you got. The scene is *Naruto*'s escort to the Land of Waves (audit 29, in the history at 60f4d7d).

### Step 5. Saving (large)

PostgreSQL through `store`, and `characters` as the only writer. Tables: accounts, characters, owned looks, worn looks, mission progress, and receipts of rewards. No answer is waited for inside a step.
**From step 1 on, everybody asks `characters`,** which first keeps things in memory. So nothing else changes when the database comes. Research is due before it (STATUS.md, "Storage"). Real accounts come after that, and until then the server listens only on this machine.

### Order, and how we judge it

1. **Now:** finish the living weapon and the psychic. A village around fights that are not fun is wasted.
2. **Step 1,** since the control point needs it too.
3. **One thin slice through 2, 3 and 4:** one small yard, one person, one mission, one jacket. Kept in memory. The user plays it.
4. **Step 5,** then more people, looks and missions as rows.

- **Keep it if** the user does the mission a second time with a friend without being asked. **Drop missions if** they are only fights we already have with a walk before them. The yard is worth having even then.
- **Dangers:** clothes and houses are art, and art takes longer than all this code. Second, content without end: ten missions that are played once are worth less than one good fight.

### Answered by the user on 22 December 2026

1. **After the psychic.**
2. **Missions alone or in a party,** in areas of their own, not shared with strangers.
3. **Looks belong to the account,** so all your characters can wear them.
4. The word is **mission**. The village is called **Tomoshibi** (灯火, a small light in the dark): suggested by the builder when the user asked for a name, and it can be changed later. It stands in one row.

Each step still gets its own page with every name, number and table before it is built.

## 15. Boss fights out of anime, on server and client (direction agreed on 22 December 2026)

22 December 2026, asked for by the user. An investigation of the code as it stands. **Every name and number is a proposal and ours, unless it says WoW.** The trial of fight A is built, see "Fight A" below; the rest is not.
[Audit 17](audit/audit-17-npc-spells.md) has what WoW's bosses *do*. This page is about how one is made.

### The idea

**The server runs the fight. The client only stages it.** The server decides phases, attacks and who wins. It tells the client *what happened* ("phase 2 begins"), and rows on the client say how that looks: camera, black frame, words, sound.
So a changed client can spoil its own picture, but never the fight.

**Rows first, a small D script for the rest,** as GAMEPLAY.md section 5 already says. No Lua on the server: it would be a second language for rules, and the fight must run the same way twice in a test.
Our own cautionary example is WoW's emulators: CMaNGOS's Mimiron starts with well over a hundred lines of spell, creature and speech numbers inside the script. Ours holds none.

### What is there, and what is missing

| Subject | There | Missing |
|---|---|---|
| Attacks | Casts with warnings, circles and lines on the ground, pulls, throws, tethers, marks, shields, stacks | Cones, rings, and an attack at several people at once by choice |
| A mind | The practice opponent plays from rows: what, when, in which order | It lives in `apps/studio` and has no phases |
| A body | Any unit can fight | A unit has only a class. Its health, reach and size cannot be its own, and there are no parts to hit |
| Helpers | - | Nobody can come in after the first step (§14, step 1). **One boss alone does not need that** |
| The stage | Impact frames, shaking, freezing, camera nearer and wider, speed lines, big numbers: all from rows, but each belongs to a spell | The same for a moment of the *fight*, words on the screen, a boss's health bar, a second form of the body |

### Server

| Part | What it is |
|---|---|
| `creatures` | As in §14, and for a boss also health, reach, size and speed of turning |
| `encounters` | The boss, the map, the marker where it stands, how many players, the time until it rages |
| `encounter_phases` | Begins at a share of health, after a time or when the script says so. Which form, which cue |
| `encounter_moves` | In a phase: which spell, at whom, how often, how important. The practice opponent's rows, with a phase |
| Whom it attacks | WoW has threat and a tank. We have neither. Ours: it **fixes on one person, whom everybody sees marked**, and changes at set moments |
| The script | `content/<boss>.d`: plain data and `on(event, fight)`. It may set a phase, use a move, give a cue and count. It reaches the world only through `fight`. Ids, numbers and places come from the rows by name |
| Losing | WoW's scripts must each clean up after a wipe, and forgotten things are a known kind of mistake. **We throw the area away and make a new one,** so nothing can be left over |

The states are WoW's: not started, in progress, failed, done (TrinityCore `InstanceScript.h:71`). Chance comes from the area's own dice and time from its steps, so a recorded fight plays again exactly.

### Client

| Part | What it is |
|---|---|
| Two messages | `EncounterState`: phase, form, time left, and again for whoever comes back after a lost connection. `EncounterCue`: this happened, at this step, with these units |
| `encounter_cues` | Rows: camera, black frame, words, sound, music, how long. The same parts that spells use now |
| **Never in the way** | The player keeps control. A cue that takes the camera is allowed only while nobody can be hurt, which the server ensures, and it can be skipped after the first time |
| Boss bar | WoW's client has separate frames for bosses, told by one message (`InstanceEncounter_C.cpp:252`). Ours in our own coded style, with a notch where a phase changes |
| Forms | A phase names a look: another body, other shapes from the arms or back, other colours. The living weapon's new arms are made this way |

**Who writes what:** a boss is rows, at most one script, and pictures. Studio starts it at any phase, and reloads the rows, so that a phase can be tuned without playing up to it.

### Three fights with a direct source

| The fight | In anime | What it asks of the players | New in the engine |
|---|---|---|---|
| **A. It adapts.** A wheel over its head turns when the same kind of attack hits it again and again, and then that kind hardly hurts | Mahoraga, *Jujutsu Kaisen* season 2, episode 17 | Change what you use, and keep your greatest blow for when it does not know it yet | Wearing down by kind of attack. One boss, no helpers |
| **B. Two that fall together.** If only one dies, the other brings it back | Israfel, *Evangelion* episode 9. Daki and Gyutaro, *Demon Slayer*, Entertainment District, episode 10 | Two players, two opponents, the last blow in the same moment | Death that waits for another |
| **C. Cut it down.** Legs, arms and eyes are hit separately, stop working, and grow back | The Female Titan, *Attack on Titan* season 1, episode 22. Her eye grows back in an earlier fight | Choose what to disable, and be quick | A unit with parts: targeting, bodies, nearly everything |

All three were checked through search summaries, not by watching the episodes. How Mahoraga is finally beaten was told differently by different sources, so our ending is ours.
**Ours are not these characters.** The idea is taken; name, body and look are our own, and each is agreed before it is made.

### Order, and how we judge it

1. **Now:** the living weapon, then the psychic.
2. **Trial: fight A in the training room,** offline, for one player. **Built on 22 December 2026, to be played:** "Fight A" below. It also answers the open question from before, whether one boss is fun here.
3. If it is: the general parts (script, cues, boss bar) are finished on it, after §14 step 1. Then fight B, for two.
4. Fight C last. It is the most spectacular and by far the most work.

**Why A first:** it rewards having many different abilities, which is what you said is fun in an MMO, and one player can play it.
- **Keep bosses if** the user wants to try again after losing. **Drop them if** the best way to play is the same as against another player, only longer.
- **Danger:** a boss needs its own body and movements to look like anime, and those are art. The trial uses what we have, larger, with shapes made in code.

### Answered by the user on 22 December 2026

1. **Fight A, "it adapts", is the first.**
2. **For one player.**
3. **The trial comes after the psychic and before the village.**

### Fight A: Narai, the boss that learns (built on 22 December 2026, to be played)

```sh
apps/studio/studio fight small_arena -5 -3 0 living_weapon_melee narai
```

O makes it fight, R begins again. The rule stands in [GAMEPLAY.md](../GAMEPLAY.md#whoever-learns-and-creatures-ours-a-trial), the look in [LOOK.md](../LOOK.md). All numbers and names are ours, in `data/bosses`. R reads the spells again, but not `encounter_phases`, `encounter_moves`, `encounter_rages` and `body_changes`: for those, start the studio again.

**One ring with four teeth hangs over its head.** Each blow of the same kind drives a tooth in and makes that kind a fifth weaker. A blow of another kind before the ring is full starts it again. **Full, it bites shut: break it now.** A stun opens the body for 2.5 s, another kind of attack for 1.5 s, and a great blow counts twice. Into a closed body a great blow does half.

| By hand, Force 6 (4% more) | |
|---|---|
| Slash or Strike, 9,000: first to fifth of the same kind | 9,360, 7,488, 5,616, 3,744, 1,872 |
| Impale, four Growths, 45,000: closed; into its own full ring; into the opening | 23,400; 4,680; **93,600** |
| Pile Bunker, 35,000: the same three | 18,200; 3,640; **72,800** |

| Class | Fills the ring with | Breaks it with |
|---|---|---|
| Living weapon, melee | Blades, whip or drill: 1, 2 and 3 in one shape | Bone Forest, or Change Shape and 1 |
| Machine, melee | Fists: Strike and Barrage | Shock Palm, or rocket (Rush, Launcher, Reel, Hamstring) and heat attacks (Vent, Core Shot) |
| The others | What they press most: shards, beam, burst, whip, heat | Their stun, or any other kind. They have no great blow yet, so an opening is worth 1.5 times, as every stun |

**1,800,000 health. At half it stands still for 3 s and cannot be hurt, and what was in the armour steps out: pale, smaller, 36% faster, with whips for arms. After 5 minutes it rages: twice the damage and 40 of 100 more speed, with red flames on its shoulders.**

| Attack | Warning | Damage | Phase |
|---|---|---|---|
| Long Arms, a line of 25 by 4 yards | 1.5 s cast, the line lies still for 0.9 s. **It aims where you will be if you go on running round it:** stop or turn when it appears | 30,000 | both |
| Rising Spears, a circle of 5 yards where you stand | 1.6 s | 45,000 | both |
| Cross of Light, two lines that cross under you. Can be interrupted | 2.5 s cast, then 1.4 s | 45,000 each, both in the middle | both |
| Needle Star: the next ability on it does nothing and strikes everybody within 12 yards | 0.7 s, then it lasts 2 s. **Stop hitting** | 60,000 | second |
| Two Tides: first out of 8 yards, then back in | 2 s, 3.5 s | 60,000 each | second |

**How the damage was judged.** The computer player fought it with four reaction times, eight seeds for each melee. It sees the ground, the ring and Needle Star that much late. Nobody has played it by hand.

| Sees the ground after | Living weapon, melee | Machine, melee |
|---|---|---|
| 0.3 s | wins 7 of 8, in 142 to 177 s | wins 6 of 8, in 125 to 161 s |
| 0.6 s | wins 8 of 8, in 157 to 185 s | wins 6 of 8, in 120 to 168 s |
| 1 s | loses 8 of 8 after 44 to 155 s, boss at 12 to 74% | loses 8 of 8 after 39 to 110 s, boss at 21 to 68% |
| 2 s, which is ignoring it | loses 8 of 8 after 30 to 63 s, boss at 60 to 82% | loses 8 of 8 after 25 to 52 s, boss at 72 to 84% |

Measured with the numbers of section 21. **The losses with a quick eye that were traced come from the Blood Vow:** 9,000 health for each ability with a cooldown empties the whole bar in about a minute, with one to three blows from the boss. The computer chooses its vow by chance. Against Narai the Blood Vow is a bad choice, and that is for you to decide.
At 0.3 and 0.6 s, three seeds each: the casters of the living weapon and the psychic win 5 of 6, the machine's caster and the curse user always, in 107 to 264 s. The living weapon's healer wins in 332 to 413 s. The psychic support needs 865 s, or nobody wins within 15 minutes: **the rage does not beat whoever dodges well and heals.**

**What to watch when you play:** is it clear when the ring is full, and what to press then? Can you read the ground while your own effects are on it? Is the wait for Needle Star good or annoying? Is the second half harder, or only the same again?

**Chosen while building (the user was away).** Look through it.
- **Names:** Narai, Long Arms, Rising Spears, Cross of Light, Needle Star, Two Tides, Rage; the class `narai` and 24 spells in `tools/approved.txt`, marked as not confirmed.
- **Nine kinds in a table** (blades, whip, drill, fist, rocket, heat, shot, beam, burst), and which spell has which. An attack without a kind, such as the automatic swing, teaches nothing.
- **An opening is a stun that it gives itself,** so all rules for stunned enemies hold. A great blow is a spell with `openFactor` above 1, not a list. System Crash, which stops abilities, also counts as a stun.
- **A held spell teaches, bleeding does not.** Bleeding is not held back either, so it is a little stronger here.
- **Less damage and longer warnings than first written:** Spears 1.6 s instead of 1.2, the Cross 1.4 s instead of 0.8. Walking out of the Spears takes 0.8 s, so 1.2 s left only 0.4 s to see them.
- **Needle Star has a wind-up of 0.7 s,** and ends if the ring is broken by what was already on its way. The great change waits for the end of an opening.
- **The computer player** now walks round a corner out of a circle, waits at its edge, does not leap into it, and plays the ring. The first three also hold in ordinary fights, where only what strikes at its end is avoided so.
- **Its body** is our mannequin, 2.4 times as large, then 1.65, with plates, horns and whips in code. New folder `data/bosses` for all its rows.
- **Long Arms aims ahead** (`leads` in `spell_zones`), because whoever ran round it at 5.5 yards was never hit. Now running round with automatic swings only, or with Slash or Strike only, loses within 4 minutes.
- **A rage after 5 minutes** (`encounter_rages`), so that nobody wins by waiting.
- **The psychic's Swap** does not move it, as nothing does. Meteor, Moon and Outburst are the kind burst.
- **Its reach counts for circles, cones and lines too.** Grind did nothing to it from 6.4 yards.
- **A server refuses** whoever wants to play a creature's class.

**Missing:** sounds and descriptions of its own, movements of its own (it uses the mannequin's). Several players, and a ring that everybody sees, came with §41.

## 16. Page: both melees, setup and then burst (agreed on 22 December 2026)

After playing, the user said: "too much to press", and "too easy", because the rotations "revolve around keeping uptime with damage rather than doing setups with CC to land big burst". They agreed to the direction: fewer buttons, weaker small attacks, one real stun for each melee, great blows that need a setup.
**Agreed by the user on 22 December 2026, and built.** Every number is ours. A melee has about 300,000 health. What is not named stays as it is. It changes sections 12 and 13.

### What was wrong

- A stunned or thrown enemy already takes 50% more. But neither melee has a stun to count on: the living weapon's needs a wall, and the machine's melee has none.
- The living weapon has 14 buttons and the machine 15, before talents.
- Small attacks do about as much as great blows, so there is no reason to wait.

### The rule for both

| | Now | New |
|---|---|---|
| Small attack on a stunned or thrown enemy | 1.5 times | **no more than usual** |
| **Great blow** on one | 1.5 times | **2 times** |
| Great blows | Impale, Reap, Bore, Last Bite; Pile Bunker, Core Shot | the same |

In the rows this is one column for each ability (`openFactor`), so the other classes stay as they are until their own turn. The great blow that finds an opening gets the black impact frame, and no other.

### Living weapon: 11 buttons instead of 14

**The setup is Bone Forest.** Whoever still stands in it after its 0.7 s of warning takes 15,000 and is **stunned for 2.5 s**. You step out behind them, and the great blow lands before they wake. 20 s instead of 25.

| Ability | Now | New |
|---|---|---|
| Slash, Crack, Grind | 16,000 / 13,000 / 5 x 5,000 | **9,000 / 8,000 / 5 x 2,500** |
| Impale | 30,000 and 10,000 for each Growth: 70,000 with four | 25,000 and 5,000: **45,000, or 90,000 on an opening** |
| Reap | 20,000 and 7,000: 48,000 | 14,000 and 4,000: **30,000, or 60,000** |
| Bore | 30,000 and 10,000, up to 25,000 for holding | 25,000 and 5,000, up to 15,000 for holding: **45,000 to 60,000, or 90,000 to 120,000** |
| Bone Forest | 30,000, no stun | **15,000 and the stun** |
| Last Bite | 600 for each Strain | **400: 40,000, or 80,000**, and 30% more from Overgrowth as now |

- **Stays:** Slash, Rend, Impale (with their three shapes), Change Shape, Bone Forest, Lunge, Lash, Harden, Break Free, Overgrowth, Dash.
- **Goes:** **Bind**, since Bone Forest holds better. **Release**, since Overgrowth is already the great moment.
- **Shed Skin becomes a talent** instead of Severed Limb, which goes.

### Machine: 11 buttons instead of 15

**The setup is Shock Palm,** Hamstring's button from 50 Heat on. It gets a wind-up of 0.6 s while walking, and the wave inside **stuns for 2.5 s**. 20 s instead of 10. The 20,000 of the wave go, because the great blow counts twice instead.

| Ability | Now | New |
|---|---|---|
| Strike, every third | 16,000, and 13,000 more | **9,000**, and **8,000** more |
| Barrage | 5 x 8,000 | **5 x 4,000** |
| Rush | 23,000 | **12,000** |
| Launcher, Reel | 38,500 | **20,000** |
| Hamstring, Shock Palm | 10,000, 14,000 | **6,000, 10,000 and the stun** |
| Pile Bunker | 45,000 | **35,000, or 70,000 on an opening** |
| Core Shot | 900 for each Heat | **500: at 100 Heat 50,000, or 100,000** |
| Vent, Meltdown | 900, 1,200 for each Heat | **500, 700.** They hit all around, so they are not great blows |

- **Stays:** Strike, Rush, Launcher, Hamstring, Pile Bunker, Core Shot, Vent, Sink, Reboot, Overdrive, Dash.
- **Goes:** **Blur**, **Release**, and the talents **Full Burst** and **Two Wires**.
- **Become talents:** **Missile Swarm** (attack, 6 x 4,000 instead of 5,000) and **Wire** (movement), in their places.
- Both Fists makes Core Shot 2.5 s long, so it no longer fits into one stun without help. It stays 40% stronger and hits a line: a choice for several enemies.

### The way out

- **Before it lands:** run or dash out of the red ground; dash away from the raised palm, or Sink, Catch and Shed Skin.
- **During the stun:** Break Free, and Harden. **Reboot also ends a stun now, and works during one.** Today it does not.
- **The curse user and the psychic have no way out of a stun.** Until their own pages, Guard and Barrier can be used while stunned, as Harden can.
- A second stun within 15 s lasts half as long, a third a quarter, as in WoW.

### What it comes to (worked out by hand, without stats)

| | A full setup, four Growths or 80 Heat | Without a setup |
|---|---|---|
| Living weapon | Rend, Bone Forest 15,000, Bore 90,000, Rupture up to 23,400: **about 130,000** | Bore 45,000 |
| Machine | Shock Palm 10,000, Pile Bunker 70,000, then Vent with about 100 Heat 50,000: **about 130,000** | Pile Bunker 35,000 |

So a setup takes about four tenths of a health bar, and between two of them there is time to breathe. Two or three good ones win. Slash and Strike alone do 3,000 a second instead of 5,300.

### What it needs, and how we judge it

- **New in the rules:** the column `openFactor`, and Reboot during a stun. The rest is rows, texts, talents, the computer opponents and the tests. The free keys stay free.
- **Measured first:** computer players fight all classes before and after. The other classes keep their numbers, so the melees may be too weak against them at first.
- **Keep it if** you wait with your great blow for an opening, and the enemy's Break Free or Reboot decides fights. **Change it if** every fight is the same setup every 20 s: then each class needs a second one.
- **Next:** the psychic's 16 abilities are cut to about 11 by the same rule, and you see that page before it is built.
- With it, DESIGN.md gets the present melee instead of the old one.

**Chosen while building:** Reboot does not end the machine's own shutdown or its stun at a wall, since nobody ends what they brought on themselves. Bone Forest stands on 4 and Core Shot on 7. The black frame has its own column in `visual_kits` (`openBlackMs`), and a heavy blow by itself no longer makes one, for no class. Reel and Launcher (20,000) no longer break the root of a Burst. The computer opponents save the great blow for an opening (`enemyOpen` in `practice_moves`).
**Found by the review:** the machine's setup from 70 Heat on is about **156,000**, not 130,000, because button 5 is Meltdown by then (10,000 + 70,000 + 70,000, with stats). Bore held to its end lands after the stun of Bone Forest: let go as soon as it is ripe, about 94,000. With 100 Strain, Overgrowth and Last Bite in one stun the living weapon reaches about 256,000 of 300,000. From 3 yards nobody walks out of Bone Forest in time, only a dash helps; from 5 yards walking is enough. A Shock Palm that is evaded costs no cooldown. The computer opponents seldom play the setup. All of this waits for the page about cooldowns.
**Found, and not on the page:** automatic swings are over 40% of the machine's damage and a fifth of the living weapon's.

## 17. Page: trading cooldowns, and longer duels (agreed on 22 December 2026)

The user, 22 December 2026: fights should turn on cooldowns that are traded, and may last longer. The user agreed to all of it the same day. **Built the same night. Every number and name is ours.**
In WoW the one certain answer is the trinket (42292): it ends any loss of control, every 2 minutes ([audit 13](audit/audit-13-modern.md)). Our fights last half a minute, so our cooldowns are shorter, and the answers belong to the classes.

**The rule:** a setup is ready every 20 to 25 s. The **certain answer** ends a stun, every 40 s. So it stops every second setup, and the one between must be avoided with a **timed answer** (every 12 to 15 s), or it lands.

### All ten side by side

| | Setup | Certain answer: now | Proposed | Timed answer | Shield |
|---|---|---|---|---|---|
| Living weapon, melee | Bone Forest 20 s | Break Free, 50 Strain, no cooldown | 50 Strain **and 40 s** | Dash 15 s; Shed Skin 30 s (talent) | Harden 30 s |
| Living weapon, caster and healer | Pin 20 s, 2 s of stun | the same | the same | Dash 15 s | Harden 30 s; healer also Cocoon 20 s |
| Machine, melee | Shock Palm 20 s | Reboot 25 s | **40 s** | Dash 15 s, Heat Sink 12 s | none |
| Machine, caster | Crash 45 s, 75 Heat | Reboot 25 s | **40 s** | Dash 15 s, Smoke 25 s | Field 25 s |
| Psychic, caster | Grip 25 s, 4 s of stun | none | **Ghost, 40 s** | Dash 15 s, Catch 12 s | Barrier 25 s |
| Psychic, support | none | none | **Ghost, 40 s** (new for it) | Dash 15 s | Barrier 25 s |
| Curse user, all three | none; caster: Silence 25 s | none | **Decoy, 40 s** (new) | Dash 15 s | Guard 20 s |

- **Ghost** can be used to go back while stunned, and that ends the stun. It must have been left there before, and the enemy sees it and can wait at it. After Perona, whose spirit leaves her body (*One Piece*; fan pages, B). Going back is ours.
- **Decoy** is on the agreed list in DESIGN.md, but unbuilt because its use with tab targeting was unclear. Here it is clear: use it while stunned, a paper doll stays where you stood, and you are free 8 yards further back. After the body replacement of *Naruto* (B).
- **Shields go before the blow, not into the stun:** Harden, Guard and Barrier can no longer be used while stunned. Guard and Barrier only got that until these classes had an answer.
- **A Shock Palm that is dodged goes on cooldown.** Today it costs nothing, so dodging wins nothing.
- **For the psychic's page:** Grip's 4 s is far longer than the melees' 2.5 s. The curse user's page needs a setup.

### Seeing what the enemy has left

Up to **three marks at the enemy's frame**: certain answer, shield, setup. A mark goes dark when you see it used, and fills again until it is ready. It shows only what was used in your sight; nothing hidden is told. The certain answer also gets a flash. A sound of its own was left out: the ability's own sound tells it. Drawn by code. Open Vow still shows all cooldowns.

### Longer duels

| Computer fights, 16 against each of ten classes | Living weapon melee | Machine melee |
|---|---|---|
| Now, with weaker automatic swings for the machine | 27 s | 23 s |
| The same, and 50% more health | 37 s | 32 s |

- **Health 300,000 becomes 450,000** for all ten. A setup of 130,000 to 156,000 is then about a third instead of a half, and a fight sees two or three of them from each side. Shields and heals keep their numbers, so they count for less.
- **Automatic swings:** the machine's from 11,500 and 3,100 to **4,800 and 1,300**. Their share of its damage falls from over 40% to 23%, as the living weapon's 22%. The curse user's melee has the same swings and gets the same cut.
- **What it costs:** the machine then wins only 35 of 160 computer fights. The computer opponent hardly plays its setup, so this says little about a person, but it has to learn it in the same batch.

### What it needs, and how we judge it

- **New:** the ability Decoy, Ghost for the support, a column that says which cooldowns are marked at the frame, and a rule for a cast that is dodged. The rest is rows, texts, tests, and computer opponents that use them. (That they save the answer for the second setup is not built.)
- **Keep it if** you wait for the enemy's certain answer before your great setup. **Change it if** the best play is only to count seconds.
- **Before the psychic's page (§12):** its abilities are cut and priced by this table.

**Chosen while building** (the user was away and had said not to wait):
- The Ghost stands for 20 s instead of 10. It is the psychic's only way out now, and has to be left before the stun.
- One point of Body is worth 30,000 health instead of 20,000, so that the specs stay as far apart as before: from 390,000 to 480,000.
- What decides how heavy a blow looks is lowered by a third (numbers, stumbles, cracks in the bar), or everything would look weaker.
- Keys that the page did not name: `onlyStands` for the Decoy's doll, the effect `stepBack`, and `changed` and `betweenSetups` for when the computer opponent uses a move.
- The Domain's luck never gives back what ends a stun, or Decoy would come more often than every 40 s. The marks forget what luck has given back.
- The marks count a Ghost from the way back, and show an evaded Shock Palm as spent. A feint shows nothing.
- The computer opponents follow while they wind up, use a changed button at once, use the great blow when the next setup is far away, let go of a held blow into a stun, and never feint with a blow of 1 s or less. The machine now lands 1.1 Shock Palms and 1.1 Pile Bunkers in a fight, before 0.4 and 0.2.

**Measured** (16 fights against each of ten classes): the living weapon's melee wins 72 of 160, the machine's 40. Both lose nearly all to the curse user's melee and caster and to both supports, whose numbers are still the old ones. Fights last 18 to 66 s, on average 34 and 31.

## 18. Page: the psychic caster, setup and then burst (written on the night of 22 December 2026, while the user was away)

The user agreed to 16 abilities in section 12, and later the same day to fewer buttons, a setup and then a burst (section 16), and one way out for everybody (section 17). This is section 12 cut by those rules. **The cut and every number are chosen by us and can be undone.** It also answers "feels like psychic has to stand around and cast alot with no way to escape": two short casts are left, and one may walk in half of each.

**Pieces of rubble** float around you, up to five, one every 2 s. Everybody can count them. The great blow uses all of them, so an enemy who counts five knows what is coming.

| Key | Ability | What it does |
|---|---|---|
| 1 | **Debris** | One piece at once, also while running: 17,000, 30 yards. +8 Pressure |
| 2 | **Meteor** (great blow) | 1 s cast, half of it walking. All your pieces fall 0.7 s later where the enemy stood, 6 yards: **15,000 for each, 75,000, or 150,000 on an opening.** 12 s. +15 |
| 3 | **Grip** (setup) | 0.6 s cast while walking, 25 yards. The enemy is lifted, **stunned for 2.5 s**, and damage does not end it any more. Dodged, it is spent. 20 s. +10 |
| 3 again | **Throw** | For 2.5 s after a Grip that landed: 15 yards away, 8,600. A wall 13,000 more, a stun of 1.5 s, and two loose pieces. +10 |
| 4 | **Gravity** | 5 s, 6 yards around the enemy: 40% slower, and nobody leaps or dashes. One blow that takes 5% of your health ends it. **From 50 Pressure on** it costs 50 and presses them flat first: 2 s of stun, then the same. 20 s. +10 |
| 5 | **Shockwave** | As now. If it hits anybody, two loose pieces |
| 6, 7, 9, F | Barrier, Ghost, Catch, Dash | As now. A Catch gives two pieces instead of a new Crush |
| 8 | **Collapse** | As now, 100 Pressure |
| 0 | **Swap** | A clap of 0.5 s that all see, then you change places with an enemy within 25 yards. **Press again in the clap and nothing happens:** a feint, ready again after 5 s instead of 25 |

| Talents | A new button | A changed one |
|---|---|---|
| Attack | **Breaking Point,** instead of Collapse, as in section 12: your attacks filled it, 60,000 around you and a throw; your wounds filled it, a shell of 80,000 that answers each blow with 8,000 | **Moon:** Collapse takes your pieces in, 8,000 more for each |
| Defence | **Field:** 3 s in which blows under 8% of your health do nothing. A greater one breaks it and gets through. 40 s | **Orbit** (a button too): for 5 s each piece stops one ability from further than 8 yards. 20 s |
| Movement | **Blink:** 12 yards at once the way you run. 20 s | **Float** (a button too): 4 s above the ground, nothing slows you, places on the ground do not touch you, and you cast while moving. 25 s |

- **The setup:** Grip, then Meteor lands 0.3 to 0.4 s before the enemy wakes: about 162,000 with this class's Force. Or Grip, Throw into a wall, and two pieces back. Or 50 Pressure for Gravity instead of saving for Collapse.
- **Goes:** Crush (four seconds of standing still), Weightless, and Release, as with both melees. The talents Recoil and Swap Back are not built.
- **Not yet:** Swap with a friend, and hiding whom the clap is for. Both only matter with more than two players. Moon cannot be broken by blows on its core.
- **Changed since section 12:** Swap's clap is 0.5 s instead of 0.3, and a press within 0.25 s of the last one does not count, so that hammering the key is not a feint. Swap has a global cooldown of its own, 0.7 s: it cannot begin during that of another ability, and for 0.2 s after the change nothing with one works.
- **How it is meant:** Throw hurls whoever is selected, also somebody else than the gripped one, who then stays stunned. With two psychics on one enemy each ends only their own Grip. A Grip on somebody who is immune to stuns still gives Throw. If Orbit spends the last piece during Meteor's cast, Meteor falls for nothing. Meteor's picture always shows five rocks: count those around the body.
- **New keys and kinds:** the power `rubble`; `feintMs` of a spell; the effect `swapPlaces`; the auras `aloft`, `castsMoving`, `grounded`, `fends` and `woundsFeed`; `beyond` and `spendsPower` of an effect, `caughtSpell` and `breaksAt` of a place, `fromWounds` of a power step; the picture `falling`. `spendAura` may now set off nothing. Talents 31 to 36.
- **Measured** (16 fights against each of ten classes, computer players): it won 39 of 160 at first, and 7 of 144 once the computer saved its rubble for Meteor. With the numbers of section 21 it is 36 of 144.

## 19. Double jump (built while the user was away)

Asked for on 22 December 2026. **Every class can jump again in the air.** No button, no cooldown, no cost. Every number and name is ours. To be played.

**Since [section 66](#66-page-movement-that-forgives-and-flows-agreed-on-25-december-2026) a jump is shorter: 44, 66 and 78 steps instead of those below, as high as before.**

**The rule:** a second press of the jump key in the air jumps again, once for each time off the ground, also after walking off an edge. The keys held at that moment give the new way at run speed; without keys it goes straight up.
Not in water, not while stunned, rooted or gripped, and not while a throw, Dash, Lunge or any other path carries you. So a throw is always suffered to its end, and only what is left of the fall can be jumped out of. Like any time in the air it breaks a cast that needs standing.

| | Highest | In the air | At 8.5 yards a second |
|---|---|---|---|
| One jump, 7.9555 up | 1.64 yards | 50 steps, 0.83 s | 7.1 yards |
| The second at the top, 6.3644 up (80%) | 2.69 yards | 76 steps, 1.27 s | 10.8 yards |
| The second at the last moment | 1.64 yards | 90 steps, 1.5 s | 12.8 yards |

**Where it is from** (A: an encyclopedia that names the chapter. B: a magazine or fan page. C: only from memory, or not found):
- **Sky Walk**, Sanji, *One Piece*, chapter 635: "step on air as if it were solid" ([Wikipedia](https://en.wikipedia.org/wiki/Sanji_(One_Piece))). **A**, and the direct model.
- **Geppo**, "Moonwalk", of the Six Powers, *One Piece*: kicking the air to get higher ([Game Rant](https://gamerant.com/one-piece-rokushiki-explained/)). **B**
- **Machine:** rockets in the feet, *Astro Boy* ([Wikipedia](https://en.wikipedia.org/wiki/Astro_Boy_(character))). **A**
- **Living weapon:** a limb of flesh that stretches is Migi's (*Parasyte*). That it kicks off the ground was not found: **C**.
- **Psychic:** Tatsumaki holds the debris of a city in the air (*One-Punch Man*, fan pages, **B**). That somebody steps on it was not found for a psychic.
- **Curse user:** paper charms that burn or explode are common (*Naruto*, **B**). Standing on one was not found: ours.

**What WoW does:** 3.3.5a has no second jump, and the set `wow` keeps one. Later the Demon Hunter has Double Jump (196055). TrinityCore's server only switches it on (`SMSG_MOVE_ENABLE_DOUBLE_JUMP`, a movement flag `CAN_DOUBLE_JUMP`). The client jumps by itself and reports `CMSG_MOVE_DOUBLE_JUMP`, which is handled as any other movement.
Ours differs: the press goes to the server like the first jump, and both run the same step.

**Chosen while building:**
- **Places on the ground count 2.75 yards up instead of 2.** Otherwise the second jump, at 2.69, would have jumped out of Bone Forest. This holds for every place and for paths that hit.
- One new column, `airJumpSpeed` in `movement`, and one bit, `airJumped`, in the body and in what the server tells. The hash of the protocol changes by itself.
- What the foot finds in the air is a row for each class (`airJumpKit`, `airJumpSound` in `class_looks`): fire from both soles, a tendril of flesh that kicks the ground, a rock that breaks, charms that burn. All of them push a ring of air away. The sounds are ones we had.
- The computer opponents do not use it.

**Watch when playing:**
- A slow that lands while you are in the air does nothing until you land, as in WoW. That can now be 1.5 s instead of 0.8.
- An enemy at the top of a double jump is up to 2.69 yards further away for a melee: of 5 yards of reach 4.2 are left along the ground.
- Pressing jump a moment too early before landing now uses the second jump. Before, that press was lost.
- Nobody gets onto the walls (4 yards), columns and pillars (8) of the court and the small arena: tested with an hour of random jumping on each. The ledges of the small arena (3 yards) still need their ramps. **WoW's own maps were not checked.**

## 20. Page: the first village, Tomoshibi (written on the night of 22 December 2026, while the user was away)

Section 14 is what the user agreed to. This is its first part, built. **Everything under "Chosen by us" can be undone.**

### What was built

- **People come and go.** Whoever logs in comes to the village, alone or not, and sees the others there. Before, the server waited for a fixed number of players and gave everybody one match.
- **A place that never ends.** It runs from its first step for as long as the server does. More than 40 people open another one like it.
- **From the village into a match and back.** The button FIND A MATCH at the top of the picture asks for one. When enough people have asked, they are taken there. Ten seconds after its end they stand in the village again.
- **A lost connection.** In the village the body stands for 60 s, and whoever comes back in that time has it again. In a match it stands until the end, as before.
- **The client changes its map while it is connected.** The picture is black while the next place loads.
- **Four people live there.** Akari keeps the lanterns by the gate, Genta stands at the shrine, Hotaru goes round with oil for the lamps, Sayo walks up and down before the stalls. The server moves them, at WoW's walking speed. Their names hang over their heads on red paper, and those of players in plain letters.
- **Talking.** Right click on one of them, from at most 5.5 yards: they stop, turn to you, and a comic bubble with a tail opens over their head. Click or Escape closes it, and so does walking away. Akari and Sayo say something else after you have played a match. The server checks the distance, that both are alive, and which words fit.
- **The village itself:** a night, a huge moon behind a pagoda, a red gate, two rows of houses and stalls under lines of lanterns, a stream with a red bridge, a pond, stairs up to a shrine. All its shapes are rows and are drawn by our own code. No picture, model or download was added.

### New names, numbers, keys, tables and messages

| What | Where |
|---|---|
| Message `SeekMatch {on}`, number 36, to the server | `protocol` |
| `EnterArea` also says how many positions come in a second (`sendRate`), and its `map` is the number in `maps`. `Welcome` no longer says it | `protocol` |
| Table `maps`: small_arena 1, court 2, tomoshibi 3 | `data/maps/maps.txt` |
| Table `area_kinds`: `ends`, `sight`, `sightEnds`, `sendEvery`, `most`, `oneSide`, `waitMs`. Rows `match` and `yard` | `data/server` |
| Table `areas`: `kind`, `map`, `mode`, `starts`, `perSide` | `data/server`, `data/free` |
| Tables `things` (where one stands) and `thing_pieces` (boxes, columns, balls, roofs and stairs that it is made of) | `data/maps/tomoshibi`, `data/look` |
| Messages `Talk {unit}`, number 37, to the server, and `TalkPage {tick, unit, talk}`, number 38, back. As in WoW the page carries a number and the client has the words | `protocol` |
| Table `people`: `map`, `name`, `class`, `level`, `stops` (markers of the map), `restMs`, `listenMs` | `data/free` |
| Table `talks`: `person`, `order`, `when` (`always`, `newcomer`), and `talk_texts` with the words | `data/free` |
| WoW's numbers `walkSpeed` 2.5 and `talkReach` 4 (beyond the 1.5 of a body, `CGPlayer_C::HandleOnRightClick`) | `data/baseline` |
| The widgets `talk`, the text style `talk`, and eight markers where people stand and turn | `data/ui`, `data/maps/tomoshibi` |
| `night` and `lamps` of `daylight` | `data/maps/tomoshibi` |
| `drift`: what the wind carries, 900 petals here and 420 embers in the arena, in a box of 40 yards around the camera (added on 23 December) | `data/maps/tomoshibi`, `data/maps/court` |
| The widget `seek` | `data/ui/widgets.txt` |
| The map `tomoshibi` with the markers gate, bridge, pond, stairs | `data/content_sets.txt`, `tools/approved.txt` |

### Chosen by us

- **Numbers:** 40 people, 60 s, sight 100 yards (TrinityCore, not measured in WoW) and lost at 110, the button's words and place, black instead of a loading picture.
- **The four people:** their names, what they say, where they walk, that they rest 3 or 6 s and listen for 12 s. TrinityCore lets whoever is spoken to stand for three minutes. TrinityCore also adds the reach of both bodies to the distance of a talk, and WoW's client does not. We follow the client.
- **They borrow a body and the health of one of our classes,** since we have no clothes yet. The server makes no difference between them and other friends: a healing or pulling ability works on them, and they walk back. Whoever finds no way back in three tries is put at their stop.
- **No small frames for friends in the village.** Nobody is in a team there. Names are shown up to 30 yards.
- **Everybody in the village is on the same side,** so nobody can attack there.
- **The first two who ask fight each other.** No rating, no choice of class or mode.
- **A match begins as soon as the server has taken both there,** as before. Whoever still loads stands for that long, a third of a second on this machine.
- **How the village looks:** the layout, 130 by 72 yards, the moon in the east at the end of the street, the colours, and that a lamp lights in two flat steps with a hard edge.
- **LOOK.md forbade scenery modelled in code.** The task for this night allowed it, so the rule now says it for characters only. For the user to confirm.

### Not built

- Answers to choose from when somebody speaks, a mark over whoever has something for you, and voices.
- People who avoid walls or each other. Their stops have to be in sight of each other. If something blocks them they take the next stop.
- Money, shops, clothes, missions, chat, names over buildings, sounds of the place, weather, rain or fog.
- No countdown before a match, and no waiting until both have loaded. Whoever is lost in a match stands there until somebody wins or its time is over.
- Whoever comes from a match begins in the village at one of the four places, not where they stood.
- The petals on the ground, the banners and the water do not move.
- Never tried over a real network, and with 40 people only in a test without pictures.

### The first mission, a page to say yes or no to (nothing of it is built)

From section 14, step 4, made as small as it can be. **Every name and number here is a proposal and ours.** The scene is *Naruto*'s escort to the Land of Waves.

**What one does.** Akari's lantern oil comes by cart over the old road, and two robbers wait there. You take the mission from her, alone or with a friend. You walk beside the carrier to the other end of the road. If the carrier falls the mission is lost, and you can take it again at once. At the end you are back in Tomoshibi and Akari thanks you.

| Part | How |
|---|---|
| Where | An area of its own with a map of its own, a road of about 80 yards at night with cover on both sides. A new row in `area_kinds`: it ends, it is for one party, and everybody of the party has the same side |
| Who | The carrier: a person with `stops`, who stands still while an enemy is within 15 yards. Two robbers with the computer opponent's mind (`practice_moves`), one from the left after 25 yards and one from behind after 55 |
| Goal | *Protect:* the carrier reaches the last stop alive. The server counts, and the client shows it as one line at the edge |
| Taking it | Akari's bubble gets two answers, "I will go" and "Not now". Whoever has a friend beside them asks him with the same bubble |
| Reward | Akari's words, and a small paper lantern at your belt in the village. A look, never a number |

**New for it:** tables `missions`, `mission_goals` and `talk_options`; messages to choose an answer, to offer a mission, and to show its goal; people on another side than the players; an area that ends for another reason than `elimination`. The reward is kept in memory until there is storage.

**Decided** (the user, 23 December 2026): the lantern at the belt is the reward. One may go alone, and the robbers are weaker then. A lost mission costs nothing. It is built after the user has played the classes of the night of 22 December.

## 21. Even numbers (chosen while the user was away)

On 23 December 2026, because the curse user's melee won 122 of 144 fights between computer players and the psychic caster 7. **Only numbers, no rule and no ability.** All ours. To undo it, put the first number back.

| Class | What | Before | Now |
|---|---|---|---|
| Living weapon, caster and healer | Shard | 15,000 | 18,000 |
| Living weapon, caster | Infest, each of six ticks | 11,500 | 14,500 |
| | Beam | 60,000 | 70,000 |
| Machine body, caster | Overload's second hit, on the Virus | 43,000 | 34,000 |
| | Wire, each of six ticks | 6,000 | 5,000 |
| Curse user, melee | Cut, and its Second Impact | 6,500 and 2,600 | 3,900 and 1,560, as before 40% |
| | Execute, and for each mark | 11,500 and 4,500 | 6,800 and 2,600 |
| | Cursed Blade, for each mark | 2,800 | 2,200 |
| Curse user, caster and healer | Hex | 14,000 | 10,500 |
| | Detonate, and for each mark | 15,500 and 7,500 | 13,000 and 6,200 |
| Curse user, healer | Mend | 31,000 | 22,000 |
| | Ward, each time | 8,000 | 6,000 |
| Psychic, caster | Debris | 13,000 | 17,000 |
| | Meteor, for each piece | 12,000 | 15,000 |
| | A piece comes back every | 2.5 s | 2 s |
| Psychic, support | Pulse, and what it heals | 16,500 and 15,500 | 9,500 and 9,000 |

**Wins of 144** (16 fights against each of the nine others, computer players):

| | Before | Now |
|---|---|---|
| Living weapon: melee, caster, healer | 83, 39, 17 | 103, 56, 19 |
| Machine body: melee, caster | 57, 72 | 64, 85 |
| Curse user: melee, caster, healer | 122, 86, 75 | 93, 69, 41 |
| Psychic: caster, support | 7, 108 | 36, 80 |

- **What this does not say:** how strong a class is in a person's hands. The computer presses a short list of abilities, and it is poor at Meteor, shapes and Swap.
- **Still uneven:** the living weapon's melee is first now, the psychic caster last. Its healer wins nothing alone, as it should be.
- **Still open:** a healer or support against another one never ends: 180 s without a winner. More damage does not solve that. It needs a rule, and that is the user's to decide.
- The psychic of the computer now throws a Debris at four pieces of five, not only at five.

## 22. Page: the curse user, setup and then burst (written on the night of 23 December 2026, while the user was away)

The rule of section 16 for the last fighter that did not have it: **one setup that stuns, one great blow that counts twice on whoever is held.** Before, one stacked marks and set them off every 6 s. **Built. Every name and number is ours, and the user has not seen it yet.**

### The melee: 10 keys

| Key | What | |
|---|---|---|
| 1 | **Cut** | as before: leaps 8 yards, a mark, and the blow lands once more after 0.5 s for 40% |
| 2, 10 s | **Execute** (great blow) | 0.8 s of wind-up while walking. 10,000 and 7,000 for each mark: **45,000 with five, or 90,000 on whoever is stunned or thrown.** Before: at once, every 6 s, 19,800 |
| 3, 20 s | Chain | as before: pulls the enemy to you from 8 to 25 yards |
| 4, 20 s | **Seal** (setup) | after 2 s its chains **hold whoever is still inside for 2.5 s.** Before it pulled and slowed |
| 5, 15 s | **Straw Doll** (new) | uses up a mark: 8,000, and it stops a spell being cast, up to 40 yards away, **also behind a wall** |
| 6, 7, 8, F | Guard, Decoy, Cursed Blade, Dash | as before |

**The setup:** lay the Seal where you stand together. The enemy has two seconds to run, and your Chain brings them back into it. Then five marks, held, Execute.
**The answers:** walk out of the Seal (6 yards) and stay further away than the Chain reaches, or behind something. A way out of the stun. Stop the Execute, which can be silenced. Cleanse the marks.
**Release goes,** for the melee and the caster, as it went for the other classes made again.

### Six talents for the melee

| Row | One | Or the other |
|---|---|---|
| Attack | **Black Spark:** press Cut again **exactly when its second blow lands** (within 0.4 s): 6,000 and another mark. Too early, and it is lost | **Seven to Three:** Execute finds a weak point on whoever has 30% health or less, and counts twice |
| Defence | **Small Circle** (button): 4 s in which no place on the ground touches you, as long as you stand in it | **Own Flesh:** whoever strikes your Guard also takes 6,000, up to 40 yards away |
| Movement | **Marked Step** (button), 20 s: you are at once with an enemy who has your mark, from 5 to 30 yards | **Two Chains:** Chain can be stored twice |

### The caster and the healer

**Seal** holds for the caster too, and **Detonate** is the great blow: a 1 s cast, the first half while walking, 10,000 and 7,000 for each mark, twice as much on whoever is held, every 10 s. Wreath and Seal together leave the enemy a choice: burn at the edge, or be held. Hex goes from 10,500 to 11,500.
The healer has the same Detonate and no Seal.

### Where it is from

(A: an encyclopedia. B: a magazine or fan page. C: from memory, or not found.) All looked up on 23 December 2026.

- **Black Spark:** Black Flash, *Jujutsu Kaisen*: cursed energy that lands within 0.000001 s of the blow ([CBR](https://www.cbr.com/jujutsu-kaisen-episode-19-itadori-black-flash/), **B**). Our Second Impact is Divergent Fist, whose energy lands **late**. So it is the same blow, once with bad and once with perfect timing.
- **Straw Doll:** Resonance of Nobara Kugisaki: a nail through a straw doll reaches whoever a piece of it belongs to, wherever they are ([Wikipedia](https://en.wikipedia.org/wiki/Nobara_Kugisaki), **A**). **Own Flesh:** she drives a nail into her own arm (**C**, from memory).
- **Seven to Three:** the Ratio Technique of Kento Nanami makes a weak point where seven parts meet three ([Looper](https://www.looper.com/616323/kento-nanamis-powers-from-jujutsu-kaisen-explained), **B**). That the line is a health bar is ours.
- **Small Circle:** Simple Domain, which keeps out the sure hit of another's domain ([Sportskeeda](https://sportskeeda.com/anime/what-simple-domain-jujutsu-kaisen-kusakabe-s-biggest-strength-explained), **B**).
- **Seal and Chain:** the sealing chains of the Uzumaki, *Naruto*, which held the Nine-Tails ([Narutopedia](https://naruto.fandom.com/wiki/Adamantine_Sealing_Chains), **B**).
- **Marked Step:** the Flying Thunder God, *Naruto*: at once to wherever the mark is (**C**, from memory).

### Chosen while building

- Any other ability between a Cut and its second blow loses the Black Spark. It is a rhythm and not a thing to react to: over a slow connection (100 ms each way) the button lights 0.2 s late, so whoever waits for it has 0.2 s left. Whoever presses by the beat has the whole 0.4 s. It strikes whoever is the target at that moment.
- The Straw Doll also finds somebody in smoke and through a Domain. Stealth still hides. It locks for 3 s what it stops.
- Small attacks of the curse user no longer count 1.5 times on whoever is stunned, as section 16 says for the melees.
- The Seal does not pull any more, because nothing moves a body that is held.
- **New rules:** the aura `weakPoint`, the flags `throughWalls` and `tooEarly`, and marks can be counted at the end of a cast. The rest is rows. Talents 37 to 42, spells 268 to 279.
- Computer players press the Black Spark perfectly whenever they have it. No person does. They do not know the setup with the Chain.

### Measured

Computer players, all ten classes against each other, wins of 144, before and after:

| | Curse user, melee | caster | healer |
|---|---|---|---|
| Before (section 21) | 93 | 69 | 41 |
| Now | 93 | 56 | 24 |

The others now: living weapon 111 (melee), 59 (caster), 19 (healer). Machine 75 and 90. Psychic 47 (caster) and 76 (support).
**What this does not show:** the stun of the Seal. The computer walks out of it or lays it too far away, so a person who sets it up with the Chain is stronger than these numbers say. In a test by script, Chain, four Cuts, one Black Spark, Seal and Execute took 171,000 in 7 seconds, 98,000 of it from the Execute. That is more than a third of the health, if nobody answers.
**Weak:** the healer's Detonate every 10 s wins less alone than before. That is no loss for a healer, but watch it in two against two.

**Ask:** Do you lay the Seal first and pull them back into it? Is the moment of the Black Spark fun or a chore? Do you ever keep the Straw Doll for a cast?

## 23. A match from beginning to end (built on the night of 23 December 2026, while the user was away)

A match began before the other one had loaded, ended with a small window, and needed a second person. Now it has a beginning and an end, and one person can play alone from the village.

**What WoW does:** an arena waits for a minute behind a closed gate, for everybody to load and prepare, and announces the time left. At the end a window with the result lies over the screen. It never puts computer players into an arena.

**What we do, all ours:**

- **Beginning.** The match waits until everybody has loaded, 10 s at most. Then **3, 2, 1** burst across the screen, and **FIGHT!** You see the enemy, look around and hold your keys down already. The server refuses every ability before the word.
- **End.** 0.8 s after the last blow **VICTORY** or **DEFEAT** sweeps over the whole screen (NOBODY WINS if both fall). After 3.2 s comes the window with the last ten seconds, now on torn paper like the bubbles of the village: black is what you did, red what was done to you. It came after 1 s before.
- **Alone.** Whoever has looked for a match for **15 s** and found nobody fights a computer player, of any of our classes by chance. It was called "Computer", so that nobody takes it for a person. Until there are names it is called by its spec, as offline: the server sends no name for it (25 December 2026). It plays on the server with the same mind as in a fight on one's own, sends the same commands as a person, and can do nothing else.

| New name | Where | Value |
|---|---|---|
| `loadMs`, `startMs`, `aloneMs` | `data/server/area_kinds.txt`, only the match | 10,000, 3,000, 15,000 |
| `startsInMs` | last field of the message `MatchState` | milliseconds until it begins, 0 when it does not count |
| "Computer" | name of the computer player | |

The words on the screen are in `client/online.d` and `client/ending.d`, their look in `client/banner.d`. No new option, no new message.
**After the review:** Escape opens the menu in the countdown and does not leave. One can choose a target in it. A match goes on for 30 s (`waitMs`) when nobody is left in it, so a lost line does not end a match against the computer. A talent chosen in the countdown counts from the word to fight.
**Sounds** (added later that night): a drum for each number, a double drum and a gong for the word to fight, and one sound each for victory and defeat. Made by code, `event_sounds` in `data/free`. Nobody has listened to them yet.
**Still missing:** nobody poses after a victory, and how strong the computer is cannot be chosen.

**Ask:** Is 3 s right, or do you want time to choose talents first? Is 15 s alone too long? Does the banner hide something you want to see?

## 24. Page: the machine body's caster, setup and then burst (written on the night of 23 December 2026, while the user was away)

The hacker. **Built. Every name and number is ours, and the user has not seen it yet.** It had no stun, no great blow, and its Heat never rose: 23 after twelve seconds of pressing without a pause, while System Crash asks for 75. So its ultimate was hardly ever there.

### 11 keys

| Key | What | |
|---|---|---|
| 1 | Wire | 7,500 twice a second instead of 5,000, and 25 Heat instead of 15. One can walk with it, as before |
| 2 | **Virus** (the key to everything) | 12,000 every 3 s instead of 8,300, 15 Heat instead of 10, at once |
| 3, 10 s | **Overload** (great blow) | a 1 s cast, the first half while walking. 16,000, and 34,000 more if it uses up your Virus: **50,000, or 100,000 on whoever is stunned or thrown.** Before: at once, every 8 s, 57,500 |
| 4, 20 s | **Puppet** (setup, new) | 0.8 s while walking, 25 yards. **Uses up your Virus and stuns for 2.5 s.** Without a Virus it cannot be cast |
| 5 | Glitch | as before, was on 4 |
| 7 | Oil | slows 50% instead of 40%. Its fire does 30,000 instead of 45,000 |
| 8 | System Crash (ultimate) | from 50 Heat instead of 75, as Railgun: with 50 you choose between the two. A whole setup makes about 55 |
| 6, 9, 0, F | Reboot, Flash, Field, Dash | as before |

**The setup:** Virus, Puppet, **Virus again,** Overload. The second Virus and the Overload just fit into the stun.
**The answers:** cleanse the Virus, also while Puppet is being cast: then nothing happens. Interrupt Puppet or Overload. A wall. The way out of a stun.
**Release goes,** as for the other classes made again. **Smoke** is a talent now.

### Six talents

| Row | One | Or the other |
|---|---|---|
| Attack | **Railgun** (button), 15 s: at least 50 Heat and all there is, 1.2 s while walking. 500 for each point to everybody in a line of 35 yards. The line lies still for 0.6 s before the shot | **Worm:** Overload leaves a new Virus behind |
| Defence | **Smoke** (button), as before | **Firewall:** whoever strikes your Field from up to 30 yards gets your Virus, if they do not have it yet. Also through a wall |
| Movement | **Camouflage** (button), 25 s: nobody sees you for 4 s, until you act or are hurt | **Long Wire:** Wire reaches 35 yards and slows by 50% |

### Where it is from

(A: an encyclopedia. B: a magazine or fan page. C: from memory, or not found.) Looked up on 23 December 2026.

- **Virus and Puppet:** the Puppet Master of *Ghost in the Shell*, who commits crimes through others by hacking their minds ([Wikipedia](https://en.wikipedia.org/wiki/Ghost_in_the_Shell_(manga)), **A**).
- **Firewall:** the attack barriers around a mind in the same world, which strike back at whoever breaks in ([a fan's encyclopedia](https://daddyjim.ai/zh/ghost-in-the-shell/item/Cyberbrain), **B**).
- **Camouflage:** thermoptic camouflage ([the series' wiki](https://ghostintheshell.fandom.com/wiki/Thermoptic_camouflage), **B**).
- **Railgun:** Mikoto Misaka, *A Certain Scientific Railgun* ([Wikipedia](https://en.wikipedia.org/wiki/Mikoto_Misaka), **A**).
- **Worm, Long Wire:** nothing found that is the same thing. **C.**

### Chosen while building

- **New rule:** the flag `needsWhatItSpends`, and the refusal "Your target has nothing of yours to use up". A blow on a shield may also answer with an ability of the class, not only with a spell made for it. The rest is rows. Talents 43 to 48, spells 280 to 286.
- **Whoever is hidden** is drawn as the dots of a printed screen tone, for themselves only (`veiled`, LOOK.md). It holds for every ability that hides. In a fight without a server a hidden enemy was still drawn: repaired.
- **Wins of 144 between computer players:** 75 before, 46 now, as many as the psychic caster (47). The others gain by it: the caster of the living weapon 70, the curse user's melee 102, the machine's melee 76. It loses nearly every duel against the melees of the living weapon, the machine and the curse user: computer players do not run circles in the oil, and seldom find the moment for Railgun or System Crash.

**Ask:** Is it clear that the Virus is what you spend, on the stun or on the damage? Do you have time for the second Virus? Do you ever overheat now, and is that fair? Second Engine, the lucky moment that this class shares with the melee, keeps Heat from rising for 6 s. Is it still luck, now that you want Heat?

## 25. Page: healing gets weaker in long matches (written on the night of 23 December 2026, while the user was away)

**Built. The numbers are ours, and the user has not seen it yet.** Two earlier pages left this open: with a healer on each side a match could go on for 8 minutes, and against a computer that heals a caster could not win at all.

| | WoW, from the 5.4.7 patch on | Ours |
|---|---|---|
| Name | Dampening | Dampening. A name of our own is yours to choose |
| Begins | after 5 minutes | after **90 s**. Our fights last 30 to 90 s |
| Grows | 1% every 10 s | **4% every 5 s**, so all healing is gone after 3 and a half minutes |
| On what | health that comes back, and new shields | the same, on everybody, also on yourself |
| Shown | an aura with a number | the same |

WoW's numbers: [Dampening](https://warcraft.wiki.gg/wiki/Dampening), and docs/audit/audit-13-modern.md. WoW 3.3.5a has none of it.
**How:** the table `dampening` (mode, spell, `afterMs`, `everyMs`), spell 287, and `modHealingTakenPercent`, WoW's aura 118. To take it out, delete the row in `data/classes/dampening.txt`.
**Between computers:** the curse user's caster against the living weapon's healer had 16 draws after 3 minutes, and now wins 12 of 16. Pairs without a healer are as before, since those fights are over sooner.

**It does not count against a creature** such as Narai (the user, 23 December 2026).

**Ask:** Does a long match get more exciting towards its end, or does the healer feel useless?

## 26. Page: the last five specs, setup and then burst (agreed on 23 December 2026)

**Built on 23 December 2026.** Sure Hit lasts for the 8 s of the Domain, also when you step out of it. Offered Arm, Soul Thread and Reject work only on somebody else. Shared Fate answers direct hits, not ticks. Split Off repeats the Shards you fire yourself, not the free ones of Infest.
**Numbers of ours that the page did not have:** a piece and a heart cannot be crushed in their first second, and are crushed from 1.5 yards; the Beast runs 11 yards a second and bites at 1.5 yards; Shut Out throws 10 yards at 30 yards a second.
If the blow that Shared Fate answers kills the curse user, it still strikes back, so both can fall (the user, 23 December 2026).
Between computer players (wins of 144): living weapon melee 110, caster 55, healer 24; machine melee 78, caster 45; curse melee 103, caster 71, healer 35; psychic caster 57, support 87. The living weapon's caster fell from 71, since its Beam waits for a stun.

The living weapon's caster and healer, the curse user's caster and healer, and the psychic's support get what the other five have (sections 16, 18, 22, 24): one real stun, one great blow or great heal, and three rows of two talents. **Every name and number is a proposal and ours.** What is not named stays.
**For all five:** small attacks no longer count 1.5 times on whoever is stunned. Release goes, as it went for the others.
**The rule for a healer:** a great heal needs a setup too. It counts twice on a friend who was prepared, so an enemy who sees the preparation knows whom to strike or stun.

### What changes in the buttons

| Spec | Setup | Great blow or heal | Else |
|---|---|---|---|
| **Living weapon, caster** | **Pin** 2.5 s of stun instead of 2 | **Beam** 60,000 instead of 70,000, **120,000 on whoever is stunned or thrown**, 10 s instead of 8. Only a Beam made short by five Shards fits into the Pin (1 s instead of 2) | Shard 16,000 instead of 18,000 |
| **Living weapon, healer** | **Thread** on a friend. **Pin** as the caster's | **Offered Arm** (new): costs 20% of your own health, never the last of it. 1 s cast, half of it walking, 30 yards: heals 50,000, **100,000 through your Thread**. 20 s | |
| **Curse user, caster** | Seal, as built in section 22 | Detonate, as built | |
| **Curse user, healer** | **Ward** on a friend. **Seal** as the caster's, new for it | **Mend** on whoever has your Ward uses the Ward up and heals twice: 44,000 | |
| **Psychic, support** | **Grip** as the caster's, without Throw, new for it | **Reject** (new): a friend has the health of 4 s ago again, at most 100,000 more. At once, 30 yards, 20 s. Never brings anybody back to life | |

### Talents: in each row one of two

| Spec | Attack | Defence | Movement |
|---|---|---|---|
| **Living weapon, caster** | **Split Off** (button) or Hungry Beam | Rooting Burst or Steady Armour | **Burrow** (button) or Twin Lunge |
| **Living weapon, healer** | Split Off or **Feeding Shard** | **Second Heart** (button) or Steady Armour | Burrow or Twin Lunge |
| **Curse user, caster** | **Beast** (button) or **Sure Hit** | **Shared Fate** (button) or Own Flesh | **Paper Step** (button) or **Paper Bomb** |
| **Curse user, healer** | Straw Doll (button) or **Reversed Curse** | **Soul Thread** (button) or Own Flesh | Paper Step or Paper Bomb |
| **Psychic, support** | **Slam** (button) or Throw (3 again after Grip) | Field (button) or **Shut Out** | Float or Blink (buttons) |

Bold is new. Walking Beam goes: everybody walks through the first half of a Beam now.

| New | What it does | Where it is from (A encyclopedia, B fan page or magazine, C from memory) |
|---|---|---|
| Split Off, 30 s | A piece of you stands where you are for 8 s. Each of your Shards is also fired from there, for half. Whoever treads on it crushes it | Migi leaves Shinichi's arm and fights alone, *Parasyte* (B) |
| Burrow, 25 s | You sink into the ground and come up to 12 yards further, the way you run. For that 0.8 s nothing hits you. The ground shows your way | Zetsu goes into the ground and comes up elsewhere, *Naruto* (B) |
| Feeding Shard | A Shard that hits heals the friend on your Thread for half | Ghouls heal by feeding, *Tokyo Ghoul* (C) |
| Offered Arm | above | Karin lets the wounded bite her arm, and it wears her out, *Naruto* (B) |
| Second Heart, 30 s | A heart beats on the ground for 8 s: 5,000 every second to all of your side within 8 yards. An enemy who treads on it crushes it | Kakuzu's hearts live outside his body, *Naruto* (B) |
| Beast, 20 s | Uses up a mark. A beast of shadow runs after the enemy for 6 s, a little faster than they run: 20,000 and a mark when it bites. A wall or a Dash shakes it off | Megumi's Divine Dogs, *Jujutsu Kaisen* (A). The name is on the list in DESIGN.md |
| Sure Hit | In your Domain, Hex leaves two marks and nobody can avoid your abilities | The sure hit of a domain, *Jujutsu Kaisen* (B) |
| Shared Fate, 30 s | 5 s: while you stand in your Circle, half of what an enemy with your mark does to you also happens to them | Hidan's ritual in his circle, *Naruto* (B) |
| Paper Step, 20 s | You fall apart into paper and are 12 yards further at once, the way you run | Konan's body of paper, *Naruto* (C) |
| Paper Bomb | The doll your Decoy leaves bursts after 1 s: 15,000 and a mark within 5 yards | Itachi's exploding clone, *Naruto* (B) |
| Reversed Curse | Half of what Detonate does heals the wounded of your side within 30 yards, shared | Two negatives make a healing force, Shoko in *Jujutsu Kaisen* (B) |
| Soul Thread, 25 s | 6 s: you take 40% of a friend's damage. Never your last health | On the list in DESIGN.md. Hidan's link turned round (B); ours that it protects |
| Reject | above | Orihime rejects what has happened, *Bleach* (A). Crazy Diamond brings back an earlier state, *JoJo* (A) |
| Slam, 12 s | 0.8 s cast while walking, 25 yards: 25,000, **50,000 on whoever is stunned or thrown** | Tatsumaki throws people about without touching them, *One-Punch Man* (B) |
| Shut Out | Raising the Dome throws every enemy in it out | Shinra Tensei, *Naruto* (A) |

### What it needs, and how we judge it

- **New rules in code:** a helper on the ground that fires with you, the health of the last seconds remembered, a share of damage passed to somebody else, a hunter that follows and can be shaken off, a heal that counts twice through an aura. The rest is rows, texts, movements, pictures, sounds, and computer opponents that use it.
- **Order:** the living weapon's caster, the curse user's caster, then the three healers and supports. Each with its tests and pictures.
- **Dangers:** Pin and a short Beam are 120,000 in one second, about a quarter of all health: it needs five Shards first, and everybody sees them. Reject may be too strong against one great blow: then lower the 100,000.
- **Healers cannot be judged in a duel.** They need two against two, also against computers.
- **Keep it if** the caster waits for the fifth Shard before the Pin, and a healer can say why somebody was saved.

## 27. Page: the foundation under village, missions, duels and clans (agreed on 23 December 2026)

**The user said yes to all six suggestions at the end,** and to starting with several agents. Batch 1 is built, and its review found two faults, both repaired: a login with broken letters stopped the server, and whoever jumped when a match began came back floating.

Four sessions planned one part each, against the code as it is and against what WoW and the emulators do. The details, with file and line, are in [areas](plans/areas.md), [missions](plans/missions.md), [saving](plans/saving.md) and [client](plans/client.md). **Nothing is built. This page joins them, and where they disagree it decides.** Every name and number is a proposal and ours.

### What you will notice, in this order

| Batch | What you can do afterwards | What is built underneath |
|---|---|---|
| **1. The ground** | Nothing new. The arena and the village play as before | An area ends for its own reason and not only "one side is left". Computer people and bosses run on the server. Coming back to where you stood. Large client files divided. Everything a player keeps goes through one place |
| **2. The road** | Walk out through the gate, see a map drawn in ink, choose a place, go there with a friend, come back | Areas opened for one party, parties, one way of asking somebody something, answers in the talk bubble |
| **3. The oil cart** | The first mission, alone or with up to two friends, and a paper lantern at your belt as the reward | Missions as rows: stages, goals, who comes when. Looks that are owned and worn |
| **4. The training ground** | Challenge somebody in the village and fight while others stand around and watch | A duel is a small match of its own inside the village, behind a fence of light. No rule of fighting changes |
| **5. Kept for good** | What you have is still there after the server restarts | PostgreSQL, backups |
| **6. The black book** | Hunt Narai and others like him with friends | Bosses for several players on the server |
| **7. Clans** | Found a clan with a crest, collect points against other clans in a season | |
| **8. The scroll exam,** and real accounts before strangers play | | Each has a page of its own first |

### Five decisions that carry the rest

1. **One way into and out of every place.** Village, match, mission and duel are rows of the same kind of thing, and differ only in how one comes in: login, queue, gate or challenge.
2. **A mission is rows.** The cart needs no code of its own, and neither should the tenth mission.
3. **The server counts, the client shows.** Goals, votes, time and rewards come from the server.
4. **A reward is given exactly once.** You are told about it only when it is saved. If the server dies in the middle, you either have it or can do the mission again.
5. **Watchers are never inside a fight.** WoW's emulators put them in and need exceptions everywhere.

### Where the four plans disagreed

| Subject | Decided here |
|---|---|
| Asking somebody (party, duel, trip, clan) | One pair of messages, `Question` and `Answer`, for all. No `MissionOffer`, `ClanInvite` or `Ask` of their own |
| Friends asked twice, when the mission is taken and at the gate | Asked **once, at the gate**. Whoever says yes goes, after 20 s at most. The others can follow later |
| Which mission is taken | In memory only. Saved is what was **done** |
| Goals, votes and result | `MissionState` and `MissionResult`. The reward comes in `Rewarded`, after it is saved |
| Answers that a wish was refused | One message for all, with the number of the wish and a reason |
| Looks of others | `UnitLooks` on change. On arrival they stand in `SpawnUnit` since the bodies of §44, or a stranger's body would be shown first |
| The crest | Four numbers: ground, sign and two colours |
| Leaving a duel | Not possible: the fence holds. So no "Go back" and no 10 seconds |
| Going home halfway in the first mission | No lantern, no failure, and it can be taken again at once |

### Batch 1, if you agree

1. Divide the client's full files without changing anything ([client](plans/client.md), step 1).
2. `match_modes.ends` (`lastSide`, `goals`) and `area_kinds.entry` (`login`, `queue`, `gate`, `challenge`), `restMs` ([areas](plans/areas.md) and [missions](plans/missions.md), step 1).
3. One mind for Studio and server, with bosses ([missions](plans/missions.md), step 2).
4. Travelling in one operation, back to where one stood ([areas](plans/areas.md), step 2).
5. `characters` with its records in memory, whose answers always come a step later ([saving](plans/saving.md), step 1).

Done when all tests of today pass unchanged and nobody notices a difference.

### Dangers

- **It is a lot.** Batches 1 to 3 are the way to the first mission. Everything after that can change its order.
- **Batch 1 touches the arena's opponents.** A test must show that they fight as before.
- **Weaker and stronger robbers for one or three players** are numbers that must be measured and played.
- **Watching a duel** is the largest single step. If it takes too long, it begins with names and health bars alone.
- **The server listens only on this computer** until there are real accounts (batch 8).

### Questions, each with a suggestion (all answered with yes on 23 December 2026)

1. **Is there a lie in the first mission?** Halfway Hotaru admits that the jars are not only oil, and you choose: go home, or go on to a second robber who comes from behind. *Yes. Without it, it is only an errand.* If two friends choose differently, both go home.
2. **May a party be five, as in WoW?** The cart then allows three. *Yes.*
3. **Shall the training ground lie inside Tomoshibi,** north of the street, so that everybody passes it? *Yes.*
4. **Is the lantern seen in arena matches too?** *Yes, but never on somebody who is hidden.*
5. **May the lantern, the map, the crests and the faces in the black book be drawn by code,** as the village is? *Yes, and you look at the first of each before more are made.*
6. **One character for each account to begin with?** You can change class anyway. *Yes.*

**Asked later, on their own pages:** what it takes to found a clan, season points, names that players type, the installation of PostgreSQL, a small program that plays 200 people to measure the server.

## 28. Page: stuns with a condition, out of Dota 2 (agreed on 23 December 2026)

The user approved the four ideas on 23 December 2026. **The user agreed to every name and number here on the same day. All are ours, and nothing is built yet: section 29 comes first.** All ten specs hold for about 2.5 s every 20 s and then strike twice as hard. Here two of them get a hold that depends on what somebody does.

| | Today | Then |
|---|---|---|
| **Puppet,** hacker, key 4 | uses up your Virus, stuns for 2.5 s where they stand | The same cost, cast, range and 20 s. For 2.5 s strings hold the enemy at the distance they had. They can do nothing, and **if you walk away you drag them after you,** as fast as you run. Into your oil, out from behind a pillar, away from their healer. It counts as stunned, so Overload still counts twice. A wall between you tears the strings, and so does a jump of yours of more than 8 yards |
| **Lightning Body,** hacker, talent (button), 12 s | Long Wire, for which no source in anime was found: it goes | You become lightning and fly the way you run, 30 yards a second. Press again to stop, 25 yards at most. **2 Heat for each yard,** and at 100 you overheat as always. A wall stops you. Not while rooted, stunned or holding strings |
| **Copy,** hacker, talent | Worm, for which no source was found either: it goes | When Glitch jams an ability, key 5 becomes that ability for 8 s. You can use it **once,** with its own numbers, for 20 Heat instead of its cost. What asks for growths, marks or rubble counts as if you had one. Ultimates cannot be copied |
| **Chain of Law,** curse user's caster, key 4 | Seal, which all three curse users have | At once, 30 yards, 20 s. A chain around the enemy's heart for 4 s with one law: **do not move.** Each yard hurts them for 1,500. After 8 yards the law is broken, and the chain **stuns for 2.5 s.** Whoever stands still is not hurt, and stands in your Circle, Wreath or Domain. A push by somebody else does not count, a Dash of their own does |

**Stay:** the melee and the healer of the curse user keep the Seal. Everything else stays.

**The answers:** against Puppet, cleanse the Virus, interrupt, or the way out of a stun. Against the Chain, stand still for four seconds, or cleanse it (it is magic). Against Lightning Body, a wall, or wait until they overheat.

**Where it is from** (B: a fan page or magazine, A: an encyclopedia; looked up on 23 December 2026):
- Puppet: Doflamingo's Parasite, strings that move a body against its will, *One Piece* ([wiki](https://onepiece.fandom.com/wiki/Ito_Ito_no_Mi), B). In Dota: Batrider's Flaming Lasso.
- Lightning Body: Killua's Godspeed, whose electricity runs out, *Hunter x Hunter* ([article](https://gamerant.com/hunter-x-hunter-killua-godspeed-explained/), B). In Dota: Storm Spirit's Ball Lightning.
- Copy: Kakashi's Sharingan, *Naruto* ([Wikipedia](https://en.wikipedia.org/wiki/Kakashi_Hatake), A). In Dota: Rubick's Spell Steal.
- Chain of Law: Kurapika's Judgment Chain, which punishes whoever breaks its condition, *Hunter x Hunter* ([Wikipedia](https://en.wikipedia.org/wiki/Kurapika), A). In Dota: Bloodseeker's Rupture and Ancient Apparition's Cold Feet.

**How players like the Dota originals** ([DotaCoach](https://dotacoach.gg/en/heroes), patch 7.42a, read on 23 December 2026): Rubick, who steals spells, is picked in 18% of matches, 7th of all heroes, although he wins only 48.4%. Storm Spirit is picked in 6.3%, Bloodseeker in 5.2%, Batrider in 3.8% with 45.3% wins. So Copy is the one that people love for its own sake, and dragging somebody is worth the most with friends near.

**New rules in code:** a hold that drags, a steered flight that costs power for each yard, an aura that counts the yards of its unit, and one use of somebody else's ability. The last is the hardest, since each ability must work without the class it was made for. It is built last, and dropped if it needs exceptions.
**Dangers:** dragging can be unfair at the edge of the arena or together with a friend's place on the ground. The hacker lost most duels between computer players (45 of 144), so it may get stronger. The Chain may be ignored by casters, who stand still anyway: then it only holds melees, and the yards must hurt others too.
**Keep it if** you walk somewhere on purpose while Puppet holds, and if an enemy in the Chain hesitates.

## 29. Page: rounds, vows and the first extensions (agreed on 23 December 2026)

Agreed already: the arena goes to the first who wins 2 rounds, 15 s between them (8 s at first, too little for the user when playing on 23 December 2026), the same vows on offer for both sides, keys Z, X and C, no vow if one picks none, and extensions that are written once, for missions and for matches. **The names and numbers below are new and ours, and the user agreed to them on the same day,** to be built before section 28.

### A match

1. **Before each round, also the first, three cards** lie above your bar for 15 s: **two vows, the same two for both sides,** and **one extension of your own spec.** You take one of the three, or none. The enemy sees it when the round begins.
2. A spec without extensions gets a third vow instead, until it has its own. So for a while the offers differ a little between specs.
3. What you took stays until the match ends: three at most. What nobody took can come again, what you have cannot.
4. **Each round begins fresh:** health, class power, cooldowns, 50 Strain, dampening. Talents stay, and their clock runs on, so in the second round usually all three rows are open.
5. The Late Vow counts its 30 s in each round. If both sides fall in the same step, nobody gets the round, and it is played again.

**Four changes, agreed by the user on 23 December 2026 after the first build:**

6. **2 s after the blow that ends a round** (`pauseMs`, ours) whoever fell lies there, and nobody can act or be hurt. Then come the 15 s with the cards. Not after the blow that decides the match.
7. **The same card again takes it back.** Then you take none.
8. **After 25 minutes whoever has won most rounds wins.** With as many it is a draw.
9. **Vows show only as marks above the frames,** in no list of auras. The mark has the tooltip.

### Two new vows, beside the four

| Vow | The limit | What it gives | After |
|---|---|---|---|
| **Empty Vow** | Your ultimate stays closed | You run 10% faster, and stuns, roots and slows on you last 25% shorter | Toji's Heavenly Restriction: no cursed energy, and a superhuman body for it, *Jujutsu Kaisen* ([article](https://www.themarysue.com/tojis-heavenly-restriction-in-jujutsu-kaisen-explained/), B) |
| **Unturned Vow** | Blows from behind do 20% more to you | Blows from the front do 10% less | A scar on the back is a swordsman's shame: Zoro turns round and takes the cut in the chest, *One Piece* ([article](https://otakukart.com/the-impact-of-scars-on-one-piece-characters/), B) |

### The first pair

**Rooted Vow and Unturned Vow become the Standing Vow.** No Dash. Nothing throws or pulls you. 20% more damage and healing instead of 15%, and 10% less from the front. From behind still 20% more. After Whitebeard, who died on his feet and never turned his back to run, *One Piece* ([episode 485](https://onepiece.fandom.com/wiki/Summit_War_of_Marineford), B).
Whoever has one of the two sees on the card of the other what they would become. **The answer to it:** get behind them. They cannot dash round.

### Three extensions, for the living weapon's melee

| Ability | Extension | What changes | The price | After |
|---|---|---|---|---|
| **Lunge** | **Anchor** | Without a target it pulls you to the wall or pillar in front of you, up to 25 yards | On an enemy it no longer holds them until you land | The hooks of *Attack on Titan*, which pull the soldier to the wall ([article](https://www.sportskeeda.com/anime/odm-gear-attack-titan-explained), B) |
| **Lash** | **Devour** | What it eats fills all your Growths and gives 20 Strain | No Impale without wind-up for it. If it eats nothing, it is away 5 s longer | Samehada, the sword that eats chakra, *Naruto* (from memory, to be looked up) |
| **Overgrowth** | **Half Mask** | Ready from 50 Strain, and costs 50 | 5 s and no longer: blood does not feed it, and there is no Last Bite | Ichigo's mask, which lasts 4 to 11 seconds at first, *Bleach* ([wiki](https://bleach.fandom.com/wiki/Ichigo_Kurosaki_vs._Grimmjow_Jaegerjaquez:_Rematch), B) |

**Out of section 9:** Flying Slash, Open Vein and Shed Skin are in the class already, and Severed Limb went when both melees were made again. Over the Shoulder goes: no scene for it was found.

### What it needs

- **Rules:** rounds and a break in a mode; an offer drawn from its own dice, so that a hit does not depend on it; damage by side; a pair that becomes a third; nothing throws or pulls; a closed ultimate. The four passives of the old vows stay as they are.
- **Columns:** `match_modes`: `roundsToWin`, `breakMs`, `pauseMs`. `talent_rows`: `offers`, `moment`. `talents`: `madeOf`. **Messages:** `Offer`, and the rounds won in `MatchState`.
- **Client:** three cards of torn paper, drawn by code. The vows as marks in a fixed place on each frame. Three keys that can be changed.
- **Internal names:** `empty_vow`, `unturned_vow`, `standing_vow`, `living_weapon_anchor`, `living_weapon_devour`, `living_weapon_half_mask`.
- **On missions** the same three wait as finished parts. That comes with step 2 of the plan.

### How we judge it

**Watch:** Standing Vow with Force 6 is 25% more damage. Empty Vow on whoever would lose before their ultimate anyway costs nothing. Casters stand still, so Rooted is cheap for them.
**Keep it if** you take another card because of what the enemy took. **Drop a card if** it is taken nearly always or nearly never.
**Order:** rounds with the four old vows first, and you play that. Then the new vows and the pair, then the extensions.

## 30. Page: login, character, chat and friends (direction agreed on 23 December 2026)

The user agreed to the order and to all six answers below. Each batch still gets a page of its own with every table, message and number before it is built. Details: [saving](plans/saving.md), [audit 8 §5](audit/audit-8-connection.md#5-accounts-and-login-for-ours), [audit 6](audit/audit-6-social.md).

| Part | Job | Never |
|---|---|---|
| `auth`, a program of its own | E-mail, password, sessions. Signs a ticket that works once within 60 s | Touches the game |
| `gate` | Checks the ticket, limits rates | Sees a password |
| `characters` | Saves characters, friends and ignored accounts in PostgreSQL, on a thread of its own | Lets a step wait |
| `presence`, new | Who is online and where, whispers, friends, ignore, mute | Knows positions. What is said nearby goes through the area |

| Batch | What | Done when |
|---|---|---|
| 1 | Saving (§31) | The server is killed in the middle of a save, and nothing is lost or doubled |
| 2 | `auth`, tickets, the screens for login and character. Joining by typing a name goes away | Stolen, old and used tickets are refused |
| 3 | `presence`, the windows for chat and friends, ignore, mute, report | Two whisper from different places, and nobody hears somebody they ignore |

**The six answers:** one character for each account. A friend must accept (ours, WoW does not ask). Login by e-mail. Enter opens the chat, the only new default key. `auth` is a program of its own. PostgreSQL 16, libpq and libsodium are installed for development, and the server then always needs the database.

**Before strangers play:** somebody who sends our mail, and the law on privacy.

## 31. Page: batch 1, saving (agreed on 23 December 2026)

**What WoW does:** the character is kept in a database and loaded at login. Emulators change memory first and save later, without looking whether it worked ([saving §1](plans/saving.md#1-what-is-there-and-what-is-missing)). Ours changes memory when the database has said "saved". That part is built, with records in memory.

**What changes for a player:** name, class and matches played are still there after the server was stopped. Nothing else is seen.

| New, all ours | Name |
|---|---|
| Modules | `store` (planned in ARCHITECTURE), `platform.worker` (one thread, a queue in and a queue out), `server.characters.tables` (`Records` as SQL) |
| Tables | `server_runs` (run, started_at), `schema_steps` (number, checksum, applied_at), `players` (account, development_name, created_at), `characters` (id, account, name, name_key, class, matches_played, created_at, last_seen_at), `receipts` (run, area, account, at) |
| The database itself makes sure | One account for a name, one character for an account, `name_key` once, a receipt once |
| Files | `server/schema/0001_first.sql`, and `server/schema/backup.sh` and `restore.sh`, run by hand for now |
| Settings | `local/server/database.txt` and `local/test-database.txt`: which database. Without the first the server says what is missing and stops. Without the second the tests with a database say SKIPPED |
| Row `saving` in `data/server` | `slowMs` 2,000 (a line in the log), `awayMs` 10,000 (who logs in is told that the server cannot save), `stopMs` 30,000 (so long it goes on saving at the end), `mostOpen` 1,000 (an alarm) |
| Message | `GoodbyeReason.noStorage` |
| Limits of a connection | A statement 5 s, a lock 2 s, a transaction 10 s. Lost, it is tried again after 0.25 s, doubling to 5 s |

**Not in it:** passwords, friends, looks, missions, clans, results of matches. Each table comes with what uses it. `Memory` stays for tests only. No new option on the command line.

**Tests:** the same tests run on memory and on PostgreSQL. The line is cut between any two statements, an answer is lost after the commit, a change is sent twice, a second server is started on the same database, and a store that never answers makes no step longer.

**Built on 23 December 2026.** [SERVER.md](../SERVER.md#durable-state) says how it works, [STATUS](PLAYING.md#how-to-play) how to start it. Different from this page, or chosen while building:
- PostgreSQL 16 cannot limit a whole transaction, only one in which nothing happens. The 10 s are for that.
- "Erna" and "erna" are the same account, since `name_key` is in small letters. The name stays as it was first written.
- When the server cannot save, no new match begins either ([saving](plans/saving.md#when-the-database-is-slow-or-gone)), and whoever is in memory comes back at once after a lost connection.
- `backup.sh FILE` and `restore.sh FILE NAME`: file and name are given, so there is no folder for backups yet.

**Repaired after the review of the same day.** The first build kept the limits above only while the line was well, and told most logins during an outage nothing before their client gave up.
- Three limits of our own, constants in `store`: 5 s to connect, 7 s for an answer, and each second without work a look whether the connection lives. A silent line now ends, and the test for a store that never answers uses one.
- A login is told after 5 s from its connection (the gate's `helloSeconds`), not after `awayMs`, and at once when the server is known to be unable to save.
- A server that loses the database for good says goodbye and names what has no answer, as at any other end. The line is "not known to be saved".
- [SERVER.md](../SERVER.md#durable-state) says what is not guaranteed.

## 32. Page: the curse user, "you are already dead" and "don't move" (agreed on 23 December 2026)

The user while playing: the curse user's melee "and also caster especially feels dull to play", and "it doesn't really matter what I press". Measured, it was true: somebody who pressed random buttons did 55% (melee) and 47% (caster) of what a computer player does, and Cut or Hex alone 64% and 70%.

**Three goals for every spec that deals damage,** agreed the same day: (a) random buttons at most 45% of the computer player's damage, and button 1 alone at most 35%; (b) an ordinary blow takes 3 to 5% of the enemy's health, so there are fewer blows and each is felt; (c) automatic swings at most 10%. The other five specs follow after the user has felt a difference here.

**Melee, Execute** (10 s, 0.8 s while walking): 5,000, and no more on whoever is stunned. For 4 s the enemy is **Already Dead**: each mark is a line on the body, and each Cut, Second Impact, Chain and Straw Doll that hits adds one, ten at most. Then all open at once, 8,000 each. From 1 s on the same button is **Sheathe** and opens them early. The health that will be lost is black on the bar, for both.
**Caster, Command** instead of Detonate (10 s, 1 s cast, 30 yards, needs a mark): whoever runs is told **Don't Move** (more than 3 yards within 3 s breaks it), whoever stands **Don't Act** (any ability breaks it). Broken: all marks go off doubled, 20,000 and 14,000 for each. Obeyed: nothing, and the marks stay. Pressed again it is an ordinary Detonate, 10,000 and 7,000 for each. The first half second is free, and being thrown or pulled does not count.
**Both, Caught in the Act:** Cut or Hex on whoever is casting leaves two marks. **Seven to Three:** the lines count double if they open at 30% health or less. The healer keeps Detonate.
**From:** Kenshiro, *Fist of the North Star*; the wound that opens when the sword is put away; Toge Inumaki's Cursed Speech, *Jujutsu Kaisen*. WoW's Execution Sentence also gathers first and falls later. All numbers are ours.

| Changed while building, to reach the goals | Before | Now |
|---|---|---|
| Cut | 3,900, as often as one likes | 14,000, three stored, one back every 4.5 s |
| Second Impact, Black Spark | 1,560, 6,000 | 2,000, 14,000 |
| Chain, Straw Doll | 3,300, 8,000 | 15,000, 15,000 |
| Seal at once, its chains | 3,200, 5,400 | 6,000, 15,000 |
| Hex, also the healer's | 11,500, as often as one likes | 18,000, three stored, one back every 4 s |
| Circle, Wreath at once | 3,200, 3,200 | 8,000, 8,000 |
| A mark, every 3 s | 700 | 300 |
| Automatic swings of the melee, each hand | 4,800 and 1,300 | 1,700 and 450 |

| Measured against a passive enemy, 60 s | Computer | Random buttons | Button 1 alone | Swings |
|---|---|---|---|---|
| Melee | 12,400 a second | 84% | 50% | 9% |
| Caster | 11,800 | 73% | 50% | none |

**The first goal is not reached.** An enemy who only stands there never breaks a Command, and the computer uses its lines badly: it does not save its Cuts for them. A person who does takes 220,000 in ten seconds. Every blow has its own cooldown now, so whoever presses anything at all uses most of them. Numbers alone do not solve that; a rule would, for example lines that are worth more the more there are. The user decides.
Between computers the melee wins 96 of 144 and the caster 61 (103 and 71 before), measured again when computers obeyed and the healers of §33 were built.
**Watch:** Jackpot in the Domain makes Command ready again, but its button stays Detonate until the word is gone.
**After the review:** a Black Spark and a press too early take no stored Cut; the second press needs the word on somebody; one's own leaps and steps count under Don't Move; computers stop a cast and leave their dashes alone when they are told to; a word is not shouted again when somebody comes back into sight; the black part counts Seven to Three. Lines of a caster who has died do not open, as with Living Bomb in the emulators.

**Ask:** Do you save your Cuts for the lines? Do you Sheathe early, and why? Did the enemy ever break your word? Do you read it in time when it is said to you?
**Code:** `game/verdicts.d`; aura kinds `gathers`, `noSteps` and `noUse` (the page said `forbids`, which was taken); columns `graceMs` and `asks` (instead of `mostLines` and `freeYards`, which existing columns do); the flag `onlyWeakPoint`; in the client `shout` in `spell_looks` and `doom.d`. Names beside the page's: `curse_command_now`, `curse_command_broken` and the tags `curse_lines` and `curse_banned`.

## 33. Page: three healers worth playing (agreed on 23 December 2026)

The user: healers "don't feel good", because "if you are being attacked by melee, you have no way to survive", and "healing should be fun". [Audit 29](audit/audit-29-modern-kits.md) counts what modern WoW has: about 25 buttons for a spec, and for a healer at least four answers to a melee. Its fun healers all prepare something and then get paid for it. **No new buttons. All numbers are ours.**

**Living weapon: plant, then harvest**
- **Graft** at once: 14,000, then 4,000 every 2 s for 12 s. Up to three on one person.
- **Regrow** instead of Offered Arm, also on yourself: 30,000 and 25,000 more for each Graft, which it uses up. 1 s cast while walking, 12 s cooldown, no health. (Piccolo's arm, *Dragon Ball*)
- **Cocoon** absorbs 50,000 instead of 30,000, and can be used while stunned. Broken by enemies it bursts and throws everybody within 6 yards back 10 yards. (Annie's crystal, *Attack on Titan*)
- **Thread:** half of what you heal your friend for heals you too.

**Curse user: being hit is your fuel**
- **Ward:** whoever hits its bearer gets one of your marks. The fifth roots them for 2 s.
- **Detonate** heals your side for as much as it deals. Reversed Curse, which gave half of that, turns healing beyond full health into a shield instead.
- **Return** also on yourself. (Reversed curses, *Jujutsu Kaisen*)

**Psychic: catch it, then give it back**
- **Shield** keeps what it absorbs, up to 60,000. Pressed within 0.5 s before a blow it has no cooldown.
- **Push** gives the store back: that much more damage, and the same as healing for your side. (Accelerator, *A Certain Magical Index*)
- **Reject** also on yourself, up to 60,000. (Orihime, *Bleach*)

**Goals:** played well, a healer alone against one melee has more than half of their health after 30 s. Two attackers can still kill them within 15 s. At least half of all healing comes from what was prepared.
**Names:** `living_weapon_regrow`, `living_weapon_cocoon_burst`, `curse_ward_bind`, `psychic_release`; columns `perAura` and `catchMs`.

**Built** as the page says, with these beside it: the aura kinds `sharesHealing`, `brands` and `keepsSpare`, the column `mostOnSelf`, the tags `living_weapon_graft`, `psychic_shield` and `psychic_push`, and the spell `curse_reversed_shield` (30,000 at most, 8 s: both numbers are ours, agreed on 23 December 2026). What the Shield keeps has no time limit. Push heals for all that it deals, also its own 4,300. Reject gives 100,000 at most to a friend, as before.

| Computer players, 12 fights each | Living weapon | Curse user | Psychic |
|---|---|---|---|
| Health after 30 s alone against one melee | 55 to 65% | 41 to 50% | 63 to 70% |
| Alone against two: killed within 15 s | 0 of 36 | 6 of 36 | 0 of 36 |
| Alone against two: still alive after 30 s | 23 of 36 | 8 of 36 | 13 of 36 |
| Share of the healing that comes from the payoffs | about 30% | 5 to 40% | 20 to 60% |
| Won of 144 against every spec, and draws after 3 minutes | 60, 63 | 54, 35 | 105, 31 |

The first goal is reached but for the curse user, who is just under it. **The second and the third are not:** two attackers take 20 to 45 s, and computers heal mostly with the plain spells. The psychic wins too often. The user decides about numbers after playing.

## 34. Page: batch 2, login and character (agreed on 23 December 2026)

Follows §30: login by e-mail, one character for each account, `auth` as a program of its own. Details and sources: [audit 8 §5](audit/audit-8-connection.md#5-accounts-and-login-for-ours).

**What a player sees.** Start the game: e-mail and password, "Stay logged in", "New account", "Forgot password". The first time a code comes by mail. Then a name and a class, and the village. Every later time: the character stands there, one press on "Enter". The class can be changed on that screen, as today it can be with each start.

**What WoW does.** Account name and password go to a login server, which gives a key for the realm; then the list of characters, choose, enter. A name has 2 to 12 letters, the first one large, no letter three times in a row, letters of one alphabet, and some names are reserved (TrinityCore `ObjectMgr::CheckPlayerName`, `normalizePlayerName`). The client checks the name itself before it asks (`CCharacterCreation::CreateCharacter`), and the server checks again. A deleted character is gone at once, or kept 30 days if the server wants it. CMaNGOS counts wrong passwords and can shut out an account or an address for 600 s; it answers for an unknown account exactly as for a wrong password.

| | WoW's | Ours |
|---|---|---|
| Name | 2 to 12 letters, rules as above | The same. Large and small letters are the same name |
| Password | Upper case, SHA-1 | 12 to 128 signs, small and large count. Argon2id, 64 MiB, 2 passes. The 10,000 most common ones are refused |
| Wrong password | Off, or 600 s | 5 free, then a wait that doubles from 2 s to 15 min. Nobody can lock somebody else out for good |
| Code by mail | None | 8 digits, 30 min, 5 tries. 3 mails an hour, 10 a day |
| Staying logged in | None | 24 h, or 30 days with the tick. The client keeps only a random value that can be revoked |
| Entering the game | Key in the database | A signed ticket, 60 s, works once |
| From one address | None | 20 logins a minute, 5 new accounts a day |

| New, all ours | Name |
|---|---|
| Program | `apps/auth`, on port 7401. Modules `auth` (accounts, sessions, codes, limits) and `auth.tickets` (signing and checking, the only part that the gate uses) |
| Database | `engine_auth`, apart from `engine`, so that the game can never read a password |
| Tables there | `accounts`, `passwords`, `sessions`, `mail_codes`, `failed_logins`, `audit_log` |
| Table in `engine` | `players` gets `auth_account`, and `development_name` goes |
| Messages to `auth` | `Register`, `Confirm`, `Login`, `Resume`, `Forgot`, `SetPassword`, `Logout`; back: `AuthAnswer`, `Session` |
| Messages to the gate | `CreateCharacter`, `PlayCharacter`; back: `Characters`, `CharacterAnswer` |
| Files | `local/auth/database.txt`, `local/auth/ticket.key` (its public half goes to `local/server/ticket.pub`), `local/session.txt` on the player's side, readable by its owner only |
| Rows | `data/auth/limits.txt` with the numbers above, `data/server/reserved_names.txt` |
| Client | `client.entrance`: the screens for login, code, new password and character. Drawn by code, in the style of the menus |
| Command line | `studio online` without a name and class, and `auth` without anything. **`NAME/CLASS` goes away** |

**Until there is somebody who sends mail,** `auth` writes each mail into `local/auth/mail/`, and says so when it starts. It listens on this machine only, as the server does.
**Not in it:** friends and chat (batch 3), a second factor, invitation codes, changing the e-mail, deleting a character or an account, bans. The tables allow them later.

**Tests:** a ticket with a wrong signature, too old, for another gate, used twice, from before a restart, or with any field changed is refused. The same answer in the same time for a known and an unknown account. The log of a whole login contains no password, session or ticket. The line is cut at each step of login, and one comes back. Known Argon2id values from the standard. 1,000 connections that never say anything.

**Agreed by the user with these three answers**
1. **The two test players Erna and Olaf:** their saved characters go, and each makes an account once. *Suggestion: yes. There is nothing in them but matches played.*
2. **May the class be changed on the character screen every time?** WoW does not allow it. *Suggestion: yes, as now: one character, all classes.*
3. **May a name be changed later?** *Suggestion: not yet. WoW sells it.*

## 35. Page: what lights a button up, for the curse user and the psychic (agreed on 23 December 2026)

The user, after playing: "Curse user has nothing to press against melee, can't survive does bad damage. Psychic the same", and "They need more procs like the other classes". Then: "Make sure all classes and specs get procs that do something big." The other specs follow on a page of their own.

**Measured before,** 48 fights between computers against each melee: with a melee on it the curse caster had nothing to press for 54 to 66% of the time (living weapon melee 25 to 29%), and the psychic did the least damage. Ruin was the curse user's only luck, and the psychic had none.

| Proc | Who | When | What lights up | Anime | WoW 3.3.5a |
|---|---|---|---|---|---|
| **Grudge** | Curse melee and caster | A direct hit on you: 25%, at most every 8 s | Guard, 40,000 instead of 25,000 | *Jujutsu Kaisen*: curses feed on pain and hate | Backlash 34939, the same two numbers |
| **Death Point** | Curse melee | Each Cut: 20% | Execute without a wind-up | *Tsukihime*: Shiki sees the point where a thing dies | Sudden Death 52437 |
| **Resonance** | Curse caster | Each time the marks hurt: 25% | A Hex that costs no use, strikes again for 9,000 and leaves a second mark | *Jujutsu Kaisen*: Nobara's Resonance | Nightfall 18094 |
| **Overflow** | Psychic caster | A direct hit on you: 25%, at most every 8 s | Shockwave that bursts at once (50 ms, so that it can be seen) | *Mob Psycho 100*: feelings burst out as power | Backlash 34939 |
| **Second Meteor** | Psychic caster | Each Debris: 15% | Meteor without a cast, as strong as with 3 pieces at least | *Naruto*: Madara's second meteor | Sword and Board 50227 |

Each stays lit for 8 s. All numbers but Backlash's are ours. **Chosen while building:** what is lit up comes on top of the button: it does not wait for its cooldown and does not start it, or a proc during a cooldown that has just begun would be lost. Black Spark cannot set off Death Point, because its button is not Cut. A Grudge and an ordinary Guard can hold together.

| Wins of 48, before and now | Against the living weapon's melee | Against the machine's melee | Damage a second |
|---|---|---|---|
| Curse melee | 26, **46** | 38, **48** | 13,700 to 15,700, now 18,700 to 19,700 |
| Curse caster | 4, **27** | 24, **41** | 11,600 to 13,500, now 15,800 to 17,100 |
| Psychic caster | 10, **15** | 29, **36** | 10,800 to 12,800, now 11,700 to 13,600 |

**Known:** between computers the curse melee now wins too often. Lower chances hardly change that (10% and 10%: 44 and 46). The user plays first, because a computer never misses a Black Spark. The psychic gains least; with 25% for Second Meteor it is 20 and 36.
**New keys:** `struck` and `everyMs` of a proc, `requiresAura` for a periodic one, `countsAtLeast` of a spell ([GAMEPLAY.md](../GAMEPLAY.md)). Spells 362 to 374, tags 67 and 68.

**After the review:** Sheathe stays on the button while there are lines to open, and Death Point waits behind it. Overflow throws enemies away from the psychic and never the psychic, through a hit of its own (`psychic_overflow_hit`, 398). Second Meteor is 25% now.

## 36. Page: big procs for the other seven specs (agreed on 23 December 2026)

The user: "Make sure all classes and specs get procs that do something big. It's what makes the play fun." While it was built: "Never nerf as a first solution. Always try giving the others new powers instead", and "Every class needs abilities that are heavy and obvious".

| Proc | Who | When | What lights up for 8 s | Anime | WoW 3.3.5a |
|---|---|---|---|---|---|
| **Own Will** | Living weapon melee | Slash, Crack or Grind: 15% | Impale (45,000), Reap (30,000 to all) or Bore (45,000) at once, without using Growths. Twice as much on a stunned enemy | *Parasyte*: Migi | Slam! 46916 |
| **Crystal Rain** | Living weapon caster | Shard: 15% | A free Shard that fires five of 8,000 | *Tokyo Ghoul*: Touka | Missile Barrage 44401 |
| **Rebirth** | Living weapon healer | Each tick of Graft: 10% | Regrow at once, and the Grafts stay: up to 105,000 | *Naruto*: Creation Rebirth | Glyph of Swiftmend 54824 |
| **Chambered** | Machine melee | Strike: 15% | Pile Bunker at once: 35,000, or 70,000 on a stunned enemy | *Armored Trooper VOTOMS* | Slam! 46916 |
| **Zero Day** | Machine caster | Each time the Virus hurts: 25% | Overload at once and doubled, the Virus stays: 100,000 | *Ghost in the Shell* | Nightfall 18094 |
| **Counter-hack** | Machine caster | A direct hit on you: 25%, at most every 8 s | Flash once more | *Ghost in the Shell*: attack barriers | Backlash 34939 |
| **Reversal** | Curse healer | Each time the marks hurt: 25% | Mend at once and doubled, the Ward stays: 44,000 | *Jujutsu Kaisen*: reversed curse technique | Surge of Light 33151 |
| **Full Reflection** | Psychic support | Pulse: 15% | Push with 40,000 | *A Certain Magical Index*: Accelerator | Sword and Board 50227 |

All numbers but Counter-hack's are ours. **Removed:** Frenzy and Second Engine. **Chosen while building:** Full Reflection leaves what the Shield has kept for the ordinary Push. Crystal Rain counts as Shards, so it also readies Beam. The healer has a passive of its own and does not get the rain. Every lit button has its own picture: a shake that everybody feels, cracks and debris, and for all but the two heals a black frame. Own Will leaves what other bonuses give the next Impale for the ordinary one. The last row of talents opens after 40 s, and most fights between two are over by then.

| Wins of 48 between computers, now | Against the living weapon's melee | Against the machine's melee | Damage a second |
|---|---|---|---|
| Living weapon melee | 26 | 45 | 15,700 to 17,700 |
| Living weapon caster | 18 | 36 | 13,200 to 14,900 |
| Living weapon healer | 22 | 31 | 2,500 to 2,700, fights of 131 to 150 s |
| Machine melee | 4 | 24 | 12,700 to 14,200 |
| Machine caster | 6 | 15 | 11,600 to 11,800 |
| Curse melee | 40 | 46 | 18,900 to 19,500 |
| Curse caster | 17 | 37 | 15,500 to 16,700 |
| Curse healer | 15 | 37 | 4,300 to 5,700, 64 to 88 s |
| Psychic caster | 15 | 32 | 12,400 to 13,800 |
| Psychic support | 45 | 45 | 7,400 to 8,600, 46 to 62 s |

**New key:** `insteadOf` of an `overrides` effect. Widened: `missiles` may all fly at one target, a `periodic` proc may ask for an aura that heals. Spells 375 to 398, tags 69 to 71.

## 37. Page: Awakening, vows sworn in calm, and heavier pictures (agreed on 23 December 2026)

The user, 23 December 2026: "Just add more to their kit and make them hit harder and play revolves proccing hard"; "you dont have enough time to pick your Vow and its not clear what to take [...] Maybe something thats not just in arena"; "The other classes also need the texture overlays"; "What about the high quality spell animations?" The direction was approved first, and then all names and numbers below, the same day. All numbers are ours. The scenes from anime are from memory and get looked up before building.

### A. Awakening, for every spec

- **The second lit button that you use in a round awakens you for 10 s.** Not the third, as first suggested: measured, most specs use one or two in a whole duel.
- At that moment slows and roots on you end. While it lasts all your procs come twice as often, and one ability becomes something else. Lit buttons used meanwhile do not count towards the next.
- Two marks at your health show how near you are. The enemy sees them too.

| Spec | While awakened | After |
|---|---|---|
| Living weapon, melee | **Slash** hits everybody within 8 yards for 14,000 (9,000 on one today) | Gotou, *Parasyte* |
| Living weapon, caster | **Shard** is three of 10,000 (one of 16,000) | Touka, *Tokyo Ghoul* |
| Living weapon, healer | **Graft** grows on every friend within 30 yards | Katsuyu heals a whole village, *Naruto* |
| Machine, melee | **Strike** also fires three shells of 5,000 (9,000) | *Mobile Suit Gundam* |
| Machine, caster | **Overload** has no cast and no cooldown | *Ghost in the Shell* |
| Curse user, melee | Every **Cut** is a Black Spark | The zone after a Black Flash, *Jujutsu Kaisen* |
| Curse user, caster | **Hex** strikes twice for 18,000 and leaves two marks (once) | Geto's Uzumaki, *Jujutsu Kaisen* |
| Curse user, healer | **Mend** needs no cast and leaves the Ward | Yuta heals others, *Jujutsu Kaisen* |
| Psychic, caster | **Debris** throws three pieces of 17,000 for the price of one | Mob at 100%, *Mob Psycho 100* |
| Psychic, support | **Pulse** strikes and heals everybody within 10 yards of the enemy | Accelerator, *A Certain Magical Index* |

**More procs:** Crystal Rain and Chambered 25% instead of 15%, Rebirth 20% instead of 10%, Zero Day 35% instead of 25%. Nothing gets weaker.
**The second talent row opens after 10 s and the third after 20 s,** instead of 20 and 40: most duels are over before the third.

**A is built, to be played.** Chosen while building:
- No key `steps`: a proc with `on = used` counts a lit button when it is used, and `on = full` may name the tag of what is counted. So each spec's passive says what its Awakening is.
- Awakened Overload also makes no Heat, or it would shut the machine down after five. From 50 Heat on, when Strike is Barrage, each of its five blows fires one shell.
- Each of the three awakened Shards and Debris has a chance of its own, so that a press lights up Crystal Rain and Second Meteor about as often as twice the usual chance.
- What is lit up goes before what Awakening makes of the same button. Awakened Slash also stands in for Crack and Grind, and leaps in from 12 yards, so that nobody loses reach.
- **A proc is told to everybody** (`SpellTriggered`, `CastEnd.triggered`), as WoW does with SMSG_SPELL_GO. Without that no light, missile or sound of a proc's first moment could be seen. Zones and ticks are not told.
- Awakened Pulse is a place that lasts three steps and also reaches whoever floats (`air` in `spell_zones`).
- As in WoW, each enemy that is hit has its own chance to light something up. Against three enemies awakened Slash and Pulse do that more often.
- **For the user to judge:** with the talent Worm, which puts Virus back, awakened Overload does about 50,000 at each press. A target of 450,000 that did not fight back was dead after nine.
- The scenes were looked up: a Black Flash brings the zone, 120 percent; Uzumaki makes one blow of all spirits; Katsuyu divides and lies on the whole village; Gotou is five parasites in one body; Yuta heals others; Mob lifts whole buildings. For **Pulse** only Accelerator's hold on wind and blood was found, not that he heals many at once.
- Awakened Pulse still heals the wounded of the whole side as always, and those near the enemy get 9,000 each on top.

| Wins of 48 between computers, before and now | Against the living weapon's melee | Against the machine's melee |
|---|---|---|
| Living weapon melee | 26, 28 | 45, 39 |
| Living weapon caster | 18, 20 | 36, 34 |
| Living weapon healer | 22, 27 | 31, 27 |
| Machine melee | 4, 6 | 24, 27 |
| Machine caster | 6, **14** | 15, **31** |
| Curse melee | 40, 44 | 46, 47 |
| Curse caster | 17, **31** | 37, 41 |
| Curse healer | 15, 14 | 37, 32 |
| Psychic caster | 15, **25** | 32, 30 |
| Psychic support | 45, 45 | 45, 40 |

Duels are 2 to 7 s shorter: 17 to 28 s without a healer. **Watch that.** The two healers gain nothing against one enemy.

### B. Vows, sworn in calm

- **One vow, chosen with the spirits in the window of N** (until 25 December 2026 on the character screen too), whenever you are not in a match, a mission or a fight. No time limit. It is saved with your character and counts everywhere: arena, bosses, missions. The first time you have none, and the game says so once.
- The three cards and the keys Z, X and C go. The break between rounds is 8 s instead of 15.
- The enemy sees the mark of your vow on your frame, as today.

| Vow | You give up | You get |
|---|---|---|
| **Blood** | Each lit button costs 4% of your health; it cannot kill you | Lit buttons do 40% more |
| **Standing** | Dash | 20% more damage and healing, and nothing throws or pulls you |
| **Late** | 10% damage in the first 10 s of a round or fight | 25% more after that |
| **Open** | Enemies see your cooldowns | Your cooldowns are 25% shorter |
| **Empty** | Your ultimate | You run 15% faster, and stuns, roots and slows on you last half as long |

Standing takes the place of Rooted, and Empty is new. Unturned, the pairs of vows and the choice between rounds are dropped. The three extensions on the branch `vows` wait for a page of their own.

**B is built, to be played.** Chosen while building:
- In a match a new vow is a plan for the next one. In a fight elsewhere it waits for the end of that fight.
- **Late** counts from the first blow where there are no rounds, and begins again with the next fight. The server says when it has changed (`later` in the message `Talents`), since no client knows when a fight began.
- **Blood** is paid when a lit button is used, and the 40% are on all that this button does: its healing, its shield, what its place on the ground does and what it sets off where it lands. What a mark does seconds later (the lines of Execute that open when somebody leaps) stays as it is. A button that does no such amount, like the machine's Flash, costs nothing, and neither does one that is eaten.
- **Empty** forbids what has the new tag `ultimate`: one button of each of the ten specs, whatever a talent has made of it. Its 50 are added to what Control already gives, so control lasts 47 to 53% as long. A slow without a mechanic (the machine's Wire) is not shortened, as before. It also halves silences, since stuns, roots, slows and silences share one number (`holdResist`). Its 15% are added to what the class already has.
- A computer player brings one of the five by dice. In Studio alone the vow counts after R.
- The message `Offer`, the cards, their keys and the dice for them are gone. A new column `vow` in the database, and one more field in `CharacterRow`.

### C. Pictures on both sides of the body

| Spec | What stands there | It fills with |
|---|---|---|
| Living weapon, caster | Wings of blue crystal, a feather for each growth | Growths |
| Living weapon, healer | A bud of flesh that opens leaf by leaf and flowers when full | Growths |
| Curse user, all three | Five paper charms with nails; one catches black fire for each mark, all five burn together | Marks on your target |
| Psychic, caster | Five stones that float and tremble | Pieces of rubble |
| Psychic, support | Broken mirrors that fill with light | What Shield has kept |

All drawn by code. While you are awakened, the picture of every spec doubles in size and burns in its own colour.

**Built, to be played.** For nobody but the player, like the fins and the blade.

### D. One signature ability for each of the eight thin specs

Its own body movement, camera and effect from wind-up to aftermath, made for this ability and used by no other. When it hits and what it does stay the same.

| Spec | Ability | What you see |
|---|---|---|
| Curse user, melee | **Execute** | They walk past, the blade clicks shut, and only then all lines open |
| Curse user, caster | **Command** | A giant mouth opens behind them and says the word |
| Curse user, healer | **Detonate** | Every mark tears loose and hangs in the air before it bursts |
| Psychic, caster | **Meteor** | The arm pulls the sky down and a shadow grows over the enemy |
| Psychic, support | **Push** | Everything stops for a blink, then all arrows turn round |
| Machine, caster | **Overload** | The world becomes green wire for a blink, and the enemy's outline breaks |
| Living weapon, caster | **Beam** | The chest splits open, the light is sucked in, then it fires |
| Living weapon, healer | **Regrow** | Flesh closes over the friend and bursts off again, whole |

**Built, to be played.** Each has a kind of shape in `kit_effects` that no other ability uses: `passing`, `maw`, `torn`, `sky` with `shade`, `turning`, `broken` with the art style `wire`, `split` and `cocoon`. The body has its own bend for each (`body_strains`), over a clip that nothing else on the same bar uses. **For the user to judge:** lit and awakened forms keep the pictures that they had, so an awakened Overload, a Regrow under Rebirth and a full Push do not show these. Chosen while building: the mouth of Command opens above the head, since the camera stands behind the caster; Death Point also shows the walk past, because it is the same button; the numbers appear when the blow lands, as before, and the lines of Execute after that.

### Order and new names

A first, and you play it. Then C and D together, then B.
**Names in rows:** `awakening_step`, an `awakening_` for each spec, an `_awakened_` spell for what each becomes (spells 399 to 423, tags 72 to 75), `standing_vow`, `empty_vow`, the tag `ultimate`. **New aura:** `modLitPercent`. **New value of `moment`:** `inCalm`. **New keys:** `used` of a proc, `procChance` of a modifier (WoW: SPELLMOD_CHANCE_OF_SUCCESS), the effect `triggerSpell` (WoW: 64), `marks` of a look. **New values of `sides`:** `feathers`, `bud`, `charms`, `stones`, `mirrors`. One new column for the vow of a character in the database.
**Watch:** Awakening could decide every round for whoever gets it first. If so, the other side gets a step when somebody awakens; nothing is made weaker.

## 38. Page: chat, friends and ignoring (written and built on the night of 24 December 2026, while the user was away)

Batch 3 of [§30](#30-page-login-character-chat-and-friends-direction-agreed-on-23-december-2026). The user agreed to its direction and to the six answers there, and on 23 December 2026 asked Claude to decide and build alone for a night. **Every name and number below is WoW's unless it says ours, and all of it is for the user to look through.**
Read for it: Trinity's `ChatHandler.cpp`, `SocialHandler.cpp`, `SocialMgr.cpp` and `Player::UpdateSpeakTime`; WoW's client `ChatFrame.cpp` and `ChatBubbleFrame.cpp`; `ChatFrame.lua`, `ChatFrame.xml` and `GlobalStrings.lua` in the user's own copy.

### What you can do

- **Enter** opens a line to write in, at the left above your own frame. Enter sends, Escape closes. It is the only new key. The chat can be moved like the other parts of the interface. The arrows up and down bring back the last 32 lines that you sent.
- **Say** is heard within 25 yards, **yell** within 300, by everybody, also by the enemy in a match: there is one population. A **whisper** reaches its player wherever they are, from the village into a match and back. The dead can only whisper.
- What somebody near you says also stands over their head **as a bubble in a comic**: 2 s and 0.75 s for each word (your own 1 s and 0.5 s), up to 25 yards away. A yell has jagged edges (ours).
- **Friends** (in the Escape menu, or a key of your own): who is there, where, and as what. **A friend has to accept** (ours, agreed). Until then they see that you ask, also after logging out. No removes it.
- **Ignoring** somebody counts for the whole account. You hear and read nothing of them any more, they are no longer your friend, and they cannot ask you. If they whisper to you they are told so.
- **Reporting** somebody saves the last 20 lines that the server sent you from them (ours). Nobody reads them yet.

| Written | Does |
|---|---|
| `/s`, `/say` | Say |
| `/y`, `/yell`, `/sh`, `/shout` | Yell |
| `/w`, `/whisper`, `/t`, `/tell`, `/send`, then a name | Whisper |
| `/r`, `/reply` | Whisper to whoever whispered to you last |
| `/friend`, `/friends`, then a name | Ask, or accept |
| `/removefriend`, `/remfriend` | No, or no longer |
| `/ignore`, `/unignore` | |
| `/report` (ours) | |

The line remembers whether you said or whispered last, but not a yell.

### Numbers

| What | Number | From |
|---|---|---|
| Longest line | 255 bytes | Trinity, and `letters` in ChatFrame.xml |
| Friends, ignored | 50 each. Whom you ask counts among your friends (ours). At most 50 people can wait for your answer (ours) | SocialMgr.h |
| Bubbles | 8 at once, fading for 0.25 s (both ours). A word that is wider than a line is broken between two letters | |
| Asked again | Whoever is asked over and over by the same one reads of it once in 10 minutes. 8 wishes wait for their answer, a ninth is not taken (all ours) | |
| Remembered for a report | The last 200 lines that each one heard (ours) | |
| Too much | 10 lines with a second or less between each: 10 s of silence | World.cpp |
| A line stays | 120 s, then fades for 3 s. 128 are kept | ChatFrame.xml, MessageFrameConstants.h |
| Size | 430 wide | FloatingChatFrame.lua |
| Colours | Say white, yell FF4040, whisper FF80FF, what the game says FFFF00 | ChatFrame.cpp |

### Underneath

- **`server.presence`** knows who is online and carries whispers, friends, ignoring, silence and reports. It never knows positions. Say and yell go through the area, which says who is near enough; presence then leaves out who ignores the speaker.
- **Tables** (`0004_relations.sql`): `relations` (`account`, `other`, `kind`: `asks` 1, `friend` 2, `ignores` 3), friends in both directions, and `reports` (`account`, `other`, `at`, `lines`, and `run` and `request` as the receipt, so that asking twice is one report). One wish is one transaction. A report is confirmed when it is saved.
- **Messages:** `Speak`, `Relate` and `Report` to the server; `Spoken`, `Relations`, `RelationChanged` and `SocialNotice` from it.
- **Rows:** `chat_commands` (a word and what it does), `chat_kinds` (how a line of each kind reads, and its colour), `social_texts` (what the game says to each answer) and `map_looks` (what a place is called). Commands for keys: `chat` on Enter, and `people` without a key. Colours `say`, `yell`, `whisper`; letters `chat` and `bubble`.
- What is wrong with a line is checked on the server: too long, broken letters, signs that are no letters. Commands are messages of their own and are never read from text there. A letter that our fonts do not have (they have ASCII and Latin-1) becomes a question mark.

### Left out

A limit for reports in a day, against two accounts that report each other for ever. Parties and their channel (they come with the road, §27 batch 2), channels, emotes, away and busy, notes beside friends, links, a filter for words, **silence by staff and somebody who reads reports: both are needed before strangers play.**

## 39. Page: parties, and matches together with friends (written and built on the night of 24 December 2026, while the user was away)

The part of [§27](#27-page-the-foundation-under-village-missions-duels-and-clans-agreed-on-23-december-2026) batch 2 that can be played at once: parties, one way of asking, and **arena matches with friends on your side**. The road and the map at the gate wait for the first mission, since they lead nowhere without one. The user agreed to parties of up to five there, and to 1 against 1, 2, 3 and 5 as sizes early on. **Every name and number is WoW's unless it says ours, and all of it is for the user to look through.**
Read for it: `GroupHandler.cpp` of Trinity, AzerothCore, CMaNGOS and VMaNGOS, which agree on the order of the refusals; [plans/areas.md](plans/areas.md) §3.4 and §3.5; `GlobalStrings.lua` and `PartyFrame.cpp` of the client.

### What you can do

- **Invite** somebody: `/invite` and a name, or the button beside a friend. They get a strip at the top with **Yes** and **No**, and 60 s to answer. No answer is a no. After a no nobody in the party can ask the same person again for 10 s (ours).
- **A party has up to five.** The one who invited first leads it. Only the leader invites, removes, and looks for a match.
- **At the left** stand the others of your party: name and health wherever they are, and the place when it is another one. In the same place their whole small frame, as in a match. F2 to F5 choose them.
- **Fight together:** when the leader presses the button for a match, the whole party looks for one, always on the same side: alone 1 against 1, two 2 against 2, three 3 against 3, four and five 5 against 5. **Whoever finds nobody in 15 s fights computers,** and computers fill empty places on both sides. Whoever fills every place together begins at once, before anybody who still waits for more. Everybody must be there and in no match. Anybody can press again to stop (ours).
- **The party stays** through matches and lost connections. It ends when only one is left. If the leader is away for 2 minutes, the next one leads. Whoever is away for 10 minutes is out (ours).

| Written | Does |
|---|---|
| `/p`, `/party` | Say something to the party, wherever they are. The dead can too |
| `/i`, `/inv`, `/invite`, then a name | Invite |
| `/leave` | Leave the party |
| `/u`, `/un`, `/kick`, `/uninvite`, then a name | Remove somebody |
| `/pr`, `/promote`, then a name | Let somebody else lead |

### Numbers

| What | Number | From |
|---|---|---|
| Largest party | 5 | WoW |
| Time to answer | 60 s | WoW's client, PARTY_INVITE |
| Asking again after a no | 10 s | ours |
| The leader away | 120 s | Trinity, Group.cpp |
| Out after being away | 600 s | ours |
| News of the others | once a second | ours |
| Apart at the start of a match | 2 yards beside each other | ours |

### Underneath

- **`server.parties`** knows accounts, names and who leads, and never an area, a side or a rule. **`server.queue`** holds tickets: a list of people who stay together. Each goes to the smallest arena that has room for it on one side.
- **Messages:** `PartyWish`, `AnswerQuestion` to the server; `Question`, `QuestionGone`, `PartyState`, `PartyNews`, `SeekState` from it. Refusals are `SocialNotice`. `Question` has a kind, so that trips, duels and clans can use the same two messages later.
- **Rows:** `party_rules` (one row), and three areas for the arena: `arena_two`, `arena_three`, `arena_five`.
- Nothing is saved: after a restart of the server there are no parties.

### Left out

Roles, a ready check, marks over heads, loot, raids, rating, inviting by a click on somebody in the world, and the road with its map.


## 40. Page: the old road and the oil cart (written and built on the night of 24 December 2026, while the user was away)

Batches 2 and 3 of [§27](#27-page-the-foundation-under-village-missions-duels-and-clans-agreed-on-23-december-2026): the gate, the map and the first mission. **Agreed on 23 December:** the mission comes from Akari, Hotaru pulls the cart, one to three go along, the robbers are weaker against one, the lie and the choice halfway, both go home if two choose differently, whoever falls stands up after the fight, losing costs nothing, and the prize is a paper lantern at the belt. The scene is *Naruto*'s escort to the Land of Waves. **Every name and number below is ours and for the user to look through.** Details: [plans/missions.md](plans/missions.md), [plans/areas.md](plans/areas.md) §3.3, [plans/client.md](plans/client.md) 2.1 to 2.4 and 2.10.

### What you do

1. **Speak to Akari.** Under her words lie two answers, **I will go** and **Not now**. She has something to say to both.
2. **Walk out through the red gate.** A sheet of old paper opens with the village, the road and the names. Click **The old road**. If you lead a party, the others in the village are asked and have 20 s. Whoever says yes comes along, and nobody is pulled.
3. **Speak to Hotaru.** He takes the cart and walks. He stands still while an enemy is within 15 yards, or while nobody is within 30.
4. **Ushio** comes out of the thicket on the left after 25 yards.
5. Then Hotaru tells you something. **Go on, or go home?** Everybody must want to go on. One no, or 30 s of silence, and you go home. Nothing is lost by it, and nothing won.
6. **Umaji** comes from behind after 55 yards, and he runs for Hotaru, not for you. Ushio leaves him alone as long as he sees one of you.
7. At the lamp post you have done it. The lantern hangs at your belt from then on, in the village and in the arena. **Nobody sees it on somebody who is hidden.**

The mission is lost when Hotaru falls, or when all of you lie on the ground at once. You can take it again at once, also after you have done it. **Go to the village** in the Escape menu ends it for you alone.

### Names

| What | Name | Why |
|---|---|---|
| The two robbers | Ushio (machine, melee), Umaji (curse, melee) | *Ushi* is an ox and *uma* a horse: Gozu and Mezu, the two guards of hell, from whom *Naruto*'s two brothers on that road have their names too |
| Mission, map, area | `oil_cart`, `old_road`, `old_road` | |
| Kind of area, mode | `mission`, `errand` | |
| Look | `paper_lantern`, and `oil_cart` for what Hotaru pulls | |
| Spells | `robbers_few` 426, `robbers_many` 427: passives that a robber is born with | |

### Numbers

| What | Number |
|---|---|
| The road | 80 yards, he walks 2.5 yards a second as everybody (WoW) |
| Time in all | 20 minutes |
| He stands still | enemy within 15 yards, nobody within 30 |
| The choice, the question to the party | 30 s, 20 s |
| The gate | 4 yards around it, looked at 4 times a second |
| Robbers against one, two, three | 40% less health and 30% less damage; as the class is; 40% more health |
| Hotaru recovers | a third of his health every 5 s when nobody is left to fight (vmangos) |

### Tables, messages and exceptions

- **Rules, in `game`:** `missions`, `mission_stages`, `mission_goals`, `mission_units`, `mission_sizes`. A stage is over when its goals are met; kinds of goal: `talkTo`, `reach`, `defeat`, `protect`. Another mission is rows, another kind of goal is code.
- **People and talk:** a person without a map lives nowhere and comes only with a mission. `talks` get `mission` and four more kinds of `when`: `offer`, `taken`, `done`, `told`. The general table `conditions` of the plan waits until something needs more than this.
- **Server:** `gates` (with `back`, where they stand when they return), and `gate` and `mission` on `areas`. `aim` of whoever comes: `nearest`, `ward`, `others`.
- **Client:** `mission_texts`, `goal_texts`, `paper_places`, `looks`, `look_shapes`.
- **Messages:** `AnswerTalk`, `ChoosePlace`, `LeaveArea` to the server; `PlaceList`, `MissionState`, `Rewarded`, `UnitLooks` from it. `EnterArea` says the mode, `TalkPage` the mission that is offered. `Question` gets the kinds `journey` and `onwards`, so no third way of asking.
- **Saved:** `missions_done` in `0005_missions.sql`, once for each character and mission, with the run and the area. The lantern follows from it: a table for looks comes with the first one that is not won by a mission. **The lantern is told when it is saved, never before.** That you have taken a mission is only in memory.
- **No new key, no option, no exception for a person or a class.**

### Measured

Computer players on both sides, 20 times each. They play worse than somebody who practises, and never go home at the question. **At first Hotaru fell in most of them:** Ushio went for whoever was nearest, and that was often Hotaru, who came wounded to the second fight. The two repairs are the aim `others` and that Hotaru recovers.

| Players | Won of 20 | Each fight |
|---|---|---|
| One: eight of the ten specs | 18 to 20 | 10 to 23 s; the healers 26 to 135 |
| One: machine body's melee | 14, with a third of its health left | 17 and 22 s |
| One: psychic caster | **9** | 21 and 28 s |
| Two, ten pairs | 16 to 20 | 11 to 31 s |
| Three, ten parties | 18 to 20 | 10 to 22 s |

**For the user to say:** alone as the psychic's caster it is hard. The first answer would be a new power, or a longer way for Umaji, and not a weaker class.

## 41. Page: the black book, and Narai for up to three (written and built on the night of 24 December 2026, while the user was away)

Batch 6 of [§27](#27-page-the-foundation-under-village-missions-duels-and-clans-agreed-on-23-december-2026), agreed on 23 December: "Hunt Narai and others like him with friends". It comes before the training ground, because the road and the mission of [§40](#40-page-the-old-road-and-the-oil-cart-written-and-built-on-the-night-of-24-december-2026-while-the-user-was-away) carry it almost whole. The book is *Naruto*'s [Bingo Book](https://naruto.fandom.com/wiki/Bingo_Book) (B), a list of dangerous people with a price on them. **Every new name and number is ours and for the user to look through.** How Narai fights is as in [§15](#fight-a-narai-the-boss-that-learns-built-on-22-december-2026-to-be-played) and does not change.

### What you do

1. **Speak to Genta at the shrine.** He keeps the black book, and asks whether you will go after the name on its last page.
2. **The gate:** the sheet of paper has a second road, to a place with a horned mask. Up to three go.
3. **The empty shrine:** a round court of stone in the forest, under a red moon. Nobody is there. Walk to its middle.
4. **Narai comes down among you.** He says that he has seen that blow before. From then on he fights as in the Studio: learn his ring, break it, and get out of what he lays on the ground.
5. **With friends he goes for one of you at a time,** for 12 s, and then for the next. A red eye hangs over the head of the one he is after, and everybody sees it. Whoever has it runs, the others hit.
6. **Whoever falls lies there** until the fight is over. When all lie there it is lost, and you can go again at once.
7. **The prize** is one of the teeth of his ring. It hangs at your belt, on the other side from the lantern.

### Names

| What | Name |
|---|---|
| Mission, map and area | `black_book_narai` ("The last page"), `empty_shrine` ("The empty shrine") |
| Look | `narai_tooth` |
| Whom an enemy goes for | `turns`: one of them for 12 s, then the next |
| Spells | `narai_two` 428 and `narai_three` 429: passives that he is born with against two and three |
| Message | `Attention`: whom somebody goes for whom a computer plays. The robbers of the oil cart show it too |

### Numbers

| What | Number |
|---|---|
| Who may go | one to three |
| The court | 26 yards from the middle to the wall |
| Narai comes | when everybody who lives is within 8 yards of the middle |
| He goes for one of you | 12 s |
| His health against one, two, three | 1,800,000 as in the Studio; twice as much; 2.9 times as much |
| His blows against one, two, three | as in the Studio; a quarter harder; half as hard again |

### What is built

- **Rows:** a mission, two stages, two goals, one who comes, a map, a person, four talks, a look with its shape, a place on the sheet.
- **Rules:** the aim `turns`. **Server:** creatures can be who comes, and are never among the opponents of the arena; `Attention`.
- **Client:** everybody sees his ring, not only he himself: the passives of a creature follow from its class. A red eye over whoever he is after, their name under his bar, and a mark for the wanted on the sheet.
- **No new key, no option, no exception for a person or a class.**

### Measured

Computer players against him with the numbers above, 4 times each, and 8 times alone. **They win every time and lose little,** because they step out of whatever lies on the ground in the same moment. So this measures how long it takes, and not how hard it is.

| Players | Until he falls |
|---|---|
| One, the seven specs that deal damage | 1:55 to 2:57 |
| One, healer or support | 5:27 to 8:30, and his rage begins at 5:00 |
| Two, ten pairs | 2:13 to 3:36 |
| Three, ten parties | 2:05 to 3:11 |

With the first numbers, 60% more health and nothing harder, two were done sooner than one alone.

**What a review found, and is repaired:** when the one he was after went home he began his fight anew, with a second great change and a later rage; whoever lost the line held up the meeting in the middle; a second mission put the first one back; and his turn could change in the middle of a blow, so that the eye left somebody who was then hit.

**For the user to say after playing:**

- Is he hard enough with friends, and is 12 s right?
- When two of three go home he keeps the health and the blows that three met. Should he?
- Everybody who lives has to come to the middle, also a friend who stands idle at the gate. Should there be a time after which he comes anyway?
- Akari and Genta now speak of their missions first. Their old lines about the village are only heard after a no. Should they take turns?

## 42. Page: the training ground, and duels that others watch (written and built on the night of 24 December 2026, while the user was away)

Batch 4 of [§27](#27-page-the-foundation-under-village-missions-duels-and-clans-agreed-on-23-december-2026), agreed on 23 December: "Challenge somebody in the village and fight while others stand around and watch". A duel is a small match of its own inside the village, behind a fence of light, and no rule of fighting changes. The scene is every fight in the school yard of *Naruto* and the arena of its [Chūnin Exams](https://naruto.fandom.com/wiki/Ch%C5%ABnin_Exams) (B): the others stand at the rail. The fence is a [shimenawa](https://en.wikipedia.org/wiki/Shimenawa) (C), the rope with folded paper that closes off a place at a shrine. **Every name and number is WoW's where it says so, and otherwise ours and for the user to look through.**

### What the player does

1. **Go north from the street of Tomoshibi,** along the path between the houses with the two lanterns. There is new ground with a ring in its middle.
2. **Write /duel and a name,** or only /duel with somebody as your target. They have to stand within 10 yards of you, anywhere in the village.
3. **They are asked,** as into a party: "I will fight" or "Not now". When both challenge each other it begins at once.
4. **Both stand in the ring.** Three, two, one, FIGHT!, as in a match. The picture does not go dark, since it is the same place. In the ring you see each other and nobody else.
5. **Everybody in the village can watch:** the two behind the fence, each blow, each cast and what lies on the ground. Whoever stands within 60 yards has two wide bars at the top of the screen.
6. **It ends** when one lies there. Everybody reads who has won. After 6 s both stand where they stood, whole.

### Names

| What | Name |
|---|---|
| Place, its kind, its rules | training_ring, duel, duel |
| Words in the chat | /duel, as in WoW |
| Things on the map | light_fence, ring_post, ring_floor, north_ground, north_path |
| Messages | Challenge (whom), WatchedMoves (where the two are) |

### Numbers

| What | Number |
|---|---|
| How near whom you challenge must stand | 10 yards: the range of WoW's spell Duel, 7266 |
| Countdown | 3 s, as in WoW |
| Time to answer, and before the same one can be asked again after a no | 60 s and 10 s, as for a party |
| The ring | 40 by 40 yards. The two begin 24 yards apart |
| Longest duel | 5 minutes. Then nobody has won. WoW's has no end |
| Healing grows weaker | as in the arena: from 1:30 on, 1% every 5 s |
| Rounds | none, one fight |
| Way back | 6 s after the end |
| Rings | one in each copy of the village. Who comes too late reads "Somebody fights in the ring. Watch, or wait." |

### What is different from WoW, and why

- **In WoW two fight where they stand,** and the server makes them enemies for that time. Ours is a place of its own, so that nobody else can heal, hinder or be hit, and no rule needs an exception for two who are enemies among friends.
- **WoW stops at 1 health.** Ours ends like a match. It costs nothing, since both stand where they stood afterwards.
- **There is no way out** but to lose the line. The fence holds, as agreed in §27.
- **A duel counts for nothing.** It is not among the matches that somebody has played.

### What is built

- **Map:** new ground of 56 by 56 yards where the north wall of the east side was. The fence is solid up to 18 yards (12 until section 66) and lets sight through.
- **Server:** duels (the challenge, and one ring for each copy of the village), watching (what those who look on hear). It is put together once for all of them, with only what is public. Whoever hides in the ring is hidden from everybody outside. What a player hears of others and what somebody outside hears comes out of one function, announcing.
- **Client:** /duel, the question, the two bars, and no dark screen between two places on the same map. For whoever looks on, the two are friends: they can be looked at, and nothing reaches them.
- **No new key and no option.**

**What a review and a first try with two real windows found, and is repaired:** whoever came out of hiding in the ring stayed a shadow for everybody outside. Each great blow in the ring turned the screens of the whole village black; now only whoever fights there feels it, and the others see the picture. The two bars changed places when one hid, or when only one stood near enough. Someone outside could begin to heal one of the two in vain. The camera went out through the fence, so that its paper hung in the view; now it stops there, as WoW's does at everything solid. And the first letter after Enter was lost in the chat, unless one held Shift: `/duel` became `duel`, said aloud. That had been so since the chat was built.

**Not built:** those in the ring do not see who watches, and do not hear them. People do not walk to the ring by themselves. No list of wins.

**For the user to say after playing:** Is it clear that the ring is there? Is 40 yards right? Would you rather see the others around you while you fight?

**A trial of the whole on the same night,** with the real programs, two windows and an account made before the last changes: party, duel, both missions, a match, a window killed in the middle of the boss (the player came back into the same fight), and the server killed. It found four faults, all repaired:

- The first letter after Enter was lost, so that /duel was said aloud.
- The road out west ended at a plain wall. There is a gate now, and the road goes on behind it. One still goes no farther than the marker.
- When the server went away, the game closed without a word. It says so now and offers to try again, without the password, as WoW goes back to its login screen.
- The class is chosen on the character screen, and one came there only by starting the game again. The menu of Escape has WoW's "Logout" now. **Ours:** it takes no 20 seconds, and it works in a fight, because "Exit Game" always did. A match goes on without whoever left it.

A second review found that the login screen took no key after Logout when auth was away or had forgotten the token, that sound which was turned off came back, and that Escape after a match closed the whole game instead of opening the menu. All three are repaired.

**For the user to say after playing:** Is Logout at once right, also in a fight, or should it take WoW's 20 seconds there?

## 43. One technique of your own, for six specs (agreed and built on 24 December 2026)

The user agreed to extensions for the living weapon's melee (§29), and later said: no cards under a clock, and give the *other* classes new powers. On 24 December 2026 they agreed to the five below and to the living weapon's three.
**Names and numbers are ours.** The scenes were looked up on the same day, in fan wikis and summaries.

**The rule.** The same button does something else, for good. Chosen in calm in the window of talents (N), in the row above the vow: "As it is" or the technique. It is kept with the character, for each spec by itself. In a match a new choice counts from the next one, as with the vow. The enemy sees its mark on your frame.
Each changes how you play, has a price, and can be seen from far away. None is only more damage.

| Spec | Button | Technique | What it does | The price, and the answer to it | In anime |
|---|---|---|---|---|---|
| **Psychic caster** | Meteor | **Second Star** | A second later another one falls, on the same place, as heavy as the first: after 1.7 s and 2.7 s | The circle stands a second longer before the first. Hold them there, or it hits nobody | Madara lets a second meteorite fall upon the first, *Naruto* |
| **Machine caster** | Puppet | **Puppet Strings** | The enemy is not stunned: for 2.5 s they walk where *you* walk, into your oil or against a wall. A ledge stops them, as it stops a throw | They can use what needs no legs | The Puppet Master takes over whoever has a machine in them, *Ghost in the Shell* |
| **Curse caster** | Domain | **Domain without Walls** | No closed space: 24 yards to each side, and every second something cuts everybody inside, for 8 s | One can aim in and out, and an enemy can simply walk out | Sukuna's domain has no barrier, and leaves a way out so that it can be wider, *Jujutsu Kaisen* |
| **Curse healer** | Return | **In Their Place** | Raises a friend who has *fallen*, with 40% health, after a cast of 1 s. Once in a round | You are left with a tenth of yours | Chiyo gives her life for Gaara, *Naruto* |
| **Psychic support** | Shield | **Vector** | The first ability that strikes it goes back, whole, to whoever used it | It absorbs 40% less, and a small blow wastes it | Accelerator turns round whatever comes at him, *A Certain Magical Index* |
| **Living weapon melee** | Lunge, Lash or Overgrowth | **Anchor, Devour or Half Mask** | As agreed in §29. One of the three | As in §29 | As in §29 |

**Pictures.** Second Star: a violet flash and a ring as it leaves the hand, and two stones. Puppet Strings: three green threads from hands and shoulders to the enemy for as long as it lasts. Domain without Walls: a black frame, black rays, cracks and two rings to its edge, then black and red cuts. In Their Place: pale flames during the cast, then a pillar of gold over whoever stands up. Vector: plates with a red edge, and a white and red star when the blow turns round. All out of kinds that exist.

**New in the engine:** the row `technique`; what is chosen in calm is one list for each character (`talents_kept`, schema 0006); the aura `puppet`, where the server moves the enemy in short paths as with a throw; the effect `raise` (WoW's effect 113); `sendsBack` on a counter; zones that cut every second. Rules: [GAMEPLAY](../GAMEPLAY.md#techniques-ours).
**Computers use none.** So against them only you have one, and In Their Place needs a fight with friends.

**How we see that it works.** After ten matches both sides of each button were chosen at least once, and an enemy can say which one you had.
**Drop one if** it is always or never taken. **Drop all if** nobody ever changes.

**Not agreed, for later:**

| Spec | Button | Technique | What it does | The price | In anime |
|---|---|---|---|---|---|
| Living weapon caster | Infest | Hundred Flowers | Each Shard that hits lets one flower open on the enemy. At ten all burst at once | It gives back no Shard any more. Wait it out behind a pillar | Hitsugaya's ice flowers, *Bleach* |
| Living weapon healer | Graft | Seed | Can be planted in an *enemy* too: it eats what it would have healed, and Regrow tears it out for you | A seed in an enemy is one a friend does not have | Kurama plants a seed in his opponent, *Yu Yu Hakusho* |
| Curse melee | Cursed Blade | The Blade Drinks | Every Cut flies 12 yards ahead | It costs 3% of your health for each Cut | Enma drinks from whoever holds it, *One Piece* |
| Machine melee | Launcher | Flying Fist | Goes through everybody in its way and hits them again on the way back | It drags nobody to you | The rocket fist, *Mazinger Z* |

## 44. Bodies for everybody (built on the night of 24 December 2026, while the user was away)

On 23 December 2026 the user agreed to characters modelled by our own scripts, and approved the first, the living weapon's melee. The other nine specs were still one grey mannequin in nine colours. **All of them are in `main` since 24 December 2026, at the user's word. The user has not said yes or no to each yet.**
Who they are, their numbers, colours and clothes were chosen by us. The figure type is borrowed, the person never.

| Spec | The figure type in anime | Who they are | Known from behind by |
|---|---|---|---|
| Living weapon, caster | The host of a parasite, as in *Parasyte* and *Tokyo Ghoul* | A woman. Crystal breaks out of her arm, her temple and her back, and one eye has changed | A broken wing of ice |
| Living weapon, healer | The same | A gentle, uncanny man whose flesh has flowered | Vines and blossoms on a pale robe |
| Machine body, melee | The full-body cyborg fighter, as in *Battle Angel Alita* | Steel arms, a lit core, black hair that glows at the tips like coal, a jaw of steel | Two exhausts and a lit spine |
| Machine body, caster | The net-diver, as in *Ghost in the Shell* | A woman with a slanted bob, a visor and one arm of steel | Five cables with orange plugs |
| Curse user, melee | The sorcerer in a dark uniform coat, as in *Jujutsu Kaisen* | An executioner with a sewn scar and one white lock | A talisman nailed to his coat, a straw doll |
| Curse user, caster | The same, and the onmyoji | A woman whose words must be obeyed, so her mouth is sewn shut in cloth | A skirt of talismans, a tail with paper strips |
| Curse user, healer | The old exorcist | One eye under a bandage with an eye painted on it | A pale stole with red seals, beads |
| Psychic, caster | The esper who was a test subject, as in *Akira* | A torn jacket, a broken collar, a nosebleed | 57 on his back, hair and cloth that float |
| Psychic, support | The guardian among espers | A tall woman in white and gold, the collar whole | 75, a lens in a bow, a ring behind her head |

**Changed after a look, because they came too close to a character that exists:** the machine's melee had pale spikes and a seam in the cheek, and the curse user's melee was all in black with red eyes.

**In the engine:** the recipe gives a body that takes the clips of another its joints' roles too. Far away the ink no longer covers faces ([LOOK.md](../LOOK.md)). The healer's Growths are petals now and not ice.
**Somebody who is not played can have a body of their own:** `look` in `people` and in `bodies`. The server sends the number in the message that introduces a unit. WoW does the same with its display number. For outfits of players the way is open, but nothing is chosen.

**The people of the village, the two on the old road, and Narai** have bodies too, by the same scripts:

| Who | Who they are | Known by |
|---|---|---|
| Akari | The cheerful girl who keeps the gate | A lit lantern on a pole |
| Genta | The old man of the shrine, one eye shut by a scar | A white beard, a straw hat on his back, the black book at his belt |
| Hotaru | The shy helper with the oil | Round glasses, a scarf the green of fireflies |
| Sayo | The lady of the stalls, who has seen the world | A high knot with three pins, a shawl |
| Ushio and Umaji | The ox and the horse who guard hell, Gozu and Mezu, as two masked robbers | Horns wider than his shoulders; a mane down to the sash |
| Narai, first half | An oni in the armour of everybody he learned from | A skull with three burning eyes, plates edged in bone |
| Narai, second half | What was in the armour | Pale and thin, with far too long arms and an open breast |

**Colours that shine.** At night the shadow took eyes, lit cores and lanterns with it. A colour in a body's script can carry a star now, and then no shadow falls on it. Used for lights, burning eyes, and for Narai's bone and skin, which must stand out from a dark sky.
**The body itself stays behind.** Afterimages were points along the bones. They are the real body now, in one colour, and leave as dots that shrink ([LOOK.md](../LOOK.md)).
**One computer that heals on each side at most, and never one alone.** With two on a side a match hardly ended. Each side is judged by itself, so there can still be one on both ([STATUS](STATUS.md) has the measurement). Column `heals` in `practice`. Ours.
**A crown on the frame** of whoever leads the party, as in WoW.

**For the user to say:** Yes or no to each. Which one would you play first because of how they look? Is anybody too close to somebody you know?

**Drawn effects** (the same night, branch `drawn`): beside the new bodies flames, shock waves, smoke and lightning looked like coloured glass. They are now drawn by hand's rules: a flame curls and loses scraps, a ring is thick here and thin there like a brush stroke, dust is a heap of round clouds in two tones, lightning is jagged and forks, a great blow sends teeth along the ground, rays and chains are strokes with an edge, and the flash of every hit is a star that opens. Crystals, bones, spears and shields are cut like gems, with black lines and flat faces (branch `gems`). No row was needed for it, so every ability of every spec has it at once. Two rows had a wave that never moved (Slam and Shut Out); they have a speed now. All shapes are ours. **Ask:** is it better? Does the dust ever hide something you had to see?

## 45. The living weapon's first movement and growths, approved on 21 December 2026

Moved here from ROADMAP. Later pages changed some of it.

**Built, to be played.** The user approved the direction and these numbers on 21 December 2026. They are ours, except the reach.
Ask: Does running feel right? Is Lunge good now? Do you think about growths, or do you just press? Can you see how many the other one has?
A round begins with **50 Strain**, because ultimates came too late in a duel (the user, 21 December 2026).

| What | Numbers | Drop or change it if |
|---|---|---|
| **Run faster** | 8.5 yards a second instead of 7, backwards 5.5 instead of 4.5, with a low, leaning run. Cast times stay at first | Everyone hides from every wind-up, or under delay the picture and the hit no longer agree. Then Beam takes 1.7 s instead of 2.0 |
| **Melee Lunge** | From 5 to 25 yards. The tendril needs 0.15 s to reach the enemy and holds them until you land. The flight takes as long as today, up to 0.56 s, but starts slower and ends faster. A low leap in the picture, a strike pose at the end. Still 15 s cooldown, no damage. The short hold does not count as a root for diminishing returns, and does not stop a move already under way | It makes Bind useless, or nobody can answer it |
| **Caster Lunge** | Pushes off the enemy: 15 yards back in 0.45 s, fast at first and then slower. Holds nobody | The caster always gets away |
| **Growths** (the melee's Slash, Impale and Harden have changed since: [PLANS §13](PLANS.md#13-page-the-living-weapons-melee-made-again-agreed-on-22-december-2026)) | 4, and one comes back every 4 s (melee) or 3 s (caster). A Slash that hits brings the next one 1 s closer. Start with 4 | Saving them all always wins, or the opponent cannot see how many are left |
| Free | Slash, Rend, Infest, Beam, Lunge, Dash and the ultimates | Free Slash or Infest makes every fight the same |
| Cost 1 | Bind, Lash, Shard, Burst, Pin. Cost 2: Impale, also without its wind-up | |
| **Harden** | Uses all that are left and absorbs 1,425 for each, so 5,700 with four, as today. Needs at least one | A player who has attacked can never defend |
| **On the body** | Growths: blades on the forearms, crystals on the shoulders. Strain: tendrils from the back, the glowing core in the chest. Today both crystals and tendrils show Strain | They are mixed up |
| **Strain made clear** | A bar of its own, and key 8 lights up at 100 | |
| **Reach while both run** | WoW's 8/3 yards more for melee when both run ([audit 2 §2](audit/audit-2-spells.md)) | The runner can never get away |
| **Repair first** | The order of two presses in one step, the body that runs on after a disconnect, the jump after death ([known faults](STATUS.md#known-faults)) | |

## 46. Training posts in the village (agreed and built on 24 December 2026)

Practice in Tomoshibi, whenever one likes: learn a combo, see what it does, and practise the interrupt. Anime: Team 7 trains and is tested at the three wooden posts of the [Third Training Ground](https://naruto.fandom.com/wiki/Third_Training_Ground), and Naruto is tied to one of them (*Naruto*; the scene looked up, the number three from memory).

### What WoW does

| What | WoW 3.3.5a | Read in |
|---|---|---|
| Which | Dummies in the cities, neutral, anybody may hit them | TrinityCore's world data, creatures 31144, 31146, 32541 to 32546, 32666, 32667, all with the same script |
| Do they strike back or move? | No | Script `npc_training_dummy`, `npcs_special.cpp` |
| Do they die? | No. **The emulators disagree how:** in TrinityCore and AzerothCore every damage counts as 0. In CMaNGOS some lose health and stop at the last point | The same; CMaNGOS, `acid_wotlk.sql`, 17578 and 32541 |
| When does the fight end? | 5 s after your last hit. Damage over time does not count | The same script |
| Control | Never pulled or knocked back; a few are not frightened either. Stuns and roots work | The same data, `mechanic_immune_mask` and `flags_extra` |
| A readout | None. Players use addons | |

### What the player sees

1. West of the ring is a new piece of ground with **three wooden posts**. Two only stand there. The third **chants** a slow spell again and again.
2. Hit them with everything you have. Marks, stuns, throws, lit buttons and ultimates work as in a match.
3. While a post is your target a narrow panel under its frame says what *you* did to it: **total, per second, biggest blow** and the name of that blow. It stays after the fight until your next first hit.
4. A red arrow points only at the post that is your target, and no post has the bar of a boss.
5. No player can be hurt there. All players are on one side already; only the posts are on another.

### Names

| What | Name |
|---|---|
| The posts, as one reads them | Wooden Post, Wooden Post, Chanting Post |
| In the rows of `people` | `left_post`, `right_post`, `chanting_post` |
| New column there | `foe`: stands on the other side |
| Class for the computer only, and its look | `training_post` |
| Its spell | `post_chant`, **Chant** |
| Its own nature, a passive that keeps it standing | `training_post`, the name of its class. Added while building |
| Things on the map | `post_ground`, `wooden_post` |
| Module of the panel | `client.practice` |

### Numbers

| What | Number | From |
|---|---|---|
| The fight ends after your last hit | 5 s | WoW |
| Health | 450,000, as a melee of the machine body | ours |
| Chant | 2.5 s of cast, a new one every 6 s, does nothing. An interrupt locks it like any spell | ours |
| Ground | 40 by 40 yards, the posts 8 yards apart at its far end, so that 30 yards of range fit | ours |

### Different from WoW, and why

- **They lose health.** You see how much of a player your combo is worth, and whatever depends on low health works. When nothing is left, or 5 s after the last hit, the post is whole again. It never dies.
- **They can be thrown and pulled.** The setups of the psychic and the machine body begin with that. Back in its place after the same 5 s.
- **A readout in the game,** since nobody has addons yet.

### Not in it

- The talents that open during a match stay closed, as everywhere in the village. Technique and vow count.
- A post that strikes, for shields and counters, and a hurt one for healers. Both can follow as rows if these three are liked.
- No new key, no option, no message to the server except those that exist.

**With several players at one post** it is whole, and back in its place, 5 s after the last blow of any of them.

**Found while building:** the chanting one needs no class of its own: `restMs` of a person, which said how long they stand at a stop, says for a foe how often it uses its spell. The Straw Doll of the curse user needs a mark on the post before it interrupts, as everywhere. And online the frames never showed which way out, shield or setup an enemy had used; that worked only alone, and is repaired.

**What could go wrong:** many people beside each other, each with large effects. As at the ring, black frames and shaking are only for whoever does it.
**Drop it if** nobody goes there twice.

## 47. Burst windows on a long cooldown, and less waiting (agreed on 24 December 2026)

The user, 24 December 2026: as in WoW, a burst that is set up properly nearly kills, but has a long cooldown. A fight is about trading cooldowns until the enemy has no defence left and you have your burst. Whoever opens a window is controlled until it has passed. And there was too much waiting. **Every number is ours.**

| | Before | Now |
|---|---|---|
| Strike, Slash and what they turn into | a use every 3 s | every 2 s |
| Cut and what it turns into | 4.5 s | 2.5 s |
| Hex, also the healer's | 4 s | 3 s |
| Overdrive | 45 s, no extra damage | 60 s, 50% more damage |
| Overgrowth | no cooldown, 30% more damage | 60 s, 50%. **Last Bite** does not wait for it. With **Half Mask** 30 s (agreed the same day) |
| Cursed Blade | no cooldown, 10% | 60 s, 50% |
| System Crash | 45 s | 60 s |
| Open Core, Domain, Collapse, with every form of them | no cooldown | 60 s |

**Stay:** the way out of a stun every 40 s, shields every 20 to 30 s. A window goes on running while its owner is stunned, so control answers it.

**Measured** on a target that never defends itself, 90 s, four seeds, by a simple computer player, with everything above in place. Share of 450,000 health in the best 8 s, and time with nothing to press:

| | Best 8 s | Nothing to press |
|---|---|---|
| Machine, melee | 61% → 99% | 28% → 19% |
| Curse user, melee, lines opened when there are ten | 87% now, 41% before was measured without waiting for ten | 52% → 34% |
| Living weapon, melee, Last Bite saved for the end | 61% → 92% | 24% → 7% |
| Curse user, caster | 76% → 80% | 32% → 23% |
| Living weapon, caster | 89% → 81% | 14% → 18% |
| Psychic, caster | 82% → 77% | 14% → 16% |
| Machine, caster | 85% → 85% | 10% → 13% |

**Left:** The curse user's melee still waits a third of the time, and healers and the support need a page.
**Good to know:** the Open Vow takes a quarter off every cooldown, so its ultimates come every 45 s. A Glitch on Overgrowth no longer locks Last Bite, which has a cooldown of its own now.
**Computers:** they open Overdrive as a burst and not only when hurt, and no longer end Overgrowth with Last Bite as soon as they can: they leave Last Bite out.
**Keep it if** you hold your burst until the enemy's way out is gone. **Change it if** whoever opens first always wins.

## 48. Page: Hundred Cuts, and a Chain that works close by (agreed on 24 December 2026)

For the curse user's melee, who had nothing to press a third of the time. **Every number is ours.**

- **Hundred Cuts:** for the 4 s after Execute the button of Cut strikes every 0.5 s for 6,000, and takes no stored use. Each leaves a mark and a line. The aim is ten lines before they open, 8,000 each. Sheathe ends it. Whoever stands beside the one who is already dead can be struck too, and gets marks but no lines.
- **Chain:** 0 to 25 yards instead of 8 to 25. Close by it is a blow of 15,000 with a mark and a line, or it is kept for when they run.
- **The answers:** leave melee range, a stun, a way out.
- **From:** the Hundred Crack Fist of Kenshiro, *Fist of the North Star* ([wiki](https://hokuto.fandom.com/wiki/Hokuto_Hyakuretsu_Ken), B), whose "you are already dead" Execute is.
- **Computers** use Hundred Cuts, and keep the Chain for whoever is far away.

| Measured as in section 47, lines opened when there are ten | Before | Now |
|---|---|---|
| Nothing to press | 34% | 6% |
| Best 8 s, share of 450,000 health | 87% | 95% |
| To kill whoever never defends themselves | 17 s | 16 s |

**The shortest global cooldown** (0.7 s, ours) holds for what haste makes shorter, and no longer for a spell whose own row is shorter, as in TrinityCore (`Spell::TriggerGlobalCooldown`).
**Change it if** it feels like mashing: then fewer and heavier.

## 49. The main button never goes dead (agreed on 24 December 2026)

No new button. When the main attack cannot be paid for, because no stored use is left or too little of its power, **the same button is a quick lighter one** until the main attack is back. **Every number is ours.**

| Spec | Main attack | Meanwhile | From |
|---|---|---|---|
| Living weapon, melee | Slash, 9,000 | **Elbow Blade:** a blade shoots out of the elbow, 5,000 | Guyver, *Bio Booster Armor Guyver* |
| Machine, melee | Strike, 9,000 | **Piston Jab:** a short punch, 5,000 and 6 Heat | Genos, *One Punch Man* |
| Living weapon, caster | Shard, 16,000 | **Splinter:** small crystals, 8,000, no Growth | the crystal shards in *Tokyo Ghoul* |
| Curse user, caster | Hex, 18,000 | **Nail:** 8,000, no mark | Nobara, *Jujutsu Kaisen* |
| Psychic, caster | Debris, 17,000 | **Pebble:** a flicked stone, 8,000, no rubble | Tatsumaki, *One Punch Man* |

- All can be used while moving, at once, with a global cooldown of 1 s (melee) or 1.2 s (casters), and the range, school and defence of the main attack.
- **As a whip,** Elbow Blade reaches the 15 yards of Crack and does not leap (`living_weapon_elbow_lash`, added after the review, agreed with the user on 24 December 2026). As a drill it leaps from 8 yards as with blades. Awakened it leaps from 12 yards in every shape, as Awakened Slash does: a quick form that leaps does so from as far as the button it stands in for.
- **Each one that lands brings the ultimate 1 s closer,** also when it kills. One that is sent back brings nobody's closer. Last Bite, which has a cooldown of its own, comes no closer.
- **Piston Jab counts as a Strike** (agreed on 24 December 2026, after the review): one in four lights up Pile Bunker, it counts to the third hit that goes off like a shell, and awakened it fires the three shells. It keeps 5,000 and 6 Heat, and neither spends nor gives back a use.
- What is lit up and costs nothing wins over it. Overheating is not "empty".
- **Healers keep their buttons** as they were. They get a page of their own.
- **Rend's button** shows how long your wound on your target still bleeds: a red line that runs out at the foot of its picture, and the seconds.
- **Computers** use it when nothing else can be done.

Measured on a target that never defends itself, 300 s, four seeds, by a simple computer player that presses the main button last:

| | Nothing to press | Best 8 s, share of 450,000 health | Damage a second | Between two ultimates |
|---|---|---|---|---|
| Living weapon, melee | 9% → 0% | 104% → 99% | 24,700 → 25,600 | 60 → 54 s |
| Living weapon, caster | 19% → 0% | 106% → 97% | 26,800 → 29,300 | 64 → 55 s |
| Machine, melee | 19% → 11% | 109% → 99% | 24,400 → 26,200 | 66 → 55 s |
| Curse user, caster | 26% → 0% | 89% → 91% | 21,000 → 22,600 | 62 → 50 s |
| Psychic, caster | 16% → 0% | 83% → 82% | 21,500 → 22,300 | 63 → 53 s |

**The marks of the curse user's melee are heavy** (agreed on 24 December 2026, with the main buttons but a change of its own). Each slows the enemy by 8%, five by 40%. From Wabisuke in *Bleach*, the sword that doubles the weight of what it strikes. The numbers are ours, not tested. Marks of the caster and the healer do not slow, and there is no new button.
- The strongest slow counts, as in WoW. Marks that are used up or dispelled take their weight along.
- **Whoever ends slows** (Shed Skin, Reboot, Awakening) loses the weight and keeps the marks with their damage. The next mark brings all of it back.
- *How WoW does it:* TrinityCore 3.3.5 and AzerothCore take the whole aura away (`RemoveMovementImpairingAuras`, which calls `RemoveAurasWithMechanic`). An old MaNGOS branch (mangosR2) takes only the effect with that mechanic (`RemoveAurasAtMechanicImmunity`). We do as the first two, and differ only for an aura that is also a mark.
- *Measured,* 24 fights each, computer against computer, without and with the weight. A computer escapes a slow only from 30% on (ours), so from four marks, and only while it is not already where it wants to be:

| Against | Its mean slow | Curse user within 5 yards | Its damage a second | Five marks at a time |
|---|---|---|---|---|
| Machine, melee | 4 → 29% | 92 → 92% | 29,200 → 29,300 | 3.4 s, longest 13 |
| Living weapon, melee | 0 → 27% | 87 → 89% | 34,700 → 34,800 | 2.5 s, longest 14 |
| Living weapon, caster | 0 → 25% | 49 → 68% | 25,000 → 27,300 | 2.3 s, longest 10 |
| Somebody who only runs in a circle | 0 → 28% | 94 → 99% | 31,100 → 32,000 | 3.3 s, longest 10 |

**Good to know:** from 50 Heat on the machine's button is Barrage, which takes two uses, so with one use left it is a Piston Jab and not a Strike. Its Heat goes on rising meanwhile, and what is left of its waiting is its own shutdown. Before the Jab counted as a Strike, the machine did 23,100.
**Change it if** you no longer look at your stored uses, or if the machine overheats without your having wanted it.

## 50. Missions, people and objects that work together (agreed on 24 December 2026)

One system for talk, missions and things to use. The plans behind it are three; where they overlapped this page decides. **Every new number is ours.** Ours beside WoW's: a quest menu there is asked for and shown the same way (`GossipInfo.cpp` of the client), and is checked again by the server.

### The shared columns

| Table | Columns | Meaning |
|---|---|---|
| `conditions` (new) | `test`, `mission`, `least`, `not` | One test. `missionDone`: won so often. `missionTaken`. `played`: matches since they came. `partySize`. `titleWorn`: 1 for any title, 2 for one in gold. `least` is 1 if nothing is said. A row that has conditions names up to four, and all must hold. "Or" is a second row |
| `talks` | `person` **or** `object`, `order`, `conditions` | The lowest `order` that fits is said. Without an `order` it is said only where another row names it: an answer, a stage, a remark, a scene. `when` and `mission` are gone |
| `talk_options` (new) | `talks`, `order`, `conditions`, `does`, `next`, `mission` | An answer under one or more talks, at most four at once. `does`: `close`, `say` (the talk `next`), `take` (the mission, and then `next`). A `take` is there only while the mission may be taken |
| `option_texts` (new) | `option`, `text` | Its words, on the client |
| `missions` | + `after` | Missions that must be done first, all of them. Whoever comes along with a friend needs none |
| `mission_goals` | + `object`; kind + `use` | Somebody of the side has used the object. It counts for all |
| `goal_texts` | + `lost` | Why it failed |
| `objects` (new) | `map`, `place`, `name`, `restThing`, `usedThing`, `spell`, `backMs`, `notYet` | Something one can use. With talks it shows a page. With a `spell` that is cast first. `backMs` 0: it stays used. `notYet`: what the client says while its mission does not ask for it |
| `object_papers` (new) | `object`, `mission`, `thing`, `leads` | A paper on an object, on the client: gone once the mission is taken. With `leads` the other way round: many of `thing` float to it once the mission is taken |
| `way_points` (new) | `object`, `position` | The points of the way along which they float there, in order |
| `mission_texts` | + `begins` | Where the mission begins: the last line under the names of what is taken |
| `remarks` (new) | `person`, `when`, `within`, `talk`, `conditions`, `stops` | What somebody says unasked. `stops`: they stand still and turn round as if spoken to. `when` is only `near` so far: within so many yards, and they can see you |

**The fence:** no counters, chance, jumps or nested lists. A column that the kind does not use is an error when the rows are loaded.
**Not built yet:** the goals `carry` and `hold`, `way`, `noticeWithin` and `helpWithin`, `scenes`, the striking doll, The box that knocks.
**Left for later:** `blocks`, `side`, `object_acts`, `mission_objects` (doors and chains), `person_stops` with poses (no such movements yet).

### Names and numbers

| What | Number |
|---|---|
| Reach of an object | 5.56 yards, WoW's (`CGGameObject_C`) |
| Opening | WoW's spell 3365: 1 s, broken by moving and by a blow. Key `opening_cast`, effect `openObject` (WoW's 33) |
| A finished goal keeps its stroke | 1.5 s |
| A villager who walks listens at most | 30 s, and is then free for 10 s |
| Words of missions and remarks stay | as WoW's bubbles, but 8 s at most |
| Words beside a great opponent | at 0.6 of its height, never higher than 100 under the top |
| Light of the lit lantern | 10 yards, twice the stone lantern's |
| Remarks for one player | 20 s between two, 5 minutes before the same one |
| Within how many yards they speak up | Akari 9, Sayo 8, Hotaru and Genta 7 |

- **Objects:** `notice_board` and `signpost` where one arrives in Tomoshibi, `dark_lantern` at the end of the old road.
- **The oil cart** has an eighth stage: light the lantern across from the last post. One second, and one friend does it for all. Only in that stage: before it, "First the cart has to get here". The danger while it is lit is **open**: no enemy has been agreed. It bears its name, and the blue flame while a goal asks for it. Lit it is the thing `lit_lantern`.
- **`opening_cast`** was approved by the user on 24 December 2026, late in the evening: WoW's own spell 3365 for using objects, no ability on the bar.
- **Papers:** `oil_paper` and `black_paper` on the board. A paper that was taken is gone, and only the nails are left.
- **Titles** (added on 24 December): everybody in the village greets a title worn, and stops and turns round for one in gold. `{title}` in a talk text is its words. Conditions `titled` and `golden`, talks `akari_title`, `sayo_title`, `hotaru_title`, `genta_title`. Which title somebody wears comes from the deeds and is not connected yet.
- **Talks:** `board_papers`, `board_empty`, `board_road`, `sign_ways`, `cart_light`; unasked `akari_gate`, `sayo_calls`, `hotaru_bridge`, `genta_steps`. **Answers:** `board_oil`, `board_book`, `board_leave`.

### Messages 74 to 79, in `protocol/world.d`

| Name | Way | What |
|---|---|---|
| `ChooseOption` | up | An answer: whose page, which talk, which option. Takes the place of `AnswerTalk` |
| `UseObject` | up | Which one, and the client's number for it. The server checks life, distance, sight and state again, begins the cast, and answers with `CastResult` |
| `PersonActs` | down | Somebody says something unasked. It goes into the small bubble |
| `MissionBook` | down | What is taken, and how often each was won |
| `Marks` | down | Who has a mission for you, and whether it is new |
| `ObjectState` | down | What lies in this area, whether it is used, and whether it is closed |

`TalkPage` names the answers to show, and an object if one speaks. `MissionState` says why a mission was lost.

### The way there, and what confused a new player (25 December 2026, ours, for the user to look through)

- **The blue lanterns.** Whoever has taken a mission sees pale blue paper lanterns (`way_lantern`) float one behind the other from the shrine down the stairs, over the bridge and under both torii, and rise into the sky before the gate: 5 yards apart, 2.5 yards a second, 0.77 yards high. The way is the rows of `way_points`. Nobody else sees them, and nothing else in the village is blue like that. The object they lead to, `gate_lanterns`, has no shape and cannot be used. Akari and Genta name them, and the strip says "Go through the gate". `lanterns.d` measures from the start, Akari, the bridge, the square, the stairs and Genta, with the camera of the login and in both sizes, that at least three are seen at every moment.
- **The strip** has the mission first and what to do last. One's own effects stand under it for as long as it is there, otherwise where WoW has them.
- **The menu** closes when a window opens. Character and Bags are in it, keys stand at the right, and all rows are 184 by 26.
- **"Go to the village"** is the menu's way back. `/home` still leads to one's own world, where the strip says "Press the button with the hammer" until something stands there.
- The last blow in the recap is at 0.0 s, without a minus.

### What one has to do, and where (agreed on 25 December 2026)

**WoW 3.3.5a** ([audit 4, section 9](audit/audit-4-creatures.md)): the client writes a goal as a thing and a count, "name: 0/8", or as the sentence of the quest for an "event". The tracker lists up to 25 quests in the corner, and its ground is clear unless one changes it (`watchFrameBaseAlpha` 0). Marks are on the map and the minimap only, with an arrow at its edge. Nothing stands in the world, and nothing is announced large. **So all of this is ours,** and so is every number.

- **The blue flame** floats over what one has to go to, in the three blues of `way_lantern`, and is seen through walls. It follows from the row of the goal: `talkTo` the person, `reach` the person or else the marker of the map, `use` the object, and in the village what the lanterns lead to (`object_papers` with `leads`). A new mission has it without a line of code. `defeat` has the red arrow of every enemy instead, and `protect` the frame on the left. 0.055 of the window high, 0.05 from 11 yards on. Over a place it is 2.5 yards up; over somebody it stands above the name and the bubble, and is drawn over the bubbles of others.
- **Outside the picture** a blue arrow stands on the ring of the red and the white ones, 0.030 of the window, with the yards. In the village the yards are those of the way on foot, and the flame stands at the lantern farthest along it that one can **walk** to in a straight line, without a drop, a step over 0.5 yards or a wall; without such a lantern, at the farthest point of the shortest way. Points over 5 yards up do not count. The ways are looked for from the goal outwards, a yard at a time and 60 points in a picture (`footways.d`). Ground with a wall or a drop beside it counts as three times as long, so the way keeps to the middle of the street. What it says stays until one is 3 yards from it, can no longer walk to it for 0.4 s, or something 10 yards further on has been there for 1.2 s: a hand turns slower than a flame jumps.
- **Out of the stream** four slopes lead, two at its ends and two 8 yards from the bridge, and in its bed the flame stands on them.
- **Announced once:** letters 34 units high at most, the line 900 units or 0.6 of the window wide at most, at 0.215 of its height, 2 s. Then it flies to the corner in 0.35 s. What must hold stands small under the first. It waits while somebody speaks in the mission, or in the village whoever gave it, a window with words or a question is open, or one fights, and a fight or a question that comes sends it to the corner at once. It stands under the flame, or over it, where the two would meet. What one had taken before one came to the village is not announced (3 s).
- **The corner** has a dark ground, 0.86 black, also in one's own world.
- **Find a match** is 176 by 28 instead of 330 by 52 for whoever has taken a mission, with one line. On a mission it is not there at all, as before.
- **No further for 30 s:** the flame flares up for 1.2 s, to 1.9 times its height, and the line in the corner lights up blue for 0.7 s, once, and again after the next 30 s. Two yards nearer than ever before, a new goal, a fight, a talk, a cart that rolls, a match and one's own world begin the 30 s anew.
- **Words:** each goal says what to do. "Go through the gate", "Speak to Hotaru by the cart", "Escort Hotaru's cart to the bend", the ford and the lamp post, "Light the lantern by the last post", "Protect Hotaru".
- **Escort is the right word:** the cart stands while nobody is within 30 yards or an enemy is within 15 (`mission.d`), and `guided.d` plays it.

## 51. Page: real matches between people (agreed on 24 December 2026)

A match for a rating is separate from one for practice and open to people alone, with one rating for each person and size. Both servers stay on 127.0.0.1.

- **Choosing:** the button at the top opens a sheet: 1, 2, 3 or 5 on a side, for **Practice** or **Rated**, with your own rating beside it. **1 against 1 is for practice only** (the user, 24 December 2026): the sheet says "Rated is for teams" there, and the server answers "There is no match of that size." to whoever asks anyway. In practice computers still take empty seats after 15 s. Rated has no computers, however long it takes.
- **What you look for** stands on the button: "Seeking", "2 against 2, Rated", and how many of your party come along.
- **Your match is ready:** whoever was found a match with others is asked, and has 60 s, as in TrinityCore. The button then says "3 of 4 have entered". When it falls through, one line in the chat says so, and whether you still look. After a no, a lost line or silence they and those with them look no more. The others keep their place. Alone against computers nobody is asked.
- **Who meets whom:** at first at most 150 apart, 10 more for each second that the oldest has waited, and anybody after 60 s. This holds for each party and also for the averages of the two sides. Of all sides that fit it takes the most even ones. It looks when somebody comes or goes, and else twice a second (ours).
- **The rating:** Glicko. Everybody begins at 1500 with a deviation of 350. Two new ones: the winner has 1662, the loser 1338. Two who have played much: about 15 up or down. In a team each is compared with the average of the other side (ours). A draw, or a match that everybody left for 30 s, changes nothing, and after a draw the line says 1500 to 1500. Whoever leaves gets the result of their side.
- **A lost line:** the game comes back by itself as the same class, with tries at 0, 1, 2, 4, 8 and 15 s (ours), and gives up after 30 s. It says that it tries, and a button stops it. A line that breaks again within 30 s (ours) gets only the tries that are left. Not when somebody else logged in, the server closes or says no, or you log out.
- **Old game data:** whoever has other rules than the server is told that the game is too old and does not come in. It compares the rule tables, not the maps.
- **The server alone decides** sides, winner and rating. The game sends only size, rated or not, and yes or no.

| What | New |
|---|---|
| Tables of rows | `rating_rules` (start 1500, startDeviation 350, leastDeviation 75, window 150, widenPerSecond 10, anyAfterMs 60000) |
| Columns in `area_kinds` | `rated`, `readyMs` (60000; not in the approved plan as a column) |
| Rows | kind `rated` (5); areas `rated_two`, `rated_three`, `rated_five` (10 to 12) |
| Database, step `matches` | `matches`, `match_players`, `ratings` |
| Messages | `Ratings` (68); `mode`, `size` and `rated` in `SeekMatch` and `SeekState`, and `ready` and `asked` in the second; `isResult` in `Ratings`; the question `match` (5); the answers `noSuchMatch` (50), `partyTooLarge` (51), `matchOff` (52), `searchOver` (53) and `unanswered` (54) |
| Screens | `seekWindow` (`mode1size2`: words for a mode and a size, and with `practiceOnly` behind it why that one has no rating), `seekRow`; `find`, `seeking`, `party`, `ready` in `seek`; `rating` and `rated` in `recap`; `otherRules`, `oldTitle`, `returns`, `returnsTitle`, `returnsEnter` in `entranceWords` |

**Not built:** playing over the internet, seasons, ranks, a list of the best, a penalty for leaving, and anything against two accounts of one person that feed each other.
**Change it if** you wait too long, or meet people who are far too strong.

## 52. Page: the control point, 6 against 6 (agreed on 24 December 2026)

The main mode. You take a circle in the middle of the map and hold it. Whoever dies comes back.

**How it goes**
1. In the village you press **Find a match** and choose **Hold the point, 6 against 6** on the sheet, for practice only. After 15 seconds computers fill the empty seats. If others are in the match, everybody is asked first whether they are ready ([§51](#51-page-real-matches-between-people-agreed-on-24-december-2026)).
2. 8 seconds to choose a class and talents, on your own ledge.
3. The team with more living players in the circle fills the bar. A full bar holds the point.
4. Holding gives 1% a second. 100% wins the round, two rounds win the match.
5. After 5 to 10 seconds the dead come back together. While dead you see what killed you, and may change class and talents.
6. A white arrow shows the way to the circle when it is outside the picture. Behind something, the light over it shows where it is.

| Name | What | Value |
|---|---|---|
| `hold` | the mode, row 4 of `match_modes`, and the way it `ends` | 20 minutes, 2 rounds, 8 s break, 2 s pause |
| `waveMs`, `joinMs` | columns of `match_modes` | 10 s, 5 s. 0 in every other mode |
| `match_objectives` | new table: `mode`, `place`, `radius`, `takeMs`, `fastMs`, `mostMore`, `holdMs` | `point`, 8 yards, 10 s, 5 s, 3, 100 s |
| Near the own start | where class and talents may change | 10 yards, 3 up or down, out of combat |
| `old_crossing` | the map, area 20 of `data/server/areas.txt`, map 6 | 120 by 72 yards, ledges 5 high |
| `battle` | a row of `area_kinds`: a match that one may leave and come back to | `waitMs` 0, `readyMs` 60 s |
| `PointState`, `Returning`, `ChooseClass` | new messages, 69 to 71 | the bar at most 5 times a second |
| Computers | go to the point, and fight enemies near them. They finish a cast first | within 15 yards of them, but no further than 25 from the point |
| `mayLeave` | column of `area_kinds`: one may leave, see below | true for `battle` only |
| `standInMs` | column of `area_kinds`: after so long without a line a computer takes the place | 60 s for `battle` only |
| `SeatNews`, `TakeSeat`, `Renamed` | new messages, 72, 73 and 83 | |
| `leaveMatch`, `endMatch` | kinds of question (6 and 7): a computer takes your place, or nobody else plays and the match ends | |
| `mode4size6`, `mode4size6practiceOnly` | words of the sheet `seekWindow`: "Hold the point, 6 against 6" and "Practice only" | |

**Leaving** (the user, 24 December 2026)
- **Leave match** in the menu, with one question. A computer takes your place: same class, health, cooldowns and spot.
- You stand in the village. **Back to the match** in the menu takes your seat back, as it is then. It is given up only when a new match really begins for you.
- The computer plays until you have loaded the map and your first input comes.
- No punishment. In a party only you leave. If all people leave, the match ends and gives nothing. The last one is told so before.
- A match counts if you were there for at least half of it, also when you are away at the end. Half is ours and **not confirmed yet**.
- A line that is lost for 60 seconds is treated like leaving: a computer takes the place, and the seat waits. The time without a line does not count as being there. Ours, **not confirmed yet**.
- Matches with a rating never have this button.
- Within that minute the game brings you back into your seat by itself. If the line is lost in the village after you have left, you come back there, and the seat still waits.
- What is saved is the class that you chose last in the match, not that of your character.

**The same as before:** the arena. Its new columns are 0, nobody comes back there, and nobody leaves it.
**The ledge is 5 yards high.** From below, two abilities get you up: changing places with somebody who stands there, and stepping out of your bones if you laid them at the top of a double jump. Not decided whether that stays.
**Numbers count**, as in WoW. Only the last percent can be held open by one enemy.
**Every number is ours** and nobody has played it yet.

**How it looks** (ours, 25 December 2026): a road of the day meets a road of the night. The west has a sunset, vermilion and maples, the east a full moon, indigo and pines, so that
one always knows where one is. Four posts with a rope of straw stand around the point, with a light over it in the colour of its holder. Two stone guardians mark the north (asleep) and the south
(awake). The solid things are the same as in the plan. New: `moonrise` in `daylight`, the things `crossing_*`, and the screens `manyFriends`, `manyEnemies`, `smallFrame` and `smallCast`.

**Measured** with twelve computers, two whole matches of 6 and 13 minutes: 0.5 ms for a step, 3.3 ms for the slowest of the 16.7 there are (optimized; 39 ms in a test build). 6.2 KB a second to one player.

## 53. Page: items, bags, the character window, looks and equipment sets (agreed on 24 December 2026)

The user agreed to the plan. Later the same day two things were added: effects come from spirits in sockets (a page and a branch of their own, `spirits`), and some items have a line that shines. **Changed on 26 December 2026:** pieces will be tempered and then give strength, and their quality can rise ([§81](#81-page-the-road-to-ten-and-tempering-agreed-on-26-december-2026-not-built)); nothing of that is built, and all below stays. **Names and numbers here are first versions and ours, unless it says WoW.** This section is steps 1 to 4. Living qualities, real clothes and rewards come after the user has seen it.

**What WoW does** (3.3.5a): 16 places in the backpack, 4 for bags, 10 equipment sets (`EquipmentManager.cpp`, `CreateEquipmentSet`). A right click wears or takes off. The same kind fills a pile, anything else changes places (TrinityCore, `Player::SwapItem`). A bag with something in it can only change places with another bag. Clothes do not change in a fight or in an arena. Sorting and showing another look came later. Read, not copied.
**What we do otherwise, since the emulators lose things there** ([audit 5](audit/audit-5-items.md)): they change memory first and save later; a set goes on piece by piece and always says that it worked; an unknown item is deleted when somebody logs in; a slot is a number with a hidden meaning.

### Saving

- **Tables,** schema step `items`: `items` (number of its own, owner, kind, count, box, slot, shown look), `item_transactions` (the log, and the receipt), `item_lines` (what each did, before and after), `looks_known`, `equipment_sets`, `equipment_set_items`, `equipment_set_talents`.
- **Boxes:** worn, bag places, backpack, bag 1 to 4, waiting. One item is in one place of one owner, and the database refuses anything else.
- **One transaction** for each change. Each line says how the item must be before it: kind, count, place and look. That is stricter than a version, so there is none. For each kind the counts add up to zero unless the reason is a source.
- **Reasons:** `moved`, `first` (what everybody gets once), `deed` (won or bought) and `lost`. Only `lost` makes less of a kind. Everything but `moved` has a cause. The same reason and cause give once for ever, but for `deed` and `lost`: a piece can be lost and won again, so whoever counts the deeds knows that it comes once.
- **The receipt** of one step is run, request, account, reason and cause. So one request can give two pieces to one person and one to another. It is written also when there was nothing to take. Asked again, a step says that it was done; a different step with the same receipt is refused, never forgotten.
- **Two ways to give:** `Desk.give` by itself, or `ItemsWithin` inside the transaction of another request, which can also take. When the only piece of its kind goes to somebody else, both steps are one transaction: never two holders, never none. `Characters.deal` does it alone for several people. The owners see it at once.
- **Looks stay known** to whoever loses a piece, but not with a quality that has one wearer (`oneWearer` in `qualities`: Sole). Then the look goes in the same step: out of the wardrobe, off whatever shows it, and out of every set. The set stays. `items.bags.taking` says which it is. That they once wore it stands in the log, and no window shows it yet. The body stops showing it at once in a place without an end, also while its player has no line. In a match, duel or mission it shows it until that is over.
- **How it was earned:** an item keeps the number of a text row and up to three numbers (`story`), no free text. Nothing fills it yet.
- **No room:** a gift waits, without limit. Speak to whoever `keeps` things (a column of `people`: Akari), and as much as fits comes into the bags.
- **Unknown items** stay where they are, grey, and nobody can move them. A line in the log.

### Rows

A new folder of content, `items`, in the set `free`. The window's own words are in `ui`.

| Table | Columns |
|---|---|
| `qualities` | `oneWearer`; plain 1, corps 2, named 3, awakened 4, cursed 5, living 6, sole 7 |
| `items`, 1 to 12 test pieces, 13 to 16 from Narai | `quality`, `place` (none, head, face, body, hands, waist, legs, feet, back, bag), `most` on one pile, `room` of a bag, `look` |
| `first_items` | `item`, `count`. Empty since 25 December: nobody new gets the test pieces, and whoever has them keeps them. The tests give them out themselves (`server/test/.../pieces.d`) |
| `item_looks` | `item`, `title`, `text`, `source`, `picture` |
| `item_thoughts` | `item`, `text`: the lines of which one is shown at a time, in this order |
| `quality_looks` | `quality`, `word`, `colour`, `seal` (one sign), `frame`, `shimmer` |
| `shimmers` | `colour`, `light`, `own` (the wearer's colour), `passMs`, `restMs`, `width`, `pulse`, `once`, `turnMs` (until the next line) |
| `item_answer_texts` | `result`, `text`: why the server refused |
| `clothes` | `look`, `place`, `mesh`, `hides` |

### Windows

- **Windows stand side by side,** as in WoW: the spellbook, the people, the recap of a death and the character (with its panel) from the left, bags, talents and macros from the right, whoever talks, "What I show" and what one reads between them. 16 from the edge and 18 between two, both ours. When one finds no room, the one that has been open longest closes (`windowrow`).
- **Look:** every such window is a sheet of dark ink that leans a little, with a black edge and its title on a torn red strip (`windowink`). The rows have only the title and the size. Windows are drawn above everything of the fight, the menu of Escape and the key bindings above them on sheets of the same kind, and tooltips above all.
- **Bags:** one window for all of them, 12 places in a row, with the four bag places under it, a button that sorts, and how many things wait with Akari.
- **The call to choose techniques** (`talentCall`) lies under the windows now. Its letters showed between the places of the bags.
- **Character window:** the body stands upright, in light of its own, and turns once in 16 s. Whatever the pointer is on, in the bags or in the wardrobe, the body there tries on at once; nobody else sees that. Beside it opens the wardrobe or the sets, one of the two.
- **Sets:** a click only chooses one. *Put on* wears it. *Save* keeps what is in it and changes its name and picture. *Take what I wear* fills it anew. *Delete* asks, and *Keep it* lies where Delete was.
- **Something unknown** is grey with a question mark (`thing_unknown`), and the refusal says that nobody knows what it is.
- **Tooltip:** name, the word of the quality with its seal, the place, what it does, the line of its own, and where it came from. It comes within 0.3 s, and then only the line of its own moves. Its colours are rows of `colours`: `quality*`, `*Words`, `*Light` and `tipBack`.

### Bodies in parts

- Clothes are meshes on the same 65 joints, drawn with the bones of whoever wears them. So they fit every class and can change while others watch.
- When a body is loaded it is cut into parts. The skin goes by the joint that holds each corner most: `body`, `waist`, `hands`, `legs`, `feet`. What is worn over it goes piece by piece as it was modelled: `hair`, `longHair` (lower than the shoulders), `before` and `behind` (skirts and belts; tails, cables, wings of a coat). The face and the neck stay.
- **What a piece hides** is the column `hides` of `clothes`, any of those nine. Without it the piece hides nothing: a hat, a veil, a sash. Whoever wears nothing is drawn whole, as before.
- **Gloves are hidden** while something grows out of the arm or the arm has become something else. Whoever has become another body altogether wears nothing.
- Weapons and the colours of a class stay as they are.

### Sockets

Six places of the window have one: head, body, hands, waist, legs, feet. They are drawn empty until the branch `spirits` fills them. An equipment set keeps two lists of up to 16 numbers, a whole choice for matches and one for missions. Nothing here knows what they mean: that branch checks them when the set is worn.

### Messages

To the server: `MoveItem`, `UseItem` (right click), `SortBags`, `ShowLook`, `SaveSet`, `WearSet`. `SaveSet` says with `keeps` that the clothes in the set stay. A talent in it that no row has counts as an empty socket. To the client: `Belongings` (all of it, whenever it changes), `KnownLooks`, `EquipmentSets`, `ItemAnswer`. Units can wear 16 looks instead of 8.

### Rules

- The server decides. One change of a player at a time; the others wait in their order, 20 at most.
- **Bags B, character window C,** as in WoW (`TOGGLEBACKPACK`, `TOGGLECHARACTER0`).
- Clothes change only where a vow can: no match, no mission, no fight, alive.
- **A set** has a name (16 letters, WoW's), a picture, what is in each of the 8 places, which looks are shown there, the class that saved it and its spirits. It goes on whole or not at all. No two have the same name.
- The look that is shown belongs to the item, as in later WoW, so a set brings it along. A look can be shown only in its own place, by whoever has had an item with it.

## 54. Page: spirits, vows and awakening items (agreed on 24 December 2026)

The user asked for the page and for building it by an agent of its own. Names and numbers are first versions, ours and not tested. The user may change any of them.

### Rules
- **Six sockets:** head, body, hands, waist, legs, feet. Each place has one socket whatever is worn there, and every spirit fits every socket. No spirit twice.
- **12 points.** A spirit costs 1 to 4. Empty sockets are allowed.
- At most **one borrowed spirit,** and never from one's own class.
- **In matches and duels every spirit, vow and step is open to everyone.** On missions only what one has earned. Both choices are kept, for each spec, also in an equipment set. Chosen in calm, where vows and techniques are chosen today. Never in a fight.
- A spirit changes how a button works. It never gives plain damage or health. Where it gives something, it takes something.
- **The enemy sees** your vow, the steps of your coat and your two dearest spirits before the fight. Not the others. The server does not send the others to the enemy.
- It is one system with vows, techniques and extensions: rows that give passives. No second path. Kinds of buttons (main attack, ultimate, defence, setup, control, Dash) are tags on the rows of each spec, so no spirit knows a spec.
- It replaces the three places for effects agreed the same day.

### The kinds of buttons, for spirits and natures
Rows of `class_buttons` (new table: class, spell, tag), since two specs can share a spell: Shard and Hex are main attacks of the casters, not of the healers. Every form of a button is the same kind. New tags: `main_attack`, `big_button`, `defence_button`, `setup_button`, `control_button`, `dash_button`; `ultimate` was there. Main attacks and big buttons are those of the page on natures.
**Chosen while building,** where a spec has no such button or two: the last three columns.

| Spec | Main attack | Big button | Ultimate | Defence | Setup | Control |
|---|---|---|---|---|---|---|
| Living weapon melee | Slash | Impale | Overgrowth | Harden | Bone Forest | Bone Forest |
| Living weapon caster | Shard | Beam | Open Core | Harden | Pin | Pin |
| Living weapon healer | Graft | Regrow | Overflow | Harden | Pin | Pin |
| Machine melee | Strike | Pile Bunker | Overdrive | Sink | Launcher | Hamstring, which can become Shock Palm |
| Machine caster | Wire | Overload | Crash | Field | Puppet | Puppet |
| Curse melee | Cut | Execute | Cursed Blade | Guard | Sigil | Sigil |
| Curse caster | Hex | Command | Domain | Guard | Sigil | Sigil |
| Curse healer | Mend | Ward | Return | Guard | Sigil | Sigil |
| Psychic caster | Debris | Meteor | Collapse | Barrier | Grip | Grip |
| Psychic support | Pulse | Shield | Dome | Barrier | Grip | Grip |

Dash is Dash for all.

### A whole choice, and where it is kept
A spirit is a talent in a row of its own that is chosen in calm, like a vow. Vow and spirits together are **one whole choice**: checked at once in one place (`whyNotWear`), taken whole or not at all, and the reason is told. An empty one takes away what is kept. A choice without a vow means no vow; the technique is not part of it. In a fight it waits, like a vow. Whoever keeps a whole choice for a spec cannot swear a vow by itself there.
**Room for natures:** a talent row says in `choice_rows` how many of it a whole choice may hold. A nature is a row with one; that only a neighbour may stand beside it is one more reason in the same check.

| New table | Says |
|---|---|
| `choice_rows` | which talent rows are part of a whole choice, and the most of each: vow 1, spirit 6 |
| `spirit_rules` | 12 points, one borrowed, the two dearest are told to others |
| `spirits` | talent, kind, cost, the classes that may not borrow it, and the technique that does the same |
| `vow_terms` | what a vow gives: points, whether all spirits must be of one kind, whether everybody else is told all of them |
| `open_choices` | for a mode of play: the choice for matches or the one for missions, and whether it must be earned. Without a row: matches, everything open |
| `choices_kept` (SQL, after what missions gave) | account, class, ground, talent |

Messages: `ChooseWhole` (to the server: ground and talents) and `WholeKept` (only to its owner: the reason if refused, and both choices of the spec).
**Equipment sets:** a set keeps both whole choices as they are when it is saved. Once its clothes are on, each of the two goes through the same check as `ChooseWhole`. If one is refused, the clothes stay on, that choice stays what it was, and `WholeKept` says why. An empty one changes nothing, and neither does a set that was saved by another spec.
**Chosen while building:** which modes are open is a table of its own and not a column of `areas` or `match_modes`, because two other branches change those now. Of two spirits that cost the same, the one that comes first on this page is told. On missions nothing can be earned yet, so spirits stay closed there until the branch `items` gives some; ordinary vows stay open. New for the repairs: the aura kind `rests`, the columns `notWith` (spirits) and `gainElse`, `priceElse`, `noUse`, `brief` (spell_looks), the tags `machine_overdrive`, `curse_blade`, `curse_domain`, `curse_return` and `psychic_dome`, and the reasons `ofNoUse`, `closedButton` and `sameAsTechnique`.

### 24 spirits
The user agreed to all their names, and to those of the pairs, the vow and what they leave behind, on 25 December 2026.
| Spirit | Cost | What changes | Counterpart |
|---|---|---|---|
| **Attack** | | | |
| Echo | 2 | Your main attack does half now and half 0.5 s later. The second half cannot be avoided and ignores walls | Divergent Fist, Jujutsu Kaisen |
| Swarm | 3 | Your main attack is shared by up to three enemies within 8 yards of each other, a third each. Marks and other extras only on the first | Shadow clones, Naruto |
| Long Arm | 2 | Your main attack reaches 5 yards further, and stores one use less | Luffy, One Piece |
| Patience | 2 | The uses of your main attack come back all together, 3 s after the last was spent, instead of one by one | Zenitsu's Sixfold, Demon Slayer |
| Hunger | 3 | Your main attack gives you no class power, but takes 6 from the enemy | Samehada, Naruto |
| Cracked Mask (called Half Mask until 25 December 2026; the technique keeps that name) | 4 | Your ultimate is ready after 60% of its time, does three quarters of its damage and lasts three quarters as long | Ichigo's mask, Bleach |
| **Defence** | | | |
| Substitute | 3 | Your defence can be used while stunned and ends the stun. Then it holds half as long | Body replacement, Naruto |
| Stored Pain | 3 | Your defence takes off 30% less. A third of what it took is added to your next main attack, 20,000 at most | Fat Absorption, My Hero Academia |
| Clinging Sand | 2 | While your defence holds, whoever strikes you from close by is 30% slower for 2 s | Gaara, Naruto |
| Last Candle | 4 | Once a round: a killing blow does not fell you for 3 s. You cannot be healed, and then you fall, unless an enemy fell meanwhile: then you stay with 10% | Whitebeard dies standing, One Piece |
| Shared Shield | 2 | The nearest friend within 15 yards gets half of your defence. If it is a shield, it is then a third weaker. With nobody near it is whole | Orihime, Bleach |
| **Control** | | | |
| Evil Eye | 2 | Whoever you stun shows your side their cooldowns for 8 s | Sharingan, Naruto |
| Shadow Bind | 3 | Your stun is a root instead, lasts half as long again, and damage does not break it | Shikamaru, Naruto |
| Feint | 2 | Cancel the cast of your setup and it is ready again after 2 s | Todo claps and swaps nothing, Jujutsu Kaisen |
| Second Chain | 3 | Your stun also holds a second enemy within 8 yards, for half the time; on the first it is a quarter shorter | Kurapika, Hunter x Hunter |
| Red Thread | 1 | Whoever breaks out of your control is seen by you for 4 s, hidden or not | Bungee Gum, Hunter x Hunter |
| **Movement** | | | |
| Afterimage | 3 | Dash leaves an image for 1.5 s, and the next ability aimed at you hits it. Dash takes 5 s longer to come back | M.E.P.E., Gundam F91 |
| Flash Step | 3 | With an enemy within 10 yards selected, Dash puts you behind them. Otherwise it goes 4 yards less | Shunpo, Bleach |
| Two Steps | 2 | Dash goes half as far and has two uses | Soru, One Piece |
| Hook | 1 | Dash towards a wall within 20 yards pulls you to it | Attack on Titan |
| **Borrowed: one more button** | | | |
| Borrowed Skin | 4 | Shed Skin, from the living weapon | Orochimaru, Naruto |
| Borrowed Camouflage | 4 | Camouflage, from the machine body | Ghost in the Shell |
| Borrowed Circle | 2 | Small Circle, from the curse user | Simple Domain, Jujutsu Kaisen |
| Borrowed Flight | 3 | Float, from the psychic | Tatsumaki, One-Punch Man |

For each class 85,272 ways to fill all six sockets, before the budget: 38,760 without a borrowed spirit and 46,512 with one of the three from other classes.

### Six new vows, in the row of vows that exists. Still one vow in all
Each gives points instead of strength.
| Vow | The limit | Points | Counterpart |
|---|---|---|---|
| Bare Vow | Your defence stays closed. You take 15% less damage | +4 | Kenpachi lets himself be cut, Bleach |
| Spoken Vow | The enemy sees all your spirits, and when your ultimate is ready | +2 | Telling one's technique makes it stronger, Jujutsu Kaisen |
| One Form Vow | All your spirits are of one kind, and none is borrowed | +3 | Zenitsu knows one form, Demon Slayer |
| Lone Vow | Friends heal you for half | +2 | Guts alone, Berserk |
| Overtime Vow | Your spirits sleep for the first 20 s of a round | +3 | Nanami's working hours, Jujutsu Kaisen |
| Short Life Vow | You have 10% less health | +3 | Kurapika pays with his life, Hunter x Hunter |

### Resonance: two spirits that fit together make a third effect, free
| Pair | Together |
|---|---|
| Feint + Afterimage | False Self: a cancelled setup leaves an image too |
| Evil Eye + Flash Step | Read: Flash Step reaches 18 yards to whoever shows you their cooldowns |
| Echo + Red Thread | Heartbeat: the second half of your main attack shows you a hidden enemy for 2 s |
| Substitute + Clinging Sand | Sandstorm: ending a stun with your defence throws everybody within 5 yards 6 yards away |

They are not written in the window. A pair glows faintly when both are chosen, and is named once it has worked in a fight.

### The first item that awakens: The Coat That Does Not Sleep (Living)
Three steps, one of two each, chosen in calm. Counterpart: sealed form, Shikai, Bankai, Bleach.
| Step | One | Or the other |
|---|---|---|
| Sealed: always | Breath: Dash ends one slow on you | Pulse: your defence ends one root on you |
| Released: after your first ultimate in a round | Wings: Dash can store one more use until the round ends | Jaws: for 8 s nobody can avoid your main attack |
| True Form: while you are Awakened | Open Eye: each spirit you wear brings its Resonance without its partner | Closed Eye: the limit of your vow sleeps for 10 s |

Everybody can use the steps in matches, whatever they wear. What one earns is the coat, its quality and its shining text.

### Three ready-made builds for each spec
Named by what they do. Within the budget, tested like all others.

### What is built, and what is not
**All of it works** by the rules, on the server and in the window: 24 spirits, six vows, four pairs, and three ready-made builds for each spec. **Not yet:** the coat.
On missions spirits stay closed until something is earned; levels come later and open them.
**Chosen while building:**
- **One rule for whoever has nothing for a spirit** (after the review of 25 December 2026; the user has still to see it). What counts for damage counts for healing. Where nothing is stored, the main button's own time is meant. Where neither makes sense, the card is pale and says why, and the server refuses it.
- Echo: everything the main attack does is split in two halves, also each tick of Wire, Graft's and Mend's heals and Graft's heal over time.
- Patience: every use makes the store wait 3 s anew, so a last single use cannot get stuck.
- Hunger: "class power" is the power that the spec's ultimate needs. It takes 6 of 100 once for each use that lands, and nobody gets them. Growths and rubble still come. **A main attack that heals** takes them from the enemy nearest to the friend, within 8 yards (ours), and the healing gives no power.
- Long Arm: where the main attack stores no uses, the button rests 0.5 s after each use (ours).
- Patience: of no use where nothing is stored: weapon healer, machine caster, both psychics, curse healer.
- Cracked Mask: the cost of the ultimate also falls to 60%, since four ultimates have no cooldown and would only lose. What each of the ten ultimates gives is three quarters of it, by rows: damage, healing, time, and what Overgrowth, Overdrive, Cursed Blade, Return, Domain and Dome make stronger. The technique Half Mask does nearly the same and still halves, so the two are not worn together (`notWith` in `spirits`), in either order.
- Feint: a setup with a wind-up can be stopped: Launcher, Puppet and Grip. Stopping it with Escape costs the 2 s too. One that is immediate and aimed at somebody (Pin, Sigil) is ready again after the same 2 s if it touches nobody. Bone Forest is neither: of no use to the weapon melee.
- Lone Vow: shields of others hold half too. Bare Vow: what needs the closed defence, now Substitute, cannot be worn with it.
- Spoken Vow: the enemy always sees the picture of the ultimate: the seconds left, or the share of its power that is there, or NOW. Not only while it cools down.
- A borrowed button stands in the book of whoever wears the spirit, and lies on the first free place of the first bar when it is first worn. If the player takes it away, it stays away until the next start.
- **Bare Vow was too weak for whoever lives on what their defence gives,** so it gives two things more, both ours. Once in 1.5 s the bare body does with a blow what the defence would have done with it: the curse user's strikes back as Guard does, and the living weapon's stores as Harden does. And a defence that luck gives for once, as Grudge does, goes off by itself after the blow. Every such blow still hurts. 40 fights of computers that do not use the 4 points, without the vow, with it before, and now: curse melee 58, 3, 30; curse caster 42, 10, 28; weapon melee 58, 23, 58. With 40 fights, less than about 15 is chance. Spending the 4 points on Echo and Long Arm, or on Cracked Mask, did not win computers more (100 fights each: curse melee 53 without the vow, 30 with it, 24 and 24 with the points spent; curse caster 44, 34, 28, 34; weapon melee 50, 48, 41, 42). So the vow still costs the curse melee more than it gives. **Agreed on 25 December 2026:** the bare body takes 15% less damage.
- Computers press a borrowed button as those do whom it comes from, so that it can be measured.
- Swarm shares only what strikes at once. The two nearest enemies are taken, but nobody behind a wall from the enemy and nobody whom a blow would wake. Without anybody near, the enemy takes all of it. Of no use for Graft, Wire and Mend, which strike nobody at once: the window says so.
- Stored Pain: a thousand a stack, and the stacks wait 15 s. It is added once and whole. Where the main attack strikes only later the first blow takes all of it: the first tick of Wire, the first blow of Barrage. Pulse adds it to what it hurts and to what it heals. A defence that takes one whole ability (Sink) counts as 30,000 taken.
- Clinging Sand: close by is 8 yards. Sink slows whoever's ability it takes.
- Last Candle: whoever dealt the blow gets the kill if one falls after all. Once a round also for whoever is raised or comes back in it, and in a match without rounds once in the match. Two flames that go out in the same step: both fall, and nobody has won the round (agreed on 25 December 2026).
- Shared Shield: what it takes from your own defence it takes only when it finds a friend at that moment, and that then holds for what the defence sets off too. Of a defence that is no shield (Sink) the friend gets half the time.
- Shadow Bind and Second Chain together: 1.5 times as long, of that three quarters for the first and half for the second.
- Second Chain with a stun that strikes several at once, as Seal (Bone Forest stuns one, §72): none of them is held shorter, or twice, and one more who stands beside them is held for half the time. It asks for a free line from the first, and leaves alone whoever a blow would wake, as Swarm does.
- Red Thread: a stun, root or silence that ends before its time, by whatever. One that runs out shows nobody.
- Afterimage: "aimed at you" is the same as for Shed Skin.
- Flash Step ends 2 yards behind them, at 45 yards a second, and one looks where they look. It needs a free line. With an enemy further away Dash goes 4 yards. The player is turned round only when the server says that the step was made. Read counts for whoever shows all their cooldowns, and not for the Spoken Vow, which tells of one.
- Flash Step, Two Steps and Hook change only where Dash leads: in the air, once in a flight, and the jump out of it stay as they are.
- Two Steps: each use is back after the whole time of Dash, one after the other. A computer keeps the second until the first is back; with both at once it lost.
- Hook flies at 40 yards a second, and only if the wall is further away than Dash would go.
- Overtime Vow: a borrowed button sleeps too. Where there are no rounds the 20 s count from the beginning of the fight.
- The spells are called `echo_spirit` and so on, because the checks refuse a name that the code uses as a word. Players will read "Echo".

### The window (N)
All places and numbers ours. N opens one sheet of ink with three leaves in the same place, **Talents**, **Nature** and **Spirits**, on the one used last, 880 wide. At 1280 by 720 it ends 3 units over the marks at one's own frame. The vow is on the leaf of the spirits, because it pays for them, and nowhere else: neither among the talents nor on the character screen. In a match N opens the talents, as a column of 410 at the right, so that nothing hides the fight; the other leaves can be opened from there, and count from the next match.
- **Reminders** (`client.reminder`): **Swear a vow** in the village, **Choose a talent** before the gates open and between rounds, for a row that is neither decided nor planned. Not in combat, as the server says it, on a mission, on a visit or while one watches a duel. The cross at its end takes it away until the next day; the day of each is kept in `local/reminders.txt`. A look at the leaf of the spirits, where the vows are, counts as that too, however one came there.
- **Round it:** the button **Find a match** stands to the right of the window while that is open, narrower where there is less room and below the strip of the goals where there is one, and on a mission the window stands further left, so that the strip of the goals is seen.
- **Opens in 10 s** stands only in a match. In the village the same row says "Choose one for your next match". The button says what it does, "Take this choice" and "Take this nature", and is pale while nothing would change.
- **Head, right:** Matches and Missions, each with small pictures of what it holds. The one that is seen is red, and over the body stands "You wear this in matches" or "on missions". On missions ordinary vows are open, and spirits not before something is earned.
- **Left:** one's own body, as in the window of the character, with the six sockets. A spirit stays in the socket where it was put as long as the game runs, and the window of the character shows the same places. A click takes it out. Below, a bead for each point: gold is spent, orange comes from the vow, red is too much; and "9 of 16 points spent. Your vow gives 4 of them".
- **Right:** every spirit by its kind with a bead for each point of its cost, and every vow with its name, the points that it gives and what it asks for. What would not fit is pale. A vow takes the place of the vow, and a borrowed spirit that of the borrowed one.
- **Foot:** whatever the pointer is on: what it costs or gives, what one gets, what one pays, and why it does not fit, each as a whole sentence.
- Nothing counts before "Take this choice". A vow may be put in or taken out while the spirits then do not fit: it says so, and the button waits.
- **If the server refuses**, the window says why in one sentence. If it is closed, as when an equipment set is put on, the red line over the fight says it.
- A technique that one already wears as a spirit is pale in the talents and says so.
- At the frames stand the vow, the nature and the two dearest spirits, 22 units large: over one's own frame, and under that of the target. One's own frame shows four at most.
- **Ready-made:** three buttons on the left put a whole build in the place of what was chosen. The nature stays. Nothing holds before Take it.
- **Pairs:** the two sockets glow. When a pair has worked in a fight, its name stands beside the title of both.

Files: `uimodel.spirits` (what it is told), `client.spiritpage` (asks the rules), `client.spiritwindow` (draws), `client.leaves` (the leaves), `client.windows` (which of them is open). The pictures are drawn by `apps/cook/icons/spirits.py`.

### How it looks when one works
Each has a small look of its own, seen by both sides, far smaller than the big abilities, at whoever it happens to. The rules say when one works (`game.workings`), and the looks are rows of `spell_visuals`. Those that leave something behind show it for as long as it lasts: flames for the candle, a shadow that holds the feet, a red thread, sand, an eye.
`shown` in `spirits` says what tells of it: the rule itself, any launch that it changes (Cracked Mask), or one that would not have reached without it (Long Arm).

### New in the tables
| Name | Says |
|---|---|
| `resonances` | two talents, and the passive that both together bring |
| `builds` | class, title, talents: what is ready to take |
| `moment` of an effect | when `answers` sets something off: launch, feint, late, wakes, stuns, escapes |
| `ifCountered` | what an ability that a counter took counts as, for `stores` |
| Auras | `spreads`, `answers`, `binds`, `chains`, `sharesShield`, `outlives`, `burnsDown`, `seen`, `stepsBehind`, `hooks`, `readsFurther`, `twice`, `bares` |
| Others | the property `travel`, the direction `behindTarget` |

### Measured (24 December 2026), nothing changed because of it
Each spirit alone on each spec: a simple computer player strikes a target that never defends itself, 3 times 90 s; and 30 fights of the computers, the same spec on both sides, one with the spirit. Fights end after 180 s at most. **With 30 fights, less than about 18 points of 100 is chance.** The computers do not know about their spirit, so this says what it does by itself, and not what a player can make of it.

- **No spirit is one that everybody needs.** None won clearly more fights on any spec. The highest were Echo on the curse caster (47 → 57) and Feint on the machine melee (50 → 60), both within chance.
- **More damage:** Long Arm gives the curse caster 29% more in the best 8 s, and Patience the weapon caster 19%. Cracked Mask gives the curse melee 8% more in all.
- **Less, when a computer plays it:** Patience costs both the weapon melee (53 → 27) and the machine melee (50 → 23) fights, Hunger the weapon caster (67 → 33), and Cracked Mask the machine melee (50 → 30). A computer does not save its uses and does not play around the slower ultimate.
- **Healers:** no spirit changes their damage, and none their fights by more than chance, since most are about blows and their main button is a heal. Computers of one healer never beat each other within 180 s.
- **Vows:** Bare costs the curse melee 57 → 3, the curse caster 47 → 10 and the weapon melee 53 → 23, and others little or nothing. Short Life costs most specs 10 to 25, and the weapon healer 40. Spoken, One Form and Lone cost nothing here, as they should: their price is what an opponent knows, or other people.
- **Nobody would take yet:** the four borrowed spirits did nothing here only because the computers never press them. That is not measured.

### Agreed on 25 December 2026, after the review
Percent of fights won by a computer with the spirit or the build against the same spec without, 120 duels, give or take about 9. The numbers above are from before.
| What | Before | Now |
|---|---|---|
| Shared Shield whole with nobody near | curse melee 35, curse caster 39, weapon melee 38 | 52, 52, 44 |
| Cracked Mask leaves three quarters, not half, in More ultimates | machine melee 20, weapon melee 24 | 33, 32 |
| Patience after 3 s, not 6, in Strikes twice | 28 | 36 |
| Bare Vow with 15% less damage taken, and the new Cracked Mask, in No defence, all attack | 18 | 64 |
| Computers keep the second use of Two Steps, curse caster in 3 against 3 | 14 | 56 |

In both builds with Shadow Bind, Two Steps stands in for Evil Eye, which shows whoever is stunned and so did nothing there. **Not agreed, still trials:** a milder Shadow Bind that lets critical hits in, and Swarm for healers and Wire.

### How it is judged
Every spirit alone on every spec against the same without: time to win, best 8 s, share of wins between computers. A spirit that everybody would need gets rivals made stronger first; weakening it is the last resort and the user's decision.

### Sources
Looked up by web search on 24 December 2026, mostly fan pages: Over Soul (Shaman King), vows (Hunter x Hunter), release stages (Bleach), Soul Resonance (Soul Eater), loadouts for main and sub hand and Trion (World Trigger; the number of eight and exact costs were not confirmed). In audit 23: Divergent Fist, Fat Absorption, M.E.P.E., Todo. The others were looked up while building, also mostly on fan pages, and fit. Not confirmed: that Bungee Gum shows where somebody is (it is fastened unseen, and pulls), that Kurapika's chains held two at once, and Nanami's figures, on which the pages differ.

## 55. Page: natures (agreed on 24 December 2026)

The user asked for the page and for building it as a job of its own. Names and numbers are first versions, ours and not tested. The user may change any of them.

**Decided on the night of 25 December 2026, while the user was away and had given leave to decide. The user has still to see these:** Swift's main attack is a quarter weaker instead of a third, and its big button 10% instead of 20%. Certain pays 5% instead of 15%. Far on a melee spec pays half its price within 8 yards. Where a cooldown cannot get shorter, Swift does not pay for it. Rubble is changed like Growths. The luck of the Domain and of Infest counts as luck. An ordinary vow counts on both grounds. Heavy, Near and Fate stay. The tables below hold the new numbers.

### What it is
You choose how your body fights. Six natures in a hexagon, each with its opposite across:
**Heavy, Near, Certain, Swift, Far, Fate,** in this order round the hexagon. Opposites: Heavy and Swift, Near and Far, Certain and Fate.
- One nature, whole. You may also **lean** into one of its two neighbours: half of its gain and half of its price. So 6 + 12 = 18 directions for each spec.
- Whoever has chosen none is **Unshaped**: everything as today.
- Chosen in calm, where vows and techniques are chosen. Free, as often as one likes, never in a fight. Kept for each spec, also in an equipment set. One choice for matches and missions: every nature is open to everybody everywhere.
- The enemy sees it: a sign beside the vow, and the way the aura moves.
- The same path as vows, techniques and spirits: a choice gives passives. No second path, and no nature knows a spec.

### The six
| Nature | You gain | You pay |
|---|---|---|
| **Heavy** | Main attack 50% stronger. Big button 30% stronger | Main attack: 50% longer cast, global cooldown and time for its uses to come back. Big button: 30% longer cooldown |
| **Swift** | Main attack: a third less cast, global cooldown (at least 0.7 s) and time for its uses. Big button: 20% shorter cooldown | Main attack a quarter weaker. Big button 10% weaker. Where the global cooldown cannot get shorter, only as much weaker as there is time saved |
| **Near** | 15% more damage and healing on whoever is within 8 yards | 15% less beyond 15 yards. Abilities with a range of 20 yards or more reach 10 less, also those that carry you to the enemy |
| **Far** | 15% more damage and healing beyond 15 yards. Those abilities reach 6 yards further, and a melee main attack 4 | 15% less within 8 yards. A melee spec 7.5% |
| **Fate** | Lucky procs come 1.6 times as often. A lit button does 25% more | Main attack 20% weaker |
| **Certain** | No luck: the proc comes after a fixed number, which you see counting on the button. A lit button stays lit twice as long | A lit button does 5% less |

**Leaning, half of it:** Heavy 25% and 15%. Swift a sixth and 10% faster, an eighth and 5% weaker. Near and Far 7.5%, 5 yards less, 3 yards more, melee 2 more; Far on a melee pays 3.75%. Fate 1.3 times, 12.5% more, main attack 10% weaker. Certain: luck stays, but the proc comes at the latest after twice the number; lit 50% longer, 2.5% less.

**So that it stays even**
- Procs from the main attack: with Heavy their chance is 1.5 times as high, with Swift two thirds. So they come as often in a minute as before.
- What a main attack gives in class power stays the same for each use: Swift fills it sooner, Heavy later. That is wanted, and is measured.
- Where the main attack costs a Growth (Shard, Graft) or rubble (Debris), these come back 50% slower with Heavy and 50% faster with Swift.
- A main attack at the floor of the global cooldown loses nothing with Swift: Hundred Cuts (0.5 s), and Strike in Overdrive (0.7 s). Slash, Strike and Cut can go from 1 s only to 0.7 instead of 0.67, so they lose 22.5% instead of 25%.
- The spirit Patience (all uses 3 s after the last): 4.5 s with Heavy, 2 s with Swift.
- Ultimates, defences and control are not touched by Heavy and Swift.
- The buttons that a main attack or big button turns into change with it (Barrage, Awakened Slash and so on). Not the quick forms of an empty main attack (Elbow Blade, Piston Jab, Splinter, Nail, Pebble): no nature changes those as a main attack. One thing they take over: a quick form that leaps does so from as far as the button it stands in for. So with Far both Slash and Elbow Blade leap 12 yards, awakened 16 (decided on 25 December 2026).

### Heavy and Swift, for all ten specs
Main attack: now, Heavy, Swift. Times: now / Heavy / Swift.
| Spec | Main attack | Now | Heavy | Swift | A use comes back | Global cooldown |
|---|---|---|---|---|---|---|
| Living weapon melee | Slash | 9,000 | 13,500 | 6,975 | 2 / 3 / 1.33 s | 1 / 1.5 / 0.7 s |
| Living weapon caster | Shard | 16,000 | 24,000 | 12,000 | 3 / 4.5 / 2 s | 1.2 / 1.8 / 0.8 s |
| Living weapon healer | Graft | 14,000 | 21,000 | 10,500 | no stored uses | 1.2 / 1.8 / 0.8 s |
| Machine melee | Strike | 9,000 | 13,500 | 6,975 | 2 / 3 / 1.33 s | 1 / 1.5 / 0.7 s |
| Machine caster | Wire, each beat | 7,500 | 11,250 | 5,625 | no stored uses | 1.2 / 1.8 / 0.8 s |
| Curse melee | Cut | 14,000 | 21,000 | 10,850 | 2.5 / 3.75 / 1.67 s | 1 / 1.5 / 0.7 s |
| Curse caster | Hex | 18,000 | 27,000 | 13,500 | 3 / 4.5 / 2 s | 1.2 / 1.8 / 0.8 s |
| Curse healer | Mend | 22,000 | 33,000 | 16,500 | no stored uses | 1.2 / 1.8 / 0.8 s |
| Psychic caster | Debris | 17,000 | 25,500 | 12,750 | no stored uses | 1.2 / 1.8 / 0.8 s |
| Psychic support | Pulse, damage | 9,500 | 14,250 | 7,125 | no stored uses | 1.2 / 1.8 / 0.8 s |

Mend's cast is 1.5 / 2.25 / 1 s. Pulse also heals 9,000 / 13,500 / 6,750. Graft's later healing is 4,000 / 6,000 / 3,000 every 2 s. Wire keeps its six beats: 3 / 4.5 / 2 s in all.

| Spec | Big button | Now | Heavy | Swift |
|---|---|---|---|---|
| Living weapon melee | Impale | 25,000, 10 s | 32,500, 13 s | 22,500, 8 s |
| Living weapon caster | Beam | 60,000, 10 s | 78,000, 13 s | 54,000, 8 s |
| Living weapon healer | Regrow | 30,000, 12 s | 39,000, 15.6 s | 27,000, 9.6 s |
| Machine melee | Pile Bunker | 35,000, 12 s | 45,500, 15.6 s | 31,500, 9.6 s |
| Machine caster | Overload | 16,000, 10 s | 20,800, 13 s | 14,400, 8 s |
| Curse melee | Execute, before its lines | 5,000, 10 s | 6,500, 13 s | 4,500, 8 s |
| Curse caster | Command: what its marks do | 100%, 10 s | 130%, 13 s | 90%, 8 s |
| Curse healer | Ward, each of 4 | 6,000, 8 s | 7,800, 10.4 s | 5,400, 6.4 s |
| Psychic caster | Meteor, each stone | 15,000, 12 s | 19,500, 15.6 s | 13,500, 9.6 s |
| Psychic support | Shield | 30,000, 6 s | 39,000, 7.8 s | 27,000, 4.8 s |

### Fate and Certain, for all ten specs
| Spec | Proc | Now | Fate | Certain |
|---|---|---|---|---|
| Living weapon melee | Own Will | 15% | 24% | every 7. |
| Living weapon caster | Crystal Rain | 25% | 40% | every 4. |
| Living weapon healer | Rebirth | 20% | 32% | every 5. |
| Machine melee | Chambered | 25% | 40% | every 4. |
| Machine caster | Zero Day | 35% | 56% | every 3. |
| Curse melee | Death Point | 20% | 32% | every 5. |
| Curse caster | Resonance | 25% | 40% | every 4. |
| Curse healer | Reversal | 25% | 40% | every 4. |
| Psychic caster | Second Meteor | 25% | 40% | every 4. |
| Psychic support | Full Reflection | 15% | 24% | every 7. |

Certain counts what would have rolled the dice: a hit, a beat, or a blow taken. The procs from blows taken (Grudge, Overflow, Counter Hack: 25%, at most every 8 s) follow the same rule: 40%, or every 4th. Ruin (5%): 8%, or every 20th. The count begins anew each round and with each change of nature. Infest gives a Shard back with 10% of its ticks: 16%, or every 10th. The Domain (25%): 40%, or every 4th; without Certain it keeps its own rule that three misses are enough.

### Near and Far
| | Near | Far |
|---|---|---|
| Casters and healers | 30 yards become 20. In the enemy's face you are strongest | 30 yards become 36. Whoever reaches you has you weak |
| Melee | Rush 20 becomes 10, Chain and Lunge 25 become 15 | The main attack reaches 9 yards instead of 5. Rush 26, Chain and Lunge 31 |

Range is measured when the ability lands. Healing counts the distance to the friend, and oneself is near. Exactly 8 yards is near, and exactly 15 is not yet far. A blow that is sent back is not changed a second time.

### In the game
- **The smith of Tomoshibi** puts your hands around a bowl of water with a leaf on it. The first time it is a short scene. The water shows the nature: Heavy, it runs over. Swift, the leaf spins. Near, the leaf comes to you. Far, it drifts away. Fate, the water changes colour. Certain, it stands still as glass. The smith is called **Tetsu**, "iron" (suggested on 24 December 2026 at the user's request; can be changed later). Internal name: smith.
- **The window** is a leaf of the one that N opens, and opens at the smith. No new default key. A hexagon with one point to drag: into a corner for one nature, to an edge between two for leaning. Beside it your own buttons with the numbers before and after. Above them it says in a line or two what you gain and what you pay. Everything is compared with Unshaped. Nothing changes until you confirm.
- **The aura** keeps the colours of the class; only its movement changes. Heavy sinks and presses dust down, Swift streams back in streaks, Near licks up close to the skin, Far reaches out in threads, Fate crackles, Certain turns evenly. The lines have a dark rim and never pass before the body.
- **New players** choose the nature first. The three ready-made builds of each spec each name one.

### Counterpart
*Hunter x Hunter:* six Nen types in a hexagon, 100% in one's own, 80% in the two beside it, 40% in the one across, and the water test with leaf and glass. Looked up by web search on 24 December 2026, on fan pages and in articles only. The natures, their numbers and most signs of the water are ours.

### How it is judged
Every direction on every spec against Unshaped: time to win, best 8 s, share of wins between computers. **Watch:** Heavy with a burst that nearly kills already; Near on a melee, who is near anyway; Far on a melee who runs away; Swift with abilities that count hits. If one direction is best for a spec, the others get stronger first. Weakening is the last resort and the user's decision.
**Keep it if** two players of the same spec play it differently. **Drop a nature if** nobody takes it.

**Measured on 25 December 2026**, computers against each other, seven specs that fight alone, 32 fights each, a spec against itself without a nature. One share is right to about 3 points. In percent of wins, in brackets with the numbers of 24 December:
Unshaped 47 (47). Heavy 57 (61). Near 47 (47). Certain 41 (38). Swift 49 (34). Far 50 (46). Fate 60 (60). Heavy+Near 64 (69), Heavy+Fate 66 (68). Near+Heavy 53 (51), Near+Certain 50 (51). Certain+Near 52 (47), Certain+Swift 43 (30). Swift+Certain 50 (35), Swift+Far 49 (29). Far+Swift 54 (34), Far+Fate 56 (47). Fate+Heavy 65 (66), Fate+Far 62 (58).
Certain is 6 points behind Unshaped. Computers do not plan by the count, and that is what Certain is for. If it is still too weak in the hands of people, taking away its price altogether would be the next step. Weakest: the curse user's caster with Near (9 of 32) and with Certain (8 of 32).

### The smith in Tomoshibi (built on 25 December 2026)
- **He stands south of the way,** at the marker `forge` (5, -7.4), with a hearth, an anvil and a bucket (`thing_pieces` `smithy_1` to `smithy_22`). His body is our own (`apps/cook/bodies/smith.py`, look 124). The place, the body and all his words are ours.
- **His name** stands in `people.txt` alone, and in the list of names that nobody may have. No code and no other text holds it.
- **The bowl of water** is a talk with `kept = true`: whoever has heard it once has heard it for ever (table `talks_heard`, schema step `heard`). The condition `heard` asks for that, and the answer `greet` begins the talk anew, which then says what the water shows. So the scene comes once for each character, and no code knows of him.
- **Six pictures of the water** and still water are the icons of the natures (`picture` in `talk_texts`). One fades into the next in 1.5 s. The condition `chosen` asks which nature somebody has; a leaning counts as its first one.
- **The answer `nature`** opens the window of N on the leaf of the natures. It chooses nothing by itself.

## 56. Page: the three forms of Narai (agreed on 24 December 2026)

The page is `local/plans/narai-forms.md`: rewards, saving and what is seen are built from it by others. This section is the fight. **Every number is ours.** How he fights in the first form is as in [§15](#fight-a-narai-the-boss-that-learns-built-on-22-december-2026-to-be-played), step for step.

### The forms

| | First Form | True Form | Last Form |
|---|---|---|---|
| Opens when somebody in the group has won | | First Form | True Form |
| Health, blows | as in §41 | x 1.15, x 1.25 | x 1.3, x 1.5 |
| Rage after | 5 min | 6 min | 7 min |
| Phases | 100%, 50% | and 25% | 100%, 50%, 20%, 5% |
| Teeth of his ring | 4 | 4 | 3 |

Each form has all of the one before. What the table adds comes on top of the numbers below, and of what two or three players add.

### New attacks

| Name | Form | What | The answer |
|---|---|---|---|
| **The Shell** | True | At half of his health his armour gets up beside him: 200,000 health, Long Arms every 9 s. If it stands after 45 s he goes back into it, and has a tenth of his health back | Fell it in time |
| **Taught Blow** | True | His ring is full and nobody breaks it for 4 s: a circle of 6 yards under whoever added the last tooth, in the colour of the attack that he learnt. 1.5 s later 50,000. The ring is empty then | Break the ring, or get out |
| **Echoed Cross** | True, from 25% | The Cross of Light, and 2 s later once more, turned by 45 degrees. Both lie there from the start. Needle Star and Two Tides come after three quarters of the time | Stand between the lines |
| **Red Eclipse** | Last, from 20%, every 30 s | 3 s of darkness, then 400,000 to everybody further from him than 6 yards. Neither cover nor smoke helps. He begins when all are within 22 yards, or 10 s later anyhow | Into his shadow |
| **Last Lesson** | Last, at 5%, once | He winds up for 6 s, and then everybody falls, behind a pillar and hidden too. He waits for the end of his own Needle Star | Two different kinds of attack. Every spec has two: for the living weapon that heals **Pin counts as a burst** (the user, 25 December 2026). Pin still does no damage |

### Where it comes from

- **Taught Blow** and the ring: Mahoraga, *Jujutsu Kaisen*, who gets used to what strikes him and answers it ([Game Rant](https://gamerant.com/jujutsu-kaisen-mahoraga-adaptation-explained/), B). How many turns of the wheel that takes the sources do not agree on.
- **Forms:** Frieza, *Dragon Ball Z*, whose earlier forms hold his strength back and whose last is his true one ([Wikipedia](https://en.wikipedia.org/wiki/Frieza), B).
- **The Shell:** Orochimaru, *Naruto*, leaves his body like a snake its skin ([wiki](https://naruto.fandom.com/wiki/Orochimaru-Style_Body_Replacement_Technique), B). A skin that gets up and fights by itself was **not found**: that part is ours.
- **Red Eclipse:** the red moon of the Infinite Tsukuyomi, *Naruto*, takes whoever stands in its light, and whoever is under Sasuke's Susanoo is spared ([wiki](https://naruto.fandom.com/wiki/Infinite_Tsukuyomi_\(chapter\)), B).
- **Echoed Cross and Last Lesson:** no counterpart looked up or found. Ours.

### Tables, names and numbers

| What | New |
|---|---|
| Table `mission_forms` | id, mission, order, name, `opens`, `spell` (the passive), `rageMs` |
| `encounter_phases`, `encounter_moves` | `fromForm`, `toForm`: 0 is from the first, and up to the last |
| Table `encounter_helpers` | phase, class, name, `afterMs`, `beside` (5 yards), `limitMs` (45,000), `late`, `healPercent` (10), `fromForm`, `toForm` |
| Table `spell_stops` | spell, `kinds` (2) |
| `lessons` | `teeth` (3 in the last form), `brimMs` (4,000) |
| `lesson_kinds` | `taught`: the spell with which he strikes back |
| `spell_zones` | `turned`, in degrees |
| Class | `narai_left_shell` 15, reach and body as Narai in his armour |
| Spells | `narai_true_form` 600, `narai_last_form` 601, `taught_blades` to `taught_burst` 603 to 611, `narai_echoed_cross` 613, `narai_red_eclipse` 614, `narai_last_lesson` 615 |
| Phases | `narai_echo` 3, `narai_eclipse` 4, `narai_lesson` 5, `narai_left_shell` 6 |
| First use in a phase, not on the page | Red Eclipse after 5 s, and after 15 s below 5%. The Shell after 2 s. The rest as in the phase at 50% |

- **After the review of 25 December 2026:** `everywhere` in `spell_effects`; `allWithin` (22) and `waitsMs` (10,000) in `encounter_moves`. 22 yards: 3 s less 1 s to see it are 2 s, and the slowest body runs 8.16 yards a second. That is 16 yards, and 6 of shadow.
- **Falling together** (the user, 25 December 2026): if the last player and Narai fall in the same step, it is a win. So in every mission, see GAMEPLAY.md. Ours.
- **What Last Lesson wants is shown** by two places at his ring and at the end of his bar. The first kind fills one in its sign and colour. The same kind again falls off the other one, grey.
- **No key and no option.** The form is chosen at the gate (section 57). Alone, without a server, Studio's place for the other side takes a row of `mission_forms`: `studio fight empty_shrine 0 0 0 machine_melee narai_last_form`.
- **He goes back into his armour** with the same change as at half: 3 s in which nobody hurts him.
- **Breaking his ring** stops every cast of his, Red Eclipse and Last Lesson too, as it always did.
- **Shown to players:** the passive of a form is told to clients, though no other passive is, or a ring of three teeth would be drawn with four.
- **Computers** stand between the lines, run into the shadow, strike with a second kind when Last Lesson begins, and go for the Shell first. A weapon that has one kind in each shape changes its shape for the second. Below a tenth of his health the computer keeps the last change of shape for that, as it already kept its other buttons.

### Measured on 25 December 2026, after the review

Computers against him, four fights for each of the ten specs alone and for each of seven groups of two or three, stopped after 12 minutes. Won, of 40 and of 28. True Form and Last Form alone are measured again with 45 s for the Shell. First Form, which has no Shell, and the groups are from before that:

| Reaction | First, alone | True, alone | Last, alone | First, groups | True, groups | Last, groups |
|---|---|---|---|---|---|---|
| 0.3 s | 40 | 39 | 38 | 28 | 28 | 25 |
| 0.6 s | 40 | 35 | 34 | 28 | 25 | 26 |
| 1 s | 13 | 1 | 2 | 17 | 16 | 13 |

- **The living weapon that heals, alone**, twelve fights each, with 45 s for the Shell: 8 won against First Form, 5 against True Form, 4 against Last Form. With 30 s it was 8, 2 and none. A computer that sees after 0.3 s wins 11 of its 12 fights, after 0.6 s 6, after 1 s none. Last Lesson felled it in none of them.
- **The Shell stands for 45 s** instead of 30 s, for everybody (confirmed by the user on 25 December 2026). In 30 s the healing living weapon did 153,600 to it when the computer played it, 5,120 a second, so it needs 39 s for its 200,000. It now fells it in time in 12 of 24 fights: 7 of 8 at 0.3 s, 5 of 8 at 0.6 s, none at 1 s. The other nine specs were never too late in these fights.
- **The living weapon in melee and Last Lesson:** it had fallen to it in 3 of 8 fights against Last Form. That was the computer's fault: it struck with one shape and never changed for the second kind. Now it wins all 16 at 0.3 s and 0.6 s.
- Four fights are few, and computers are no people.

## 57. Page: what one takes home from Narai's forms (agreed on 24 December 2026)

The fight itself and the table `mission_forms` are section 56. A form is its number within its mission, from 1.

**What a fight gives.** All rewards are rows, never luck.
- **Marks:** one for each phase that one gets through, also when the fight is lost or one goes home earlier. Healing takes no phase back.
- **Helping:** two marks more for whoever wins beside somebody who had never won that form. Two who both win for the first time help each other.
- **Time:** from when the enemy comes until it falls. It counts only for whoever went alone. As fast as somebody else is not faster.
- **Titles:** kept with the form and how many friends went along. Gold is with one of `golden_vows` from the first step of the fight to the last. Every such vow is kept with its own number of friends, so that the sentence of the deed is about one fight. Gold can come later than the title. The first vow stands beside it until one chooses another.
- **Pieces** are saved in the same transaction as the deed. The Sole piece goes from hand to hand there, and its look with it. Whoever is in a fight or a match at that moment keeps the look until it is over, and then reads who has the piece now. It comes from one row and is never sold.
- **Rows that come later:** whoever has won the form before gets the title or the piece when they come the next time, or with their next win. A vow that they have won it with makes the new title golden too.
- **Won in the last step:** whoever goes home between the last blow and the end has won.

**Which form is open:** the first always. Another one as soon as anybody who goes along has won the one that opens it. It is asked again when the trip begins, with those who really go. A form that is shut is pressed into the paper without colour, and says which one opens it.

| Rows | Columns |
|---|---|
| `form_rewards` | mission, form, when (`won`, `vow`, `fastest`), gives (`title`, `golden`, `shadow`, `sign`, `item`, `spirit`), what |
| `mark_wares` | person, mission, form, price, item |
| `golden_vows` | talent |

**Rows now:** First Form gives the Shrine Collar (13), True Form the Shed Shell (14), Last Form The Coat That Learned (15), title 1 (gold with a vow), shadow 1 and sign 1, and the Horned Mask (16) to the fastest. Genta takes 12 marks of True Form for the Shell and 24 of Last Form for the Coat. A win gives 2, 3 and 4 marks; the Shell that gets up is no phase of its own. `golden_vows` holds five of the six vows of limits. The Overtime Vow and Learned Body are not built yet.

**Messages** (`protocol/deeds.d`): `ChooseForm`, `ChooseDeeds`, `BuyWithMarks` are wishes. `FormsKnown` is one's own, sent only when somebody in the party has won something or it changes, `FormWon` what a fight brought after it is saved, `Deeds` what a unit nearby shows (title, sign of the vow, form, friends, shadow, sign), in a match before the first round, `FirstWins` the wall and how many people of a thousand have what. `Question` and `MissionState` say which form it is.

**Saved** (`0011_deeds.sql`): `forms_won`, `deed_marks`, `titles_known`, `title_vows`, `deeds_worn`, `deed_items`, `form_fights` (the receipt), `first_wins`, `first_winners`, `sole_holders`. One fight is one transaction, which also writes `missions_done`. A mission without forms writes that row by itself, never both.

**Ours:** people are counted once an hour, what is open is looked at four times a second.

## 58. Page: what is seen of the forms of a great opponent (agreed on 24 December 2026)

The fight and the rewards have pages of their own. **Every name, number and key here is ours**, and all of it is rows.

**The finish** (`finishes`, one row for whoever falls). When nobody is left who can hurt anybody, the engine draws 3 s on a stage of its own: a black frame, the one who struck in front, up to three friends behind, one great cut through him and the world, and his ring breaks tooth by tooth. There is no scenery on it, so a wall can never be in the way. It is only a picture: nothing is sent, and the world goes on.
- Everybody stands there in the clothes that they wear.
- Escape ends it at once and does nothing else. Any other key ends it from 1.15 s, when the cut has been seen, and does what it always does. Only a new press counts, never a key that is held for walking.
- VICTORY and MISSION DONE wait until it is over or skipped, and then stand their whole time.
- He goes down on what is left of him: bent deep, with his head down (`sinks`, a row of the shared motions, in `sinksMs` 730). The camera comes slowly nearer until the end.
- Without shaking (`local/shake.txt` at 0) it is one still picture: no black frame, no lines, no movement.
- Columns: `class`, `waitMs` 350, `lastsMs` 3000, `blackMs` 120, `cutMs` 750, `breakMs` 1150, `eachMs` 260 for a tooth, `falls` (the motion he stands in), `style` and `behind` (rows of `art_styles`; the new one is `red_end`).

**The shadow** (`shadows`). Whoever has earned one and stands still for 8 s in the village has him rise behind them in 1.4 s, its eyes 2 yards higher than those of whoever it stands behind, and 1.1 yards behind them. A step, or a match, takes it away in 0.35 s. At most six at once, the nearest. It is almost black with a dark red outline, and its eyes glow.
- It never covers the view, whoever it belongs to: between the camera and one's own body it is 88 of 100 thinner, and from 5 yards to 2 yards from the camera it fades to nothing.
- Columns: `mesh`, `eyes`, `stance`, `whose` (whom it comes from, for its name in lists), `colour`, `thick` 0.88, `above` 2, `behind` 1.1, `stillMs` 8000, `risesMs` 1400, `goesMs` 350.
- **See-through bodies stay whole.** Horns, plates and outlines used to show through each other. Now the depth of all such bodies is drawn first and then only what is in front gets a colour, once (`render.shades`). The price: petals and flames behind a shadow are not seen through it.
- Measured with six at 1600 by 900: 1.2 ms more for a picture.

**The title** (`titles`: `name`, `deed`). Who has won Last Form may wear Taught by Narai. Where nobody fights it stands under the name; in a fight only the name is seen. Behind a wall there is no title.
- Plain: thin, quiet letters. **Gold:** broad brushed strokes with a sweep of the brush under them, and the sign of the vow beside them (`vow_signs`: `talent`, `name`, `picture`, `limit`). So it is known by its shape alone.
- The six signs, drawn by `apps/cook/icons/vow_signs.py`: Bare Vow, a shield struck through; Spoken Vow, a mouth and its voice; One Form Vow, one stroke; Lone Vow, one within an open ring; Overtime Vow, an hourglass that has not begun; Short Life Vow, a candle that is nearly down.
- **Pointing at somebody** says the title, how many people of a thousand have it, the deed, with how many friends, and the limit.
- **Before a round** name and title stand across the lower part of the screen for 1.5 s, from 4.5 to 3 s before it begins. Opponents are seen above them. The letters rise one after the other. At most four people: opponents first, and gold before plain. While names or rings are shown, the red number of the count is half as large and stands at 0.19 of the height instead of 0.34.
- **Not before a duel.** Its count is 3 s and the names need 4.5, so nothing is shown there. That is meant.

**The mark** (`signs`: `whose`, `teeth`, `reach` 0.48, `height` 1.75, `behind` 0.35, `lastsMs` 3000). The same ring with teeth as behind Narai's head, small and without its dark middle, stands behind the head of whoever earned it in the last 3 s before a round. It comes and goes tooth by tooth.

**What I show** is a new line in the menu of Escape and a window: titles, shadows and rings that one has, one of each kind or none. Its last line, "I see the shadows of others", turns all shadows off for one's own eyes (kept in `local/shadows.txt`). Shadows and rings are named after whoever they come from: Shadow of Narai, Ring of Narai.

**The sheet at the gate** shows three seals under his mask: open, won, or shut with what opens it. The line at its foot names the place that it speaks of, and who asks for it if nobody has taken it on. The boss's bar says the form's name.

**What is new** (`deed_texts` has all words): a dark strip once, 0.5 s in, 9 s, 0.8 s out. A click takes it away. While MISSION DONE, the sheet, a question or "What I show" is there it waits and loses no time. It has up to ten lines, items and spirits too.

**The wall** (`winner_walls`: `map`, `position`, `facing` 160 degrees, `reach` 16, `title`) in Tomoshibi says who won each form first. It is a board in the world: whoever stands before it hides it, and its back is bare. Nobody yet, if nobody has.

**His four pieces of clothing** (seen and agreed to by the user on 24 December 2026) are meshes on the joints of every body: `shrine_collar`, `shed_shell`, `coat_that_learned`, `horned_mask`. The page of items owns how they are worn: its table `clothes` names the mesh for each look.
- The Shed Shell brings its own dark sleeves, because the body is not drawn under it.
- Below the knee the coat moves with the calf, so a heel thrown up behind takes the cloth along instead of coming through it.
- The paper on the collar hangs in three clean folds.
- What a body has of its own on its back (cannons, tentacles, a tail) comes through the coat. It is not hidden.
- What a body has of its own under them (skirts, belts, a tail, long hair) is hidden, by the column `hides` of `clothes`. The collar and the mask hide nothing: hair falls over them. The wings and blades of the living weapon are weapons and stay.

## 59. Page: duels where you stand, with a flag (asked for by the user on 24 December 2026)

Duel in the street, as in WoW, with fresh cooldowns. Built. What is not WoW's is ours, a first version, and not tried by the user.

### What the player does

1. **/duel** with somebody as target, or /duel and a name, within 10 yards. On the training ground (within 40 yards of its middle) one fights in the ring, as before.
2. **Anywhere else in Tomoshibi** a flag comes down between the two as soon as somebody is asked. After a no, or 60 s, it goes away.
3. **Yes: both stay where they stand.** Health, power and every cooldown are fresh, and nothing is left on them. 3, 2, 1, FIGHT!
4. **More than 50 yards from the flag** one reads "Return to the flag" and has 10 s to come back within 40. Otherwise one has fled.
5. **Whoever would fall stays at 1 health,** kneels, and has lost. **/forfeit**, /yield or /concede gives up.
6. The flag falls towards the loser, and everybody reads who has defeated whom, or who has fled. After 3 s both are whole again, where they stand then.

You see the people around you, paler and without plates, and thin where they would hide one of the two. What they put on the ground is pale too. You cannot choose or reach them, and they cannot reach you. You do hear each other: 25 yards for /say, 300 for /yell, at the ring too.

### Names and numbers

| What | |
|---|---|
| Area, its kind, its mode | flag_duel (21, 7, 5). New way in: `flag` |
| Longest duel, healing | 5 minutes, then nobody has won. Healing grows weaker as in the ring |
| Column of areas | `flagDuels`: Tomoshibi yes |
| Column of match_modes | `yields`: whoever would fall stays at 1 health and is out. For any mode, not only duels |
| Table `match_borders` | mode, leaveYards 50, returnYards 40, awayMs 10000 |
| Table `duel_places` | area, ground, within, atOnce, apartYards. Ring: marker `ring`, 40, 1. Flag: 4 at once, 20 yards apart |
| Messages | DuelFlag 80, DuelBorder 81, Forfeit 82. A flag `yielded` in where somebody is. SocialResult flagTaken 55, isHidden 56 |
| Table `duel_texts` | the three sentences at the end |
| Motion | `kneel` |
| Chat | /forfeit, /yield, /concede: all three are WoW's |
| Rest | countdown 3 s, back after 3 s, WoW's 10 yards to challenge |

### Decided while building, not on the page of the user

- **duel_places** and the marker `ring`: something has to say which ground belongs to the ring. If one of the two stands outside it, they get a flag.
- **The flag counts towards the four** from the question on, and it stands with whoever asked when there is a wall or nothing in the middle.
- **Whoever walks more than 40 yards from it before the yes** is too far away.
- **/forfeit while somebody is asked** takes the challenge back, or is a no. After either one waits 10 s before asking the same person again. While it counts down one has lost at the first moment; in WoW the duel is called off. In the ring it does nothing.
- **Both fall in the same moment:** nobody has won. In WoW the first one loses.
- **After the duel** one stands where it ended only if that place is ground with nothing solid in it, and otherwise where one stood before it. The server moved them there itself, so nobody gets through a wall.
- **A lost line** is as in the ring: the body stays, and one can come back.
- **VICTORY and DEFEAT** are small and at the upper edge where one yields, so that one sees the loser kneel.
- **Places of whoever is seen across the edge of a duel** are told by the clock of the village, since that of a duel stands still before and after it.
- **Numbers of units** from 2000 on are the people around, for whoever duels. Each duel has ten numbers of its own.
- **Two of the same class:** the second half of the cloth is lighter. **The border** is drawn where one has to come back to once one is outside.

### Read, and where they disagree

- **50, 40 and 10 s:** TrinityCore and cmangos. vmangos has 75 and 70 and says itself that this was changed.
- **The end:** all three end it when a blow would leave 1 health or less. Ours only when somebody would fall, as the page says. A blow that leaves exactly 1 goes on.
- **Whoever hides** cannot challenge, as in WoW ("You can't start a duel while stealthed").
- **Kneeling:** WoW's spell 7267, for whoever is beaten or gives up, and not for whoever flees. The same here.
- **A missing flag** counts as fleeing in cmangos and vmangos, and not in TrinityCore. Ours cannot go missing.
- **Fresh health and cooldowns** are a setting in TrinityCore that is off. The user wants them.

### Counterpart

The duels of *Sword Art Online* (B): one challenges, the other accepts, it counts down, and it ends before anybody dies. In *One Piece* two crews agree on a [Davy Back Fight](https://onepiece.fandom.com/wiki/Davy_Back_Fight) (B), with flags as the stake. **Not confirmed:** a scene in which a banner is planted between two who then fight.

### For the user to say

Should /forfeit work in the ring too? Is it right that the people around you are pale? Later: a list of wins, a stake, two against two, duels while one waits for a match.

## 60. Worlds that players build: rules, server, saving and messages (agreed and built on 24 December 2026)

The page that the user agreed to is `local/plans/inner-world.md` in the branch burst. This is what the server does of its first test. The client has a page of its own.

### What the player can do

- Go to their own world with `/home` or through the red door in Tomoshibi, west of the last house south of the street. `/visit name` leads to a friend's, also when the friend is not there. The door on the island and `LeaveArea` lead back to the village, to where one stood, or before the red door.
- Place, change and remove up to 200 pieces at once. **All of them or none.** Undo and do again, 100 steps, as long as the world is open.
- One undoes only one's own steps. When somebody else has changed one of the pieces since, that step stays as it is and is forgotten, and the one before it can be undone.
- The owner can undo **everything that a guest did**, at once: also when they are friends no more, when the guest has left, and after the world was closed and opened again. No time limit. What the owner has changed since is the owner's and stays, and what another guest has changed since can be undone after that one's. It is then a step of the owner, and the guest cannot do it again. Of what guests took away, 5,000 pieces are remembered; those that the owner had built are forgotten last.
- Whoever stands where something solid appears is put on top of it or beside it, whichever is nearer, and never through what stood there before. Is no room found within 12 yards, or does one fall out of the space, one stands where one came in, and if that is built over, on top of it.
- The owner chooses who may come: nobody, friends, or only named friends, and who of them may build. At first all friends may look. Only friends come in at all. All reasons against a visit are told in the same words. The owner always finds room, so there are 11 guests at the most.
- After a match, a duel or a mission one is in the village.

### Names

| | |
|---|---|
| Map | `inner_world` (7): 60 by 60 yards, markers `start` and `door`. In Tomoshibi the markers `world_door` and `world_back` |
| Area kind, area, gates | `inner_world` (8) with the new entry `door`; `inner_world` (22); `world_door` (2), `world_home` (3) |
| Tables in `data/maps` | `world_things` (60, in six groups: frame, home, nature, shrine, machine, strange), `world_solids` (their boxes, ramps and columns), `world_moods` (`red_moon` 1, `deep_water` 2, `white_void` 3), `world_rules` |
| Tables of the database | `worlds`, `world_pieces`, `world_builders`, `world_guest_work`, `blueprints`, `blueprint_pieces`, in the step `worlds` |
| Messages | To the server `VisitWorld`, `PlacePieces`, `ChangePieces`, `RemovePieces`, `Undo`, `Redo`, `SetRights`, `SaveBlueprint`. To the client `WorldBegins`, `WorldPieces`, `PiecesChanged`, `BuildRefused`, `WorldRights`, `Blueprints`. Both ways `SetMood` |

### Numbers

All ours. In `world_rules`: 1,500 pieces (section 78; 1,000 at first), 100 steps, 20 blueprints, 20 changes a second (a group is one), size 0.1 to 10, 12 colours, a space of 300 by 300 by 120 yards, saved 3 s after a change, closed after 60 s, 1,000,000 triangles by cell (`solid`), 4,000 of them in one cell (`solidInCell`), 5,000 pieces remembered (`remembered`). In code: 200 pieces in a group and 50 named friends (the wire), 100 pieces in each part, 12 yards to be put aside in 12 distances and 9 directions, 25,000 triangles by cell for one more change, 100,000 made in one step before the next changes wait.

A place is in hundredths of a yard, a size in hundredths. A turning is three 16-bit numbers: the axis times the tangent of a quarter of the angle.

### How a change becomes solid

The island's map stays as it is. Over it lie blocks of 16 yards, and a change makes only those anew that it touches. A test makes 400 pieces and 300 changes, compares the blocks with those made at once from the end result, and walks 60 s over both: every step is the same to the last bit. Without blocks nothing in the old maps is different.

Measured on this computer, a release build, things of all kinds at random. Loose: over the whole island. Dense: all within 20 by 20 yards.

| Pieces | One piece changes, on average (worst) | 200 at once | The whole world when it opens |
|---|---|---|---|
| 1,000 loose / dense | 0.24 (1.4) / 0.53 (1.6) ms | 2.8 / 2.7 ms | 12 / 6 ms |
| 2,000 loose / dense | 0.39 (2.9) / 1.2 (4.1) ms | 3.9 / 4.1 ms | 14 / 15 ms |
| 4,000 loose / dense | 0.75 (3.2) / 2.4 (7.7) ms | 6.8 / 7.0 ms | 27 / 35 ms |

A step of the server is 16.7 ms, and all changes of one step are made solid together. A step of one person who walks costs 0.1 to 0.3 ms in a loose world and up to 0.9 ms in the middle of a dense one, so twelve in a very dense one are the first limit. 2,000 are possible for the solid side; 4,000 need a look at that first.

### However much somebody heaps up

The cliff was one box when this was measured. Since section 61 it is four, which follow its shape, and counts as 4,736 instead of 3,612 at ten times its size, so fewer fit.

Pieces turned at random within 2 yards of one place (pillars and pots within 1), measured in the same way on 25 December 2026. Before: everything was let in, whoever stood in something new was tried at up to 624 places, and twelve walked inside the heap. Now: as many as the limits let in, and nobody stays inside one, so the twelve walk about beside it and against it.

| Heap | Let in | Twelve are put aside: before, now | Twelve walk, one step: before, now (worst) | Memory: before, now |
|---|---|---|---|---|
| 1,000 cliffs | 638 | 14,100 / 0.6 ms | 298 / 0.3 (0.5) ms | 4 / 5 MB |
| 1,000 cliffs, ten times the size | 29 | 27,900 / 0.2 ms | 308 / 0.1 (0.2) ms | 323 / 20 MB |
| 200 walls, ten times the size | 200 | 7,200 / 0.7 ms | 92 / 0.7 (1.5) ms | 9 MB now |
| 1,000 walls, ten times the size | 330 | 34,500 / 0.9 ms | 472 / 0.9 (2.8) ms | 28 / 15 MB |
| 1,000 pillars | 169 | 13,100 / 0.5 ms | 472 / 1.2 (3.5) ms | 9 / 5 MB |
| 760 pots of 0.15 yards | 252 | 1,400 / 1.8 ms | 12 / 0.5 (3.3) ms | 2 / 3 MB |
| Dense as above, 1,000 | all | 655 / 0.8 ms | 6.9 / 1.7 (2.6) ms | 7 MB now |
| Loose as above, 1,000 | all | 0.7 / 0.7 ms | 0.7 / 0.3 (1.2) ms | 7 MB now |

The worst that was found for walking: a passage as wide as a body between 660 walls that each stand a little farther in than the one before, 3,300 triangles in one cell: 0.7 ms for twelve, 7.8 at worst. A world as heavy as it may be is made solid anew in 9 to 16 ms, and then rests for up to 10 steps. **What decided the two limits:** `solid`, 1,000,000: the cliffs of ten times the size, with which one step may not take longer than a step has. `solidInCell`, 4,000: that passage, against the dense world, which has 1,359 and must stay possible. A piece turned askew counts by its box, so large pieces that lean cost most: 276 cliffs of ten times the size fit when they stand straight, 29 when they lean.

### Not in it

The client, more moods, the workshop of public blueprints, and saving the steps to undo.

## 61. The tool for a world of one's own, its things and moods (built on 24 December 2026, for the user to try)

From the plan for the inner world, only its test. The rules and the server are section 60. **WoW has no such thing**: every number here is ours.

**What it is:** a body that stands still, a view that flies, and a window with pictures. `/build` or **Build** in the menu opens it, where one may build. No key opens it. A match that calls ends it.

- **Few things at first:** the things at the right, five buttons at the foot (Undo, Redo, Keys, Done, World), and one line at the top that says what one can do next. Every line is gone after 25 seconds in all. With something in the hand the colours come, with something chosen Move, Turn, Size, Copy, Remove and Numbers. World, Numbers and Keys open at the left, one at a time. Drawn in the ink of the fight.
- **After placing** a thing is chosen and the hand is empty. With Ctrl another one stays in the hand.
- **Blueprints** have pictures. A click on one takes it, whatever is chosen. Only an empty place keeps what is chosen. The small x empties a place at the second click.
- **Names, chat, questions and red errors** stay visible while one builds, and one can write and answer.

- **Things:** 60 of our own simple shapes, in six groups: Frame, Home, Nature, Shrine, Machine, Strange. Shapes are rows of `thing_pieces` named `world_…`; `world_thing_looks` says name, shape, first colour and words to search for.
- **Moods:** Red Moon, Deep Water, White Void. Each has twelve colours and one that glows (`mood_colours`), a light and sky (`daylight`) and something in the air (`drift`). `world_mood_looks` joins them. A piece keeps the number of its colour, so another mood paints the whole world anew.
- **Keys while building, all shown on the screen** (`build_keys`): W A S D fly, E and Q rise and sink, Shift faster, right mouse looks. 1 2 3 move, turn, size. R a quarter turn, a ring 15°. The wheel goes nearer and farther. G grid, H edges, V solid. F go to what is chosen. Ctrl-click choose or place more, Ctrl-C copy, Ctrl-Z and Ctrl-Y undo and redo, Delete, Tab the window, Escape puts away and then ends.
- **Snapping:** grid 0.25 yards, turning 15°, and an edge or top of another piece that is closer than half a step wins over the grid. Low on the side of another piece both stand on the same floor. Typed numbers are taken as they are.
- **With a server:** one's own change is seen at once and taken back if refused. When somebody else changes a piece that one is dragging, the drag goes on with their colour or size. The owner has a small window for who may come and who may build, to undo all that somebody did, also when they are gone, and to send guests home. Capitals in names do not matter.
- **Chat:** `/home`, `/visit name`, `/build`.
- **The door:** a red door frame in a street of Tomoshibi (`red_door`).
- **New widgets:** `build`, `buildCell`, `buildTools`, `buildChosen`, `buildColours`, `buildColour`, `buildNumbers`, `buildKeys`, `buildKey`, `buildWorld`, `buildMood`, `buildHint`, `buildRights`, `buildFriend`, and `menu_build`. New colours: `buildX`, `buildY`, `buildZ`.

| Drawn with 12 people, 1600 by 900, RTX 4060 Ti | A picture takes | Pictures a second |
|---|---|---|
| 1,000 pieces | 4.2 ms | 240 |
| 2,000 | 6.2 ms | 161 |
| 4,000 | 10.2 ms | 98 |

**Keep it if** a world of half an hour looks like our game and one wants to go on. **Change it if** one fights the handles, or all worlds look alike.

## 62. Four long controls (approved by the user on 24 December 2026)

The user asked whether a damage dealer and a healer can keep the other healer out while they kill the partner. Today they can not: stuns last 2.5 s, the only silence 3 s. All numbers are first versions, ours and not tested.

### The four
| Class | Name | What one sees | Length | Ends early | Counterpart |
|---|---|---|---|---|---|
| Curse user | **Sleep** | One word, and the enemy falls asleep standing | 8 s | Any damage | Inumaki's "Sleep", *Jujutsu Kaisen* |
| Living weapon | **Swallow** | The arm becomes a mouth and closes round the enemy | 8 s | Any damage tears it open | Gluttony swallows Ed and Ling, *Fullmetal Alchemist: Brotherhood* |
| Machine body | **Blackout** | The enemy's senses are shut off, their picture flickers and stands still | 8 s | Any damage starts them again | Implants hacked and switched off, *Cyberpunk: Edgerunners* |
| Psychic | **Stone Prison** | Rubble flies in and closes to a ball | 5 s | Nothing. Whoever is inside takes no damage and no healing | Tatsumaki shuts Apollo in a ball of rubble, *One-Punch Man* |

Counterparts looked up by web search, in summaries, mostly fan wikis. That pain ends an illusion is also a rule of *Naruto*.

**Who has it:** casters and healers, seven specs. The three melee specs do not: they have their stuns and stay at their target.

### Rules for all four
| | Ours | WoW 3.3.5a |
|---|---|---|
| Cast | 1.5 s, standing, can be interrupted | Polymorph and Cyclone 1.5 s (to be read from WoW's data) |
| Range | 25 yd, needs sight | to be read |
| Cooldown | **25 s** | none |
| At one time | one enemy for each caster, a new one ends the old | the same |
| Damage over time | also wakes: whoever puts marks on the healer can not put them to sleep | the same |
| Health while asleep | does not come back | Polymorph heals quickly |
| Repeated | **one group for all four:** full, half, a quarter, immune; 15 s | Polymorph and Cyclone are in **different** groups (TrinityCore and AzerothCore) |
| Escape | Break free, Reboot, Ghost and Decoy end it too | the trinket |
| Cleansing | magic, a friend can take it off | Polymorph yes, Cyclone no (to be read) |

One group instead of WoW's two, because two together would keep somebody out for about 21 s before any stun.

### What it gives
Two enemies with it, on one healer: 8 + 4 s, with two stuns of 2.5 and 1.25 s about **16 s** if nothing goes wrong. An escape, an interrupted cast, a wall or one careless blow over a wide area cuts it short. The 25 s make a second round impossible at once.

**It must open a window and not win by itself.** Measured before the user plays, two against two between computers:
- With a control on the healer and no great blow, the partner should live.
- With control and the great blow together, the partner should die unless they use a defence.
- The side that controls first should win no more than 60 of 100.

### What has to be built
- **Rules:** a new control "helpless until hurt" (AuraBreak.damage exists), one that also shuts out damage and healing (schoolImmunity exists), a diminishing group `lost`, and the escapes also end it.
- **Spells:** `curse_sleep`, `living_weapon_swallow`, `machine_blackout`, `psychic_stone_prison`.
- **To see:** each of the four at a distance, time left over the head and on the focus frame, a sound for the caster when it ends.
- **Focus:** works with the macros that exist. No new default key.
- **Computer players:** use it on the one who is not being attacked, do not hit whoever sleeps, and interrupt it.
- After the fillers are joined, since the same rows are changed.

### What was read, and what differs from the page
WoW's own rows (Spell.dbc 3.3.5a), and TrinityCore 41e42a9 and AzerothCore ad589e5. No approved number was changed because of it.

| | Polymorph 12826 | Cyclone 33786 | Ours |
|---|---|---|---|
| Cast | 1.5 s; a step or an interrupt ends it, blows delay it | the same | the same |
| Range | **30 yd** | **20 yd** | 25 yd |
| Cooldown | none | none | 25 s |
| Length | 50 s, on players 10 s | 6 s | 8 s, the Prison 5 s |
| Kind | magic | none, nobody can cleanse it | magic for all four |
| Ends early | any damage | nothing | as on the page |
| One target at a time | yes | yes | yes |
| Must look at the target | **no** | **no** | no |

- **Damage that a shield takes whole wakes too** (`Unit::DealDamage` in both).
- **While it lasts only a way out works,** not what is made for stuns (`Spell::CheckCasterAuras` in both): Cocoon does not.
- The healing of Polymorph is not in its row; both emulators add it in code. We have none, as the page says.

### How it was built, ours and not on the page
- **Button:** `=` (place 12) for all seven specs. It was free on every bar, so nothing moved.
- **Not an opening:** a great blow does not count for more on somebody who is lost, or the Sleep would only be a longer stun.
- **Control and the Empty Vow** make it shorter or longer, as with every control: 3% for each point away from 5.
- **Global cooldown** 1.2 s, as our other casters (WoW 1.5 s).
- **Whoever strikes a sleeper does not throw or pull them:** they were held when the blow struck, as with stuns.
- **Stone Prison:** marks and bleeding inside run on and do nothing. What would use up marks is told "immune" and uses up nothing.
- **Narai** cannot be put to sleep, just as nothing stuns him then.
- **Paper Doll** ends it, as it ends a stun like Decoy.
- **To see:** a moon, a bubble at the nose and letters (Sleep); a head of teeth and eyes that chews (Swallow); a dark screen in which the picture stands still (Blackout); a ball of stones over the ground (Stone Prison). A strip on the victim's screen says what holds them, how long, and what ends it. When it ends early, both see the broken word and hear a sound.
- **Computers** use it only when there are at least two enemies, on the one whom nobody attacks, who does not bleed and does not stand where a blow is about to fall, for at least half its length. They stop such a cast, take it off a friend, and wait with a wide attack beside a sleeper.

### Measured, two against two between computers (24 December 2026)
- **Who controls first:** in four pairs against the same pair, 100 fights each, the side whose control held first won **213 of 398**, 54 of 100. The limit was 60. One pair lies above it: 62 for the machine's caster with the curse user's healer; the others 46, 53 and 53. Chance alone moves all four together by about 5 and one pair by about 10 either way.
- In eight unequal pairs, 20 fights each before and after, five changed by 3 wins or fewer, the others by 4, 5 and 7.
- **Fights are 6 to 36% shorter** in seven of twelve pairs, and 2 to 21% longer in five.
- **Computers get out too well:** with a curse user as healer on the other side nearly all are cleansed or escaped (3.2 of 3.3 in a fight), between the other pairs a third to nine tenths. People will be held longer, so 54 can become more. Measure again after people have played.
- **The partner, alone while their healer is lost for 8 s and then 4 s, 112 tries each:**

| Partner begins at | Attacker's great blow | Partner does nothing | Partner fights back and defends |
|---|---|---|---|
| all health | no | 0 fell | 0 fell |
| all health | yes | **16 fell, all to the curse user's melee** | 11 fell |
| 70% | no | 16 fell | 13 fell |
| 70% | yes | 43 fell | 32 fell |

**So half of what the page wants is not there.** Without a great blow the partner lives. With one they should die unless they defend, and from full health only the curse user's melee does that. The great blows of the machine's caster and the curse user's caster are not in these numbers: the computer did not use them in time.

**How often it lands.** In 224 fights of 60 s with all four fighting, 590 casts were begun and 161 held. Of the rest, enemies interrupted 151, 112 casters were thrown or pulled, and 87 stopped by themselves because somebody had begun to hurt the target. People meet the same: 1.5 s of standing still is long in a fight. Before the review computers also broke off when their own enemy went out of sight, feinted with it, and woke 18 sleepers themselves; now 1. When it was ready and not used, their friend was mostly fighting that very enemy: two computers do not agree on one.

**A cleanse** takes the two newest magic effects, so two newer ones hide Sleep from it. WoW draws lots instead (`EffectDispel` in both). Ours stays newest first, as GAMEPLAY.md says.

Proposals, for the user to decide, nothing is changed: leave it, so that one wounds the partner first and then controls the healer; or make the great blows of the other specs stronger.

## 63. The spellbook by what an ability is for (agreed on 24 December 2026)

P opens one page. The abilities stand under seven headings, in the same order for every class. A heading with nothing under it is not shown. The book is as high as its class needs, and no wider than before.

| Heading | The question | For example |
|---|---|---|
| **Attack** | What do I press all the time? | Cut |
| **Burst** | What sets up or lands the big kill? | Execute |
| **Control** | How do I stop them? | Seal |
| **Defence** | How do I survive or break free? | Guard |
| **Movement** | How do I get to them or away? | Chain |
| **Healing** | How do I save a friend? | Mend, only for healers |
| **Always active** | What works by itself? | the vow and passive talents |

- **Each ability stands once,** under its main job. An attack has no cooldown. Damage with a cooldown is burst. What brings an enemy near is movement.
- **Small signs** say what else it does. Point at one to read it: "Haul also takes you somewhere else, or brings the enemy near."
- **The combo light.** Point at an ability. What comes **first** gets a whole frame with an arrow out and "Use this first". What comes **after** gets only corners with an arrow in and "Then use this". One that does both gets both, and "First, and again after".
- At most **five** light up (ours), the closest first. A talent that you have not chosen lights nothing.
- **The ability of a talent that you do not have** stands in the book too, clearly paler, with "Talent, not yours yet" under it, also while a chosen talent has not opened. It cannot be used from there or dragged to the bar. The talent has the same name as the ability. No technique gives a new ability today: each changes one that you have. (Added after the review.)
- **"As It Is" is not in the book.** It is no vow: it is the choice to have no technique (section 43), and it does nothing by itself. All five vows are shown when they are yours.
- Not changed: the action bar, the keys, the options.
- **With spirits and natures** (added when the branches were joined): the nature stands under what is always active. A button that a spirit borrows from another class is in the book only while you wear the spirit. The window is 36 higher than the middle (ours), since the longest book now has one or two more lines.

**Read from the rules:** what needs the other's aura or place; what changes, frees or strengthens the other's button; a stun before a blow that is great on somebody open; what fills the power that the other empties; what leaves the marks that the other uses. What helps more than three abilities (ours) sets up none of them.
**Four links have a row,** because no rule says them: Tether before Lunge and Launcher before Vent (the distance), Circle before Command (its damage), Gravity before Meteor (nobody gets out of it).

| New | What it is |
|---|---|
| `spell_categories`: `spell`, `category`, `also` | One row for each ability and each form. The game does not start if an ability of a player has none. WoW's Rogue and Mage have rows too, in `data/look` |
| `spell_combos`: `first`, `then` | The four links |
| `category_looks`: `category`, `title`, `question`, `sign`, `also` | The words and the picture of each heading |
| `attack`, `burst`, `control`, `defence`, `movement`, `healing`, `always` | The categories |
| `bookHeading`, `bookAbility` | Two screens in `widgets`. A heading is 22 high, an ability 190 by 38 with an icon of 34, a sign 13. The signs follow the title, at most three: the game does not start if an ability with its forms would need a fourth |
| `spellbook_missing` | The words under what you do not have. `alpha = 0.4`: how much is seen of its icon, title and signs (ours) |
| `sign-*.rgba` | Nine small pictures, drawn by `apps/cook/icons/book_signs.py` |

**Change it if** an ability stands under a heading where you would not look for it: that is one word in its row.

## 64. The machine moves as a machine (a trial, agreed on 24 December 2026)

**Approved** by the user on 25 December 2026, who had seen the films. Not played yet.

Only the picture. No damage, speed, range or reaction time is another, and the place on the ground is never late.

**1. The melee machine has movements of its own.**
- **It stands** wide and low with a straight back and fists half raised. Its breast goes up and down like a slow piston: one stroke in 2.4 s.
- **It runs** more upright than others, with its shoulders against its hips. Each step hisses.
- **Weight:** the hips follow the feet 0.15 s late and slide on when it stops, by at most 0.17 yards. If it feels slower, take this away first: `weightMs = 0` in `class_bearings`.
- **Heat:** from 50 it stands lower and shakes a little, more from 75. At the alarm its head hangs. The steam at its back from 50 was there before.

**2. Whoever is hit shows it, whatever class.**

| | When | What | How long |
|---|---|---|---|
| Light | under 5% of all health | head and shoulder | 0.2 s |
| Heavy | 5% or more, or any critical blow | the whole upper body turns away, one foot catches it | 0.4 s |
| Thrown | a throw, a pull or a blow against a wall | the body bends round the blow, and hangs while the stun lasts | 0.66 s, or the stun |

- From the front, the back and both sides. A heavy one at most every 0.8 s; what comes sooner is light.
- A harder blow takes over from a small critical one that came just before, as the same heavy one, so that the great blow is seen.
- It stops no ability and moves nobody. It is gone within 0.08 s when the player strikes or walks, a throw as well as the others: whatever the player does next always wins. Whoever is carried or stunned by the rules can take no step before that ends. Over an ability that already runs one sees 55% of it.
- **Changed with it:** a great blow no longer slides the body up to 1.6 yards in the picture. The body stays where the rules have it. The view widens as before.

**3. A clear shape before a great blow.** Pile Bunker: the fist far behind. Shock Palm: one knee up, the open hand beside the head. Launcher: low, a fist on the ground. Core Shot: the breast open, both arms torn back. The shape is there 0.1 s before the end, and holds. Nothing takes longer.

| New | What it is |
|---|---|
| `class_motions`: `class`, `motion`, `mesh`, `clip`, `groundSpeed`, `loops` | Clips of a class's own instead of the common ones |
| `class_bearings`: `class`, `aura`, `weightMs`, `sink`, `shake`, `nod`, `step` | How a class carries itself, and with which of its auras. `step` is a sound |
| `hit_reactions`: `force`, `share`, `restMs`, `lean`, `twist`, `head`, `shoulder`, `sink`, `sway`, `step`, `slump`, `riseMs`, `holdMs`, `fallMs` | The three rows `light`, `heavy` and `thrown` |
| `aimHaul`, `aimPalm`, `aimRam`, `aimCore` | The four wind-ups in `motions` |
| `aimMarker = end` | In `spell_motions`: the clip runs with the wind-up and stands in its last pose |
| `machine_moves.mesh`, `piston.wav`, sound `piston` | Our own clips and the hiss |
| Gone from `body_strains` | The row `light` and the column `back` |

**Change it if** one cannot see any more what the opponent does, or the machine feels slower to play.

## 65. Page: forging a piece of one's own (agreed on 24 December 2026)
You design a piece of clothing with Tetsu, the smith of Tomoshibi: shape, material, two colours, a sign and a name. **No damage, no health, no luck, no failing, no collecting, no trade.** It is free, and as often as one likes.

- **Shapes** (`forge_shapes`): Long Coat (body), Mantle (back), Half Mask Plate (face). Each is one kind of item: `forged_coat` 17, `forged_mantle` 18, `forged_mask` 19, quality Named, without a look of their own.
- **Materials** (`forge_materials`): Road Cloth, which everybody has; Lantern Paper, for The oil cart; Learned Shell, for Narai's True Form (`form_rewards`, with the new word `material`). Known for good, never used up. **Nothing is saved for this:** what one knows follows from the missions and forms that one has won. So whoever won before there was a forge knows it too, and it comes in the same transaction as the win. The table `materials_known` of the page is not needed.
- **Looks** (`forge_looks`): shape and material say which of the nine looks 115 to 123 a piece has. The look belongs to the piece, and no other can show it. A forged piece may show another look that one knows, as any piece may. Then nobody sees its colours.
- **Colours** (`forge_colours`): 12, one for the cloth and one for the edges. Ink, Ash, Bone, Blood, Ember, Gold, Earth, Moss, Sea, Indigo, Violet, Blossom: which ones, and their names, are first versions of ours.
- **Signs** (`forge_signs`): Eye, Moon, Flame, Wave, Lily, Gate, Fang, Star, or none.
- **Name:** at least 3 letters and at most 24 signs with the spaces, the letters of names of characters, single spaces, no letter three times in a row, none of the names that staff may have and none of our own items: those are compared without spaces, accents and look-alike letters, so "Ad min" and "Game Master" are refused too. The name of a person is compared in the same way. **Rude words are allowed** (the user, 25 December 2026): there is no list and no filter for them, and reporting a player stays as it is.
- **At most 20 forged pieces** for each person (`forge_rules`). One more needs a free place in the bags.
- **Made anew** a piece stays the same piece with the same maker. Everything but its shape can change. **Melted** it is gone and gives nothing back.
- **Black until it is first worn.** From then on it has its colours for good.
- **For a friend:** the friend must know the material. The piece is theirs, and it says who made it for ever. Once it is saved, the friend reads in the chat "Mira forged Night Rain for you. It is in your bags." (`forgedForYou`, the user's yes on 25 December 2026).

**How others see it:** the look, and one number for each piece with colours (`game/colouring.d`): cloth + 256 × edge + 65,536 × sign + 16,777,216 × place. It says nothing of forging, so dyed clothes can use it too. 0 means the colour that the mesh brings.

**Saved** in the schema step `forge`: the table `forged`, one row for each piece, which goes with it. New reasons in `item_transactions`: `forged` (also made anew) and `melted`. Both may happen again and again, so `item_gifts` does not count them. What saves it refuses a forged piece that changes in any other way. An administrator takes a name away with `update forged set name = '' where item_id = …`, while its owner is not there. Then it is called after its shape.

**The messages** (`protocol/forge.d`, 140 to 145): `Forge`, `Remake`, `Melt` and `OfferForge` to the server, `ForgeKnown` and `ForgeOffer` to the client. What came of a wish is an `ItemAnswer`, now also `tooFar`, `takenName` and `tooFast`. Two of these wishes in a second are taken, a third is answered with `tooFast`, and the line only ends at more than ten (ours). A friend is asked with the `Question` that also asks into a party (`QuestionKind.forge`), so the `AnswerForge` and `ForgeAnswer` of the page are not needed. What becomes of an offer has words of its own (`forgeDeclined`, `forgeBusy`, `forgeTooFar`, `forgeYourself`). `Belongings` says of a forged piece its design, its maker and whether it is still black, for at most 32 pieces.

**The server asks for:** somebody with `forges = true` in `people` within reach of a talk, calm, a known material, colours and a sign that exist, an allowed name, a free place, and fewer than 20 pieces.

**The colours on the body:** each mesh says which of its colours are cloth, edge or its own. One picture for each mesh holds all pairs of colours as lines, so nothing is made while one plays. The sign is a mesh of its own over the clothes (`clothes_signs`, 24 rows). When a black piece is first put on, its colours rise from the hem in one second, and everybody near sees it.

**The window** (`client/forge`): one's own body turns in it and wears everything that is chosen. For a mask the picture comes near. Beside it the choices, a name, the name of a friend, and one's pieces to make anew or to melt; melting asks first, and says so when the piece is worn or in a set. Shapes, materials and signs are pictures, and their names stand over them. A material that one lacks says how one learns it (`lesson` in `forge_materials`), and the chat says once that one has learned it. What is wrong stands beside the field that is wrong, in the colour `wrong`. The chat and the strip about vows and talents make way for every large window in the middle that would cut them in half; the line that one writes in stays, and what was said meanwhile is seen afterwards.
- **The great button** is closed from the press until the answer has come. Then the new piece is the chosen one, so a second click makes no second piece. When a great button changes, it takes no press for 0.4 s (ours): a second click was meant for the one before. **Every wish has an answer,** also on the way to a match (`tooFar`). It says *Put it on* as long as nobody has worn the piece, which is black until then, and then the colours rise right there. After that it waits until something is changed.
- **Three strikes** with the mouse, in a picture that takes the whole screen (`client/forge/scene.d`, the table `forge_scenes`): Tetsu in his own body holds the piece on his anvil with the tongs, and the hammer is one's own. The piece is the chosen clothes themselves, flat and glowing. Each blow shakes, clangs (`clang.wav`, heard with the first picture of it), throws sparks and makes them larger, and at the end they lie there black under their name. What somebody asks meanwhile lies over the picture and can be answered. Each blow falls by itself after 3.2 s, so it takes 2.4 to 12 seconds. It cannot fail: the server has made the piece before the first one. Escape ends it.
- **Whoever walks away** from the smith, farther than one can talk, closes the window, as it ends a talk. The same goes for the leaf of the natures when his answer opened it, but not when one opened it with N.
- **Skipped after the first time:** whoever has a piece that they forged themselves sees no strikes, unless they press "Strike yourself". A gift does not count, and a friend's piece can be struck by hand too, once the friend has said yes. Nothing is saved for it, so whoever melts the last one sees them again.

**The tooltip** says *Forged by …, of Learned Shell*, with the piece's own name as its title.

**Finding him:** he says on his first page that he forges, and *Smith* stands under his name (`look_trades`: a trade for a look). The stall that hid whoever stood before him stands three and a half yards further along.

## 66. Page: movement that forgives and flows (agreed on 25 December 2026)

A trial, to be played. **Every number is ours,** first versions. The set `wow` keeps its numbers and its behaviour. The looks of the page are not built: they wait until this feels right.

**No press is lost**

| | Before | Now |
|---|---|---|
| Jump just before landing, second jump spent | Refused | Remembered for 0.1 s, runs at the landing, the way the keys point then |
| Jump just after an edge | The second jump, 80% | For 0.1 s the full first jump, and the second is kept |
| Jump that the server hears late | The keys of a later moment | The keys of the press |
| Dash or Lunge that a stun stops, under delay | The picture springs back 6 to 11 yards | It glides back, 1 to 2 yards in the largest picture |

**Tighter and flowing**

| | Before | Now |
|---|---|---|
| One jump | 50 steps, 0.83 s | 44 steps, 0.72 s, as high: 1.64 yards. 6.2 yards far at a run instead of 7.1 |
| Two, the second at the top | 76 steps | 66 steps, as high: 2.69 yards |
| Two, the second at the last moment | 90 steps | 78 steps |
| Dash in the air | No | Once until you touch the ground. The fall goes on underneath |
| Jump during Dash | Ignored | Ends it, and carries on the same way at 12 yards a second: up to 8.8 yards more |

- **In the air the jump out of Dash is the second jump.** With none left it waits for the ground, as above.
- Dash and jump pressed together: Dash begins, the jump follows one step later. Otherwise the jump would win and the Dash would be lost.
- **The answers:** a slow counts at the takeoff (40% leaves 7.2 yards a second), a root and a stun end Dash as before, a throw can never be jumped out of, and whoever is `grounded` cannot jump out of a Dash. Ordinary jumps are still free to them.
- No steering in the air. The second jump is the turn, at the speed of a run.
- Everything falls faster: 3 yards in 0.49 s instead of 0.56. Leaving the water reaches as high as before.

**New names:** in `movement` `jumpMemoryMs` and `ledgeJumpMs` (100 each). In `spell_effects` `oncePerFlight` and `leapSpeed` (12 on Dash, whole yards a second); `fromAir` was there. In the messages `remembers` and `ledge` in `Self`, `leap` in the path, and the bits `airTravelled` and `grounded` (8 and 9; `yielded` of the flag duels is 11). To make room, `brakes` of the path is now a bit in the flags, and `jumpsOpen` in two bytes says what `jumpThrough` said in four. The largest report of positions is 1,144 bytes of the 1,148 allowed.

**Where one gets now** (80,000 random runs on each map and more in the village, with every mix of run, jump, Dash and second jump, old rules against new). A jump is no higher than before, only longer.
- The court and the small arena: nothing new.
- The old road and the empty shrine: more of the lanterns at the edge, 3.2 and 3.6 yards. Others of the same kind were in reach before.
- **The village: the way over its edge was open.** From the things that stand on the terrace the longer jump reached the top of a wall of 12 yards, and along it one got everywhere. The nine invisible walls that were 12 yards high are now 18, as the three around the terrace were, the two over the stream end as high, and so is the ring of the training ground, which one could enter from a pine. Still new, with half a million runs in the village: the tops of the torii and of two pines, **and the roofs**: the tall houses (8 yards) and the shrine's hall (10.3). With the old rules 920,000 tries never got there. They stay climbable until the user decides, since nobody gets out over them. A test now lists the highest places in reach on every map (`airdash.d`), so that a new roof or wall is noticed.

**Computers, melee against ranged,** all twelve pairs, 100 fights each, so ± 2.6 of 100 for all together and ± 10 for one pair. They never jump by themselves, so a second and a third count let them jump out of their own Dash or Lunge half way:

| | Melee wins | In reach |
|---|---|---|
| Before, and now without jumps | 70.8% | 58.5% |
| Now, the melee jumps out | 69.1% | 59.0% |
| Now, the ranged jump out | 68.5% | 56.3% |
| Now, both | 69.3% | 57.0% |

So nothing moves by more than the 5 points of the page. One pair does: the living weapon's melee against the machine's caster falls from 66 to 53 when that one jumps out. If people play it so, the melee needs more reach there, for example a Lunge that comes back when its target Dashes. That is not built.

**Line of 200 ms, 60 ms jitter and 5% loss,** 20 times five minutes of running and jumping, largest correction in yards (and the median of the twenty):

| | Before | Now |
|---|---|---|
| Nobody interferes | 6.07 (0.20) | 0.50 (0.21) |
| Slows and roots all the time | 3.64 (2.82) | 3.47 (2.96) |
| WoW's row, nobody interferes | 4.80 (0.17) | 1.75 (0.16) |

At 300 ms, 150 ms and 15% nothing is better: 2.92 before and 4.34 now without interference, 6.43 and 6.44 with it. In a hundred further runs there without interference the worst was 8.25: a press lost in all of its packets. Such a press now goes with every packet until it is answered, and in the same runs the worst is 6.91, where a press came late but was not lost. Roots and slows are the rest, and they are [defect 7](audit/movement-foundation.md#open-defects).

**Keep it if** jumps do what your fingers meant, and Dash then jump feels like one movement. **Change it if** ranged specs can never be caught, or falls feel heavy: then 0.76 s.

## 67. The colour of a class (agreed on 25 December 2026)

Clothes need not show which class somebody is. The plate over the head and the frame do it, by a colour. No signs, no pictures, no option and no key.

**WoW:** the plate of a hostile player can take the colour of the class; friendly players, and everything that is not a player, keep the colours of their reaction (`NamePlateFrame.cpp`, `UpdateColorDisplay`). There it hangs on a setting. Ours is always on, and also colours the frames.

| Class | Row of `colours.txt` | Colour (the user chose set B, "strong anime") |
|---|---|---|
| Living weapon | `livingWeapon` | #FF4F87 |
| Machine body | `machine` | #F2E52E |
| Curse user | `curse` | #A24BFF |
| Psychic | `psychic` | #1FD3EE |

- **New column:** `colour` in `class_looks`, for each spec. `glow` stays as it is: the buttons that light up keep their colours.
- **In the class's colour:** the health on the frames of the player, the target, the focus, the party and the enemies, and on an enemy's plate. Somebody of the party in another place has it too.
- **The number in the bar** has a thick outline now, for the yellow and the light blue (`outline` of `healthText` in `text_styles`).
- **As before:** a friend's plate is blue. The narrow edge of a frame says friend or enemy. Under 25% health is red and beats. The bar of a boss, the two bars of a duel that one looks on at, and the score show sides, not classes.
- **Without a colour** (Narai, the training post, WoW's Mage and Rogue) everything is as before.


## 69. Page: the camera goes out to 50 yards (agreed on 25 December 2026)

| | Before | Now | From |
|---|---|---|---|
| Furthest away | 15 yards | 50 | WoW's own upper limit (`Camera_CVar.cpp` 355) |
| When a match starts | 9 | 20 | ours |
| One step of the wheel | 1 yard | 3 | ours, WoW's is 1 |
| Speed | 8.33 yards a second | 30 | ours, WoW's is 8.33 |

No option and no key. What a player knows stays the same: plates, arrows, bubbles and stealth ask how far it is from the body, never from the camera.

**So that one can see from there:**
- Fog begins behind the body, not behind the camera. Lamps and petals belong to the body too (`Frame.follows`: yards from the camera to whom it follows).
- A plate with its cast ends above the head. Up close nothing changes.
- The court stands on a plain (`court_ground`, round, 200 yards across, only a picture). Without it, it was a box in the air.
- The camera asks the map piece by piece: at 50 yards in the village 0.03 ms a frame instead of 0.2.

**What stands in the way becomes thin** (decided for the night by the one who leads the work, told to the user afterwards)
- **Small things no longer pull the camera in.** Small is a solid with at most one side longer than 5 yards: pillars, posts, trunks, beams, and walls of 4 yards, also those around the court: behind them lies the plain, and the camera may stand there, but never under the ground. High outer walls (village, training ground, old crossing) still pull, and so do ground, slopes, ceilings and houses. It follows from the measures, so there is no list and no column.
- **Repaired on 25 December 2026** after a player's test. The same now holds for what is before a creature that you fight within 40 yards, and over the middle of the picture. Only what fills the picture before your own body goes wholly, without dots; before a creature dots stay. The foot of everything is always drawn, half a yard high, so that one sees what blocks: a review had found houses and walls gone that still stopped a spell. Close before the camera nothing is drawn but the ground: up to 8.4 yards from 20, and 9 at most. All these numbers are ours.
- **Against players a pillar hides** (decided by the user on 25 December 2026). Nothing gives way because another player stands behind it, friend or enemy, target or not, also when the computer plays them. What covers your own body still does, whoever else is behind it. Plates and rules are as before. A creature is whoever has a class of `creatures`, so opponents on missions who fight as one of our classes count as players.
- **Your own body is always seen.** With the back to a house or an outer wall the camera came so near that nobody was drawn, at every distance of the wheel. Now nothing brings it nearer than 5 yards (ours; WoW goes on to the head): it goes into walls, ledges and stairs, and they give way. The user decided it on 25 December 2026 for a wall at one's back; ledges, terraces and stairs follow the same rule by our reading of it. Of what is 16 yards wide both ways, and of what players have built, only that goes which is no further away than 0.4 yards before the middle of your body (ours), so nobody is seen through the rest. Looking up it stops at the level of your feet.
- **What one sees can be clicked,** also with the back to a wall and past what is only dots. Whoever a pillar, a wall or a ledge hides cannot be.
- **Close before the camera** it does not matter who hides. One in 200 views (79 of 16,497, on the court and the old crossing) shows somebody that way, but from each of those places one also sees them past the pillar by turning the camera.
- **What is between the camera and your body is drawn thin:** 85 of 100 parts of it are gone, in 0.2 seconds, and only dots of its line are left. A house or a crown too, if the camera is behind it. Only pictures: the rules, and who sees whom, are the same. It costs 0.3 ms a frame in the village.
- **The way back out is slower:** 7 yards a second on average, about as fast as one runs, but never under WoW's 2 seconds. From 5 to 50 yards it takes 6.4 seconds.
- **Plates that would cover each other** go up to stand over one another, by at most 64 units (two plates). It begins 24 yards from the camera and is whole at 32. The target keeps its place. WoW 3.3.5a lets them overlap unless one turns that off.

All these numbers are ours: 5 yards, 85 of 100, 0.2 s, 7 yards a second, 16 yards (wider things stay whole), 24, 32 and 64.

Pulled in by more than 10 yards, times a minute, when somebody runs about at random (looking 10 / 25 degrees down):

| | 15 yards | 50 yards, before | 50 yards, now |
|---|---|---|---|
| Court | 7 / 11 | 28 / 25 | 0 / 0 |
| Old crossing (branch `crossing`) | 8 / – | 28 / – | 7 / 7 |
| Village | 10 / 7 | 26 / 23 | 12 / 12 |

With the wheel at 50, whoever runs about in the court is now 50 yards away all the time (before 15 to 26). In the old crossing it is 27 to 31 and in the village 11 to 18: their outer walls are high.

**The price:** from outside, the wall of the court is thin only before your own body. Somebody else who stands close behind it elsewhere can be hidden by it; plates show where they are.

**Try:** turn the wheel, and run behind a pillar. **Keep it if** you can tell who casts what at the distance you like. **Change it if** 20 yards is too far to begin, or the camera comes back too slowly.

## 70. Page: experience and levels, step 1 (agreed on 24 December 2026)

Each class has levels from 1 to 30, one count for each class of a character. **A level gives no health, no damage and nothing else that a fight could feel.** No rule in `game` knows of it, and `Character.level` stays 80 for everybody. Steps 2 to 5 of the page come later: until then the game promises nothing for a level. **Changed on 26 December 2026** ([§81](#81-page-the-road-to-ten-and-tempering-agreed-on-26-december-2026-not-built)): levels will come from quests, 1 to 10 first and later on in tens. What is written here is what runs until then. **Every name and number here is ours**, but for rest.

**The way** (`level_steps`: `experience`): 2,000 for each step up to level 10, 4,800 up to 20, 8,400 up to 30. Nothing goes beyond 30. Everybody begins at 1, and what was done before gives nothing.

**What gives it** (`experience_sources`; the rows of the missions lie beside the missions):

| Row | Won | Lost | More |
|---|---|---|---|
| `six` | 1,000 | 800 | |
| `arena` | 400 | 320 | |
| `flag_duel` | 100 | 80 | |
| `red_forest` | 300 for the last one | 0 | `aliveMinute` 100 for each whole minute alive |
| `oil_cart` | 300 | its share of the phases passed | made for 3 minutes |
| `narai_first_form`, `narai_true_form`, `narai_last_form` | 500, 600, 700 | its share of the phases passed | made for 5, 6 and 7 minutes |

An area says its row in `area_kinds`, column `experience`; a mission is found by `mission` and `form`. Matches against nobody but computers give the same as others, without a limit for the same people: that is the one row `computerPercent` (100), which the user has yet to decide.

**What is added** (`experience_rules`). Each is counted from what the fight itself gave, and they are added together, never multiplied.
- **A second class** gets as much again, until it is where the highest class's level begins. The last fight gives only what is missing.
- **Rest**: 5% of a level for each whole 8 hours since this class was last paid (`restHours`, `restPercent`). As in WoW that much is *doubled*, so half of it is new. WoW's own table (Exhaustion) and client say so; CMaNGOS does it too, TrinityCore gives twice as much. WoW stops at one and a half levels, the page at one (`mostRestPercent` 100). The village counts as an inn.
- **A rival**, 10%: one wins against somebody who won the last fight between the two.
- **Helping**, 10%: somebody on one's side took part whose best class is below level 10.

**Against cheating**
- **Leaving** gives nothing. Whose line is lost at the end is paid if they were not yet away for the `waitMs` of the area. Whoever logs in again and stays at the choice of character is still away. Everybody who began counts as an opponent, also whoever left, and gets a receipt with 0: so the limit below holds.
- **Standing still** gives nothing. The server cuts the time in which somebody is alive and the fight goes on into pieces of 20 s (`sliceMs`). An ability must be used, or a cast be running, in at least a third of them (`activePercent` 33). Walking does not count. The time under a stun or a silence is left out, and so is the wait before the beginning, which counts for no minute either.
- **Quick fights**: `mostMinute`, at most 110 for each minute that it took, won or lost, in `six`, `arena` and the missions. An honest fight gives about 90.
- **The same people**: the opponent whom one met least counts, for each row, over the last 24 hours (`sameHours`). After 10 times (`sameTimes`) it is a quarter (`afterPercent` 25), and after 3 duels nothing.
- **The same mission**, whatever its form, for each class over the last 24 hours: the first 3 wins (`missionWins`) are whole, the next 3 give half (`missionNextPercent`), all others a quarter (`missionLastPercent`). Never nothing. A defeat gets less in the same way, but is not counted.

**Saving** (`0013_levels.sql`): `class_levels` and one receipt in `experience_gained` for each area and account, also for 0. They are written in the same transaction as what the fight gives otherwise, so nothing comes twice and nothing is lost.

**Messages**: 135 `Progress` (how it stands with the class that one plays) and 136 `ExperienceGained` (how much, why, before and after). 137 to 139 are free. Nothing is said if nothing was gained and there is no reason to tell, and nothing at level 30. How it stands is read at login, on coming home and every 10 minutes from then on, one person at a time (`Request.Kind.levels`), so the bar shows what rest has added.

**What one sees** (`level_texts`)
- A thin bar in the window of the character: the level, how far it is, and paler behind it how far rest doubles.
- Back home, after everything else that is said of the end: a dark strip for 6.5 s with a bar that fills and three lines: how much, what comes next, and what for. A fourth says why it was less (`samePeople`, `sameMission`, `spent`); under "No experience" the reason comes first. It waits for a fight, a duel that one fights or watches, the finish, the banner, the strip of rewards, a question, a talk and the sheet at the gate. A click sends it away.
- **A new level**: the bar is full, a cut runs across the screen, the dark opens and strength rises out of it: LEVEL 8. 1.8 s, below the strip. A click cannot skip it. It has no sound of its own yet.

**Where the other modes join.** `Levels.happened(one, end)` is given an area and its end, and says who took part. That goes with whatever saves the end: `characters.ended` for a match, `honours` and `errands` for a mission. An area that saves nothing else (a challenge) pays by itself.
- 6v6, arena, matches for a rating and flag duels have `experience = six`, `arena`, `arena` and `flag_duel` in their row of `area_kinds`. Where one may leave, whoever was there for half of the steps is paid, wherever they are at the end, and nobody else. It counts for the class that they played last.
- The Red Forest: `experience = red_forest`, and the winner's side in the `AreaEnd`.

## 71. The small buttons (agreed on 25 December 2026)

The user: "Spellbook, Talents, Friends, What I Show, Go Home, Build should be a part of the UI not just the menu."

**What WoW does** (MainMenuBarMicroButtons.lua and .xml): a row beside the action bar. A button looks pressed while its window is open, the tooltip says its name and its key. Ours are the same in this, and do what the row of the menu does, by the same function. They stay in the menu.

**New**
- **Buttons:** Character, Bags, Spellbook / Talents, Friends, What I show / the red door, Build. Character and Bags are an addition: the user did not name them.
- **Texts:** the names of the rows of the menu, with the key where there is one. The red door says "Go to your own world" (new) in the village and "Go to the village" elsewhere. The strip in one's own world: "Press the button with the hammer". When moving the interface: "Small buttons".
- **Rows:** `smallButtons`, `smallButton`, `target_beside` and `target_above` in `data/ui/widgets.txt`. No key, option or message.
- **Numbers, ours:** 28 units each, 3 between them, 10 from both edges, signs of 22. In a fight 30 percent is left, over 0.2 s at most.

**The red door** leads to one's own world only from the village, as `/home` does. In a match there is neither door nor hammer.
**It lies on no frame.** Beside the frame of an opponent stand their cooldowns and their way out, up to 657 units right of the middle, and over it their effects. On 1600 by 900 the group begins at 658.5 and just fits, on 3440 by 1440 there is much room. In 16:10, in 4:3 and on 1280 by 720, where everything is drawn larger, it stands above all that (from 128 units up in 16:10), whether somebody is selected or not, and the bags open above it. With the second action bar on there is no room up there: then it stays in the corner, and is gone while somebody is selected.
**The door is shut for 1 s** (ours) after a press and after every arrival, and looks dark meanwhile. A double click therefore goes one way.
**On a mission** the door and the row of the menu ask first, with the strip for questions: "Leave the mission?", "Leave", "Stay" (three rows `question_leaveMission`; the user agreed to the words on 25 December 2026). Only the player's own side asks it. It waits until it is answered or the mission is decided. What somebody asks later, an invitation for example, is seen before it, and it comes back afterwards.
**A visit that is refused** says why in red, with words that the tool for building already had: "This world is not open to you" (also when there is no such friend), "Too many people are there", "The world can not be saved right now", and in a match, a duel or a mission "You may not do this here". No new words, no new message.
**Building with the back to a wall** begins in front of the wall, 0.3 yards from it (ours). Where that is nearer than 3 yards to the eyes (ours) it begins 1 yard before the face (ours), or the own body would fill the picture.
**The search for a match** goes on through the door, and now the button says so: the client forgot it in every new area, though the server did not. The server says itself that a search is over when the match is found.

## 72. Less control: nobody is thrown twice in a row, and a setup catches one (agreed on 25 December 2026)

The user played 6 against 6: too much control of several at once, and it felt like fighting the game. Agreed: a protection after a throw or a pull; Bone Forest stuns only one and slows the rest; ultimates may still hit everyone, and no damage and no drama is taken away.

**WoW** has no such protection in 3.3.5a: knock backs and pulls (effects 98, 144 and 124) belong to no group of diminishing returns, and the client only takes over the push. Since 5.4.0 whoever an area has knocked back is immune to that for 10 s. Ours holds for every throw, pull and change of places by an enemy.

**Firm stand** (`movedSpell` in `combat_rules`, rules in [GAMEPLAY](../GAMEPLAY.md#tethers-and-breaking-free-ours))
- It begins with the throw, lasts 8 s, and all enemies share it. Your own Dash and leaps, a friend's Pull and the strings of Puppet are never held back.
- Everything else of the ability stays: damage, stun, marks. So such abilities can be pressed at any time, and nobody wastes a setup. **Swap** does nothing but move, so it is refused and keeps its cooldown ("Target was moved a moment ago").
- **Ultimates:** damage as before. Overgrowth pulls whoever stands firm as soon as that is over. Collapse and the falling moon do not pull them, but still hit.
- **A wall** stuns whoever is thrown into it, once. Without a throw there is no wall, and no double blow for being thrown.
- **What one sees:** five stones round the feet for as long as it lasts, for everybody, and an icon at the frame. When it holds somebody, the ground breaks up in a ring around them. No word on the screen.

**Bone Forest** (`restSpell` in `spell_zones`): 15,000 to all inside, as before. The stun of 2.5 s is for your target, or without one inside for whoever is nearest to the middle. All others are 50% slower for 3 s. Stepping out works behind anybody in the bones; a great blow counts double on the stunned one. The spirit Second Chain treats it like every stun of one: it holds a second for half as long.

**Measured,** the computer against itself, 100 fights of 6 against 6 with the same seeds, for each minute that somebody lives:

| | Before | 5 s | **8 s** | 10 s |
|---|---|---|---|---|
| Seconds without control | 5.7 | 5.3 | 5.3 | 5.4 |
| Times it is lost | 4.9 | 4.3 | 4.1 | 4.1 |
| Of these within 2 s of the last | 24% | 18% | 17% | 17% |
| Thrown or pulled | 2.2 | 1.7 | 1.5 | 1.5 |
| Of these within 5 s of the last | 28% | 4% | 4% | 3% |
| Longest stretch without control, one life in ten | 4.8 s | 4.8 s | 4.8 s | 5.0 s |
| The longest of all | 10.0 s | 10.8 s | 10.7 s | 10.2 s |

In 3 against 3, with 8 s: 5.0 → 4.8 s without control, 4.8 → 4.2 times, thrown or pulled again within 5 s 27% → 4%. In 1 against 1: 2.7 → 2.6 s, 4.5 → 3.9 times, 19% → none.

With a slow of 30, 50 or 70% for whoever Bone Forest does not stun, nothing of this differs (5.3 s and 4.1 times each). So 50% is chosen for the feel: one sees it, and can still walk out. Bone Forest caught two or more in 220 of 538 uses, and now holds one.

**Not changed by this:** the longest stretch without control. It comes from the four long controls (§62), about half of all the time without control.

**Who wins,** percent of fights before and after, with 8 s and 50%. 6 against 6 over the point: 300 fights by lot, 191 to 447 for each spec. In threes: 108 fights for each. Alone: 72, without healers.
| | 6 against 6 | In threes | Alone |
|---|---|---|---|
| Living weapon, melee | 56 → 53 | 39 → 34 | 46 → 47 |
| Living weapon, caster | 48 → 46 | 39 → 38 | 25 → 22 |
| Living weapon, healer | 51 → 42 | 49 → 47 | |
| Machine body, melee | 52 → 51 | 34 → 44 | 39 → 32 |
| Machine body, caster | 41 → 43 | 50 → 54 | 50 → 54 |
| Curse user, melee | 60 → 63 | 72 → 83 | 97 → 99 |
| Curse user, caster | 58 → 58 | 81 → 78 | 78 → 76 |
| Curse user, healer | 49 → 55 | 54 → 47 | |
| Psychic, caster | 36 → 37 | 17 → 20 | 15 → 19 |
| Psychic, support | 51 → 53 | 65 → 55 | |

For those who fight, 6 against 6 changes by 4 points at most. In the two other columns 10 points up or down are chance. The living weapon healer fell by 9 points in 197 fights. In 300 more with the new rules, each time against a team with one of the other two healers, they won 52%; all 497 together give 48%. So they hold their own, and nothing is changed for them. The old rules were not measured in those 300, so a small fall cannot be ruled out.

**The other setups that reach several,** only proposed, nothing of it is agreed:
- **Seal** (curse user, melee) is the one other setup that stuns several: two or more in 49 of 352 uses. It stays as it is for now. It could follow the same rule: chains for one and a slow for the rest.
- **Press** (psychic, caster) already stuns only its target and slows the rest. Nothing to do.
- **Gravity** (psychic, caster) stuns nobody. It stays.
- **Shockwave** (psychic, caster) only throws, and is now held back by Firm stand. It stays.

**Try:** 6 against 6, once as the living weapon's melee. **Keep it if** you are thrown less often in a row and it is clear why somebody was not thrown. **Change it if** throws feel useless, or Bone Forest no longer starts a fight.

## 73. The caster's Lunge during a cast (agreed on 25 December 2026)

The caster's Lunge felt clunky: during a cast it was refused, or waited for the end. The user agreed to: Lunge at once, the cast carries on, except in the last second of Open Core. The name `keepsCast` and all that WoW does not have are ours. The rule is in [GAMEPLAY](../GAMEPLAY.md#counters-leaps-counts-and-images-ours-the-trial), what WoW does in [the audit](audit/spell-queue-335a.md#a-spell-used-during-ones-own-cast).

| Cast | With Lunge |
|---|---|
| Beam (1.94 s) | goes on, at any time |
| Open Core (3.1 s), before its line | goes on. If the leap crosses the moment in which the line should be laid, the line is laid at the landing and lies for its full second. The beam comes up to 0.45 s later |
| Open Core, once the line lies | breaks. The line goes, one jumps at once, the Strain stays, only Lunge is on cooldown |
| Swallow (1.5 s, 25 yards) | goes on. Often too far away at the end |
| Opening a thing (1 s) | goes on. If the thing is out of reach at the end, it stays shut |

- Everything else that the caster has is instant. Nothing of it is held.
- **Facing** (agreed later on 25 December 2026): it works whichever way one looks, so its row has no `facesTarget`. It still needs a target within 25 yards and in sight, and still goes away from it. The Lunge of the melee and of the healer go to somebody and still ask for facing. What WoW's Disengage does is in [the audit](audit/audit-2-spells.md#facing-of-a-spell-that-carries-its-caster-away).
- **Unchanged:** walking in the second half of Beam, jumping, and being thrown break the cast. Dash waits or is refused. The Lunge of the melee and of the healer have no such flag.
- **On the screen** the jump and the bar both go on with the press, before the server answers. The legs leap, the hands go on charging. The leap's own motion of the arms is left out for as long as there is a cast.
- **The computer** uses it too when somebody stands close to it during a cast, but not once its line lies.

### Infest heals whoever hits the infested one (agreed on 25 December 2026)

"Infest heals whoever hits the infested target for 40% of the damage they do to it". Two Infests on one enemy still pay 40%, and Tithe stays as it is. It lasts as long as Infest and passes on with it at a death. What WoW does is in [the audit](audit/audit-2-spells.md#healing-whoever-hits-a-marked-enemy). Three strings of shards fly from the infested one to whoever is healed.

### The computer's combo with the caster (decided by the coordinator in the night of 25 December 2026, while the user was away)

With all its Strain and no Infest on the enemy, the computer's caster does Pin, Swallow and Open Core one after the other. Whoever breaks out of Pin has nothing left against Swallow. Swallow lasts 8 s unless something hurts them, and the line needs 3.2 s. While all three are about to be ready it keeps them, and Infest, back. The rows are the moves with `inCombo`; any class can have such a combo.

### The word over whoever stops an ability (agreed on 25 December 2026)

"Countered" or "Immune" flies up over an enemy who stops an ability completely, also one without damage, and whoever cast it sees it. Never two words for one press, none for a tick, and for an area one over each who stopped it. What a press sets off later belongs to it: when only the blast of Collapse is stopped, "Immune" comes after the numbers of the first two blows, and whoever is immune to all three makes one word fly. What WoW does is in [the audit](audit/audit-6-social.md#17-unit-frames-nameplates-cast-bars-combat-log-and-floating-text). To see it: press Beam while the machine fighter stands in Heat Sink.

## 74. Smaller quest windows, and lanterns that do not hide what they lead to (agreed on 25 December 2026)

The windows with words covered too much of the screen. The user agreed to the pictures of this page. All sizes and places are ours, in units of the interface.

| | Before | Now |
|---|---|---|
| Words of whoever speaks | up to 600 wide, over their head | up to 384 wide, beside them, on the side away from the middle, 24 from their body. The answers are 24 high instead of 30 |
| What somebody asks | 470 by 88, 132 under the top | 366.6 by 68.64, 78 under the top, as large as the paper that says what holds you |
| The sheet at a gate | 620 by 400, in the middle | 420 by 271, its middle 432 to the left. It makes way for an open window, and in a narrow one it lies at the left edge |
| Letters of the first two | 17 | 13.26, the letters of that same paper |

- Beside: a person is 0.6 yards wide to each side, a thing such as the board 1.3. Where the space on that side is smaller, as in a window of 4:3, the paper becomes narrower, down to 240 units (ours, agreed later on 25 December 2026), and otherwise it changes the side. If there is no room on either side, for the windows of the player for example, the words hang over the head as before.
- The red words of the fight still stand 14 units under what somebody asks.
- **The blue lanterns** that show the way stop growing within 20 yards of the camera (ours): nearer than that each one is smaller, as much as it is nearer.

## 75. The size of the interface (agreed on 25 December 2026)

A row in the menu of Escape: "Interface size 100%", between a button "-" and a button "+". What WoW has is in [the audit](audit/audit-10-interface.md#3-scale-and-the-768-high-screen).

- **From 75 to 110% in steps of 5** (ours). 100% is the size that the interface had before: WoW's automatic one, or less where the bar at the bottom would not fit.
- **Never larger than WoW's 1.00,** and never so small that the smallest letters are under 9 pixels (ours). Letters are whole pixels high. The smallest are 10 units, without the names over heads.
- In a window of 1440 lines that leaves 75 to 110%, at 1600 by 900 85 to 110%, and at 1280 by 720 95 to 100%. In 1024 by 768, where the bar fills the width, 95 to 100%.
- Bars, frames, windows, the menu and the marks beside the own body change. Names over heads and the numbers of damage do not.
- The button stays under the pointer while the menu grows around it, so one can go on clicking. The next time the menu lies in the middle again.
- What was chosen is kept in `local/interface_size.txt`. In a window that does not allow it the nearest size counts, and in a larger one it comes back. A file with anything else in it is not used, and a line says so.
- **What the player has moved** keeps its distance in units. If it would lie outside, it lies at the edge, and goes back when there is room.

## 78. Building with ink: Line and Erase (agreed on 25 December 2026, for the user to try)

The page is `local/plans/drawing-worlds.md` in the branch burst. Its other two ways, Scatter and House, are built after the user has tried these, and have no button until then. WoW has nothing like it: every number is ours, in one row of `world_strokes`.

- **A second row of buttons** at the foot: Place, Line, Erase. Place is one thing at a time, as before. Escape stops a stroke, then goes back to Place. No new key.
- **Line:** pick a thing, hold the button and draw. The things stand pale along the ink, with their number beside the pointer. Let go, and they rise out of the ground one after the other, each in 0.4 s and all in 0.8, while the ink dries away. What is solid is solid at once. All of it stays chosen, and is one step to undo.
- **What is as long as it is far apart is a chain:** walls stand edge to edge, never stretched, with a post in each joint, a tenth higher than they are. What is left of less than one wall stays bare ink. At a sharp corner up to 2 yards are cut off. A stroke that ends within 2 yards of its beginning is a ring from five walls on, and all of them become up to 10% larger or smaller for it. Everything else stands `every` so many yards, turned along the stroke.
- **The grid (G)** turns the stroke in steps of 15°. Without it the ink goes where the hand goes.
- **The ground:** each thing stands upright on what is under it. A step of more than 1 yard ends the line.
- **The wheel** puts things closer together or farther apart while the button is held, 0.25 yards a step, down to edge to edge for a chain. It is kept for the next stroke. In Erase, or with Ctrl, it makes the brush wider, 1 to 10 yards, 4 at first. With nothing held it flies as before.
- **Erase:** a click takes the one thing under the hand, and nothing behind it. A stroke takes the things that the hand passes over, and beside it, under the brush, those that one sees at that moment. Never what is behind another, only things of the group of the first, and only on its storey: with their foot at most 2 yards over and 1 under it. A floor or a ceiling goes only when one points at it oneself. They are red until the hand lets go, and one undo brings back all of them.
- **Its ends:** 200 in one stroke, or a full world, and it grows no further and says why. When the server refuses a stroke, its ink and its pale things stay: the wheel changes them, a click tries again, a new stroke replaces them, Escape puts them away.
- **With others:** a guest who may build may draw. Nobody sees the pale things of somebody else, only how they rise. No new message: one stroke is one `PlacePieces` or `RemovePieces`.

**Names:** `stroke`, `line`, `eraser`, `drawing`, `footing`, `rising` and `keylist` in `client.builder`, the table `world_strokes`, the columns `every` and `joint` in `world_thing_looks`, the widgets `buildDraw` and `buildNote`.

**1,500 pieces** in a world instead of 1,000. Measured at 3440 by 1440 with the whole world in view, on an RTX 4060 Ti: 9.0 ms for 1,000, 10.6 for 1,500, 11.6 for 2,000. The page asks for 8.3 ms before 2,000 are let in.

## 81. Page: the road to ten, and tempering (agreed on 26 December 2026, not built)

The user asked for it on 25 December and answered the six questions of the page on the 26th. **Nothing here is built.** All names and numbers are ours and first versions. The first step, a hall that turns, is a page of its own.

**The six answers**
1. **2%** is the most that gear gives in ordinary matches. Measured with computers, that is about 55 of 100 matches against an equal without any gear.
2. **It counts in flag duels too.** Nothing in ranked matches, clan wars and the Red Forest.
3. **Levels 1 to 10 first,** then 10 to 20, 20 to 30 and so on. How many there are is rows: no code may take 10 for the end.
4. **Tempering raises the quality** of a piece, up to Living. What was won keeps its own.
5. **The first quest is The Inn With Nine Doors.**
6. The names Kagi, Mio, Shigure, cinders, the deep and the old line.

**The road.** One quest is one level: The oil cart, The Inn With Nine Doors, The ferryman's fog, Seven nights on the hill, The floor where it is always nine, A stone for the gate, The last train home, A day without power, The last page (Narai), Yourself. A person walks it once; another class goes up one level with each mission or match, and has a tenth quest of its own. A level gives no strength, and in matches everybody has every ability. The gate comes last, when at least three quests are good: ordinary matches from 3, ranked ones from 10. Everybody who has played before it is then level 10 with every class and keeps all they have.

**Tempering.** Tetsu tempers each of the eight pieces, one step at a time, for cinders: 25 for the first step and a tenth more for each after it. It never fails. Cinders come from everything one plays, about 10 a minute, and cannot be given away.
- **In missions** 3% more damage, healing and health for each step, as the average of the eight pieces.
- **In ordinary matches and flag duels** 2% × (1 − 0.5^(average step ÷ 5)). After a match, not before, the table shows who had how much.
- **The look awakens** at 1, 5, 10, 15 and 25, in the order of the qualities.
- **Gifts,** one line on a boss's piece, work in missions only. A piece can be given away only while it has no step.
- **The deep:** depths without end behind every quest, each 10% stronger than the last. **The old line:** older steps cost a quarter.

**What it changes when it is built**

| Where | What |
|---|---|
| [§53](#53-page-items-bags-the-character-window-looks-and-equipment-sets-agreed-on-24-december-2026) | Each item gets a step. Bags, wardrobe, sets and saving stay |
| [§54](#54-page-spirits-vows-and-awakening-items-agreed-on-24-december-2026), [§55](#55-page-natures-agreed-on-24-december-2026) | Nothing in matches. On missions, until there are more than ten levels: two sockets at 10, two after Narai's True Form, two after his Last Form; natures after quest 9 |
| [§59](#59-page-duels-where-you-stand-with-a-flag-asked-for-by-the-user-on-24-december-2026) | The bonus of ordinary matches counts there |
| [§65](#65-page-forging-a-piece-of-ones-own-agreed-on-24-december-2026) | Materials stay known for good. Only cinders are used up |
| [§70](#70-page-experience-and-levels-step-1-agreed-on-24-december-2026) | `level_steps` and the bar go, since a quest gives the level. The rules against cheating stay, and pay cinders. Rest goes. Awakening is learned at 10, not at 9 |
| `data/items/qualities.txt` | Its first line says "never how strong it is" |

**Order:** the hall, the whole inn, tempering for missions, the bonus in matches and flag duels, the other quests one at a time, the gate last.
