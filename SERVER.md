# Server architecture

Companion to [ARCHITECTURE.md](ARCHITECTURE.md). Covers `server`, `cluster` and `store`.

The design in one paragraph: **one program that can run every role in one process, or a few roles per process.
The world is divided into areas. Exactly one node simulates an area, and exactly one place owns each piece of
durable state. Everything else is a message to whoever owns the thing.**

## 1. What is publicly known

### WildStar, from Carbine's lead network engineer (April 2013, before launch) [1]

- 11 kinds of daemon over several machines. Some run once per region, others dozens or hundreds per realm.
- **Auth daemon:** login, permissions, realm list. Then it is done with you.
- **User daemon:** one per realm. Owns all character data: stats, items, quests. You stay connected to it all session.
- **World daemon:** creatures, AI, combat, loot. Instances can launch one on demand. It reports player changes back
  to the user daemon, which records them in the database.
- One daemon only decides which machine runs the others, from CPU and memory load.
- Whispers go through the user daemon; say and yell go through the world daemon, which knows who is near.
- Storage was MS SQL Server, a few realms per database. The database was the expected bottleneck.
- In October 2014 the many realms merged into one PvE and one PvP megaserver per data centre [2].

### World of Warcraft, from Blizzard

- **Messaging (GDC 2013) [3].** JAM, in use by 2004, generates serialization and dispatch from message definitions.
  A *service* implements handlers for protocols; a *program* is composed of one or more services. Messages go to a known
  server, to any server of a type (queued until one exists), or to an object. **Each object is owned by one server.**
  Requests can expect a reply. Peers compare checksums of the protocol; on a mismatch, internal links
  fall back to JSON. That fallback is never allowed on public links.
- **Zones (a senior producer, 2024) [4].** A realm once ran one copy of each zone on its own hardware. Warlords of Draenor
  overloaded the starting zones, and *sharding* (several copies of a zone) was built in three days. It separated
  realm size from zone capacity. Classic's *layers* are shards stitched together to cover a continent.
- **Layering's cost [4].** Every zone in a layer had the same cap, so filling one zone could start 16 copies of all of them.
  Groups broke caps: admit 500 players, each invites four more.
