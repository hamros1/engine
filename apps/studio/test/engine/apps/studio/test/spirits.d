/// Spirits and the vows that pay for them, on the real rows. Worked out by hand from docs/PLANS.md, section 54.
module engine.apps.studio.test.spirits;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order;
import engine.core.time : fromMs;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.space : inRange;
import engine.game.spirits;
import engine.game.step : step, StopCasting, UseSpell;
import engine.game.unit;
import engine.game.uses : mostUses, stored;
import engine.game.world : World;
import std.algorithm : any, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs;
import std.parallelism : parallel;

private enum me = UnitId(1), foe = UnitId(2);
private enum melee = ClassId(3), weaponCaster = ClassId(4), machine = ClassId(5), hacker = ClassId(7), hexer = ClassId(9);

package SpellId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => SpellId(number)).array;
}

private enum echo = 501, longArm = 503, patience = 504, hunger = 505, crackedMask = 506, substitute = 507, feint = 514, bare = 525, spoken = 526, lone = 528, shortLife = 530;

/// The button that this class has of a kind, by the row's name for it.
package SpellId button(const World w, ClassId class_, uint tag)
{
    foreach (ref row; w.rules.tables.classButtons)
        if (row.class_ == class_ && row.tag == TagId(tag))
            return row.spell;
    assert(0);
}

private enum mainAttack = 90, defence = 92, setup = 93, ultimate = 76;

package void wait(World w, uint ms)
{
    const until = w.now + fromMs(ms);
    while (w.now < until)
        step(w, null);
}

/// Is everybody told now that this spirit works, at this unit?
private bool works(World w, uint spirit, UnitId at)
{
    return eventsOf!SpellTriggered(w).map!(told => told.spell == SpellId(spirit) && told.caster == at).any;
}

/// What this spell took from the target in the last step.
private int by(World w, SpellId spell)
{
    import std.algorithm : sum;
    return eventsOf!Damaged(w).filter!(hit => hit.target == foe && hit.spell == spell).map!(hit => hit.amount + hit.absorbed).sum;
}

unittest // Echo: half of Slash at once, and the other half 0.5 s later, also when the target has gone 200 yards away meanwhile. Together as much as without
{
    auto w = given(melee, ids(echo), machine), plain = given(melee, null, machine);
    const slash = button(w, melee, mainAttack);
    int[2] first;
    foreach (i, world; [w, plain])
    {
        step(world, [order(me, UseSpell(slash, foe))]);
        first[i] = by(world, slash);
    }
    assert(first[1] >= 9000 && abs(first[0] * 2 - first[1]) <= 2, text(first));
    w.unit(foe).body_.position.x += 200;
    foreach (i; 1 .. 40)
    {
        step(w, null);
        const later = by(w, slash);
        assert(i == 30 ? abs(later - first[0]) <= 1 : !later, text(i, " ", later));
        assert(works(w, echo, foe) == (i == 30));
    }
}

unittest // Long Arm: Shard reaches 30 + 5 yards and stores 3 - 1. Slash leaps from 8 + 5
{
    auto w = given(weaponCaster, ids(longArm), machine), plain = given(weaponCaster, null, machine);
    const shard = w.rules.spell(button(w, weaponCaster, mainAttack));
    assert(mostUses(w.unit(me), shard) == 2 && stored(w.unit(me), shard).count == 2 && mostUses(plain.unit(me), shard) == 3);
    const reach = 2 * w.rules.combat.combatReach;
    foreach (world; [w, plain])
        world.unit(foe).body_.position.x = world.unit(me).body_.position.x + reach + 34;
    assert(inRange(w, w.unit(me), w.unit(foe), shard) && !inRange(plain, plain.unit(me), plain.unit(foe), shard));
    w.unit(foe).body_.position.x += 2;
    assert(!inRange(w, w.unit(me), w.unit(foe), shard));
    auto near = given(melee, ids(longArm), machine), usual = given(melee, null, machine);
    const slash = near.rules.spell(button(near, melee, mainAttack));
    foreach (world; [near, usual])
        world.unit(foe).body_.position.x = world.unit(me).body_.position.x + 12;
    assert(inRange(near, near.unit(me), near.unit(foe), slash) && !inRange(usual, usual.unit(me), usual.unit(foe), slash));
}

