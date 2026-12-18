/// Whole matches, played by simple bots.
module engine.game.test.matches;

import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events;
import engine.game.mapdata : buildCollision, standingAt;
import engine.game.rules : Rules;
import engine.game.space;
import engine.game.step;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : all, canFind;
import std.math : atan2, PI;

private immutable string[][3] habits = [
    null,
    ["ice_block", "ice_barrier", "counterspell", "icy_veins", "frost_nova", "ice_lance", "frostbolt", "fire_blast",
        "fireball"],
    ["cheap_shot", "vanish", "evasion", "kick", "kidney_shot", "slice_and_dice", "rupture", "eviscerate", "sinister_strike",
        "sprint", "stealth"],
];

/// Goes to the nearest enemy and uses the first thing on its list that makes sense.
private Command[] think(const World world, const ref Unit unit, const SpellId[][3] spells, ref Random random) @safe
{
    UnitId nearest;
    foreach (ref other; world.units)
        if (mayAttack(unit, other) && canSee(world, unit, other)
            && (!nearest || distance(unit, other) < distance(unit, world.unit(nearest))))
            nearest = other.id;
    if (!nearest)
    {
        const middle = Vec3(0, -6, 0) - unit.body_.position;
        const sneaks = whyNot(world, unit, spells[rogue.value][$ - 1], UnitId.init, false) == CastFailure.none;
        return [order(unit.id, Move(middle, atan2(middle.y, middle.x)))]
            ~ (sneaks ? [use(unit.id, "stealth")] : null);
    }
    const enemy = world.unit(nearest);
    Vec3 to = enemy.body_.position - unit.body_.position;
    const clear = isClear(world, unit, enemy);
    if (!clear)
        to = random.below(2) ? Vec3(-to.y, to.x, 0) : to;       // around it
    const near = !clear ? false : unit.class_ == rogue ? distance(unit, enemy) < 3 : distance(unit, enemy) < 28;
    auto commands = [
        order(unit.id, Move(near || unit.isCasting ? Vec3.init : to, atan2(to.y, to.x))),
    ];
    const stealthed = hasAura(world, unit, AuraKind.stealth);
    if (!stealthed && unit.class_ == rogue)
        commands ~= order(unit.id, StartAttack(nearest));
    foreach (i, id; spells[unit.class_.value])
    {
        const name = habits[unit.class_.value][i];
        const hurt = unit.health < unit.stat(Stat.maxHealth) * 0.3;
        if ((name == "ice_block" || name == "vanish" || name == "evasion") && !hurt)
            continue;
        if ((name == "kick" || name == "counterspell") && !enemy.isCasting)
            continue;
        if (name == "slice_and_dice" && unit.auras.canFind!((ref aura) => aura.spell == id))
            continue;
        if (name == "rupture" && hasAura(world, enemy, AuraKind.periodicDamage))
            continue;
        const finisher = name == "slice_and_dice" || name == "rupture" || name == "eviscerate"
            || name == "kidney_shot";
        if (finisher && (unit.comboPoints < 3 || random.below(2)))      // not always the same one
            continue;
        if (stealthed && name != "cheap_shot" && name != "sprint")
            continue;
        if (name == "ice_lance" && !hasAura(world, enemy, AuraKind.root) && !hasAura(world, unit, AuraKind.treatsFrozen))
            continue;
        if (name == "frost_nova" && distance(unit, enemy) > 9)
            continue;
        if (whyNot(world, unit, id, nearest, false) == CastFailure.none)
            return commands ~ order(unit.id, UseSpell(id, nearest));
    }
    return commands;
}

private struct Result
{
    GameEvent[] events;
    ubyte winner;
    bool draw;    const(Unit)[] units;
}

private Result playMatch(const Rules rules, const CollisionMap map, const ClassId[][] sides, ulong seed) @safe
{
    SpellId[][3] spells;
    foreach (class_, names; habits)
        foreach (name; names)
            spells[class_] ~= spell(name);

    const places = smallArena();
    auto world = new World(rules, map, elimination, seed);
    foreach (s, side; sides)
        foreach (i, class_; side)
        {
            Body body_ = standingAt(places, ["blue", "red", "green"][s]);
            body_.position += s == 2 ? Vec3(i * 2, 0, 0) : Vec3(0, i * 2, 0);
            world.spawn(class_, 80, cast(ubyte) s, body_);
        }
    auto reactions = Random(seed, 2);       // people do not act in the same instant
    Result result;
    while (!world.ended)
    {
        Command[] commands;
        foreach (ref unit; world.units)
            if (unit.alive && reactions.below(12) == 0)
                commands ~= think(world, unit, spells, reactions);
        result.events ~= step(world, commands);
        check(world);
    }
    const end = result.events.only!MatchEnded;
    assert(end.length == 1);
    result.winner = end[0].winner;
    result.draw = end[0].draw;
    result.units = world.units;    return result;
}

/// What must hold after every step.
private void check(const World world) @safe
{
    foreach (ref unit; world.units)
    {
        assert(unit.alive == (unit.health > 0));
        assert(unit.health <= unit.stat(Stat.maxHealth));
        assert(unit.powers[].all!(p => p.parts >= 0));
        assert(unit.comboPoints <= 5);
        assert(unit.alive || !unit.isCasting && !unit.inCombat && !unit.attacking);
        foreach (ref entry; unit.diminishing)
        {
            uint active;
            foreach (ref aura; unit.auras)
                active += world.rules.spell(aura.spell).diminishing == entry.group;
            assert(entry.active == active);
        }
    }
}

@safe unittest // any number of sides, of any size, and the last one standing wins
{
    const rules = new Rules(baseline());
    const A = mage, D = rogue;
    const flat = flatGround(), arena = buildCollision(smallArena());
    bool[SpellId] seen;
    foreach (sides; [
        [[A], [D]], [[A], [A]], [[D], [D]],
        [[A, D, D], [D, A, A]],
        [[A, D, D], [D, A, A, D, A]],
        [[A, D], [D, A], [D, D]],
    ])
        foreach (seed; 0 .. 5)
        {
            const result = playMatch(rules, seed % 2 ? arena : flat, sides, seed);
            assert(!result.draw);
            foreach (ref unit; result.units)
                assert(!unit.alive || unit.side == result.winner);
            foreach (launched; result.events.only!CastLaunched)
                seen[launched.spell] = true;
        }
    foreach (names; habits)
        foreach (name; names)
            assert(spell(name) in seen, name ~ " was never used");
}

@safe unittest // the same seed and the same commands give the same match
{
    const rules = new Rules(baseline());
    const sides = [[mage, rogue, rogue], [rogue, mage, mage]];
    const arena = buildCollision(smallArena());
    const a = playMatch(rules, arena, sides, 3), b = playMatch(rules, arena, sides, 3);
    const c = playMatch(rules, arena, sides, 4);
    assert(a.events == b.events && a.units == b.units);
    assert(a.events != c.events);
}

@safe unittest // neither side has an advantage
{
    const rules = new Rules(baseline());
    const arena = buildCollision(smallArena());
    foreach (class_; [mage, rogue])
    {
        int wins;
        foreach (seed; 0 .. 100)
            wins += playMatch(rules, arena, [[class_], [class_]], seed).winner == 0;
        assert(wins > 30 && wins < 70);     // fair: 50, give or take 5
    }
}
