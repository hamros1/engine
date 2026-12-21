# Audit 16: builds and readability, and the living weapon

How PvP games let players choose a build, what makes fighters readable, and how three series show a living weapon. It stands behind the talents and silhouettes in [DESIGN.md](../DESIGN.md);
no talent can be chosen in our code yet. **Partly done:** objectives, respawn, ultimates and time to die are not covered, and are needed before 6v6 (step 4g).

**Limits.** Read from web pages on 19 December 2026 and not checked a second time. The details of the series come from fan wikis and Wikipedia. "Summary" means that only a search summary was seen.

## 1. How others let players choose

| Game | Choices | When | What was learned |
|---|---|---|---|
| WoW 3.3.5 | 71 points in three trees ([Talent](https://warcraft.wiki.gg/wiki/Talent)) | At a trainer | Spec of the opponent was unknown before the fight. 5.0.4 began to show it in arena preparation ([Arena](https://warcraft.wiki.gg/wiki/Arena)) |
| WoW, PvP talents today | Three from a pool ([PvP talent](https://warcraft.wiki.gg/wiki/PvP_talent)) | Start of a match or a rest area | Unlocking them by playing put new players [at a disadvantage](https://www.mmo-champion.com/threads/2407396-Battle-for-Azeroth-Preview-War-Mode-PvP-Talents-and-More) and was dropped |
| Heroes of the Storm | Every few team levels; one of two ultimates | During the match | [Both teams see every choice](https://news.blizzard.com/en-us/article/20720242/core-concepts-introduction-to-heroes-of-the-storm) |
| Battlerite | Five, at most two for one ability ([0.14](https://blog.stunlock.com/patch-0-14/)) | Before the match, earlier between rounds | No reason for the move was found. One reviewer missed the choices during the match |
| Overwatch 2 | One of two, twice (summary) | During the match | [Developers](https://www.mmorpg.com/news/overwatch-2-team-recaps-ama-addressing-perks-balance-design-philosophy-and-whats-next-2000134258): a very high pick rate means that the other option is not enticing. Perks with drawbacks felt worse |
| League, runes | Locked before loading (summary) | Before the match | The important ones are shown, the rest [signalled when they matter](https://www.surrenderat20.net/2017/10/red-post-collection-ask-riot-preseason.html?m=1) |

**Readability.** Team Fortress 2 designed nine silhouettes and [checked them as outlines](https://cdn.cloudflare.steamstatic.com/apps/valve/2007/NPAR07_IllustrativeRenderingInTeamFortress2.pdf),
because the class matters most to the opponent. Nothing was found from developers on the ideal number of abilities or the length of a warning.

**What we take from it** (our reading): few choices that matter; the opponent sees them; the spec fixes silhouette and role and talents only modify; no power
behind playing time; options that nobody takes are replaced.

**Not settled by the evidence:** choosing before or during the match. Both exist.

## 2. Weapons that are alive

| Series | What it shows | Use for us |
|---|---|---|
| Tokyo Ghoul ([kagune](https://tokyoghoul.fandom.com/wiki/Kagune)) | Four types, each from its own place: shoulders, below the shoulder blade, waist, tailbone. Ranged users tire first. Healing others is rare | The place on the body tells the spec |
| Guyver ([unit](https://guyver.fandom.com/wiki/Guyver_Unit), [Japanese Wikipedia](https://ja.wikipedia.org/wiki/強殖装甲ガイバー)) | Each weapon has its own place. For the strongest, the chest opens, glows, then fires. It costs much energy, and a hit on the open chest is severe | Warning and danger in one picture, for Beam and Open Core |
| Parasyte ([parasite](https://parasyte.fandom.com/wiki/Parasite), [Migi](https://parasyte.fandom.com/wiki/Migi)) | A limb or the head becomes blades. Away from the host it lives for minutes. Healing the host cost part of itself for good | The shape changes before the attack. Helping costs something, for the healer |

Principles only. No character, name or design of theirs is used.

## 3. What our rules have for it

Read in `game/source/engine/game/defs.d` (`EffectKind`, `AuraKind`, `TargetState`).

- **There:** weapon and spell damage, damage over time, stun, root, slow, absorb, interrupt, more damage done and taken, circles around the caster, being moved to or from a target,
  a resource that fills by fighting (`power_gains`), stored uses of one ability.
- **Missing for the agreed talents:** choosing a talent, charging while moving, "hits harder on a target with my bleeding" (only *frozen* exists), protection from interrupts, healing, and an effect when an opponent breaks a shield.
