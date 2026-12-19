# Audit 18: what our classes can learn from modern WoW's abilities

19 December 2026. Audit 13 is about what Blizzard changed in the rules. This one is about the abilities themselves.
**These are ideas and not decisions. Nothing here may be built before the user has put it into [DESIGN.md](../DESIGN.md).** WoW 3.3.5a stays the base for rules and numbers.

**Sources.** The spell tables of the client 12.1.5.70961 on the developer's machine, read with a script of our own and the public field definitions of WoWDBDefs. The 1,028 active abilities of the
thirteen classes and the talents made only for PvP were read as one line each, without pets called, portals and the like. 3.3.5a numbers are from its Spell.dbc. The client keeps old abilities too. *Old* below marks one
found in no talent tree and no PvP list: probably no longer in the game. "PvP" marks a talent that works only there.

## 1. What the numbers say

**A basic cast is now almost half as long, a great one is not.**

| Cast | 3.3.5a | 12.1.5 |
|---|---|---|
| Fireball | 3.5 s | 1.75 s |
| Frostbolt | 3 s | 1.75 s |
| Shadow Bolt | 3 s | 2 s |
| Smite | 2.5 s | 1.5 s |
| Pyroblast | 5 s | 4 s |

That is our "faster actions, not faster deaths". Beam with 2.5 s and Open Core with 5 s fit in. If the caster feels slow when played, Beam is the one to shorten.

**Interrupts come less often, and lock for a shorter time in PvP.**

| Interrupt | 3.3.5a: lock, cooldown | 12.1.5 in PvP |
|---|---|---|
| Kick | 5 s, 10 s | 3 s, 15 s |
| Mind Freeze, Pummel | 4 s, 10 s | 3 s, 15 s |
| Counterspell | 8 s, 24 s | 5 s, 25 s |

Our Lash has Kick's old numbers. Keep them for the first test. If the caster can do nothing against the melee, this is the first place to look.

**PvP has numbers of its own.** 127 of the 1,028 have a multiplier for PvP on an effect, 75 a duration of their own, 196 at least one of both. Two directions stand out:

- **Great moments are made smaller:** Pillar of Frost 60%, Shadow Blades 25%, Avatar 75%, Icy Veins 75%, Trueshot's damage 50%.
- **Casts that can be interrupted are made stronger:** Fireball 259%, Chaos Bolt 228%, Arcane Blast 183%, Pyroblast 149%, Wrath 146%.

So who stands still and casts is paid for the risk. Our Impale and Beam follow that already.
**Overgrowth's 50% more damage is far above this.** Avatar, Avenging Wrath and Bestial Wrath give 20% today, Avatar in effect 15% in PvP. Our 50% is agreed and stays for the first test, but it is the first number to lower.

**Modern WoW helps tab targeting.** Blizzard, Flamestrike, Rain of Fire and Earthquake each have a second version that is cast at the target and not at a place (1248829, 1254851, 1214467, 462620).
Wherever an idea below needs a place, we can do the same.

## 2. Living weapon: proposals

**None is in the design yet.** The user decides.

| Proposal | From | What it would be |
|---|---|---|
| **Harden fills Strain** | Anti-Magic Shell 48707, **also in 3.3.5a**: absorbed damage becomes power | Absorbed damage counts like lost health. Without this, defending well delays your own ultimate |
| **Overgrowth grabs** | Abomination Limb 1263569: for 12 s an extra limb pulls in one enemy each second who is more than 8 yards away | Melee: for its 12 s, whoever gets more than 8 yards away is pulled back, each opponent once. It makes the ultimate frightening without more damage, so its 50% could come down |
| **Break free has a model** | Thunderstorm 59159, **in 3.3.5a**: usable while stunned, throws back all who are near | Already in DESIGN.md as a proposal. WoW had the same idea, on a 45 s cooldown |

**Looked at and left out:** Demolish 436358 cannot be stunned while it winds up, but a wind-up that nothing stops has no answer. Soul Reaper 343294 works only on weak targets: a finisher shortens the end, where we want the last stand.
Serrated Bone Spike 328547 (*old*) is Rend with other words.

## 3. Machine body

