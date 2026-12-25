# Audit 8: connection, login, encryption and messages

What it answers: how WoW logs in, encrypts and talks to its server, and exactly what our own client and server say to each other.
**Used today:** the messages of 4.5, who hears what (4.6), the gate (4.7) and TLS (6.4) are built in `protocol`, `server` and `net`. **Not built:** accounts, passwords,
sessions and signed tickets (section 5). Until then the server listens on 127.0.0.1 only and believes any name.

**Prefixes.** WC = the decompiled client, `WoW/Source`. TC = trinity (`src/server/game`), AC = azeroth (likewise), CM = cmangos (`src/game`).
**[guess]** = an estimate or inference. **[memory]** = not looked up. Client facts come from a decompilation, emulator settings are the emulator's, and no traffic of the real game was recorded.
Sections 7 and 8, faults in our documents and a port plan, are done and were removed. The other numbers are kept, since code refers to them.

## 1. How WoW logs in

**Copy nothing of its login or encryption.** The order of the steps and the way it watches a connection are worth taking.

### 1.1 Step by step

| # | Step | Source |
|---|---|---|
| 1 | TCP to the login server, port 3724, with a small set of byte-sized commands of its own | WC:WowServices/GruntLogin.cpp:100-114 |
| 2 | Client sends program, version, build, processor, system, language, time zone, local address and account name | WC:WowServices/Grunt.cpp:191-243 |
| 3 | Server answers with its SRP6 public key, generator, prime, 32 byte salt, a version challenge and flags for PIN, matrix card or token | Grunt.cpp:544-666 |
| 4 | SRP6: both prove that they know the password without sending it, and derive a 40 byte **session key**. SHA-1, 256 bit numbers | WC:WowServices/SRP6_Client.cpp:31-139 |
| 5 | Client sends its proof, a checksum over its executables, CD keys, and the PIN, matrix or token answer | Grunt.cpp:800-927 |
| 6 | Server sends its own proof, which the client checks, and account flags | Grunt.cpp:686-731; SRP6_Client.cpp:143 |
| 7 | Realm list: type, locked, flags, name, address, population, own characters, time zone, id | Grunt.cpp:466-540 |
| 8 | New TCP connection to the realm. The server speaks first: a 4 byte seed, 32 bytes of further seeds and a small proof of work | WC:Net/NetClient/NetClient.cpp:496-520 |
| 9 | Client sends account name, its own seed and SHA-1 over name, both seeds and session key, plus its addon list | WC:WowServices/RealmConnection.cpp:356-398 |
| 10 | Server reads the session key from the login database, compares, checks bans. From here both encrypt headers | TC:Server/WorldSocket.cpp:423-622 |
| 11 | Answer 12 = in, 27 = queue position. Then character list, choose, enter world | RealmConnection.cpp:273-305, 402-417 |

- **Reconnecting to the login server** skips SRP6: both hash account name, two random values and the stored session key (Grunt.cpp:881-906, 931-993). The checksum is then sent as zeros (GruntLogin.cpp:285-289).
- **Second factors.** PIN on a shuffled keypad, hashed twice with two salts (GruntLogin.cpp:298-314, 634-659). Matrix card, keyed by the session key. Token of up to 16 characters, **sent as typed** (Grunt.cpp:856-879).
- **Moving between servers.** The server orders a second connection to another address, signed with HMAC-SHA1 over address and port. The old one is suspended and its messages held (NetClient.cpp:771-870). Our gate makes this unnecessary.

### 1.2 Keeping the connection

| Thing | How | Source |
|---|---|---|
| Ping | Every 30 s with a counter and the last measured delay; shows the mean of the last 16 | NetClient.cpp:313-341, 435-465, 626-661 |
| Ping abuse | Closer than 27 s more than twice in a row disconnects | TC:Server/WorldSocket.cpp:640-702; TC:World/World.cpp:1118 |
| Time sync | Server asks after 5 s, then every 10 s; takes half the round trip, filters outliers, keeps the offset | TC:Server/WorldSession.cpp:1514-1525; TC:Handlers/MovementHandler.cpp:1003-1050 |
| Silence | Closed after 60 s in the world, 15 min at character selection | TC:World/World.cpp:760-761 |
| Linkdead | The character stays for 60 s, then logs out | TC:Server/WorldSession.cpp:142, 464-472 |
| Logging out | 20 s; refused in combat or in the air; instant in a resting place | TC:Server/WorldSession.h:647; TC:Handlers/MiscHandler.cpp:295-343 |
| Second login | The newer session replaces the older | TC:World/World.cpp:339-374 |
| Login queue | Told their position. A grace period after a disconnect exists, off by default | TC:World/World.cpp:376-431, 720 |
| Flooding | A limit per opcode per second (none, 200, 50, 20, 10 or 3), then kick or ban. At most about 100 packets per session and update | TC:Server/WorldSession.cpp:294, 1205-1500 |
| Session states | Each opcode names the state it is allowed in | TC:Server/WorldSession.cpp:304-391 |

### 1.3 Encryption, and what it does not protect

- **Encrypted:** only the length and opcode of each packet, 4 to 7 bytes (NetClient.cpp:469-473; WC:WowServices/Win64/WowConnection.cpp:117-120, 165-172, 395-406).
- **How:** RC4, one key per direction, HMAC-SHA1 of the session key with a constant in the client; the first 1,024 bytes of key stream are dropped (WC:WowServices/WowConnection.cpp:66-92; CM:Server/AuthCrypt.cpp:29-54).
- **Framing:** 2 byte length, 3 bytes above 32,767 (WowConnection.cpp:355-370). The emulator refuses more than 10,240 bytes from a client (TC:Server/WorldSocket.h:59).

