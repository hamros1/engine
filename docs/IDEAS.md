# Ideas for later

Nothing here is decided, and nobody builds from this page. When an idea's turn comes it goes on a batch page for the user ([ROADMAP](ROADMAP.md#how-a-batch-is-done)). At most two pages: a new idea replaces a weaker one.
The long studies behind it were removed on 21 December 2026 and are in git at `7a7df0b`, in `docs/research` and audits 22–27 and 29.

## What anime teaches about a fight

- **Power is taken from somewhere.** In *Hunter × Hunter* aura gathered in the fist no longer protects the body. Strong attack, weak defence, and the opponent can see it.
- **Limits make power.** A vow, a cost or a condition makes a technique stronger. A new power without a price ends the tension.
- **Explain, then strike.** In *Jujutsu Kaisen* telling the enemy how a technique works makes it stronger. For us: what is dangerous is shown.
- **After the biggest move comes emptiness.** Techniques burn out for a while. That is the opponent's chance.
- **Growing is ugly.** In *Tokyo Ghoul* the body turns into a stronger form that is harder to control. Growth is seen on the body.
- **Rhythm:** stillness, burst, impact, recovery. A blow is heavy because of the quiet before it.

If only the effect or the costume of a scene can be recognised, the ability is not finished.

## The living weapon

- **Two layers of talents** (**the user agreed to this direction on 21 December 2026**; its talents are not chosen): a real tree chosen before the match, where a player makes a version of their own, and the three agreed rows as quick choices during it. The test for each talent: does it change a decision for you, a teammate or the opponent, and can its price be said in one sentence? A little of the other spec may be taken, for a price, or everybody takes the best defence of both. Plan the tree after the stop "is it fun". Until then no code may count on three rows or two choices.
- **What the famous builds of WoW teach** (eleven read on 21 December 2026). Loved: one planned moment (Presence of Mind and Pyroblast), hard timing (Shatter), saving up what hurts you (Reckoning), an unexpected role (Shockadin). Hated by whoever faced them: random stuns, drained mana, no weakness.
  So: a talent changes the plan; its price is felt in the same fight; the opponent sees it and has an answer; luck gives a chance and never a stun; never strong survival, damage and escape together.
- **Ways to play it, not agreed:** *patient armour* (let Harden be broken, strike back; answer: do not hit it), *one great blow* (all for one fast Beam; little left for Harden), *close-range caster* (Burst and a late Lunge), *the hunter* (always near, holds worse), *thrown blades* (a melee with Shard; answer: count the growths).
  Suspect: two charges of Lunge may be what everybody takes.
- **Harden the body or grow blades:** a form to switch between under pressure, like the stances and Presences that WoW's players miss. Less damage while it protects, and the opponent sees it. A new ability, so only with a yes.
- **When talents unlock:** for both teams at once, so that the leader does not run away. In the arena after each round, and the loser chooses last.
- **Overgrowth gives reach** instead of damage, or pulls back whoever runs.
- **Open Core as a line** that locks its direction for the last second, so that one can step out. Drop if a casual step always avoids it.
- **Beam that starts while moving** and must stand to finish, if the talent for a mobile Beam proves too safe.
- **Break free:** pay half of Strain to end a stun and throw the attacker back. Needed at the latest for team fights.
- **Last stand:** decided once, waits until the user has played with Strain. It needs a new rule for a mode with respawn.
- **Fast Beam only against your own infested target**, if teams can prepare it too easily.

## The other classes

