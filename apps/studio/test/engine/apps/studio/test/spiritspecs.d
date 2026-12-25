/// What each spirit does on every one of the ten specs, with the spirit and without. Worked out by hand from docs/PLANS.md, section 54.
module engine.apps.studio.test.spiritspecs;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.spirits : button, ids, wait;
import engine.core.time : fromMs;
import engine.game.auras : applyAura;
import engine.game.buttons : mainPower;
import engine.game.cast_ : freeFrom, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.space : inRange;
import engine.game.spirits;
import engine.game.step : step, UseSpell;
import engine.game.talents : ChoiceFailure, whyNotChoose;
import engine.game.unit;
import engine.game.uses : mostUses;
import engine.game.world : World;
import std.algorithm : canFind, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum me = UnitId(1), foe = UnitId(2);
private enum mainAttack = 90, defence = 92, setup = 93, ultimate = 76;
private enum echo = 501, longArm = 503, hunger = 505, crackedMask = 506, substitute = 507, feint = 514, lone = 528;       // spells
private enum ClassId[10] specs = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map!(n => ClassId(n)).array;
private enum stores = [ClassId(3), ClassId(4), ClassId(5), ClassId(8), ClassId(9)];             // three uses each
private enum melee = [ClassId(3), ClassId(5), ClassId(8)];                                     // who cannot reach 9 yards at all
private enum strikers = specs.dup.filter!(id => ![6, 7, 11].canFind(id.value)).array;                    // whose main attack strikes at once
private enum healers = [ClassId(6), ClassId(11)];                                               // whose main attack only heals

/// Both within reach, with all the power there can be, and wounded.
private World ready(ClassId class_, const SpellId[] wears, ClassId against = ClassId(5))
{
    auto w = given(class_, wears, against);
    foreach (ref unit; w.units)
    {
        foreach (ref power; unit.powers)
            power.parts = 40 * powerUnit;       // from 50 Heat on Strike is another button
        unit.health = 200_000;
    }
    return w;
}

private UnitId aimOf(ClassId class_)
{
    return healers.canFind(class_) ? me : foe;
}

unittest // Echo: whatever the main attack does it does twice, half each time, and together as much. Wire's ticks too, and what Graft and Mend heal
{
    foreach (class_; specs)
    {
        double[2] whole = 0;
        size_t[2] blows;
        foreach (i, wears; [null, ids(echo)])
        {
            auto w = ready(class_, wears);
            const main = button(w, class_, mainAttack);
            assert(whyNot(w, w.unit(me), main, aimOf(class_), false) == CastFailure.none, text(class_.value, " ", whyNot(w, w.unit(me), main, aimOf(class_), false), " ", main.value));
            step(w, [order(me, UseSpell(main, aimOf(class_)))]);
            foreach (_; 0 .. 60 * 5)
            {
                foreach (hit; eventsOf!Damaged(w))
                    if (hit.spell == main && hit.source == me)
                    {
                        whole[i] += hit.amount + hit.absorbed;
                        blows[i]++;
                    }
                foreach (heal; eventsOf!Healed(w))
                    if (heal.spell == main && heal.source == me)
                    {
                        whole[i] += heal.amount + heal.tooMuch;
                        blows[i]++;
                    }
                step(w, null);
            }
        }
        assert(blows[0] && blows[1] == 2 * blows[0] && abs(whole[0] - whole[1]) <= 2 * blows[1], text(class_.value, " ", blows, " ", whole));
    }
}