unittest // Long Arm is seen where the arm was needed: Shard over 33 yards, and not over 20
{
    foreach (far; [false, true])
    {
        auto w = given(weaponCaster, ids(longArm), machine);
        const shard = button(w, weaponCaster, mainAttack);
        w.unit(me).body_.position.x = -19;          // between the walls of the court
        w.unit(foe).body_.position.x = w.unit(me).body_.position.x + 2 * w.rules.combat.combatReach + (far ? 33 : 20);
        step(w, [order(me, UseSpell(shard, foe))]);
        bool seen = works(w, longArm, me);
        for (int i = 0; i < 90 && !seen; i++)       // it is wound up first
        {
            step(w, null);
            seen = works(w, longArm, me);
        }
        assert(seen == far);
    }
}

unittest // Patience: nothing comes back after 2 s, as it would. 3 s after the last one all three are there. Each use makes them wait anew
{
    auto w = given(melee, ids(patience), machine);
    const slash = button(w, melee, mainAttack);
    ubyte left() => stored(w.unit(me), w.rules.spell(slash)).count;
    foreach (i; 0 .. 3)
    {
        w.unit(foe).health = cast(int) w.unit(foe).stat(Stat.maxHealth);
        assert(left == 3 - i);
        step(w, [order(me, UseSpell(slash, foe))]);
        wait(w, 1100);
    }
    assert(left == 0);
    wait(w, 1700);                          // 2.8 s after the last
    assert(left == 0);
    bool seen;
    foreach (_; 0 .. 18)
    {
        step(w, null);
        assert(works(w, patience, me) == (!seen && left == 3));      // once, as they come back
        seen |= left == 3;
    }
    assert(left == 3);
    step(w, [order(me, UseSpell(slash, foe))]);
    wait(w, 2000);
    step(w, [order(me, UseSpell(slash, foe))]);
    wait(w, 2000);
    assert(left == 1);
    wait(w, 1100);
    assert(left == 3);
}

unittest // Hunger: the machine's Strike gives 14 Heat. With it none, and it takes 6 of the enemy's Spite. It takes no more than there is
{
    foreach (hungry; [false, true])
    {
        auto w = given(machine, hungry ? ids(hunger) : null, hexer);
        w.unit(foe).powers[Power.spite].parts = 10 * powerUnit;
        const strike = button(w, machine, mainAttack);
        const heat = w.unit(me).powers[Power.heat].whole;
        step(w, [order(me, UseSpell(strike, foe))]);
        assert(w.unit(me).powers[Power.heat].whole - heat == (hungry ? 0 : 14), text(w.unit(me).powers[Power.heat].whole));
        const spite = w.unit(foe).powers[Power.spite].whole;
        assert(hungry ? spite < 10 : spite >= 10, text(spite));
        assert(works(w, hunger, foe) == hungry);
        wait(w, 1100);
        w.unit(foe).powers[Power.spite].parts = 3 * powerUnit;
        step(w, [order(me, UseSpell(strike, foe))]);
        assert(!hungry || w.unit(foe).powers[Power.spite].whole < 3);
    }
}

unittest // Cracked Mask: Overgrowth costs 60 instead of 100, is ready again after 36 s instead of 60, and lasts 15 s instead of 20
{
    import engine.game.powers : costOf;
    foreach (masked; [false, true])
    {
        auto w = given(melee, masked ? ids(crackedMask) : null, machine);
        const great = w.rules.spell(button(w, melee, ultimate));
        assert(costOf(w, w.unit(me), great) == (masked ? 60 : 100));
        w.unit(me).powers[Power.strain].parts = 100 * powerUnit;
        step(w, [order(me, UseSpell(great.id, UnitId.init))]);
        assert(works(w, crackedMask, me) == masked);
        const aura = w.unit(me).auras.filter!(aura => aura.spell == great.id).array[0];
        assert(aura.length == fromMs(masked ? 15_000 : 20_000));
        assert(w.unit(me).cooldowns[$ - 1].ends - w.now == fromMs(masked ? 36_000 : 60_000));
    }
}

