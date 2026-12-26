# Audit 3: movement, maps and the world

How WoW 3.3.5a moves players and creatures, checks them, and handles collision, sight, visibility, zones, instances and world objects.
**Used today:** §0 (our choice), §1, §4, §6 and §7 for one small map; grounded travel at the end. **Not built:** creatures (§3, §5), zones and triggers (§8, §9), fall damage (§20) and everything for an open world.
"Ours" lines were checked against the code on 21 December 2026. Sources and prefixes as in [audit 1](audit-1-combat.md). "S" is TC:Entities/GameObject/GameObject.cpp.
"Derived" is arithmetic, "estimate" is not measured. Nothing was run.

## 0. The main decision: simulate intents, or trust positions

WoW's client computes its own position and reports it. TC relays the packet to everyone nearby before any check of its own (TC:Handlers/MovementHandler.cpp:477-498), and the function that accepts it tests only that the coordinates are valid (TC:Entities/Unit/Unit.cpp:12868-12903). **Ours simulates inputs on the server.**

| | WoW: trust and check | Ours: simulate intents |
|---|---|---|
| Cheating | 31 cheat types to infer from results (VM:Anticheat/MovementAnticheat/MovementAnticheat.h:21-55) | Speed, fly, teleport, wall climb and no-fall hacks have nothing to send. Bots, aim help and wall hacks remain |
| Speed, root, knockback | An order, a counter and a client acknowledgement for each | The server changes state at a tick and the owner corrects itself |
| Feel | Own movement is never corrected | Corrections show when prediction is wrong: snares, roots, knockbacks |
| Bandwidth | On change plus a 500 ms heartbeat (WC:Object/Movement.cpp:39) | Inputs up, snapshots down. Real sizes are in [audit 8](audit-8-connection.md) |
| Replay, disputes | Not possible | Follows from logged inputs |

How ours works: [SERVER.md](../../SERVER.md) "Movement", [audit 14](audit-14-prediction.md) and the [movement foundation](movement-foundation.md).

## 1. Player movement

- **Speeds** in yards per second: walk 2.5, run 7, run back 4.5, swim 4.722, swim back 2.5, fly 7, fly back 4.5; turn and pitch 3.14 rad/s (TC:Entities/Unit/Unit.cpp:88-112).
- **Gravity** 19.2911 yd/s² (WC:Object/MovementShared.cpp:35-40). Terminal speed 60.148, or 7 with feather fall (18-21). A jump starts at 7.9555 up, 9.0967 from water (1764). Derived: it peaks at 1.64 yards and lasts 0.82 seconds on flat ground.
- Jumping is refused while hovering, rooted, falling or flying (1739-1766). There is **no air steering**: a direction pressed in a moving jump is stored for landing, though a standing jump may start to move (1188-1219).
- **Body:** radius 1/3, height 2.0278, step up 1.0 (WC:Object/Movement.cpp:1747-1749). Walkable slope is cos 0.6428, 50 degrees; for units no client controls 0.1736, 80 degrees (475, 2563).
- **Speeds do not add.** The strongest increase wins, mounted and unmounted use different auras, then "always" multipliers, then only the strongest slow, then a floor (TC:Entities/Unit/Unit.cpp:8470-8606). Backward speeds take slows only (8472-8475).
- **Orders with a counter:** every speed, root, knockback, feather fall, hover, water walk, fly, gravity, collision height (WC:Object/Movement.cpp:4978-5152).
- **Time sync:** the server filters samples by median and deviation, assumes equal latency both ways and applies changes over 25 ms (TC:Handlers/MovementHandler.cpp:1003-1066). The client keeps 32 skew samples (WC:Object/Movement.cpp:221-238).
- **Others** are moved toward their next queued event, capped at 60 yd/s (WC:Object/Movement.cpp:565-605), and extrapolation fades after 500 ms (520-561).
- **Avoid.** TC checks the returned counter and value only for speeds (TC:Handlers/MovementHandler.cpp:557-651). Replies to root, hover, water walk, feather fall, fly and gravity are read and dropped (743-964), so a client may ignore a root. Bad flag combinations are silently stripped (46-140). Fly spell state is patched into the knockback function (TC:Entities/Unit/Unit.cpp:12189-12190), and a comment calls the speed change a hacky fix (8639-8644).

