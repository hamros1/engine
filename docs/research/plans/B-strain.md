# Strain and the first ultimate · for Hampus · proposal only

> Historical proposal on the checkout described below. Consult the [current status](../README.md) for subsequent decisions. Paths and line numbers refer to the inspected revisions.

1. Try **Overgrowth first** on the reviewed combined build. Keep the actual stun, movement and cooldowns. Test melee mirrors for equal access, then caster defence. Open Core later would also test a long cast, sight, interrupts and a second throw.
2. Agreed first version in DESIGN and the numbers (`docs/audit/living-weapon-numbers.md#L22`). Both specs start at 0, earn one per 1% dealt or lost, cap and spend at 100, no decay. Show 25/50/75/100 on the body.
3. **The duel meters advance together** before the first spend. The decision is when to risk twelve seconds of +20% incoming for +50% outgoing. A nearly unanswered kill can fill both meters only on death.
4. WoW 12340 Spell_C_HaveSpellPower and CGUnit_C::GetPredictedPower check the requested pool. Spell.dbc 19574 and 1719 supply the factors and duration. Blood Power 72371 inspires growth. The Rage formulas disagree across servers. Use our formula.
5. Approve credit from hostile health actually lost, both parties, once per victim, including swings and ticks. No shield credit, self credit, excess damage or bank above cap. Preserve fractional credit and reset on a new match.
6. Approve physical instant self cast, 1,500 ms global from 1719, no separate cooldown or stun use. Both factors cover all schools together. No voluntary cancellation. Normal earning and ordinary replacement on another paid cast, never stacking.
7. Approve both earning now, only melee spending now, slot 8. Show stock on caster with no ready prompt or dummy action. This comparison cannot establish class balance.
8. Proposed new content and schema include strain, living_weapon_overgrowth, PowerGainDef in power_gains, cannotCancel, secondary, growth kits and one spell allowlist entry. [Full inventory and open art choices](B-strain-evidence.md#change-map). No options, settings, modes, special unit paths or imported assets.
9. Game defs, rules, powers, damage and step own credit and commitment. Use existing launch, aura and damage handlers. Extend existing reliable SpawnUnit and Vitals by one byte each. Exact whole stock for owner, visible bands for others.
10. Client state, matchview, models, HUD, tooltips and state kits show confirmed stock and active liability separately. Owners and opponents must see the change within 0.5 s of activation under the agreed test conditions. Never promise that a swing waits.
11. Gate the work in order. Verify real row arithmetic and expiry, then delayed spend and re-entry, then ordinary views, sound and counterplay. Full untouched and final checks, both sets. [Proof and rejection tests](B-strain-evidence.md#playable-test).
12. Reject if immediate use dominates both positions, the downside can be shed, or a defender retaining a real answer cannot use it from the visible change. Keep Last Stand, Clash, talents and Open Core out.
13. **Decisions requested before code** are credit and precision, commitment and recast, the one-sided first slice, the listed rows, visual and UI choices and explicit permission for the allowlist. No changes made for this plan.
