# Roadmap

What comes next, in which order, and when it is finished. [STATUS.md](STATUS.md) says what works today, [PLAYING.md](PLAYING.md) how to play it, [IDEAS.md](IDEAS.md) keeps ideas for later,
[DESIGN.md](DESIGN.md) says what the user has decided. The rules in [CLAUDE.md](../CLAUDE.md) are binding.

## Continue here

**The user's rules for what is built now:** never weaken a spec as the first answer, give the others new powers; every class overpowered in its own way; every class needs abilities that are heavy and obvious; few buttons, a setup and then a burst; whatever is borrowed has a direct version of itself in anime.

### 1. The user plays, and says yes or no

All of it is in `main` since 25 December 2026, and little of it is judged. In this order, since the first are the greatest risk:

| Play | Ask |
|---|---|
| **Any fight,** first of all: the clearer screen, the shorter jump and Dash in the air ([§66](PLANS.md#66-page-movement-that-forgives-and-flows-agreed-on-25-december-2026)), the camera out to 50 yards ([§69](PLANS.md#69-page-the-camera-goes-out-to-50-yards-agreed-on-25-december-2026)) | Do you see what happens, and where everybody is? Do you know at once why a button lights up? Do jumps do what your fingers meant? Can ranged specs still be caught? |
| **The machine's melee** ([§64](PLANS.md#64-the-machine-moves-as-a-machine-a-trial-agreed-on-24-december-2026)), and anybody who is hit by it | Does it feel heavy or slow? If slow, `weightMs` goes to 0 first. Can you still see what the opponent does while they are hit? |
| **Burst windows** ([§47](PLANS.md#47-burst-windows-on-a-long-cooldown-and-less-waiting-agreed-on-24-december-2026), [§48](PLANS.md#48-page-hundred-cuts-and-a-chain-that-works-close-by-agreed-on-24-december-2026)) | Do you hold your burst until the enemy's way out is gone? Does whoever opens first always win? Do ten lines feel worth reaching, or is it mashing? |
| **The main button when it is empty** ([§49](PLANS.md#49-the-main-button-never-goes-dead-agreed-on-24-december-2026)): press 1 until its uses are gone, and go on | Do you feel which is the light one and which the heavy? Does the machine overheat without your wanting it? |
| **A round with each spec,** first those never played: curse user and psychic ([§32](PLANS.md#32-page-the-curse-user-you-are-already-dead-and-dont-move-agreed-on-23-december-2026), [§35](PLANS.md#35-page-what-lights-a-button-up-for-the-curse-user-and-the-psychic-agreed-on-23-december-2026), [§37](PLANS.md#37-page-awakening-vows-sworn-in-calm-and-heavier-pictures-agreed-on-23-december-2026)) | Which button feels big, and which did you not use? Do you wait for an opening? Does whoever awakens first win the round? Is a duel too short now? |
| **The entrance and the bodies** ([§44](PLANS.md#44-bodies-for-everybody-built-on-the-night-of-24-december-2026-while-the-user-was-away)): a class is chosen by its body there | Yes or no to each body. Is anybody too close to somebody you know? |
| **N: talents, nature and spirits in one window,** with the vow among the spirits ([§54](PLANS.md#54-page-spirits-vows-and-awakening-items-agreed-on-24-december-2026), [§55](PLANS.md#55-page-natures-agreed-on-24-december-2026)) | Did you understand all of it without help? Do you change your vow, your nature? |
| **A technique,** N, the last row of the talents ([§43](PLANS.md#43-one-technique-of-your-own-for-six-specs-agreed-and-built-on-24-december-2026)) | Do you change it? Did you see which one the enemy had? |
| **A healer in two against two** ([§33](PLANS.md#33-page-three-healers-worth-playing-agreed-on-23-december-2026)) | Do you live when somebody jumps on you? Can you say why somebody was saved? |
| **Tomoshibi, then The oil cart** ([§40](PLANS.md#40-page-the-old-road-and-the-oil-cart-written-and-built-on-the-night-of-24-december-2026-while-the-user-was-away)) | Did you always know what to do, also from the flame alone? Do the windows leave enough free? Does the village look made by hand? Would you go again? |
| **Narai's three forms** alone and with a friend ([§56](PLANS.md#56-page-the-three-forms-of-narai-agreed-on-24-december-2026), [§57](PLANS.md#57-page-what-one-takes-home-from-narais-forms-agreed-on-24-december-2026)), and the items and looks that they give ([§53](PLANS.md#53-page-items-bags-the-character-window-looks-and-equipment-sets-agreed-on-24-december-2026)) | Do you see at once whom he is after? Is he hard enough? Do you want what he gives? |
| **Six against six, a party into a match, a duel where you stand** ([§52](PLANS.md#52-page-the-control-point-6-against-6-agreed-on-24-december-2026), [§39](PLANS.md#39-page-parties-and-matches-together-with-friends-written-and-built-on-the-night-of-24-december-2026-while-the-user-was-away), [§59](PLANS.md#59-page-duels-where-you-stand-with-a-flag-asked-for-by-the-user-on-24-december-2026)) | Does the point make you fight there? Do you lose yourself less often, now that nobody is thrown twice in a row ([§72](PLANS.md#72-less-control-nobody-is-thrown-twice-in-a-row-and-a-setup-catches-one-agreed-on-25-december-2026))? Is it clear how to invite? Is it fun to watch? |
| **Four long controls** ([§62](PLANS.md#62-four-long-controls-approved-by-the-user-on-24-december-2026)) and **levels** ([§70](PLANS.md#70-page-experience-and-levels-step-1-agreed-on-24-december-2026)) | Does a control set up the great blow, or only stop the fight? Does a level feel like something? |
| **Chat** ([§38](PLANS.md#38-page-chat-friends-and-ignoring-written-and-built-on-the-night-of-24-december-2026-while-the-user-was-away)) | Can you read it while you fight? Should the enemy hear what you say in a match? |

**The living weapon,** melee against caster, was the first of these and never got its answer in full: two people for 15 minutes, by hand and with 100 ms delay. If it is shallow, change the abilities and not the amount of effects.

- Does either have to change their habit? Real or fake Beam, spend or save Lash. If not, it is too shallow.
- Pin, then the fast Beam: Lash can answer on exactly one step after the stun, and Break Free every 40 s is the real answer. If that is not enough, Pin should use up the bonus.
- Can a viewer name the attack without the interface? Beam and Open Core wind up alike, and so do Lash and Infest.

### 2. Waiting for an answer

- **Logout** goes at once, where WoW waits 20 s ([§42](PLANS.md#42-page-the-training-ground-and-duels-that-others-watch-written-and-built-on-the-night-of-24-december-2026-while-the-user-was-away)).
- **Experience:** does a match against nobody but computers give as much as others (`computerPercent`, now 100)? Is being there for half of a match enough to be paid?
- **Names of spirits as rewards,** which were chosen while building ([§57](PLANS.md#57-page-what-one-takes-home-from-narais-forms-agreed-on-24-december-2026)).
- **Golden vows on missions:** a vow must first be earned there, so whoever has none cannot win gold.
- **Stone Prison on the control point:** does whoever sits in it still hold the point?
- **Roofs of the village:** the longer jump reaches them. May one stand there ([§66](PLANS.md#66-page-movement-that-forgives-and-flows-agreed-on-25-december-2026))?
- Count wrong passwords for an e-mail and a connection together?
- **Two on the old road** now meet the weaker robbers that one meets alone, so that the first evening is not lost there. Is it too easy?
- **Steps and rims:** whoever is slowed now walks up what everybody walks up, and a step up is drawn over a few pictures at the pace of WoW's client ([audit](audit/movement-foundation.md#stepping-up)). Going down still leaps. Does it feel right on the verandas?
- **When the line is poor:** may your screen not show a second Dash until the first has its answer, and may the server say when a stun will end, so that you are free on the right moment? And may Dash begin on the server on the same step as on your screen, as a trial? Others would then see it 0.05 to 0.1 s later.
- **17 strikes** bend less than you agreed to on 22 December, since hands went into the floor ([LOOK](../LOOK.md)). Are they still heavy enough?
- What was chosen in the user's absence: each page lists it, and `tools/approved.txt` has the new names.

### 3. Then, one small batch each

**First, agreed by the user on 24 December 2026, in this order:** Chain of Law and the Puppet that drags ([§28](PLANS.md#28-page-stuns-with-a-condition-out-of-dota-2-agreed-on-23-december-2026)); procs and big cooldowns near the character; the scroll exam, once three against three is played; the ball to carry and pass, after the control point. The last three need a page ([IDEAS](IDEAS.md)).

1. What the user did not like above.
2. Techniques for the other four specs, if the first are liked ([§43](PLANS.md#43-one-technique-of-your-own-for-six-specs-agreed-and-built-on-24-december-2026)). **No talent that everybody must take** (agreed on 21 December 2026): each side of a row is a real choice. A larger tree comes later, so no code may count on three rows or two choices. After them [the condition that turns a stun on](PLANS.md#28-page-stuns-with-a-condition-out-of-dota-2-agreed-on-23-december-2026) out of Dota.
3. **Outfits in seven qualities** (agreed on 23 December 2026): the first is the living weapon as Awakened. It needs a page. The way to the client is there when somebody arrives: a body is a row, and the server sends who wears what. Changing clothes in sight is not: `Online.arrange` picks a body only when somebody comes or goes.
4. **Say why:** a line when you are stunned, rooted or locked, and a mark for how much shorter the next stun is, on both frames. Agreed on 21 December 2026; the interface shows part of it.
5. What is left of [§27](PLANS.md#27-page-the-foundation-under-village-missions-duels-and-clans-agreed-on-23-december-2026): parts, clans, and seeing the crowd from inside the ring.
6. What the user finds when playing six against six over the point: every number in it is a first one.
7. What is agreed and not built: Learned Body, and "Not yet" in [§54](PLANS.md#54-page-spirits-vows-and-awakening-items-agreed-on-24-december-2026). Then the Red Forest's small trial.

## Then, in this order

| Step | What | What must be solved first | Finished when |
|---|---|---|---|
| **Accounts** | Order and answers agreed: [PLANS §30](PLANS.md#30-page-login-character-chat-and-friends-direction-agreed-on-23-december-2026). Passwords, sessions, signed tickets | [audit 8 §5](audit/audit-8-connection.md). Built, but **both servers listen only on 127.0.0.1, or on one address of a private network from 100.64.0.0/10** (a small alpha with one friend, approved on 25 December 2026), until somebody sends the mails and the law on personal data is looked at | The ticket tests in audit 8 pass |
| **Matches for real players** | Groups, queue, rating, chat, reports | A group is never split without asking. Traffic measured in a real 6v6 | Twelve people play an evening without help |
| **Our own look** | Characters, maps, sounds, names | [LOOK.md](../LOOK.md) | The game runs without any file or name of WoW's |

Before strangers play: the subjects marked *No* in [STATUS](STATUS.md#research), somebody who sends the mails and reads the reports, silence by staff, the law on personal data, and separate processes (SERVER.md §6).

## How a batch is done

1. **One page** to the user: what changes, what WoW does and where it was read, every new name, key, table and exception. Wait for the answer. The first numbers are the builder's, marked "ours, not tested".
2. **Build.** Rows first. `dub test` in each changed module while building. Tests with numbers worked out by hand.
3. **Full check:** `tools/check.sh`, up to 20 minutes after a change to everything, ends with "all checks passed". Look for SKIPPED above it. Compare with old recordings only when shared movement, messages or animation code has changed.
4. **The user plays** as soon as it works, before the review.
5. **Fresh review** by a session that has not seen the work, as below. Update STATUS and this file in the same change. Merge and push only when the user says so.

No new research paper unless a rule needs one. A new idea is a line in IDEAS.md.

## Reviewing

Whoever wrote a change does not see its faults, and does not merge it. The reviewer gets the branch, the task and this section.

1. **What was invented? What was special-cased? What was copied?** Did `tools`, `tools/approved.txt`, CLAUDE.md or DESIGN.md change, and where did the user agree?
2. Read the whole difference from `main` and compare it with the document that owns the subject.
3. Open the places in WoW's client or the emulators that it names. Do they say what is claimed?
4. Run `tools/check.sh` with `local/wow.txt` in place, so that nothing is skipped.
5. Measure the claim with something other than the author's tests. Break the code on purpose in two or three places: does a test notice?
6. Report faults first, each with a way to make it happen. Then what was not checked.

## How drift looks

Stop and ask when you see one of these:

- The name of a spell, class or map, or a number without a source, in code outside a `test` folder.
- `if` for one spell, one side or the player; a rule that works only for two units; a `bool` handed through functions to choose between two ways.
- Something nobody asked for: a class, ability, name, mode or option.
- A second way to do what a module already does, or a copied table or function with small changes.
- A document changed to fit the code without saying so; a removed test, a changed expected number or a changed check to make things pass.
- "WoW does it like this" without file and function, or only an emulator where WoW's tables could be asked.
- "Done" without the output of `tools/check.sh`, or without having run the program.

## Traps we have met

- Bot fights and scripts say nothing about fun or balance. They can only show that something is possible.
- A test that waits in real time can wait for ever on a crowded computer. Let the test's own clock stand still, or count steps.
- When a test and the rules disagreed, the test was usually wrong. Work the number out again before touching `game`.
- Tests that need WoW's files are skipped without `local/wow.txt`, and say so. A green run with skipped tests is not a full one.
- `dub` needs `--skip-registry=all`, and `source ~/dlang/dmd-2.114.0/activate` first.
- A queued message leaves only with `flush`, `receive` or `close`. A test that forgets it waits for ever.
- The ids in `data/baseline/spells.txt` are ours. WoW's id stands in the comment above the row.
- The development certificate and key are in `local/server`. Never commit them.
- WoW's client to read: `~/wow-dev`. It says itself that about 90% is ported. Emulators and scripts: `~/engine-research`. Read, never copy.