**Ours:** `data/baseline/movement.txt` holds these numbers except walk, fly, turn rate and feather fall. `stepBody` in `game/movement.d` is the one step, 60 times a second, on client and server. Steering in a running jump is refused as in WoW.
Whether to change that is open, see [ROADMAP](../ROADMAP.md).

## 2. Server validation and anticheat

- VM is the only strong one. It evaluates penalties every 4000 ms (VM:Anticheat/MovementAnticheat/MovementAnticheat.h:57). Per packet it tests null time, changed jump speed, multi-jump, desynchronised time, teleport, forbidden area, false transport, wall climb, missing fall time and speed (MovementAnticheat.cpp:626-748).
- Speed is compared with an extrapolation from the last packet, with a 10% allowance (1276-1331). On rejection it sends the old position back and ignores packets for about 100 ms plus latency (712-742).
- AN compared distance over run speed with elapsed time, tolerated 350 ms, rooted the player for 5 seconds, then kicked (AN:MovementHandler.cpp:478-520). dmangos puts a player back who exceeds run speed (DM:GAMEPLAY.md:57-59).
- It infers cause from effect, so it can be wrong: overspeed on transports is allowed double (1328), and one test assumes bots do not strafe (1404-1480). Penalties are config (235-268), but battleground start bounds are in code (1215-1260).

**Ours:** the server takes no more inputs than time allows (`server/intent.d`), so there is no position to check. Impossible reaction times and input patterns of bots are not looked at yet.

## 3. Splines and creature movement

- The server sends one packet with the whole path and duration, and both sides compute the same curve (TC:Movement/Spline/MoveSplineInit.cpp:57-143). A new move starts from the current point on the old curve. Speed is capped at 50 for flying, otherwise at the larger of 28 and four times run speed (121). A factor of 0.66 for seeking help (117).
- 19 generator types, a default and three priorities (TC:Movement/MovementDefines.h:26-77).
- **Chase** stops when the unit cannot move, is casting or lost its target; it repaths when the target's position changed, and shortens the path to contact distance (TC:Movement/MovementGenerators/ChaseMovementGenerator.cpp:94-240).
- **Wander** takes 2 to 10 steps then pauses 4 to 10 seconds, values the source says come from observation (RandomMovementGenerator.cpp:75-180, same directory).
- The client also interpolates fall and parabolic arcs (WC:Object/MovementShared.cpp:257-289).
- **Avoid** generators that start other generators while updating, with delayed actions and asserts (TC:Movement/MotionMaster.cpp:280-323). One order per unit is enough.

**Ours:** none for creatures. One message per path is very cheap: keep the idea.

## 4. Collision, height, line of sight, liquids

- A map is 64x64 grids of 533.33 yards, each 8x8 cells of 66.67 (TC:Grids/GridDefines.h:34-56). Height compares the terrain grid with building models within 50 yards below (TC:Maps/Map.cpp:2484-2520).
- **Line of sight** tests static models and dynamic objects, **not terrain** (2870-2879), so a hill does not block a spell. **Between two players it runs from head to head**, at collision height; only for other units is the end a point on the target's hit sphere (TC:Entities/Object/Object.cpp:1207-1251).
- **Loose models do not stop spells.** For a spell the server leaves out M2 models, such as fences and lamps, and asks only buildings (TC:Spells/Spell.cpp:5373, AC the same; VM leaves out nothing). The client stops feet at both (`0x100111`, WC:Object/Movement.cpp:1501; WC:WorldClient/Map.cpp:6381). So a thing can stop feet and not sight. The bridge of Tomoshibi does it with `letsSightThrough`, and a lower solid inside for what is drawn.
- Liquid compares level minus height: above body height is under water, above 0 is in water, above -0.1 is on it (TC:Maps/Map.cpp:2635-2720). A map special case is copied from the client (2651-2653).
- **Avoid** two worlds that disagree: TC's collision data serves spells, AI and fall checks, not players. Moving transports are not in it (TC:Entities/Object/Object.cpp:1419).

**Ours:** `game/collision.d`, one set of triangles for movement and sight on both sides, built from the rows in `data/maps`. Sight runs head to head. Everything solid blocks it, hills too, unless a solid `letsSightThrough`.
Players do not block each other. What WoW does there was not checked.

## 5. Pathfinding

