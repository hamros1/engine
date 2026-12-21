# Roadmap and handover

For whoever continues this work, a person or any coding agent. [STATUS.md](STATUS.md) says where the work stands; this file says in which order it goes on,
when a step is finished, and what must not happen on the way. It does not repeat the rules of [CLAUDE.md](../CLAUDE.md), which are binding for every agent.

## Continue here

**Solo rematch.** Try [Studio practice](STATUS.md#practice-in-one-window).
Let a fake go through, interrupt the next commitment and try again with R.
Try Bind first and either hold Lash or spend it, then reverse the order.
Only a launched Lash releases the attacker's existing Bind.

### Gameplay TODOs

**21 December 2026 · Step 4d1.** The combined playtest at `2923396` is the current comparison.
[Start with the research guide](research/guide.md) for all ten specs, combat, movement and the world.
The [gameplay studies](research/README.md) include alternative builds, failed trials and rematches.
The [technical review](research/technical/README.md#coverage) pairs each server decision with what both clients can know.

- [x] Both Lunges, directional Dash, practice with feints, paid tendril release, Impale knockback and the collision and feedback fixes reached main. Pin still stuns.
- [ ] **Try the duel again.** See whether holding Lash, interrupting a real Beam or using Lash first leads to different decisions. Try the [two starting distances](#living-weapon-playtests) with and without a wall. Hampus decides whether the shared tendril stays.
- [x] Run the [three isolated Strain comparisons](#strain-and-overgrowth) against the combined playtest. The results and 60 additional Harden comparisons are in [the trial record](research/Strain.md).
- [ ] **Review the transformation with players.** Can they spot the remaining vulnerability and choose whether to punish it? Keep the equal-credit 12-second version as the control. No version has been chosen for main.
- [ ] **Keep travel presentation separate.** A delayed queued Dash can cross eight yards in one picture. Review the [failed prediction and animation tests](research/design/movement.md) before proposing a change. Check the first legal action after travel in both views.
- [ ] **Before expanding the roster**, finish the agreed Living Weapon work in [section 4](#4-the-steps). Use the [rematch questions](#living-weapon-playtests) at 4d2. A scripted win rate cannot settle that decision.

**Working in parallel.** Give each coder a playable goal or a distinct experiment. For shared work, agree on one owner for each changed file and for the rule that crosses server and client. Record the base, how to try it, what would disprove it and any unresolved decision. Run focused tests during iteration, then [full checks](#7-ending-a-piece-of-work) and [independent review](#8-reviewing). Record completed work in STATUS. The [research list](#experimental-gameplay-mechanics) grants no new approval.

### Earlier handover notes

**The goal has changed (19 December 2026).** Our characters are new and our own; the first is the living weapon in [DESIGN.md](DESIGN.md#the-first-class-the-living-weapon).
WoW's Rogue is not developed further. Step 4c awaits the user's play test.

**Step 4d1, first part, is merged and has been [played](STATUS.md#playing-the-living-weapon) twice.** Both temporary classes,
their training and eleven active abilities are in both sets. Check the [agreed rows and stand-ins](audit/living-weapon-numbers.md#9-what-is-missing).

**Step 4d1 part 2A was played.** Beam and Impale feel heavy. Keep their style and numbers.
Part 2B was reviewed, played and merged. See [audit 11 §3](audit/audit-11-feel.md#living-weapon-step-4d1-part-2b)
for the effects and the [receive-order comparison](audit/audit-11-feel.md#receive-order-and-interrupt-comparisons).

**Step 4d1 part 3 was merged.** Both procs, stored Shards and Infest spreading on death.
The [repeated-press fix](audit/audit-11-feel.md#which-press-owns-a-timed-strike) was merged too.
Use [the rules and measurements](audit/living-weapon-numbers.md#part-3-decisions-20-december-2026) and
the [rhythm comparison](audit/audit-11-feel.md#stored-uses-and-the-connection-header).

**Ability tooltips were merged.** See [tooltips](audit/tooltips.md) and [the rows](../data/classes/spell_texts.txt).
Try both sets. Keep the pointer over Impale or Beam while building stacks and over Beam when Lash
interrupts it. Inspect the other player's effects and the remaining time on a refreshed aura.

**Step 4d1 part 4** adds both [Lunges](audit/living-weapon-numbers.md#part-4-both-lunges-21-december-2026)
on [button 7](STATUS.md#playing-the-living-weapon). Hampus played `202100a` and approved the Lunge merge.
See [the original chase and Pin measurements](audit/movement-foundation.md#first-two-lunge-duels)
and [the direct stop fix and remaining delayed reversal](audit/movement-foundation.md#owner-interruption-follow-up-to-202100a).
[Directional Dash](audit/living-weapon-numbers.md#part-4-dash) uses F for both specs.
Play both sets and review [queued travel and interruption under delay](audit/audit-14-prediction.md#directional-dash).
[Impale knockback](audit/living-weapon-numbers.md#part-4-impale-knockback-in-shared-simulation)
shares that movement path in the combined playtest. Check the first Lunge after a
clear shove and the shorter gap at a wall. The delayed victim can still see the
whole shove in one picture.

**Tendril control.** Compare [ordinary-cost shared tendril](audit/living-weapon-numbers.md#shared-tendril-at-ordinary-cost)
with independent Bind and Lash on `b556010`. Review the fake, the held interrupt
and Lash first before deciding whether to keep it. Leave Pin unchanged.

[Grounded stride](audit/audit-7-animation.md#grounded-stride-in-fights) merged with the movement foundation in `5649513`.
Keep the original recordings. New motions, planted reversals and landing preparation remain separate.

**Movement foundation and [focus loss fix](audit/movement-foundation.md#follow-up-to-the-focus-case) reviewed.** Compare movement
against `eae1f41`. Keep the shared `stepBody` entry point and the unchanged comparison list.
The foundation includes cast submission, displayed picking, [jump outcomes and presentation](audit/movement-foundation.md#change-2-jump-identity),
[same-step casting](audit/movement-foundation.md#change-3-cast-admission) and [grounded stops](audit/movement-foundation.md#grounded-stop-admission).
See [the live timings](audit/movement-foundation.md#live-cast-timing). Cross-step landing association is deferred. The original Beam recording
remains unresolved. Investigate retaining the original jump direction before air steering.

**Step 4c2, shared fight code in client,** is merged. Read it before step 4d1. See [STATUS](STATUS.md#where-the-work-stands)
for the comparison and what remains in Studio. Keep two things: only a player choice changes the target with a sound
and a message, and prediction, sending and the press cue happen within the key press.

**Step 4c, play the Rogue on free assets.** [How to play](STATUS.md#playing-without-wows-files) and
[what was checked](audit/step-4c.md). Two Rogues completed a round without WoW's files. The sword, dagger,
strikes, eleven pictures and sounds are in place. The user judges response, movement and sound. The abilities, names and gameplay numbers stay as in `data/baseline`.

### Step 3 reference for review

Read audits 11 §§4–5, 14 and 8 §§4.5–4.7, ARCHITECTURE §§2–3, GAMEPLAY §4 and LOOK.
Follow Studio's window loop in `main.d` and the calls from `fight.d` to `client.play`, `client.online` and
`client.view.presentation`. Follow `client.view.matchview` back to the same `ClientState` used in `apps/rehearse`. Check the first movement snapshot
on re-entry, the elapsed clock across a pause, visibility changes and the next match on the same connection.
Try two windows with `--loss`. Have a target enter stealth just before the other window presses a cast.
Check the bar, cooldown, pose and sound after the refusal, including when a previous cast is still running.
Check that the offline fight and script still work.

### Step 2 reference for review

Read first:

| What | Where |
|---|---|
| Formats, and who is told what | audit 8 §4.4 to §4.7 |
| Prediction and other units' motion | audit 14 |
| From key press to answer | audit 11 §4 and §5 |
| What may import what | ARCHITECTURE.md §2 and §3 |
| What the server sends, and when | `server/source/engine/server/area.d`, `translate.d` |
| A test client that already reads every message | `server/test/engine/server/test/support.d` |
| What exists and is to be used again | `client/source/engine/client/predict`, `models.d` and `hud.d` |
| How WoW's client keeps units, auras and cooldowns | `~/wow-dev/WoW/Source/Object/ObjectClient` |

What it must do:

1. Read messages through the generated `Dispatcher` of `protocol`. No second decoder, no second prediction, no second interpolation.
2. Round the own facing exactly as `MoveInput` does before predicting. Otherwise client and server walk apart.
3. Hold only what the server sent. A stealthed enemy is absent, not present and marked as hidden.
4. Show an own cast at the key press, and take it back without a trace when the server refuses it. The request number tells which.
5. Survive a unit that leaves and comes back, a reconnect into a running match, and the next match on the same connection.
6. Import neither `platform` nor `server` into `client`, not even in tests. A test that needs both sides goes where ARCHITECTURE.md allows it, such as
   `apps/rehearse`. If no place fits, propose a change of the document first.

It is proven when whole fights through `memoryPair`, with the gate and the matches, give the same picture as the server's rules in every tick, except for what the
player may not know; when the same holds through `simulate` with 100 ms delay and 2% loss, allowing for the delay; and when three faults put in on purpose are each caught.

### What only the user can do

- Play the fight and say whether it feels right. They said once that it feels good; nobody has played it for long.
- Judge the sound by ear. Nobody has.
- Decide the open points at the end of audit 7: feet that do not slide, walking when slowed, legs that run during finishers.

## What has been built

In this order. STATUS.md says for each part what is missing.

| What | Where | How we know that it works |
|---|---|---|
| Research: WoW's client and four emulators, 14 reports | `docs/audit` | Each report ends with what it did not check |
| The rules of the fight: stats, hits, spells, auras, procs, talents, movement, walls | `game`, numbers in `data/baseline` | Tests with numbers worked out by hand |
| Prediction over a bad line | `client/.../predict`, `apps/rehearse` | Measured with delay and loss, audit 14 |
| Window, renderer, readers for WoW's files | `platform`, `gpu`, `render`, `formats` | Tests on WoW's own files, pictures |
| Bodies, armour, animation, camera | `client`, `data/look` | Feet measured against the table |
| The fight on screen: bars, frames, casts, numbers, nameplates, targeting | `apps/studio`, `client/.../hud.d`, `data/ui` | Played by hand a little, and by a list of keys |
| Sound | `audio`, `client/.../sounds.d` | Recorded and measured; not judged by ear |
| The 27 messages | `protocol` | Generated from the structs, tested on fixed bytes |
| Encrypted connections | `net` | Tests over real TLS, and `netlab` (section 8) |
| Matches: what the rules do and what each player is told | `server/.../area.d`, `matches.d` | 20 whole fights read by a client that sees only messages |
| The client's picture of a match | `client/.../state.d`, `predict/casting.d` | `apps/rehearse` checks both views every tick through the gate and matches, directly and on a delayed line |
| Login and the server program | `server/.../gate.d`, `apps/server` | Every refusal and time limit tested; two clients over real TLS |

## 1. Starting as a new agent

Give it this, and one step from section 4:

> Read CLAUDE.md, docs/STATUS.md and docs/ROADMAP.md, then the documents they name.
>
> **Task:** one thing, in one or two sentences.
> **You may change:** the folders or files.
> **You may not decide:** what is open here, besides the list in CLAUDE.md.
> **It is finished when:** what I will see or can measure. A test alone is not enough.
>
> Before any code, send me a plan of at most 20 lines and wait for my answer:
> 1. What WoW does here, and in which file and function you read it.
> 2. The files you will change, and how you will prove that it works.
> 3. Every new name, option, setting, table, number of our own and exception. Write "none" if there are none.
> 4. What is not decided. Ask. Do not choose for me.
>
> Work on a branch of its own. If the plan turns out wrong, stop and say so. Do not merge or push.
> At the end tell me what you invented, what you special-cased and what you copied, also when it is nothing.

Then check, before it writes code:

1. Its answer names real files and functions of the client or the emulators. An answer from memory is how drift begins.
2. `tools/check.sh` ends with "all checks passed" on the untouched branch.
3. It can say what is *not* done. STATUS.md lists that for each part.

## 2. What the user has decided

Only the user changes these. The whole list is under "Open decisions" in STATUS.md and in section 5 of [GAMEPLAY-AUDIT.md](GAMEPLAY-AUDIT.md).

- WoW 3.3.5a's model and rules are the foundation. Our own classes are built on them, in rows.
- Two teams of six over an objective, with respawn, and arena as the smaller mode. One population. Creatures and large battlegrounds are *maybe later* (19 December 2026).
- What our own game will be: [DESIGN.md](DESIGN.md): like the old Overwatch or Marvel Rivals, with an MMO's tab targeting, in the style of sci-fi horror anime. Four classes with specs and a few talents, equal gear.
- **Our characters are new, not WoW's Rogue changed step by step.** First the living weapon, melee and caster. No agent adds a class, spec, ability, talent, name, number or map to what
  DESIGN.md says is decided (19 December 2026).
- Plain bodies and places until the fight is fun. No AI-generated art without the user's approval, no placeholder people made of boxes. Spell effects and glow are allowed (19 December 2026), see LOOK.
- Nothing from the earlier engine or from dmangos.
- Our choices include showing ready casts and instant attacks on key down and keeping one eligible request up to 400 ms early (`data/tuning`). [Wrath timing evidence](audit/spell-queue-335a.md).
- Encrypted TCP, not QUIC. PostgreSQL. WoW's widget model, not its interface files.

## 3. Where things are

| What | Where |
|---|---|
| The main line | Branch `main` in `~/engine`, and <https://github.com/hamros1/engine>. Push only when the user says so |
| Login, the server program and connections | In `main` since 19 December 2026. `~/engine-gate` is left over |
| Codex's working folder | Branch `net`; `git worktree list` shows where. All of it is in `main`. New work starts from a new branch |
| `protocol` | Already in `main`; the branch and `~/engine-protocol` are left over |
| The client's source to read | `~/wow-dev/WoW/Source` and `~/wow-dev/Engine/Source`. It says itself that about 90% is ported, so check doubtful places against the data |
| The emulators and the scripts that read WoW's files | `~/engine-research`, outside the repository. To read, never to copy from |
| WoW's own files | The folder named in `local/wow.txt`, which git ignores. Each working folder needs its own copy of that file |

Start each step from a fresh branch and a working folder of its own (`git worktree add`). Two agents never work in the same folder or on the same module.

## 4. The steps

In this order. A step is finished when its proof holds, `tools/check.sh` passes and STATUS.md is true again, not when the code exists.

| # | Step | Read first | Finished when |
|---|---|---|---|
| 1 | ~~Finish `net`~~ Done on 19 December 2026: the last message before a close arrives over TLS, 1000 small messages in 100 steps take 186 segments with acknowledgements, and `flush` sends without reading | | |
| 2 | ~~The client's picture of the world from messages.~~ Merged locally on 19 December 2026. Units, auras, casts, health and cooldowns as the server told them, in `client`, which may not import `platform` | audit 8 §4.4-4.6, audit 14, ARCHITECTURE 3 | A whole fight played through `memoryPair` gives the same picture as the rules, except for what the player may not know |
| 3 | **The fight on screen, through the server.** Done in `6202780`. Studio draws the fight from step 2. The cast bar starts at the press and is taken back when refused. The client rounds its facing as the message does before it predicts | audit 11, audit 14, audit 8 §4.6 | Two windows on one computer fight each other. With 100 ms delay and 2% loss simulated, the own character does not jerk, and a refused cast leaves no trace |
| 4 | **Stop: does it feel right?** People play rounds by hand, through the server. Repair what concerns every hero later: response, movement, targeting, sound, readability. **No more of WoW's own abilities**, unless something cannot be judged without one | audit 11 §7 | The user says that it responds as it should. No agent decides this |
| 4b | ~~Can WoW's files be replaced?~~ Done on 19 December 2026: [body, map, pictures and sounds](audit/step-4b.md), as the content set `free`. The class that came with it was nobody's decision and is gone | | |
| 4c | **The Rogue on free assets.** WoW's abilities and numbers, with weapons in its hands, strikes, pictures and sounds of its own | [DESIGN.md](DESIGN.md), LOOK.md, audit 7, audit 11 | Two Rogues fight a round without WoW's files, and every ability can be told from the others by sight and by ear. **Then the user plays.** It is the last work on the Rogue |
| 4c2 | ~~Take the fight out of Studio.~~ Done and reviewed on 19 December 2026. Shared code is in `client`. Studio keeps its offline fight and reporting | ARCHITECTURE 2 and 3 | `fight.d` is under 500 lines and off the list in `tools/approved.txt`, and the same tests pass |
| 4d1 | **Build the living weapon** from the agreed [numbers and rules](audit/living-weapon-numbers.md), in the order of its section 9, one part for each branch: rows; effects that can be seen; procs and stored Shards; [ability tooltips](audit/tooltips.md); Lunge, Dash and being thrown back; Strain and ultimates; last stand, then clash; specs and talents. **The user plays after each** | [DESIGN.md](DESIGN.md), [the numbers](audit/living-weapon-numbers.md), LOOK, audit 2 §16, audit 3, audit 11 §3, GAMEPLAY | Each part works through the server with 100 ms delay, has tests worked out by hand, and names no class or spell in code |
| 4d2 | **Stop: is the living weapon fun?** Melee against caster with all abilities, ultimates and talents of DESIGN.md, in plain bodies with simple signs of what each does. **This tests the greatest risk of the whole game** | [DESIGN.md](DESIGN.md), [rematches](#living-weapon-playtests), audit 16, audit 11 §7 | The user says so, and the signs of depth in DESIGN.md hold. If not, do not go on |
| 4e | **Its healer:** healing and help for allies. The user agrees to its abilities first. Plan [friendly targeting and group frames](#combat-ui-and-the-social-zone) before judging healing | [DESIGN.md](DESIGN.md), audit 16, audit 28 | 2v2 with healers is fun, and a healer can be beaten |
| 4f | **The machine body**, melee and caster. The user agrees to its abilities first | [DESIGN.md](DESIGN.md) | It plays differently from the living weapon, and needed few or no new kinds of effect |
| 4g | **One control point, 6v6:** respawn, and changing class, spec and talents at the spawn | [DESIGN.md](DESIGN.md), audit 16, audit 6 §9, GAMEPLAY §6 | A 6v6 is played to its end through the server. The point is rows; a second map or a payload needs no change to it |
| 5 | **Complete the interface.** Bring the [combat UI](#combat-ui-and-the-social-zone) into the earlier playtests that need it. Finish class, spec and talent choices, score and objective, allied health, clickable frames, buttons and plates, tooltips, bindings, settings and text input | audit 10, audit 6 §14–21, [audit 28](audit/audit-28-ui-and-social-hub.md) | Every key can be changed, and a player needs no manual to find their abilities |
| 6 | **Storage.** Research first (schema, migrations, pooling, backups) into `docs/audit/audit-15-storage.md`, then `store` and `characters`. With equal gear there is no trade and no loot: accounts, characters, looks, ratings and matches | SERVER.md §2, §4, §5 | The process is killed in the middle of a save, and nothing is doubled or lost |
| 7 | **Accounts:** `auth` with passwords, sessions and signed tickets instead of `NAME/CLASS` | audit 8 §5 | The tests for tickets at the end of audit 8 pass. **Until then the server listens only on 127.0.0.1** |
| 8 | **Matches for real players:** many at once, groups, queues by role, rating, chat, report. 6v6 first, then the arena. Review [party continuity and time between matches](#combat-ui-and-the-social-zone) | audit 6 §1-10, 13, audit 28 | Twelve people play an evening without help |
| 9 | **The other classes, maps and a payload**, one at a time, and balance from recorded matches | [DESIGN.md](DESIGN.md) | No spec has to be left out of a match to make it fair |
| 10 | **Our own look**, sci-fi horror anime**:** characters, maps, sounds, names. Before any public release nothing of WoW's is left | LOOK.md | The game is built and played without WoW's files, and a search finds none of its names |

**Maybe later:** large battlegrounds, and creatures. The research is kept in audits 4 and 6. Nothing is built for them now, but no rule may shut them out.

Before strangers play, SERVER.md §6 step 5 (separate processes) and the subjects marked *No* in STATUS.md, such as
privacy and patching, must be done.

**Can be done beside the steps**, since nothing else touches it: **the rest of the research on hero games** ([audit 16](audit/audit-16-hero-games.md), needed before 4g); the research for step 6; shadows in `render`; a Windows build of `core` and `game`; cooked files in
`assets` and `cook`.

### Combat UI and the social zone

**Recommended order for planning.** [Audit 28](audit/audit-28-ui-and-social-hub.md) separates
working features from research. The new features, prototypes and map need the user's approval
before implementation. These recommendations leave the 4d2 playtest and public access rules intact.

| When | Plan | Reject or revise if |
|---|---|---|
| 4d1 combat tests | Clickable target and focus frames, nameplates and action buttons. Rebind keys with conflict detection and reset. Try interrupting focus while attacking the main target. | A click passes through to someone else, a hidden unit leaks information, or casting at focus changes the main target. |
| 4d1 builds and talents | Spellbook, movable spells on per-spec bars, settings and talent previews. Reuse the opponent's public build preview for character inspection. | Rearranging spells fires one or changes cooldowns, tooltips disagree with the accepted build, or inspection reveals private combat state. |
| After 4d2, locally | Try a shared training courtyard with solo practice, spectators and opt-in duels. Allow staying indefinitely without queueing. | A solo player needs a partner to practise interrupts, logging in forces matchmaking, or a spectator can affect a duel. |
| Before 4e, then 4g | Clickable ally frames before healer testing. In 6v6 show one team roster, mark party members and add score and objective feedback. | A healer loses the intended ally on roster changes, or a respawn leaves a frame linked to the wrong unit. |
| 5 | Finish keyboard access, text entry, readable defaults, movable frames and saved layout preferences. | Chat or rebinding fires combat actions, or a resize leaves controls unreachable with no reset. |
| 6–8, before public play | Persistent identity, friends, party invitations, nearby chat, whispers, party chat, ignore, mute and reports. Test queue entry and return to the same group. | Party membership depends on the match team, an ignored player can issue challenges, or a failed transfer strands a player. |

Keep being online, occupying an area, belonging to a party and entering a queue independent.
Test a ready check during a duel, cancellation, disconnect and return after a match. See the
[duel and queue trials](audit/audit-28-ui-and-social-hub.md#a-hangout-that-survives-an-empty-server).
With [equal gear and no loot](DESIGN.md#decided), favour a cosmetic collection when there are
looks to collect. Revisit bags only if players have items to manage.

### Anime scenes and playable rules

**Design direction and research.** For each signature mechanic, cite a scene, explain the choice
on each side and show how players can make it. If only the effect or costume is recognisable,
revisit the design. [Audit 29](audit/audit-29-anime-scenes.md) separates scenes from our adaptations.

Use *Naruto* for village life, assignments and promotion, *World Trigger* for squad tactics
and equipment, and *Hunter × Hunter* for pursuit and deception. Keep the sci-fi horror
setting in [DESIGN](DESIGN.md#decided). Other shows can supply a specific encounter.

**Home, assignment, field test, public duel and return.** These proposals await approval.
Keep the 4d2 combat review, first 6v6 objective and equal gear. Try each exercise separately.

| Experience and scene | What the player would do | Reject or revise if |
|---|---|---|
| [Village hub and missions](audit/audit-29-anime-scenes.md#1-home-missions-and-political-factions) · Naruto 6 | Meet the client, assemble a squad and leave on an escort. When ambushed, decide who pursues and who protects the client. Return to the same yard to spar or socialise without queueing. | Chasing every enemy always works, or a solo player needs a partner just to practise. |
| Political factions · Naruto 38, 125 and 216 | Represent a village at a public trial. Later answer a request for help from yesterday’s rival. | Allegiance splits friends, restricts matchmaking or grants the largest faction a combat advantage. |
| [Ninja rank exam](audit/audit-29-anime-scenes.md#2-rank-exam-and-dedicated-pvpve) · Naruto 27 and Shikamaru’s promotion, Frieren 19 | Recover complementary credentials from rivals, catch a difficult quarry with the squad intact, then fight public duels. Publish the qualifying objectives. Allow promotion after a conceded duel. | Winning a duel decides every promotion, hidden scoring decides a pass, or exit camping beats the field exercise. |
| Dedicated **PvPvE** · Jujutsu Kaisen 14–15 | Explicitly opt into a hunt with hostile players and monsters. Delay the rival squad while allies pursue the priority creature. Keep story missions safe from invasion. | Waiting to steal the last hit dominates, or removing the creature changes no decision. |
| [Bounty hunt](audit/audit-29-anime-scenes.md#3-bounties-and-pursuit) · Hunter × Hunter 14 and 16, Shippuden 75–77 | Stalk an assigned quarry while another hunter tracks you. Take proof and decide how to reach the exchange. End pursuit with the assignment. | Waiting at the exchange beats tracking, or players can pursue someone into town or another session. |
| [Real-time 1v1 and guild challenges](audit/audit-29-anime-scenes.md#4-arena-guild-wars-and-battlefield) · World Trigger 42–43, DanMachi II 4 | Spar with an opposing ace, adapt in a rematch, then try organised 6v6. Later compare attacking and defending a headquarters with a second route inside. | Roster size beats tactics, or the siege always funnels both sides through one door. |
| Battlefield, much later · Gun Gale Online II 2 and 6 | Test squad survival as rising water closes routes. Choose when to leave cover for high ground. Start with complete builds. | Starting elevation decides the winner or another queue makes ordinary matches hard to find. |
| [Dungeons and special missions](audit/audit-29-anime-scenes.md#training-and-progression) · Frieren 24–25 | Face replicas using the squad’s public builds. Tell a teammate how to beat your own abilities and decide who fights whom. | Copies require hidden input knowledge, ignore combat rules or reward the same solution against every build. |
| Techniques, equipment and talents · Naruto’s training, World Trigger 73 and S2 5 | Practise one part of a technique with a mentor, then combine it with an ally’s movement. Show the selected talent through the body or equipment. | Progress requires grinding for more damage or equipment duplicates a talent’s power. |
| Companions · Naruto 69 and 132 | Send a tracking companion down one trail while covering another in a story mission. | The companion solves the pursuit automatically or becomes a compulsory PvP upgrade. |

Keep village standing, demonstrated mastery and competitive rating separate.
See the [village mission, field exam and pursuit scenarios](research/design/villages.md).
Try [social practice and challenges](#combat-ui-and-the-social-zone) before faction politics.

### Weapon silhouettes and movement

See the [anatomy and equipment study](research/design/anatomy.md) and [animation comparisons](research/design/movement.md).

**Before choosing or commissioning final movement animations**, review how each fighter
carries their weight and where their weapon comes from. The existing movement comparisons
can continue with stand-ins. This review adds no gameplay step and authorises no asset
purchase, commission, equipment change or implementation.

**Agreed for the Living Weapon.** [The melee](DESIGN.md#the-first-class-the-living-weapon)
fights low, with blades on the arms and tendrils from the lower back. The caster stands
upright with shoulder crystals and a glowing chest core. The Rogue's sword and dagger
on the [free mannequin](../data/free/held_items.txt) are deliberate [combat test equipment](audit/living-weapon-numbers.md#9-what-is-missing).
Keep them for the baseline. A sword grip should have no bearing on the final running pose.

**Proposed visual directions for review.** The [four classes](DESIGN.md#the-four-classes)
have different sources of power. The details below remain open. Reserve a carried sword
primarily for Curse User melee so players can recognise that threat at a distance.

| Class | Melee | Caster or ranged | Healer or support |
|---|---|---|---|
| Living Weapon | Grow and retract forearm blades | Fire shards from the shoulders and Beam from the chest | Mend with living threads |
| Machine Body | Deploy mechanical blades or strike with reinforced fists | Use a wrist wire or built-in hacking interface | — |
| Psychic | — | Turn loose objects into projectiles through telekinesis | Shape barriers and move allies with free hands |
| Curse User | Carry a cursed sword or other tool, or fight with reinforced fists | Work through seals or talismans | Channel healing through the hands |

**First comparison to plan.** Can a player recognise the melee from behind during an
ordinary run, and can an opponent read the attack in time? Compare a compact arm swing
with swept-back arms. Watch the blades and tendrils during a strafe, reversal, jump,
running landing and moving Slash. Try the idea of a short curved edge for Slash and a
blade extending along the forearm during Impale's wind-up. The instant Impale must
remain immediate. Reject a pose that needs a sword grip, clips through the body,
hides a warning or suggests extra reach.

Review the [held-item motions and sounds](../LOOK.md#keeping-it-replaceable) and the
[`mainBlade` effects](../data/classes/kit_effects.txt) for Slash, Rend and Impale before
proposing a replacement. Preserve combat equipment stats, reach, hit timing, controls
and collision. Check both players' views at normal speed and gameplay distance.

### Dash and Lunge

**4d1 design review.** Dash should feel like explosive ninja footwork. Lunge should feel
like the Living Weapon's tendril moving the body. Both use the same travel and collision
code. [Dash travels at 32 yards/s and Lunge at 42](audit/living-weapon-numbers.md#2-both-specs).
Each has its own 15 s cooldown. Neither costs a resource or starts the global cooldown.

| Move | Choice the player makes | Motion to compare |
|---|---|---|
| Dash (F), both specs | Choose a direction at the press, even without a target. Move 8 yards in 0.25 s. | Plant a foot, drive low and catch the weight on arrival. Make sideways and backward pushes readable. |
| Melee Lunge (7) | Choose an enemy 8–25 yards away and close along the line to their position at launch. | The tendril snaps taut and pulls the torso ahead of the feet. |
| Caster Lunge (7) | Choose an enemy in the same range and recoil 15 yards away along the launch line. | The tendril drives the body back. Brace on arrival. Reject a sped-up backward walk. |

**Test the picture.** Start each clip with both moves ready. At normal gameplay distance,
with sound muted and the action bar hidden in the recording, ask which move the opponent
used and which they can still use. Compare forward Dash with melee Lunge and backward Dash with caster
Lunge, including a wall stop. Preserve the first movement tick, collision, facing and
control on arrival. The animation must never imply that the enemy is pulled or tracked.

**Test the choice.** Start with both moves ready. At a pillar, compare dashing to cover,
closing for Lash and saving Dash by using Lunge. In an open chase, compare matching Dash
with saving it for a sideways escape. Repeat after Impale throws the target. Record the
next legal escape or interrupt, the ground held and which move each player saved.
Check both views against the server directly and under delay. Separate prediction errors
and refused inputs from tactical failures.

**Reconsider the two buttons** if the moves remain interchangeable across those fights
after the motion and knockback comparisons. Matching Dash on one open stretch is
insufficient evidence. If the decisions differ but the moves look alike, revise the
motion first. Any new animation or mechanical redesign needs separate approval.

### Living Weapon playtests

These are checks during the existing steps. Keep the agreed kit, numbers and order of work.
The [design review](audit/audit-24-living-weapon.md#review-verdict) separates tests that can
be played now from ideas that still need a user decision.

1. **4d1, current duel.** Compare spending instant Impale with holding Energy for Lash.
   Try a committed Beam, a fake, an early Harden and an escape. Repeat the
   [nine-yard Court fight](audit/audit-24-living-weapon.md#nine-yards-on-the-court).
   Change just the route, whether the defender stops, or whether fast Beam is ready.
   Check what the victim could do during Pin as well as after it.
2. **4d1, movement.** Separate a bad decision from a refused input or a position correction.
   Review [landing and casting order](audit/movement-investigation.md#what-changed-on-the-movement-branch)
   separately from [late jump direction](audit/movement-investigation.md#the-running-jump-at-step-7000)
   before proposing air steering.
   Run the [Dash and Lunge comparison](#dash-and-lunge). Check takeoff, landing, facing,
   contact and loss of sight near a wall.
   Compare the five-yard throw from two and 4.75 yards. Does it put the victim within
   Lunge range, or give them an escape? Record how the actual range rules treat both gaps.
3. **4d1, talents and 4d2.** [Swap one public row](audit/audit-25-classes-and-talents.md#talent-depth)
   at a time. Compare an experienced player's best routine against a player adapting to the
   opponent. Swap specs, repeat directly and with 100 ms each way and 2% simulated loss.
   Keep both views and the server outcome. Ask why the loser lost before showing the replay.
   Use the [rematch protocol](audit/audit-24-living-weapon.md#rematch-protocol) and the user's
   [depth criteria](DESIGN.md#how-we-would-know). The user decides whether 4d2 passes.
4. **4e and 4g, when supported.** Test a real and a feigned target switch, then a late third
   attacker and overlapping defences. Include [an Infest transfer](audit/audit-24-living-weapon.md#who-inherits-infest)
   and [a rescue on the point](audit/audit-25-classes-and-talents.md#team-fights-that-could-disprove-the-roster).
   Record whether a response could finish in time and what ground it cost.

**If the duel fails**, identify the specific failure before changing damage or adding a class.
Use the [experimental mechanics](#experimental-gameplay-mechanics) to compare possible answers on paper.

### Experimental gameplay mechanics

**Research unless a specific scope is recorded under [Living Weapon duel](#living-weapon-duel) or [Strain and Overgrowth](#strain-and-overgrowth).**
These proposals add no scheduled work and change no [agreed decisions](DESIGN.md#the-first-class-the-living-weapon).
For example, the original talent allows charging Beam while moving. Paying a Shard and
stopping halfway are separate proposals. Each experiment needs its own plan and the user's
explicit approval before any code is written. Passing a test does not grant that approval.

Start with the problem in the existing game. If a player can already read and counter it,
keep the simpler rule. The comparisons below describe what would disprove each idea.
For any future authorised test, change one rule at a time, repeat the same opening with
roles swapped and follow the [rematch protocol](audit/audit-24-living-weapon.md#rematch-protocol).
Check both views against the server directly and with simulated delay and loss. If a cue
or input arrives late, isolate that fault before judging the mechanic.

#### Combat rhythm and impact

The [fight research](audit/audit-26-combat-rhythm.md) asks whether players can read a threat,
force a commitment and change the outcome on the next exchange. **All of these are unapproved.**
Compare presentation first, with identical inputs, damage and contact times. Consider changing
recovery only if players can identify a decision the current timing prevents.

| Proposal | Comparison | Reject if |
|---|---|---|
| Readiness and feints | Compare the existing bonus cue with a compact blade at three stacks. Approach, then spend the bonus or hold it to draw Harden. Repeat without enough Energy. Give the ordinary wind-up its own shoulder draw. | Players mistake the bonus for a committed thrust or guaranteed ability to fire, the instant gains a delay, or the feint needs a false bar or hit cue. |
| Impact and the recipient | Give Slash, Rend and Lash distinct gestures. Compare a clean hit, absorption, armour breaking and an interrupted Beam from both gameplay cameras. Repeat with sound muted and with another enemy casting. | Players still confuse the outcomes, a reaction implies control loss, or the effect hides the next warning, delays an input or masks another interruptible cast. |
| Light and heavy recovery | Compare the current global cooldown with a shorter recovery after a light attack and a longer one after a heavy attack. Keep the pair's total time fixed. Try repeated lights, a missed heavy, a target switch and a chase. | Repeating lights wins regardless of defence, the same pair always wins, or the new timing changes which inputs work when a different animation plays. |
| Early Impale | Use an earned instant Impale during the third Slash’s recovery at the usual Energy cost. Add exactly the time saved to recovery after the thrust. Compare an escaping target, a target holding Harden and a caster threatening Beam. | Firing early always wins, no realistic opening can afford it, the time can be borrowed twice, or the next ordinary attack can start sooner. |
| Planted finish | Compare stationary Beam with a mobile opening at the same total duration. Require a stop to finish, allow Lash throughout and keep the final warning readable on fast Beam. Isolate this from the [stored Shard cost](#living-weapon-duel). | Movement always wins, the game stops the player automatically, or an opponent who saved Lash loses the chance to act because the fast warning arrives too late. |

**Burst test for every timing proposal.** Use the [calculated eight-yard duel](audit/audit-26-combat-rhythm.md#six-seconds-at-eight-yards)
as a control. Compare holding the third Shard with spending it. Vary the timing, add cover,
swap sides and let the defender learn the trick. When team play is available, add a second
attacker, then a late target switch. Measure health lost between real chances to defend,
including attacks in flight and periodic damage. Reject a change if an informed defender with
a ready answer cannot make it count even with correct anticipation, or if simultaneous button
presses reliably beat preparation. A button still locked, out of range or too late on the server
does not count as an answer. These tests set no new damage or timing targets.

#### Movement

Compare the [movement sketches](audit/audit-23-ninja-movement.md#smaller-shared-prototype-considered)
with ordinary jumping. Resolve the [late direction question](audit/movement-investigation.md#review-before-air-steering)
before interpreting a change in landing position.

| Proposal | Comparison | Reject if |
|---|---|---|
| Air steering | Allow a limited turn during a voluntary jump. Try landing beside cover, reversing input and hitting a wall. Compare chasing on foot with repeated jumps. | A turn reverses the launch, restores speed lost on contact, or repeated jumps beat grounded pursuit and escape without sacrificing control. |
| Wall kicks | Use a fresh press against a blocking wall to redirect one jump. Repeat on a seam, corner, glancing contact and forced knockback. | A scrape or held key triggers a kick, a single jump permits repeated climbing, or a player can routinely erase knockback or bypass cover. |

#### Living Weapon duel

**Different outcomes on 21 December 2026.** Shared tendril reached the combined playtest.
[Delayed Pin](research/Pin.md) failed its pursuit test in simulation. The slowed pursuer
could keep running on the same line. At exact eruption a queued move could also spend
its cooldown without travelling. Keep the current stun. Any new Pin proposal needs review.

- **Shared tendril at ordinary cost.** Bind and Lash each cost 25 Energy. A paid Lash launch
  releases only the user's own Bind, even on a miss or against another enemy. A rejected
  request or an unlaunched reservation releases nothing. In [Naruto 8–9](audit/audit-29-anime-scenes.md#shared-tendril-has-a-close-scene-match)
  an ally forces a captor to give up the hold. Try a second enemy threatening Beam, then
  faking it. Reject if Lash first always bypasses the sacrifice or a release never buys an escape.
- **Delayed Pin, simulation only.** Compare today's stun with a one-second delay, two-yard
  radius at the original target position, eligible interrupt without school lock and a
  two-second root subject to diminishing returns. Check whether a pursuing opponent ever
  needs to change direction. Keep the live row, protocol, warning display and visuals unchanged.

**Other alternatives below remain unapproved.** In particular, Slash retrieval and the
[Energy waiver](#living-weapon-resources) are separate from the paid Lash experiment.

Compare [melee and caster alternatives](audit/audit-24-living-weapon.md#other-living-weapon-alternatives)
with the agreed kit. If standing casts rarely get an opening, examine the
[planted finish](#combat-rhythm-and-impact) before adding the [Shard cost](audit/audit-24-living-weapon.md#a-moving-opening).
Keep stored progress in reserve as a separate alternative.

| Proposal | Comparison | Reject if |
|---|---|---|
| Retrieve the tendril with Slash | Bind occupies Lash until release or a Slash on the bound target. Try a real Beam, a fake, Lash before Bind and a second enemy casting. | Lash before Bind sidesteps the trade in every matchup tested, or ordinary attacks repeatedly free a target the player meant to hold. |
| Partial mobile casting | Spend a stored Shard to move through Beam's opening half, then stand to finish. Compare full, partial and empty stores against a saved interrupt and cover. | The moving start always wins because the shot replenishes before it matters, a saved interrupt cannot threaten the finish, or an unintended moving start spends a shot. |
| Situational Impale | The wind-up pushes the victim away. The earned instant keeps them close. Compare a chase, a rescue and a wall with Lunge ready and spent. | The same version wins both pursuit and rescue regardless of spacing, or the throw guarantees another engagement even when the victim saves an escape. |
| Delayed Pin in live play | Warn at the target's position before a crystal erupts, interrupting and rooting a victim still there. Compare an alert runner, a slowed runner and a caster choosing whether to finish. | An alert, free runner cannot clear the warning in live play, or even a slowed target escapes routinely without changing its intended action. |
| Prepared crystal trap · [Shippuden 87](audit/audit-29-anime-scenes.md#delayed-pin-has-a-weaker-scene-match) | Leave a visible crystal at the caster’s feet and retreat around a corner. Can the opponent chase through it, detour or refuse the bait? | Every retreat guarantees safety, or a pursuer cannot see the danger before committing. |
| Stored casting progress | Leave a vulnerable crystal after abandoning a partial Beam. Return and spend a Shard for a shorter cast, or let a pursuer crush it. Compare holding ground with relocating. | Repeated cancellations bank progress, camping the crystal always beats moving, or the opponent cannot see and destroy it before reuse. |

#### Living Weapon resources

**Research only. No prototype or implementation approved.** [Audit 27](audit/audit-27-biological-resources.md)
asks whether seeing what an opponent has spent changes the next exchange. Keep today's Energy,
Mana and stored Shards fixed. For independent Bind and Lash, use the earlier comparison at `b556010`. Change one rule at a time.
Hold damage, movement, cooldowns and Harden fixed. Keep the Strain trials and talent choices separate.

| Proposal | Comparison | Reject if |
|---|---|---|
| Caster without Mana costs | Track refusals and voluntary saving in a duel, prolonged pressure and, when available, successive fights with healing. Keep Shard recovery unchanged. | Removing Mana erases a useful reason to conserve, retreat or exhaust the caster, or makes sustained pressure unanswerable. A short duel alone is inconclusive. |
| Predictable crystal regrowth | Remove only the random Infest refill. Compare a real rush with a feint as the next crystal matures. Repeat with multiple infections and a death transfer. | Forced waiting or a fixed volley replaces target choices, or opponents still cannot judge when to advance. |
| Pay for Pin | Compare the existing stun with one or two stored Shards spent at launch. Try firing all three shots, holding two for a rush and rescuing an ally. Keep delayed Pin and mobile Beam separate. | The price never changes the next decision, saving two always wins, or firing the last shot leaves no credible answer. Check the [recharge timing](audit/audit-27-biological-resources.md#would-paying-for-pin-change-the-chase). |
| Redirect Bind into Lash | A Lash launch frees the bound victim and spends the grip's existing investment, even on a missed interrupt. Compare independent buttons and the [earlier Slash retrieval idea](#living-weapon-duel) separately. Try a fake Beam and a second caster in reach. | Lash before Bind always avoids the choice, the saving makes Bind the routine opener, or players cannot tell which victim they freed. |
| Visible commitments | Show mature shoulder crystals or an occupied tendril, one cue per comparison. Use ordinary cameras, partial cover, another fighter and Pin on cooldown. Ask what the defender changed before revealing the replay. | The cue hides another threat, implies guaranteed readiness, requires counting tiny details or never helps an opponent choose when to act. |

#### Strain and Overgrowth

**Approved for isolated testing only.** [Trial records and limits](research/Strain.md) · [Initial rules](audit/living-weapon-numbers.md#2-both-specs).
Each row starts from the same duel. The first 1.5 seconds of the transformation use the global cooldown and count toward its duration. The caster can defend in these tests but has no ultimate to spend Strain on yet.

| Comparison | Strain per 1% of victim maximum health removed, attacker / victim | Overgrowth | Question that could rule it out |
|---|---|---|---|
| Baseline | 1 / 1 | +50% outgoing and +20% incoming for 12 seconds | Does immediate activation or copying the opponent always win? |
| Shorter attack window | 1 / 1 | +50% outgoing for 8 seconds, +20% incoming for 12 | Can the defender recognise and exploit the final four seconds? Reject if a routine defence covers every attack or only adds waiting. |
| Earlier access for the attacker | 1.2 / 0.8 | Both factors for the full 12 seconds | Does the first successful exchange settle the duel, or does the defender still have a choice that can reverse it? |

**What happened in the scripts.** Shortening the attack phase left all 480 caster records unchanged. In melee mirrors 29 wins became losses and 10 became unresolved at the cutoff. The weighted version gave some attackers earlier access, but those openings already favoured them. Keep these results separate from claims about human recognition or balance.

An even trade of half a health bar each fills both meters in all three trials. With 60% dealt and 35% lost, the baseline gives 95 each. The last row gives 100 and 90. These are calculations before a spend. Try holding the transformation to draw Harden or an escape. Reverse roles and keep a no-spend control. Reject a version that rewards taking avoidable hits, lets a team maintain permanent transformations, or leaves a ready defender without a usable answer after the cue. Review actual recognition separately from scripted outcomes. Last Stand, Clash and Open Core remain separate.

#### Ultimates and team defence

Compare [Open Core variants](audit/audit-24-living-weapon.md#other-living-weapon-alternatives)
separately. Judge the warning and direction lock before adding an ally to the comparison.

| Proposal | Comparison | Reject if |
|---|---|---|
| Directional ultimates | Compare targeted Open Core with a visible lane that locks before release. Try a sidestep, cover and an ally holding the victim in place. | The lane follows a dodge after locking, an unrestrained target has no time to leave, or casual movement avoids even a well-prepared shot. |
| Body interception | Compare the same shot with and without a single ally stepping into its path. Repeat with an accidental crossing, overlapping bodies and cover. | The rescuer cannot tell who will be hit, accidental blocks routinely decide fights, or standing in front protects the team without a meaningful cost. |

## 5. How drift looks

Stop the agent and ask when you see one of these in a change:

- The name of a spell, class or map, or a number without a source, in D code outside a `test` folder.
- `if` for one spell, one side or the player. Or a rule that works only for two units.
- A document changed afterwards to fit the code, without saying so; or code that contradicts a document, with a promise to change it later.
- A change to `tools/checkdeps`, a removed test or a changed expected number to make the checks pass. A number in a test changes only with a new calculation by hand.
- "WoW does it like this" without a file and function. Or only an emulator as the source, where WoW's tables could be asked.
- **Something new that nobody asked for:** a class, a spec, an ability, a name, a mode, an option. Or a `bool` that is handed from function to function to choose between two ways.
- A copied table or function with small changes, instead of only the difference.
- A second way to do what a module already does: another timer, another table reader, another random number generator.
- A step that grows. What is found on the way goes into STATUS.md, not into the same change.
- "Done" without the output of `tools/check.sh`, or without having run the program.

## 6. Traps we have already met

- The ids in `data/baseline/spells.txt` are ours and small. WoW's id stands in the comment above the row.
- Bot fights say nothing about balance; the mage's bot stands still.
- When a test and the rules disagreed, the test was usually wrong. Work the number out again before touching `game`.
- Tests that need WoW's files are skipped without `local/wow.txt`, and say so. A green run with skipped tests is not a full one.
- `dub` needs `--skip-registry=all`, and `source ~/dlang/dmd-2.114.0/activate` first.
- The development certificate and its key are written to `local/server`. Never commit them.
- `apps/server` takes any name as a ticket. It is not a login.
- A queued message leaves only with `flush`, `receive` or `close`, also in the in-memory pair. A test that forgets it waits for ever.
- To look at the server: build `apps/server` and run `apps/server/server --all` from the repository.

## 7. Ending a piece of work

1. `tools/check.sh`, and the program itself run once.
2. STATUS.md: what is done, what is missing, what nobody has tried. This file: cross out the step, or correct it.
3. Show the user the result and the open questions. Commit, merge and push only when they say so.

## 8. Reviewing

Whoever wrote a change does not see its faults. **Let a new session review it**, one that has not read the conversation in which it was written, and give it only the
branch, the task and this section.

1. Answer three questions first: **What was invented? What was special-cased? What was copied?** Then whether `tools/approved.txt`, `tools` or CLAUDE.md changed, and where the
   user agreed to it. `tools/check.sh` lists such changes at its end.
2. Read the whole difference from `main`, not the report about it. Compare it with the document that owns the subject, and with section 5.
3. Open the places in WoW's client or the emulators that it names. Do they say what is claimed?
4. Run `tools/check.sh` with `local/wow.txt` in place, so that nothing is skipped.
5. Measure the claim with something other than the author's own tests. This is how three faults were found in `net` although all its tests passed.
   The program for it is `~/engine-research/netlab`: last message before a close, segments for 1000 messages, time for 80 connections.
6. Break the code on purpose in two or three places. If no test notices, the tests are not finished.
7. Report faults first, each with the way to make it happen. Then say what was not checked.

**Whoever wrote it does not merge it.** Merge into `main` only when the review has no open fault and the user agrees. Branches are merged one at a time, with all checks run again after each.
