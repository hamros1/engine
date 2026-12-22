/// What holds somebody, and how much shorter the next one would be. WoW leaves both to addons; the way of showing them is ours.
module engine.client.control;

import engine.client.looks : Looks;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.defs : School;
import engine.game.unit : forever, Unit;
import engine.game.world : World;
import engine.uimodel.views : AuraView, ControlView;
import std.algorithm : max, min;
import std.conv : text;
import std.math : round;

@safe:

ControlView[] controlsOf(const World world, const ref Unit unit, const Looks looks)
{
    ControlView[] views;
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

private float seconds(Ticks steps) pure
{
    return steps.count / float(ticksPerSecond);
}