- Recast/Detour mesh. At most 74 points, smoothed every 4 yards (TC:Movement/PathGenerator.h:33-37). It searches 3x5x3 yards for a start polygon, then 50 high (TC:Movement/PathGenerator.cpp:136-149). A point more than 7 yards from the mesh counts as far, a number the source doubts (211-213). Steep ground is allowed in combat (647-694).
- **Avoid:** with no mesh it goes straight through walls (172-208, 629-645). On ships pathfinding is skipped, marked as a hack (TC:Entities/Transport/Transport.cpp:327-329).

**Ours:** none, only needed for creatures and bots. The mesh should come from the same collision map.

## 6. Grids, visibility, object updates

- Each map tick: dynamic collision, sessions, respawns, players and the cells near them, active objects, transports, changed fields, scripts, weather, moves, then visibility (TC:Maps/Map.cpp:762-911). **Creatures think only near a player or active object.**
- Default sight is 100 yards on continents, 170 in instances, 533 in battlegrounds and arenas (TC:Entities/Object/ObjectDefines.h:23-37); size classes for creatures 25 to 400. Visibility is recomputed every 1000 ms (TC:Grids/NGrid.h:29).
- **Avoid:** a moved player visits everything within 533 yards, although he sees 100 (TC:Maps/Map.cpp:955). AI aggro inside the visibility pass (TC:Grids/Notifiers/GridNotifiers.cpp:128-203). Field changes built again for each receiver (TC:Maps/Map.cpp:3008-3028). A grid loads in the middle of a tick (533-553). All maps wait for the slowest (TC:Maps/MapManager.cpp:218-239). No gap was seen between enter and leave distance, so objects on the edge may flicker.
- VM lowers sight one yard at a time when a tick is slow, and raises it later (VM:Maps/Map.cpp:1068-1081). It changes rules: a player may no longer see his attacker.

**Ours:** `server/area.d` checks every unit for every viewer in each step: appears within 533 yards, lost beyond 543 (`data/server/areas.txt`). No grid; for twelve players none is needed.

## 7. Stealth, invisibility, detection

Order: always or never visible, distance, staff, ghosts, then detection (TC:Entities/Object/Object.cpp:1548-1635). Invisibility has types; the viewer needs enough detection in every type (1671-1700). Stealth is a distance test. **The emulators disagree:**

| | TC (3.3.5) | VM (1.12) | CM |
|---|---|---|---|
| Player against equal player | (30 + 5x(level-1) + detect - stealth) x 0.3, plus reach (1702-1775) | 9 yards, 1.5 per level | Own function, not read |
| Always seen | Within combat reach | 1.5 yards | Not read |
| From behind | Never | 9 yards less | Never (CM:Entities/Unit.cpp:9607-9610) |
| Cap | 30 yards | 30, and a config limit | 30 for players by constant name only |
| Alert | +8% and 1.5 yards | +5 yards | Not read |

VM's numbers are from measurements listed in its source, for level 1 to 32 (VM:Objects/Unit.cpp:6576-6651). TC says its constants are not in the client data (1742-1744). Hidden units are not sent to the client.

**Ours:** `canSee` in `game/space.d` is TC's formula at level 80, tested in every step instead of once a second. No alert, detection or invisibility. Only WoW's Rogue uses it.

## 8. Zones, areas, exploration

- Area id comes from the model, else the terrain, else the map (TC:Maps/Map.cpp:2581-2615); zone is its parent (2617-2633). Entering an area gives free-for-all, sanctuary and rest rules (TC:Entities/Player/Player.cpp:6769-6803); entering a zone changes PvP, weather, channels and auras (6805-6896).
- Discovery is a bit per area and gives XP from a table; more than five levels above an area, it falls 5% per level (6186-6263).
- **Avoid:** world states in a large switch on zone number (8498 onward). Indoor state updates only with some movement packets (TC:Handlers/MovementHandler.cpp:538-553).
- Words: our "area" is one simulation on the server. WoW's AreaTable is a "zone" (GAMEPLAY §6).

## 9. Area triggers

- Every 100 ms **the client** tests spheres and boxes, sends a heartbeat and the trigger id, and stays quiet until it leaves (WC:Object/ObjectClient/Player_C.cpp:10937-10996). The server checks the player is near (TC:Handlers/MiscHandler.cpp:548-574), then tries script, quest, inn, battleground and teleport in a fixed order (575-693).
- **Avoid:** a modified client can hide a trigger, a fast player can pass through between tests, and returning early means one trigger cannot do two things.