| Weakness | Why it matters |
|---|---|
| Bodies in clear text, no integrity check | Whispers, positions and the token code can be read and changed on the way |
| The key stream is the same for every connection with the same session key (NetClient.cpp:603-605) | Two recordings reveal each other **[guess, follows from stream ciphers]** |
| RC4 and SHA-1 | RC4 is forbidden in TLS ([RFC 7465](https://www.rfc-editor.org/rfc/rfc7465)) |
| Password in upper case, fast SHA-1 (Grunt.cpp:221-233; SRP6_Client.cpp:20-24, 51-57) | A stolen database is guessed quickly. Blizzard's was stolen in [2012](https://www.theregister.com/2012/08/10/blizzard_hacked/) |
| Prime and generator come from the server; only their size is checked (Grunt.cpp:564-591; SRP6_Client.cpp:47, 79) | A false login server chooses the mathematics |
| The login server may send a file, checked with MD5 (Grunt.cpp:997-1054) | Whoever sits on the path can interfere with patching **[guess: later signature checks were not followed]** |
| The session key lies readable in the account database | One broken realm exposes all |
| The proof of work is never checked by the emulators (TC:Server/WorldSocket.cpp:131, 436; AC:Server/WorldSocket.cpp:617) | Dead protection |

- **Compression:** zlib for object updates over 100 bytes (TC:Entities/Object/Updates/UpdateData.cpp:115-126), bundles of movement, settings and addon lists. The client reserves **stack** memory of the size the message claims
  (WC:Object/ObjectClient/Unit_C.cpp:22089-22101). Lesson: check a size from the network before reserving anything.
- **Warden:** the server sends a signed module that the client runs inside its own process (WC:Game/GameClient/Win32/WardenClient.cpp:610-700). About every half minute it answers questions on memory, libraries, drivers, files and Lua
  (TC:Warden/WardenWin.cpp:188-198; TC:World/World.cpp:1484-1491). Remote code execution by design, and easy to fool. We do not build one: server authority, and not sending what a player may not see, come first.

## 2. Sending movement in WoW

145 opcodes, 49 of which go both ways. Each key press, turn and stop is a message with position, time and flags, and a heartbeat every 500 ms (WC:Object/Movement.cpp:39). The client says where it is. Speed changes need an acknowledgement. Ours sends inputs instead (audit 3).

## 3. The opcode list

**1,310** numbered opcodes, 1 to 0x51E (TC:Server/Protocol/Opcodes.h:30-1339): 618 from the client, 583 from the server, 109 both ways or internal. TC accepts 433 from a client.
The client's own list agrees (WC:Net/Types.h). Grouped by name patterns, so a single opcode may sit in the wrong row; the total is exact. Sizes include WoW's header, from field lists. Rates are **[guess]** for someone who is fighting.

| Subject | Total | Client | Server | Both | Typical size and rate |
|---|---|---|---|---|---|
| Debug, cheat and staff | 244 | 163 | 58 | 23 | Never in play |
| Session, login, characters | 87 | 41 | 46 | 0 | 10-500 B; ping each 30 s |
| Movement | 145 | 32 | 64 | 49 | 38-58 B, 2-6/s per mover |
| Spells, auras, cooldowns | 70 | 21 | 47 | 2 | Start 33 B, launch 43 B, aura 28 B; 1-2/s |
| Combat, damage, death, threat | 44 | 8 | 35 | 1 | Swing 46 B; 1/s |
| Objects, targets, names, world state | 25 | 7 | 17 | 1 | Creation 200-1,500 B, then changes |
| Queues, battlegrounds, arena, duel | 74 | 33 | 37 | 4 | 10-60 B; rare |
| Groups and raid | 45 | 17 | 18 | 10 | 20-200 B; member stats 1/s |
| Chat, friends, channels, voice | 80 | 46 | 34 | 0 | 40-300 B; rare |
| Items, trade, vendors, mail, auction | 146 | 82 | 58 | 6 | Item query 500+ B |
| Achievements, reputation, talents | 50 | 21 | 28 | 1 | 10-2,000 B at login |
| Pets, totems, vehicles | 53 | 31 | 21 | 1 | 20-100 B |
| Guilds, petitions, calendar | 81 | 42 | 32 | 7 | Roster several kB |
| Quests, NPCs, trainers, taxi | 69 | 33 | 35 | 1 | up to 2 kB |
| Dungeon finder, instances | 50 | 18 | 30 | 2 | 20-300 B |
| Sounds, weather, cinematics, other | 47 | 23 | 23 | 1 | 8-30 B |

Size sources: movement body 30 B without falling or platform (TC:Server/Packets/MovementPackets.cpp:26-61), spells (SpellPackets.cpp:318-384), swings (CombatLogPackets.cpp:73-124), auras (TC:Spells/Auras/SpellAuras.cpp:219-249).

**Lessons.** One idea became many opcodes: each of nine speeds has a command, an acknowledgement, a broadcast and a spline version. A fifth are debug and cheat commands in the shipped protocol. Names, items and creatures are fetched by queries; our static data ships with the client, so only player names travel.

## 4. Our messages

### 4.1 Rules

The general rules (attributes, limits, ticks, request numbers) are in [ARCHITECTURE 3.2](../../ARCHITECTURE.md#32-packets). What it does not say:

- **The channels are not ordered against each other** by contract, though both run over one TCP stream today. A snapshot naming an unknown unit skips that unit.
- An unreliable message is at most 1,150 bytes with its opcode **[guess, safe for common networks]**. A larger snapshot is split by unit, and each part is complete in itself.
- **Audience is decided once**, in `server`. An event whose source is hidden from the receiver has source 0, or is not sent.

### 4.2 The first estimate

18 December 2026: 23 messages for the first fight. There are 29 now; 4.5 holds.

### 4.3 What a first public arena still needs

None of these exist. The estimate was 23 more messages. For 6v6 on a control point add score, objective state, respawn time, and a choice of class, spec and talents (DESIGN.md).

| Subject | To server | To client | Bytes |
|---|---|---|---|
| Auth, on its own connection (§5) | `AuthHello`, `Register`, `ConfirmEmail`, `Login`, `SecondFactor`, `RenewTicket`, `Recover`, `Logout` | `AuthAnswer`, `TicketIssued` | 20-400 |
| Characters | `CharacterRequest` (create, delete, choose, talents) | `CharacterList` | 20-2,000 |
| Queue | `QueueRequest` (join, leave, accept, decline; mode, group) | `QueueState` (position, average wait, invitation with seconds left) | 10-30 |
| Group | `GroupRequest` (invite, accept, leave, remove, lead) | `GroupState` (members, role, online) | 10-200 |
| Chat | `ChatSend` (kind, target name, text[≤255]) | `ChatLine` (kind, sender, name, text, line id) | 20-300 |
| Safety | `Report` (player, line id, reason, text[≤500]), `Ignore` | `Notice` (text id, values) | 10-520 |
| Result | | `Scoreboard` (per player: damage, healing, kills, rating change) | 50-400 |
| Staff | `StaffCommand` | | 10-300 |

### 4.4 Bandwidth

Framed bytes before TLS and TCP. Snapshots go out 20 times a second.

| | Bytes a second |
|---|---|
| Snapshots down, for each player | (58 + 12 × other units + 4) × 20: 1,480 for two players, 2,680 for six, **3,880 for twelve** |
| While the player itself travels (Dash, Lunge) | 29 bytes more in each snapshot |
| Inputs up | 1,020, one input in each of 60 messages |
| Combat events | About 200 for each fighter in view **[guess]**: 0.7 casts, 2.5 hits, misses or heals, 0.5 auras gained and lost, 4 vitals a second. With this the first estimate was 4,300 in all for six players |

A test (`server/test/.../areas.d`) holds a duel under 4,000 bytes a second to each player. **A 6v6 with fighting has not been measured.** Estimated for 40v40: 38 kB/s down with everything sent, 16 kB/s with only the 20 nearest at full rate.
**No compression** at first: leave out what has not changed. If it is ever needed, never compress a secret beside text that an attacker chose.

### 4.5 The exact format of the slice

The source is [messages.d](../../protocol/source/engine/protocol/messages.d); serializer, sizes and protocol hash are generated from it, so this table can only be a copy. Any change to a field changes the hash, and **both ends must be rebuilt**. All values are ours.

**Encoding.** Little-endian, fields in order, nothing between them. A count is a `ubyte` when the limit is at most 255, else a `ushort`. A string's limit counts UTF-8 bytes. An enum or flag set with an unknown value is an error. Floats are checked in `server`, not here.

**Units of measure.** A unit is a `ushort`; 0 is nobody. An angle is a `ushort`: 65,536 parts of a turn. Pitch is a `byte`: 127 is straight up. A mover's position is three `ushort` in 1/32 yard from `EnterArea.origin`, which covers 2,048 yards. Times are milliseconds, ticks are steps of the simulation.
Conversions both ways are in `protocol/units.d`, since both sides must round alike.

**Enums belong to `protocol`**, with values written out, and are never reordered. `client` and `server` translate to those of `game`.

```d
enum RefusedReason : ubyte { wrongProtocol = 1, badTicket = 2, oldTicket = 3, full = 4, banned = 5, closing = 6 }   // sent today: 1, 2, 4
enum GoodbyeReason : ubyte { leaving = 1, closing = 2, replaced = 3, tooFast = 4, badMessage = 5, silent = 6, noStorage = 7 }
enum MoveButton : ubyte { forward, back, left, right, rise, sink, jump }                    // flags in one byte, forward is bit 0
enum MoverFlag : ubyte { inAir, inWater, alive, mayTurn, held, travelling, forced }         // flags in two bytes; neither inAir nor inWater: on the ground
enum UnitKind : ubyte { player = 1, creature = 2, pet = 3 }                                 // only players today
enum PowerKind : ubyte { mana = 1, energy = 2, rage = 3, strain = 4, growths = 5 }
enum RemoveReason : ubyte { outOfRange = 1, hidden = 2, gone = 3 }                          // sent today: 1, 2
enum JumpResultKind : ubyte { started = 1, refused = 2, coalesced = 3, expired = 4 }
enum CastEnd : ubyte { launched = 1, stopped = 2, interrupted = 3 }
enum CastResult : ubyte { done = 0, unknownSpell = 1, dead, stunned, casting, globalCooldown, cooldown, lockedOut, inCombat, needsStealth, noTarget,
    badTarget, targetDead, cannotSee, outOfRange, notFacing, notInSight, moving, notEnoughPower, needsComboPoints, dropped, cannotMove = 21 }
enum HitOutcome : ubyte { hit = 1, critical = 2, miss = 3, dodge = 4, parry = 5, immune = 6 }
enum HitFlag : ubyte { periodic, offHand, triggered }                                       // flags in one byte
enum AuraChange : ubyte { applied = 1, expired = 2, replaced = 3, broken = 4, removed = 5, died = 6 }       // applied also means renewed
enum MatchPhase : ubyte { waiting = 1, running = 2, over = 3 }
```

S = to the server, C = to the client. R = reliable, U = unreliable. "Bytes" is the body; a frame adds 4.

| Op | Message | To | Ch | State | A second | Bytes | Fields |
|---|---|---|---|---|---|---|---|
| 1 | `Hello` | S | R | new | 1 | 14 + ticket | ulong protocol, uint build, ubyte[≤256] ticket |
| 2 | `Refused` | C | R | new | | 3 | ubyte reason, ushort retrySeconds |
| 3 | `Welcome` | C | R | new | | 10 | uint session, uint tick, ubyte tickRate, ubyte sendRate |
| 4 | `Ping` | S | U | logged in, in area | 4 | 8 | uint sequence, uint clientTime |
| 5 | `Pong` | C | U | logged in, in area | | 12 | uint sequence, uint clientTime, uint tick |
| 6 | `Goodbye` | both | R | all | 1 | 1 | GoodbyeReason reason |
| 7 | `MoveInput` | S | U | in area | 60 | 9 + 4 each | uint newest, uint lastSnapshot, Input[≤12] inputs {MoveButton flags, ushort facing, byte pitch}, the oldest first |
| 8 | `CastSpell` | S | R | in area | 20 | 19 or 23 | uint request, uint spell, ushort target, uint tick, uint stopInput, Input[≤1] travelInput |
| 9 | `StopCasting` | S | R | in area | 20 | 4 | uint request |
| 10 | `SetAttack` | S | R | in area | 10 | 2 | ushort target (0: stop) |
| 11 | `CancelAura` | S | R | in area | 10 | 4 | uint spell |
| 12 | `SetTarget` | S | R | in area | 20 | 2 | ushort target |
| 13 | `EnterArea` | C | R | logged in, in area | | 30 | uint tick, uint map, uint matchId, uint rules, ushort you, float[3] origin |
| 14 | `SpawnUnit` | C | R | in area | | 47 + name + 20 each | uint tick, ushort unit, UnitKind kind, uint definition, ushort owner, ubyte side, ubyte level, string[≤24] name, float[3] position, ushort facing, uint health, uint maxHealth, PowerKind powerKind, ushort power, ushort maxPower, MoverFlag flags, AuraState[≤64] auras {ubyte slot, uint spell, ushort caster, ubyte stacks, uint remainingMs, uint durationMs, uint tickDamage}, ubyte secondary |
| 15 | `RemoveUnit` | C | R | in area | | 7 | uint tick, ushort unit, RemoveReason why |
| 16 | `Snapshot` | C | U | in area | | 58, 88 in travel, + 12 each | uint tick, uint lastInput, Self self {float[3] position, float[3] velocity, float forwardSpeed, float backwardSpeed, MoverFlag flags, ushort facing, uint handledRequest, TravelState[≤1] travel {uint travelSerial, uint request, float[2] velocity, float remaining, ubyte wait, float length, float start, ubyte leap}, ubyte remembers, ubyte ledge}, Mover[≤88] movers {ushort unit, ushort[3] position, ushort facing, MoverFlag flags}, uint jumpSerial, ushort jumpsOpen |
| 17 | `Vitals` | C | R | in area | | 16 | uint tick, ushort unit, uint health, ushort power, ubyte comboPoints, ubyte secondary, ushort nextPowerMs |
| 18 | `CastStarted` | C | R | in area | | 16 | uint tick, ushort caster, uint spell, ushort target, ushort castMs, ushort elapsedMs |
| 19 | `CastEnded` | C | R | in area | | 15 | uint tick, ushort caster, uint spell, ushort target, CastEnd how, ushort by |
| 20 | `CastAnswer` | C | R | in area | | 19 | uint tick, uint request, uint spell, CastResult result, uint cooldownMs, ushort globalMs |
| 21 | `CombatHit` | C | R | in area | | 27 | uint tick, ushort source, ushort target, uint spell, ubyte schools, HitOutcome outcome, HitFlag flags, uint amount, uint absorbed, uint overkill |
| 22 | `AuraChanged` | C | R | in area | | 27 | uint tick, ushort unit, ubyte slot, AuraChange change, uint spell, ushort caster, ubyte stacks, uint remainingMs, uint durationMs, uint tickDamage |
| 23 | `MatchState` | C | R | in area | | 9 + 2 each | uint tick, MatchPhase phase, ushort secondsLeft, ubyte winner (255: nobody), ushort[≤10] deaths, by side |
| 24 | `CastDelayed` | C | R | in area | | 8 | uint tick, ushort caster, ushort ms |
| 25 | `Cooldowns` | C | R | in area | | 7 + 13 each | uint tick, Cooldown[≤64] list {uint spell, uint ms, ubyte uses, uint rechargeMs}, ushort globalMs |
| 26 | `AreaReady` | S | R | in area | 4 | 4 | uint matchId |
| 27 | `JumpResult` | C | R | in area | | 17 | uint tick, uint serial, uint input, uint usedInput, JumpResultKind result |
| 28 | `TravelPoint` | C | R | in area | | 21 or 29 | uint tick, uint travelSerial, Mover mover, TravelStart[≤1] owner {uint request, uint throughInput} |
| 29 | `ForcedOwner` | C | R | in area | | 61 or 91 | uint tick, uint travelSerial, uint lastInput, uint jumpSerial, ushort jumpsOpen, Self self |

**Session**

- **`Hello` and `Refused` are frozen.** The first 8 bytes of opcode 1 are the hash, read before the rest is decoded; the reason in opcode 2 is a plain `ubyte`, so an old client can read one it does not know.
- **States** are the receiver's. A client is *new* until `Welcome`, *logged in* until its first `EnterArea`, then *in area*. Each `EnterArea` forgets every unit.
- **Rates** are hard limits, enforced by the gate (4.7).
- **Changing area.** WoW clears movement, objects and cooldowns, loads the map and sends MSG_MOVE_WORLDPORT_ACK (WC:Client.cpp:893-973); both emulators ignore movement until then (TC:Handlers/MovementHandler.cpp:187-204, 405-417; CM:MotionGenerators/MovementHandler.cpp:48-59, 1022).
  Ours: the client answers each `EnterArea` with `AreaReady`, and the server ignores commands until it arrives for this match. It works because both channels share one ordered stream; separate datagrams would need more.

**Units, auras and power**

- **Entry.** The whole visible set is worked out first, then all spawns are sent. A caster outside the set is 0. WoW and TC also keep the creator of an aura (WC:Object/ObjectClient/Unit_C.cpp:13504 `AuraData::Unpack`; TC:Spells/Auras/SpellAuras.cpp:219); leaving out hidden ones is ours.
  When a hidden caster or target appears later, the affected auras and running casts are sent again.
- **Movement on spawn.** WoW and both emulators send movement and speeds on creation (WC:ObjectMgrClient/ObjectMgrClient.cpp:1304; Unit_C.cpp:9682-9698; TC:Entities/Object/Object.cpp:162-190, 279-308; CM:Entities/Object.cpp:173-181, 275-305). Ours sends the flags, so a unit that leaves stealth in mid jump is drawn right, but no speeds: others are shown from their positions.
  The position of others is rounded to the same 1/32 yard as in snapshots, or a standing unit seems to move.
- **`nextPowerMs`** goes to the owner only: the time until the next whole growth, 0 when full or when the power has no whole points of its own time. A changed end (a Slash that hits) is sent at once. Others see whole growths, which are on the body anyway.
- **`secondary`** is Strain now. The owner gets whole points, 0 to 100. Everybody else gets only the quarter reached: 0, 25, 50, 75 or 100 (`game/powers.d`, `secondaryOf`). A class without a second power sends 0. A changed value is sent at once.
- **`tickDamage`** is the whole damage of one tick as fixed when the aura was applied, before the target's defences; 0 for an aura without periodic damage. The tooltip needs it because Overgrowth changes it and the caster may be gone ([tooltips](tooltips.md)).
- **Combo points** go to the owner only, as in WoW and both emulators (WC:Ui/GameUI.cpp:6683; TC:Entities/Unit/Unit.cpp:10471; CM:Entities/Player.cpp:21854). We leave out which target they are on.
- **Leaving sight.** Live cast targets and aura casters become 0. Events already received keep their names. WoW: `UpdateOutOfRangeObjects` (WC:ObjectMgrClient/ObjectMgrClient.cpp:1547) and `OnArenaUnitOutOfRange` (WC:Ui/BattlefieldInfo.cpp:1531).

**Casts**

- **Request numbers.** Only `CastSpell` has its own; one that is not higher than the last is ignored. `StopCasting.request` names the cast it stops, so a late one cannot stop the next; 0 stops whatever runs. Numbers start again on each connection, and casts that outlive a disconnect lose theirs.
- **Each `CastSpell` gets one answer** when it begins or is refused, and a second one with the reason if it fails at its very end. A queued or waiting request stays open. One that leaves the queue untried is answered `dropped`, and the player is told nothing. `cannotMove` means a bad movement state or a blocked path.
- **A cast already running** on entry or on coming into sight is a `CastStarted` with its full length and `elapsedMs`. WoW has SMSG_RESUME_CAST_BAR for it (WC:Magic/MagicClient/Spell_C.cpp:5026); CM leaves it as a TODO (Entities/Player.cpp:22049), and no sender was found in TC.
- **`CastDelayed`** moves start and end of the bar: SMSG_SPELL_DELAYED (Unit_C.cpp, `DelayCast`).
- **`Cooldowns`** goes to the owner for whatever changed outside a `CastAnswer`, also for a locked school (TC:Spells/SpellHistory.cpp:506-560). 0 ms is ready. `uses` are stored uses and `rechargeMs` the time to the next one, 0 when full. `globalMs` is ours, sent even with an empty list.
  WoW's login message has spell and category cooldowns only (WC:Object/ObjectClient/Player_C.cpp:4198-4225; TC:Entities/Player/Player.cpp:2749 and Spells/SpellHistory.cpp:238; CM:Entities/Player.cpp:3456). When one's own cast is stopped, the global cooldown ends too.
- **`stopInput`** (ours) names the last movement sample at the release of the keys, or the first one that stands still; 0 is none. The server checks it against the inputs it really received ([SERVER, Movement](../../SERVER.md#movement)). It never asks to wait for a landing.
- `AuraBlocked` in `game` becomes a `CombatHit` with `immune`.

**The player's own movement**

- The client sends one input for each step. The limit of 12 leaves room for repeating them, which TCP does not need. Over datagrams a packet would hold the newest 8 and up to 4 older jump presses without an answer. Those need their own numbers in the message, which today only gives the newest.
- **`Snapshot`** with more than 88 movers goes on in a second one of the same tick. The speeds are factors, and `held` means a root or stun; the client needs all of it to predict itself (audit 14). Facing is the *accepted* one, since a stun can refuse a turn before the client knows (WoW also puts facing in movement status: WC:Object/Movement.cpp:2020, MovementShared.cpp:1693-1697).
- After rejoining, the first step sends a snapshot even between scheduled ones, and the client predicts only from then on.
- **`JumpResult`** goes to the owner. Serials start at 1. `input` is the press, `usedInput` the step that tried it, 0 for none. Every snapshot carries the highest result included and the highest input through which no jump is still open. Never infer a take-off from `lastInput`.
- **`TravelState`** lets the owner go on with a path: velocity in yards a second, `remaining` in steps with a fraction, `wait` the steps before it moves, `length` all its steps, `start` the share of its speed at the beginning ([easing](movement-foundation.md#wait-and-easing)), request 0 for a path inherited over a reconnect. **`TravelPoint`** gives the pose at each start and end. The travel serial belongs to the unit. Only the owner learns the request, and uses a start only together with a snapshot that covers it.

**The end of a match.** WoW's client reads completion and winner and does not stop casts there (WC:Ui/BattlefieldInfo.cpp:1617). Both emulators stop combat and take control away (TC:Battlegrounds/Battleground.cpp:807, 828; CM:BattleGround/BattleGround.cpp:869, 1280).
Ours freezes the last step: all remaining vitals and one final snapshot are sent on the last tick, and the client ends prediction, smoothing and its own cast bars.

### 4.6 Who is told what

Read in TrinityCore 3.3.5 and CMaNGOS, and checked against the client's handlers.

| Subject | The emulators | Ours |
|---|---|---|
| Sight | 100 yards outdoors, 170 in instances, 533 in battlegrounds and arenas (TC:Entities/Object/ObjectDefines.h:35-37), looked at once a second | 533, as a row in `data/server/areas.txt`, looked at in every step. It ends 10 yards further out than it begins |
| Casts, aura changes, power | Whoever has the caster or the bearer in view (MessageDistDeliverer, TC:Grids/Notifiers/GridNotifiers.h:151) | The same |
| Direct damage | Whoever sees the **attacker**, so somebody hit out of nowhere would not be told (TC:Entities/Unit/Unit.cpp:5199) | Whoever sees the **target**, and the target. A hidden attacker is sent as 0 |
| Damage over time | Whoever sees the target (5231) | The same. So the owner of a poison is not told that it still works on somebody who vanished |
| A refused cast | The caster only (SMSG_CAST_FAILED) | The same |
| How long auras last | Everybody, also for enemies (TC:Spells/Auras/SpellAuras.cpp:219-249) | The same. Passive ones are never sent (1136) |
| Place of an aura | The lowest free one; a renewed aura of the same caster keeps its place (60-96) | The same |
| The number on an aura | Its stacks if it can stack, else its charges (237) | The same |

**Health and power** (rates are ours). WoW's client takes a unit field or a separate update (WC:Object/ObjectClient/Unit_C.cpp:15213-15243). TC disables the separate update on spell gains and sends an energize log (Unit.cpp:6386-6391, 8379-8409, 9338-9416); CM leaves it on (Unit.cpp:8147-8154, 9410-9439, 10738-10802).

| | One's own unit and the target | Others |
|---|---|---|
| Health, power spent, power from an effect, combo points | At once | At most every 15 steps |
| Regenerating power | At most every 6 steps | At most every 15 steps |
| Death, and a changed `secondary` | At once | At once |

So **an ally who is not the target is up to a quarter of a second old**. That matters for a healer's team frames.

**Death.** TC and CM stop combat and movement (TC:Entities/Unit/Unit.cpp:8668-8706; CM:Entities/Unit.cpp:9955-9998); WoW's client ends the mover's input at zero health (Unit_C.cpp:688-713). Ours does the same on `Vitals`, and sends viewers a snapshot even between scheduled ones. A body in the air goes on falling.

**Order within one step:** who appeared, what happened, auras, health and power, the match, who went out of sight, travel points, snapshot. So the last act of somebody who vanishes is seen, and the first act of somebody who leaves stealth has an owner.

### 4.7 The gate

Every number is ours unless it says otherwise.

| Subject | TrinityCore | Ours |
|---|---|---|
| No login | Waits for the general timeout | Closed 5 s after it connected |
| Silence | 60 s in the world, 15 minutes before it (World.cpp:760-761) | `Goodbye` `silent` after 10 s. The client pings each second |
| The same account again | The old connection is cut without a word (World.cpp:334-365) | The new one takes over, and the old one is told `replaced` |
| Too many messages | Counted by whole seconds of the clock, limits by opcode in code (WorldSession.cpp:1205) | Twice the declared rate within any second: `Goodbye` `tooFast`. After a silence of more than 1 s, as much more as the rate allows for that time, 10 s at most. Counted before decoding |
| Unreadable message, or not allowed in this state | Logged, mostly ignored | `Goodbye` `badMessage` |
| Full | A queue | Above 1,000 connections: `Refused` `full`, try again after 30 s |

- **The gate decodes only `Hello`, `Ping` and `Goodbye`.** Everything else goes on as bytes with the number of the session. It learns that a player is in an area from the `EnterArea` that it passes on.
- **After `Refused` and `Goodbye`** it goes on reading for up to 1 s without using it. If it closed at once, TCP could throw the last message away.
- **`Pong.tick`** is the tick of the player's area, 0 outside one. The client keeps its area clock with it between snapshots. WoW uses the sequence only to measure delay (NetClient.cpp:435-465).
- **Tickets** today are `NAME/CLASS` in plain text: 2 to 12 letters and a row of `classes`. The same name is the same account, so anybody can take over anybody.
- **Matches** until there is matchmaking: whoever waits longest plays first, and 10 s after the end everybody waits again. Whoever comes back to a running match gets their unit back. **A match that nobody is connected to is dropped at once** (`matches.d`), so if both players lose the line together, there is nothing to come back to.

## 5. Accounts and login for ours

A proposal, none of it built. Roadmap step 7.

### 5.1 Passwords

| Question | Proposal | Basis |
|---|---|---|
| Method | Password inside TLS 1.3, to auth only. Not SRP: a stolen verifier can be guessed offline just like a hash | §1.3 |
| Hash | **Argon2id, 64 MiB, 2 passes, 1 lane** (libsodium's "interactive"), stored as text with salt and parameters; rehash at login when they change | [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)'s minimum is 19 MiB and 2 passes. [RFC 9106](https://www.rfc-editor.org/rfc/rfc9106) suggests 64 MiB, 3 passes, 4 lanes when memory is short |
| Cost, **measured** (i9-13900K, libsodium 1.0.18) | 19 MiB/2: 8 ms. 64 MiB/2: **36 ms**. 64 MiB/3: 49 ms. 256 MiB/3: 229 ms | Measure again on a server |
| Load | At most 8 hashes at a time (512 MiB), a short queue, then "try again" | Otherwise logins exhaust memory |
| Pepper | HMAC of the hash with a key kept outside the database, with a key number | OWASP |
| Length | 12 to 128 characters, any Unicode, no composition rules, no forced changes. Refuse common and leaked passwords from a list on our server | [NIST 800-63B-4](https://pages.nist.gov/800-63-4/sp800-63b/authenticators/) says **15** when the password is the only factor, 8 with a second. 12 is our deviation |

### 5.2 Creating, confirming, recovering

- **Create:** e-mail, password, and an invitation code during closed tests. The visible name belongs to the character.
- **Confirm:** an 8 digit code by mail, typed into the client, valid 30 minutes, 5 tries, stored hashed. No matches before that.
- **Recover:** the same kind of code. It only allows a new password, then ends every session ([OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html)). With a second factor switched on, that is also needed.
- **Never reveal whether an account exists:** the same answer in the same time. An unknown account still costs one hash.
- **Change of e-mail, password or second factor** needs the password again, and a mail goes to the old address.
- **Second factor:** TOTP ([RFC 6238](https://www.rfc-editor.org/rfc/rfc6238)), 6 digits, 30 s, one step of tolerance either way, no code accepted twice. The secret is encrypted with a key outside the database. Ten single-use recovery codes, hashed. Optional for players, **compulsory for staff**.

Limits, checked before hashing. A wait instead of a lock stops others from locking a player out; an existing session keeps working.

| Per | Limit |
|---|---|
| Account | 5 free mistakes, then a wait that doubles from 2 s to 15 min. After 100 in a row (NIST's ceiling) recovery by mail |
| Address (IPv4, or IPv6 /64) | 20 logins per minute, 5 new accounts per day |
| Mail | 3 per hour and 10 per day per address |
| Everything | A ceiling for the whole server, with an alarm |

### 5.3 Session, ticket and reconnecting

| | **Session** | **Ticket** |
|---|---|---|
| Purpose | Stay logged in, get new tickets | Enter through one gate |
| Form | 32 random bytes; auth stores only the hash | Signed with Ed25519: format, key number, ticket id (16 random bytes), account, role, second factor used, gate name, issued, expires. About 150 bytes |
| Life | 24 h, or 30 days with "stay logged in" (NIST: at most 30 days for one factor, 24 h for two). Replaced at each use | **60 s, once** |
| Where in the client | The system's protected store, or memory only | Memory |
| Revoked by | Deleting the row: logout, new password, ban | Runs out; gates are told to close the account's connections |

- **Login:** `Login` → (`SecondFactor`) → session and ticket. The gate checks signature, time, its own name and that the id is unused. After a restart it refuses tickets issued before it started ([netcode](https://github.com/mas-bandwidth/netcode/blob/main/STANDARD.md)). Signing keys change monthly; the old public key is accepted one more day.
- **Reconnect, one way for every cause:** `RenewTicket` → new ticket → `Hello` to any gate → the character is found by account → `EnterArea` and full state. If auth is down, people who play go on, but nobody can come back.
- **Silence** (built): the client warns after 3 s and gives up after 10 s, counting only steps it ran itself, so its own pause is not taken for the server's. It does not reconnect by itself.
- **The character** stays and can be attacked: in an arena until the match ends, elsewhere 60 s as in WoW. Today it stays while anybody is still connected to the match (4.7).

### 5.4 What auth stores

`accounts` (id, e-mail, confirmed, state, created, role), `passwords` (hash, changed), `second_factors` (encrypted secret, last used step), `recovery_codes`, `sessions` (token hash, account, created, last used, expires, device name), `mail_codes`, `failed_logins` (counts, until),
`sanctions` (ban or mute, reason, until, by whom), `audit_log`. No character data. Addresses are kept 30 days at most.

## 6. Encryption for ours

### 6.1 Alternatives to TLS over TCP

**Decided 18 December 2026: TLS 1.3 over TCP for auth and gate.** What a lost packet costs is measured in [audit 14](audit-14-prediction.md). If testers suffer from it, these were compared:

| | For | Against |
|---|---|---|
| **QUIC** (MsQuic 2.6), first choice | Streams and unreliable datagrams ([RFC 9221](https://www.rfc-editor.org/rfc/rfc9221)) under one TLS 1.3 handshake; address check built in | No D binding found, about 400 lines **[guess]**; callbacks on its own threads; datagrams queue under congestion control. OpenSSL's own QUIC has [no datagrams](https://docs.openssl.org/master/man7/ossl-guide-quic-introduction/) |
| **DTLS**, fallback | Unreliable data | Resending would be ours. 1.3 only since [OpenSSL 4.1](https://openssl-library.org/post/2026-09-09-dtls-1.3/), with known bugs |
| **Noise or netcode** with libsodium | Good, documented designs | Reliability, [replay window](https://noiseprotocol.org/noise.html) and key changes would be ours: too close to cryptography of our own |

### 6.2 What is built

TLS 1.3 only, X25519, AES-256-GCM or ChaCha20-Poly1305, no early data, no session tickets, `TCP_NODELAY` on (`net/tls.d`). Tested on Linux with OpenSSL **3.0.13**; the plan says 3.5 LTS (supported to April 2030), so we must ship and update our own copy.
A key update is asked for every hour, though [RFC 8446 §5.5](https://www.rfc-editor.org/rfc/rfc8446#section-5.5) would allow about 24 million full records per AES-GCM key, over 5 days at 50 packets a second.

### 6.3 Not built

- **Identity for real servers:** our own root certificate built into the client, plus a spare whose key is kept offline. Gate and auth certificates last 30 days. Host names are checked. Root keys are never on a server.
- **Stronger tickets, later:** the ticket holds a client public key, and the client signs the TLS exporter value ([RFC 9266](https://www.rfc-editor.org/rfc/rfc9266)).
- **Internal links:** TLS 1.3 with certificates on both sides, from a separate internal root. Each names its role, and the receiver checks which calls that role may make.
- **Secrets** (signing key, pepper, TOTP key, certificates) are files readable by one system user, never in the repository or logs. `Hello` is marked `@Secret` so that message logging hides it; `Login` and `Register` must be too.

### 6.4 The exact behaviour of `net`

**The small limit.** A server takes at most 512 bytes in a frame until it calls `accept`, just before `Welcome`; a longer one closes the connection. A client sends nothing larger than `Hello` before `Welcome`. The in-memory pair does the same.

**Writing and closing.** `send` queues frames in order. `flush` packs them across frame boundaries into full TLS records and writes until the socket would block, without reading. `receive` also goes on writing. An explicit `close` first tries to flush and does not wait; the peer can still read what the transport took.
A failure closes at once and discards what was pending. More than 1 MiB waiting closes the connection. `simulate` releases a frame when its delay has passed, and everything at an explicit close.

**Whom a client trusts** is one of two things, given by the caller:

| | Roots | Pin |
|---|---|---|
| Given | One or more root certificates as PEM, and a host name | The SHA-256 of the server's own certificate (DER), 64 hex digits |
| Checked | Chain, host name and dates | That exactly this certificate is presented, and its dates |
| Exists in | Every build | Only with `version (DevelopmentTrust)`, the configuration `development` of `net/dub.json`. A `static assert` in `library` proves that a pin cannot be made there |

**A development server** makes its own key and certificate in `local/server` (ignored by git) when they are missing or have less than a day left: self-signed, 30 days, for `localhost`, `127.0.0.1` and `::1`. It writes `key.pem` (private), `certificate.pem` and `fingerprint.txt`.
Studio reads the fingerprint from there. There is **no `--trust` option**, so a client on another machine cannot connect yet.

**ALPN:** both sides must agree on one name: `engine-gate/1` or `engine-auth/1`. The number changes only when the framing does; the messages have their own hash.

**Statistics:** bytes are whole frames with their four bytes of header, before encryption. `resent` counts TCP's segments or simulated losses. `roundTripMs` is TCP's own estimate; the ping a player should see comes from `Ping` and `Pong`, which also count the waiting in both programs.

## 9. Tests

Built: round trips, short and long bodies, random bytes, the frozen first messages, the gate's refusals and limits, TLS with a wrong certificate, host, root, date, ALPN or version.

**Still to write, with step 7:**

- **Ticket:** wrong signature, expired, other gate, used twice, issued before a restart, each field changed.
- **Password:** known Argon2id vectors; rehash on changed parameters; same time for known and unknown accounts. TOTP: the RFC's vectors, and the same code twice.
- **Reconnect:** cut the connection at every step; kill the gate during a fight and come back in the same match with the same state.
- **No secret in logs:** search the log of a full login for the password, session and ticket.
- 1,000 connections that never say `Hello`.

## 10. Decisions for the user

Open until step 7. Decided already: no QUIC for now.

| # | Question | Suggestion |
|---|---|---|
| 2 | Log in by e-mail, or a separate account name? | E-mail, since recovery needs it |
| 3 | Shortest password: 12 (easier) or 15 (NIST)? | 12 with a list of leaked passwords |
| 4 | Accounts made in the client with a mailed code, or on a website? | In the client; a website later |
| 5 | Second factor: optional, rewarded or required? | Optional, required for staff and perhaps for rated play later |
| 7 | Who sends our mail? It costs money and receives players' addresses | Choose before the first outside test |

## 11. Not checked

- **The login server side of the emulators** was read on 23 December 2026 only in CMaNGOS (`src/realmd/AuthSocket.cpp`): wrong passwords are counted for each account and shut out the account or the address for 600 s, off by default; an unknown account gets a false but steady challenge, so that nobody can find out which exist; each command names the state it is allowed in. TrinityCore's was not read.
- Traffic was measured on this machine only, with simulated delay and loss, never on a real network. Event rates are estimates.
- The client's Battle.net login (`BattlenetLogin.cpp`), voice, and the checks on downloaded patches.
- MsQuic and OpenSSL 3.5 were not built or tried, nor anything on Windows. Licences permit commercial use **[memory]**; they were not read.
- OpenSSL 4.1's DTLS bugs were read about in news articles only.
- Law on accounts, minors and stored addresses, and protection against flooding attacks, which needs a hosting provider.

## Travel on the wire

### Directional cast check

`CastSpell.travelInput` is ours. Only a directional displacement (Dash) sends one input, taken at the press: movement flags, facing, zero pitch. `target` and `stopInput` must then be 0. A cast is 23 bytes with its frame, 27 with a direction.

### Same-step replacement

One movement can end in the same step in which another starts: a Lunge queued behind a Dash does. A server that compared only the last serial lost the end of the Dash and dated the new start a step early, and an observer missed the turn by 0, 0.82 or 0.61 yards depending on when the snapshot fell.
So both `TravelPoint`s are sent, in order, at the place of the turn, even when a snapshot covers it.

### Forced movement

WoW separates a knock-back of others from one of the active mover (WC:Object/ObjectClient/Unit_C.cpp `CGUnit_C::OnKnockBack` and `OnKnockBackLocal`), and it starts a fall (Movement.cpp `CMovement_C::Launch`). Ours is a push along the ground that keeps a flight already begun. See [the rule](living-weapon-numbers.md#part-4-impale-knockback-in-shared-simulation).

- `MoverFlag.forced` (bit 6) marks it. Observers get `TravelPoint`; at the end the bit stays set and `travelling` is cleared.
- The victim gets `ForcedOwner` instead, with its full state. An active path with the named serial means start, otherwise stop. It names no attacker and no request.
- One push costs the victim 150 framed bytes and each observer 50.
