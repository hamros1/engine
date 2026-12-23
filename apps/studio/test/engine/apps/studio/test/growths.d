/// Growths, the run and the reach of whoever runs, on the real rows.
module engine.apps.studio.test.growths;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : ran, stepsOf, strainAtStart;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.powers : costOf, nextPoint;
import engine.game.space : inMeleeReach;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), harden = SpellId(62);

/// One growth of the melee's. Its training makes the caster's time a third longer.
private uint growthSteps(const World w)
{
    return stepsOf(w.rules.powers[Power.growths].pointMs) * 4 / 3;
}

private int whole(World w, UnitId id = first)
{
    return w.unit(id).powers[Power.growths].whole;
}

unittest // One comes back every four seconds, or three for the caster. Four at most.
{
    foreach (who; [melee, caster])
    {
        auto w = duel(who, 1, caster);
        const steps = who == melee ? 240 : 180;
        assert(whole(w) == 4);
        w.unit(first).powers[Power.growths].parts = 0;
        foreach (n; 1 .. 5)
        {
            play(w, steps - 1);
            assert(whole(w) == n - 1);
            play(w, 1);
            assert(whole(w) == n);
        }
        play(w, 600);
        assert(whole(w) == 4);
    }
}

unittest // A Slash that lands brings the next one a second closer. One that misses does not.
{
    foreach (miss; [false, true])
    {
        auto w = duel(melee, 1, caster, miss);
        w.unit(first).powers[Power.growths].parts = 0;
        play(w, 1);
        const before = nextPoint(w, w.unit(first), Power.growths);
        assert(before == w.now + Ticks(growthSteps(w) - 1));
        play(w, 1, use(first, 53), order(first, StopAttack()));
        assert(nextPoint(w, w.unit(first), Power.growths) == before - Ticks(miss ? 0 : 60));
        assert(whole(w) == 0);
    }
}

unittest // Harden takes all that is left and gives 1,425 for each. With none it is refused.
{
    foreach (n; 0 .. 5)
    {
        auto w = duel(melee);
        auto a = &w.unit(first);
        a.powers[Power.growths].parts = n * powerUnit;
        assert(costOf(w, *a, w.rules.spell(harden)) == (n ? n : 1));
        assert(whyNot(w, *a, harden, UnitId.init, false) == (n ? CastFailure.none : CastFailure.notEnoughPower));
        play(w, 1, order(first, UseSpell(harden)));
        assert(hasAura(w, *a, AuraKind.absorb) == (n > 0) && whole(w) == 0);
        if (n)
            assert(a.auras[$ - 1].effects[0].amount == n * 14_500);
    }
}

unittest // 8.5 yards a second ahead and to the side, 5.5 backwards.
{
    foreach (way; [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(-1, 0, 0)])
    {
        auto w = duel(caster);
        const from = w.unit(first).body_.position;
        play(w, 60, order(first, Move(way, 0)));
        const went = w.unit(first).body_.position - from;
        const speed = way.x < 0 ? 5.5f : 8.33f;    // 8.5, and 2% less with a Speed of 4
        assert(abs(went.x - way.x * speed) < 0.001f && abs(went.y - way.y * speed) < 0.001f);
    }
}

unittest // WoW's 8/3 yards more for a melee ability when both run, and never for the auto attack
{
    // Two bodies east of each other: Rend reaches 5 yards, and 7.667 in a chase.
    CastFailure at(float gap, Vec3 mine, Vec3 theirs, float turned = 0)
    {
        auto w = duel(melee);
        play(w, 1, order(first, Move(mine, 0)), order(other, Move(theirs, turned)));
        w.unit(first).body_.position = Vec3(-3, -3, 0);
        w.unit(other).body_.position = Vec3(-3 + gap, -3, 0);
        assert(inMeleeReach(w, w.unit(first), w.unit(other)) == (gap <= 5));
        return whyNot(w, w.unit(first), rend, other, false);
    }
    enum east = Vec3(1, 0, 0), none = Vec3.init;
    assert(at(4.9f, none, none) == CastFailure.none);
    assert(at(5.1f, none, none) == CastFailure.outOfRange);
    assert(at(7.6f, east, east) == CastFailure.none);
    assert(at(7.7f, east, east) == CastFailure.outOfRange);
    assert(at(5.1f, east, none) == CastFailure.outOfRange);
    assert(at(5.1f, none, east) == CastFailure.outOfRange);
    assert(at(5.1f, east, east, PI) == CastFailure.outOfRange);     // whoever runs backwards does not count
}

unittest // Two presses in one step: whoever goes first changes with the step, not with the seat
{
    foreach (wait; [1, 2])
    {
        auto w = duel(melee, 58);
        play(w, wait);
        const hits = play(w, 1, use(first, 53), order(first, StopAttack()), use(other, 62));
        // The first unit goes first in the even steps, and Slash is through before Harden.
        const early = wait == 1;
        assert(hits.length == 1 && (hits[0].amount > 0) == early && (hits[0].absorbed > 0) == !early);
    }
}

unittest // A jump that waits is forgotten at death
{
    import engine.game.damage : apply, Hit;

    auto w = duel(melee);
    auto a = &w.unit(first);
    a.body_.jump = true;
    Hit hit = {source: other, target: first, schools: Schools(School.arcane), amount: 1_000_000};
    apply(w, hit);
    assert(!a.alive && !a.body_.jump);
    play(w, 5);
    assert(!a.tookOff && a.body_.medium == Medium.ground);
}