**Ours:** none. A control point or a spawn room is such a volume; test it on the server against the simulated body.

## 10. Resting

Gain per second is next-level XP / 72000 x 0.125, online or offline (derived: 5% of a level in 8 hours); offline in the wild 0.031 (TC:Entities/Player/Player.cpp:17426-17438). Cap 1.5 x next-level XP / 2 (20978-20987). It doubles kill XP until used (9136-9144). Online gain is computed only when a 3% roll passes (1088). Leaving an inn is found by a zone timer (1118-1124).

## 11. Teleports and map change

- **Near:** the server sets a flag, sends the new place and waits for the acknowledgement (TC:Handlers/MovementHandler.cpp:356-399). **Far:** checks, stop combat, pet and auras, remove from the old map, send the new world, wait for the client to load, check again, fall back to the home bind (193-354; TC:Entities/Player/Player.cpp:1539-1775).
- A class and map number (1652) and an aura number (TC:Handlers/MovementHandler.cpp:343) are in code. No time limit was seen for a client that never acknowledges.

**Ours:** none within a match. A respawn is a near teleport: the client must drop its unacknowledged inputs, and nobody may interpolate across the jump.

## 12. Maps, instances, difficulty, lockouts

- **Which copy:** permanent bind, then saved copy at login, then the group's, then one's own, else new (TC:Maps/MapInstanced.cpp:151-200). Entry checks difficulty, raid, copies per hour (default 5) and requirements (TC:Maps/MapManager.cpp:131-216; TC:World/World.cpp:1511), then full, fight in progress and wrong bind (TC:Maps/Map.cpp:3851-3883).
- Killing a flagged creature in a raid or heroic dungeon binds **everyone inside** (TC:Entities/Unit/Unit.cpp:11155-11160; TC:Maps/Map.cpp:4129-4165). Boss states are saved at each change, and a finished boss can never go back (TC:Instances/InstanceScript.cpp:340-386).
- An empty copy unloads after 30 minutes (TC:World/World.cpp:1012). A raid reset sends those inside home after 1 minute (TC:Maps/Map.cpp:4087-4103). Reset periods come from map and difficulty data (TC:Instances/InstanceSaveMgr.cpp:300-420).
- **Avoid:** saves that live by lists of players and groups pointing to them (247-264), resets by blocking queries at load (271-288), progress as one text string (TC:Instances/InstanceScript.cpp:400-470).

## 13. Taxi flights

A route is a chain of paths; the player is a passenger on a curve at 32 yd/s (TC:Movement/MovementGenerators/FlightPathMovementGenerator.cpp:31). Points within 40 yards are removed at joints (195-239). Stations are known after the first visit (257-285). At a map border the client tells the server that the curve has ended (TC:Handlers/TaxiHandler.cpp:225-245). Each further leg is charged in flight and a failed payment is ignored (120-124).

## 14. Transports, ships, elevators

- A ship follows a smoothed path with acceleration, braking and stops, computed at load (TC:Maps/TransportMgr.cpp:125-358). Its place is a function of time modulo the period, applied every 200 ms (TC:Entities/Transport/Transport.cpp:121-239). Passengers keep a local offset, limited to 75 yards (TC:Handlers/MovementHandler.cpp:426-470, 434). Changing map teleports them (Transport.cpp:617-693).
- TC does not know where an elevator is: that code is commented out (S:495-528). AC does, interpolating frames and carrying passengers (AC:Entities/Transport/Transport.cpp:969-1071).
- If one is built: its place as a pure function of the tick, so that client and server agree.

## 15. Vehicles

Sitting is an aura that places a unit on a seat, interrupts its cast, dismounts it, sends its pet away, roots it, and if the seat controls, gives it the vehicle's movement and ability bar (TC:Entities/Vehicle/Vehicle.cpp:426-484, 790-914). Accessory units 386-410. Immunities are picked by creature and vehicle numbers in code (160-220).

## 16. Mounts

An aura that changes the model, sends the pet away (an arena pet is stunned instead), changes body height and speed kind, and breaks auras flagged for it (TC:Entities/Unit/Unit.cpp:8124-8210). Flying is tested by area and zone (TC:Spells/SpellInfo.cpp:1545). Using an object dismounts inside the object function (S:1627-1628).

