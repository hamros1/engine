/// The machine body, melee, made again: buttons that change, the new ones and its talents. Amounts and steps are worked out by hand.
/// Force 6 makes all damage 4% more.
module engine.apps.studio.test.machineforms;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.talents : with_;
import engine.core.math : length, Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : buttonsOf, Change, changesOf, current, Form, hasButton;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.space : limitsOf;
import engine.game.step;
import engine.game.unit;
import engine.game.uses : mostUses, stored;
import engine.game.world : World;
import std.algorithm : all, any, canFind, count, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum machine = ClassId(5), melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum strike = SpellId(94), rush = SpellId(95), launcher = SpellId(99), hamstring = SpellId(100), vent = SpellId(101);
private enum barrage = SpellId(203), blow = SpellId(204), reel = SpellId(205), palm = SpellId(206), burningRush = SpellId(208),
    burning = SpellId(209), meltdown = SpellId(210), core = SpellId(211), missiles = SpellId(212), bunker = SpellId(213), wire = SpellId(214),
    bothFists = SpellId(216), twin = SpellId(217), shed = SpellId(218), barrier = SpellId(219), sink = SpellId(220),
    afterburner = SpellId(221);

private int heat(World w) => w.unit(one).powers[Power.heat].whole;
private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private Damaged[] of(Damaged[] hits, SpellId spell) => hits.filter!(h => h.spell == spell).array;

private bool each(Damaged[] hits, int amount)
{
    return hits.all!(h => abs(h.amount - amount) <= 1);
}

private World ready(int points = 0, float apart = 3, ClassId other = melee)
{
    auto w = duel(machine, 5, other);
    w.unit(two).body_.position.x = w.unit(one).body_.position.x + apart;
    if (points)
        gain(w, w.unit(one), Power.heat, points);
    return w;
}

private void learn(World w, SpellId spell)
{
    foreach (ref row; w.rules.tables.talents)
        if (row.class_ == machine && row.spell == spell)
        {
            w.now = Tick(2400);
            assert(!hasButton(w, w.unit(one), spell));
            play(w, 1, order(one, ChooseTalent(row.id)));
            assert(hasButton(w, w.unit(one), spell) && !has(w, one, spell));
        }
}

/// With a talent that is a button.
private World taught(SpellId spell, int points = 0, float apart = 3)
{
    auto w = ready(0, apart);
    learn(w, spell);
    if (points)
        gain(w, w.unit(one), Power.heat, points);
    return w;
}

private Command steered(SpellId spell, float facing)
{
    MoveInput input = {facing: facing};
    input.buttons.add(Button.forward);
    return order(one, UseSpell(spell, UnitId.init, 0, 0, input));
}

unittest // What a passive changes: five buttons of the class by heat, one by each of two talents, and none by a third. A shape can lead back to the first.
{
    const rules = duel(machine).rules;
    Change change(SpellId button, SpellId form, uint from = 0) => Change(button, Form(form, from));
    assert(changesOf(rules, SpellId(201)) == [change(strike, barrage, 50), change(launcher, reel, 50), change(hamstring, palm, 50),
        change(rush, burningRush, 50), change(vent, meltdown, 100), Change(strike, Form(SpellId(452), 0, true))]);     // and Piston Jab while Strike is empty
    assert(changesOf(rules, bothFists) == [change(core, twin)]);
    assert(changesOf(rules, barrier) == [change(SpellId(172), sink)]);
    assert(!changesOf(rules, afterburner).length);
    assert(changesOf(rules, SpellId(63)) == [change(SpellId(225), SpellId(226)), Change(SpellId(53), Form(SpellId(451), 0, true)),
        Change(SpellId(53), Form(SpellId(456), 0, true))]);                                  // the living weapon's melee: Whip, and Elbow Blade of both kinds
    assert(changesOf(rules, SpellId(227)) == [change(SpellId(225), SpellId(225)), change(SpellId(53), SpellId(230)), change(SpellId(54), SpellId(233)),
        change(SpellId(55), SpellId(235))]);                                                // the Drill
}

