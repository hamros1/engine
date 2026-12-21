/// Growths, the run and the reach of whoever runs, on the real rows.
module engine.apps.studio.test.growths;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.online : Pair;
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
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2);
private enum slash = SpellId(53), bind = SpellId(56), harden = SpellId(62);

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
        auto w = duel(melee);
        w.unit(first).powers[Power.growths].parts = 0;
        play(w, 1);
        const before = nextPoint(w, w.unit(first), Power.growths);
        assert(before == w.now + Ticks(239));
        w.random = Random(miss ? 644 : 58);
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
            assert(a.auras[$ - 1].effects[0].amount == n * 1425);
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
        const speed = way.x < 0 ? 5.5f : 8.5f;
        assert(abs(went.x - way.x * speed) < 0.001f && abs(went.y - way.y * speed) < 0.001f);
    }
}

unittest // WoW's 8/3 yards more for a melee ability when both run, and never for the auto attack
{
    // Two bodies east of each other: Bind reaches 5 yards, and 7.667 in a chase.
    CastFailure at(float gap, Vec3 mine, Vec3 theirs, float turned = 0)
    {
        auto w = duel(melee);
        play(w, 1, order(first, Move(mine, 0)), order(other, Move(theirs, turned)));
        w.unit(first).body_.position = Vec3(-3, -3, 0);
        w.unit(other).body_.position = Vec3(-3 + gap, -3, 0);
        assert(inMeleeReach(w, w.unit(first), w.unit(other)) == (gap <= 5));
        return whyNot(w, w.unit(first), bind, other, false);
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
    Hit hit = {source: other, target: first, schools: Schools(School.arcane), amount: 100_000};
    apply(w, hit);
    assert(!a.alive && !a.body_.jump);
    play(w, 5);
    assert(!a.tookOff && a.body_.medium == Medium.ground);
}

unittest // Whoever leaves stands still
{
    import engine.core.flags : Flags;
    import engine.server.area : Area, AreaDef, Seat;
    import wire = engine.protocol.messages;

    auto w = duel(melee);
    const seats = [Seat("A", melee, 80, 0, Body(Vec3(-5, -3, 0))), Seat("B", caster, 80, 1, Body(Vec3(5, -3, 0), PI))];
    auto area = new Area(AreaDef(1, 533, 543, 3), w.rules, w.map, w.rules.tables.matchModes[0].id, 1, 1, seats, 1);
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
    assert(own.powerShare > 0.09f && own.powerShare < 0.14f);      // about two of four seconds, of a quarter
    assert(own.secondaryLabel == "50 Strain" && own.secondaryShare == 0.5f);
    assert(!pair.windows[0].screen.slots[7].glows);
    pair.key(1, Key.tab);
    pair.run(2);
    const seen = pair.windows[1].screen.target;
    assert(seen.maxPower == 4 && seen.power == 0 && seen.powerShare == 0 && !seen.secondaryLabel.length);
}
