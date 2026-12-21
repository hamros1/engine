# Research guide

**21 December 2026.** Start with [what is playable](../STATUS.md#practice-in-one-window), [what has been decided](../DESIGN.md#decided) and [what comes next](../ROADMAP.md#gameplay-todos). A research proposal stays a proposal until Hampus chooses it. The [experiment list](../ROADMAP.md#experimental-gameplay-mechanics) records what would make each idea fail.

## Start with one fight

The melee closes while the caster shows Beam. Use Bind and interrupt, hesitate through a fake, or interrupt first and keep the grip for later. Repeat from a different distance. The fight is interesting if the opponent can recognise your answer and make you change it on the next attempt.

| What do you want to decide? | Read first | Go deeper |
|---|---|---|
| What can I try alone? | [Practice and rematches](../STATUS.md#practice-in-one-window) | [Playtest index, ten independent studies and ten critiques](README.md), [nine exchanges](depth-design/Fights.md), [human session](human-playtest-d5a833d/Facilitator.md) |
| Could a good read beat the usual rotation? | [Living Weapon under pressure](../audit/audit-24-living-weapon.md) | [Adaptation across ten specs](design/adaptation.md), [melee and caster builds](depth-design/Kits.md), [a misleading range or Energy cue](design/duel-feedback.md) |
| What should a technique cost? | [Biological resources](../audit/audit-27-biological-resources.md) | [Shared tendril and delayed Pin](../ROADMAP.md#living-weapon-duel), [Pin result](Pin.md), [Strain experiments](Strain.md) |
| What makes each class vulnerable? | [Anime powers and counterplay](../audit/audit-22-anime-powers.md) | [All four classes and ten specs](../audit/audit-25-classes-and-talents.md), [talent alternatives and cuts](design/classes.md), [technical plan for the twelve Living Weapon choices](technical/talents.md) |
| What makes a hit feel dramatic? | [Scenes, pace, GCD, recovery and burst](../audit/audit-26-combat-rhythm.md) | [Casting while moving](../audit/audit-24-living-weapon.md#casting-while-moving), [Impale and Harden](impale-control/Review.md), [WildStar warnings](design/wildstar.md) |
| How can moving feel like a ninja? | [Shared controls, traversal and wall experiments](../audit/audit-23-ninja-movement.md) | [Original prototype](design/controls.md), [weapons and anatomy](design/anatomy.md), [motion trials and sourcing](design/movement.md), [prediction faults](../audit/movement-investigation.md) |
| How should players meet and organise? | [Target, focus, group frames, nameplates, bars, settings, chat, friends and the social courtyard](../audit/audit-28-ui-and-social-hub.md) | [UI sequence](../ROADMAP.md#combat-ui-and-the-social-zone), [teams and objectives](technical/objectives.md), [online services](technical/services.md) |
| Which missions, modes and progression fit? | [Episode references and the choices they inspire](../audit/audit-29-anime-scenes.md) | [Village politics, missions, a solo rank exam, guild wars, bounties, PvPvE, battlefield, dungeons and progression](design/villages.md), [rejection criteria](../ROADMAP.md#anime-scenes-and-playable-rules) |

## For an implementation review

Use the [117-entry technical review](technical/README.md#coverage) to find the server responsibility, client behaviour, failure case and evidence for a feature. It covers the 18 steps and 19 experiments in the earlier roadmap. It predates the combined playtest. Newer UI and village ideas have their own design studies. Check today's code and the owning [architecture](../../ARCHITECTURE.md), [server](../../SERVER.md), [gameplay](../../GAMEPLAY.md) and [presentation](../../LOOK.md) documents before proposing implementation.

**Playtest baseline at `2923396`.** Both Lunges, Dash, ordinary-cost Lash releasing Bind, instant Pin, Impale knockback and the solo opponent are playable. The sustained and shorter Overgrowth windows and alternative Strain distribution are isolated trials. Scripts establish whether a response was possible. A player has to tell us whether they recognised it and cared.

The original studies sometimes disagree. Keep the comparison, date, controlled inputs and reason for rejection together. No unapproved build, replacement resource, new mode, asset purchase or balance change follows from archiving a study.