unittest // Five buttons change at 50, and Vent again at 100. Whoever names either gets what the button is now.
{
    foreach (points, vents; [49: vent, 50: vent, 99: vent, 100: meltdown])
    {
        auto w = ready(points);
        const hot = points >= 50;
        foreach (base, form; [strike: barrage, launcher: reel, hamstring: palm, rush: burningRush])
            assert(current(w, w.unit(one), base) == (hot ? form : base) && current(w, w.unit(one), form) == (hot ? form : base));
        assert(current(w, w.unit(one), vent) == vents);
    }
    // The fight has no talents yet: the buttons of the talents are not there.
    auto w = ready();
    assert(hasButton(w, w.unit(one), bunker) && !hasButton(w, w.unit(one), shed) && !hasButton(w, w.unit(one), bothFists));
    assert(buttonsOf(w.rules, machine, 80).canFind(shed) && !buttonsOf(w.rules, machine, 80).canFind(bothFists));
}

unittest // Three Strikes are stored and one comes back in 120 steps. A Barrage takes two of them.
{
    auto w = ready();
    foreach (left; [2, 1, 0])
    {
        play(w, left ? 57 : 1, use(one, strike.value));        // 55 steps of the global cooldown
        assert(stored(w.unit(one), w.rules.spell(strike)).count == left, text(left));
    }
    w.unit(one).globalCooldownEnds = w.now;         // it would hide the other one
    assert(current(w, w.unit(one), strike) == SpellId(452) && whyNot(w, w.unit(one), SpellId(452), two, false) == CastFailure.none);      // Piston Jab meanwhile
    play(w, 120 - 2 * 57);
    assert(stored(w.unit(one), w.rules.spell(strike)).count == 1);

    auto hot = ready(50);
    play(hot, 1, use(one, strike.value));
    assert(has(hot, one, barrage) && stored(hot.unit(one), hot.rules.spell(strike)).count == 1);
    play(hot, 100);
    assert(current(hot, hot.unit(one), barrage) == SpellId(452));
    play(hot, 80);
    assert(whyNot(hot, hot.unit(one), barrage, two, false) == CastFailure.none);
}

unittest // Barrage: five blows of 4,160 in 90 steps, on the move, to everybody ahead within 8 yards. Nobody behind.
{
    auto w = ready(50);
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(7, 1, 0)));
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(-3, 0, 0)));
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(9.5f, 0, 0)));
    const hits = of(play(w, 95, use(one, strike.value), order(one, StopAttack())), blow);
    assert(hits.count!(h => h.target == two) == 5 && hits.count!(h => h.target == UnitId(3)) == 5 && hits.length == 10 && each(hits.dup, 4160), text(hits));
    assert(!has(w, one, barrage) && heat(w) == 70);

    // A stun ends it.
    auto stopped = ready(50);
    play(stopped, 20, use(one, strike.value));
    trigger(stopped, stopped.unit(two), SpellId(61), one);
    assert(!has(stopped, one, barrage));
}

unittest // Reel at once: 20,800, and he is with them. It shares the 480 steps of Launcher.
{
    auto w = ready(50, 15);
    const from = w.unit(two).body_.position;
    const hits = of(play(w, 30, use(one, launcher.value), order(one, StopAttack())), reel);
    assert(hits.length == 1 && each(hits.dup, 20_800));
    assert(length(w.unit(one).body_.position - from) < 5.01f && length(w.unit(two).body_.position - from) < 0.01f);
    play(w, 60);
    w.unit(one).powers[Power.heat].parts = 0;
    assert(whyNot(w, w.unit(one), launcher, two, false) == CastFailure.cooldown);
}

unittest // Shock Palm: 0.6 s of wind-up on the move, 10,400, and a stun. A Pile Bunker inside it deals 72,800 instead of 36,400.
{
    foreach (opened; [true, false])
    {
        auto w = ready(50);
        if (opened)
        {
            play(w, 1, use(one, hamstring.value), order(one, StopAttack()));
            assert(w.unit(one).isCasting && !has(w, two, palm));
            const hits = of(play(w, 45), palm);
            assert(hits.length == 1 && each(hits.dup, 10_400) && hasAura(w, w.unit(two), AuraKind.stun));
            play(w, 30);        // the global cooldown, as a player has it
        }
        const driven = of(play(w, 80, use(one, bunker.value), order(one, StopAttack())), bunker);
        assert(driven.length == 1 && each(driven.dup, opened ? 72_800 : 36_400) && (driven[0].outcome == Outcome.critical) == opened, text(driven));
    }
    // Whoever is gone when it lands is not hit.
    auto w = ready(50);
    play(w, 20, use(one, hamstring.value), order(one, StopAttack()));
    w.unit(two).body_.position.x += 9;
    assert(!of(play(w, 60), palm).length && !hasAura(w, w.unit(two), AuraKind.stun));
}

