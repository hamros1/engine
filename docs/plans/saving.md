# Plan C: saving (accounts, characters, looks, titles, missions, clans, seasons)

**One of four detailed plans behind [PLANS §27](../PLANS.md). Where they disagree, §27 decides. Nothing here is agreed until §27 is.**

23 December 2026. Planning only, nothing is built and nothing was run. Every name and number below is a **proposal and ours**, unless it says WoW.
Files are in `this repository at commit e16e33d`. CM = CMaNGOS Wrath, commit `fb08a5d`, read from the local copy. TC = TrinityCore, only as our audits 5 and 6 cite it: it is not on this machine now. PostgreSQL's documentation and the D package registry were read on the web on 23 December 2026.

**In short.** One module, `characters`, owns everything a player keeps. It changes its own memory only after the store has said "saved". Answers always come in a later step, also from memory,
so the change to PostgreSQL touches nobody else. Each reward carries a key that can be written only once. PostgreSQL's own C library is called on a thread of its own, through a small binding of ours.

## 1. What is there, and what is missing
| Subject | Today | Fault or gap |
|---|---|---|
| Account | `House.check` (`apps/server/.../house.d:121-132`) reads `NAME/CLASS`; the account is `stableHash(name)` (:129) | `core/hash.d:1` says "not for security", two names could get one number, and anybody can be anybody. Right only while it listens on 127.0.0.1 (:85) |
| Character | `Character {name, class_, level}` (`server/areamaker.d:14-19`), kept in a list of `House` (`house.d:75`) that only grows | No number of its own. Gone when the server stops |
| Asking for it | `characterOf` answers **at once** (`server/whereabouts.d:34`, used at :107, :194, :221) | A database cannot. `arrive` (:105) needs a state "being loaded" |
| Login | `Gate.greet` checks the ticket and says `Welcome` in one go (`gate.d:187-209`) | Good, keep: a signed ticket needs no database either. Loading comes after `Welcome`; the client already waits there and gets `Pong` |
| Coming back | `person.character == character` (`whereabouts.d:113`) compares every field | Once worn looks are in there, a new hat makes somebody "another character". Compare number and class |
| Matches played | `Person.played` (`whereabouts.d:29`, counted at :122 and :217) | Forgotten when they leave, so Akari greets old players as newcomers |
| Result of a match | `Score` (`score.d:27-48`) knows the winner | Nobody takes it out of the area. It ends as a message to the client |
| Number of an area | `last` begins at 0 at each start (`areamaker.d:37, 79`) | **Not unique after a restart.** Used as the key of a reward, match 5 of today would collide with match 5 of yesterday, and a player would silently get nothing |
| Stopping | `main.d:56-60` goes on for 0.2 s after the signal | Too short to finish saving |
| `store` | A row in ARCHITECTURE (layer 2, may import `core` and `platform`) and the text in SERVER.md, "Durable state" | No code. `libpq` and PostgreSQL are not installed here |
| Threads | `checkdeps` allows `core.thread` only in `platform` (`tools/checkdeps/.../check.d:34-38`) | `platform` has no general worker thread. One is needed |

**What the emulators do, and their faults.**

| Fault | Where | Ours |
|---|---|---|
| Memory changes first, the save comes later and nobody looks whether it worked. The writer thread drops the result of each transaction | CM `shared/Database/SqlDelayThread.cpp:73-90`; "commit" returns true when it is only queued, `Database.cpp:402-414` | Memory changes when the answer says "saved" |
| A quest's reward changes memory (item at `Entities/Player.cpp:14733-14748`, "rewarded" at :14847) and nothing is saved there. Saving the quests says "we don't need transactions here" (:19008) | CM. TC: the reward mail is saved before the "done", so a crash gives it twice (audit 5 §20e) | Reward, "done" and receipt in one transaction |
| Founding a guild: the guild is one transaction, its ranks and its **leader** come after it, one by one. A crash between leaves a guild without a leader, and code at the next start repairs it. A new leader is two writes as well | CM `Guilds/Guild.cpp:144-155, 307-330, 492-502` | One transaction, and the database refuses a clan with two leaders |
| Guild numbers start again at "highest + 1", so a deleted guild's number is used again. Founding therefore first deletes old members of that number | CM `Globals/ObjectMgr.cpp:7615-7618`, `Guild.cpp:145-146` | The database gives numbers, never twice. A closed clan stays as a row |
| Names are checked in a list in memory. The name of a character is an ordinary index and that of a guild none | CM `sql/base/characters.sql:1081, 1368-1382` | A unique index decides |
| The five numbers of an emblem are stored as the client sent them | CM `Guilds/GuildHandler.cpp:738, 772` | Each must be a row |
| A member whose class is unknown is **deleted** at loading | CM `Guild.cpp:463-477` | Unknown rows are left alone and reported |
| Adding somebody who is offline asks the database and waits, in the world's thread | CM `Guild.cpp:182, 202` | Never |

