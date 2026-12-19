# Spell queuing in WoW 3.3.5a

19 December 2026 · Build 12340 · Supplement to [audit 2 §3](audit-2-spells.md#3-cast-time-pushback-channels-autorepeat-next-swing-queue)
and [audit 11 §4](audit-11-feel.md#4-from-key-press-to-answer).

**A second Frostbolt could follow the first without a gap.** Once the local cooldown allowed it, the client could send the second
request while the first bar was still filling. A refusal of the second request left the first cast running. Wrath players called
this queuing. The surviving evidence establishes the client behaviour much more precisely than the original server's timing.

## What happens when you press again

The examples assume an ordinary player spell, a valid target, sufficient mana and no movement or interruption.
The default action button acts on **key release** (`Interface/FrameXML/ActionButton.lua` lines 15–43). Times below refer to that action.

| Situation | Build 12340 |
|---|---|
| A matching global, spell or category cooldown still blocks the new spell locally | The ordinary cast path stops before sending. A pending repeat can be discarded even before the usual error. |
| Cooldowns allow the next spell, but the current cast is still running | The client can send a new, counted cast request. It sends no cancellation as part of this action. |
| The server refuses the follow-up as too early | The failure identifies the attempted cast. It does not restart or fail the first bar, even for the same spell. |
| The next ordinary cast starts | The visible start packet supplies its duration. The UI starts a fresh bar for that cast. |

### Two clocks in a Frostbolt

I read the enUS client archives in patch order using `~/engine-research/tools/mpq.py`. These are **base** values from
`DBFilesClient/Spell.dbc` (49,839 rows) and `SpellCastTimes.dbc`, before talents and haste. The last column is the start
recovery category and duration, the global cooldown (GCD). A spell's own category is a separate field.

| Spell ID | Cast time row | Cast time | GCD |
|---|---:|---:|---:|
| Frostbolt 42842 | 14 | 3,000 ms | 133 · 1,500 ms |
| Fireball 42833 | 22 | 3,500 ms | 133 · 1,500 ms |
| Ice Lance 42914 | 1 | Instant | 133 · 1,500 ms |
| Counterspell 2139 | 1 | Instant | None |

For an unmodified Frostbolt, a second Frostbolt after 1,200 ms is still inside the normal local GCD.
At 1,600 ms the GCD has expired, so the client can send the request even though the 3,000 ms cast is far from complete.
The server can refuse it. Near the end the same input can chain the two casts. The GCD starts at send and the visible bar
starts on receipt of the start packet. A key pressed with 300 ms left on the bar need not arrive with 300 ms left on the server.

After **Ice Lance** there is no long cast extending past its GCD. A second ordinary spell sharing category 133 must
pass the local cooldown check. **Counterspell** has no such start recovery, but still has its own restrictions.
These examples do not describe channel clipping, auto-repeat, next-swing attacks or explicit cancellation.

## Client evidence

Paths below are under `~/wow-dev/WoW/Source` at `12ad2cc`. S is `Magic/MagicClient/Spell_C.cpp` and U is
`Object/ObjectClient/Unit_C.cpp`. I checked the marked addresses against the local 32-bit `Wow.exe` with version resource
`3, 3, 5, 12340`, and the two Lua files against the client archives. The C++ is a reconstruction. The addresses are virtual
addresses in that executable. No Blizzard server code was available.

1. **Pending requests.** S 753–825 and 8198–8200 assign a nonzero byte count and match replies by caster, count and spell.
   S 7923–7931 and 8358–8370 check for another pending spell with the same spell and cast item (the caster for an ordinary spell).
   The early return also needs a cooldown or an attribute in mask `0x404`. Frostbolt 42842 has attributes `0x10000`,
   so the mask is clear. See `0x80D34B`, `0x80D36D` and `0x80D379`. A pending request alone does not block all repeats.
2. **Local timing.** S 8447 calls U 15866–15902 (`0x80D6D1`, `0x739773`). S 3140–3277 checks the latest applicable
   cooldown end against local time, including the matching start recovery (`0x807BBA–0x807BE8`, `0x807D19–0x807D1E`).
   It does not subtract a queue window. S 6048–6088 (`0x805D70`) applies modifiers and, for eligible category 133 spells
   with a 1,500 ms base, cast speed with a 1,000–1,500 ms clamp. The lower bound is not a universal one-second input lock.
3. **Sending.** S 8460, 7935–8164 and 7627–7865 take a resolved target through to `CMSG_CAST_SPELL` (`0x12E` at
   `0x80B2F5`, also `Net/Types.h` 310–314). The normal packet includes the count, spell, flags and targets.
   It carries no requested queue duration. The client can begin the pose with zero cast time, then starts the local GCD
   (`0x80B573`, `0x80B583`). A list of pending replies does not tell us how many requests the server retains.
4. **Showing a cast.** S 976–1060 passes the visible server start to S 919–972 (`0x806961`). The zero-time path skips
   the bar (`0x805405`). For a visible timed spell, U 16794–16815 sets the bar from the current frame and the received
   duration (`0x805496` calls `0x72AB60`). `Interface/FrameXML/CastingBarFrame.lua` 75–99 saves the cast ID.
5. **Failure.** S 1638–1675 looks up the failed request. S 1267–1294 checks the count and spell before clearing
   the active cast and its UI. The default bar checks the cast ID on stop, failure and interruption (Lua 119–152).
   Cooldown cleanup is separate. S 6413–6415 and 4574–4588 remove start recovery by spell ID on the server refusal path.
   Do not assume WoW keys every part of cleanup by request number.

## What the original server evidence supports

- **Blizzard, November 2007.** [Slouken, posts 10, 14 and 15](https://www.bluetracker.gg/wow/topic/us-en/2856200919-stop-casting-question/)
  explains the 2.3 change. The client could try another cast before the first finished. A too-early request could fail
  with a cast already in progress. This let players chain spells without a stop-casting macro.
- **Wrath observations.** [March 2009 dummy tests](https://quot3druid.wordpress.com/2009/03/29/global-cooldown/)
  put the last cast-in-progress errors roughly **300 ms** before Starfire finished. The tester aimed for three taps,
  rounded times to tenths of a second, and saw 22 of 31 ordinary starts within 0.1 s of the expected time.
  We cannot tell which tap succeeded. [March 2010 analysis](https://wowhats.wordpress.com/2010/03/07/lag-wow-and-you/)
  gives a similar estimate. Both accounts predate 3.3.5a and discuss a one-second lock. Neither measures server receipt
  times. For an active matching cooldown in build 12340, use the local deadline described above.
- **During 3.3.5a.** [A July 2010 player report](https://www.bluetracker.gg/wow/topic/us-en/26262987070-shadow-priest-concerns-for-cataclysm/)
  describes repeatedly pressing Starfire during the previous cast and seeing consecutive casts. The opening post is the
  player's observation. Ghostcrawler's reply concerns channels and future changes.
  [A July 2010 beta account](https://considerit1.wordpress.com/2010/07/20/build-12539-little-for-us/) distinguishes chaining
  timed casts on live Wrath from queuing after instants in the Cataclysm beta.
- **Blizzard, October 2010.** [Kalgan's explanation reproduced by MMO-Champion](https://www.mmo-champion.com/content/2007-Custom-Latency-Tolerance-Muffins-Part-3-Camel-Mount-Guild-Cap?page=3)
  describes an older **400 ms server allowance on the GCD**. The beta changed this to waiting until the GCD ended and added
  a way to tune how early the client could queue. [The beta discussion](https://www.engadget.com/2010-10-08-global-cooldown-rework-in-cataclysm.html)
  also describes plans for replacing a queued action. Neither statement establishes how competing Wrath casts were ordered.

**Unresolved.** No source here fixes a 3.3.5a server cutoff for a cast still in progress, its dependence on latency,
how many follow-ups were retained, or which of two eligible follow-ups won. Back-to-back starts alone cannot distinguish
a held request from one arriving just after completion. The GCD allowance, batching of combat events and a spell queue
are three different mechanisms. A later setting's introduction date cannot date the first early cast.

To test a historical claim, look for a timed record of **one** early input, its send, and the first spell's completion
and next start or refusal. For replacement, look for two distinct follow-ups sent before the first launch, with no further
input. Exact server cutoffs require server timing or equivalent evidence. Replaying a modern emulator tests its own policy.

## Server implementations compared

Paths are under `~/engine-research/emulators`. These sources disagree.

| Source | Behaviour on the path checked |
|---|---|
| TrinityCore `41e42a9`, `trinity/src/server/game/Spells/Spell.cpp` 3160–3164 | Rejects an ordinary counted cast that conflicts with an active non-melee cast. |
| CMaNGOS `3d7766e`, `cmangos/src/game/Spells/Spell.cpp` 3364–3368 | Also returns a cast-in-progress failure unless concurrent casting is allowed. |
| AzerothCore `ad589e5`, `azeroth/src/server/game` | Defaults to 400 ms. Can retain a blocked request, excludes another queued request in the same spell category, and processes the front first. It can count the new GCD from the prior GCD's end within limits. |

For AzerothCore see `World/WorldConfig.cpp` 739–740, `Handlers/SpellHandler.cpp` 519–548,
`Entities/Player/PlayerUpdates.cpp` 2419–2528, `Spells/Spell.cpp` 9449–9453 and `Spells/SpellHistory.cpp` 740–756.

## Our rule

[GAMEPLAY §4](../../GAMEPLAY.md#4-a-cast-step-by-step) describes our **400 ms** choice. At 60 ticks per second that is
24 ticks, inclusive. Our server can hold one request per caster behind a cast, GCD or spell cooldown. A newer eligible
queued request replaces it. A ready command can run before the queue is retried. Studio shows the first predicted bar
immediately and keeps it through repeated presses. This research changes no timer, packet or game rule.
