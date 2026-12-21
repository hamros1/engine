# Gameplay research and playtests

**21 December 2026.** Start with [the agreed design](../DESIGN.md) for what to build and
[the current playtest](../STATUS.md#practice-in-one-window) for what to play.
These studies preserve ideas, conflicting recommendations and failed trials.
A suggested name, cost or ability in a study grants no implementation approval.

## What should change my next move?

Try to make the other player's best routine fail. At three yards with 35 Energy, the melee
can spend an earned instant Impale or hold enough for Lash. The caster can commit Beam or
cancel to draw the interrupt. Repeat with the same opening, then swap sides. Ask what
each player saw **before** explaining the result. A guess about an instant, a late packet
and a deliberately baited defence can all look like the same lost exchange.

| Question | Where to start | What has changed since that study |
|---|---|---|
| Can adaptation beat a rotation? | [Proposal](depth-design/Proposal.md), [both kits and six builds](depth-design/Kits.md), [nine fights](depth-design/Fights.md), [experiment order](depth-design/Experiments.md) | These papers use the Lunge build. Dash, knockback and shared tendril have since entered the playtest. |
| Which ideas survived criticism? | [All ten studies and their cross-reviews](depth-design/Review.md), [evidence and calculations](depth-design/Evidence.md) | The disagreements remain visible. Distinguish an expert counterexample from a measured win. |
| What can a defender read? | [Impale and Harden](impale-control/Review.md) and [blind test](impale-control/Watch.md) | Original wind-up and instant comparison. The first instant spend cue was too late for reactive defence. The earlier threat may still be useful. |
| When does holding a resource matter? | [Before Lunge](gameplay-depth/Review.md), [both Lunges](duels-e951ef1/Review.md), [human session](human-playtest-d5a833d/Facilitator.md) and [player sheet](human-playtest-d5a833d/Players.md) | The earlier scripts distinguish a wall-assisted recatch, false range and a real tactical refusal. Recheck with the current travel rules. Solo practice cannot answer the human question. |
| Does Dash earn its own button? | [Forecast](depth-design/Dash.md), [controls](dash-controls-d5a833d/Controls.md), [before and after](dash-after-d5a833d/Review.md), [solo route](dash-controls-d5a833d/Solo.md) | The recorded facing failure predates fixes. Compare lateral cover, an open chase and the next Lunge after a five-yard Impale on the current build. |
| What should committing a tendril cost? | [Shared tendril](plans/A-plan.md), [joint decisions](plans/Contract.md), [cross-review](plans/B-review.md), [Pin proposal](plans/B-plan.md) and [Pin result](Pin.md) | Main has ordinary-cost Lash releasing the Lash user's own Bind. The delayed Pin experiment failed to force a change of pursuit. Main keeps the stun. |
| When does an ultimate become a liability? | [First proposal](plans/B-strain.md), [reference checks and alternatives](plans/B-strain-evidence.md) and [three separate trials](Strain.md) | The trials use the combined playtest at `2923396`. No variant is selected for main here. |

## Other directions

See the [design and movement guide](guide.md) for the full reading list and the [technical review](technical/README.md#coverage) for the server and client plans.

- [Supernatural power restrictions](../audit/audit-22-anime-powers.md), [movement](../audit/audit-23-ninja-movement.md) and [rhythm and impact](../audit/audit-26-combat-rhythm.md).
- [Living Weapon alternatives](../audit/audit-24-living-weapon.md), [classes and talent tradeoffs](../audit/audit-25-classes-and-talents.md) and [biological resources](../audit/audit-27-biological-resources.md).
- [UI and the social hub](../audit/audit-28-ui-and-social-hub.md) and [anime scenes and playable rules](../audit/audit-29-anime-scenes.md).

## How to read the archive

“Live”, “current” and “main” within a historical paper refer to its named revision.
The original [melee](plans/A-interface.md) and [caster](plans/B-interface.md) notes precede
the joint decision. The [movement rules](../audit/living-weapon-numbers.md) and current
STATUS take precedence over a stale task list. Check the original [duel methods](duels-e951ef1/Methods.md)
before interpreting timing columns. Some cases repeat identical inputs. None of the
scripted counts establishes human reaction time or class balance.

The archive includes selected numeric records, measurement methods and blank forms.
Recordings, blind reels, large raw sweeps, disposable runners, local game files,
patches and build logs stay outside the repository. References to those materials
identify how a result was obtained. They are unnecessary for reading the studies.
