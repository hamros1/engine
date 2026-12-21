# B review of Contract.md · b556010

> Historical proposal on the checkout described below. Consult the [current status](../README.md) for subsequent decisions. Paths and line numbers refer to the inspected revisions.

**One required timing correction.** The launch-row durations 2,500 and 1,250 ms would be 150 and 75 ticks without haste. Today's caster uses cast speed in game/cast_.d speedOf and timesOf. livingweapon.d lines 191–194 (`apps/studio/test/engine/apps/studio/test/livingweapon.d#L191`) and rhythm.d (`apps/studio/test/engine/apps/studio/test/rhythm.d#L100`) give **122 ordinary, 61 fast** after the start. Use T−122 or T−61 for a tie, no pushback. M's existing ordinary Impale is not silenceable, so the eligible stop case needs a Beam caster as victim in a separate fixture. On M it roots without interrupting Impale under my recommended first interpretation. No extra lock.

**Order checks.** Agree on command seat order, execution phase, paid launch release, retained queue checks, separate school lock and source-specific root handling. Use all relative actor rotations with P present, rather than only two parities. If M releases C before C's fresh moving Beam request, movement or stop-admission rules can defeat that request. If C begins while held and is freed before movement, updateCast may cancel on movement after a missed Lash. The stationary transcript assumes neutral input. For control comparison cast immediate Pin at T (both P/M orders) as well as at the matched original press T−60. A stun applied 60 steps earlier normally still holds on T. No way to retroactively revoke a launched Lash.

**Visibility.** Agree with B's proposed live source and original live victim, canSee plus isClear at resolution. Sanctuary removes an incoming projectile early in effects.escape, unlike ordinary temporary wall cover. Do not retain orphan warnings. Active warning refresh only on actual visibility and session entry. SpellLanded and AuraBlocked can each currently produce a CombatHit. Do not double-present or report a whole-spell immunity for an independent DR block after a successful stop. This is B's issue.

A first at ordinary cost is a valid smaller isolated test. Keep both changes separately reversible. No new dependency on the force or playback branches. The zero-extra-Energy comparison, trigger breadth, marker semantics and all values remain proposals only.

## Final joint check

I read the revised contract and A-plan. The corrected 122/61 timings and all rotations are reflected. A's C7 finding was correct. B-plan now reuses interruptCast with proposed SpellEffectDef.omitSchoolLock, false by default and true on the additional target effect only. No new effect kind. The proposed rootBlocked wire result is named auraBlocked in B's plan to match the actual event. Both are the same single outcome. I agree with A's ownership and ordinary-cost baseline.