unittest // Whoever leaves stands still
{
    import engine.core.flags : Flags;
    import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
    import wire = engine.protocol.messages;

    auto w = duel(melee);
    const seats = [Seat("A", melee, 80, 0, Body(Vec3(-5, -3, 0))), Seat("B", caster, 80, 1, Body(Vec3(5, -3, 0), PI))];
    auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), w.rules, w.map, w.rules.tables.matchModes[0].id, 1, 1, seats, 1);
    area.enter(first);
    area.enter(other);
    area.advance();
    wire.MoveInput run = {newest: 1, inputs: [wire.Input(Flags!(wire.MoveButton)(wire.MoveButton.left), 0)]};
    area.receive(first, run);
    area.advance();
    area.advance();
    assert(area.state.unit(first).body_.position.y > -3);
    area.leave(first);
    const stood = area.state.unit(first).body_.position;
    foreach (_; 0 .. 30)
        area.advance();
    assert(area.state.unit(first).body_.position == stood);
}

unittest // The owner sees the next growth on its way, and what fills beside it. The opponent sees whole ones.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    pair.key(0, Key.digit6);
    pair.run(125);
    const own = pair.windows[0].screen.player;
    assert(own.maxPower == 4 && own.power == 0 && own.powerLabel == "0 / 4");
    // About two seconds of the first growth, of a quarter. At four seconds a growth this is 0.09 to 0.14.
    const w = pair.connections[0].view.world, grown = 125f / growthSteps(w) / 4;
    assert(own.powerShare > grown * 0.7f && own.powerShare < grown * 1.075f);
    const strain = strainAtStart(w);
    assert(own.secondaryLabel == text(strain, " Strain") && own.secondaryShare == strain / 100f);
    assert(!pair.windows[0].screen.slots[7].glows);
    pair.key(1, Key.tab);
    pair.run(2);
    const seen = pair.windows[1].screen.target;
    assert(seen.maxPower == 4 && seen.power == 0 && seen.powerShare == 0 && !seen.secondaryLabel.length);
}

unittest // The buttons say which way to go: red is too far away, and Lunge goes dark within five yards
{
    foreach (gap; [3f, 12f, 30f])
    {
        auto pair = new Pair(false, melee, caster, gap, "free");
        pair.key(0, Key.tab);
        pair.run(3);
        const slots = pair.windows[0].screen.slots;
        assert(slots[0].tooFar == (gap > 5) && !slots[0].tooNear && slots[0].usable);
        assert(slots[6].tooNear == (gap < 5) && slots[6].tooFar == (gap > 25));
        assert(!slots[5].tooFar && !slots[5].tooNear);      // Harden needs nobody
    }
}

unittest // The same with three: of any two, each goes first every second step
{
    foreach (wait; [1, 2, 3, 4])
    {
        auto w = duel(melee, 58);
        w.spawn(caster, 80, 1, Body(Vec3(0, -4, 0), PI));
        play(w, wait);
        foreach (late; [2u, 3u])
        {
            auto copy = duel(melee, 58);
            copy.spawn(caster, 80, 1, Body(Vec3(0, -4, 0), PI));
            play(copy, wait);
            Command strike = use(first, 53);
            strike.action = UseSpell(slash, UnitId(late));
            const hits = play(copy, 1, strike, order(first, StopAttack()), use(UnitId(late), 62));
            assert(hits.length == 1 && (hits[0].absorbed == 0) == (wait % 2 == 1));
        }
    }
}

unittest // A jump is no way out of the tendril: whoever is in the air falls straight down
{
    foreach (when; [0, 5, 8])
    {
        auto w = duel(melee);
        w.unit(first).body_.position = Vec3(-12, -3, 0);
        w.unit(other).body_.position = Vec3(0, -3, 0);
        const east = Vec3(1, 0, 0);
        play(w, 1, use(first, 68), order(other, Move(east, 0, when == 0)));
        foreach (i; 1 .. 9)
            play(w, 1, order(other, Move(east, 0, when == i)));
        const held = w.unit(other).body_.position;
        assert(w.unit(other).body_.medium == Medium.air);
        while (w.unit(first).body_.travel.remaining)
        {
            assert(w.unit(other).body_.position.x == held.x);
            play(w, 1, order(other, Move(east, 0)));
        }
        // 1.5 short of where it stood, and the nine steps that it ran
        assert(abs(w.unit(other).body_.position.x - w.unit(first).body_.position.x - 1.5f - ran(w, 9)) < 0.15f);
        assert(inMeleeReach(w, w.unit(first), w.unit(other)));
    }
}

unittest // The time to the next growth is told to its owner and to nobody else
{
    import engine.protocol : decode, Opcode;
    import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
    import wire = engine.protocol.messages;

    auto w = duel(melee);
    const seats = [Seat("A", melee, 80, 0, Body(Vec3(-2, -3, 0))), Seat("B", caster, 80, 1, Body(Vec3(0, -3, 0), PI))];
    auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), w.rules, w.map, w.rules.tables.matchModes[0].id, 1, 1, seats, 1);
    foreach (who; [first, other])
        area.enter(who);
    area.advance();
    area.receive(first, wire.CastSpell(1, 62));
    foreach (_; 0 .. 30)
        area.advance();
    foreach (who; [first, other])
    {
        uint told;
        foreach (event; area.take(who))
            if (event.op == Opcode.vitals)
            {
                const m = decode!(wire.Vitals)(event.body_);
                if (m.unit != 1)
                    continue;
                assert(m.power == 0 && (m.nextPowerMs > 0) == (who == first));
                told++;
            }
        assert(told);
    }
}