## 17. Interactable objects (gameobjects)

One entity kind with a type, 24 numbers whose meaning depends on the type, a state (open, closed, broken), flags and a lock. The client builds one handler per type (WC:Object/ObjectClient/GameObject_C.cpp:1909-2012) and picks cursor, highlight and distance. The server has a state machine (S:454-800) and a switch for use (S:1614-2200). Distances are in code twice (client constructors, S:2802-2838).

| Type | Client | Server |
|---|---|---|
| 0 Door | Solid only when closed; refuses use while moving (CGGameObject_C_Type_Door.cpp:14-58) | Opens, closes again after a time; collision follows state (S:1646, 2575-2591) |
| 1 Button | Like a door, other error (Button.cpp:6) | Same code as a door |
| 2 Quest giver | Quest cursor, opening animation (QuestGiver.cpp:14-70) | Gossip menu (S:1651) |
| 3 Chest | Animated only (Chest.cpp) | Loot, restock time, group roll (S:555, 744); opened by a spell, not by use |
| 4 Binder | 10 yards (Binder.cpp:6; S:2814) | No use case in TC |
| 5 Generic | Cannot be used; may be highlighted (Generic.cpp:12-24) | Scenery, sparkle for a quest (S:1416) |
| 6 Trap | Animated (Trap.cpp) | Arms, searches a radius, casts, cools down, default 4 s (S:480, 654-714, 767) |
| 7 Chair | Seats 1 yard apart, refuses if you sit there (Chair.cpp:45-125) | Nearest free seat, moves you there, sit pose (S:1676-1756) |
| 8 Spell focus | Highlight only (SpellFocus.cpp) | A crafting spell looks for it |
| 9 Text | Opens the book window (Text.cpp:31-45) | Distance only |
| 10 Goober | Animated (Goober.cpp) | General "click me": page, gossip, event, quest credit, linked trap, spell (S:1759-1821) |
| 11 Transport | Plays elevator frames by time (Transport.cpp:82-140) | See section 14 |
| 12 Area damage | Distance 0 (AreaDamage.cpp:6) | No use case in TC |
| 13 Camera | Nothing extra (Camera.cpp) | Cinematic and event (S:1823-1843) |
| 14 Map object | A building model (MapObj.cpp) | None |
| 15 Ship | Handler inside GameObject_C.cpp:1110 | Section 14 |
| 16 Duel flag | Highlight, no use (DuelArbiter.cpp) | Marks a duel |
| 17 Fishing bobber | Long distance (GameObject_C.cpp:1518) | Splash, skill roll, loot or junk (S:530-553, 1846-1926) |
| 18 Ritual | Animated (GameObject_C.cpp:1563) | Counts different helpers, then casts (S:1929-2029) |
| 19 Mailbox | Opens mail window itself (Mailbox.cpp:12-35) | Mail handlers; distance made 10 instead of 5 (S:2829-2834) |
| 21 Guard post | No handler, marked so (WC:Object/GameObjectDef.h:29) | Not found |
| 22 Spell caster | Animated (SpellCaster.cpp) | Casts on the user; may need same group (S:2031) |
| 23 Meeting stone | Animated (GameObject_C.cpp:1558) | Both need the level; summons the target (S:2064-2092) |
| 24 Flag stand, 26 dropped flag | 5.56 yards (FlagStand.cpp:6, FlagDrop.cpp:6) | Battleground takes the flag, breaks stealth (S:2095-2184) |
| 25 Fishing pool | Highlight, no use (FishingHole.cpp) | Loot through the bobber (S:2127) |
| 27 Minigame | 5.56 yards (MiniGame.cpp:6) | No use case in TC |
| 29 Capture point | Adds the capture bar to the UI (CapturePoint.cpp:29-56) | CM ticks every 5 s in the object (CM:Entities/GameObject.cpp:597-604); no case in TC's S |
| 30 Aura generator | Highlight, no use (AuraGenerator.cpp) | CM sets only its state (CM:Entities/GameObject.cpp:279-281); found no aura logic |
| 31 Dungeon difficulty | Shown only for the matching difficulty (DungeonDifficulty.cpp:61-100) | Distance only |
| 32 Barber chair | One seat; refused while shapeshifted (BarberChair.cpp:14-36) | Moves you, opens the shop (S:2186-2200) |
| 33 Destructible building | Four model states, separate collision (GameObject_C.cpp:1524-1549) | Health, intact, damaged, destroyed, events (S:2396-2500) |
| 34 Guild bank | Animated (GameObject_C.cpp:1553) | Distance only here |
| 35 Trap door | Solid while closed; opening drops those on it (TrapDoor.cpp:41-74) | No use case in TC |

