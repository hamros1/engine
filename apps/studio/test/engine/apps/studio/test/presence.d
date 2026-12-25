/// Somebody leaves, with the spells of our own classes: what ties two units ends, and what is only left behind goes on. Worked out by hand.
module engine.apps.studio.test.presence;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.online : ofSpells, Pair;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.channel : heldBy;
import engine.game.control : Button, MoveInput;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.presence : rest;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import wire = engine.protocol.messages;
import engine.protocol.seats : Renamed;
import engine.core.bytes : WireException;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.exception : assertThrown;
import std.math : PI;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3), healer = ClassId(6), curser = ClassId(9), mind = ClassId(10), hacker = ClassId(7), curseHealer = ClassId(11);
private enum one = UnitId(1), two = UnitId(2);
private enum core = SpellId(72), tether = SpellId(89), thread = SpellId(109), cable = SpellId(116);
private enum infest = SpellId(58), lunge = SpellId(68), wreath = SpellId(143), ward = SpellId(159), tithe = SpellId(160), ghost = SpellId(171);

private World empty(string set = "free", ulong seed = 1)
{
    const content = Content.named("../..", set);
    const rules = new Rules(even(content.load!Tables));
    return new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed);
}

/// Two of them ten yards apart, and a third on each side at the wall, so that the match goes on.
private World pair(ClassId a, ClassId b, ubyte sideOfB = 1)
{
    auto w = empty;
    w.spawn(a, 80, 0, Body(Vec3(-5, 0, 0), 0));
    w.spawn(b, 80, sideOfB, Body(Vec3(5, 0, 0), PI));
    foreach (ubyte side; 0 .. 2)
        w.spawn(melee, 80, side, Body(Vec3(-20, side ? 15 : -15, 0), 0));
    return w;
}

