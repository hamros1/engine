# Audit 3: movement, maps and the world

Roots for references. TC, AC = emus/{trinity,azeroth}/src/server/game. CM, VM = emus/{cmangos,vmangos}/src/game. AN = antrix-src/src/game. DM = dmangos/docs. WC = wow-dev/WoW/Source. GP, AR, SV = our GAMEPLAY.md, ARCHITECTURE.md, SERVER.md.
TC, AC and the client are 3.3.5, VM is 1.12, AN is an early emulator. Claims marked "derived" are my arithmetic, "estimate" is not measured. Nothing was built or run. Section 22 lists what was not checked.

Every system below uses the same eight points: 1 how it works, 2 client and server split, 3 data, 4 flaws, 5 port plan, 6 dependencies, 7 size, 8 priority.

## 0. The main decision: simulate intents, or trust positions

WoW's client computes its own position and reports it. TC relays the packet to everyone nearby before it applies any check of its own (TC:Handlers/MovementHandler.cpp:477-498), and the function that accepts the position tests only that the coordinates are valid (TC:Entities/Unit/Unit.cpp:12868-12903). Our design says the opposite: clients send intents (SV:202). This is the right choice for a game with arenas, but the documents do not yet pay for it.

| | WoW: trust and check | Ours: simulate intents |
|---|---|---|
| Cheating | 31 cheat types to infer from results (VM:Anticheat/MovementAnticheat/MovementAnticheat.h:21-55) | Speed, fly, teleport, wall climb and no-fall hacks have nothing to send. Bots, aim help and wall hacks remain |
| Speed, root, knockback | An order, a counter and a client acknowledgement for each | The server changes state at a tick; the owner corrects itself. No acknowledgements, no refusing to acknowledge |
| Feel | Own movement is never corrected | Corrections are visible when prediction is wrong: snares, roots, knockbacks, moving platforms |
| Server CPU | Almost none for players | A capsule sweep per player per step, against full collision data. Not measured |
| Bandwidth | On change plus a 500 ms heartbeat (WC:Object/Movement.cpp:39) | Input up at tick rate, state down per viewer. At 20 Hz and 12 bytes that is 240 B/s per visible mover, 24 kB/s for 100 (estimate) |
| Simulation | Client only, so no agreement needed | Client and server must run the same step on the same data, or tolerate small differences |
| Replay, disputes | Not possible | Follows from logged inputs |

**What intents require, all missing from the three documents:** an input message with sequence number, tick, buttons and facing; a "last input processed" number in the owner's state; a ring of unacknowledged inputs on the client, replayed on correction; an error tolerance and a smoothing rule; a limit on inputs per second, which is the only "speed check" left; an input buffer on the server for jitter; a rule for missing inputs; a stated choice on lag compensation.

## 1. Player movement

**1. How it works.** Movement is a set of flags plus position, facing, pitch, fall time, jump vector and transport offset.
- Base speeds in yards per second: walk 2.5, run 7, run back 4.5, swim 4.722, swim back 2.5, fly 7, fly back 4.5; turn and pitch 3.14 rad/s (TC:Entities/Unit/Unit.cpp:88-112).
- Gravity 19.2911 yd/s² (WC:Object/MovementShared.cpp:35-40). Terminal speed 60.148, or 7 with feather fall (WC:Object/MovementShared.cpp:18-21). Jump starts at 7.9555 up, 9.0967 from water (WC:Object/MovementShared.cpp:1764). Derived: a jump peaks at 1.64 yards and lasts 0.82 seconds on flat ground.
- Jumping is refused while hovering, rooted, falling or flying (WC:Object/MovementShared.cpp:1739-1766). There is **no air steering**: pressing a direction in a moving jump is stored for landing, though a standing jump may start to move (WC:Object/MovementShared.cpp:1188-1219).
- Default body: radius 1/3, height 2.0278, step up 1.0 (WC:Object/Movement.cpp:1747-1749). Walkable slope is cos 0.6428, 50 degrees; for units no client controls it is 0.1736, 80 degrees (WC:Object/Movement.cpp:475,2563).
- **Speeds do not add.** The strongest increase wins, mounted and unmounted use different auras, then "always" multipliers, then only the strongest slow applies, then a floor (TC:Entities/Unit/Unit.cpp:8470-8606). Backward speeds take slows only (8472-8475).
- Orders with a counter: every speed, root, knockback, feather fall, hover, water walk, fly, gravity, collision height (WC:Object/Movement.cpp:4978-5152).
- Time sync: the server filters samples by median and deviation, assumes equal latency both ways and applies changes over 25 ms (TC:Handlers/MovementHandler.cpp:1003-1066). The client keeps 32 skew samples (WC:Object/Movement.cpp:221-238).