**Avoid:** spell and entry numbers in code: a ritual (1993-1999), a meeting stone (2087-2090), flags (2167-2177). Bomb traps arm after a fixed 10 s (485-487). Battleground buffs are recognised by two odd field values (793). The trap search is marked as a hack (683).

**Ours:** none. If objects come, compose them from named parts (look, blocks, use, timer, trigger, capture) instead of 35 types.

## 18. Phasing

32 bits per object; two see each other if any bit is shared (TC:Entities/Object/Object.h:372-374). Phase auras combine, and normal phase applies only without any (TC:Spells/Auras/SpellAuraEffects.cpp:1583-1620). A table gives auras by zone and quest (TC:Spells/SpellMgr.h:469-488). The mask also steers collision (S:2609-2625). dmangos instead hides single spawns by quest state, for passive creatures (DM:QUEST-PHASING.md:12-30).

## 19. Weather, time of day, world states

- Weather changes per zone on a timer: 30% none, 30% better, 30% worse, 10% strong change, by season from a table (TC:Weather/Weather.cpp:70-192), using the server's local clock (95-98). Intensity below 0.27 shows as clear (286-289).
- Login sends the date and a speed of 1/60 game minute per second (TC:Entities/Player/Player.cpp:22453-22455); the client runs on alone (WC:Game/GameTime.cpp:22-50).
- World states are numbered values for score bars and capture points.

**Ours:** none. The score of the 6v6 mode is the first use.

## 20. Environment damage

- **Fall:** share of maximum health = 0.018 x (height - safe fall) - 0.2426, from 14.57 yards (TC:Entities/Player/Player.cpp:24837-24886; same in CM:Entities/Player.cpp:24341 and VM:Objects/Player.cpp:20959). Derived: 69 yards kills. The comment says 14.57 is where the formula gives zero; it is 13.48, so the first damaging fall costs about 2%. AN uses fall time squared (AN:MovementHandler.cpp:174-195). One aura number by hand (24870).
- Breath 180 s, fatigue 60 s, fire 1 s (692-716). Then each second health/5 plus a random value up to level, marked unsure by the source; lava does 600 to 700 whatever the level (718-853). Slime damage is off because of one city (832-835).
- The client reports positions and fall time; the server subtracts heights (25166-25170), so a client can hide a fall.

**Ours:** none. The simulated landing already knows the height.

## 22. Not checked

- Server cost of simulated players on a large map.
- AC, CM, VM and AN were compared only where cited. AC's visibility, AC and CM instance code, VM's teleport and flag tests, and CM's stealth distance function were not read.
- Client code for monster-move decoding, vehicles, taxi, weather drawing and day/night light was not read. The ship, ritual, stone and bank handlers in GameObject_C.cpp were read only in part.
- Server sides of guild bank, mailbox, spell focus, duel flag and capture points outside GameObject.cpp; "no use case in TC" means only that file's use switch.
- Whether players block each other in WoW. Instance extension, raid reset broadcast, outdoor PvP, battleground and dungeon-finder code.
- Emulator numbers marked as unsure by their authors were not compared with retail. The client decompilation may contain errors.

### Grounded travel, 21 December 2026

WC:Object/Movement.cpp CMovement_C::OnSpline (6573) accepts timed points. ApplyMovement
(5186) follows an active spline. Object/ObjectClient/Unit_C.cpp OnKnockBackLocal (13306)
reads horizontal and vertical speeds and direction. Movement.cpp OnLaunchLocal (1066)
and Launch (1846) handle an impulse. None of these keeps a player on the ground over a fixed distance.
**The grounded sweep is ours** (`game/sweep.d`, `game/travel.d`).

It bounds how far the body may advance by the shortest distance from the upright capsule's axis to each triangle,
edges and corners included. A floor point on the same triangle at both ends proves continuous support, because the triangle is convex.
It splits the piece where the supporting triangle or the curvature changes, and stops on the near side of a gap. Water boxes are tested across the piece too.
Body size, slope and swim depth are those of `movement`.