unittest // Substitute: Harden out of a stun, which ends. It holds 2.5 s of its 5. Without a stun it holds all of them, and without the spirit there is no way out
{
    foreach (held; [false, true])
        foreach (wears; [false, true])
        {
            auto w = given(melee, wears ? ids(substitute) : null, machine);
            const harden = w.rules.spell(button(w, melee, defence));
            SpellId stun;
            foreach (ref row; w.rules.tables.spells)
                if (row.mechanic == Mechanic.stun && !stun && w.rules.effectsOf(row.id).length && w.rules.effectsOf(row.id)[0].aura == AuraKind.stun)
                    stun = row.id;
            if (held)
            {
                import engine.game.auras : applyAura;
                applyAura(w, foe, w.unit(me), w.rules.spell(stun), [AuraEffect(w.rules.effectsOf(stun)[0].id)], 0);
            }
            w.unit(me).powers[harden.power].parts = 4 * powerUnit;
            const reason = whyNot(w, w.unit(me), harden.id, UnitId.init, false);
            assert(reason == (held && !wears ? CastFailure.stunned : CastFailure.none), text(reason));
            if (reason)
                continue;
            step(w, [order(me, UseSpell(harden.id, UnitId.init))]);
            assert(!has(w, me, stun) && works(w, substitute, me) == held);
            const aura = w.unit(me).auras.filter!(aura => aura.spell == harden.id).array[0];
            assert(aura.length == fromMs(held ? 2500 : 5000));
        }
}

unittest // Feint: Launcher takes 1.5 s, and 8 s to come back. Let go, it is ready after 2 s. Without the spirit it costs nothing to let go
{
    foreach (wears; [false, true])
    {
        auto w = given(machine, wears ? ids(feint) : null, melee);
        const launcher = button(w, machine, setup);
        w.unit(foe).body_.position.x += 6;
        step(w, [order(me, UseSpell(launcher, foe, 5))]);
        assert(w.unit(me).isCasting);
        wait(w, 500);
        step(w, [order(me, StopCasting(5))]);
        assert(!w.unit(me).isCasting && works(w, feint, me) == wears);
        import engine.game.cast_ : freeFrom;
        const free = freeFrom(w, w.unit(me), launcher);
        assert(wears ? free - w.now == fromMs(2000) : free <= w.now, text(wears));
    }
}

unittest // The vows: no defence, half the healing of others and all of one's own, 10% less health
{
    import engine.game.heal : heal;
    auto w = given(melee, ids(bare), machine);
    w.unit(me).powers[w.rules.spell(button(w, melee, defence)).power].parts = 4 * powerUnit;
    assert(whyNot(w, w.unit(me), button(w, melee, defence), UnitId.init, false) == CastFailure.forbidden);
    auto alone = given(melee, ids(lone), machine);
    foreach (from; [me, foe])
    {
        alone.unit(me).health = 100_000;
        heal(alone, from, alone.unit(me), SpellId.init, 10_000, Outcome.hit, false);
        assert(alone.unit(me).health == (from == me ? 110_000 : 105_000));
    }
    auto brief = given(melee, ids(shortLife), machine);
    const most = given(melee, null, machine).unit(me).stat(Stat.maxHealth);
    assert(abs(brief.unit(me).stat(Stat.maxHealth) - most * 0.9) < 1 && brief.unit(me).health == cast(int) brief.unit(me).stat(Stat.maxHealth));
}

unittest // Spoken Vow: enemies are told when the ultimate is ready, and of no other button. The Open Vow tells of all
{
    import engine.game.habits : isShown;
    auto w = given(melee, ids(spoken), machine, ids(191));
    assert(isShown(w, w.unit(me), button(w, melee, ultimate)) && !isShown(w, w.unit(me), button(w, melee, defence)));
    assert(isShown(w, w.unit(foe), button(w, machine, defence)) && isShown(w, w.unit(foe), button(w, machine, ultimate)));
}

