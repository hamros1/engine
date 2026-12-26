/// What holds somebody, and how much shorter the next one would be. WoW leaves both to addons; the way of showing them is ours.
module engine.client.control;

import engine.client.looks : Looks;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds;
import engine.game.defs : AuraKind, School, SpellFlag, SpellId;
import engine.game.forms : buttonsOf;
import engine.game.habits : isShown, tellsWhenReady;
import engine.game.powers : costOf;
import engine.game.unit : forever, Unit;
import engine.game.world : World;
import engine.uimodel.views : AuraView, ControlView;
import std.algorithm : canFind, max, min, sort;
import std.conv : text;
import std.math : ceil, round;

@safe:

/// This and the next one fill the list that they are given.
ControlView[] controlsOf(const World world, const ref Unit unit, const Looks looks, ControlView[] views = null)
{
    foreach (ref entry; unit.diminishing)
    {
        if (!entry.uses || !entry.active && entry.resets <= world.now)
            continue;
        foreach (ref look; looks.diminishing)
            if (look.group == entry.group)
            {
                const def = world.rules.diminishing(entry.group);
                const share = entry.uses < def.shares.length ? def.shares[entry.uses] : 0;
                ControlView view = {picture: look.picture, share: share > 0 ? text("1/", cast(int) round(1 / share)) : "0",
                    step: cast(ubyte)(min(entry.uses, def.shares.length) - 1)};
                if (!entry.active)
                {
                    view.left = seconds(entry.resets - world.now);
                    view.total = def.resetMs / 1000.0f;
                }
                views ~= view;
            }
    }
    return views;
}

/// The aura or lock with the highest importance, and of equal ones the one that lasts longest.
AuraView importantOf(const World world, const ref Unit unit, const Looks looks)
{
    AuraView found;
    ubyte highest;
    void offer(ubyte importance, string picture, float left, float total)
    {
        if (!importance || importance < highest || importance == highest && left <= found.left)
            return;
        highest = importance;
        found = AuraView(picture);
        found.left = left;
        found.total = max(total, left);
    }

    foreach (ref aura; unit.auras)
        if (const look = looks.spell(aura.spell))
            if (aura.ends != forever)
                offer(look.importance, look.picture, seconds(aura.ends - world.now), seconds(aura.length));
    Tick locked = world.now;
    foreach (until; unit.lockedUntil)
        locked = max(locked, until);
    if (locked > world.now && unit.lockedBy)
        if (const look = looks.spell(unit.lockedBy))
            offer(look.importance, look.picture, seconds(locked - world.now), world.rules.spell(unit.lockedBy).durationMs / 1000.0f);
    return found;
}

/// Only of somebody who shows them. What is used up for the match does not come back. Whole says how long a cooldown is that ends then.
ControlView[] cooldownsOf(const World world, const ref Unit unit, const Looks looks, scope float delegate(SpellId spell, Tick ends) @safe whole,
    ControlView[] views = null)
{
    if (!hasAura(world, unit, AuraKind.revealed))
        return views;
    auto buttons = buttonsOf(world.rules, unit.class_, unit.level);
    const telling = tellsWhenReady(world, unit);
    foreach (ref spell; world.rules.tables.spells)      // and what a button becomes, when that has a time of its own
        if (spell.flags.has(SpellFlag.ownCooldown) && buttons.canFind(spell.formOf))
            buttons ~= spell.id;
    foreach (id; buttons)
        if (const look = isShown(world, unit, id) ? looks.spell(id) : null)
        {
            const spell = &world.rules.spell(id);
            const ends = cooldownEnds(world, unit, *spell);
            if (ends > world.now)
                views ~= ControlView(look.picture, text(cast(int) ceil(seconds(ends - world.now))), 0, seconds(ends - world.now), whole(id, ends));
            else if (telling && !spell.formOf)
                views ~= powerView(look.picture, unit.powers[spell.power].whole, costOf(world, unit, *spell));
        }
    views.sort!((a, b) => a.left < b.left);
    return views;
}

/// Of a button that waits for power only: how much of it is there. With all of it the button can come at any moment, and stands there larger.
private ControlView powerView(string picture, int has, int needs) pure
{
    if (has >= needs)
        return ControlView(picture, "NOW", 2, 0, 0, 0.3f);
    return ControlView(picture, text(has * 100 / needs, "%"), 0, needs - has, needs);
}

private float seconds(Ticks steps) pure
{
    return steps.count / float(ticksPerSecond);
}