unittest // Pile Bunker: 35,000 x 1.04 on the move, and a shield is gone before, not worn down.
{
    auto w = ready();
    trigger(w, w.unit(two), SpellId(62), two);       // Harden
    assert(hasAura(w, w.unit(two), AuraKind.absorb));
    play(w, 1, use(one, bunker.value), order(one, StopAttack()));
    assert(w.unit(one).isCasting);
    const hits = of(play(w, 10, order(one, Move(Vec3(0, 1, 0), 0))) ~ play(w, 60, order(one, Move(Vec3.init, 0))), bunker);
    assert(hits.length == 1 && each(hits.dup, 36_400) && !hasAura(w, w.unit(two), AuraKind.absorb), text(hits));
}

unittest // Core Shot: 500 for each of 60, walking, and for 180 steps no heat comes in.
{
    auto cold = ready(49);
    assert(whyNot(cold, cold.unit(one), core, two, false) == CastFailure.notEnoughPower);
    auto w = ready(60, 15);
    play(w, 1, use(one, core.value));
    play(w, 20, order(one, Move(Vec3(0, 1, 0), 0)));
    assert(w.unit(one).isCasting);
    const hits = of(play(w, 90, order(one, Move(Vec3.init, 0))), core);
    assert(hits.length == 1 && each(hits.dup, 31_200) && heat(w) == 0 && has(w, one, core), text(hits));
    gain(w, w.unit(one), Power.heat, 30);
    assert(heat(w) == 0);
    play(w, 180);
    gain(w, w.unit(one), Power.heat, 30);
    assert(heat(w) == 30);
}

unittest // Six missiles of 4,160: all at one, or three each at two. None through a wall, and none without anybody to find.
{
    foreach (others; [1, 2])
    {
        auto w = ready(0, 10);
        if (others == 2)
            w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(0, 10, 0)));
        learn(w, missiles);
        const hits = of(play(w, 120, use(one, missiles.value), order(one, StopAttack())), missiles);
        foreach (i; 0 .. others)
            assert(hits.count!(h => h.target == UnitId(2 + i)) == 6 / others, text(hits));
        assert(hits.length == 6 && each(hits.dup, 4160) && heat(w) <= 15);
    }
    // The pillar of three yards at (6, 6) between them, then not.
    foreach (hidden; [true, false])
    {
        auto w = taught(missiles, 0, 10);
        w.unit(one).body_.position = Vec3(6, 3, 0);
        w.unit(two).body_.position = hidden ? Vec3(6, 9, 0) : Vec3(12, 3, 0);
        assert(of(play(w, 120, use(one, missiles.value), order(one, StopAttack())), missiles).length == (hidden ? 0 : 6));
    }
    auto alone = taught(missiles, 0, 10);
    alone.unit(two).alive = false;
    const reason = whyNot(alone, alone.unit(one), missiles, UnitId.init, false);
    assert(reason == CastFailure.noTarget, text(reason));
}

unittest // Meltdown only at a hundred: 700 each within 10 yards, and they fly 8. That is 72,800, and it ends the alarm.
{
    auto w = ready(100, 9);
    play(w, 1);
    assert(has(w, one, SpellId(223)));
    const from = w.unit(two).body_.position.x;
    const hits = of(play(w, 40, use(one, vent.value), order(one, StopAttack())), meltdown);
    assert(hits.length == 1 && each(hits.dup, 72_800) && abs(w.unit(two).body_.position.x - from - 8) < 0.05f, text(hits));
    assert(heat(w) == 0 && !has(w, one, SpellId(223)));
    assert(w.zones.count!(z => w.rules.zone(z.def).spell == meltdown) == 3, text(w.zones.length));        // Hot Shells, as after a Vent
    play(w, 130);
    assert(!has(w, one, SpellId(224)));
}