unittest // The budget: 12, and with a vow more. One Form: one kind and nothing borrowed. The Spoken Vow shows all
{
    const rules = given(melee, null, machine).rules;
    TalentId[] all(const uint[] numbers...) => numbers.map!(number => TalentId(number)).array;
    // Echo 2, Long Arm 2, Patience 2, Hunger 3, Cracked Mask 4, Substitute 3, Feint 2, Circle 2. Vows 125 to 130
    assert(whyNotWear(rules, machine, all(101, 103, 104, 114, 106)) == SetFailure.none);                 // 12
    assert(whyNotWear(rules, machine, all(101, 103, 105, 114, 106)) == SetFailure.tooDear);              // 13
    assert(whyNotWear(rules, machine, all(126, 101, 103, 105, 114, 106)) == SetFailure.none);            // 13 of 14
    assert(whyNotWear(rules, machine, all(125, 101, 103, 104, 105, 106, 114)) == SetFailure.none);       // 15 of 16
    assert(whyNotWear(rules, machine, all(126, 101, 103, 104, 105, 106, 114)) == SetFailure.tooDear);    // 15 of 14
    assert(whyNotWear(rules, machine, all(125, 101, 103, 104, 105, 106, 114, 123)) == SetFailure.tooMany);
    assert(whyNotWear(rules, machine, all(127, 101, 103, 104, 105, 106)) == SetFailure.none);            // 13 of 15, all for attack
    assert(whyNotWear(rules, machine, all(127, 101, 114)) == SetFailure.notOneKind && whyNotWear(rules, machine, all(127, 123)) == SetFailure.notOneKind);
    assert(shownOf(rules, all(101, 103, 105, 106)) == all(105, 106) && shownOf(rules, all(126, 101, 103, 105, 106)) == all(126, 101, 103, 105, 106));
}

/// The enemy takes so much from the player, past everything but a shield.
private void blow(World w, double amount)
{
    import engine.game.damage : apply, Hit;
    apply(w, Hit(foe, me, SpellId.init, Schools(School.arcane), Defense.magic, Outcome.hit, false, true, amount));
}

unittest // Bare Vow: no shield, but the curse user's body strikes back as Guard would, at once and then at most every 1.5 s, so at 0, 2 and 4 s. One takes 15% less, and Harden's store fills from the wound: 40% of 17,000 are 13 times 500
{
    auto w = given(ClassId(8), ids(525), melee);
    int answers;
    foreach (i; 0 .. 5)                 // at 0, 1, 2, 3 and 4 s
    {
        w.unit(me).auras = w.unit(me).auras.filter!(aura => aura.spell != SpellId(364)).array;     // the free Guard has a test of its own
        blow(w, 5000);
        foreach (ref event; eventsOf!Damaged(w))
            answers += event.source == me && event.spell == SpellId(134);
        assert(answers == i / 2 + 1, text(i, " ", answers));
        wait(w, 1000);
    }
    auto harden = given(melee, ids(525), machine);
    blow(harden, 20_000);
    uint stacks;
    foreach (ref aura; harden.unit(me).auras)
        if (aura.spell == SpellId(197))
            stacks = aura.stacks;
    assert(stacks == 13, text(stacks));
}

unittest // Bare Vow: a Guard that Grudge gives for nothing goes off by itself after the blow, holds 40,000 and has used Grudge up. The next blow is taken by it
{
    import engine.game.launch : trigger;
    auto w = given(ClassId(8), ids(525), melee);
    trigger(w, w.unit(me), SpellId(364), me);
    const health = w.unit(me).health;
    blow(w, 5000);
    assert(w.unit(me).health == health - 4250 && has(w, me, SpellId(365)) && !has(w, me, SpellId(364)));
    blow(w, 5000);
    assert(w.unit(me).health == health - 4250);
}

