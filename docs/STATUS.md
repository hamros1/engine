# Status

Last updated 18 December 2026. Change this file in the same commit as the work it describes.

## Where the work stands

| Part | State |
|---|---|
| `core`, `tools/checkdeps`, `tools/check.sh` | Done for what exists. Tested on Linux only; **Windows has never been built** |
| `game`: fight | Done without graphics: 2 classes, 21 spells, 10 talents, any number of sides. Missing: healing, silence, forms, stack groups, respawn |
| `game`: movement, collision, line of sight | Done on one small arena: running, jumping, steps, slopes, swimming. Missing: falling damage, doors, moving platforms |
| `platform`, `gpu`, `render`, `ui`, `net`, `protocol`, `assets`, `client`, `server` | Not started |

## Next

1. Client prediction under simulated delay, jitter and loss, still without graphics.
2. Poisons and the rest of the rogue's damage. The mage beats the rogue in most bot fights, and the gear numbers are guesses of our own.
3. A window and the client slice: camera, targeting, action bar, frames, one grey human. **Then stop until the fight is fun.**

The full order is in [GAMEPLAY-AUDIT.md](GAMEPLAY-AUDIT.md), section 4.

## Research

*Yes*: read in detail in several sources, written down with a plan. *Partly*: we have a design, but did not study how WoW or others do it, or did not
finish. *No*: at most mentioned. **A subject that is not *yes* gets researched before its code is written.**

| Subject | Done? | Where, or what is missing | Needed before |
|---|---|---|---|
| Stats, ratings, powers, health | Yes | audit 1 §2-4 | done |
| Weapons, swing timers, hit tables, armour, resilience | Yes | audit 1 §5-8 | done |
| Spells, auras, procs, stacking, diminishing returns | Yes | audit 2 | done |
| Movement, collision, maps, visibility, stealth | Yes | audit 3 | done |
| Creatures, threat, encounters, quests, loot | Yes | audit 4. Pathfinding only in outline | Creatures |
| Items, slots, sockets, enchantments, trade, mail, auction | Yes | audit 5 | Items |
| A real set of level 80 PvP gear, as numbers | **No** | Ours are invented, so fights are not comparable with WoW yet | Balance |
| Queues, matchmaking, battlegrounds, arena rating | Yes | audit 6 §8-10. Alterac, Strand and Isle in one emulator only | Public matches |
| Chat, groups, guilds, moderation | Yes | audit 6 §1-7, 13 | Public matches |
| What the interface shows: frames, bars, tooltips, targeting, macros | Yes | audit 6 §14-21 | Client slice |
| The interface toolkit: layout, text, fonts, input, focus | Partly | ARCHITECTURE 3.3 has the contract; WoW's frame code was only sampled | `ui` |
| **Animation**: states, blending, upper body while running, timing of hits | **No** | One line in the build order. The client's `Model2` (14,000 lines) was not studied | `render`, client slice |
| Rendering: draw order, lighting, terrain, water, culling | Partly | Module borders only | `render` |
| Camera | Yes | audit 6 §15 | Client slice |
| Sound | Partly | What plays when: audit 6 §22. Mixing, distance and limits: nothing | `audio` |
| Prediction and other players' motion | Partly | SERVER "Movement"; audit 3 §0-1 | Next step |
| **Opcodes and messages** | Partly | The format is designed. There is no list of which messages the game needs, how often, and how large | `protocol` |
| **Authentication** | Partly | One decision: password over TLS, then a signed ticket. No password storage, recovery, second factor or session rules | `server` |
| **Encryption** | **No** | "Encrypted stream" and nothing more: no handshake, library, keys or UDP plan | `net` |
| Server structure, services, failures | Yes | SERVER.md | `server` |
| Storage: schema, migrations, backups | Partly | Transactions are designed; the rest is not | `store` |
| Cheating: bots, aim, modified clients | Partly | audit 3 §2 covers movement | Public matches |
| Launcher, patching, crash reports | **No** | | First outside tester |
| Watching matches and replays | **No** | Replays follow from determinism; viewing them is not designed | After arena |
| Accessibility: colours, text size, key remapping, gamepad | **No** | | Client slice, at least colours and keys |
| Teaching a new player | **No** | | First outside tester |
| Privacy, age and legal duties when strangers have accounts | **No** | | Public test |
| How we judge "fun": who plays, what we measure | **No** | | End of the client slice |

**Limits of all of it.** The rules come from emulators and a decompiled client, and emulators may share each other's mistakes. Nothing was compared with
recordings of the real game. Each report ends with a list of what it did not check.

## Open decisions

None blocks the next step. The list is in GAMEPLAY-AUDIT.md, section 5.
