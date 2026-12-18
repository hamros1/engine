# Roadmap and handover

For whoever continues this work, a person or any coding agent. [STATUS.md](STATUS.md) says where the work stands; this file says in which order it goes on,
when a step is finished, and what must not happen on the way. It does not repeat the rules of [CLAUDE.md](../CLAUDE.md), which are binding for every agent.

## 1. Starting as a new agent

Give it this, and one step from section 4:

> Read CLAUDE.md, docs/STATUS.md and docs/ROADMAP.md, then the documents they name for this step. Do only step N of the roadmap. Before any code, tell me in a few
> sentences what WoW does here and where you read it, which document owns the subject, which files you will change, and how you will prove that it works.
> Wait for my answer. Work on a branch of its own. Do not merge or push.

Then check, before it writes code:

1. Its answer names real files and functions of the client or the emulators. An answer from memory is how drift begins.
2. `tools/check.sh` ends with "all checks passed" on the untouched branch.
3. It can say what is *not* done. STATUS.md lists that for each part.

## 2. What the user has decided

Only the user changes these. The whole list is under "Open decisions" in STATUS.md and in section 5 of [GAMEPLAY-AUDIT.md](GAMEPLAY-AUDIT.md).

- WoW 3.3.5a's model, rules, numbers and names first. Our own game comes later, by changing rows.
- PvP first: arenas, then battlegrounds, with creatures in them. One population.
- A neutral look. No generated art, no placeholder people made of boxes, no spell glow until the fight is fun.
- Nothing from the earlier engine or from dmangos.
- Our changes to WoW: own casts and instant attacks show at the key press, and a press up to 400 ms early is kept (`data/tuning`).
- Encrypted TCP, not QUIC. PostgreSQL. WoW's widget model, not its interface files.

## 3. Where things are

| What | Where |
|---|---|
| The main line | Branch `main` in `~/engine`. **Nothing has been pushed; there is no remote and so no backup outside this computer** |
| Login and the server program | Branch `gate` in `~/engine-gate`. It contains `net` as of f69e793 |
| Connections | Branch `net`, in Codex's own working folder (`git worktree list` shows it). Three faults are being repaired, see step 1 |
| `protocol` | Already in `main`; the branch and `~/engine-protocol` are left over |
| The client's source to read | `~/wow-dev/WoW/Source` and `~/wow-dev/Engine/Source`. It says itself that about 90% is ported, so check doubtful places against the data |
| The emulators and the scripts that read WoW's files | `~/engine-research`, outside the repository. To read, never to copy from |
| WoW's own files | The folder named in `local/wow.txt`, which git ignores. Each working folder needs its own copy of that file |

Start each step from a fresh branch and a working folder of its own (`git worktree add`). Two agents never work in the same folder or on the same module.

## 4. The steps

In this order. A step is finished when its proof holds, `tools/check.sh` passes and STATUS.md is true again, not when the code exists.

| # | Step | Read first | Finished when |
|---|---|---|---|
| 1 | **Finish `net` and merge it with `gate` into `main`.** Repair: (a) a message sent just before closing is lost over TLS; (b) each small message leaves as its own TCP segment; (c) what is sent leaves only at the next read. Then let `Gate.flush` use the new call instead of reading | audit 8 §4.7, §6.4; audit 14 | A test over real TLS gets the last message before a close; 1000 small messages take about as many segments as steps, not messages; `server --all` still ends with `Goodbye` |
| 2 | **The client's picture of the world from messages.** Units, auras, casts, health and cooldowns as the server told them, in `client`, which may not import `platform` | audit 8 §4.4-4.6, audit 14, ARCHITECTURE 3 | A whole fight played through `memoryPair` gives the same picture as the rules, except for what the player may not know |
| 3 | **The fight on screen, through the server.** Draw the studio's fight from step 2. The cast bar starts at the press and is taken back when refused. The client rounds its facing as the message does before it predicts | audit 11, audit 14, audit 8 §4.6 | Two windows on one computer fight each other. With 100 ms delay and 2% loss simulated, the own character does not jerk, and a refused cast leaves no trace |
| 4 | **Stop: is it fun?** People play rounds by hand. Repair what they complain about: feel, sound, readability, missing abilities (Blink, trinket, Water Elemental) | audit 11 §7, the end of LOOK.md | The user says so. No agent decides this |
| 5 | **The second half of the interface:** mouse on frames, buttons and plates, tooltips, key bindings, settings, text input | audit 10, audit 6 §14-21 | Every key can be changed, and a player needs no manual to find their abilities |
| 6 | **Storage.** Research first (schema, migrations, pooling, backups) into `docs/audit/audit-15-storage.md`, then `store` and `characters` | SERVER.md §2, §4, §5 | The process is killed in the middle of a save, and nothing is doubled or lost |
| 7 | **Accounts:** `auth` with passwords, sessions and signed tickets instead of `NAME/CLASS` | audit 8 §5 | The tests for tickets at the end of audit 8 pass. **Until then the server listens only on 127.0.0.1** |
| 8 | **Arena for real players:** many matches, Nagrand Arena on the server, groups, queue, rating, chat, report. 2v2, 3v3, 5v5 | audit 6 §1-10, 13 | Ten people play an evening without help |
| 9 | **The first battleground**, from rows in `match_objectives`; then a flag mode as more rows | audit 6 §9 | The second mode needs no new code for what the first already had |
| 10 | **Creatures in battlegrounds**, as in Alterac Valley | audit 4, audit 6 §9 | A guard, a captain and a general are rows |

Later steps are in GAMEPLAY-AUDIT.md, section 4. Before strangers play, SERVER.md §6 step 5 (separate processes) and the subjects marked *No* in STATUS.md, such as
privacy and patching, must be done.

**Can be done beside the steps**, since nothing else touches it: the research for step 6; shadows in `render`; a Windows build of `core` and `game`; cooked files in
`assets` and `cook`.

## 5. How drift looks

Stop the agent and ask when you see one of these in a change:

- The name of a spell, class or map, or a number without a source, in D code outside a `test` folder.
- `if` for one spell, one side or the player. Or a rule that works only for two units.
- A document changed afterwards to fit the code, without saying so; or code that contradicts a document, with a promise to change it later.
- A change to `tools/checkdeps`, a removed test or a changed expected number to make the checks pass. A number in a test changes only with a new calculation by hand.
- "WoW does it like this" without a file and function. Or only an emulator as the source, where WoW's tables could be asked.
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

## 7. Ending a piece of work

1. `tools/check.sh`, and the program itself run once.
2. STATUS.md: what is done, what is missing, what nobody has tried. This file: cross out the step, or correct it.
3. Show the user the result and the open questions. Commit, merge and push only when they say so.