unittest // A computer presses the button that it has borrowed: Small Circle, as soon as it is hurt
{
    import engine.apps.studio.test.practice : drill;
    auto w = given(machine, null, melee);
    const circle = w.rules.talent(TalentId(123)).spell;
    w.unit(me).talents = [TalentId(123)];
    auto mind = drill(w, 1, me);
    uint uses;
    foreach (i; 0 .. 10 * 60)
    {
        w.unit(me).health = 100_000;
        step(w, mind.think(w, me, foe));
        foreach (ref event; eventsOf!CastLaunched(w))
            uses += event.caster == me && event.spell == circle;
    }
    assert(uses == 1, text(uses));
}

/// Everything that the player did in 20 s against the machine, both led by computers with the same dice.
private long[] fought(ClassId class_, TalentId wears)
{
    import engine.apps.studio.test.practice : drill;
    import std.sumtype : match;
    const rules = given(class_, null, machine).rules;
    const passive = wears && rules.isPassive(rules.talent(wears).spell);
    auto w = given(class_, passive ? [rules.talent(wears).spell] : null, machine);
    if (wears && !passive)
        w.unit(me).talents ~= wears;
    foreach (ref power; w.unit(me).powers)
        power.parts = 100 * powerUnit;
    auto mine = drill(w, 1, me), theirs = drill(w, 2, foe);
    long[] all;
    foreach (i; 0 .. 20 * 60)
    {
        foreach (ref unit; w.units)
            unit.health = unit.health < 200_000 ? 200_000 : unit.health;
        step(w, mine.think(w, me, foe) ~ theirs.think(w, foe, me));
        foreach (ref event; w.events)
            event.match!((ref const Damaged hit) { if (hit.source == me) all ~= [i, hit.amount]; }, (ref const Healed heal) { if (heal.source == me) all ~= [i, heal.amount]; },
                (ref const CastLaunched use) { if (use.caster == me) all ~= [i, use.spell.value]; }, (ref const _) {});
    }
    return all;
}

unittest // Every spirit and every vow on every spec, with the real rows. Nothing breaks, and the same dice give the same fight. What each does for each spec is in spiritspecs
{
    const content = given(melee, null, machine).rules;
    TalentId[] parts;
    foreach (ref row; content.tables.talents)
        if (isPart(content, row.id))
            parts ~= row.id;
    assert(parts.length == 30);                 // 24 spirits and 6 vows
    struct Fight { ClassId class_; TalentId wears; }
    Fight[] fights;
    foreach (ref class_; content.tables.classButtons)
        if (class_.tag == TagId(mainAttack))
        {
            fights ~= Fight(class_.class_);
            foreach (part; parts)
                if (whyNotWear(content, class_.class_, [part]) == SetFailure.none)
                    fights ~= Fight(class_.class_, part);
        }
    foreach (ref fight; parallel(fights, 1))        // they know nothing of each other
    {
        const now = fought(fight.class_, fight.wears);
        assert(now.length, text("class ", fight.class_.value, ", talent ", fight.wears.value));
        assert(fight.wears || now == fought(fight.class_, TalentId.init));
    }
}

