/// The marks of the curse user's melee are heavy: 8% slower for each, 40% with five. PLANS.md, section 49. On the real rows, worked out by hand.
module engine.apps.studio.test.weight;

import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : tipsOf;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.movement : Move;
import engine.game.space : paceOf = limitsOf;
import engine.game.unit;
import engine.game.wards : dispel;
import engine.game.world : World;
import std.algorithm : any, canFind, filter;
import std.conv : text;
import std.math : isClose;

private enum one = UnitId(1), two = UnitId(2);
private enum melee = ClassId(8), caster = ClassId(9), healer = ClassId(11), weapon = ClassId(3), machine = ClassId(5);
private enum mark = SpellId(129), execute = SpellId(131), detonate = SpellId(140), shed = SpellId(239), reboot = SpellId(102), awakened = SpellId(400),
    wire = SpellId(116), floating = SpellId(267);

private World marked(ClassId who, uint marks, ClassId whom = weapon)
{
    auto w = duel(who, 3, whom);
    foreach (_; 0 .. marks)
        trigger(w, w.unit(one), mark, two);
    assert(marksOn(w, one, w.unit(two)) == marks);
    return w;
}

/// In percent of its own pace, forwards. 100 is as fast as ever.
private double pace(World w)
{
    auto free = duel(weapon, 3, w.unit(two).class_);
    return paceOf(w, w.unit(two)).forward / paceOf(free, free.unit(two)).forward * 100;
}

/// The damage of the marks at each bite.
private double bite(World w)
{
    foreach (ref aura; w.unit(two).auras)
        if (aura.spell == mark)
            return aura.effects[0].amount;
    return 0;
}

unittest // 8, 16, 24, 32, 40, and a sixth adds nothing. Those of the caster and the healer weigh nothing
{
    foreach (uint n; 0 .. 6)
    {
        assert(isClose(pace(marked(melee, n)), 100 - 8 * n, 1e-5), text(n, " ", pace(marked(melee, n))));
        foreach (who; [caster, healer])
        {
            auto w = marked(who, n);
            assert(isClose(pace(w), 100, 1e-5) && !hasAura(w, w.unit(two), AuraKind.speedDown));
        }
    }
    auto w = marked(melee, 5);
    trigger(w, w.unit(one), mark, two);
    assert(isClose(pace(w), 60, 1e-5));
}

unittest // One second on foot with five marks is 60% of the way
{
    double way(uint marks)
    {
        auto w = marked(melee, marks);
        const from = w.unit(two).body_.position;
        play(w, 60, order(two, Move(Vec3(0, 1, 0), 0)));
        return length(w.unit(two).body_.position - from);
    }
    const free = way(0), heavy = way(5);
    assert(free > 5 && isClose(heavy / free, 0.6, 0.02), text(free, " ", heavy));
}

unittest // Marks used up take their weight along: Detonate spends all, one at a time leaves the others. So does a dispel, which takes the whole mark
{
    import engine.game.marks : spendMarks;
    auto w = marked(melee, 5);
    foreach (left; [4, 3, 2, 1, 0])
    {
        spendMarks(w, w.unit(one), w.unit(two), w.rules.spell(detonate), 1);
        assert(marksOn(w, one, w.unit(two)) == left && isClose(pace(w), 100 - 8 * left, 1e-5), text(left, " ", pace(w)));
    }
    w = marked(melee, 5);
    dispel(w, w.unit(two), 1);
    assert(!marksOn(w, one, w.unit(two)) && isClose(pace(w), 100, 1e-5));
}

unittest // Shed Skin, Reboot and an Awakening end the slow. The marks stay, with their damage and their time. The next mark brings all of the slow back
{
    foreach (escape; [shed, reboot, awakened])
    {
        auto w = marked(melee, 4, escape == reboot ? machine : weapon);
        const before = bite(w);
        const ends = w.unit(two).auras.filter!(a => a.spell == mark).front.ends;
        trigger(w, w.unit(two), escape, two);
        assert(!hasAura(w, w.unit(two), AuraKind.speedDown), text(escape));
        assert(marksOn(w, one, w.unit(two)) == 4 && before > 1200 && bite(w) == before);
        assert(w.unit(two).auras.filter!(a => a.spell == mark).front.ends == ends);
        trigger(w, w.unit(one), mark, two);
        assert(marksOn(w, one, w.unit(two)) == 5 && isClose(w.unit(two).auras.filter!(a => a.spell == mark).front.effects[2].amount, 40));
    }
}

unittest // The strongest slow counts, and they do not add up. What is no mark ends as a whole, as before
{
    foreach (n, left; [2: 70, 5: 60])
    {
        auto w = marked(melee, n);
        w.spawn(ClassId(7), 80, 0, Body(Vec3(-3, 0, 0), 0));
        trigger(w, w.unit(UnitId(3)), wire, two);
        assert(isClose(pace(w), left, 1e-5), text(n, " ", pace(w)));
        trigger(w, w.unit(two), shed, two);
        assert(!w.unit(two).auras.any!(a => a.spell == wire) && marksOn(w, one, w.unit(two)) == n && isClose(pace(w), 100, 1e-5));
    }
}

unittest // Whom nothing slows keeps the marks, and has their weight when that is over
{
    auto w = marked(melee, 3, ClassId(10));
    trigger(w, w.unit(two), floating, two);
    assert(hasAura(w, w.unit(two), AuraKind.unslowed) && marksOn(w, one, w.unit(two)) == 3 && pace(w) >= 100);
}

unittest // The text says so to the melee, with the numbers of the rows
{
    auto w = marked(melee, 3);
    auto tips = tipsOf(w);
    const cut = tips.buttonTooltip(w, one, SpellId(130)).description;
    assert(cut.canFind("Each slows by 8%, five by 40%."), cut);
}

unittest // Whoever is marked reads how much it is now, and nothing about it when it is gone or was never there
{
    auto tips = tipsOf(marked(melee, 0));
    string read(World w)
    {
        foreach (ref aura; w.unit(two).auras)
            if (aura.spell == mark)
                return tips.auraTooltip(w, aura).description;
        assert(false);
    }
    auto w = marked(melee, 3);
    assert(read(w).canFind("Slows by 24%."), read(w));
    trigger(w, w.unit(two), shed, two);
    assert(!read(w).canFind("Slows"), read(w));
    assert(!read(marked(caster, 3)).canFind("Slows"));
}

unittest // Online the client of the one who is marked knows the weight, and that it is gone while the marks are still there. Without that it would walk too far ahead
{
    auto pair = new Pair(true, melee, weapon, 3, "free");
    auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
    pair.run(20);
    double seen()
    {
        double most = 0;
        const w = pair.connections[1].view.world;
        foreach (ref unit; w.units)
            foreach (ref aura; unit.auras)
                foreach (ref effect; aura.effects)
                    if (aura.spell == mark && w.rules.effect(effect.def).aura == AuraKind.speedDown)
                        most = effect.amount;
        return most;
    }
    foreach (_; 0 .. 3)
        trigger(server, server.unit(one), mark, two);
    pair.run(40);
    assert(seen() == 24, text(seen()));
    trigger(server, server.unit(two), shed, two);
    pair.run(40);
    assert(seen() == 0 && marksOn(server, one, server.unit(two)) == 3, text(seen()));
}
