# Audit 22: a point to hold, and coming back to life

What the control point needs, read before building it. **Limits:** read on 22 December 2026. "Summary" means that only a search summary was seen; those numbers must be checked in the games before we lean on them.
Nothing here is agreed. The last section is a proposal for the user.

## 1. What others do

| Question | WoW 3.3.5a, from the emulators | Overwatch | Marvel Rivals, Domination |
|---|---|---|---|
| Who takes the point | The bar moves by the **difference** in players nearby, with a highest speed (TC:OutdoorPvP/OutdoorPvP.cpp:158-161, 314-385) | Only one team may stand on it. More players are faster, up to three ([Game8](https://game8.co/games/Overwatch2/archives/391033), summary) | Only one team may stand on it. An enemy stops the progress ([guides](https://boosting-ground.com/marvel-rivals/guides/game-modes/domination-and-convergence-guide), summary) |
| How one wins | Points each second for bases held, first to 1,600 ([audit 6 §9](audit-6-social.md)) | Each team has its own percentage. It rises while the team holds the point. First to 100% wins the round; best of three (summary) | The same, reported as best of three (summary; no official page found) |
| The end | Higher score at the time limit | At 99% the round does not end while an enemy stands on the point (summary) | The same (summary) |
| Coming back | Everybody at once, each 30 s (TC:Battlegrounds/Battleground.h:153) | 12 s, 14 s in overtime, in waves ([developers](https://overwatch.blizzard.com/en-us/news/24122265/), read) | Longer in overtime. The seconds were not found |

**Waves, as Overwatch's developers explain them.** The first death of a team starts a wave of 12 s. Who dies within the next 6 s comes back together with the first. Nobody waits longer because others die later.
Their earlier system did that, and it "buried" whoever died first. It still made one-sided matches rarer, because people no longer ran back alone, one after another.

**Two ways to take a point.** With WoW's difference, five against four still wins the point slowly, so numbers count and nobody can hold it alone. With "one team only", a single
defender stops six: dramatic last stands, but also people who only refuse to die. We have shields, a dome and three healers, which makes the second worse.

## 2. Flaws to avoid

- In Eye of the Storm the highest speed holds only for one side, and in Arathi Basin one side wins a tie because it is tested first (audit 6 §9). **All sides get their points before victory is tested.**
- A side that holds the point and has killed the others wins more the longer it goes on. The walk back must be shorter than the wait for the next fight, or a round is lost after one fight.
- A reward for standing on the point pays for doing nothing ([IDEAS](../IDEAS.md)). Pay for the round only.

## 3. What our code lacks

| Part | Today | Needed |
|---|---|---|
| Lives | Corrected on 24 December 2026: life numbers exist (`game/unit.d`, `World.unit`), and `part` drops shots at whoever falls | Coming back keeps the number: with a new one the auras that the unit left on others would lose their caster |
| End of a match | `match.d`: the last side with a living unit wins | The end is a kind in a row: `elimination` or `hold`. The present rule stays as it is |
| The point | `spell_zones` belong to a spell and an owner | `match_objectives`: a kind, a named place of the map, radius and speed. Counted once a step, after deaths |
| Score | None | One message with the holder, the bar and each side's percentage, for everybody. The interface shows it from the table of WoW's kind of world states |
| Coming back | None | Place, health, power, cooldowns and auras are set anew. Talents and class may be changed while dead |
| Computer players | Look for an enemy | Go to the point, and back to it |
| Maps | `court` is 44 by 32 yards | A larger one, with two ways to the point and a safe place for each side. **We have none** |

## 4. Proposal, for the user to change

- **Taking:** WoW's difference in players, highest speed at three more. 10 s from empty to full with one more, 5 s with three. The numbers are ours.
- **Winning a round:** 100% at 1% a second, so 100 s of holding. At 99% it waits while an enemy stands on the point. Best of three. Ours, near Overwatch's shape.
- **Coming back:** waves with the developers' numbers above, 12 and 6 s.
- **Ultimates** keep their charge through death, and between rounds they do not. This was not researched further: how often they should come has to be played.
- **Build order:** lives and coming back in `elimination` with a row for it, tested alone; then the point; then the score on the screen; then computer players; then a map; last through the server.

**Questions for the user:** Does one defender stop the taking, or do numbers count? How long is a round? Is the first one 2v2 or 3v3 on a larger court, since 6v6 needs twelve?