/// Everything that a spirit or a vow can be about, once, by its button: what came of it, line by line. Without the passives themselves.
private string[] lived(ClassId class_, const uint[] wears...)
{
    import engine.core.flags : Flags;
    import engine.core.math : Vec3;
    import engine.game.auras : addPassive, removeAuras;
    import engine.game.stats : refreshStats;
    import engine.game.control : Button, MoveInput;
    import engine.game.forms : hasButton;
    import engine.game.habits : isShown;
    import engine.game.heal : heal;
    import engine.game.launch : trigger;
    import std.math : PI;
    enum pin = SpellId(61), dash = SpellId(70);
    auto w = given(class_, null, hexer);
    const friend = w.spawn(melee, 80, 0, Body(Vec3(-6, -3, 0), 0));
    w.spawn(machine, 80, 1, Body(Vec3(0, 1, 0), PI));
    w.unit(me).talents = wears.map!(id => TalentId(id)).array;
    foreach (id; w.unit(me).talents)
        if (!spiritOf(w.rules, id) && w.rules.isPassive(w.rules.talent(id).spell))
            addPassive(w.rules, w.unit(me), w.rules.talent(id).spell, w.lastAuraId);
    settle(w.rules, w.unit(me), w.lastAuraId);
    refreshStats(w.rules, w.unit(me));
    w.unit(me).health = cast(int) w.unit(me).stat(Stat.maxHealth);
    string[] all;
    void note()
    {
        const unit = &w.unit(me);
        const row = w.rules.spell(button(w, class_, mainAttack));
        all ~= text(w.events, unit.health, " ", w.unit(foe).health, " ", unit.powers, w.unit(foe).powers, stored(*unit, row).count, " ", unit.body_.position, unit.cooldowns,
            w.units.map!(one => one.auras.filter!(aura => aura.length.count > 0).map!(aura => text(aura.spell, aura.length, aura.effects.map!(e => e.amount))).array).array,
            [121, 122, 123, 124].map!(id => hasButton(w, w.unit(me), w.rules.talent(TalentId(id)).spell)), isShown(w, *unit, button(w, class_, ultimate)));
    }
    void then(uint ms)
    {
        foreach (_; 0 .. ms / 50)
        {
            note();
            wait(w, 50);
        }
    }
    void press(SpellId spell, UnitId at, Flags!Button keys = Flags!Button(Button.forward))
    {
        w.unit(me).cooldowns = null;
        w.unit(me).globalCooldownEnds = w.now;
        step(w, [order(me, UseSpell(spell, at, 1, 0, spell == dash ? MoveInput(0, keys, 0) : MoveInput.init))]);
        then(1500);
    }
    foreach (_; 0 .. 3)                             // all that it stores
        press(button(w, class_, mainAttack), foe);
    then(6000);
    press(button(w, class_, setup), foe);
    removeAuras(w, w.unit(foe), AuraEnd.removed, (const ref aura) => aura.spell == pin);
    then(500);
    foreach (stunned; [false, true])
    {
        if (stunned)
            trigger(w, w.unit(foe), pin, me);
        w.unit(me).powers[Power.growths].parts = 4 * powerUnit;
        press(button(w, class_, defence), UnitId.init);
        blow(w, 30_000);
        then(500);
        press(button(w, class_, mainAttack), foe);
    }
    press(dash, foe);
    step(w, [order(me, UseSpell(dash, UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.back), 0)))]);
    trigger(w, w.unit(foe), pin, me);
    then(4000);
    w.unit(me).body_.position = Vec3(-6, -3, 0);
    press(dash, UnitId.init, Flags!Button(Button.back));
    foreach (ref row; w.rules.tables.effects)           // nobody is touched by it
        if (row.aura == AuraKind.schoolImmunity && row.schools.has(School.nature))
        {
            trigger(w, w.unit(foe), row.spell, foe);
            break;
        }
    press(button(w, class_, setup), foe);
    heal(w, friend, w.unit(me), SpellId.init, 10_000, Outcome.hit, false);
    foreach (ref power; w.unit(me).powers)
        power.parts = 100 * powerUnit;
    press(button(w, class_, ultimate), foe);
    then(4000);
    blow(w, 10_000_000);
    then(1000);
    return all;
}

unittest // Every one of the 24 spirits and six vows does something of its own once its moment comes
{
    const rules = given(melee, null, machine).rules;
    const plain = lived(weaponCaster), shown = lived(weaponCaster, 101);
    assert(plain == lived(weaponCaster));
    uint[] idle;
    foreach (ref row; rules.tables.talents)
    {
        const id = row.id.value;
        if (!isPart(rules, row.id))
            continue;
        if (id == 127)                      // One Form: a rule of the choice
            assert(whyNotWear(rules, weaponCaster, [row.id, TalentId(101), TalentId(114)]) == SetFailure.notOneKind);
        else if (id == 129)                 // Overtime: the others sleep
            assert(lived(weaponCaster, 101, id) != shown);
        else if (id == 121)                 // the living weapon has it already
            assert(lived(machine, id) != lived(machine));
        else if (lived(weaponCaster, id) == plain)
            idle ~= id;
    }
    assert(!idle.length, text(idle));
}
