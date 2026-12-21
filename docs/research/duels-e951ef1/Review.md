# Living Weapon duels with both Lunges

**Reading Beam paid for melee. Reading a repeat opponent paid for caster. Reading Lunge alone was unreliable.** Keep the present rules for a human rematch. The biggest weakness is the gap between apparent and usable contact. A player can correctly spot an escape or close and still be too late, or see a catch that the server never had.

These are scripts on frozen `e951ef1`. Two independent sets of moving fights ran the game step. Separate short exchanges ran both clients through the server. [Reproduction and limits](Methods.md) · [Selected events](evidence/Moments.csv) · Raw records and scripts (external)

## Where a fixed sequence wins

Melee used Bind, then Rend, Slash and earned Impale. Caster saved Pin for close range and used the prepared Beam. Both could check their own cooldowns, power, stacks, movement and target geometry. Only the indicated decision changed within each comparison.

| Moving fights | First sample | Second sample |
|---|---:|---:|
| Melee wins, immediate Lunge and Lash on visible Beam | **110 / 216** | **199 / 288** |
| Same opener, best single Lash timer tested | 92 | 125 |
| Same bar response, hold melee Lunge to tick 180 | 88 | 125 |
| Caster wins, escape on visible drive or from tick 96 | 196 / 288 | 67 / 144 |
| Same caster, best single fixed escape delay | 186 | 65 |

The caster rows use a separate opponent mix with responsive Lash. In the second sample, choosing the best tested timer **per route in hindsight** gave melee 150 wins versus 199 reading Beam, and caster 68 versus 67 reading the drive. The first melee comparison flipped 45 starts toward the read and 27 away. The second flipped 78 toward and four away. The mixtures and seeds differ across samples. [Paired counts](evidence/Paired.csv) · [All routes](evidence/Field.csv)

**Most repeatable opening was immediate pursuit into Bind.** In the first responsive set melee reached all 216 opponents, averaged 16.67 s in clear reach and 14.55 s also facing and unstunned. Twelve timed out at 30 s. Caster got at least three seconds at eight yards or more after contact in 76 fights. Melee re-entered in all 76. Omitting Bind cut reach to 9.52 s and wins to 23, with 216 separations and 208 returns. Spending Pin immediately instead of saving it cut caster wins from 94 to 46. Skipping Beam produced 108 timeouts and only 18 caster wins. A reset here is space, with damage over time and cooldowns still running. [Outcomes](evidence/Melee.csv)

## Three exchanges worth playing

1. **Nine yards, open lane.** Both press Lunge together. With forward held, first direct contact comes at tick 176. Wait for the visible retreat plus 250 ms and it comes at 50. A simple tick-36 pursuit gets there at 62. Under delay both waits reach at 66–67 or 67. Caster can Pin on seeing pursuit, pushing the responsive catch to 235 direct. Under delay melee reaches briefly, but Pin at 77 beats Bind at 80 on line 31. The next root lands at 237. With no Pin, changing only the first close attack from Bind to Rend reduces direct contact from 220 to 40 ticks in the stop-on-close script. Waiting to escape after an immediate opposing launch was too late at both nine and twenty yards in the straight runs. [Client tests](evidence/Lane.csv)
2. **Change the route.** Against immediate melee, the caster in the 20-yard backpedal lane won 14/24 spending now versus 6/24 waiting to 96. Circling from 20 yards reversed it to 2 versus 14. In the latter fight, seed 1101 melee first, the pursuer stuck at the northeast pillar. Separation qualified at 549, well before the caster’s first successful Lunge at 1374. Sight denied the key at 696. Melee returned at 756 and ultimately survived by 102 HP. A player who routes around cover may erase this advantage. Against immediate caster escape in the lane, holding melee Lunge to 180 raised melee wins from 10 to 16. [Second sample](evidence/Field.csv)
3. **Banking versus a fake.** With both glows earned, a 500 ms Lash response and genuine fast Beam, spending Impale at 300 allowed 2/10 direct and 19/30 delayed Beam launches. Banking allowed zero in either. Cancel at +24 and retry at +43 and the result reverses. Spending allowed zero launches, banking allowed 10/10 and 18/30. Delayed seed 1007, line 31, melee first, shows why. Banking interrupted the real cast at 349 but hit empty air two ticks before the recast. The recast launched at 442. Spending emptied Energy, conceded the real Beam at 367 and recovered in time to interrupt the recast at 398. Some other recasts never started. [Earned cases](evidence/Energy.csv) · [All timings](evidence/Beam.csv)

**Can caster learn the habit?** Using only the duration of a previous genuine cast on the caster's own bar, with timing calibrated for each link type, selected a successful Beam launch in 128/128 direct and 310/384 delayed rematches against repeating Lash habits. Best fixed feint achieved 70 and 246. Switching Lash habit dropped the read to 22 and 174. Without delay calibration the repeat result fell to 164 delayed. These are matched replay selections with precisely measured bar duration and eight scripted habits. They measure launches, with no duel-win credit or human recognition claim. [Rematches](evidence/Rematches.csv)

## Two misleading cues

- Nine yards, both spend, delayed line 31. At tick 22 melee saw 2.24 yd separation while the server had 11.53. Bind failed. Releasing forward on the apparent close lost all contact through 270 ticks. In seed 901, melee first, the continued pursuit script held forward and retried Bind. Melee re-entered reach at 182 with the caster already against the Court wall at x = 21.6667. Bind landed at 198. This cannot establish a guaranteed open-space catch. A separate 20-yard pre-timed Pin produced up to 13.50 yd of backward owner display movement in one sample. That setup includes forward and backpedal inputs.
- After fixed Lash at 348 on delayed line 97, the button press saw 51 Energy at 363, the server had 29 and refused Impale at 369 with 31. Five of five earned attempts failed per seat on that schedule. None failed on lines 31 or 59. Waiting at least 36 ticks after Lash cleared these refusals. This is a display and single-press issue. The samples do not imply a general failure rate. [By seat and link](evidence/Display.csv)

## Playtest order

1. **Nine-yard double Lunge and Bind.** Randomise spend, hold and Pin. Record predicted gap at the key, refusal, time in facing reach and recovery after continuing pursuit. Reject a range or travel change if correcting for false closes and held input removes the apparent disadvantage.
2. **Repeat then switch Lash habits.** Mix real Beam, +10/+43, +24/+43 and +40/+70. Ask what prompted the key before revealing the trace. Reject a feint or resource change if players can already adapt back, or if only stale power and missed recasts explain the result.
3. **Lane versus pillar rematch.** Swap players, permit manual pathing and count successful returns before the next Beam. Reject extra escape or pursuit power if manual routing removes the difference, or if it mainly increases unresolved fights or removes the opponent's answer.

No mechanics, tuning, animation or production changes. The evidence supports testing the current kit first.