**WoW's rules that we keep:** a guild's name has at most 24 letters and spaces (WC `Game/ValidateName.cpp:622-634`), a character's 2 to 12 letters; the emblem is five choices (emblem, its colour, border, its colour,
background); a title is a number that everybody near you is told, and the client puts the words around the name (WC `Object/ObjectClient/Unit_C.cpp:12074-12100`).

## 2. The design
### Who does what
```
area (match, mission) ── "this ended so" ──► whereabouts ──► characters ──► Records ──► store ──► PostgreSQL
                                                 ▲              │            (memory first)   own thread
                                                 └── answers, in a later step ◄─┘
```

| Part | Owns | Knows nothing of |
|---|---|---|
| `server.characters` (new folder in `server`) | The rules: who owns, may wear, may lead. Memory of everybody online and their clans. The only one that writes | Connections, SQL |
| `Records` (an interface in it) | Takes a **change** or a **question**, gives answers later | Rules |
| `server.characters.memory` | `Records` in memory. For the first steps and for tests | |
| `server.characters.tables` | `Records` as SQL: each change is one transaction | |
| `store` | A connection, statements with parameters, transactions, errors sorted into kinds, steps of the schema. Its thread | What a clan is |
| `platform.worker` | One thread with a queue in and a queue out | |

`Records` has two calls: `void ask(Request)` and `bool next(out Answer)`. **Neither ever waits.** Both kinds of `Records` answer at the earliest in the next step. That is the whole trick: if memory answered at once,
somebody would come to rely on it.

### One change, from beginning to end
1. A wish comes from a client, or an end from an area. `characters` checks the rule in its memory.
2. It gives the change a number and hands it to `Records`. Its memory is **not** changed. That account or clan now has a change under way, and a second wish for it is answered "busy". Results of matches and missions are never refused: they queue.
3. The transaction: *still the only server?* → *receipt* → the rows → commit.
4. The answer arrives in a later step. Now memory changes, and only now the players are told.

### Exactly once
- **A run number.** At each start the server adds one to `server_runs` and gets a number that no other start has. (run, area) then names one match or mission for ever.
- **The receipt.** The first row of every change goes into `receipts`, whose key is (run, number of the change). For the end of a match or mission, which is one change for everybody in it, there is a second unique key: (run, area).
  If the row exists, nothing else is written and the answer is "done already", which counts as success.
- **Why it is needed:** if the line breaks during a commit, one cannot know whether it happened. PostgreSQL's documentation says to trust only the received answer. We send the same change again, and the receipt decides.
- **The area says how it ended, never what one gets.** `characters` looks up the rewards in the rows of the mission.

| The server dies | What the player has |
|---|---|
| During the mission | Nothing happened. The mission is still taken, and can be done again at once |
| After the end, before the commit | The same. They were not yet told that they got anything |
| After the commit, before the message | The look. It is in the wardrobe at the next login |

A look that is already owned is not given twice (key: account and look). The mission still counts as done once more.

### One server at a time
The server holds a lock of PostgreSQL for as long as its connection lives (`pg_try_advisory_lock`), and every transaction checks that its run is still the newest. A second server started by mistake says so and stops. A server that
hung and wakes up is refused. After a broken line it must take the lock again before it writes. SERVER.md wants an epoch for each character: that is needed when areas run in other processes, and can then be counted in memory of `characters` below the run number, without writing it at each change of area.

### When the database is slow or gone
`characters` looks only at the age of its oldest open request, with the clock that it is given.