unittest // Long Arm: 5 yards further for everybody. Five specs store two uses instead of three. The others rest: Wire 3 s and 0.5, Mend 0.5 after its cast, whatever is immediate its global cooldown and 0.5
{
    foreach (class_; specs)
    {
        auto w = ready(class_, ids(longArm)), plain = ready(class_, null);
        const main = w.rules.spell(button(w, class_, mainAttack));
        const own = main.leapsFrom ? main.leapsFrom : main.range + 2 * w.rules.combat.combatReach;
        foreach (world; [w, plain])
            world.unit(foe).body_.position.x = world.unit(me).body_.position.x + own + 4;
        assert(inRange(w, w.unit(me), w.unit(foe), main) && !inRange(plain, plain.unit(me), plain.unit(foe), main), text(class_.value));
        if (stores.canFind(class_))
        {
            assert(mostUses(w.unit(me), main) == 2 && mostUses(plain.unit(me), main) == 3);
            continue;
        }
        foreach (rests, world; [plain, w])
        {
            world.unit(foe).body_.position.x = world.unit(me).body_.position.x + 3;
            step(world, [order(me, UseSpell(main.id, aimOf(class_)))]);
            while (main.castMs && world.unit(me).isCasting)
                step(world, null);
            const waits = freeFrom(world, world.unit(me), main.id) - world.now;
            const busy = main.flags.has(SpellFlag.channelled) ? 3000 : main.castMs ? 0 : main.globalCooldownMs;
            assert(rests ? waits == fromMs(busy + 500) : waits <= fromMs(busy), text(class_.value, " ", waits, " ", busy));
        }
    }
}

unittest // Hunger: 6 less for the enemy and nothing for oneself, on every spec. Graft and Mend take it from whoever stands within 8 yards of the friend, and from nobody at 9
{
    foreach (class_; specs)
        foreach (far; [false, true])
        {
            int[2] mine, theirs;
            foreach (i, wears; [null, ids(hunger)])
            {
                auto w = ready(class_, wears, ClassId(9));
                if (far)
                    w.unit(foe).body_.position.x = w.unit(me).body_.position.x + 9;
                const main = button(w, class_, mainAttack);
                const own = mainPower(w.rules, class_), other = mainPower(w.rules, ClassId(9));
                step(w, [order(me, UseSpell(main, aimOf(class_)))]);
                wait(w, 1700);          // Mend is wound up for 1.5 s, and Shard flies
                mine[i] = w.unit(me).powers[own].whole;
                theirs[i] = w.unit(foe).powers[other].whole;
            }
            const near = !far || !healers.canFind(class_) && !melee.canFind(class_);
            assert(theirs[0] - theirs[1] == (near ? 6 : 0), text(class_.value, " ", far, " ", theirs));
            assert(mine[1] <= mine[0], text(class_.value, mine));
        }
}

unittest // Cracked Mask: what each of the ten ultimates gives is three quarters of it, besides its time
{
    /// The amount of that row of the aura which the ultimate leaves, or 0
    double given_(ClassId class_, bool masked, UnitId on, AuraKind kind)
    {
        auto w = ready(class_, masked ? ids(crackedMask) : null);
        foreach (ref power; w.unit(me).powers)
            power.parts = 100 * powerUnit;
        const great = button(w, class_, ultimate);
        step(w, [order(me, UseSpell(great, on == me ? me : foe))]);
        foreach (ref aura; w.unit(on).auras)
            if (aura.spell == great)
                foreach (ref effect; aura.effects)
                    if (w.rules.effect(effect.def).aura == kind)
                        return effect.amount;
        return 0;
    }
    void lessens(uint class_, AuraKind kind, double usual)
    {
        assert(given_(ClassId(class_), false, me, kind) == usual && given_(ClassId(class_), true, me, kind) == usual * 0.75,
            text(class_, " ", kind, " ", given_(ClassId(class_), false, me, kind), " ", given_(ClassId(class_), true, me, kind)));
    }
    lessens(3, AuraKind.modDamageDonePercent, 50);       // Overgrowth
    lessens(5, AuraKind.speedUp, 50);                    // Overdrive
    lessens(5, AuraKind.modifierPercent, -50);
    lessens(5, AuraKind.modStatPercent, 50);
    lessens(5, AuraKind.modDamageDonePercent, 50);
    lessens(8, AuraKind.modDamageDonePercent, 50);       // Cursed Blade
    lessens(11, AuraKind.savesFromDeath, 40);            // Return
    // Dome keeps out half of what comes from outside, and with the mask three quarters of that
    foreach (masked; [false, true])
    {
        import engine.game.wards : sheltered;
        auto w = ready(ClassId(12), masked ? ids(crackedMask) : null);
        w.unit(me).powers[mainPower(w.rules, ClassId(12))].parts = 100 * powerUnit;
        step(w, [order(me, UseSpell(button(w, ClassId(12), ultimate), UnitId.init))]);
        w.unit(foe).body_.position.x += 12;
        assert(sheltered(w, foe, w.unit(me)) == (masked ? 0.375 : 0.5), text(sheltered(w, foe, w.unit(me))));
    }
    // Open Core, Overflow, Crash, Domain and Collapse: their damage and time are three quarters for every ultimate
    foreach (class_; specs)
    {
        import engine.game.modifiers : modified;
        auto w = ready(class_, ids(crackedMask));
        const great = w.rules.spell(button(w, class_, ultimate));
        foreach (property; [SpellProperty.damage, SpellProperty.duration])
            assert(modified(w.rules, w.unit(me), great, property, 100) == 75);
        assert(modified(w.rules, w.unit(me), great, SpellProperty.cost, 100) == 60);
    }
}