**2. Client and server.** The client does all physics, collision, falling and swimming. It shows others by moving them toward their next queued event, capped at 60 yd/s (WC:Object/Movement.cpp:565-605), and damps extrapolation after 500 ms (520-561). The server relays, saves, and orders changes. **3. Data.** Hardcoded and should be data: base speeds (two identical tables), gravity, jump speeds, slope, step, body size per model, pending-change timeouts.

**4. Flaws to avoid.**
- TC checks the returned counter and value only for speeds (TC:Handlers/MovementHandler.cpp:557-651). Replies to root, hover, water walk, feather fall, fly and gravity are read and dropped (743-964), so a client may ignore a root.
- A comment there calls the speed-change handling a hacky fix (TC:Entities/Unit/Unit.cpp:8639-8644).
- Bad flag combinations are silently stripped, so nobody sees the cheat or the bug (TC:Handlers/MovementHandler.cpp:46-140).
- Fly spell state is patched into the knockback function (TC:Entities/Unit/Unit.cpp:12189-12190).

**5. Port plan.** \`game.movement\`: \`MoveState\` (position, velocity, facing, pitch, \`Medium\` {ground, air, water, flying}, fall start height, platform id and local offset, forced motion), \`MoveInput\`, \`stepMove(state, input, world, tuning)\`. Tables \`movement\` (constants) and \`bodies\` (radius, height, step). \`client.predict\` holds the input ring. **Missing** from GP: its \`Unit\` has no velocity, facing, medium or body. **Contradiction:** GP:134 gives one formula for all stats; speed is "strongest wins". Give each stat a stacking rule in its data. **Contradiction:** SV:107 lets areas tick at 20 or 60 Hz. The same input then gives different jumps and different prediction. Use one movement step everywhere, such as 60 Hz sub-steps, whatever the send rate.

**6. Dependencies.** Collision, auras, protocol. **7. Size** XL. **8. Priority** slice: prediction cannot be added later without rewriting combat, protocol and camera.

## 2. Server validation and anticheat

**1. How it works.** VM is the only strong one. It evaluates accumulated penalties every 4000 ms (VM:Anticheat/MovementAnticheat/MovementAnticheat.h:57). Per packet it tests null time, changed jump speed, multi-jump, desynchronised time, teleport, forbidden area, false transport, wall climb, missing fall time and speed (MovementAnticheat.cpp:626-748). Speed is compared with an extrapolation from the last packet, with a 10% allowance (1276-1331). On rejection it sends the old position back and ignores packets for about 100 ms plus latency (712-742). AN compared distance over run speed with elapsed time, tolerated 350 ms, rooted the player for 5 seconds, then kicked (AN:MovementHandler.cpp:478-520). dmangos puts a player back who exceeds run speed (DM:GAMEPLAY.md:57-59).

**2. Client and server.** The client is not involved. **3. Data.** VM keeps penalties in config (235-268), but battleground start bounds by map and coordinate in code (1215-1260).

**4. Flaws.** It infers cause from effect, so it needs tolerance and can be wrong: overspeed on transports is allowed double (1328), and one test assumes bots do not strafe (1404-1480).

**5. Port plan.** Simulation makes nearly all of it unnecessary. Keep \`server.intent\` checks: input rate against server time, finite numbers, facing range, sequence order, message rate. Add \`server.audit\` counters for impossible reaction times and input patterns. **SV contradicts itself** (SV:202 against SV:206): "clients send intents, never results" and "movement is checked against speed and collision". With intents there is no result to check. Delete the second or say which model is meant.

**6.** Player movement. **7.** S. **8.** core: rate limits from the first public test; pattern detection later.

## 3. Splines and creature movement

**1. How it works.** The server sends one packet with the whole path and duration, and the client plays it; the server computes the same curve for its own position (TC:Movement/Spline/MoveSplineInit.cpp:57-143). A new move starts from the current point on the old curve. Speed is capped at 50 for flying, otherwise at the larger of 28 and four times run speed (121). Behaviours are 19 generator types, with a default and three priorities (TC:Movement/MovementDefines.h:26-77).
- Chase stops when the unit cannot move, is casting or lost its target; it repaths when the target's position changed, and shortens the path to contact distance (TC:Movement/MovementGenerators/ChaseMovementGenerator.cpp:94-240).
- Wander takes 2 to 10 steps then pauses 4 to 10 seconds, values the source says come from observation (RandomMovementGenerator.cpp:75-180, same directory).

**2. Client and server.** The server decides and the client interpolates, also for fall and parabolic arcs (WC:Object/MovementShared.cpp:257-289). One message per path is very cheap; keep this idea. **3. Data.** Waypoints and wander radius are data. Hardcoded: pause ranges, chase contact distance, help-seek factor 0.66 (TC:Movement/Spline/MoveSplineInit.cpp:117).

**4. Flaws.** Generators can start other generators while updating, so TC needs delayed actions and asserts (TC:Movement/MotionMaster.cpp:280-323).

**5. Port plan.** \`game.ai.motion\`: a plain union \`MoveOrder\` {hold, follow, chase, flee, wander, patrol, returnHome, forced}. AI writes one order; a separate pass turns it into motion. No nested generators. Players under fear, charge or knockback use the same \`forced\` order. Send paths as \`(start tick, speed, points)\`. **Missing** in GP: its AI section names no movement orders. Forced movement in the client's own prediction is also missing.

**6.** Pathfinding, collision. **7.** L. **8.** slice for chase and return home; patrol and wander are core.

## 4. Collision, height, line of sight, liquids

**1. How it works.** A map is 64x64 grids of 533.33 yards, each 8x8 cells of 66.67 (TC:Grids/GridDefines.h:34-56). Height compares the terrain grid with building models within 50 yards below (TC:Maps/Map.cpp:2484-2520). Line of sight tests static models and dynamic objects, **not terrain** (2870-2879), so a hill does not block a spell. Its start is the player's collision height, and its end a point on the target's hit sphere (TC:Entities/Object/Object.cpp:1207-1251). Liquid state compares level minus height: above body height is under water, above 0 is in water, above -0.1 is on it (TC:Maps/Map.cpp:2635-2720).

**2. Client and server.** The client collides with everything. TC's server uses its data for spells, AI and fall checks, not for players. **3. Data.** Extracted height, model, liquid and mesh files. A map special case for liquids is in code, copied from the client (2651-2653).

**4. Flaws.** Two worlds that disagree: what blocks the client is not what blocks the server. Moving transports are not in the server's collision tree (TC:Entities/Object/Object.cpp:1419).

**5. Port plan.** \`cook\` writes one \`CollisionMap\` per map, read by client and server: static triangles with a material, volumes (water, lava, no-fly, indoor), separate "blocks movement" and "blocks sight" bits. \`game.collision\` offers \`sweepCapsule\`, \`rayClear\`, \`mediumAt\`, \`groundBelow\`, all pure. Dynamic blockers (doors, walls, platforms) are a small list per area. Decide openly that terrain blocks sight. GP:186 says "levels are data, including collision", but AR names no such format, and "flat ground" (AR:491) hides the work. **Missing:** which code builds and shares the format; a hash in the handshake so client and server data match.

**6.** Cook, assets. **7.** XL. **8.** slice: a ramp, wall, ledge, pillar and pool at least, or the slice does not test the hard part.

## 5. Pathfinding

**1. How it works.** Recast/Detour mesh. At most 74 points, smoothed every 4 yards (TC:Movement/PathGenerator.h:33-37). It searches 3x5x3 yards for a start polygon, then 50 high (TC:Movement/PathGenerator.cpp:136-149). A point more than 7 yards from the mesh counts as far, a number the source doubts (211-213). Creatures walk on ground, plus water and magma where allowed; steep ground is allowed in combat (647-694).

**2. Client and server.** Server only. **3. Data.** The mesh, built per map. Agent size is fixed there. Hardcoded: all limits above.

**4. Flaws.** With no mesh it goes straight through walls (172-208, 629-645). On ships pathfinding is skipped, marked as a hack (TC:Entities/Transport/Transport.cpp:327-329).

**5. Port plan.** \`game.nav\` behind \`findPath(from, to, agent, budget)\`, a mesh cooked from the same \`CollisionMap\`, two or three agent sizes in data. A missing path is a visible failure: the creature evades and the log names the place. Limit paths per tick and spread the rest. The mesh library must give the same answer on every server; the client never predicts paths. **Missing** in all three documents.

**6.** Collision. **7.** L. **8.** core. A flat arena with pillars can use simple steering first; dungeons cannot.

## 6. Grids, visibility, object updates

**1. How it works.** Each map tick: dynamic collision, sessions, respawns, players and the cells near them, active objects, transports, send changed fields, scripts, weather, moves, then visibility (TC:Maps/Map.cpp:762-911). **Creatures think only near a player or active object.** Default sight is 100 yards on continents, 170 in instances, 533 in battlegrounds (TC:Entities/Object/ObjectDefines.h:23-37). Moves are gathered and visibility recomputed every 1000 ms (TC:Grids/NGrid.h:29).

**2. Client and server.** The server creates, updates and removes objects. The client holds what it is told. **3. Data.** Distances are config; per-creature size classes 25 to 400 yards are data.

**4. Flaws.**
- A moved player visits everything within 533 yards, although he sees 100 (TC:Maps/Map.cpp:955).
- AI aggro runs inside the visibility pass (TC:Grids/Notifiers/GridNotifiers.cpp:128-203), tying rules to networking.
- Field changes are built again for each receiver (TC:Maps/Map.cpp:3008-3028).
- A grid loads its objects in the middle of a tick (533-553).
- All maps wait for the slowest (TC:Maps/MapManager.cpp:218-239).
- I saw no gap between the enter and leave distance, so objects on the edge may flicker.
- VM lowers sight one yard at a time when a tick is slow, and raises it later (VM:Maps/Map.cpp:1068-1081). Useful, but it changes rules: a player may no longer see his attacker.

**5. Port plan.** \`game.spatial\` (grid, queries in a fixed order) is used by rules. \`server.interest\` chooses who sees what, with enter 100 and leave 110 yards in \`areas\` data, and priority lists. Encode a change once and copy it to all viewers; only owner and group fields differ. Aggro is a rule in \`game.ai\` with its own timer. Activity: an area with no player sleeps, a cell wakes by distance. SV:117-141 covers ticks, priorities and budgets better than the emulators. **Missing:** radius, hysteresis, activity, and a rule that a reduced send rate never hides an enemy within combat range.

**6.** Protocol, areas. **7.** L. **8.** slice for grid and enter/leave; budgets are core.

## 7. Stealth, invisibility, detection

**1. How it works.** Order: always or never visible, distance, staff, ghosts, then detection (TC:Entities/Object/Object.cpp:1548-1635). Invisibility has types; the viewer needs enough detection in every type (1671-1700). Stealth is a distance test. **The emulators disagree:**

| | TC (3.3.5) | VM (1.12) | CM |
|---|---|---|---|
| Player against equal player | (30 + 5x(level-1) + detect - stealth) x 0.3, plus reach (1702-1775) | 9 yards, 1.5 per level | Own function, not read |
| Always seen | Within combat reach | 1.5 yards | Not read |
| From behind | Never | 9 yards less | Never (CM:Entities/Unit.cpp:9607-9610) |
| Cap | 30 yards | 30, and a config limit | 30 for players by constant name only |
| Alert | +8% and 1.5 yards | +5 yards | Not read |

VM's numbers are from measurements listed in its source, for level 1 to 32 (VM:Objects/Unit.cpp:6576-6651). TC says its constants are not in the client data (1742-1744).

**2. Client and server.** The server omits hidden units. That is the right model and ours. **3. Data.** All constants above are code; stealth and detection values are auras.

**4. Flaws.** The 1000 ms visibility pass delays detection. TC mixes sight, phase, ownership and staff rules in one function.

**5. Port plan.** \`game.perception\`: \`canPerceive(viewer, target)\`, used for visibility, targeting, area effects and AI alike; a \`perception\` table for the constants. SV says hidden enemies are never sent; good. **Missing:** detection range, alert state, and that footsteps, projectiles, combat log and area-effect hits must not reveal a hidden unit. GP has \`modStealth\` only: add detect, invisibility and detect invisibility.

**6.** Spatial grid, auras. **7.** M. **8.** core; slice only if the shapeshift class needs stealth.

## 8. Zones, areas, exploration

**1. How it works.** Area id comes from the model, else the terrain, else the map (TC:Maps/Map.cpp:2581-2615). Zone is its parent (2617-2633). Entering an area gives free-for-all, sanctuary and rest rules (TC:Entities/Player/Player.cpp:6769-6803); entering a zone changes PvP, weather, channels and auras (6805-6896). Discovery is a bit per area and gives XP from a table; more than five levels above an area, it falls 5% per level (6186-6263).

**2. Client and server.** The server decides. The client draws names, map and music. **3. Data.** Area tree, flags, levels, XP table: all data in WoW.

**4. Flaws.** World state contents are a large switch on zone number (8498 onward). Indoor state updates only with some movement packets (TC:Handlers/MovementHandler.cpp:538-553).

**5. Port plan.** Tables \`zones\` (tree, flags, music, light, weather) and painted volumes in the map. Rules raise \`enteredZone\` and \`leftZone\`. **Naming clash:** SV "area" is a simulation unit, GP \`areas\` is WoW's AreaTable. Call the first \`Area\` and the second \`Zone\`, with one word for each everywhere. GP gives the table no columns.

**6.** Map data. **7.** M. **8.** core for flags; exploration later.

## 9. Area triggers

**1. How it works.** Every 100 ms **the client** tests spheres and boxes of its map, sends a heartbeat and the trigger id, and stays quiet until it leaves that trigger (WC:Object/ObjectClient/Player_C.cpp:10937-10996). The server checks the player is near it (TC:Handlers/MiscHandler.cpp:548-574), then tries script, quest, inn, battleground and teleport in a fixed order (575-693). Teleport checks level, items, quests and raid, with a message.

**2. Client and server.** The client detects and the server decides. **3. Data.** Trigger shapes are client data, effects are server tables and scripts.

**4. Flaws.** A modified client can hide a trigger. A fast player can pass through between tests. Returning early means one trigger cannot do two things.

**5. Port plan.** Server side only: \`game.triggers\` sweeps the mover's path each step against \`volumes\` and raises enter and leave. A volume holds conditions and a list of effects from the same effect table as abilities, so a teleport is data. The client predicts nothing here. **Missing** in GP.

**6.** Collision, conditions. **7.** S. **8.** core: portals need it.

## 10. Resting

**1. How it works.** Resting is a flag from an inn or a city. The gain per second is next-level XP / 72000 x 0.125, online or offline (derived: 5% of a level in 8 hours); offline in the wild it is 0.031 (TC:Entities/Player/Player.cpp:17426-17438). The cap is 1.5 x next-level XP / 2 (20978-20987). It doubles kill XP until used (9136-9144). Leaving an inn is found when a zone timer tests the trigger again (1118-1124).

**2.** Server counts; client shows it. **3.** Factors are code. **4.** The online gain is only computed when a 3% dice roll passes (1088), to save work. **5.** \`characters\` stores a time and kind of rest; \`game\` computes the gain when needed, so no timer exists. Table \`rest\`. Missing in GP. **6.** Zones, XP. **7.** S. **8.** later: it is a retention feature, not a rule others need.

## 11. Teleports and map change

**1. How it works.** Near: the server sets a flag, sends the new place and waits for the acknowledgement (TC:Handlers/MovementHandler.cpp:356-399). Far: checks, stop combat, pet and auras, remove from the old map, send the new world, wait for the client to load, check again, fall back to the home bind (193-354; TC:Entities/Player/Player.cpp:1539-1775).

**2.** The client shows the loading screen and acknowledges. **3.** Destinations are data. **4.** A class and map number (1652) and an aura number (TC:Handlers/MovementHandler.cpp:343) are in code. I saw no time limit for a client that never acknowledges, and did not prove there is none.

**5. Port plan.** Near: a server change with a \`discontinuity\` mark, so the client drops its input ring and nobody interpolates across it. Far: SV "Changing area". **Missing:** a time limit and safe place when a step fails, what the old area shows meanwhile, invulnerability while loading, and who keeps pets and group across the change. Auras with a "lost on teleport" flag need a name in the aura data.

**6.** Coordinator, characters. **7.** M near, L far. **8.** near: slice (blink). Far: core.

## 12. Maps, instances, difficulty, lockouts

**1. How it works.** Which copy: permanent bind, then saved copy at login, then the group's, then one's own, else new (TC:Maps/MapInstanced.cpp:151-200). Entry checks difficulty, raid, the number of copies per hour (default 5), and requirements (TC:Maps/MapManager.cpp:131-216; TC:World/World.cpp:1511), then full, fight in progress and wrong bind (TC:Maps/Map.cpp:3851-3883). Killing a creature flagged for it in a raid or heroic dungeon binds **everyone inside** (TC:Entities/Unit/Unit.cpp:11155-11160; TC:Maps/Map.cpp:4129-4165). Boss states are saved at each change, and a finished boss can never go back (TC:Instances/InstanceScript.cpp:340-386). An empty copy unloads after 30 minutes by default (TC:World/World.cpp:1012). A raid reset sends those inside home after 1 minute (4087-4103). Reset periods come from map and difficulty data (TC:Instances/InstanceSaveMgr.cpp:300-420).

**2.** Server only; the client shows difficulty, warnings and locks.

**3.** Map and difficulty tables are data. Boss count, doors and minions are declared in scripts.

**4. Flaws.** A save lives by lists of players and groups that point to it (TC:Instances/InstanceSaveMgr.cpp:247-264). Progress is one text string a script writes and parses (TC:Instances/InstanceScript.cpp:400-470). Resets delete by blocking queries at load (TC:Instances/InstanceSaveMgr.cpp:271-288).

**5. Port plan.** Tables \`maps\`, \`difficulties\` (size, reset rule, modifiers) and \`encounters\` (bosses, doors opened, prerequisites). Durable rows \`Run\` {id, map, difficulty, created, expires} with one row per defeated encounter, and \`Lockout\` {character, map, difficulty, run, expires}. A reset is an expiry time that readers compare, not a job.
**Serious gap in SV:** an area node crash voids "a match in progress" (SV:194). That suits an arena; a raid on its eighth boss must come back. SV's durable table has no row for runs, lockouts, respawns or world state, and no service owns them. I propose that the group service chooses the run, the area writes encounter results, and \`characters\` (or a small \`runs\` table in \`store\`) commits them with the loot.

**6.** Groups, loot, coordinator. **7.** L. **8.** core for dungeon copies and encounter states; raid lockouts later.

## 13. Taxi flights

**1. How it works.** A character knows stations; a route is a chain of paths. The player becomes a passenger on a curve at 32 yd/s, without control (TC:Movement/MovementGenerators/FlightPathMovementGenerator.cpp:31). Points within 40 yards are removed at joints (195-239). Stations are known after the first visit (257-285).

**2.** The client plays the curve; at a map border it tells the server that the curve has ended (TC:Handlers/TaxiHandler.cpp:225-245). **3.** Nodes and paths are data; speed and trimming are code. **4.** Each further leg is charged in flight and a failed payment is ignored (120-124).

**5.** \`stations\` and \`routes\` tables; a flight is a \`forced\` move order along a curve, paid once before it starts. The server computes position from start tick. With areas, a flight across a border is a transfer: decide between short flights inside an area and a loading screen. Nothing in our documents covers it. **6.** Curves, areas. **7.** M. **8.** later: it needs an open world.

## 14. Transports, ships, elevators

**1. How it works.** A ship follows a smoothed path with acceleration, braking and stops, computed at load (TC:Maps/TransportMgr.cpp:125-358). Place is a function of time modulo the period, applied every 200 ms (TC:Entities/Transport/Transport.cpp:121-239). Passengers keep a local offset. Changing map teleports them (617-693). Elevators use an animation table and loop, or stop at two states.

**2.** The client moves the model by time and decides when it is aboard (TC:Handlers/MovementHandler.cpp:426-470), with the offset limited to 75 yards (434).

**3.** Paths and frames are data.

**4. Flaws.** TC does not know where an elevator is: that code is commented out (TC:Entities/GameObject/GameObject.cpp:495-528). AC does simulate them, interpolating frames and carrying passengers (AC:Entities/Transport/Transport.cpp:969-1071). NPCs aboard a ship are recreated after map change.

**5.** \`platforms\` table (curve, period, stops). Place is a pure function \`platformPose(id, tick)\`, so client and server agree and prediction can stand on it. A mover stores platform id and local offset; leaving adds platform velocity. **SV conflict:** "boat" is a border crossing between areas, but a boat with people aboard exists in two areas. Choose: the boat is scenery and boarding is a portal, or the boat is its own small area. I recommend the first. **6.** Movement, collision. **7.** L. **8.** elevators core (dungeons use them), ships later. Put \`platform\` in \`MoveState\` from the start.

## 15. Vehicles

**1. How it works.** Sitting is an aura that places a unit on a seat, interrupts its cast, dismounts it, sends its pet away, roots it, and if the seat controls, gives it the vehicle's movement and ability bar (TC:Entities/Vehicle/Vehicle.cpp:426-484, 790-914). A vehicle may carry accessory units (386-410).

**2.** The client moves the vehicle it controls. **3.** Seats, offsets and flags are data. **4.** Immunities are picked by creature and vehicle numbers in code (160-220). Boarding is an event that may run after either side is gone, hence the many asserts.

**5.** \`seats\` table; \`Unit.riding\` = {vehicle, seat}; a \`controls\` id saying which unit a client's inputs steer. Put that last field in now: mind control, pets and vehicles all use it. Missing in our documents. **6.** Movement, auras, ability bar. **7.** L. **8.** later, except \`controls\`.

## 16. Mounts

**1. How it works.** A mount is an aura. It changes the model, sends the pet away (an arena pet is stunned instead), changes body height and speed kind, and breaks auras flagged for it (TC:Entities/Unit/Unit.cpp:8124-8210). Flying is tested by area and zone (TC:Spells/SpellInfo.cpp:1545). **2.** The server applies it, the client draws. **3.** Mounts are spells and creature models. **4.** Using an object dismounts inside the object function (TC:Entities/GameObject/GameObject.cpp:1627-1628). **5.** Auras \`mounted\` and \`modMountedSpeed\`, flags \`outdoorsOnly\` and \`breaksOnDamage\` in ability data, no mount type in \`game\`. Aura kinds missing in GP:278-279. **6.** Auras, zones (indoor). **7.** S on the ground, L with flying. **8.** later; flying only if the world is built for it.

## 17. Interactable objects (gameobjects)

**1. How it works.** One entity kind with a type, 24 numbers whose meaning depends on type, a state (open, closed, broken), flags and a lock. The client builds one handler per type (WC:Object/ObjectClient/GameObject_C.cpp:1909-2012). The server has a state machine (TC:Entities/GameObject/GameObject.cpp:454-800) and a switch for use (1614-2200). "S" below is that file.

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

**2.** The client chooses cursor, highlight, distance and animation; the server checks and acts.

**3. Data.** Templates, locks and loot are data. Distances are in code twice (client constructors, S:2802-2838).

**4. Flaws.** Number fields have no names or checks. Spell and entry numbers sit in the code: a ritual (1993-1999), a meeting stone (2087-2090), flags (2167-2177). Bomb traps arm after a fixed 10 s (485-487). Battleground buffs are recognised by two odd field values (793). The trap search is marked as a hack (683).

**5. Port plan.** Not 35 types. An \`objects\` table composed of parts: \`look\` (model per state), \`blocks\` (movement, sight, by state), \`use\` (range, conditions, lock, cast ability, dismount), \`timer\` (close, restock, despawn), \`trigger\` (radius, ability, cooldown), \`seats\`, \`loot\`, \`opens\` (a UI view: mail, bank, book), \`capture\`, \`health\`, \`platform\`. State changes run effects. Door, chest, trap, chair, portal, shrine and flag are then rows. This needs an \`Object\` entity beside \`Unit\`. GP calls opening a chest an ability, which is right, but has no table or entity for the chest: **the biggest missing content type in GP**.

**6.** Abilities, loot, collision, conditions. **7.** L for the parts, S for each kind. **8.** Door, chest, trap, portal: core. Trap early, as abilities summon it. Chairs, fishing, buildings, capture: later. Types 4, 12, 21, 27, 30: skip.

## 18. Phasing

**1. How it works.** 32 bits per object; two see each other if any bit is shared (TC:Entities/Object/Object.h:372-374). Phase auras combine, and normal phase applies only without any (TC:Spells/Auras/SpellAuraEffects.cpp:1583-1620). A table gives auras by zone and quest (TC:Spells/SpellMgr.h:469-488). **2.** The server filters; the client receives the mask. **3.** Data, but bit meanings are only convention. **4.** 32 bits run out, group members lose each other, and the mask also steers collision (S:2609-2625). dmangos instead hides single spawns by quest state, for passive creatures (DM:QUEST-PHASING.md:12-30).

**5.** Prefer the dmangos idea: a spawn or object row has an optional \`condition\` and is shown or hidden per viewer, only for things that neither fight nor block. For a changed place, use a private area copy. Both already have an owner in our design. Missing in GP. **6.** Interest, conditions. **7.** M. **8.** later; keep one \`canPerceive\` function so it has a place to go.

## 19. Weather, time of day, world states

**1. How it works.** Weather per zone changes on a timer: 30% none, 30% better, 30% worse, 10% strong change, by season from a table (TC:Weather/Weather.cpp:70-192). Intensity below 0.27 shows as clear (286-289). Time: login sends the date and a speed of 1/60 game minute per second (TC:Entities/Player/Player.cpp:22453-22455); the client runs on alone (WC:Game/GameTime.cpp:22-50). World states are numbered values for score bars and capture points.

**2.** The server picks, the client draws and lights. **3.** Chances are data, percentages are code. **4.** The season uses the server's local clock (95-98). World states by zone switch (section 8).

**5.** \`weather\` table (states, chances, length), drawn from \`game\`'s seeded generator; cosmetic, with at most an aura on the zone. \`WorldState\` = a small typed key/value store per area, sent to viewers, used by encounters and matches. Time of day is sent as tick plus offset. Missing in GP and SV, which also lacks an owner for world states shared by areas. **6.** Zones. **7.** S each. **8.** World state core (match score); time of day core for \`render\`; weather later.

## 20. Environment damage

**1. How it works.**
- Fall: share of maximum health = 0.018 x (height - safe fall) - 0.2426, from 14.57 yards (TC:Entities/Player/Player.cpp:24837-24886; same in CM:Entities/Player.cpp:24341 and VM:Objects/Player.cpp:20959). Derived: 69 yards kills. The comment says 14.57 is where the formula gives zero; it is 13.48, so the first damaging fall costs about 2%. AN instead uses fall time squared (AN:MovementHandler.cpp:174-195).
- Breath 180 s, fatigue 60 s, fire 1 s (692-716). Then each second health/5 plus a random value up to level, marked unsure by the source; lava does 600 to 700 whatever the level (718-853).

**2.** The client reports positions and fall time; the server subtracts heights (25166-25170). A client can hide a fall. **3.** All numbers are code. **4.** One aura number by hand (24870); slime damage is off because of one city (832-835).

**5.** \`hazards\` table: medium, delay, interval, damage as share of health, school, aura. A volume applies an aura and the aura deals damage, so immunity and absorbs already work. Fall damage comes from the simulated landing. GP:277-279 lacks it all. **6.** Collision media, auras. **7.** S. **8.** Fall: core. Lava or a floor hazard: core, bosses use it. Breath and fatigue: later, skip fatigue if map edges are solid.

## 21. Mistakes and gaps in the design documents

**Contradictions**
1. SV: clients send intents, yet "movement is checked against speed and collision" (section 2).
2. SV:107 gives areas different tick rates, while AR:73 promises one fixed step. Prediction and jump height need one movement step (section 1).
3. GP:134's single stat formula is wrong for speed (section 1).
4. "Area" has two meanings (section 8).
5. SV names a boat as a border crossing, while areas share no state (section 14).
6. AR:346 starts with TCP for both channels. A lost packet then delays every later position and correction. Fine for the slice on a local network, not for judging how movement feels. Test with added delay and loss early, and set a date for UDP.
7. SV:194 voids matches on a crash. Wrong for dungeons and raids (section 12).

**Missing**
8. GP has no movement section, and \`Unit\` lacks velocity, facing, medium, body, platform and \`controls\`.
9. GP has no object, volume, zone, hazard, nav or instance tables. Its map row says collision is data, without a format or builder.
10. AR has no input, correction, path or platform message. \`SpawnUnit\` is the only movement-related sample. No data hash check.
11. AR G5 names seeds and order but not floating point. Two compilers, processors or math libraries may differ in the last bits. Choose tolerance with correction (recommended) and do not promise bit-equal replay across machines.
12. SV has no owner for lockouts, runs, respawn times or shared world state.
13. SV has no visibility distance, hysteresis, sleeping rule, or rule against leaks from combat log and sound. SV:136 also drops facing first under load, although GP:88 has abilities that need a target's back: keep facing for your target and attackers.
14. No statement on lag compensation. WoW-style targeted abilities need little: check range at cast with a small tolerance. Aimed abilities need more.
15. The slice uses a flat floor, so the riskiest system is tested last. GP has flags for facing and "from behind", but no line-of-sight rule, and arenas with pillars depend on it.

**Order I suggest:** collision map and \`stepMove\` tests; prediction with simulated loss; grid visibility; objects and volumes; navigation; runs. Then everything marked later.

**Decisions for you**
- Accept occasional corrections of your own character in return for no movement cheating? (Recommended: yes.)
- WoW's jump without air steering, or light steering? This changes arena feel most.
- One movement rate for all areas: 60 Hz steps, sent at 20 to 30?
- Does terrain block sight? (Recommended: yes.) Do players block each other? WoW: I did not check it here.
- Flying in the world: none, or designed in now? It decides map borders, sight distance and ceilings.
- Open world or only dungeons and arenas at first? Taxi, ships, weather, rest and phasing depend on it.
- Dungeon progress: saved per boss as proposed? Weekly locks or none?
- Vehicles: only the \`controls\` field now, as proposed?

## 22. Not checked

- Server cost of simulated players, bandwidth and tick figures: no measurement; the figures in section 0 are estimates.
- AC, CM, VM and AN were compared only where cited. AC's visibility, AC and CM instance code, VM's teleport and flag tests, and CM's stealth distance function were not read.
- Client code for monster-move decoding, vehicles, taxi, weather drawing and day/night light was not read. In the client's object types, the ship, ritual, stone and bank handlers in GameObject_C.cpp were read only in part.
- Server sides of guild bank, mailbox, spell focus, duel flag and capture points outside GameObject.cpp were not read; "no use case in TC" means only that file's use switch.
- Instance extension, raid reset broadcast, outdoor PvP, battleground and dungeon-finder code were not read.
- Emulator numbers marked as unsure by their authors were not compared with retail. The client decompilation may contain errors.
- WildStar's, Ryzom's and other non-WoW movement models were not studied.

### Grounded travel, 21 December 2026

WC:Object/Movement.cpp CMovement_C::OnSpline (6573) accepts timed points. ApplyMovement
(5186) follows an active spline. Object/ObjectClient/Unit_C.cpp OnKnockBackLocal (13306)
reads horizontal and vertical speeds and direction. Movement.cpp OnLaunchLocal (1066)
and Launch (1846) handle an impulse. Neither mechanism establishes continuous ground support
for a fixed-distance player move in this game. The grounded sweep is ours.

Use shortest distance from the upright capsule axis to each triangle to bound advancement
along each straight piece by a separating plane. This includes edges and corners. A floor
witness on the same triangle at both ends supplies continuous support by convexity. Split
at changes of supporting triangle or curvature, stopping on the near side of a gap. Test
water boxes across the piece as well. Use existing body dimensions, slope and swim depth.