| State | From | What goes on | What stops |
|---|---|---|---|
| well | | Everything | |
| slow | 2 s | Fights, walking, talking, going between areas (all from memory) | Nothing. A line in the log, and an alarm above 1,000 open changes. None is ever dropped |
| away | 10 s | The same. Ends of matches and missions queue, and the player reads "Your reward is on its way" | New missions, new matches, changes of clan and looks, logins of people who are not in memory. They get `Goodbye` `noStorage`, the first ones after 5 s and then at once |

The thread connects again after 0.25 s, doubling to 5 s, and sends the open changes again in their order. **What can be lost:** if the database is away *and* the server dies, the ends that were waiting. Nobody was told that they had
them, and no new mission could begin after 10 s. A second journal on our own disk would save these few too, but it is a second truth to keep right. Not now.
**A change that the database refuses for a reason we did not foresee** is a fault of ours. It is written to the log in full, answered "failed", and does not block those behind it. A name that is taken is no fault: "name taken".
**Stopping:** no new players, then step until nothing is open, 30 s at most, then the log says what is not known to be saved.

### Accounts and logging in
1. **Now (steps 1 to 9):** the ticket stays `NAME/CLASS`, and the server stays on 127.0.0.1. But the *number* of the account comes from `characters`, by name, instead of from a hash. The class in the ticket becomes "the class I play now".
2. **Then (step 10): audit 8 §5 as it stands,** and it needs no change: e-mail and password only to `auth` over TLS, Argon2id, a session that can be revoked, a signed ticket that lasts 60 s and works once. `auth` is a process of its own.
   Its tables are in a schema of their own, which the role of the game server cannot read. The ticket carries the account's number, so nothing behind the gate changes. One hash takes 36 ms (audit 8), more than two steps, so it never runs in a process that steps areas.
3. Class and name then leave the ticket: after `Welcome` the client is told its characters and says which it plays.

### Characters, looks, titles
- **An account owns, a character wears.** `worn_looks` points at `owned_looks` in the database, so nobody can wear what they do not own, even if our code is wrong.
- **`game` never hears of it.** Looks, title and crest go from `characters` through the seat of the area into `SpawnUnit`, and a change into one message.
- **Class is a choice, not an identity,** because one may change it during a match (DESIGN.md, "Decided"). It is a column that says what was played last.
- **Rows that vanish:** a number of a look, title or mission is never used again. If a saved number has no row, the server keeps it, does not send it, and says so once in the log.

### Missions
Saved: which mission is taken, how often it was done, and how (went home, done, went on for more). **Not saved:** how far one is on the road. That belongs to the area and dies with it. Failing writes nothing.
The same end carries the black book and the scroll exam: another mission, other rows. One transaction covers the whole party.

### Clans
- **Ranks are rows** with rights (invite, remove, change ranks, crest). WoW has 5 to 10 ranks that players name themselves. Suggested here: three fixed ones. More are more rows.
- **There is always exactly one leader.** The database refuses a second. Whoever leads must hand over or close the clan before leaving. If the leader has not been there for 60 days, an officer may take over: later, not in the first version.
- **An invitation lives in memory** for 60 s. Losing it in a crash costs nothing.
- **Closing** marks the clan as closed and removes its members. The row, its points and its name stay, so nobody can pose as an old clan.
- **Crest:** five numbers, each checked against rows. No pictures from players, so nothing has to be moderated but the name.
- **Loading:** a clan is read when its first member comes and forgotten when the last one leaves. Who is online is known from memory and never saved. **Rude names:** a list of refused words on the server before strangers play, and staff can rename. Not in the first version.

### Rivalry and season points
- **What counts:** a match against people in which one whole side is of one clan and the other whole side of another. No computer players. With today's 1 against 1 that already works.
- **Points:** 1 for the winner's clan, 0 for the loser's, nothing for a draw or a match that was broken off. Never a price for losing, so nobody avoids a fight.
- **Against trading wins:** only the first 5 wins against the same clan on the same day count. More still count as played. **A rival** is simply the clan one has fought most this season. It is counted from the saved matches and needs no table and no button.
- **A season** is a row with a first and a last day. After it the points stand still. What the winners get is a title or a look, given like every other reward.
- **A village** later: one column at the clan or character, and the same points added up. Nothing of it is built now.