unittest // The path of a Burning Rush: 3,120 every 30 steps to whoever stands on it, for 240 steps, and nothing beside it.
{
    auto w = ready(50, 10);
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(5, 4, 0)));
    const hits = of(play(w, 300, use(one, rush.value), order(one, StopAttack())), burning);
    assert(hits.length == 8 && each(hits.dup, 3120) && hits.all!(h => h.target == two), text(hits.length));
    assert(!w.zones.length);
}

unittest // Wire: to the wall within 25 yards of where he steers. The outer walls stand 22 yards from the middle, so from x = -14 it is 8 yards one way and 36 the other: nothing happens there, and nothing is spent.
{
    foreach (flies; [true, false])
    {
        auto w = taught(wire);
        w.unit(one).body_.position.x = -14;
        const from = w.unit(one).body_.position;
        play(w, 1, steered(wire, flies ? PI : 0));
        assert((w.unit(one).body_.travel.remaining > 0) == flies && stored(w.unit(one), w.rules.spell(wire)).count == !flies);
        play(w, 60);
        const way = from.x - w.unit(one).body_.position.x;
        assert(flies ? way > 6 && way <= 8 : abs(way) < 0.01f, text(way));
    }
}

unittest // Both Fists: 700 each for everybody on a line of 30 yards. The line lies still for the last 42 steps.
{
    auto w = ready(0, 8);
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(12, 1, 0)));
    w.spawn(melee, 80, 1, Body(w.unit(one).body_.position + Vec3(8, 5, 0)));
    play(w, 1, order(one, ChooseTalent(TalentId(18))));
    gain(w, w.unit(one), Power.heat, 60);
    assert(has(w, one, bothFists) && current(w, w.unit(one), core) == twin);
    const hits = of(play(w, 160, use(one, core.value), order(one, StopAttack())), twin);
    assert(hits.length == 2 && each(hits.dup, 43_680) && !hits.any!(h => h.target == UnitId(4)), text(hits));
}

unittest // Shed Armour: 30% faster for 360 steps, no slow counts, and he takes 15% more.
{
    auto w = taught(shed);
    trigger(w, w.unit(two), hamstring, one);
    assert(limitsOf(w, w.unit(one)).forward < 1);
    play(w, 1, use(one, shed.value));
    assert(abs(limitsOf(w, w.unit(one)).forward - 1.06f * 1.3f) < 0.07f, text(limitsOf(w, w.unit(one)).forward));
    int[2] taken;
    foreach (i; 0 .. 2)
    {
        auto hit = i ? w : taught(shed);
        foreach (h; play(hit, 1, order(one, StopAttack()), use(two, 53)))
            if (h.target == one && h.spell == SpellId(53))
                taken[i] = h.amount;
    }
    assert(abs(taken[1] - taken[0] * 1.15) <= 2 && taken[0] > 0, text(taken));
}

unittest // Attack Barrier: the swallowed ability is locked for 180 steps.
{
    auto w = with_(machine, barrier, caster);
    play(w, 1, order(one, UseSpell(SpellId(172), one)));
    assert(w.unit(one).auras.any!(a => a.spell == sink), text(w.unit(one).auras.map!(a => a.spell.value)));
    w.unit(two).body_.position.x = w.unit(one).body_.position.x + 8;
    play(w, 40, use(two, 65));
    assert(!has(w, one, sink) && whyNot(w, w.unit(two), SpellId(65), one, false) != CastFailure.none);
    play(w, 185);
    assert(whyNot(w, w.unit(two), SpellId(65), one, false) == CastFailure.none);
}

unittest // Afterburner: 15 yards the way he runs, also from the air.
{
    foreach (jumps; [false, true])
    {
        auto w = taught(afterburner, 0, 3);
        if (jumps)
        {
            w.unit(one).body_.position.z += 4;
            w.unit(one).body_.medium = Medium.air;
        }
        const from = w.unit(one).body_.position;
        play(w, 60, steered(afterburner, PI / 2));
        const way = w.unit(one).body_.position - from;
        assert(abs(way.y - 15) < 0.6f && abs(way.x) < 0.1f, text(jumps, way));
    }
}
