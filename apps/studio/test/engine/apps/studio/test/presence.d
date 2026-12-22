/// Somebody leaves, with the spells of our own classes: what ties two units ends, and what is only left behind goes on. Worked out by hand.
module engine.apps.studio.test.presence;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.channel : heldBy;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.presence : rest;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3), healer = ClassId(6), mind = ClassId(10);
private enum one = UnitId(1), two = UnitId(2);
private enum core = SpellId(72), tether = SpellId(89), thread = SpellId(109), crush = SpellId(148);

private World empty(string set = "free", ulong seed = 1)
{
    const content = Content.named("../..", set);
    const rules = new Rules(even(content.load!Tables));
    return new World(rules, buildCollision(content.load!MapTables), rules.tables.matchModes[0].id, seed);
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

unittest // Crush is held on somebody. When one of the two leaves nobody holds anything, and the caster can go on with something else.
{
    foreach (leaver; [one, two])
    {
        auto w = pair(mind, melee);
        run(w, 30, order(one, UseSpell(crush, two)));
        assert(heldBy(w, one).spell == crush);
        w.leave(leaver);
        assert(!heldBy(w, one).spell && (leaver == two || !has(w, two, crush)));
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

unittest // Everybody presses anything, and people come, leave and are brought back all the time. No reference is ever to somebody else.
{
    foreach (set; ["wow", "free"])
    {
        auto w = empty(set);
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
            step(w, commands);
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
        assert(left > 20 && restored > 5 && reused > 5, text(set, " ", left, " ", restored, " ", reused));
        assert(w.units.length < left);              // places are used again
    }
}