### How D talks to PostgreSQL
| Choice | For | Against |
|---|---|---|
| **PostgreSQL's own C library (libpq), with a small binding of ours, on its own thread. Recommended** | Kept by PostgreSQL itself, with TLS, every login method and local sockets. We do the same with OpenSSL already (`net/tls.d`). About 20 functions, a few hundred lines (a guess) | The binding is ours to write and test. The library must be installed |
| [dpq2](https://code.dlang.org/packages/dpq2) 1.3.2 (October 2026), a D layer over the same library | 98,000 downloads, still kept up, can work without waiting | Brings three more packages, among them [derelict-pq](https://code.dlang.org/packages/derelict-pq), last released in March 2022. We have no package from outside today, and `check.sh` builds with the registry switched off |
| [postgresql-native](https://code.dlang.org/packages/postgresql-native) 0.8.1 (4 December 2026), all in D | No C library | "The API may still change before 1.0", no local sockets, brings vibe-core and its own cryptography |
| [jape](https://code.dlang.org/packages/jape) 0.3.0 (23 December 2026) | Thin | 179 downloads, one author, limits listed by itself |

**Why a thread and not the library's non-blocking mode:** libpq [can do it](https://www.postgresql.org/docs/current/libpq-async.html), but looking up a host name can still block, and the cryptography of a login and the reading of large answers would run inside the loop of
the simulation. On a thread of its own the worst case cannot reach a step. One connection belongs to one thread, which is what [libpq asks for](https://www.postgresql.org/docs/16/libpq-threading.html). One connection is also enough: it keeps the order, so whoever loads
after a save sees the save. A match is a few changes in several minutes.

- **Version:** 16 is what this machine's own package source offers (16.16), and it is [supported until 9 November 2028](https://www.postgresql.org/support/versioning/). 19 came out a month ago. Use 16 for now, only SQL that 16 knows, and choose again before strangers play.
- **Login to it without a password:** over the local socket PostgreSQL asks the system who is calling (["peer"](https://www.postgresql.org/docs/current/auth-peer.html)). Nothing secret has to be kept. From another machine later: TLS with `verify-full`.
- **Limits** set by each connection: a statement 5 s, a lock 2 s, an open transaction 10 s. Commits wait for the disk (`synchronous_commit` stays on): with it off, the last commits [can be lost](https://www.postgresql.org/docs/current/wal-async-commit.html) after we said "saved". **Values are always parameters,** never pasted into the text of a statement.

### Changing the tables later
Numbered files in `server/schema`, such as `0001_first.sql`, are built into the server. At its start, under the lock, it runs those that are missing, each in one transaction together with its line in `schema_steps` (number, checksum, when).
So a failed step leaves nothing half done. A file that has been used is never edited: the checksum tells. A database that is newer than the program makes the program stop with a clear line.

- **Add first, take away one release later.** Then yesterday's program still runs if today's is bad. A new column with a fixed default does not rewrite the table ([ALTER TABLE](https://www.postgresql.org/docs/current/sql-altertable.html)). **No step deletes what players own** without a page to the user.
- **A backup is made before the steps of a real server,** and the steps are tried on a copy of it first.

### Backups
| When | What |
|---|---|
| While only we play | `pg_dump` once a day and before each schema step, 14 kept. It [does not stop play](https://www.postgresql.org/docs/current/backup-dump.html), but contains no roles: those are in a file of ours |
| Before strangers play | [Continuous archiving](https://www.postgresql.org/docs/current/continuous-archiving.html): a full copy each night and the log in between, sent to another machine at least every minute. At most about a minute is lost if the machine burns, and one can go back to a chosen moment. Encrypted, kept 30 days, since e-mail addresses are in it |
| Every month | **Restore it** on an empty machine, start the server on it and count accounts, looks and receipts. A backup that was never restored is a hope |

## 3. Tables, rows, messages: every new name (all proposals)
**In PostgreSQL**

| Table | Columns | The database itself makes sure |
|---|---|---|
| `server_runs`, `schema_steps` | run, started_at; number, checksum, applied_at | Numbers never repeat |
| `players` | account, created_at, development_name (until step 10) | One account for a name |
| `characters` | id, account, name, name_key (small letters), class, title, matches_played, created_at, last_seen_at | `name_key` is unique. The title is one that is owned |
| `owned_looks`, `owned_titles` | account, look or title, run, number | Each once for an account |
| `worn_looks` | character, account, slot, look | One for each slot, and only an owned one |
| `mission_progress` | character, mission, taken, times_done, best_end, first_done_at | (character, mission) once |
| `receipts` | run, number, kind, area, at | (run, number) once; (run, area) once |
| `matches`, `match_players` | run, area, mode, map, ended_at, winning_side; run, area, character, side, class, clan | (run, area) once, and each player once in it |
| `clans` | id, name, name_key, five numbers of the crest, founded_at, closed_at | `name_key` is unique |
| `clan_members` | character, clan, rank, joined_at | One clan for each character, one leader for each clan |
| `clan_log` | clan, at, kind, who, whom | |
| `season_points` | season, clan, against, run, area, points | (clan, run, area) once |
| schema `auth` | As in audit 8 §5.4 | The game's role may not read it |

**Rows in `data`**

| Table | Columns | Note |
|---|---|---|
| `looks`, `titles` | id, slot; id, a text with a place for the name | The picture is D's, by the same id. First row: the paper lantern, slot `belt` |
| `mission_rewards` | mission, end, look or title | Read here, but the table is B's |
| `clan_ranks`, `seasons` | id, name, rights; id, name, first day, last day | Three ranks |
| `crest_parts`, `crest_colours` | id, kind | The shapes are D's |
| `saving` (tuning) | slowMs 2000, awayMs 10000, mostOpen 1000, stopMs 30000, inviteMs 60000, winsPerClanAndDay 5 | One row |

**Messages** (all reliable; numbers are given when the four plans are joined)

| Message | Direction | Fields |
|---|---|---|
| `Wardrobe` | to client | looks[], titles[]: everything owned. At login and after each reward |
| `WearLook`, `ChooseTitle` | to server | request, slot and look; request and title. 0 takes it off |
| `UnitLooks` | to client | tick, unit, looks[] (at most 8), title, clan name, crest. For somebody who changed. `SpawnUnit` gets the same five fields |
| `Rewarded` | to client | mission, looks[], title. Only after the commit |
| `MissionBook` | to client | (mission, taken, times done, best end)[] |
| `FoundClan`, `SetCrest`, `ClanMember`, `LeaveClan` | to server | request, name; request, five numbers; request, what (invite, remove, rank, hand over), name, rank; request, whether to close it |
| `ClanInvite`, `AnswerInvite` | to client; to server | clan name, crest, who; yes or no |
| `ClanPage` | to client | name, crest, own rank, points, members[] (name, rank, class, online), at most 100. The whole page at each change |
| `SaveAnswer` | to client | request, result (done, busy, nameTaken, badName, notAllowed, full, away, failed) |
| `StorageState` | to client | well or away |
| `GoodbyeReason.noStorage` | to client | The next free number, 7 |
| Step 10: `Characters`, `CreateCharacter`, `PlayCharacter` | | After `Welcome`, before any area. The messages to `auth` are in audit 8 §5 |

Members are named by name, never by a number of the account. **No new option on the command line.** Two new files of settings: the address of the database in `local/server/database.txt`, and one for tests in `local/test-database.txt`.

## 4. The steps
| # | Build | Test, and done when |
|---|---|---|
| 1 | `characters` with `Records` in memory. Account numbers from it, run and area number together, the state "being loaded" in `Whereabouts` | All tests of `server/test` pass with answers that come 1, 30 and 300 steps late. Two logins of one account while it loads end with one unit |
| 2 | `looks`, `titles`: owned and worn. `SpawnUnit` and `UnitLooks` carry them | Wearing what is not owned is refused. A second client sees the lantern. A change of look and a lost connection give the same unit back |
| 3 | The end of a mission: receipt, reward, "done" | **What B's cart mission needs.** The same end sent twice gives one look and one count. The end of another run with the same area number gives a second count |
| 4 | The end of a match: result, players, `matches_played` | Akari knows an old player again. A match that is broken off writes no winner |
| 5 | `platform.worker`, `store` with the binding, the schema steps | On an empty database all steps run, and run again without effect. A step that is broken on purpose leaves nothing behind |
| 6 | `Records` as SQL. The states slow and away. Stopping cleanly | The tests below pass on both kinds. Memory is no longer used by `apps/server` |
| 7 | Backup by a timer, and restoring | A restored copy starts, and has the same number of looks and receipts |
| 8 | Clans: found, invite, ranks, hand over, leave, close, crest | Ten thousand random wishes from 20 characters: always one leader for each open clan, nobody in two, and the store and memory say the same |
| 9 | Season points and the rival | Worked out by hand: 7 wins against one clan in a day are 5 points, and an 8th after midnight makes 6. A draw gives none. A match against the computer gives none |
| 10 | `auth` as its own process, signed tickets, choosing a character | The tests in audit 8 §9. Only then may the server listen to others |

Steps 1 to 3 come before the first mission. 5 to 7 can come right after it. 8 and 9 do not need 5 to 7, and may change places with them.

### Testing without a database
- **One set of tests for `Records`,** written once and run on both kinds. In memory always, on PostgreSQL only where one is named in `local/test-database.txt`. Otherwise it prints SKIPPED, like the tests with WoW's files. It makes a database of its own and never touches another.
- **A bad `Records`** wraps the one in memory and follows a seed: answers late, loses the answer although it was saved, loses the change, answers twice, is away for a minute.
- **Killing:** throw `characters` and all areas away at each point of a change, keep what was committed, and begin again. Count looks, times done and points. On PostgreSQL the same by cutting the connection between any two statements, and by killing the server process. With a store that never answers, no step may take longer than with one that does.

## 5. Dangers
1. **The two kinds of `Records` drift apart.** Against it: the shared tests, and memory is only for tests after step 6.
2. **Somebody asks for an answer at once "just here".** `Records` has no call that could.
3. **"On its way" is annoying** if the database is often slow. Measure how long a commit takes on the real machine; I expect milliseconds, but have not measured it.
4. **The garbage collector stops all threads,** also because of rubbish that the store's thread makes. Look at the longest step again after step 6.
5. **Restoring a backup takes things from players** that they have already seen. Decide when it happens.
6. **Deleting an account** on request: name and e-mail go, numbers stay, so that others keep their matches. The rules of privacy law have not been read (STATUS.md says so too).
7. **The documents:** the binding needs no change to `tools`. `store` is already a row in ARCHITECTURE. SERVER.md needs three small changes: the run number, "memory changes after the commit" also for ranks and looks, and one lock instead of an epoch for each character for now.

## 6. Questions for the user
1. **One character for each account to begin with?** You can change class anyway, so a second one would only be a second name. *Suggestion: yes, one. The tables allow more later.* Mission progress then follows you whatever class you play.
2. **Do titles belong to the account, like looks?** In WoW they belong to the character. *Suggestion: to the account.*
3. **What does it take to found a clan?** WoW asks for nine signatures and some silver. *Suggestion: nothing, one person may, as long as we are few. At most 100 members, three fixed ranks: leader, officer, member.*
4. **Season points:** 1 for each win of a whole side of one clan against a whole side of another, at most 5 a day against the same clan, and a season of three months. *Suggestion: yes. The reward for a season is decided later.*
5. **May I have PostgreSQL 16 and its library installed on this machine when step 5 comes** (`postgresql`, `libpq-dev`)? From step 6 on the server then always needs it, so that there is only one way to run it. Studio alone does not. *Suggestion: yes.*

The questions about e-mail, password and mail in audit 8 §10 can wait until step 10.

## 7. What this plan assumes of the others
- **A:** an area tells once how it ended, with its number and who was there. Travel uses the character from memory and never waits. A mission that breaks off because the server stops is no failure.
- **B:** a mission's end is one of a few named ones, and `mission_rewards` says what each gives. A condition of a talk may ask "taken", "done how often" and "matches played", which `characters` answers from memory.
- **D:** the client shows a reward only after `Rewarded`, can wait for `SaveAnswer`, and shows a base body for a look it does not know. Shapes of looks and crests are D's rows, with my numbers.