- **Crowds (Ahn'Qiraj, 2020) [5].** Relaying one action to everyone nearby grows with the square of the crowd:

  | Players together | Messages per action each |
  |---:|---:|
  | 20 | 380 |
  | 500 | 249,500 |
  | 1,500 | 2,248,500 |

  Faster hardware does not fix that. They dropped facing updates, sent movement less often, and batched auras and
  low-priority data. About 1,500 stacked players was the limit. Headless clients and public stress tests found the
  breaking points; transfers in and out of the zone turned out to be a slow queue.
- **Cross-realm zones (patents US 9,220,982 and US 10,086,279) [6].** Describes zones made of instances shared by
  groups of realms, behind a message router. A patent shows what was claimed, not what runs in production.
- **Scale in 2009 [7].** Reported as 13,250 server blades, 75,000 cores and 1.3 PB of storage.

### What is not public

Neither company has published its full server topology, database schemas, tick rates or failover design, as far as
I could find. Emulators cannot fill that gap: they reproduce what the *client* sees, so their internals are their authors' own.

### What emulators teach

| Lesson | Source |
|---|---|
| A login server plus one world process carries a whole realm. Distribution is an optimisation | CMaNGOS |
| The client's protocol dictates the design when you cannot change it | dmangos: the home node relay exists because a 1.12 client cannot change server |
| Seamless borders *inside* a map are the most expensive feature: replicas, migration, cross-node fights | dmangos `docs/CLUSTER.md`, over 1,700 lines |
| Two writers of one character need leases, boot clocks and database fences | dmangos, "Fenced writes" |
| Placed services with generated calls remove most special-case messages. A local call costs 23 ns, the remote path 1.7 µs before the network | dmangos `docs/SERVICES.md` |
| Splitting by function (one entity server, one AI server) in lockstep runs at the slowest part's speed | Ryzom |

We write both ends, so we can drop the first constraint and design the next two away.

## 2. Design

```
 client ──► auth           password or session in, ticket out
 client ──► gate ──► area node          movement, combat, spells
              │         │ changes
              │         ▼
              │      characters ──► database
              └────► services           presence and chat, groups, matchmaking, later guilds, mail, market
                  coordinator           which node runs which area or service
```

| Role | Owns | Count | Like |
|---|---|---|---|
| **auth** | Accounts, sessions, tickets | One per region, with a spare | WildStar's auth daemon |
| **gate** | Client connections, encryption, rate limits. Knows whether a client is new, logged in or in an area, and nothing else of the game | Add as needed | dmangos's gateway |
| **area node** | Live simulation of its areas | Add as needed | WildStar's world daemon |
| **characters** | Everything players own: characters, items, money, mail, guild banks, dungeon progress, ratings. The only writer of it | One per realm, with a spare | WildStar's user daemon |
| **services** | One subject each, such as chat or a match queue | One owner each | JAM and dmangos services |
| **coordinator** | The placement table | One, with a standby | WildStar's placement daemon |

`auth` is a program of its own (the user, 23 December 2026), so that what reads passwords contains no game. All the others are in one executable. `server --all` runs everything in one process, with direct calls instead of messages.
That is for development and private tests only.

**Where it can be reached** (the user, 25 December 2026). `auth` and `server --all` listen on one address, and it is one of two kinds: 127.0.0.1, so that only this computer reaches them, or one address from
100.64.0.0/10, the range of a private network between invited computers such as Tailscale's. Nothing else, so nobody can open them to a home network or the internet by mistake. Listening at an address is not enough for that: Linux also takes what a computer at home sends for the private address, whichever
interface it comes in through. So each line that was accepted is asked for its interface, and is closed unless that has the address, or the line comes from this computer itself (`platform.sockets`). The address is the one line of `local/address.txt`,
read by the game, both servers and through them `tools/play.sh`, all with the same function (`platform.address`). Without the file it is this computer. With a wrong line nothing starts, and one sentence says why.
The ticket names the gate by the same address, so a ticket for one server opens no other. If this computer does not have the address yet, because the private network is not up, the servers say so and end: start the network, then them.
Once they run, a network that goes and comes back with the same address needs no new start.

**Any server open to the public runs at least three processes:** auth, gate, and one with the remaining roles. Auth and gate
face the internet and auth handles passwords, so a flaw in one must not expose the game or the database. They run as
separate system users, and only auth can read the account tables. `--all` listens only
on this computer or in a private network, as above. Further splits wait for a measured need: area nodes first, then `characters` and services.

**Boundaries hold even in one process.** Roles share no mutable state and reach each other only through their declared
calls, whose arguments and results are plain message structs. A direct call saves the encoding, not the discipline.

### Areas

An **area** is the unit of simulation and of ownership: a dungeon copy, an arena match, or a stretch of open world.

- One area is stepped by one thread at a time. Areas never share mutable state, so a node steps many in parallel.
- **An area has no internal server border.** Crossing to another area goes through a place the level design controls: a
  portal, gate, boat or pass. The next area is loaded and the hand-over done before the player arrives.
- Each area has its own player cap and **send** rate. An arena might send 60 times a second and open world 20.
- **The simulation step is the same everywhere: 60 Hz.** With different steps the same key press would give a different jump, and the
  client could not predict it. A quiet area may put distant creatures to sleep instead.
- Memory is collected for the whole process at once, which stops every area (`platform.memory`): from 64 MB on while no match from the queue runs, else at 1 GB. A flag duel, a mission or an
  inner world does not hold it back yet, though it should.
- Caps reserve room for a group's absent members, so the fifth friend can still enter.

**Built** (`server`, rows in `data/server`). An `Area` is one place, and what differs between them is rows. `area_kinds` says how one comes in (`entry`), whether it ends, how far one sees, how many fit, whether
all are on one side, and how long a body waits for a lost connection. Only people with `foe` stand on the other side there (`server.people`): something to practise on. `areas` says which map, mode and starting places. There is no code for "the village" or "the match".
`AreaMaker` opens them, gives each a number and a seed, and opens another when one that does not end is full. Full counts everybody who belongs there, also whoever is away in a match.
`Whereabouts` alone knows which account is where, and `Travel` moves them, the same way for every kind: reserve a place, let the old one go, enter the new one. In between one is on the way and in no area.
Whoever leaves a place that does not end for one that does comes back to where they stood. Whoever logs in comes to the
first area with the entry `login`, goes to the one with `queue` whose mode and size they chose, and there is exactly one of each for practice and for a rating, when enough have sent `SeekMatch` and said that they are ready, and comes back `restMs` after its end. If the rows have no `login`, everybody goes straight to a match.
`gate` and `challenge` are words in the rows so far: nothing opens such an area yet. An area ends when its mode says so (GAMEPLAY.md, `match_modes`); one behind a gate may have no mode.
An area that ends takes no step until everybody is there or `loadMs` have passed, and then for `startMs` more. Commands before that are dropped. If its mode has rounds, there are no `startMs`: the break before the first
round is the countdown, and the steps run in it. In the first step of each later break, after the pause, everybody is told everything anew, from `EnterArea` on, as if they had come back. The client has the place already and answers `AreaReady` without loading. If the match ends in that very step they are told the step too, since no other follows.
Where the fallen come back (GAMEPLAY.md, "Holding a point"), whoever does so, or is another class now, is told everything anew too. Everybody else gets a second `SpawnUnit` for the same number and no `RemoveUnit`: it is still the same unit, so it stays their target. `PointState` says whose the point is, at most five times a second for the bar alone, and `Returning` says to its owner when a fallen unit comes back and as which class, and whether another class may be chosen now, so the client needs no rule for that. In the pause after a round its time is 0, but the dead still hear their class, since they may choose. `ChooseClass` takes only classes that people play.
The kind `battle` is a `match` with `waitMs` 0 that one may leave. **Leaving** (the user, 24 December 2026), where `mayLeave` of the kind says so and never where a rating is at stake: `LeaveArea` is answered with a question, and after a yes that one alone goes to the village. A computer plays on as the same unit (`server.seats`), under the name of all computers: `Renamed` says so to the others. If nobody else is left, the question says that the match ends (`endMatch`).
`SeatNews` says whether one may leave, or that the old seat waits. `TakeSeat` leads back as the unit is then, and the computer plays it until the first `MoveInput`. The seat is given up when another match really begins for them, not when they look for one. A line that is lost for `standInMs` (60 s, ours) is treated as leaving. A match counts for whoever had the seat and a line for at least half of its steps, wherever they are when it ends (ours, not agreed yet). When all people have left, the match is closed and counts for nobody.
**One way to every match:** `SeekMatch` names a mode, a size and whether it counts for a rating, and that is exactly one row of `areas`; two alike are refused at the start. `server.proposals` is the only entrance, also for the point.
**A lost line** within that minute: the client comes back into the seat by itself, and nobody has played for them. Whoever left is in the village, comes back there after a lost line, and the old seat still waits. A question whether to leave ends with the line.
What is saved of a match is the class of the unit at its end, or the one that a dead player has chosen to come back as: the last choice counts. It is not that of the character.
`MatchState` says which round it is, from which tick it counts, how many each side has won and, in a break, how long it still lasts (0 in the pause before it). Whoever has sought for `aloneMs` gets `Computers` in
the empty places: they use `game.mind` on the server's own world, and give commands like anybody else. `game.minds` and `game.partner` choose their mind and their enemy, as in Studio.
The boss rows are loaded and checked at the start. Only classes that a player may choose become opponents.
People whom nobody plays are units of the area like all others and get their commands from `game.people`. They may be on any side, also in an area that ends, and it does not wait for them. `count` leaves them out. `Talk` is answered from rows, after the distance is checked again. Objects (`server.things`) are no units: `UseObject` is checked in the area, a use with a spell is an ordinary cast there, and `ObjectState` tells everybody all of them on entering and at each change. `server.speech` makes the page of a person or a thing. What people say unasked is asked for by `server.errands`, which knows what each player has heard, for as long as the server runs.

Splitting one map over nodes stays possible later, because ids never reveal a location and every entity already has one
owner. Build it only if a measured crowd needs it.

**Patent note.** Several concurrent copies of an *open-world* zone, with a hand-over at its border, is close to what
Blizzard's patent claims; our notes estimate that it expires in 2032. Private dungeon and match copies entered by portal are treated
separately there. Get legal advice before shipping open-world copies.

### One tick of an area

1. Take the queued player intents and messages.
2. Step `game` once. It sees only its state, the tick number and those inputs.
3. Work out who sees what, from a grid.
4. Fill each player's send budget in priority order.
5. Hand changes to `characters` and messages to services.

In code: `server.area` takes what players send and steps `game`, `server.observing` works out what each of them is told, and `server.score` keeps deaths and the winner.

Nothing in a tick waits: no database, no disk, no reply. An answer arrives as an input to a later tick.

### Movement

The area decides when to send a snapshot and who is visible. `server.snapshots` packs the owner's
state and the visible movers, splitting the list at the protocol limit. Spawns use the same positions and flags.

The client sends what the player **wants**, never where they are:

1. The client numbers each input, applies it at once and keeps it. The packet carries the newest number and last snapshot.
   The numbers of the samples (buttons, facing and pitch) follow from their order. Studio sends one per step.
2. The server runs the same `game` movement step and replies with the authoritative tick, state and last input number.
   That number can include guesses or skips. It does not confirm that a press succeeded.
3. The server records actual takeoff in the shared step. `server.jumps` tracks jump identity through guesses, skips
   and late recovery. The oldest of overlapping carried presses represents one attempt. A known discarded press expires.
   The owner receives reliable outcomes and a snapshot boundary for missing inputs. See audit 8 §4.5.
   The owner reconciles from a covering report, retaining a provisional jump through unresolved guesses.
   Spell checks use the predicted body. Camera, picking and effects use the smoothed display.
4. A visible death also brings a snapshot. Zero health ends steering immediately. A body in the air continues to fall.
   For a grounded stop, CastSpell can identify the last local movement sample. The server
   verifies the transition against real numbered inputs in this connection. The number
   cannot establish physical key order. The server accepts only the moving sample and
   its immediate neutral successor, with no guess, skip, jump or intervening stop.
   A hold does not consume an input. An already consumed boundary gives no new wait.
   The player owns the input evidence and the open answers. Only game decides whether
   a request may start. A disconnect discards the wait.
5. The last tick of a match always sends a snapshot. Once the result is known the client shows the final state. No outstanding input can change it.

- The server accepts inputs no faster than time passes, holds a few to even out the network, and repeats the last one briefly if none arrives.
  This limit replaces speed checks: speed, flying and teleport cheats have nothing to send.
- Roots, snares and stuns change server state at a tick. The next movement state corrects the client.
  See the [movement audit](docs/audit/movement-foundation.md) for what replay knows today and what forced travel would need.
- Collision, height and line of sight use one cooked map, the same on both sides.
- Abilities are judged by the positions the server has when they arrive. No rewinding of time, because abilities choose a target, not a point of aim.
- Visibility starts at one distance and ends at a slightly larger one, so units at the edge do not flicker. Distances are settings of each zone.

### Crowds

Designed in from the start, since the cost is quadratic:

| Priority | Sent | Under load |
|---|---|---|
| 1 | Your own state, your target, whoever attacks you | Always |
| 2 | Group members, nearby enemies | Less often |
| 3 | Other movement, auras | Batched, less often, nearest first |
| 4 | Facing of others, emotes, cosmetics | Dropped first |

Never dropped: spawns and removals, deaths, results of your own casts, and the facing of your target and attackers, since some abilities need to
be behind.

Each player has a byte budget per tick. An update that does not fit waits, and is replaced by a newer one for the same
thing. If a tick still overruns, the area lowers detail, then refuses entry. It never just falls behind.

### Durable state

- `characters` is the **only** writer of character data, so fencing is needed in one place.
- A character is **checked out** to one area with an epoch that increases each time. Changes carry the epoch, and older
  ones are refused. A node that was presumed dead and returns cannot overwrite anything.
- Changes are typed deltas with a sequence number, so a resend is harmless.
- Each start of the server is a **run** with a number that no other start has. Areas are counted from 1 in each run, so (run, area) names one of them for ever.
- The memory of `characters` changes when the answer comes that it is saved, never before.

**Built** (`server.characters`): the account that a ticket names, and its one character. `Records` takes a request and gives the answer in a later step, also from
memory. There is no call that waits. The gate says `Welcome` as soon as the ticket is good. Then the person is *being loaded*, gets `Characters`, and makes one or enters (while they choose they count as away, so a unit that waits for them does not wait longer): until then they are in no new area, but a unit that waits for them goes on
waiting. The newest login counts, and answers to older ones are ignored. Whoever is gone when the answer comes never appears.
`Whereabouts` tells `characters` once how each area ended: (run, area), the outcome and who took part. One that everybody left and that is thrown away is not told. What follows from it is for `characters` to say. A match adds one to the number that
each of them has played, is written down with who was in it, and changes their ratings if it was for one (`characters.rating`), all in one transaction. That change leaves a receipt for (run, area) and account, so the same change sent again writes nothing, and an answer that comes twice counts once.
What somebody has played *since they came*, which is what people in the village ask, is that number less what it was when they came.

**When saving is slow or does not work** (built, the row `saving` in `data/server`). `characters` looks only at the age of its oldest open request, with the clock that it is given.

| State | From | What happens |
|---|---|---|
| slow | `slowMs` | A line in the log. Everything goes on |
| away | `awayMs` | Whoever is in memory plays on, and comes back at once after a lost connection, as the class that they were. Whoever is not gets `Goodbye` `noStorage` at once, or `awayMs` after they came if it is the first answer that is missing. No new match begins, and whoever seeks one goes on seeking. Results queue |

**A `Hello` must come within** 5 s of the connection (`helloSeconds`). Coming back as another class works also while the database is away: it is saved later.

No request is ever dropped. More than `mostOpen` at once are an alarm in the log. **At its end** the server says goodbye to everybody, lets nobody in and goes on stepping until nothing is open, `stopMs` at the most.
Then each change that has no answer is a line "not known to be saved" in the log: the answer may be all that is missing. For a fight in a form the line has everything that `settleFight` needs: run, area, form, time, how many went, and for each account the phases and the vows. **By hand:** look in `form_fights` for the run, the area and the account. If there is a row it was saved. If there is none it has to be paid as `settleFight` does, in one transaction, the receipt with it.
**If nothing can be saved any more** (another server has the database, or it refuses a number for this start), the server ends by itself, with the same goodbye and the same lines, and the exit code 1.
A character that the database refuses gets a `CharacterAnswer` with the reason, or `noStorage`.
Large and small letters make the same name: nobody can be "erna" while there is an Erna. Names follow `protocol.names`, and those in `data/server/reserved_names.txt` are nobody's.

**Built** (`auth`, `apps/auth`, numbers in `data/auth/limits.txt`): accounts by e-mail in a database of their own. Each request has a connection of its own and one answer. A session gives a new token each time it is used (the one before it stays good until the new one is used, since its answer may be lost), and a ticket: signed with Ed25519, for one gate, for 60 s, once. The gate has only the public half of the key, in `local/server/ticket.pub`.
All requests about one address wait for each other, by a lock on its row in `failed_logins`. At most 200 are under way. Nothing is done for a request after 5 s, when its client has given up. A request that the database refuses is a line in the log, and does not stop `auth`.
Mail goes to the address with which the account was made, never to what was typed now, and after the answer has gone.

| Data | When it is safe | On a crash you lose |
|---|---|---|
| Anything that changes items or currency, **with everything else the same action changes** | Committed before it counts | Nothing |
| A boss kill and its loot; a match result and its ratings | Committed together | Nothing |
| Experience from kills, skill gains, reputation, explored places | Sent at once, written within a second | About a second |
| Position, health, cooldowns, charges, durability | Every few seconds and on leaving | A few seconds |

The class belongs to the **action**, not the kind of data. Handing in a quest takes items and gives items, gold, experience and "done" in one
transaction. Otherwise a crash could keep the reward and leave the quest open. The same goes for paying a trainer and learning the spell.

#### Item transactions

Every movement of items or currency is one `ItemTransaction`: an id, a reason and a list of lines.

- **One owner.** An item belongs to exactly one character, mail, auction or guild tab, in one table.
- **Preconditions.** Each line says what must still be true: owned by X, count N, version V, balance at least M. If one fails, nothing happens.
- **Nothing from nothing.** For each item type and currency the lines add up to zero, unless the reason is a named source or sink such as loot,
  vendor or repair. This protects stacks and gold, which have no row of their own.
- **Creation has a key,** such as (dungeon run, corpse, slot) or (character, quest). Asking twice creates once.
- **Pending.** Between request and commit the area locks the items and the client shows them grey. The answer is an input to a later tick.
- **The log is the transaction table itself**, not a second write.

**Built** (24 December 2026, [PLANS §53](docs/PLANS.md)):

- **`characters.goods`** is what somebody owns and one change of it, an `ItemChange`. Each line has the whole item before and after, and before must be true to the letter, so there is no version. `problemOf` refuses what is wrong whoever it is for;
  `Memory` and `owned` (SQL) do the same, and the same tests run on both.
- **`items.bags`** plans a wish on a copy and gives the lines that lead there. It is pure. **`items.desk`** takes the wishes of players: one change of each at a time, and nobody hears of it before it is saved.
- **Within another request:** `ItemsWithin` gives and takes in its open transaction, with `finish` last, whose answer tells the owners. In PostgreSQL it is `OwnedWithin`, in memory `Memory.within`. A deed that gives a piece uses it, so both are saved or neither.
- **Giving:** `Desk.give(account, item, count, reason, cause, story)` is the way in for everything that is a request of its own. The reason and the cause are the receipt. A gift is always saved as *waiting*, which needs nothing to be true, so it works for whoever is not here. If they are, it goes into their
  bags in a second change, as far as there is room. The rest waits, and whoever `keeps` things hands it over. A story is the number of a text and three numbers, and never free words.
- **Unknown kinds** stay in the table and in their place. The log says so when their owner comes.

All of it is in **one database per realm**, since a transaction cannot cross two. Split it only after measuring, and then with a designed
two-step transfer.

- **Services never write items.** Mail, market and guilds own their texts, lists, ranks and searches, and ask `characters` for the transaction.
  Limits, such as a guild's daily withdrawal, are checked inside it.
- **Offline characters** are changed only through mail, so nobody writes a character that an area might check out.
- **Unknown items** at loading, such as after a bad content release, are set aside and reported. They are never deleted.

**PostgreSQL** (decided with the user on 19 December 2026; MariaDB was written here before, only because dmangos speaks it), version 16.
The page is [PLANS §31](docs/PLANS.md#31-page-batch-1-saving-agreed-on-23-december-2026), the details and why are in [saving](docs/plans/saving.md). **Built:**

- **`store`** calls PostgreSQL's own C library, libpq, on a thread of its own (`platform.worker`), through a small binding. It does its jobs in their order, one transaction each. Values are always parameters.
  Errors have four kinds: *lost* (connect again, and do the job again from its beginning), *busy* (the same on this connection), *refused* (a fault of ours: in the log in full, answered with
  `fault`, and those behind it go on) and *over* (another server has the database: this one ends).
- **`server.characters.tables`** is `Records` in SQL. The first statement of every transaction checks that this run is still the newest. The receipt is written in the same transaction as what it stands for,
  so a change that is sent again after a lost answer writes nothing. `Memory` is only for tests, and both kinds pass the same ones (`server/test`, `records.d`).
- **One server at a time:** the connection holds an advisory lock for as long as it lives. A second server says so and stops. After a lost connection the lock is taken again before anything is written.
  Without work the store asks each second whether its connection lives (`watchMs`), so a restart of PostgreSQL is noticed and the lock taken again. If the old connection still has it, since PostgreSQL has not noticed a silent line, our own old session is ended first.
  - *Guaranteed:* only the connection with the lock writes, and a run that is not the newest writes nothing. Two servers never both write.
  - *Not guaranteed:* that the first server keeps the database. PostgreSQL forgets the lock when it restarts or the connection is lost, and until ours is back, a second or a few, another server can take it. Then the first notices
    when the other has its number, and ends. What it had not saved is in its log. And after a crash of the server's machine on another host PostgreSQL may keep the lock until its own keepalive ends the connection, two hours by default: a new start says so and stops.
- **The schema** is `server/schema`, built into the program. At the start, under the lock, missing steps run, each in one transaction with its checksum in `schema_steps`. A file that has been used is never edited.
  A changed one, or a database that is newer than the program, stops the server with a clear line.
- **Limits:** a statement 5 s, a lock 2 s, and 10 s for a transaction in which nothing happens. PostgreSQL 16 has no limit for a whole transaction; 17 has.
  A line that goes silent without closing says nothing of these, so we count too, on local sockets and TCP alike: 5 s to connect (`connectMs`) and 7 s for an answer (`answerMs`, `store.database`). Then the connection counts as lost.
  Libpq is called without waiting for that. Only its search for the name of a host has no limit: give an address (`hostaddr`).
- **What a character has chosen,** its vow, a technique for each class and one talent for each row of a match and class, is rows of `talents_kept` (`0006_kept.sql`, which takes the column of the vow over; an older server cannot use the database afterwards). `ChooseTalent` with one may come from the choice of the character on. `Whereabouts` gives it to `Characters`, which remembers it at once and saves it without anybody waiting, as with the class. **What somebody has heard for good** (`kept` in `talks`) is a row of `talks_heard` (`0015_heard.sql`), saved the same way.
  In a place the unit hears it too, and decides when it counts (GAMEPLAY.md, "Vows"). Every seat is made with what the character has then. Computers bring one by dice of their own.
- **A whole choice of spirits and vow,** one for each class and ground, is rows of `choices_kept` (`0012_choices.sql`). `ChooseWhole` is taken whole or refused whole, only in an area, and the answer `WholeKept` goes to its owner alone, with the reason. It is also sent on the way into the world if anything is kept.
  `AreaMaker.seatAt` is the only place where it comes into a unit (`bringing`). **Everybody else is told the vow and the two dearest spirits** (`shownOf`), or all of them if the vow says so. A client that is told less shows less: the server never sends the others.
- **Backups by hand:** `server/schema/backup.sh FILE`, and `restore.sh FILE NAME`, which makes a new database and touches no other.

Not built: a pool of connections, a timer for backups, epochs for each character.

### Changing area

1. The old area freezes the character and sends its final changes.
2. `characters` commits them and checks the character out to the new area, with a new epoch.
3. The new area creates the player. The gate switches its route. The client keeps its connection.
4. The match accepts commands from that session only after `AreaReady` for the match. On the ordered stream this separates all old commands from new ones.
   A reconnect starts with fresh request numbers. A cast still running or queued keeps its effects, but its old request number no longer belongs to the player.

Today steps 3 and 4 are built: one node. `Travel` does all its parts in one step, and an answer to wait for would come before `enter`. The client hides its picture at `EnterArea`, loads the map by its number, sends `AreaReady` and shows it.

If any step fails, the character belongs to whoever holds the latest epoch, and can be loaded there again.

### Services

The dmangos pattern, which JAM independently supports:

```d
@Service("matchmaking")
struct Matchmaking
{
    @Call Ticket join(in JoinQueue request);
    @Call void leave(in LeaveQueue request);
    void tick(Duration elapsed);
}

services.call!(Matchmaking.join)(JoinQueue(player, mode), (Ticket ticket) { ... });
```

The caller names a service, never a machine. On the same node the call is direct. Elsewhere it is a message, held while
the service has no host. Calls may be repeated after a failure, so every request has an id, and a repeated one gets
the remembered answer.

| Service | Owns | When |
|---|---|---|
| `presence` | Who is online, where, and through which gate; friends, ignore, chat other than say and yell, mutes | **Built for one node** (`server.presence`): whispers, friends, ignoring, reports, and silence for whoever writes too fast. Say and yell come from the area, which knows who is near, and pass through it. Not built: silence by staff, and somebody who reads the reports |
| `groups` | Members, roles, leader, ready check; which dungeon copy a group uses | **Built for one node** (`server.parties`): members, leader, invitations, and who is away for how long. It knows accounts and never a place. Not built: roles, ready check, copies of a dungeon |
| `matchmaking` | Queues, proposals, rating rules | **Built for one node** (`server.queue`, `evensides`, `proposals`): tickets of people who stay together, each for the size they chose, for practice or for a rating. Whoever is found others is asked whether they are ready. In practice computers take the empty seats after `aloneMs` |
| `guilds`, `market` with mail | Their texts, lists and rules | Later |

There is **one population**: no enemy factions, so anyone can talk to, group with and queue with anyone. A match makes its own teams. They are not groups, so a player's party survives the match unchanged.

**Missions** (`server.errands`, built for one node): who has taken one, who stands at a gate and what its sheet shows them, the question to the party, and what was won. The mission itself is `game.mission`, which the area steps and which knows no player's name (`server.errand`). Every win is a row of `missions_done` with its run, so a doubled answer counts once, and the look of the first is told only after it is saved. `MissionBook` tells the player what they have taken and won, and `Marks` who near them has a mission. Both are worked out four times a second and sent when they differ. Taken lives in memory only. Whoever fights in one can also be a creature: `Opponent.isCreature` keeps those out of the empty seats of an arena. In a mission the area compares in every step whom each computer goes for with what each player was told, and sends `Attention` when it differs; never of somebody whom that player cannot see.

**Deeds** (`server.honours`, PLANS.md section 57): what one takes home from the forms of a mission. `server.formclock` counts phases, time and vows while the area steps; `game.deeds` decides what that gives; `server.characters.deeds` holds the one order of steps in which it is saved, for memory (`deedmemory`) and PostgreSQL (`deedtables`) alike. One request of the kind `deeds` is one transaction, with a receipt for each area and account, and it writes `missions_done` too. Whoever goes home before the end, or stays away until their place is given up, gets their phases as a lost fight. A mission is decided one step before its area is over: whoever goes in between has it as it came out, and then everybody who is there is paid at once. Who was first and who is the fastest are one row each, so the primary key decides between two at once. Pieces are given and taken through `ItemsWithin`, inside the same transaction; the request brings each of them ready (`gifts`). `settleFight` is the one place where a fight in a form is paid. Titles and pieces are looked at with every win, and once when somebody comes (the kind `owed`), so a row that is added later reaches those who had won before. The piece of the fastest changes hands at once; its last owner reads it (`pieceGone`) as soon as no fight of theirs goes on, but not if they were away until the server forgot them. A fight that the database refuses stands in the log, and everybody who was in it is told that it could not be saved. A form, a sign or a ware that somebody has no right to is left without an answer, but for a purchase, after which `FormsKnown` comes again.

**Experience** (`server.levels`, PLANS.md section 70): `server.stillness` follows who takes part while an area steps, `Levels.happened` says at its end who has earned something, and `server.characters.levels` decides how much and saves it, for memory (`levelmemory`) and PostgreSQL (`leveltables`) alike. It goes in the same request and transaction as whatever else the end gives, with a receipt for each area and account; an end that gives nothing else is a request of the kind `earned`. Levels never reach `game`.

**Duels** (`server.duels`): who has challenged whom, and one ring for each copy of a village. A duel is an area like a match, entered by a challenge, and remembers the area that it lies in (`Running.around`). `server.watching` puts together once in each step what everybody there hears of it, with their clock and their corner of the map: the same messages as of anybody else (`SpawnUnit`, `CastStarted`, `CombatHit`, `AuraChanged`, `Vitals`, zones), with unit numbers from 1000 on, and `WatchedMoves` for where the two are, since `Snapshot` carries what is only for its receiver. Somebody who comes later is told everything first. What is public about an event stands in one place, `server.announcing`, for whoever fights and whoever looks on. Whoever hides is not told of at all.

**Duels around a flag** are the same areas (`AreaEntry.flag`), only that the area takes the map and the places of the two at the yes. `duel_places` says on which ground one fights in the ring instead. `server.flags` holds the flags, from the question on, and tells everybody of them and each fighter of the border. `server.sights` holds who looks into what: a village into its duels, and whoever duels at a flag into the village and the other duels, each with a block of unit numbers of its own (from 1000 for duels, from 2000 for the village). Those who look in are told, and nothing that they send is about those units, so nobody reaches in or out. At the end `home.place` becomes where they stand, if that place is ground with nothing solid in it.

**Worlds that players build** (`server.worlds`, built for one node): the ways in and out, who is let in, and every wish to build. A world is an area whose kind has the entry `door`: it never ends, has a map of its own, and is closed when nobody has been there for `emptyMs` and everything is saved. `server.innerworld` is one of them. Wishes are done when they are read; what is solid changes before the area's next step; and after that step everybody there hears `PiecesChanged`. A newcomer gets 100 pieces in each step. Of a world that is not open its state alone is read first (`WorldAsk.Kind.rights`), and its pieces only when whoever asked may come. What building costs is bounded whatever is built: `game.solidload` refuses more solid than `world_rules` allows, all together and in one place, also in a saved world that is opened; a change with much solid in it counts as several (`server.buildpace`); after a heavy change the next ones wait some steps (`InnerWorld.rests`); and all who stand in something new are tried at 108 places together before the rest of them stand at the entrance. The village stays the place where one belongs (`Person.home`), also when a match calls somebody away from a world.
**Saved** (`0009_worlds.sql`, `characters.worlds`): what is different since the last time, as whole steps, in one transaction, one after the other for each world: `saveMs` (3 s) after the first change, and at once when somebody leaves. While the database has not answered for 2 s nobody can build, so a crash costs 5 s at the most. Steps to undo are not saved. What guests did is, by piece and in the same transaction (`world_guest_work`), so the owner can undo it at any later time. Only the newest run of the server can write, so no two have the same world.

Keep the number of services small. A thing becomes a service when players in different areas must share it, not because
it has a name. AI, combat, loot and inventory rules belong to the area.

### When something fails

| Lost | What happens |
|---|---|
| Area node | Its areas restart elsewhere; players reload from `characters`. A match in progress is void: no rating change, no penalty, back to the front of the queue. A dungeon continues from its last finished boss |
| Gate | Clients get a new ticket from auth with their session and reconnect through another gate. The character waits in the match. **Not built:** today there is one gate. When everybody in a match is gone, it goes on for `waitMs` (30 s in an arena) and is then thrown away, or with 0 to its end |
| Service | Placed on another node, state from its last save; calls wait meanwhile |
| `characters` or the database | Play continues briefly on queued changes; everything that moves items or currency, and area changes, pause; then logins stop |
| Coordinator | Nothing visible: nodes keep their table. No new placement until the standby takes over |

## 3. Security

- The client sends intents, never results. `game` on the server decides.
- The password goes only to auth, over TLS. Logging in gives a **session** and a **ticket** ([audit 8](docs/audit/audit-8-connection.md), section 5).
  The session is a random value that auth stores as a hash and can revoke; it only buys tickets. A ticket is signed, names one gate, lasts 60 seconds and
  works once.
- Passwords are stored with Argon2id. Keys and secrets are files that one system user can read, never in the repository or a log.
- Connections are encrypted in development too.
- Only auth and gate have public addresses. Internal links authenticate each other.
- The gate limits rate and size per message type before anything is decoded.
- Movement is simulated from inputs, as section 2 describes, so there is no position to check. Hidden enemies are not sent to the client at all, and
  combat messages and sounds must not reveal them.
- Staff commands have their own messages and are never read from chat. Each names the role it needs.
- Mute, ban and ignore apply to the account. A report stores the chat lines from the server, not from the reporter. Required before strangers can type.
- Every staff command and every movement of currency or items is logged with who, what and when.

**What stands before login,** gone through and tried on 25 December 2026, with thousands of silent connections, garbage outside and inside TLS, and complete handshakes as fast as one computer can make them, against each server:

| | Login server | Game server |
|---|---|---|
| Connections at once | 1,000, the next is closed | 1,000, the next is told that it is full |
| From one address at once | 20, the next is closed | 20, the next is closed |
| New ones in one step | 8, the others wait in the system | 8, and 3 ms for all who have not said Hello, after everybody who is inside |
| Time for the first request | 5 s with the handshake, then 30 s of silence | 5 s to its ticket, then 10 s of silence |
| Size of one message | 64 KB for the frame, and a limit for each message | 512 bytes until the ticket is good |
| Tries | 20 logins a minute and 5 new accounts a day from one place, a wait after 5 wrong passwords, 5 tries for a code, 3 mails an hour, 200 requests waiting | Each message has a rate, and a ticket works once |

Both went on, with 1,024 open files too, since a line needs one. In a flood of about 3,000 new connections a second the slowest step of the game server was 142 ms, and 276 ms with the real game running on the same computer too, which was busy with much else. It was 2,194 ms before strangers had a share of their own. Each of the three is a single measurement of 25 December 2026, whose log was not kept.
The 20, the 8 and the 3 ms are ours (the user, 25 December 2026). With them somebody else came in throughout a flood from one computer. Whoever is closed because of the 20 counts for none of the 8, but no more than 256 are looked at in one step, ours too. While a flood lasts, others behind the same address are kept out with it.
**Missing, before anybody but invited friends gets in:** a limit for many computers together, and a rate for `resume` and `logout`, which cost little.

## 4. Prohibited patterns

| # | Prohibited | Instead |
|---|---|---|
| V1 | Waiting on the database, disk or network in a tick | Queue it; the answer is a later input |
| V2 | Two owners of an entity, character or service, even briefly | Check-out with an epoch |
| V3 | Writing character data from an area node | Send a delta to `characters` |
| V4 | Taking an item and giving it in separate transactions | One transaction with a unique id |
| V5 | Sending to everyone nearby without a budget | The priority queue |
| V6 | An id or address that reveals which node owns something | Ask the placement table |
| V7 | Network calls between things on one node | Direct calls; the service layer decides |
| V8 | A new process type for every feature | An area rule or a service |
| V9 | Assuming a message arrives exactly once | Ids, and remembered answers |
| V10 | One player cap for every area | A cap per area |
| V11 | `game` knowing it is distributed | `server` translates |
| V12 | Roles sharing a pointer, global or cache because they happen to be in one process | A declared call with message structs |
| V13 | `--all` on a public address | Auth and gate as their own processes |

## 5. Testing and operation

- **Headless clients** from the first networked build. They speak the real protocol and can crowd one spot.
- **Replay.** `game` is deterministic, so logging an area's inputs reproduces a bug or a disputed match exactly, in the same build on the same kind
  of processor. Between client and server, small floating-point differences are expected and covered by the correction tolerance.
- **Economy test.** Random sequences of item operations never change the totals, and sending a transaction twice changes nothing.
- **Bad network test.** Movement is judged with added delay, jitter and loss, never only on a local network.
- **Split test.** The same end-to-end tests run twice: once with `--all`, and once with every role in its own process
  on one machine. Both must pass with the same results. This is what exposes hidden shared state, so it runs on every change.
- **Fault tests.** Kill each role in the middle of a trade, an area change and a save. Nothing may duplicate or vanish.
- **Measure** tick time (median, 99th percentile, worst), bytes per player, queue lengths, save delay. Alarm on the worst tick.
- **Drain** before an update: no new players, finish matches, move the rest, stop.

## 6. Build order

1. `server --all`: one area, in-memory storage, two clients.
2. `store` and `characters` (built), with epochs, item transactions and the economy test, still in one process.
3. Many areas per node, and matches created on demand.
4. Interest grid, send budgets and headless clients. Find the crowd limit and write it down.
5. `cluster` links between processes, auth and gate as separate processes, and the split test. **Required before any public test.**
6. The rest of `cluster`: placement, area nodes and services on other machines, fault tests.

Step 6 is worth starting when one machine is measurably not enough. Steps 1 to 5 already fix the boundaries it needs.

## 7. Sources

1. David Ray, [Let's Talk About Servers!](https://web.archive.org/web/20141011055441/http://www.wildstar-online.com/en/news/lets-talk-about-servers), Carbine Studios, 12 April 2013 (archived).
2. [Megaservers are coming to WildStar!](https://web.archive.org/web/20140905001822/http://www.wildstar-online.com/en/news/megaservers-are-coming-to-wildstar), September 2014, and [It's Megaservers time!](https://web.archive.org/web/20141015043311/http://www.wildstar-online.com/en/news/2014-10-13-its-megaservers-time), October 2014 (archived).
3. Joe Rumsey, *Network Serialization and Routing in World of Warcraft*, GDC 2013: [overview](https://www.gdcvault.com/play/1017733/Network-Serialization-and-Routing-in), [slides](https://media.gdcvault.com/gdc2013/slides/822575Rumsey_Joe_Network_Serialization_and%20(1).pdf).
4. Tom Ellis, quoted in [PC Gamer](https://www.pcgamer.com/the-server-tech-that-saved-wow-10-years-ago-is-causing-problems-for-classics-season-of-discovery-dev-reveals-a-layer-is-actually-just-sharding-with-a-lot-of-sticky-tape/), 19 February 2024.
5. [Engineer's Workshop: Recreating the Ahn'Qiraj War Effort](https://worldofwarcraft.blizzard.com/en-us/news/23504702), Blizzard, 20 August 2020.
6. [US 10,086,279 B2](https://patents.google.com/patent/US10086279B2), *Cross-realm zones for interactive gameplay*. Analysis in dmangos `docs/research/SERVICES-RESEARCH.md`.
7. GDC Austin 2009 keynote, reported by [Kotaku](https://kotaku.com/the-numbers-of-warcraft-5362009).

### Grounded travel (ours)

CastSpell stays reliable. The player supplies a target for an anchored cast.
The server determines position, path, velocity and distance. A snapshot after command processing reports the newest request inspected, including
a refusal or reservation. Only the reliable answer resolves that request. A travel serial
belongs to the unit, increases on launch and survives reconnect. Clear the old request on
disconnect. Track both ends inside a snapshot gap, including a move stopped on its first step.
The owner alone receives the input boundary of a launch. A newly visible actor starts at its
current pose. There is no replay of a launch from before it appeared. See audit 8.

Directional casts carry one horizontal input taken at the press, independent of the
movement stream. The requested direction is a choice. The server cannot prove physical
key order. Validate its form, use the spell row and current authoritative body for all
movement and never inject this input into the steering queue. A guessed or skipped
walking input cannot substitute another direction. No landing or release association.

A movement serial can end in the same step that another starts. Announce both
transitions in order at the attained position. Only a start which actually
entered movement on this step has the preceding observer tick. A queued start
after movement has this tick on both connections. Owner step coverage and the
private request still belong to that start. A fresh spawn sees only its current pose.

### Forced movement (ours)

A confirmed displacement belongs to the victim. The owner needs no cast request.
Report the final Self, input, jump coverage and handled request reliably at each
forced boundary. Normal snapshots carry the same state. At a shared tick deliver
the old stop before the new start, after resolving commands and jump results.
Only currently known observers get public TravelPoint transitions. A new spawn
already gives the current pose. No source, vector or input crosses that boundary.
See [wire details](docs/audit/audit-8-connection.md#forced-movement).

## Secondary stock

Publish whole secondary points to the owner, reached quarters to others who
already know the unit. Changes in that recipient's value are urgent. Coalesce
within the step and use the reliable vitals path, including the first picture.
A return to the same live unit preserves stock, a new match starts with the row's `atStart`.