| Spell | What it does | For us |
|---|---|---|
| Burning Rush 111400 | Run faster and lose 4% health each second, until you stop | **The simplest form of Heat:** it goes on until *you* end it |
| Void Metamorphosis 1217605 | Gather 50 fragments, change, and then the power drains away while the form lasts | **Overdrive.** One scale: fill it, burn it, done. The same answer as Molten and Brittle in audit 17 |
| Death Wish 199261, PvP | 10% more damage done and taken for 10% of your health, up to five times | Steps you choose one by one. Good for Heat |
| Fire Breath 357208, Consumption 1263824 | Hold the key longer for a stronger stage, I to III | **Launcher.** The opponent sees the stage and can interrupt early. Needs the key's release as a message |
| Stagger 115069 | Part of the damage comes later, over 10 s | Damage becomes heat, and Vent clears it |
| Ravenous Frenzy 323546, *old* | Each ability makes you stronger. Stop for 2 s and you are stunned | A machine that may not stop. Too strict as it is, with 100 ms delay |

## 4. Psychic

| Spell | What it does | For us |
|---|---|---|
| Illidan's Grasp 205630, PvP | Holds somebody in the air for 5 s while you walk. Press again to throw them | **Grip and Throw as one ability.** The best single find for this class |
| Ice Wall 352278, PvP | A wall for 15 s that blocks sight and can be broken | **Debris as cover,** with health, so it can be answered. WoW built it for arenas |
| Grove Protection 354654, PvP | Inside, 50% less damage from enemies *outside* | **Dome.** The answer is to walk in |
| Arcanosphere 353128, PvP | Grows for 4 s, then throws back all in its way | Shockwave with a wind-up that can be seen |
| Binding Shot 109248, Ursol's Vortex 102793 | Who tries to leave is stunned, or pulled back once | Space as a threat: you may stay, or pay |
| Alter Time 342245 | Marks where you are. Later you return there with the health of that moment | An escape that has to be planned |
| Chrono Loop 383005, PvP | Does that to an *enemy*: after 5 s they are back where they were, with the health they had | Strange and dramatic. Also saves them, so it needs thought |

## 5. Curse user

| Spell | What it does | For us |
|---|---|---|
| Reaper's Mark 439843 | Your hits add stacks. At 40, or after 12 s, it explodes. If the target dies, it moves on | **Cursed blade, Detonate and the basic mark in one** |
| Touch of the Magi 321507 | Stores 20% of what you do for 12 s, then bursts | The same without counting. Easier to read |
| Soul Rip 410598, PvP | Tears the soul out and leaves it up to 20 yards away. 25% less damage and healing, **until the victim walks there and takes it back** | **The best curse here.** Horror, easy to see, and the answer is a decision about position |
| Mindgames 375901, PvP | For 7 s the target's damage heals and its healing hurts, up to a limit | Feint. Works with tab targeting, where a decoy does not |
| Dark Simulacrum 77606, PvP | Copies the next spell the enemy casts | The stolen technique. Needs every class's spells to work for this one |
| Reverse Magic 205604, PvP | Takes harmful magic off allies and sends it back | **Cleanse** of the healer |
| Duel 236273, PvP | Two fight. What they do to all others is halved | **Domain** for team modes, without a wall |
| Death Chain 203173, PvP | Chained enemies share 20% of the damage | Hit one, hurt all who are marked |
| Atonement 194384 | Damage you do heals the allies you marked | A healer that fights. Compare the mark on an *enemy* in audit 17 |

**Which of the two healer ideas?** The mark on an enemy from audit 17. Atonement has no fixed enemy to look at, and the opponents cannot see where the healing comes from.

## 6. My recommendation

| Class | From audits 17 and 18 together |
|---|---|
| Machine body | One scale of Heat that you fill on purpose, burn in Overdrive, and pay for with a short time of being helpless |
| Psychic | Grip that ends in a throw, and cover that can be broken |
| Curse user | Soul Rip and the curse that counts the target's spells. The healer's mark on an enemy |

**What not to take.** The number of buttons and passive effects: the client has 212 to 323 passive ones for each class, the talents among them. Abilities whose only purpose is to make another ability stronger. Bonuses nobody can see.

## 7. Not checked

- How anything feels or looks. No modern game was started for this.
- Whether a multiplier also applies in the open world or only in arenas, and changes that Blizzard makes on its servers without changing the client.
- Passive talents that are not for PvP were only searched for single words.
- What players think of these abilities.
- Encrypted rows: a few hundred in all the tables, probably unreleased things.