private bool has(const World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private GameEvent[] run(World w, int steps, Command[] commands...)
{
    GameEvent[] all;
    foreach (i; 0 .. steps)
        all ~= step(w, i ? null : commands).dup;
    return all;
}

unittest // Thread and Tether hang between two. Whichever of them leaves, it is gone at once, and it does not snap.
{
    foreach (friendly; [true, false])
        foreach (leaver; [one, two])
        {
            auto w = friendly ? pair(healer, melee, 0) : pair(caster, melee);
            const spell = friendly ? thread : tether;
            run(w, 100, order(one, UseSpell(spell, two)));
            assert(has(w, two, spell));
            w.leave(leaver);
            if (leaver == one)
                assert(!has(w, two, spell));
            const events = run(w, 60);
            size_t heard;
            foreach (ref event; events)
                event.match!((const Damaged _) { assert(false); }, (const Healed _) { assert(false); },
                    (const AuraRemoved gone) { heard += gone.spell == spell; }, (const _) {});
            assert(heard == (leaver == one));       // of one who has left there is nothing to tell
        }
}

unittest // Wire is held on somebody. When one of the two leaves nobody holds anything, and the caster can go on with something else.
{
    foreach (leaver; [one, two])
    {
        auto w = pair(hacker, melee);
        run(w, 30, order(one, UseSpell(cable, two)));
        assert(heldBy(w, one).spell == cable);
        w.leave(leaver);
        assert(!heldBy(w, one).spell && (leaver == two || !has(w, two, cable)));
        assert(!run(w, 120).any!((ref e) => e.match!((const Damaged _) => true, (const _) => false)));
    }
}

unittest // Open Core: before its line lies there the cast stops with its target. Afterwards it goes off without one.
{
    foreach (laid; [false, true])
    {
        auto w = pair(caster, melee);
        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        run(w, 60, order(one, UseSpell(core, two)));
        while (laid && !w.zones.length)
            step(w, null);
        assert(w.unit(one).isCasting && w.zones.length == laid);
        w.leave(two);
        assert(w.unit(one).isCasting == laid);
        const launched = run(w, 190).count!((ref e) => e.match!((const CastLaunched l) => l.spell == core, (const _) => false));
        assert(launched == laid && !w.zones.length);
    }
}

unittest // A place goes with its owner, without the spell that it would have ended with.
{
    auto w = pair(mind, melee);
    run(w, 1, order(one, UseSpell(SpellId(152), one)));
    assert(w.zones.length == 1 && w.zones[0].owner == one);
    w.leave(one);
    assert(!w.zones.length);
    assert(!run(w, 120).any!((ref e) => e.match!((const Damaged _) => true, (const _) => false)));
}

private Damaged[] harm(World w, UnitId who, GameEvent[] events)
{
    Damaged[] hits;
    foreach (ref event; events)
        event.match!((const Damaged d) { if (d.target == who) hits ~= d; }, (const _) {});
    return hits;
}

private void strike(World w, UnitId source, UnitId target, double amount)
{
    Hit hit = {source: source, target: target, schools: Schools(School.fire), amount: amount};
    apply(w, hit);
}

unittest // An enemy's Wreath, 7 yards around where the unit stood. Being brought back is no step over its edge, whether out of it or into its middle.
{
    foreach (dead; [false, true])
        foreach (goal; [Vec3(5, 14, 0), Vec3(5, 3, 0)])
        {
            auto w = pair(curser, melee);
            run(w, 30, order(one, UseSpell(wreath, two)));
            assert(w.zones.length == 1 && w.zones[0].within == [two]);
            if (dead)
                strike(w, one, two, 1e6);
            assert(w.unit(two).alive == !dead);
            w.restore(two, Body(goal, 0));
            assert(!harm(w, two, run(w, 60)).length && w.zones.length == 1);
            // One step over the edge from there: 33,000 and 4% for a Force of 6.
            w.unit(two).body_.position = goal.y == 14 ? Vec3(5, 3, 0) : Vec3(5, 14, 0);
            const burnt = harm(w, two, run(w, 60));
            assert(burnt.length == 1 && burnt[0].amount == 34_320, text(burnt));
        }
}

unittest // Nor is coming into the area. And with its owner the ring is gone, also when they are only brought back.
{
    auto w = pair(curser, melee);
    run(w, 30, order(one, UseSpell(wreath, two)));
    const late = w.spawn(melee, 80, 1, Body(Vec3(5, 3, 0), 0));
    assert(!harm(w, late, run(w, 60)).length);
    w.leave(two);
    assert(w.zones[0].within == [late]);
    w.restore(one, Body(Vec3(-5, 0, 0), 0));
    assert(!w.zones.length && cooldownEnds(w, w.unit(one), w.rules.spell(wreath)) > w.now);
    w.unit(late).body_.position = Vec3(5, 14, 0);
    assert(!harm(w, late, run(w, 60)).length);
}

unittest // The Ghost's 40 s, 2,400 steps, begin when it is lost: when its owner is brought back, or in the first step after they died.
{
    foreach (waits; [-1, 0, 60])        // steps between death and coming back, or alive
    {
        auto w = pair(mind, melee);
        run(w, 60, order(one, UseSpell(ghost, one)));
        assert(w.zones.length == 1 && cooldownEnds(w, w.unit(one), w.rules.spell(ghost)) <= w.now);
        if (waits >= 0)
            strike(w, two, one, 1e6);
        assert(w.unit(one).alive == (waits < 0));
        const lost = w.now + Ticks(waits > 0 ? 1 : 0);
        run(w, waits > 0 ? waits : 0);
        w.restore(one, Body(Vec3(-5, 0, 0), 0));
        assert(!w.zones.length && cooldownEnds(w, w.unit(one), w.rules.spell(ghost)) == lost + Ticks(2400));
        assert(whyNot(w, w.unit(one), ghost, one, false) == CastFailure.cooldown);
        run(w, cast(int)(lost + Ticks(2399) - w.now).count);
        assert(whyNot(w, w.unit(one), ghost, one, false) == CastFailure.cooldown);
        run(w, 1);
        assert(whyNot(w, w.unit(one), ghost, one, false) == CastFailure.none);
    }
}

unittest // Lunge over 23 yards: 9 steps for the tendril, then 21.5 yards at 0.7 a step, 31 steps. The hold ends with the path, also when that is cut short.
{
    foreach (how; 0 .. 4)
    {
        auto w = pair(melee, curser);
        w.unit(one).body_.position = Vec3(-15, 0, 0);
        w.unit(two).body_.position = Vec3(8, 0, 0);
        run(w, 12, order(one, UseSpell(lunge, two)));
        assert(has(w, two, lunge) && w.unit(one).reaching.arrived);
        if (how == 0)
        {
            run(w, 27);
            assert(has(w, two, lunge));
            run(w, 1);
            assert(!has(w, two, lunge));
            continue;
        }
        if (how == 1)
            w.leave(one);
        else
            w.restore(how == 2 ? one : two, Body(Vec3(0, 0, 0), 0));
        assert(!has(w, two, lunge) && !w.unit(one).reaching.spell && (how != 2 || !w.unit(one).body_.travel.remaining));
        const ended = run(w, 1).count!((ref e) => e.match!((const AuraRemoved gone) => gone.target == two && gone.spell == lunge, (const _) => false));
        assert(ended == (how != 3));        // whoever is brought back has no auras, and nothing is told of them one by one
        run(w, 60);
        assert(!has(w, two, lunge));
    }
}

unittest // Talents stay in force. Twin Lunge stores two: one is used, and coming back does not give it back.
{
    auto w = pair(melee, caster);
    w.now = Tick(2400);                 // 40 s, when the row for movement opens
    const twin = TalentId(5), vein = TalentId(24);
    run(w, 1, order(one, ChooseTalent(twin)), order(one, ChooseTalent(vein)));
    assert(w.unit(one).talents == [vein, twin]);
    const spell = w.rules.spell(lunge);
    assert(stored(w.unit(one), spell).count == 2);
    run(w, 1, order(one, UseSpell(lunge, two)));
    const left = stored(w.unit(one), spell);
    assert(left.count == 1);
    const passives = w.unit(one).auras.count!(aura => w.rules.isPassive(aura.spell));
    run(w, 60);
    w.restore(one, Body(Vec3(-5, 0, 0), 0));
    const unit = &w.unit(one);
    assert(unit.talents == [vein, twin] && unit.auras.length == passives && stored(*unit, spell) == left);
    // 15 s after the use the second is there again.
    run(w, cast(int)(left.next - w.now).count - 1);
    assert(stored(*unit, spell).count == 1);
    run(w, 1);
    assert(stored(*unit, spell).count == 2);
}

unittest // Tithe goes on without its caster, for its whole 8 s, 480 steps: a quarter of 10,000 for whoever of that side strikes. The caster gains nothing.
{
    auto w = pair(curseHealer, melee);
    const friend = UnitId(3);
    run(w, 1, order(one, UseSpell(tithe, two)));
    assert(has(w, two, tithe));
    w.leave(one);
    w.unit(friend).health -= 50_000;
    const hurt = w.unit(friend).health, power = w.unit(one).powers;
    strike(w, friend, two, 10_000);
    assert(w.unit(friend).health == hurt + 2_500 && w.unit(one).powers == power);
    run(w, 479);
    assert(has(w, two, tithe));
    run(w, 1);
    assert(!has(w, two, tithe));
    strike(w, friend, two, 10_000);
    assert(w.unit(friend).health == hurt + 2_500);
}

unittest // So does Ward on a friend: 6,000 less 4% for a Force of 4, at each of four hits.
{
    auto w = pair(curseHealer, melee, 0);
    run(w, 1, order(one, UseSpell(ward, two)));
    w.leave(one);
    w.unit(two).health -= 100_000;
    const power = w.unit(one).powers;
    foreach (n; 0 .. 5)
    {
        const before = w.unit(two).health;
        strike(w, UnitId(4), two, 1_000);
        assert(w.unit(two).health == before - 1_000 + (n < 4 ? 5_760 : 0), text(n, " ", w.unit(two).health - before));
        run(w, 1);
    }
    assert(!has(w, two, ward) && w.unit(one).powers == power);
}

unittest // Another one with the same number, between two pictures: nothing of the former one is left, and what was heard of them is not told of the newcomer.
{
    auto online = new Pair(false, melee, caster, 10, "free");
    auto link = online.connections[0];
    auto window = online.windows[0];
    auto client = &link.client;
    const at = cast(uint) client.world.latest.number;
    client.on(wire.AuraChanged(at, 2, 200, wire.AuraChange.applied, infest.value, 1, 1, 9000, 9000));
    window.advance(1f / 60, [1600, 900]);
    assert(has(link.view.world, two, infest) && ofSpells(window.visuals).any!(s => s.target == two));
    link.view.attack(two);

    client.on(wire.CombatHit(at, 1, 2, infest.value, 1, wire.HitOutcome.hit, typeof(wire.CombatHit.flags).init, 5000));
    client.on(wire.RemoveUnit(at, 2, wire.RemoveReason.outOfRange));
    wire.SpawnUnit spawn = {tick: at + 1, unit: 2, definition: melee.value, side: 0, level: 80, name: "Newcomer", health: 1000, maxHealth: 1000, maxPower: 4};
    spawn.position = [0, 0, 0];
    client.on(spawn);
    window.advance(1f / 60, [1600, 900]);
    const view = link.view;
    assert(view.moves.before == [one, UnitId.init] && view.names[1] == "Newcomer");
    const unit = &view.world.unit(two);
    assert(unit.class_ == melee && unit.side == 0 && !has(view.world, two, infest));
    assert(!view.world.unit(one).attacking);
    assert(!ofSpells(window.visuals).any!(s => s.target == two));
    assert(!view.world.events.any!((ref e) => e.match!((const Damaged _) => true, (const SpellLanded _) => true, (const _) => false)));
}

unittest // The same one as another class, between two pictures: whoever attacks them still does, and nothing of what was on them is left
{
    auto online = new Pair(false, melee, caster, 10, "free");
    auto link = online.connections[0];
    auto window = online.windows[0];
    auto client = &link.client;
    const at = cast(uint) client.world.latest.number;
    client.on(wire.AuraChanged(at, 2, 200, wire.AuraChange.applied, infest.value, 1, 1, 9000, 9000));
    window.advance(1f / 60, [1600, 900]);
    link.view.attack(two);
    const name = link.view.names[1];
    client.on(wire.SpawnUnit(at, 1, wire.UnitKind.player)).assertThrown!WireException;     // oneself comes only with an area
    wire.SpawnUnit spawn = {tick: at + 1, unit: 2, definition: melee.value, side: 1, level: 80, name: name, health: 1000, maxHealth: 1000, maxPower: 4};
    spawn.position = [0, 0, 0];
    client.on(spawn);
    client.on(Renamed(at + 1, 2, "Computer"));
    window.advance(1f / 60, [1600, 900]);
    const view = link.view;
    assert(view.moves.before == [one, UnitId.init] && view.persons.before == [one, two] && view.names[1] == "Computer");
    assert(view.world.unit(two).class_ == melee && !has(view.world, two, infest) && view.world.unit(one).attacking == two);
}

unittest // Coming back into an area shows everybody anew. Who is still there goes on, and another one in their place does not.
{
    import engine.client.state : Picture, SeenUnit;
    import engine.client.view.matchview : MatchView;
    auto w = empty;
    auto view = new MatchView(w.rules, w.map);
    Picture picture;
    picture.area.matchId = 7;
    picture.area.you = 1;
    SeenUnit seen(ClassId class_, ubyte side, string name, int tick)
    {
        SeenUnit unit = {definition: class_.value, side: side, name: name, level: 80, appeared: Tick(tick)};
        return unit;
    }
    picture.units[1] = seen(melee, 0, "Erna", 10);
    picture.units[2] = seen(caster, 1, "Olaf", 10);
    assert(view.arrange(picture) && !view.arrange(picture));
    view.world.unit(one).planned = [TalentId(24)];

    picture.area.tick = 500;
    picture.units[1].appeared = picture.units[2].appeared = Tick(500);
    assert(!view.arrange(picture) && !view.arrange(picture) && view.world.unit(one).planned.length);

    picture.area.tick = 900;
    picture.units[1].appeared = Tick(900);
    picture.units[2] = seen(caster, 1, "Sven", 900);
    assert(view.arrange(picture) && view.moves.before == [one, UnitId.init] && view.names == ["Erna", "Sven"]);
    assert(view.world.unit(one).planned.length && !view.arrange(picture));
}

unittest // Everybody presses anything, and people come, leave and are brought back all the time. No reference is ever to somebody else.
{
    foreach (set; ["wow", "free"])
    {
        // The same twice, coming, leaving and coming back included, is the same fight.
        auto w = empty(set), again = empty(set);
        const events = crowd(w), others = crowd(again);
        assert(events.length > 1000 && events == others && w.random == again.random && w.units.length == again.units.length);
        foreach (i, ref unit; w.units)
            assert(unit.id == again.units[i].id && unit.health == again.units[i].health && unit.powers == again.units[i].powers
                && unit.body_.position == again.units[i].body_.position && unit.cooldowns == again.units[i].cooldowns);
    }
}

private GameEvent[] crowd(World w)
{
    GameEvent[] all;
    auto random = Random(7);
    ClassId[] classes;
    foreach (ref row; w.rules.tables.classes)
        if (w.rules.tables.classSpells.any!(known => known.class_ == row.id))
            classes ~= row.id;
    Body somewhere() => Body(Vec3(random.below(40) - 20.0f, random.below(6) - 3.0f, 0), random.below(6));
    UnitId come(ubyte side) => w.spawn(classes[random.below(cast(uint) classes.length)], 80, side, somewhere());
    size_t living(ubyte side) => w.units.count!(unit => unit.alive && unit.side == side);
    foreach (i; 0 .. 8)
        come(cast(ubyte)(i % 2));
    uint reused, left, restored;
    foreach (_; 0 .. 4 * rest.count)
    {
        foreach (ubyte side; 0 .. 2)
            if (living(side) < 3 || random.below(300) == 0 && living(side) < 6)
                reused += come(side).life > 0;
        foreach (ref unit; w.units.dup)
            if (!unit.gone && living(unit.side) > 2)
            {
                if (random.below(1200) == 0 || !unit.alive && random.below(60) == 0)
                {
                    w.leave(unit.id);
                    left++;
                }
                else if (random.below(1200) == 0 || !unit.alive && random.below(60) == 0)
                {
                    w.restore(unit.id, somewhere());
                    restored++;
                }
            }
        Command[] commands;
        foreach (ref unit; w.units)
            if (unit.alive && random.below(20) == 0)
            {
                const known = w.rules.tables.classSpells.filter!(row => row.class_ == unit.class_).array;
                const target = w.at(cast(ushort)(1 + random.below(cast(uint) w.units.length)));
                MoveInput input;
                input.buttons.add(Button.forward);
                commands ~= order(unit.id, Move(Vec3(random.below(3) - 1.0f, 0, 0), random.below(6)));
                commands ~= order(unit.id, UseSpell(known[random.below(cast(uint) known.length)].spell, target, 0, 0, input));
                commands ~= order(unit.id, StartAttack(target));
            }
        all ~= step(w, commands).dup;
        assert(!w.ended);
        foreach (ref unit; w.units)
            if (!unit.gone)
            {
                assert(!unit.attacking || w.exists(unit.attacking));
                foreach (ref link; unit.combat)
                    assert(w.exists(link.with_));
                foreach (ref aura; unit.auras)
                    assert(w.unit(aura.caster).id == aura.caster);
            }
        foreach (ref shot; w.projectiles)
            assert(w.exists(shot.caster) && w.exists(shot.target));
        foreach (ref zone; w.zones)
            assert(w.exists(zone.owner));
    }
    assert(left > 20 && restored > 5 && reused > 5, text(left, " ", restored, " ", reused));
    assert(w.units.length < left);              // places are used again
    return all;
}
