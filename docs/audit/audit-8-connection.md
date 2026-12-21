# Audit 8: connection, login, encryption and messages

Research only, 18 December 2026. No game code was built or run; the two measurements are marked. Described in our own words, no code copied.

**Prefixes.** WC = the decompiled client, `WoW/Source`. TC = trinity, AC = azeroth (`src/server/game`), CM = cmangos (`src/game`). ARCH, SRV = our ARCHITECTURE.md and
SERVER.md. **[guess]** = my estimate or inference. **[memory]** = known to me, not looked up for this report.
**Trust.** Client facts come from a decompilation. Emulator settings are the emulator's, not Blizzard's. No network capture of the real game was used.

## Summary

1. **Copy nothing from WoW's login or encryption.** Only the 4 to 7 byte packet headers are encrypted, with RC4 and no integrity check. Chat, positions and the
   authenticator code travel in clear text (§1.3). What is worth taking is the order of steps and how it watches the connection.
2. **WoW 3.3.5a has 1,310 opcodes; we need 23 messages for the slice and 46 in total for a first public arena** (§3, §4).
3. **Recommendation: TLS 1.3 everywhere.** Over TCP with OpenSSL 3.5 for auth, and for the gate at first. Before movement is judged over a real network, the gate moves to
   **QUIC through MsQuic 2.6**, which gives streams and unreliable datagrams under one TLS 1.3 handshake. No cryptography or packet format of our own (§6).
4. **Our documents contradict themselves on reconnecting.** A "short-lived" ticket (SRV 253) cannot also be what a client uses when a gate dies 40 minutes later
   (SRV 245). We need two things: a revocable **session** held by auth, and a 60 second, single-use **ticket** for one gate (§5.3).
5. **`Hello` is wrong in two ways.** It carries a name instead of a ticket, and a changed `Hello` cannot tell an old client to update (§7).
6. A 3v3 costs about 4 kB/s down and 3 kB/s up per player (estimate). A 40v40 costs about 38 kB/s down with everything sent and 16 kB/s with SRV's priorities (§4.4).

## 1. How WoW logs in

### 1.1 Step by step

| # | Step | Source |
|---|---|---|
| 1 | TCP to the login server, port 3724. The login protocol is its own small set of byte-sized commands, not the world opcodes | WC:WowServices/GruntLogin.cpp:100-114 |
| 2 | Client sends program, version, build, processor, system, language, time zone, local address and account name | WC:WowServices/Grunt.cpp:191-243 |
| 3 | Server answers with its SRP6 public key, generator, prime, 32 byte salt, a version challenge and flags for PIN, matrix card or token | Grunt.cpp:544-666 |
| 4 | SRP6: both sides prove they know the password without sending it, and both derive a 40 byte **session key**. Hash: SHA-1; numbers: 256 bits | WC:WowServices/SRP6_Client.cpp:31-139 |
| 5 | Client sends its proof, a checksum over its executables, CD keys, and the PIN, matrix or token answer | Grunt.cpp:800-927 |
| 6 | Server sends its own proof, which the client checks, and account flags | Grunt.cpp:686-731; SRP6_Client.cpp:143 |
| 7 | Realm list: type, locked, flags, name, address, population, own characters, time zone, id | Grunt.cpp:466-540 |
| 8 | New TCP connection to the realm. The server speaks first: a 4 byte seed, 32 bytes of further seeds and a small proof of work | WC:Net/NetClient/NetClient.cpp:496-520 |
| 9 | Client sends account name, its own seed and SHA-1 over name, both seeds and session key, plus its addon list | WC:WowServices/RealmConnection.cpp:356-398 |
| 10 | Server fetches the session key from the login database by account name, compares, checks bans, and from here both encrypt headers | TC:Server/WorldSocket.cpp:423-622 |
| 11 | Answer 12 = in, 27 = queue position. Then character list, choose, enter world | RealmConnection.cpp:273-305, 402-417 |

**Reconnecting to the login server** skips SRP6. Both sides hash account name, two random values and the stored session key (Grunt.cpp:881-906, 931-993). The executable
checksum is then sent as zeros (GruntLogin.cpp:285-289). The client uses this to get a new realm list, for example.

**Second factors.** PIN: digits on a shuffled keypad, hashed twice with two salts (GruntLogin.cpp:298-314, 634-659). Matrix card: coordinates on a printed card, keyed by the
session key. Token: up to 16 characters, **sent as typed** (Grunt.cpp:856-879).

**Moving between servers.** The server can order the client to open a second connection to another address, signed with HMAC-SHA1 over address and port. The old connection is
suspended, outgoing messages are held, and the new one takes over (NetClient.cpp:771-870). Our gate makes this unnecessary, since the client keeps one connection.

### 1.2 Keeping the connection

| Thing | How | Source |
|---|---|---|
| Ping | Client pings every 30 s with a counter and its last measured delay; shows the mean of the last 16 | NetClient.cpp:313-341, 435-465, 626-661 |
| Ping abuse | Pings closer than 27 s more than twice in a row disconnect | TC:Server/WorldSocket.cpp:640-702; TC:World/World.cpp:1118 |
| Time sync | Server asks after 5 s, then every 10 s; client answers with its own clock. The server takes half the round trip, filters outliers and keeps the offset | TC:Server/WorldSession.cpp:1514-1525; TC:Handlers/MovementHandler.cpp:1003-1050 |
| Silence | Closed after 60 s without traffic in the world, 15 min at character selection | TC:World/World.cpp:760-761 |
| Linkdead | The socket is gone but the character stays for 60 s, then logs out | TC:Server/WorldSession.cpp:142, 464-472 |
| Logging out | 20 s wait; refused in combat or in the air; instant in a resting place | TC:Server/WorldSession.h:647; TC:Handlers/MiscHandler.cpp:295-343 |
| Second login | The newer session replaces the older one | TC:World/World.cpp:339-374 |
| Login queue | Sessions over the player limit wait and are told their position. A grace period for people just disconnected exists but is off by default | TC:World/World.cpp:376-431, 720 |
| Flooding | A limit per opcode per second (none, 200, 50, 20, 10 or 3), then kick or ban. At most about 100 packets per session and update | TC:Server/WorldSession.cpp:294, 1205-1500 |
| Session states | Each opcode names the state it is allowed in: at selection, in world, changing map | TC:Server/WorldSession.cpp:304-391 |

### 1.3 Encryption, and what it does not protect

- **What is encrypted:** client to server, the length and the 4 byte opcode. Server to client, the length and the 2 byte opcode (NetClient.cpp:469-473; WC:WowServices/Win64/WowConnection.cpp:117-120, 165-172, 395-406).
- **How:** RC4. One key per direction, HMAC-SHA1 of the session key with a constant built into the client. The first 1,024 bytes of the key stream are thrown away (WC:WowServices/WowConnection.cpp:66-92; CM:Server/AuthCrypt.cpp:29-54).
- **Framing:** 2 byte length, or 3 bytes above 32,767 (WowConnection.cpp:355-370). The emulator refuses more than 10,240 bytes from a client (TC:Server/WorldSocket.h:59).