Each has one agreed idea: [Heat, Space and Marks](DESIGN.md#sketches-of-the-other-three-classes). The seeds say what makes the class worth playing, and what an opponent can punish.

- **Healer (living weapon):** a thread to one patient. Tears off what is left of its own Harden and wraps it around an ally, then stands bare. *Punish:* it moved the thread at the first fake, or gave its armour away.
  *Ultimate:* a fixed amount of healing, shared among the wounded nearby. Drop the armour gift if nobody can judge what remains.
- **Machine body:** a straight rush through the target that can stop short for extra Heat. Turn too early and it brakes behind you. *Punish:* it spent the way out on the way in.
  *Ultimate:* great speed whose cooling is owed afterwards, also if the victim escapes. Drop the brake if using it is always right.
- **Psychic:** one piece of debris blocks both teams' shots, then is thrown, and the lane is open for both. *Punish:* it guarded the wrong side, or tore down cover while someone waited.
  *Ultimate:* spends the debris, pulls everyone in once, then hits after a readable delay. Cover that moves must be the same on client and server. Drop it if one doorway can be held for ever.
- **Curse user:** spends a mark to open a circle under its own feet. Pushed out, interrupted or out of sight, the circle breaks and the mark is lost. *Punish:* a circle near an edge, a mark spent too soon.
  *Ultimate:* an area with one visible rule, which others can enter to help. Not a prison, no hit that cannot miss.

## Mechanics from modern WoW and its bosses

The user liked all of these on 22 December 2026. Which one is built, for whom and with which numbers goes on a batch page each time; the class beside it is a suggestion. Read in the data of client 12.1.5 (spell ids), in TrinityCore and in raid guides.
All need an answer that the opponent can see coming.

- **Zones** (circles, rings, lines; [step 6](ROADMAP.md)): Sigil of Chains 202138, pulls to its centre after 2 s (curse user). Flame Wreath 228257, whoever crosses the circle pays (curse user). A hole that shrinks while somebody stands in it 209168 (curse user).
  A closing or spreading ring 228877 (psychic). A blast you choose your side of and ride 235059 (psychic). A pull that grows, then erupts 328789 (psychic). A star that flies out and returns 365030 (living weapon caster). Faster time for both teams inside 209166 (psychic; touches many rules).
- **Contact with a wall** after a throw or rush: thrown into it, more damage and a short stun 407221 and 1220394 (psychic). A charge that misses and stuns the attacker 331209 (machine body).
- **A force while you still run:** wind and currents 264144, 375749, 1285732 (psychic). Hard under delay, since every client must predict it.
- **Links and marks:** a tether that snaps when stretched 1244672 (psychic or living weapon). Opposite charges that throw each other apart 1216911 (curse user).
- **Places remembered:** phantoms that dash through their target later 436867 and 438245 (machine body). Leave your spirit and swap with it, Transcendence 101643 (psychic).
- **One target:** The Hunt 370965, a 1 s cast and a long charge that roots (living weapon melee). Touch of Karma 122470, absorbs and sends back (curse user). Everybody reeled in, then a burst 441626 and 450129 (living weapon melee).
- *Read less closely:* walking walls of the dead 363116, threads that hurt when crossed 418423, chains that pull until destroyed 349458, two who must stay together 335300, pushed away and then punished for being far 350385,
  marks that cancel or explode 361989, a missile somebody must stand in 244761, a ball that grows 461536. Wormholes 328437 and reverse gravity 1243577 were liked too, but portals and changed gravity are under "Tried and dropped": ask again first.

**From the second search, all liked by the user on 22 December 2026** (read in client data only, not seen in play):

- *Machine body:* a flash that blinds whoever faces it 247549. Smoke that nobody can target into or out of 212182. Oil that heat or an ally's Beam lights 144498. A hot core that anyone can kick, and that interrupts 134031. Closed armour that each hit cools 143593.
  A long aim whose hit a teammate can share by stepping in 142948. A shield that ends when the enemy touches you 1253707.
- *Living weapon:* underground as a mound that everybody sees, then up under someone 409293. A removed Infest hatches and looks for a new host 218424. A broken Harden drops pieces to collect or crush 203783.
- *Healers and supports:* a cocoon that heals if it is not broken in time 142564. Healing that becomes armour 142861. Teammates' health evened out 98008. Two helpful spells stored and released together 370537.
- *Between teammates:* a core thrown to each other that enemies can take 263416. A willing ally thrown 20 yards 64414. The ally returns if the killer dies in time 355614. A few seconds as a spirit after death 40251 (risky: may annoy the winner).
- *Hardly explored:* hiding and false signs, creatures one commands, carried objects, an arena that changes between rounds.

## Around the fight

- **One training yard:** practice alone, duels by agreement, spectators, no queue needed. Later friends, groups and chat meet there. Drop if a lone player has nothing to do.
- **A recorder for rounds** (inputs, events, refused presses). Then "it has depth" and "I can see why I lost" can be measured, and later matches can be watched.
- **Simpler effects in crowded fights**, so that the dangerous thing stays visible in 6v6.
- **Village, missions, rank exams, monsters:** only after 6v6 is fun. *Naruto* for village life, *World Trigger* for squads.

## The village and the world outside, out of ninja anime (direction agreed by the user on 23 December 2026, for now)

**Agreed:** one home village shared by everybody, rivalry through clans that players make, and an allegiance to a village only when there are enough players: a crest and season points, never who may play with whom. The three places, the missions, the places outside and the order below are agreed as a direction. Each still gets its page with names, numbers and tables before it is built.
**Order:** 1. the mission desk, the old road and the cart mission. 2. The training ground with duels. 3. The black book. 4. The scroll exam, when three against three works.

Asked for by the user. Scenes with their episodes are in audit 29 (in the history at 60f4d7d). New here, mostly from Narutopedia, a fan wiki, so check a scene before building on it:

- **One home for everybody.** Rival villages are places to visit and enemies to meet, never a choice that divides the players. *Shinobi Striker* also has one shared village. WoW's two sides never stayed equal in number.
- **Three places with people in the end:** Tomoshibi; a rival village, seen on missions and at the exam; a lawless town of ninja who left their village (*nukenin*). More villages exist only as names and crests.
- **Mission ranks D, C, B, A, S** ([Mission](https://naruto.fandom.com/wiki/Mission)): D odd jobs, C bandits and animals, B other ninja, A matters of the village, S secrets of the state. **The client may have lied:** a C turns into a B on the road, and one may go home without shame or go on.
- **The exam** ([Chūnin Exams](https://naruto.fandom.com/wiki/Ch%C5%ABnin_Exams)): a team of three, one of two scrolls, a tower. Whoever loses may still be promoted, for how they fought.
- **The black book** ([Bingo Book](https://naruto.fandom.com/wiki/Bingo_Book)): computer enemies with a price on them. Never players by name.
- **Ten against ten** (*Basilisk*): two clans, ten names on a scroll, struck out one by one. A form for a team match, with fewer names.
- **The island nobody returns from** (*Hell's Paradise*): Narai's home, and later bosses'.
- **Outside is areas, not an open world:** through the gate, choose on a map, arrive. SERVER.md's patent note, and empty land between few players.
- **The gambling den in the lawless town** (asked for by the user on 23 December 2026, proposal). *Fortune*, points that everybody gets for free each week, never bought, sold or given away, for looks and titles only. Bets on fights one watches, closed when they begin: the fewer believe in a fighter, the more it pays. Skill bets (who uses their way out first). **Double or nothing:** the reward of a mission staked on a harder one, first of all, since it stands on missions. Duels with an ability given up for a greater prize. Nobody bets on a fight with themselves, their clan or their party in it. After *Kakegurui*, *Kaiji*, and the bets on the exam in *Naruto*. No dice, cards or slot machines: luck only, and they can cost an 18+ rating in Europe.
- **Cut:** money and prices, permanent death, villages that fight over real territory, odd jobs such as weeding as something one must do.

## What WoW's PvP players ask for

From the user's three studies of 21 December 2026 (forums, patch notes and ladder data from 2004 to 2026; requests, not a poll). Equal gear, small teams over an objective and talents with a price are already ours.

- **Why did I lose?** The last seconds from both sides: controls, interrupts, and the defence that was not used. Belongs to "Say why" in batch 3.
- **Show how much shorter the next stun or root is**, on both players' frames. WoW's diminishing returns stay; no Resolve meter, which a small stun could fill and so spoil a planned one.
- **No talent that everybody takes.** If one side of a row is nearly always chosen, it belongs to the ability. To check first: Impale faster or harder is mostly a number. Best are talents that change where it is safe to stand.
- **A reward for baiting an interrupt:** whoever makes the other one waste Lash gets something small. Drop if faking becomes the only way to cast.
- **Test every reward:** would two opponents both gain by ignoring each other? WoW failed this in Alterac Valley, Tol Barad and Ashran. A defender may end without a kill, so show time on the point and attacks stopped, but never pay for them.
- **A healer who can win a match**, with attacks and ways to set up a kill, not only delay a loss. No healing that fades in the main mode: the objective ends it.
- **Queues:** one match for each queue, "stay together" after a good one, groups against groups of similar size, and the place among all players beside the rating.
- **A ball to carry and pass** as the second mode after the control point: throws, Lunge and Dash decide it. Drop if the fastest class always wins.
- **Weekend cups** for ordinary teams, with spectators, once there are enough teams.
- *Not for us now:* a permanent war over territory or armies in lanes (need a large population), one shared limit for all control, stats of one's own choice and reforging (choices come from talents), draining the resource of others, extra talent slots or trees, tracks of rewards.

## What WoW's players needed addons for

The user asked on 21 December 2026 how to build these in. Everybody gets the same information, settings change only size and place, and the server never sends what a player could not have seen. The body shows it first, icons the rest.

The code of all eight was read on 21 December 2026. They need lists of 130 to 1,000 spells and guess what the game hides; most of their faults are wrong guesses. Our rows and server know both, so four pieces are enough:
**an importance for each effect** (display only), **the state of diminishing returns**, **how long an interrupt locks**, and **a short history of what was seen**, which also feeds "say why". We use 15 s from the end of the last one, as the emulators do. The addons disagree, from 15 to 20. The first, second and last are built; opponents' cooldowns are still the user's to decide.

| Addon | For us | When |
|---|---|---|
| BigDebuffs, flyPlateBuffs | One large icon with its time for the most important effect, on the frame and over the head | Batch 4 |
| Diminish | How much shorter the next stun or root is, on both frames | Batch 3 |
| OmniBar | The opponent's defence, interrupt and stun, counted from the use that was seen. An unseen use shows nothing, never "ready". *The user decides:* it takes away the skill of remembering. Interrupts alone could be tried first | Batch 4 |
| Gladius | Clickable frames of all opponents: health, growths, cast, the marks above | Batch 4 |
| OmniCD | The same row for allies, with true times from the server. *The user decides* | Healer |
| TrufiGCD | The last abilities used, in the review after a loss | Batch 3 |
| REFlex | Past matches | Storage |

## Movements and assets we could buy

Prices from 20 December 2026. Nothing was bought and no licence was read again. Files from a shop never go into the repository.

- In use: Quaternius Universal Animation Library 1 and 2, KayKit (CC0), icons mostly CC BY 3.0 ([credits](../assets/CREDITS.md)).
- *Vanilla Loop Male Locomotion* (Fab, 725 SEK): best turns and stops from either foot. *G-R Sword Movement* (Fab, 527 SEK): armed, with brakes. *RamsterZ Ultimate Ninja* ($34.99): a reference for style, made for a sword.
- Our importer drops the movement of the hips, so a low run loses its crouch. Repair that first.
- Tried and not good: a crouch played faster, home-made turns, guessing a queued Dash.

## From WoW's talents, with a counterpart in anime

From [audit 23](audit/audit-23-talents-and-anime.md), **approved for now by the user on 22 December 2026**. Names and numbers go on a page before building. In the order I would try them:

- **Curse user:** a blow whose second impact comes a moment later; a gamble in the Domain whose success feeds the next; marks that make the enemy heavier until they cannot run; a circle in which the curse user's own wounds appear on the enemy.
- **Living weapon:** Harden keeps what it took and gives it back in one blow; Impale that is wound up longer.
- **Machine body:** Vent leaves hot images behind. **Psychic:** a hard enough blow on Collapse's ball ends it.

## From WildStar, not agreed

From [audit 19](audit/audit-19-wildstar.md), section 7, each with its counterpart in anime there: **extensions**, two of your abilities chosen in a changed version before the match (a candidate for the larger talents above, now [a page](PLANS.md#9-page-extensions-for-the-living-weapons-melee-proposal-not-agreed) that waits for an answer); a long cast that is interrupted leaves the caster open; whoever is thrown can Dash as they land; 3v3 with shared lives.

## Growing over time, without gear deciding matches (agreed by the user on 23 December 2026)

Every new name and number still gets its page. Three agents planned the server, the rules and the client.

**Step 0, groundwork that nobody sees:** one place that decides what may be chosen now; one place that makes a seat; the end of an area reported once; rewards and receipts in memory; the choice card for more windows than one.
**Step 1, rounds and vows.** The arena goes to the first who wins 2 rounds, with 8 s between them. Before each round both sides get **the same three vows** and pick one, or none. The four that exist (Rooted, Open, Late, Blood) are the first in the pool. They last to the end of the match, so three at most, and one pair becomes a stronger one. Three paper cards above the bar, a click or Z, X, C (can be changed). The enemy sees the choice when the round begins. New vows and the pair: a page of their own.
**Step 2, parts,** after the first missions and real saving. Two small parts and a boss's own make a finished one in Tomoshibi, always the same reward. It changes what a button does, never its numbers. A small part does nothing alone. Three worn, changed in the village. **They sleep in matches, duels, the exam and the village.** One spec with two finished parts first.
**Step 3, the village grows:** one point for each player in a won mission. It never shrinks.

- **Extensions are the same thing as finished parts** ([PLANS §9](PLANS.md#9-page-extensions-for-the-living-weapons-melee-proposal-not-agreed), after WildStar). Agreed on 23 December 2026: they are written once. On missions one earns them. In a match they lie among the cards, free for everybody, whether earned or not. The first three are on [a page](PLANS.md#29-page-rounds-vows-and-the-first-extensions-agreed-on-23-december-2026). §9 is older than the new melee, and four of its eight are already in the class.
- **Each class grows its own way** (from memory, look the scenes up first): the living weapon eats what it defeats (*Parasyte*, *Kaiju No. 8*), the machine is rebuilt after a defeat (Genos, *One Punch Man*), the psychic opens limiters, the curse user swallows cursed things (Sukuna's fingers, *Jujutsu Kaisen*).
- **Dangers:** vows that multiply (two of 15% give 32%), a part that everybody must have, a button that feels duller in a match than on a mission.

## From Dota 2, approved as ideas by the user on 23 December 2026

The numbers are on [a page](PLANS.md#28-page-stuns-with-a-condition-out-of-dota-2-agreed-on-23-december-2026), agreed on the same day.

Asked for by the user on 23 December 2026, from the abilities and numbers of all 128 heroes on dota2.com. The game's files with the raw numbers are tracked in `SteamTracking/GameTracking-Dota2` (`game/dota/pak01_dir/scripts/npc/heroes`): read, never copied. [DotaCoach](https://dotacoach.gg/en/heroes) has the same numbers in readable form, with win rates and how often each hero is picked.

**What it shows:** all ten of our specs set up the same way, a stun of about 2.5 s every 20 s and then a blow that counts twice. In Dota each stun has a condition of its own, and the condition is what one plays around.

- **Puppet drags** the enemy behind you instead of stunning (Batrider's Lasso; Doflamingo's strings, *One Piece*). Hacker.
- **A chain that punishes movement:** for a few seconds each yard the enemy moves hurts (Bloodseeker's Rupture; Kurapika's Judgment Chain, *Hunter x Hunter*). For one of the three curse users, who all have the same Seal.
- **A body of lightning,** Heat for each yard (Storm Spirit's Ball Lightning; Killua's Godspeed, *Hunter x Hunter*). The hacker has no movement beyond Dash, not even as a talent.
- **Glitch also copies:** you may use the jammed ability once yourself (Rubick's Spell Steal; Kakashi's Sharingan, *Naruto*). Hacker.
- **Pin stuns longer the further it flew** (Mirana's Sacred Arrow). No anime source yet, so not to be built.

## For the Red Forest and after it (agreed by the user on 25 December 2026 to keep for later)

None of them is built without a page and a yes.

- **Pull something down behind you:** things that anybody can pull down once, to slow a pursuer (after *Dead by Daylight*). First tried in the Red Forest, once its basic trial has been played, and not in the arenas. Its counterpart in anime has not been looked up yet.
- **One player is Narai,** against three to five others (after the same game). Its counterpart in anime has not been looked up yet either.
- **Secret Targets,** a mode of its own after the Red Forest. Its page is `local/plans/secret-targets.md`, which is not in git.

## The interface

- **What matters, near the character** (the user, 22 December 2026, after WeakAuras): procs beside the character, the big cooldowns and the counter in an arc under it, timers for the big abilities one has seen an enemy use, and "track this" on any ability. No scripts, and nothing that says what to press. With the rework of the bars, after the stats. Needs a page first.

- **A class's power on both sides of the character** (the user, 22 December 2026, after WeakAuras), drawn by code. **The machine's is built** ([LOOK](../LOOK.md)). The others are not agreed: bone blades with an eye (living weapon, *Parasyte*), cracks, rubble and a percentage (psychic, *Akira*, *Mob Psycho 100*), a spreading mark and paper charms (curse user, *Naruto*, *Jujutsu Kaisen*). Their sources are from memory: look them up first.
- **From ten guides to PvP in client 12.1** (read as subtitles, 22 December 2026). For the living weapon's page, the user agreed: the first blow after a change of shape is special (Hit Combo, Windwalker; Kageura's blade in *World Trigger*, whose point is surprise), and Overgrowth lasts as long as it is fed (Void Metamorphosis; Denji in *Chainsaw Man*, who needs blood). Only ideas: Throw during Meteor moves where it lands (Fire Blast), every few marks used up call a spirit (dire beasts), marks that give openings and not only damage (Dread Plague). To avoid: one fixed order of five to eight buttons inside a stun.
- **From four guides to PvP in Mists of Pandaria** (sent by the user, read as subtitles, 22 December 2026). Not agreed, and the anime sources are from memory: look them up first. One resource with two uses, a great blow or control (Shadow Orbs; Pressure for the psychic, agreed since: section 12 of PLANS); clones that repeat your attacks on other enemies (Storm, Earth, and Fire; shadow clones in *Naruto*; curse user); a stored burst spent by half or whole (Tigereye Brew); back to a saved moment with the buffs of then (Alter Time; no source yet); a great moment in which melee reaches far (Ascendance); things on the ground that guard the team until they are destroyed (totems; paper charms; curse user). To avoid: rows of talents in which the guides always take the same one.

## Tried and dropped

Do not bring these back without a new reason: Lash that lets go of Bind; Pin that erupts later (a running target leaves it without noticing); Overgrowth for 8 seconds and Strain that favours the attacker
(more wins for whoever was already winning); two heavy attacks that cancel each other by themselves; running on walls, steering in the air, portals, changed gravity; borrowed cooldown time.
