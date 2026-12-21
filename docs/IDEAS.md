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

## Around the fight

- **One training yard:** practice alone, duels by agreement, spectators, no queue needed. Later friends, groups and chat meet there. Drop if a lone player has nothing to do.
- **A recorder for rounds** (inputs, events, refused presses). Then "it has depth" and "I can see why I lost" can be measured, and later matches can be watched.
- **Simpler effects in crowded fights**, so that the dangerous thing stays visible in 6v6.
- **Village, missions, rank exams, monsters:** only after 6v6 is fun. *Naruto* for village life, *World Trigger* for squads.

## Movements and assets we could buy

Prices from 20 December 2026. Nothing was bought and no licence was read again. Files from a shop never go into the repository.

- In use: Quaternius Universal Animation Library 1 and 2, KayKit (CC0), icons mostly CC BY 3.0 ([credits](../assets/CREDITS.md)).
- *Vanilla Loop Male Locomotion* (Fab, 725 SEK): best turns and stops from either foot. *G-R Sword Movement* (Fab, 527 SEK): armed, with brakes. *RamsterZ Ultimate Ninja* ($34.99): a reference for style, made for a sword.
- Our importer drops the movement of the hips, so a low run loses its crouch. Repair that first.
- Tried and not good: a crouch played faster, home-made turns, guessing a queued Dash.

## Tried and dropped

Do not bring these back without a new reason: Lash that lets go of Bind; Pin that erupts later (a running target leaves it without noticing); Overgrowth for 8 seconds and Strain that favours the attacker
(more wins for whoever was already winning); two heavy attacks that cancel each other by themselves; running on walls, steering in the air, portals, changed gravity; borrowed cooldown time.