| Weakness | Why it matters |
|---|---|
| Bodies are in clear text | Anyone on the path reads whispers, mail, positions and the token code |
| No integrity check anywhere | Bodies can be changed unnoticed. RC4 headers can be changed bit by bit |
| The constant key input makes the key stream the same for every connection that uses the same session key (NetClient.cpp:603-605) | Headers are guessable, so two recordings reveal each other **[guess, follows from how stream ciphers work]**. Only the rare redirect uses fresh seeds (540) |
| RC4 and SHA-1 | RC4 is forbidden in TLS ([RFC 7465](https://www.rfc-editor.org/rfc/rfc7465)) |
| The password is changed to upper case and hashed with fast SHA-1 (Grunt.cpp:221-233; SRP6_Client.cpp:20-24, 51-57) | Fewer possible passwords, and a stolen database can be guessed quickly. Blizzard's was stolen in [2012](https://www.theregister.com/2012/08/10/blizzard_hacked/) |
| The client takes prime and generator from the server and only checks their size (Grunt.cpp:564-591; SRP6_Client.cpp:47, 79) | A false login server chooses the mathematics. SRP assumes the client knows a safe group |
| The login server may send a file that the client accepts over the same unprotected link, with MD5 (Grunt.cpp:997-1054) | Whoever sits on the path can interfere with patching **[guess: later signature checks were not followed]** |
| The session key lies readable in the account database, so every realm can act as the player | One broken realm exposes all |
| Proof of work exists but the emulators never check it (TC:Server/WorldSocket.cpp:131, 436; AC:Server/WorldSocket.cpp:617) | Dead protection |

**Compression.** Zlib, in three places: object updates over 100 bytes (TC:Entities/Object/Updates/UpdateData.cpp:115-126), bundles of movement, and saved settings and addon lists. The client reserves
**stack** memory of the size the message claims, and ignores whether unpacking worked (WC:Object/ObjectClient/Unit_C.cpp:22089-22101). Lesson: a size from the network is checked before anything is reserved.

**Warden** is the anti-cheat. The server sends an RC4-encrypted module, signed by Blizzard, which the client unpacks and runs inside its own process
(WC:Game/GameClient/Win32/WardenClient.cpp:610-700). Every half minute or so the module answers questions about memory, loaded libraries, drivers, game files and Lua state (TC:Warden/WardenWin.cpp:188-198;
TC:World/World.cpp:1484-1491). It is remote code execution by design, easy to study and easy to fool. We should not build one. Server authority and hiding what the player may not see come first.

## 2. Sending movement in WoW

Movement uses 145 opcodes, 49 of which go both ways. Each key press, turn and stop is its own message with position, time and flags, and one heartbeat every 500 ms (WC:Object/Movement.cpp:39). The client says where it is. Speed changes
need an acknowledgement from the client. Our input model needs two messages instead (audit 3).

## 3. The opcode list

The list has **1,310** numbered opcodes, 1 to 0x51E (TC:Server/Protocol/Opcodes.h:30-1339): 618 from the client, 583 from the server, 109 used both ways or internal. TC accepts 433 of them from a client.
The decompiled client agrees, except for two entries that our own dmangos added (WC:Net/Types.h:1319-1320). Groups were made by name patterns with a script, so single opcodes may sit in the wrong row; the total is exact.

Sizes include WoW's header and are worked out from the field lists, with 4 bytes for a packed id. Rates are **[guess]** for someone who is fighting.

| Subject | Total | Client | Server | Both | Typical size and rate | Slice | Public arena |
|---|---|---|---|---|---|---|---|
| Debug, cheat and staff | 244 | 163 | 58 | 23 | Never in play | none | Own staff messages |
| Session, login, characters | 87 | 41 | 46 | 0 | 10-500 B; ping each 30 s | Hello, ping | Login, characters, queue |
| Movement | 145 | 32 | 64 | 49 | 38-58 B, 2-6/s per mover | Input, snapshot | same |
| Spells, auras, cooldowns | 70 | 21 | 47 | 2 | Start 33 B, launch 43 B, aura 28 B; 1-2/s | About 10 | + silence, dispel |
| Combat, damage, death, threat | 44 | 8 | 35 | 1 | Swing 46 B; 1/s | About 8 | same |
| Objects, targets, names, world state | 25 | 7 | 17 | 1 | Creation 200-1,500 B, then changes | Spawn, vitals, target | + objects |
| Queues, battlegrounds, arena, duel | 74 | 33 | 37 | 4 | 10-60 B; rare | Match state | Queue, invitation, score, rating |
| Groups and raid | 45 | 17 | 18 | 10 | 20-200 B; member stats 1/s | none | Invite, accept, leave, list |
| Chat, friends, channels, voice | 80 | 46 | 34 | 0 | 40-300 B; rare | none | Say, whisper, party, report, ignore |
| Items, trade, vendors, mail, auction | 146 | 82 | 58 | 6 | Item query 500+ B | none | Equip only |
| Achievements, reputation, talents | 50 | 21 | 28 | 1 | 10-2,000 B at login | none | Talents |
| Pets, totems, vehicles | 53 | 31 | 21 | 1 | 20-100 B | none | Pet commands, if hunters or warlocks are in |
| Guilds, petitions, calendar | 81 | 42 | 32 | 7 | Roster several kB | none | none |
| Quests, NPCs, trainers, taxi | 69 | 33 | 35 | 1 | up to 2 kB | none | none |
| Dungeon finder, instances | 50 | 18 | 30 | 2 | 20-300 B | none | none |
| Sounds, weather, cinematics, other | 47 | 23 | 23 | 1 | 8-30 B | none | Area objects |

Size sources: movement body 30 B without falling or platform (TC:Server/Packets/MovementPackets.cpp:26-61), spells (SpellPackets.cpp:318-384), swings (CombatLogPackets.cpp:73-124), auras (TC:Spells/Auras/SpellAuras.cpp:219-249).

**What the list teaches.** (a) One idea became many opcodes: each of nine speeds has a command, an acknowledgement, a broadcast and a spline version. Ours is one value in the snapshot. (b) A fifth are debug and cheat commands in
the shipped protocol. Ours are compiled in only for development, and staff commands need a role. (c) Names, items and creatures are fetched with queries. Our static data ships with the client, so only player names travel.

## 4. Our messages

### 4.1 Rules to add to ARCH 3.2

- **The message decides its channel, state and limit, not the call site:** attributes for channel, allowed state, highest rate and size, beside `@ToServer`. The gate's table is generated from them.
- **Unit ids on the wire** are a `ushort` given out by the area and not reused for 60 s. They must be unrelated to account, character or node (V6).
- **Every event carries the server tick.** Without it the client cannot place a hit in time against movement on the other channel.
- **The channels are not ordered against each other.** A snapshot naming an unknown unit skips that unit. A removed unit's later snapshots are ignored.
- **Audience is decided once**, in one `server` function. An event whose source is hidden from the receiver is sent with source 0, or not at all.
- A datagram is at most 1,150 bytes of ours **[guess, safe for common networks]**. A larger snapshot is split by unit, and each part is complete in itself.
- Commands that must not be lost have a `request` number. The answer repeats it. A repeated number is answered again, not performed again (V9).

### 4.2 The slice (23)

R = reliable, U = unreliable. Sizes are bodies plus 4 bytes of frame. "Self" = the owner, "viewers" = everyone who may see the unit.

| Message | To | Fields | When and to whom | Ch | Bytes |
|---|---|---|---|---|---|
| `Hello` | S | protocol ulong, build uint, ticket ubyte[≤256] | First, once | R | 20-280 |
| `Welcome` | C | session uint, tick uint, tickRate ubyte, sendRate ubyte | Accepted | R | 14 |
| `Refused` | C | reason ubyte, retrySeconds ushort | Instead of Welcome, then close | R | 7 |
| `Ping` / `Pong` | S/C | sequence uint, clientTime uint / same + tick uint | Each second; also gives clock offset and loss | U | 12/16 |
| `Goodbye` | both | reason ubyte | Planned close | R | 5 |
| `MoveInput` | S | newestTick uint, lastSnapshot uint, inputs[≤12] {buttons ubyte, facing ushort, pitch byte} | 30/s; each repeats the last 6 ticks, so two lost packets cost nothing | U | 37 |
| `CastSpell` | S | request uint, spell uint, target ushort, tick uint, stopInput uint, travelInput Input[0..1] | Key press | R | 23 or 27 |
| `StopCasting` | S | request uint | Escape, or moving | R | 8 |
| `SetAttack` | S | target ushort (0 = stop) | Start or stop swinging | R | 6 |
| `CancelAura` | S | spell uint | Right click | R | 8 |
| `SetTarget` | S | target ushort | Selection; lets the server send the target in full detail | R | 6 |
| `EnterArea` | C | map uint, matchId uint, you ushort, tick uint, rules uint | Once per area | R | 22 |
| `SpawnUnit` | C | unit, kind ubyte, definition uint, owner ushort, side ubyte, level ubyte, name[≤24], position float[3], facing, health, maxHealth, power kind, power, maxPower, speed, auras[≤64] {slot, spell, caster, stacks, remaining, duration} | Becomes visible | R | 70-600 |
| `RemoveUnit` | C | unit ushort, why ubyte | Out of range, hidden or gone | R | 7 |
| `Snapshot` | C | tick uint, lastInput uint, self {position float[3], velocity float[3], flags ushort}, movers[] {unit ushort, position ushort[3], facing ushort, flags ushort} | 20/s | U | 37 + 12 per mover |
| `Vitals` | C | tick, unit, health uint, power ushort, combo ubyte | On change, at most 4/s per unit; self at once | R | 17 |
| `CastStarted` | C | tick, caster, spell, target, castMs ushort | Viewers | R | 18 |
| `CastEnded` | C | tick, caster, spell, target, how ubyte (launched, stopped, interrupted), by ushort | Viewers | R | 19 |
| `CastAnswer` | C | tick uint, request uint, spell uint, result ubyte, cooldownMs uint, globalMs ushort | Self only, always, also on success | R | 23 |
| `CombatHit` | C | tick, source, target, spell, schools ubyte, outcome ubyte, flags ubyte, amount uint, absorbed uint, overkill uint | Viewers; far fights under load: only the two sides | R | 31 |
| `AuraChanged` | C | tick, unit, slot ubyte, change ubyte, spell, caster, stacks ubyte, remaining uint, duration uint | Viewers; enemies' durations are a rules setting | R | 27 |
| `MatchState` | C | phase ubyte, secondsLeft ushort, winner ubyte, deaths[≤10] ushort | On change | R | 10-28 |

This fits `game` as it is: `CastLaunched` and `CastStopped` become `CastEnded`; `Damaged`, `SpellLanded` and `AuraBlocked` become `CombatHit`; `PowerGained` and `ComboPointsChanged` become `Vitals`; `UnitDied` is `CombatHit` plus health 0.
Missing in `game`: the request number on `UseSpell`, the tick on events, aura duration and stacks on `AuraApplied`, and healing. `Move.direction` is a free vector (game/step.d); the wire carries buttons, so `server` builds the direction.

### 4.3 The first public arena (23 more)

| Subject | To server | To client | Bytes |
|---|---|---|---|
| Auth, on its own connection (§5) | `AuthHello`, `Register`, `ConfirmEmail`, `Login`, `SecondFactor`, `RenewTicket`, `Recover`, `Logout` | `AuthAnswer`, `TicketIssued` | 20-400 |
| Characters | `CharacterRequest` (create, delete, choose, talents, gear set) | `CharacterList` | 20-2,000 |
| Queue | `QueueRequest` (join, leave, accept, decline; mode, group) | `QueueState` (position, average wait, invitation with seconds left) | 10-30 |
| Group | `GroupRequest` (invite, accept, leave, remove, lead) | `GroupState` (members, role, online) | 10-200 |
| Chat | `ChatSend` (kind, target name[≤24], text[≤255]) | `ChatLine` (kind, sender, name, text, line id) | 20-300 |
| Safety | `Report` (player, line id, reason, text[≤500]), `Ignore` | `Notice` (text id, values) | 10-520 |
| Result | | `Scoreboard` (per player: damage, healing, kills, rating change) | 50-400 |
| Staff | `StaffCommand` (compiled out without the role) | | 10-300 |

Auras on enemies, dispels, silences and diminishing returns need no new message, only new values.

### 4.4 Bandwidth

Assumptions **[guess]**: one fighter causes per second 0.7 casts, 2.5 hits, misses or heals, 0.5 auras gained and lost, and 4 vitals = **about 200 B/s** with the sizes above. A datagram costs 58 bytes of IP, UDP and QUIC. Snapshots 20/s; reliable events travel in the same packets.

| | Snapshot | Down per player | Up per player | One match, down |
|---|---|---|---|---|
| 3v3 | 97 B | **4.3 kB/s** (34 kbit/s) | 2.8 kB/s | 0.2 Mbit/s |
| 3v3 with 60 snapshots/s (SRV 107) | 97 B | 10.5 kB/s | 2.8 kB/s | 0.5 Mbit/s |
| 40v40, everything | 985 B | **38 kB/s** (303 kbit/s) | 2.8 kB/s | 24 Mbit/s |
| 40v40, 20 nearest at 20/s, the rest at 5/s and without combat details | 454 B | **16 kB/s** (131 kbit/s) | 2.8 kB/s | 10 Mbit/s |

Even the worst case is small for a home connection. The cost is the server's outgoing traffic and the work of 80 different snapshots, so **no compression** at first: leave out what has not changed. If it is ever needed, compress only reliable data that
contains no secret beside text an attacker chose.

### 4.5 The exact format of the slice

Decided 18 December 2026, after questions from the first attempt to write it; messages 24 and 25 and the result `dropped` were added on 19 December 2026, when the server's area was written. **Where this differs from 4.1 or 4.2, this holds**; the column "Bytes" in 4.2 is an estimate. Numbers here are ours.

**Encoding.** Little-endian, fields in order, nothing between them. A count is a `ubyte` when the limit is at most 255, else a `ushort`. The limit of a string counts UTF-8 bytes. A `bool` is 0 or 1 and an enum one of its
members; anything else is an error, and so is an unknown bit in a set of flags. Floats are not checked here but in `server`.
The largest size of each message is computed from its fields, not written down.

**Units of measure.** A unit is a `ushort`; 0 is nobody. An angle is a `ushort`: 65,536 parts of a full turn. Pitch is a `byte`: 127 is straight up. A mover's position is three `ushort`, in 1/32 yard from `EnterArea.origin`, which
covers 2,048 yards. Functions that convert these both ways belong in `protocol`, since both sides must round alike. Times are in milliseconds and ticks in steps of the simulation.

**Enums belong to `protocol`**, with their values written out, and are never reordered. `game` has its own; `client` and `server` translate.

```d
enum RefusedReason : ubyte { wrongProtocol = 1, badTicket = 2, oldTicket = 3, full = 4, banned = 5, closing = 6 }
enum GoodbyeReason : ubyte { leaving = 1, closing = 2, replaced = 3, tooFast = 4, badMessage = 5, silent = 6 }
enum MoveButton : ubyte { forward, back, left, right, rise, sink, jump }                    // flags in one byte, forward is bit 0
enum MoverFlag : ubyte { inAir, inWater, alive, mayTurn, held, travelling }                             // flags in two bytes; neither inAir nor inWater: on the ground
enum UnitKind : ubyte { player = 1, creature = 2, pet = 3 }
enum PowerKind : ubyte { mana = 1, energy = 2, rage = 3 }
enum RemoveReason : ubyte { outOfRange = 1, hidden = 2, gone = 3 }
enum JumpResultKind : ubyte { started = 1, refused = 2, coalesced = 3, expired = 4 } // ours
enum CastEnd : ubyte { launched = 1, stopped = 2, interrupted = 3 }
enum CastResult : ubyte { done = 0, unknownSpell = 1, dead, stunned, casting, globalCooldown, cooldown, lockedOut, inCombat, needsStealth, noTarget,
    badTarget, targetDead, cannotSee, outOfRange, notFacing, notInSight, moving, notEnoughPower, needsComboPoints, dropped, cannotMove }
enum HitOutcome : ubyte { hit = 1, critical = 2, miss = 3, dodge = 4, parry = 5, immune = 6 }
enum HitFlag : ubyte { periodic, offHand, triggered }                                       // flags in one byte
enum AuraChange : ubyte { applied = 1, expired = 2, replaced = 3, broken = 4, removed = 5, died = 6 }       // applied also means renewed
enum MatchPhase : ubyte { waiting = 1, running = 2, over = 3 }
```

| Op | Message | To | Ch | State | A second | Fields |
|---|---|---|---|---|---|---|
| 1 | `Hello` | S | R | new | 1 | ulong protocol, uint build, ubyte[≤256] ticket |
| 2 | `Refused` | C | R | new | | ubyte reason, ushort retrySeconds |
| 3 | `Welcome` | C | R | new | | uint session, uint tick, ubyte tickRate, ubyte sendRate |
| 4 | `Ping` | S | U | logged in, in area | 4 | uint sequence, uint clientTime |
| 5 | `Pong` | C | U | logged in, in area | | uint sequence, uint clientTime, uint tick |
| 6 | `Goodbye` | both | R | all | 1 | GoodbyeReason reason |
| 7 | `MoveInput` | S | U | in area | 60 | uint newest, uint lastSnapshot, Input[≤12] inputs {MoveButton flags, ushort facing, byte pitch}, the oldest first |
| 8 | `CastSpell` | S | R | in area | 20 | uint request, uint spell, ushort target, uint tick, uint stopInput, Input[0..1] travelInput |
| 9 | `StopCasting` | S | R | in area | 20 | uint request |
| 10 | `SetAttack` | S | R | in area | 10 | ushort target |
| 11 | `CancelAura` | S | R | in area | 10 | uint spell |
| 12 | `SetTarget` | S | R | in area | 20 | ushort target |
| 13 | `EnterArea` | C | R | logged in, in area | | uint tick, uint map, uint matchId, uint rules, ushort you, float[3] origin |
| 14 | `SpawnUnit` | C | R | in area | | uint tick, ushort unit, UnitKind kind, uint definition, ushort owner, ubyte side, ubyte level, string[≤24] name, float[3] position, ushort facing, uint health, uint maxHealth, PowerKind powerKind, ushort power, ushort maxPower, MoverFlag flags, AuraState[≤64] auras {ubyte slot, uint spell, ushort caster, ubyte stacks, uint remainingMs, uint durationMs} |
| 15 | `RemoveUnit` | C | R | in area | | uint tick, ushort unit, RemoveReason why |
| 16 | `Snapshot` | C | U | in area | | uint tick, uint lastInput, Self self {float[3] position, float[3] velocity, float forwardSpeed, float backwardSpeed, MoverFlag flags, ushort facing, uint handledRequest, TravelState[≤1] travel}, Mover[≤89] movers {ushort unit, ushort[3] position, ushort facing, MoverFlag flags}, uint jumpSerial, uint jumpThrough |
| 17 | `Vitals` | C | R | in area | | uint tick, ushort unit, uint health, ushort power, ubyte comboPoints |
| 18 | `CastStarted` | C | R | in area | | uint tick, ushort caster, uint spell, ushort target, ushort castMs, ushort elapsedMs |
| 19 | `CastEnded` | C | R | in area | | uint tick, ushort caster, uint spell, ushort target, CastEnd how, ushort by |
| 20 | `CastAnswer` | C | R | in area | | uint tick, uint request, uint spell, CastResult result, uint cooldownMs, ushort globalMs |
| 21 | `CombatHit` | C | R | in area | | uint tick, ushort source, ushort target, uint spell, ubyte schools, HitOutcome outcome, HitFlag flags, uint amount, uint absorbed, uint overkill |
| 22 | `AuraChanged` | C | R | in area | | uint tick, ushort unit, ubyte slot, AuraChange change, uint spell, ushort caster, ubyte stacks, uint remainingMs, uint durationMs |
| 23 | `MatchState` | C | R | in area | | uint tick, MatchPhase phase, ushort secondsLeft, ubyte winner (255: nobody), ushort[≤10] deaths, by side |
| 24 | `CastDelayed` | C | R | in area | | uint tick, ushort caster, ushort ms |
| 25 | `Cooldowns` | C | R | in area | | uint tick, Cooldown[≤64] list {uint spell, uint ms}, ushort globalMs |
| 26 | `AreaReady` | S | R | in area | 4 | uint matchId |
| 27 | `JumpResult` | C | R | in area | | uint tick, uint serial, uint input, uint usedInput, JumpResultKind result |
| 28 | `TravelPoint` | C | R | in area | | uint tick, uint travelSerial, Mover mover, TravelStart[≤1] owner |

- **A running match on entry.** Work out the whole visible set before filling aura casters, then send all spawns. A caster outside the set remains zero.
  The spawn supplies position, facing and movement flags. See “Movement on spawn” below.
  The first step after rejoining sends a snapshot even between scheduled ticks, so the owner can
  resume a jump with its actual velocity and movement restrictions. When rejoining a running match, the client waits for this report
  before enabling prediction. Delay can separate it from the spawn even on our ordered stream.
  WC:Object/ObjectClient/Unit_C.cpp:13504 `AuraData::Unpack` and TC:Spells/Auras/SpellAuras.cpp:219 both keep a creator. Ours omits hidden identities.
  Nonzero combo points follow in owner-only `Vitals`. WC:Ui/GameUI.cpp:6683, TC:Entities/Unit/Unit.cpp:10471 and CM:Entities/Player.cpp:21854
  agree on sending the owner the count. We still omit its target. After the spawns a visible cast in progress gets a `CastStarted` with its full length and
  elapsed time since the start adjusted for pushback. Normal starts have zero elapsed. WC:Magic/MagicClient/Spell_C.cpp:5026
  `Packet_SMSG_UNIT_SPELLCAST_START` handles SMSG_RESUME_CAST_BAR with duration and remaining time. CM:Entities/Player.cpp:22049
  leaves that message as a TODO. I found no sender in TrinityCore. Reusing the start message with elapsed milliseconds is ours.
  The same applies on entering sight during a cast. When a hidden caster or target appears, refresh the affected aura slots and running casts
  after the events of this tick. A new target id on the same cast leaves the owner's bar alone. These updates are ours.
- **Leaving sight.** WC:ObjectMgrClient/ObjectMgrClient.cpp:1547 `UpdateOutOfRangeObjects` handles removal and calls
  WC:Ui/BattlefieldInfo.cpp:1531 `OnArenaUnitOutOfRange` to signal an unseen opponent. Our live cast targets and aura casters become zero
  when their unit leaves sight, just as on re-entry. Events already received keep their original participants. That distinction is ours.
- **Match over.** WC:Ui/BattlefieldInfo.cpp:1617 `Packet_MSG_PVP_LOG_DATA` reads completion and winner. It does not stop casts there.
  TC:Battlegrounds/Battleground.cpp:807 and CM:BattleGround/BattleGround.cpp:869 both stop combat including casts before the wait to leave
  (TC:Entities/Unit/Unit.cpp:5633-5656 and CM:Entities/Unit.cpp:7429-7458,7507). Our rules freeze the last step. On `MatchState.over`
  keep that step's cast records and stop both pending and confirmed local bars.
  TC:Battlegrounds/Battleground.cpp:828 and CM:BattleGround/BattleGround.cpp:1280 `BlockMovement` take control away.
  WC:Object/ObjectClient/Unit_C.cpp:22298 `Packet_SMSG_CLIENT_CONTROL_UPDATE` and :15288 `ExecuteClientControlUpdate`
  change local control and the active mover. Our server sends one final snapshot on the last tick, even between scheduled snapshots.
  The result ends input replay, smoothing and extrapolation. A later final snapshot still replaces the positions and flags. This ordering is ours.
- **Area changes, 19 December 2026.** WC:Client.cpp:893-973, `Packet_SMSG_NEW_WORLD` schedules `LoadNewWorld`, which clears movement, objects and cooldowns,
  loads the map and sends MSG_MOVE_WORLDPORT_ACK. TC:Handlers/MovementHandler.cpp:187-204,405-417 and CM:MotionGenerators/MovementHandler.cpp:48-59,1022
  both ignore movement during transfer and check that a transfer is pending before accepting the acknowledgement. The client and emulators agree.
  Our match id and rate are ours. Each `EnterArea` gets an `AreaReady` before the first command. Until it arrives for the current match, the server
  ignores area commands from that session. Both channels use the same TCP stream, so old inputs still on their way cannot start the next match's input queue.
  This changes the generated protocol hash. It would not protect a separate datagram channel.
- **JumpResult** goes only to the owner. Its 17 bytes plus framing cost 21 bytes. Serials start at one.
  Input identifies the original press, usedInput the actual attempt (zero if there was none).
  The result tick records resolution. A retry of an input cannot execute twice. An entirely absent input has no result.
- Each owner snapshot part carries the same highest incorporated result serial and highest consecutive
  input through which no jump remains recoverable. Both start at zero. A missing result delays finality,
  even when the movement report arrives first. The extra eight bytes cost 160 B/s at 20 reports/s without splits.
- **Snapshot:** without movers its body is 58 bytes idle or 78 during travel. Each mover adds 12, at most 1,146 at 89. More than that goes in a second one with the same tick. `forwardSpeed` and `backwardSpeed` are factors, and `held` means a root or a stun:
  the client needs all three to predict itself (audit 14).
  WC:Object/Movement.cpp:2020 and Object/MovementShared.cpp:1693-1697 put facing in movement status. TC:Server/Packets/MovementPackets.cpp:26
  and CM:Entities/Unit.cpp:194 both write orientation with position. Our server decides whether a turn is allowed. The owner's snapshot therefore
  includes the accepted facing in the same 16 bits as input (ours). A stun can reject a turn before the client knows it is stunned.
- **Movement on spawn.** WC:ObjectMgrClient/ObjectMgrClient.cpp:1304 `CreateObject` calls CClientObjCreate.cpp:80-86 `Get`,
  which reads movement for flag 0x20.
  WC:Object/ObjectClient/Unit_C.cpp:9682-9698 applies that movement when creating the unit and checks for falling.
  TC:Entities/Object/Object.cpp:162-190,279-308 and CM:Entities/Object.cpp:173-181,275-305 both send movement and speeds on creation.
  Our `SpawnUnit` includes the same two bytes of movement flags as a snapshot so that leaving stealth between snapshots
  preserves a jump or swim from the first pose. We omit speeds because other units are shown from their positions.
  The owner still waits for a full snapshot on re-entry. Adding the flags changes the protocol hash.
  The owner receives the full position. For others we round the spawn to the same 1/32 yard as subsequent snapshots (ours).
  Otherwise our client extrapolates the rounding difference as movement. WC:Object/Movement.cpp:905,6660 uses speeds and
  movement flags instead. Both emulators above supply those speeds.
- **`Refused` is frozen** with its layout and the value 1. Its reason is a plain `ubyte`, so that an old client can read a reason it does not know; `RefusedReason` names the values.
- **Grounded stop (ours).** CastSpell.stopInput is the most recent local movement sample
  at release or the first sampled stop. Zero means no association. The server distinguishes
  them from the accepted input bits. A moving N names only N+1, a neutral N only itself
  after a moving N−1. It is never a request to wait for landing. Tick still reports world
  progress. The reliable payload grows from 14 to 18 bytes, or 18 to 22 framed. Calculated
  additional upstream bytes/s at one request/player/s are 8 for two players and 48 for twelve.
  At the declared 20/s those totals are 160 and 960, excluding transport and repeats. The
  23-byte framed answer already included tick. The old summary omitted it.
- **Request numbers:** only `CastSpell` has its own, and `CastAnswer` always repeats it. `StopCasting.request` names the `CastSpell` that it stops, so that a late one cannot stop the next cast; 0 stops whatever runs. Its answer is
  `CastEnded`, or nothing when that cast is already over. The others set a state and need no answer.
- **States** are those of the receiver. A client is *new* until `Welcome`, *logged in* until its first `EnterArea`, and *in area* from then on. Another `EnterArea` moves it and forgets every unit. A server ignores commands with a unit it
  does not know, because they may have been sent before the move.
- **Rates** are hard limits for what a client sends: more than twice the number within one second closes the connection, since TCP can deliver a second's worth at once. After a silence of more than 1 s, as much as the rate allows for that time may come on top, 10 s at most: what was sent during a stall arrives together. `protocol` only declares them; the gate enforces them.
- `AuraBlocked` in `game` becomes a `CombatHit` with `immune`.
- **`CastDelayed`** moves the caster's bar, start and end, by so much: WoW's SMSG_SPELL_DELAYED (WC:Object/ObjectClient/Unit_C.cpp, DelayCast).
- **`Cooldowns`** reports the player's own spells independently of the global cooldown. Zero is ready. It covers changes outside `CastAnswer`,
  including launch and a locked school (SMSG_SPELL_COOLDOWN, TC:Spells/SpellHistory.cpp:506-560). The trailing `globalMs` is ours. Even with an empty list
  it carries remaining global time on re-entry and when a spell queued by the previous connection starts. An old request number must never be needed.
  WC:Object/ObjectClient/Player_C.cpp:4198-4225, `Packet_SMSG_INITIAL_SPELLS`, reads remaining spell and category cooldowns. TC:Entities/Player/Player.cpp:2749
  and Spells/SpellHistory.cpp:238, and CM:Entities/Player.cpp:3456 agree on those fields. None of those login messages has our separate global time.
- **Each `CastSpell` gets one answer when it begins or is refused.** A cast that fails at its very end gets a second one with the reason. A grounded stop wait also keeps its original number open until start,
  refusal or cancellation. Replacement and cancellation report dropped. Disconnect
  discards this wait. A request in the queue waits for its answer; one that left the queue without being
  tried, because a later press took its place or its target vanished, is answered `dropped`, and the player is told nothing. When one's own cast is stopped or interrupted, the global cooldown ends with it.
  If a queued cast starts in the same step, the server must report its global cooldown after the stop, even if an earlier answer already included it.
- A request number that is not higher than the last one is ignored. Within one connection TCP repeats nothing; after a reconnect the numbers begin again.
  In the area the running and queued casts lose their request numbers on disconnect. They may finish but cannot answer or be stopped by a reused number.

### 4.6 Who is told what

Read on 19 December 2026 in TrinityCore 3.3.5 and CMaNGOS, and checked against the client's handlers.

| Subject | The emulators | Ours |
|---|---|---|
| Sight | 100 yards outdoors, 170 in instances, 533 in battlegrounds and arenas (TC:Entities/Object/ObjectDefines.h:35-37), looked at once a second | The same 533, as a row in `data/server/areas.txt`, looked at in every step. It ends 10 yards further out than it begins, so nobody flickers |
| Casts, aura changes, power | Whoever has the caster or the bearer in view (MessageDistDeliverer, TC:Grids/Notifiers/GridNotifiers.h:151) | The same |
| Direct damage | Whoever sees the **attacker**, so somebody hit out of nowhere would not be told (TC:Entities/Unit/Unit.cpp:5199) | Whoever sees the **target**, and the target. An attacker they cannot see is sent as 0 |
| Damage over time | Whoever sees the target (5231) | The same. So the owner of a poison is not told that it still works on somebody who vanished |
| A refused cast | The caster only (SMSG_CAST_FAILED) | The same |
| Combo points | The owner only (10480) | The same: for others they are 0 |
| How long auras last | Everybody, also for enemies (TC:Spells/Auras/SpellAuras.cpp:219-249) | The same. Passive ones are never sent (1136) |
| Place of an aura | The lowest free one; a renewed aura of the same caster keeps its place (60-96) | The same |
| The number on an aura | Its stacks if it can stack, else its charges (237) | The same |
| Health and power | Unit fields and separate updates when needed, to viewers | One's own and the target's at once. Regenerating power 10 times a second, others 4 times (ours). Death at once. On the last tick send every remaining change to viewers |

WC:Object/ObjectClient/Unit_C.cpp:15213-15243 `Packet_SMSG_HEALTH_UPDATE` and `Packet_SMSG_POWER_UPDATE` take new values for a known unit.
TC:Entities/Unit/Unit.cpp:9338,9398 sets both fields and can send power separately. CM:Entities/Unit.cpp:10738-10747,10792-10802 also sends
health separately between object updates. Both paths fit the client. Our last tick bypasses the normal intervals because no later step can do it.

**Power from effects.** WC:Object/ObjectClient/Unit_C.cpp:420-441,15229-15242 accepts both a unit field and a separate power update.
TC:Entities/Unit/Unit.cpp:6386-6391,8379-8409,9398-9416 disables the separate update on spell gains and sends an energize log.
CM:Entities/Unit.cpp:8147-8154,9410-9439,10783-10802 leaves that update enabled between object updates.
The client accepts either path. Our rule is to report changed power from an effect or refund immediately to the owner and
anyone targeting the unit. Only passive regeneration may wait six steps for those viewers. Other viewers keep the 15-step interval.
WC:Ui/GameUI.cpp:2437-2443 sends the selection. TC:Handlers/MiscHandler.cpp:409-436 and CM:Entities/MiscHandler.cpp:391-409
record it. Neither handler requests a separate power report. Our update rates depend on selection, so if the last report
predates a spell gain, selecting that unit brings its changed power immediately. Passive regeneration alone can still wait.

**Death during a running match.** WC:Object/ObjectClient/Unit_C.cpp:688-713 `UnitHealthUpdateHandler` updates the active mover's input
and calls `OnDeath` when health reaches zero. TC:Entities/Unit/Unit.cpp:8668-8706 stops combat, interrupts casts and handles stopping motion.
CM:Entities/Unit.cpp:9955-9998 also stops movement and distinguishes falling from standing still. Our client takes control away on zero health
in `Vitals`. The spawn already carries the alive flag before the first movement snapshot. The area sends viewers a snapshot on a visible death even between scheduled ticks,
including when death reveals the unit. On zero health the owner discards any remaining smoothing offset, then corrects to the death
position and keeps simulating a fall without steering. A match result that arrives before the final snapshot must retain the death flags
from the newer health report. On zero health stop extending a run or swim even if the death snapshot is still in flight.
Interpolate to the new pose when it arrives. Airborne movement still continues until landing.
WC:Object/Movement.cpp:6660 checks movement flags before extrapolating. The ordering, extra snapshot and our use of health to stop extrapolation are ours.

In one step the order is: who appeared, what happened, auras, health and power, who went out of sight. So the last act of somebody who vanishes is seen, and the first act of somebody who leaves stealth has an owner.

### 4.7 The gate

Decided 19 December 2026 after reading TrinityCore's WorldSocket, WorldSession and World. Every number is ours unless it says otherwise.

| Subject | TrinityCore | Ours |
|---|---|---|
| No login | Waits for the general timeout | Closed 5 s after it connected |
| Silence | Closed after 60 s in the world, 15 minutes before it (World.cpp:760-761) | `Goodbye` `silent` after 10 s (§5.3). The client pings each second |
| The same account again | The old connection is cut without a word (World.cpp:334-365) | The new one takes over, and the old one is told `replaced` |
| Too many messages | Counted by whole seconds of the clock, limits by opcode in code (WorldSession.cpp:1205) | Twice the declared rate within any second, and more only after a silence: `Goodbye` `tooFast`. Counted before the body is decoded |
| Unreadable message, or not allowed in this state | Logged, mostly ignored | `Goodbye` `badMessage` |
| Full | A queue | `Refused` `full`, and try again after 30 s |

- **The gate decodes only its own messages:** `Hello`, `Ping` and `Goodbye`. Everything else goes on as bytes with the number of the session. It learns that a player is in an area from the `EnterArea` that it passes on.
- **After `Refused` and `Goodbye`** it goes on reading for up to 1 s, without using what it reads, until the other side has closed. If it closed at once while something of the client was still on its way, TCP would throw the last message away.
- **`Pong.tick`** is the tick of the player's area, or 0 outside one, since that is what snapshots count in.
  WoW uses the sequence to measure latency (WC:Net/NetClient/NetClient.cpp:435-465). The tick is ours. Between snapshots the client
  uses it to update the area clock and limit the time left on confirmed casts and global cooldowns.
- **Tickets** are checked by whoever runs the gate. Until `auth` exists, `apps/server` takes a development ticket, `NAME/CLASS` as plain text, and therefore listens only on this machine.
- **Matches** until there is matchmaking: whoever waits longest plays first, and 10 s after the end everybody waits again. Whoever comes back to a running match gets their unit back.

## 5. Accounts and login for ours

### 5.1 Passwords

| Question | Proposal | Basis |
|---|---|---|
| Method | Password inside TLS 1.3 to auth only. Not SRP: TLS protects the transport, and a verifier in the database can be guessed offline just like a hash | §1.3 |
| Hash | **Argon2id, 64 MiB, 2 passes, 1 lane** (libsodium's "interactive"), stored as its text form, which holds salt and parameters; rehash at login when they change | Above [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)'s minimum of 19 MiB and 2 passes. [RFC 9106](https://www.rfc-editor.org/rfc/rfc9106) suggests 64 MiB with 3 passes and 4 lanes when memory is short |
| Cost, **measured here** (i9-13900K, libsodium 1.0.18) | 19 MiB/2: 8 ms. 64 MiB/2: **36 ms**. 64 MiB/3: 49 ms. 256 MiB/3: 229 ms | A server processor will be slower; measure there |
| Load | At most 8 hashes at a time (512 MiB), a short queue, then "try again" | Otherwise logins are a way to exhaust memory |
| Pepper | HMAC of the hash with a key kept outside the database, with a key number | OWASP, defence in depth |
| Length | 12 to 128 characters, any Unicode, no composition rules, no forced changes, case kept. Refuse common and leaked passwords with a list on our server | [NIST 800-63B-4](https://pages.nist.gov/800-63-4/sp800-63b/authenticators/) says **15** when the password is the only factor, 8 with a second. 12 is our deviation; decision 3 |

### 5.2 Creating, confirming, recovering

- **Create:** e-mail, password, and an invitation code during closed tests. The login name is the e-mail; the visible name belongs to the character.
- **Confirm:** an 8 digit code by mail, typed into the client, valid 30 minutes, 5 tries, stored hashed. No website is needed. No matches before it is confirmed.
- **Recover:** the same kind of code. It only allows choosing a new password, then ends every session and voids other codes. The player logs in normally afterwards ([OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Forgot_Password_Cheat_Sheet.html)). With a second factor switched on, that is also needed.
- **Never reveal whether an account exists.** Create, login and recover give the same answer in the same time. An unknown account still costs one hash.
- **Change of e-mail, password or second factor** needs the password again, and a mail goes to the old address.

**Second factor:** TOTP ([RFC 6238](https://www.rfc-editor.org/rfc/rfc6238)), 6 digits, 30 s, one step of tolerance either way. The same code is never accepted twice (§5.2 of the RFC). The secret is encrypted with a key outside the database. Ten single-use recovery codes, stored hashed.
Optional for players, **compulsory for staff**. Passkeys are better but need a browser or system dialogs; later.

**Limits**, all checked before hashing:

| Per | Limit |
|---|---|
| Account | 5 free mistakes, then a wait that doubles from 2 s to 15 min. After 100 in a row (NIST's ceiling) the password is disabled until recovery by mail |
| Address (IPv4, or IPv6 /64) | 20 logins per minute, 5 new accounts per day |
| Mail | 3 per hour and 10 per day per address |
| Everything | A ceiling for the whole server, with an alarm |

A wait, not a permanent lock, stops others from locking a player out. An existing session keeps working meanwhile.

### 5.3 Session, ticket and reconnecting

| | **Session** | **Ticket** |
|---|---|---|
| Purpose | Stay logged in, get new tickets | Enter through one gate |
| Form | 32 random bytes; auth stores only the hash | Signed with Ed25519: format, key number, ticket id (16 random bytes), account, role, second factor used, gate name, issued, expires. About 150 bytes |
| Life | 24 h, or 30 days with "stay logged in" (NIST: at most 30 days for one factor, 24 h for two). Replaced at each use | **60 s, once** |
| Where in the client | The system's protected store, or memory only | Memory |
| Revoked by | Deleting the row: logout, new password, ban | Runs out; gates are told to close the account's connections |

Login: `Login` → (`SecondFactor`) → session and ticket. The gate checks signature, time, its own name and that the id is unused, and remembers the id until it expires. After a restart it refuses tickets issued before it started, a rule taken from
[netcode](https://github.com/mas-bandwidth/netcode/blob/main/STANDARD.md). Signing keys are replaced monthly, with the old public key accepted one more day.

**Reconnect, one way for every cause:** `RenewTicket` with the session → new ticket → `Hello` to any gate → the character is found by account → `EnterArea` and full state again. No password hash, two handshakes, under half a second **[guess]**. If auth is down, people who are playing continue, but nobody can reconnect; hence auth's spare.

**Silence:** warn the player after 3 s, close after 10 s. The client counts only the steps that it ran itself, so that its own pause is not taken for the server's. The character then stands still, can be attacked, and stays for **60 s** as in WoW (SRV says 30). In an arena it stays until the match ends, and the player may return until then. A second login takes over and the first is told why.

### 5.4 What auth stores

`accounts` (id, e-mail, confirmed, state, created, role), `passwords` (hash, changed), `second_factors` (encrypted secret, last used step), `recovery_codes`, `sessions` (token hash, account, created, last used, expires, device name), `mail_codes`, `failed_logins` (counts, until),
`sanctions` (ban or mute, reason, until, by whom), `audit_log`. No character data. Addresses are kept 30 days at most; privacy has its own open row in STATUS.

## 6. Encryption for ours

### 6.1 Comparison

| | TLS 1.3 over TCP | QUIC | DTLS | Noise or netcode with libsodium |
|---|---|---|---|---|
| Reliable data | yes | yes, streams | no, we would build it | no, we would build it |
| Unreliable data | no | yes ([RFC 9221](https://www.rfc-editor.org/rfc/rfc9221)) | yes | yes |
| Server identity | Certificate | Certificate | Certificate | Built-in public key, or a token handed out over TLS |
| Key change | Built in | Built in | 1.3: built in | Noise has it; when to do it is up to us |
| Replay protection | Built in | Built in | Built in | [Left to the application](https://noiseprotocol.org/noise.html) (§11.4) |
| Flooding with false addresses | TCP | Built in: address check, at most 3 times what was received | Cookie | netcode: yes. Noise: up to us |
| Library, Linux and Windows | OpenSSL 3.5, supported to April 2030 | **MsQuic 2.6**, August 2026; packages for both systems. OpenSSL's own QUIC has [no datagrams](https://docs.openssl.org/master/man7/ossl-guide-quic-introduction/) | 1.3 only since [OpenSSL 4.1](https://openssl-library.org/post/2026-09-09-dtls-1.3/) (October 2026, known bugs). 1.2 everywhere | libsodium; no maintained D or C Noise library that I found |
| From D | The `openssl` package on dub, or about 30 declarations of our own | No binding found. One C header with a function table; about 400 lines of our own **[guess]** | As TLS | `sodium`, `libsodiumd` on dub, both for 1.0.18 |
| Work that is ours | Little | Binding, threads | Reliability, resending | **A protocol**: handshake use, resending, replay window, key change |

### 6.2 Recommendation

**Overruled on 18 December 2026:** the gate stays on TLS over TCP. Points 3 and the trial below are not planned. See audit 14 for the measured cost.

1. **Auth: TLS 1.3 over TCP with OpenSSL 3.5 LTS.** Always, also later.
2. **Gate, first version: the same**, both channels in one connection, small writes joined per tick, delay algorithm off. Enough for development and for building everything above it.
3. **Gate, before movement is judged over a real network: QUIC with MsQuic**, its OpenSSL build on both systems. One stream is `Channel.reliable`, datagrams are `Channel.unreliable`. `Connection` does not change. Keep TCP as the fallback for networks that block UDP.

**Why not netcode or Noise:** good, documented designs, but reliability, the replay window and key changes would be ours to get right. That is too close to cryptography of our own.
**Try it first, 2 days:** bind MsQuic from D, 80 connections, datagrams with loss, on Linux and Windows 10. Its callbacks arrive on its own threads, so they may only copy bytes to a queue (N4). Datagrams are subject to [congestion control](https://www.rfc-editor.org/rfc/rfc9221), so queued old snapshots must be dropped, not sent late.
**If it fails:** DTLS 1.2 with OpenSSL beside the TLS connection, joined by a one-time value sent over TLS.

### 6.3 Details

- **Handshake:** TLS 1.3 only; X25519; AES-256-GCM or ChaCha20-Poly1305; no early data, because it can be replayed. Our protocol name is agreed in ALPN.
- **Identity:** our own root certificate, built into the client, plus a spare root whose key is kept offline. Gate and auth certificates last 30 days. This avoids depending on Windows' certificate store and means only our servers are accepted. Host names are checked. Root keys are never on a server.
- **Key changes:** [RFC 8446 §5.5](https://www.rfc-editor.org/rfc/rfc8446#section-5.5) allows about 24 million full records per AES-GCM key. At 50 packets a second that is over 5 days. Ask for a key update each hour anyway, so the code is exercised. QUIC does it itself.
- **Replay:** inside a connection the protocol handles it. Across connections, the ticket id does. Across reconnects, the `request` numbers start over, so the server forgets old answers.
- **Binding ticket and connection:** the ticket is single-use, lasts 60 s, names one gate and travels only inside TLS to a verified server. A stolen ticket therefore needs a broken client or gate. Stronger, later: the ticket holds a client public key, and the client signs the TLS
  exporter value ([RFC 9266](https://www.rfc-editor.org/rfc/rfc9266)). MsQuic can export it only since 2.6 (its 2.5 header lacks the function).
- **Internal links:** TLS 1.3 with certificates on both sides, from a separate internal root. Each names its role, and the receiver checks which calls that role may make.
- **Development without certificates to buy:** never a plain text mode. At first start the server makes a key and a certificate in its own state folder and prints the fingerprint. A development client accepts `--trust FINGERPRINT`, and finds it by itself when the server is on the same machine. The option is compiled out of release builds, and a test proves it.
  Tests and solo play use the in-memory pair without encryption. At least one test always uses the real thing.
- **Secrets** (signing key, pepper, TOTP key, certificates) are files readable by one system user, never in the repository or logs. `Login`, `Register` and tickets are marked so that message logging hides them.

### 6.4 The exact behaviour of `net`

Decided 19 December 2026, after questions from the first attempt to write it. **Where this differs from 6.3, this holds.** Numbers and names are ours.

**The small limit** exists because anybody may connect. So only the server has it, and only for what it receives. The server calls `accept` before it sends
`Welcome`, and a client sends nothing larger than `Hello` before it has received `Welcome`. A larger frame therefore never arrives too early from an honest client, and
`net` needs to know nothing about `Welcome`. A longer frame before `accept` closes the connection. The in-memory pair behaves the same.

**Writing and closing.** `send` queues frames in stream order. `flush` packs queued bytes across frame boundaries into full TLS records where possible and
writes ciphertext together, including both channels. It advances writes until the socket would block, without reading from it. `receive` also advances
writes, including leftovers from an earlier flush. An explicit `close` first tries to flush and then closes without waiting. The peer can still read complete
frames the transport took. A connection failure closes immediately and discards pending writes. The in-memory pair follows the same queue and close rules.

The simulated connection normally releases only frames whose delay has elapsed. On explicit close it releases all pending outbound frames in stream order
before closing the underlying connection, without waiting for their scheduled times. Any delay applied by the receiving wrapper still applies.

**Whom a client trusts** is one of two things, given by the caller when it connects:

| | Roots | Pin |
|---|---|---|
| Given | One or more root certificates as PEM, and a host name | The SHA-256 of the server's own certificate (DER), 64 hex digits |
| Checked | Chain, host name and dates | That exactly this certificate is presented, and its dates. No chain and no name, so that a developer can connect by any address |
| Exists in | Every build | Only with `version (DevelopmentTrust)` |

- `net/dub.json` has the configurations `library`, without that version, and `development`, with it; `apps` choose by `subConfigurations`. dub's `--build=release` does not decide it, because we also
  work with optimised builds. A `static assert` in `library` says that a pin cannot be made there.
- There are no real root certificates yet. Tests make their own. `net` holds none; the caller passes the first and the spare one.

**A development server's identity:** `net` has a function that takes a folder and returns key and certificate. It makes them when they are missing or have less than a day left: self-signed, 30 days, for
`localhost`, `127.0.0.1` and `::1`. It writes `key.pem` (readable by its owner only), `certificate.pem` and `fingerprint.txt`. This function too exists only with `DevelopmentTrust`.

**Finding it on the same machine:** the folder is `local/server` in the repository, which git ignores. A development client without `--trust` reads `local/server/fingerprint.txt`; whoever can write there could also
change the program, so the file needs no further proof. Under another user or on another machine, `--trust` is needed. `net` only takes the fingerprint as a value: reading the option and the file belongs to
`apps`, and comes later.

**ALPN:** the caller passes one name, and both sides must agree on it, or the handshake fails. The gate's is `engine-gate/1` and auth's `engine-auth/1`. The number changes only when the framing does; the messages have their own hash.

**Statistics:**

```d
struct LinkStatistics
{
    ulong sentBytes, receivedBytes;         // whole frames with their four bytes of header, before encryption
    ulong sentPackets, receivedPackets;
    ulong resent;                           // segments sent again by TCP, or losses that were simulated
    float roundTripMs = 0;                  // TCP's own smoothed estimate. In memory 0. A simulated line adds its mean delay both ways
}
```

The ping that a player sees comes from `Ping` and `Pong`, which also count the waiting in both programs.

## 7. Our documents: contradictions and gaps

| # | Where | Problem | Change |
|---|---|---|---|
| 1 | SRV 71, 245, 253 | "Once: signed ticket", "short-lived", and "reconnect with their ticket" cannot all hold | Session and ticket, §5.3. Arrow 1 becomes "password or session in, ticket out" |
| 2 | ARCH 331 | `Hello` has a name and no ticket. A name from a client proves nothing | `Hello {protocol, build, ticket}` |
| 3 | ARCH 357-358 | If `Hello` itself changes, an old client's `Hello` does not decode, so "update your client" is never sent | Freeze forever: opcode 1, first 8 bytes the hash; opcode 2 `Refused`. Read the hash before decoding the rest. The same for auth |
| 4 | ARCH 357 | One hash over everything: a new staff or auth message locks out all players | One hash per connection kind |
| 5 | ARCH 365-371 | The channel is chosen at each call | An attribute on the message |
| 6 | ARCH 376 | A frame's largest size is 65,535, also before login. Does `length` include `op`? | 512 bytes before `Welcome`; after that the message's own limit. Say: length counts op and body |
| 7 | ARCH 376 | The frame format describes a stream. Datagrams need none, and have a size limit | Describe both |
| 8 | ARCH 388, SRV 83, 255 | The gate "has no game state" but must limit per message and refuse by state | The gate knows three states (new, logged in, in an area) and the generated table. It never decodes |
| 9 | ARCH 331-340 | Not said how optional parts, unions and nested structs are written, yet commands and events are `SumType` | Allow nested structs and arrays; no unions on the wire |
| 10 | SRV 245 | 30 s includes noticing the loss. With 10 s silence only 20 remain | 60 s; in an arena until it ends |
| 11 | SRV 94-95 | `--insecure-lan` sounds like "no encryption" | It only allows the address. Encryption stays on. Rename it `--allow-lan` |
| 12 | SRV 107 | Arena at 60 sends a second, audit 3 counts with 20 | Start at 20, test 30 and 60; §4.4 has the cost |
| 13 | SRV §3 | Nothing on password storage, recovery, second factor, sessions, key files, login limits or mail | §5 and §6 |

ARCH 3.2's base is sound: generated serializers, limits that must be declared, whole-body decoding, polled connections, one dispatch. Nothing here asks to replace it.

## 8. Port plan

| Module | Contents | Size |
|---|---|---|
| `protocol` | Attributes for channel, state, rate, size and secrecy; generated gate table; frozen first messages; the 23, later 46 messages | M |
| `net` | `Connection` in memory, over TLS, over QUIC; frames; counters for delay, loss and bytes; simulated delay, jitter and loss that work with every one of them | L |
| `net.tls`, `net.quic` | Small bindings, the only place that sees OpenSSL or MsQuic | M each |
| `server` gate | States, limits, ticket check, ping, silence, handing packets to areas | M |
| `server` auth | Accounts, hashing in its own threads, codes, sessions, tickets, limits | L |
| `server` mail | One function "send", with a file-writing version for development and one for a mail provider | S |
| `store` | Tables of §5.4, in a separate database user | S |
| `client` | Login screens, session storage, reconnect loop, "connection lost" display | M |
| `apps` | Headless client that logs in, moves and casts | S |

**Order.** Slice: protocol, memory and TLS connections, `Hello` with a development ticket, gate states and limits. Core, before strangers play: auth, mail, characters, QUIC, reconnect, internal TLS. Later: second factor for players (staff at once), passkeys, device list. Skip: SRP6, RC4, realm list, proof of work, Warden, compression, server redirect.

**Dependencies:** OpenSSL 3.5 (client and servers), MsQuic 2.6 (client and gate), libsodium (auth and gate: Argon2id, Ed25519, random numbers). This machine has OpenSSL 3.0.13, so we must ship and update our own copies, on Windows as files beside the program. All three licences permit commercial use **[memory]**. Security updates to them become our duty.

## 9. Tests

- Every message: round trip, every shorter length, one extra byte, over-long arrays, bad UTF-8. Random bytes into the decoder and the framer for minutes, with the same seed each run.
- Golden bytes for the frozen `Hello` and `Refused`, so nobody changes them by accident.
- Gate: unknown opcode, wrong state, too fast, too large, half a frame then silence, 1,000 connections that never say `Hello` (closed after 5 s).
- Ticket: wrong signature, expired, other gate, used twice, issued before a restart, each field changed.
- TLS: wrong certificate, wrong host name, expired, unknown root, old TLS version: all refused. `--trust` does not exist in a release build.
- Password: known Argon2id vectors; rehash on changed parameters; same time for known and unknown accounts. TOTP: the RFC's vectors, and the same code twice.
- Reconnect: cut the connection at every step; kill the gate during a fight and come back in the same match with the same state. The bad network test of SRV §5 runs with the real encryption on.
- No secret in logs: search the log of a full login for the password, session and ticket.

## 10. Decisions for the user

| # | Question | Suggestion |
|---|---|---|
| 1 | QUIC through MsQuic for the gate? | **Yes**, after a 2 day trial; DTLS as fallback |
| 2 | Log in by e-mail, or a separate account name? | E-mail, since recovery needs it |
| 3 | Shortest password: 12 (easier) or 15 (NIST)? | 12 with a list of leaked passwords |
| 4 | Accounts made in the client with a mailed code, or on a website? | In the client; a website later |
| 5 | Second factor: optional, rewarded or required? | Optional, required for staff and perhaps for rated play later |
| 6 | How long does a disconnected character stay? | 60 s as in WoW; in an arena until it ends |
| 7 | Who sends our mail? It costs money and receives players' addresses | Choose before the first outside test |
| 8 | One account playing twice at the same time? | No; the newer login wins, as in WoW |

## 11. Not checked

- **The login server side of the emulators** is not in our checkout, only the world server. Their login limits, reconnect checks and token handling were not read.
- No real traffic was recorded. Sizes come from field lists, and **all rates and the bandwidth table are estimates** until the headless clients measure them.
- The client's Battle.net login (`BattlenetLogin.cpp`, 1,931 lines), voice, the login survey and the checks on downloaded patches were not studied.
- MsQuic, OpenSSL 3.5 and the D packages were **not built or tried**, least of all on Windows. MsQuic's own documents still say it needs a fork of OpenSSL; whether 2.6 does was not settled. Its processor cost for many small datagrams is unknown.
- OpenSSL 4.1's DTLS bugs were read about in news articles, not in the release notes. The anti-amplification rule of QUIC was not read in the original. Licences were not read.
- The weakness of repeated RC4 key streams follows from the code; nobody tried it here.
- Law on accounts, minors and stored addresses, and protection against large flooding attacks, which needs a hosting provider, are outside this report.

Grounded travel adds CastResult.cannotMove (21, ours) for invalid movement state or
a blocked path. The existing byte and all earlier values stay in place.

TravelState has uint travelSerial, uint request, float[2] velocity in yards per second and
float remaining in fractional simulation ticks. The owner uses this to resume any ongoing
path. Zero request denotes an inherited path. MoverFlag.travelling is bit 5. TravelPoint
is a reliable pose boundary, 21 bytes plus 8 for an owner's start (TravelStart has uint
request and uint throughInput). Travel serial is per unit. The owner uses start evidence
only with a covering snapshot. Remote units use the ordinary packed position and never
receive private request numbers. All new wire values are ours.

In the two-player Studio recording a launch and end cost the owner 58 framed
bytes and the observer 50. Simultaneous launches cost each 108. Each active
owner snapshot adds 20 bytes above idle. With two players, a regular report
is 74 bytes or 94 during travel. In matched ten-second windows without travel,
per-player snapshot traffic went from 1,380 to 1,480 B/s direct with two players
and 3,780 to 3,880 with twelve. Under simulated loss the latter was 3,776.85
and 3,876.77. Input stayed at 1,020 B/s. These are framed messages, excluding
transport headers. The five new bytes at 20 Hz predict the direct increase.

Comparison from `5649513`. Derive the new layout by adding cannotMove = 21,
travelling = 5, the two Self fields, the mover cap of 89 and opcode 28 above.
The first eight bytes of Hello in decimal go from 48 60 180 165 117 238 110 98
to 22 13 212 30 68 73 102 120. Substituting these into the two Hello lines
in each old online trace yielded the exact SHA-256 of each new recording.
The other 246 files matched main, retaining the ten existing stride differences.

### Directional cast check

Directional travel (ours) adds a one-byte count to CastSpell. Only a directional
displacement sends one Input (one byte of movement flags, two of facing, zero pitch).
Both target and stopInput must be zero. No extra movement sample, request or boundary.
The prior 22-byte framed cast becomes 23 bytes normally and 27 for a directional cast.

The preceding protocol ends CastSpell after stopInput. Appending a count and the
existing Input schema (limit one) changes the eight Hello bytes to
67 155 78 191 230 250 233 83. For each of the eight reference traces, derive the
two Hello prefixes and append one zero to each old cast body (34 casts total).
Require the complete new byte stream and its SHA-256 to match that prediction.
Against the Lunge reference this passed, as did 206 unchanged recordings and
all 40 effect streams. The original references remain in use.

### Same-step replacement

Ours. In the 12-yard Court rematch, melee Lunge east from −6 stops at 4.5.
Backward Dash at launch +886 steps ends 15 movements later at −3.5, counting
its launch. Lunge queued one step after Dash becomes available on exactly that
last step. A test of only the final serial lost the Dash end and used the old
movement to date the new start a step early. The six-step observer missed the
turn by 0, 0.82292 or 0.60938 yd depending on snapshot phase. Preserve the
two ordered points at the actual turn, even when a snapshot happens to cover it.

### Forced movement

Our protocol. WoW Unit_C.cpp CGUnit_C::OnKnockBack and OnKnockBackLocal
distinguish remote movement from impulse on the active mover. Movement.cpp
CMovement_C::Launch starts a fall. Our horizontal displacement retains existing
flight only. See [the rule and references](living-weapon-numbers.md#part-4-impale-knockback-in-shared-simulation).

Bit 6 of MoverFlag distinguishes active force on both paths. A public TravelPoint
end retains that bit but clears travelling. The owner receives reliable in-area
ForcedOwner (29) instead of those two points. Five uints (tick, travelSerial,
lastInput, jumpSerial, jumpThrough) and the standard Self. Active force matching
the named serial means start, otherwise stop. Always describe final Self, even
if the old serial just ended. No proof of launch from a hit or zero request.
Body 81 bytes active and 61 idle. With four-byte framing, 150 per ordinary pair
to the owner and 50 per visible observer. A new active path on stop adds 20.
No change to the maximum Snapshot size. Rebuild both ends.