unittest // Substitute: every spec's defence can be used out of a stun, and ends it
{
    foreach (class_; specs)
        foreach (wears; [false, true])
        {
            auto w = ready(class_, wears ? ids(substitute) : null);
            const stun = w.rules.spell(SpellId(61));            // Pin
            applyAura(w, foe, w.unit(me), stun, [AuraEffect(w.rules.effectsOf(stun.id)[0].id)], 0);
            const shield = button(w, class_, defence);
            const reason = whyNot(w, w.unit(me), shield, UnitId.init, false);
            assert(reason == (wears ? CastFailure.none : CastFailure.stunned), text(class_.value, " ", reason));
            if (!wears)
                continue;
            step(w, [order(me, UseSpell(shield, UnitId.init))]);
            assert(!has(w, me, stun.id));
        }
}

unittest // Feint: Pin and Sigil are immediate. When their target cannot be touched they are ready again after 2 s instead of 20, and when they land nothing changes
{
    foreach (class_; [ClassId(4), ClassId(6), ClassId(8), ClassId(9), ClassId(11)])
        foreach (wears; [false, true])
            foreach (away; [false, true])
            {
                auto w = ready(class_, wears ? ids(feint) : null);
                const first = button(w, class_, setup);
                if (away)
                    foreach (ref row; w.rules.tables.effects)          // whatever makes immune to every school
                        if (row.aura == AuraKind.schoolImmunity && row.schools.has(w.rules.spell(first).schools.has(School.nature) ? School.nature : School.shadow))
                        {
                            applyAura(w, foe, w.unit(foe), w.rules.spell(row.spell), [AuraEffect(row.id)], 0);
                            break;
                        }
                step(w, [order(me, UseSpell(first, foe))]);
                const waits = freeFrom(w, w.unit(me), first) - w.now;
                assert(waits == fromMs(wears && away ? 2000 : 20_000), text(class_.value, " ", wears, " ", away, " ", waits));
            }
}

unittest // Spoken Vow: with too little power the enemy sees the share of it, 40 of what the ultimate costs, with enough NOW, and after a use the seconds
{
    import engine.apps.studio.screen : looksOf;
    import engine.apps.studio.tables : LookTables;
    import engine.assets.content : Content;
    import engine.client.control : cooldownsOf;
    import engine.game.powers : costOf;
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    foreach (class_; specs)
    {
        auto w = ready(class_, ids(526));
        const great = w.rules.spell(button(w, class_, ultimate));
        string told(const World w)
        {
            const all = cooldownsOf(w, w.unit(me), looks, (spell, ends) => 60f);
            assert(all.length == 1 && all[0].picture == looks.spell(great.id).picture, text(class_.value, " ", all));
            return all[0].share;
        }
        const needs = costOf(w, w.unit(me), great);
        const has = w.unit(me).powers[great.power].whole;
        assert(told(w) == (has >= needs ? "NOW" : text(has * 100 / needs, "%")), text(class_.value, " ", told(w)));
        foreach (ref power; w.unit(me).powers)
            power.parts = 100 * powerUnit;
        assert(told(w) == "NOW", text(class_.value, " ", told(w)));
        step(w, [order(me, UseSpell(great.id, aimOf(class_)))]);
        wait(w, 3500);          // Open Core is wound up for 3.2 s
        assert(told(w) != "NOW", text(class_.value));
        assert(!cooldownsOf(w, w.unit(foe), looks, (spell, ends) => 60f).length);
    }
}

unittest // Lone Vow: a friend's shield holds half, one's own all of it
{
    assert(shieldOn(me) == 2 * shieldOn(foe) && shieldOn(me) > 0);
}

/// What Harden of a living weapon holds on whoever wears the Lone Vow, when it comes from this one.
private double shieldOn(UnitId by)
{
    auto w = ready(ClassId(3), ids(lone));
    foreach (ref row; w.rules.tables.effects)
        if (row.aura == AuraKind.absorb && w.rules.spell(row.spell).durationMs)
        {
            applyAura(w, by, w.unit(me), w.rules.spell(row.spell), [AuraEffect(row.id, 10_000)], 0);
            return w.unit(me).auras[$ - 1].effects[0].amount;
        }
    assert(0);
}

unittest // What cannot help is refused, with the reason: Swarm for Graft, Wire and Mend, Patience where nothing is stored, Feint for Bone Forest, Substitute with the Bare Vow, Dash with the Standing Vow, and Cracked Mask beside the technique that is the same
{
    const rules = given(specs[0], null, specs[2]).rules;
    TalentId[] all(const uint[] numbers...) => numbers.map!(number => TalentId(number)).array;
    foreach (class_; specs)
    {
        assert(whyNotWear(rules, class_, all(104)) == (stores.canFind(class_) ? SetFailure.none : SetFailure.ofNoUse));
        assert(whyNotWear(rules, class_, all(114)) == (class_ == specs[0] ? SetFailure.ofNoUse : SetFailure.none));
        assert(whyNotWear(rules, class_, all(125, 107)) == SetFailure.closedButton && whyNotWear(rules, class_, all(125, 101)) == SetFailure.none);
        foreach (dash; [117, 118, 119, 120])        // and what is about Dash with the Standing Vow
            assert(whyNotWear(rules, class_, all(13, dash)) == SetFailure.closedButton && whyNotWear(rules, class_, all(14, dash)) == SetFailure.none);
        foreach (guard; [108, 109, 111])
            assert(whyNotWear(rules, class_, all(125, guard)) == SetFailure.closedButton);
        assert(whyNotWear(rules, class_, all(102)) == (strikers.canFind(class_) ? SetFailure.none : SetFailure.ofNoUse));       // Swarm shares out a blow, and no healing and no ticks
        foreach (talent; [101, 103, 105, 106, 107])
            assert(whyNotWear(rules, class_, all(talent)) == SetFailure.none);
    }
    const technique = all(79);
    assert(whyNotWear(rules, specs[0], all(106), technique) == SetFailure.sameAsTechnique && whyNotWear(rules, specs[0], all(105), technique) == SetFailure.none);
    auto w = given(specs[0], null, specs[2]);
    w.unit(me).talents = all(106);
    assert(whyNotChoose(w, w.unit(me), technique[0]) == ChoiceFailure.sameAsSpirit);
    w.unit(me).talents = technique.dup;
    chooseWhole(w, w.unit(me), all(106));
    assert(!w.unit(me).plansWhole);
    chooseWhole(w, w.unit(me), all(105));
    assert(w.unit(me).plansWhole);
}
