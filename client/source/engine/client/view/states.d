/// Persistent kits come from the current aura list, including a full picture on entry.
module engine.client.view.states;

import engine.client.view.moves : Moves;
import engine.client.view.visuals : Kind, KitEffectDef, Visual, VisualTables;
import engine.core.time : toMs;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : any, max, min, remove;

struct State
{
    UnitId target, caster;
    SpellId spell;
    uint slot, place;
    const(KitEffectDef)* row;
    float age = 0, pulse = 0, fade = 1, size = 1, light = 1;
    uint fall;
    bool seen, lit;

    float growth() const
    {
        return row.riseMs ? min(1, age / row.riseMs) : 1;
    }
}

struct States
{
    VisualTables tables;
    State[] items;
    SpellLanded[] landed;
    Visual[] ends;
    CastLaunched[] interrupts;

    void begin(UnitId target)
    {
        interrupts = interrupts.remove!(launch => launch.target == target);
    }

    /// The launch identifies the interrupting kit. A confirmed stop supplies the interrupted palette.
    void stopped(const CastStopped stop)
    {
        const aim = tables.find(stop.spell).aim;
        if (aim && stop.by && stop.by != stop.caster)
            foreach (ref launch; interrupts)
                if (launch.caster == stop.by && launch.target == stop.caster)
                {
                    const kit = tables.find(launch.spell).interrupt;
                    foreach (ref charge; tables.effects)
                        if (charge.kit == aim)
                        {
                            foreach (ref row; tables.effects)
                                if (row.kit == kit)
                                {
                                    Visual v = {row: &row, owner: stop.caster, other: stop.by, palette: &charge};
                                    ends ~= v;
                                }
                            break;
                        }
                    break;
                }
        begin(stop.caster);
    }

    void arrange(const Moves moves)
    {
        foreach (ref s; items)
        {
            s.target = moves.now(s.target);
            s.caster = moves.now(s.caster);
        }
        items = items.remove!(s => !s.target);
        foreach (ref launch; interrupts)
        {
            launch.caster = moves.now(launch.caster);
            launch.target = moves.now(launch.target);
        }
        interrupts = interrupts.remove!(l => !l.target || !l.caster);
        foreach (ref v; ends)
        {
            v.owner = moves.now(v.owner);
            v.other = moves.now(v.other);
        }
        ends = ends.remove!(v => !v.owner || !v.other);
    }

    void pulse(const Damaged hit)
    {
        const tick = tables.find(hit.spell).tick;
        if (!tick)
            return;
        foreach (ref s; items)
            if (s.target == hit.target && s.spell == hit.spell && s.caster == hit.source && !s.fall)
                foreach (ref effect; tables.effects)
                    if (effect.kit == tick)
                    {
                        s.pulse = effect.durationMs;
                        s.lit = true;
                    }
    }

    void removed(const AuraRemoved end)
    {
        if (end.reason != AuraEnd.expired && end.reason != AuraEnd.broken)
            return;
        const row = tables.find(end.spell);
        const kit = end.reason == AuraEnd.broken ? row.broken : row.stateEnd;
        if (!kit)
            return;
        foreach (ref effect; tables.effects)
            if (effect.kit == kit)
            {
                if (effect.kind == Kind.fragments)
                    ends ~= Visual(&effect, end.target, end.caster ? end.caster : end.target);
                else
                    foreach (ref s; items)
                        if (s.spell == end.spell && s.target == end.target && s.caster == end.caster)
                            s.fall = effect.fallMs;
            }
    }

    void advance(const World world, float seconds)
    {
        const ms = seconds * 1000;
        ends = ends.remove!(v => world.ended || !world.unit(v.owner).alive);
        // The launch and stop arrive in order. Discard attempts against an idle target.
        interrupts = interrupts.remove!(l => world.ended || !world.unit(l.target).cast_.spell);
        foreach (ref s; items)
        {
            s.seen = false;
            s.age += ms;
            if (!s.lit)
                s.pulse = max(0, s.pulse - ms);
            s.lit = false;
            if (s.fall)
                s.fade -= ms / s.fall;
        }
        foreach (ref unit; world.units)
        {
            if (world.ended || !unit.alive)
                continue;
            foreach (ref aura; unit.auras)
            {
                const state = tables.find(aura.spell).state;
                if (!state)
                    continue;
                foreach (ref row; tables.effects)
                {
                    if (row.kit != state || aura.stacks < row.minStacks)
                        continue;
                    // A higher threshold replaces the smaller glow on the same hand.
                    if (row.minStacks && tables.effects.any!(next => next.kit == state
                        && next.kind == row.kind && next.point == row.point
                        && next.minStacks > row.minStacks && next.minStacks <= aura.stacks))
                        continue;
                    State* found;
                    foreach (ref s; items)
                        if (!s.seen && s.target == unit.id && s.row == &row &&
                            (s.caster && aura.caster ? s.caster == aura.caster : s.slot == aura.id))
                        {
                            found = &s;
                            break;
                        }
                    if (!found)
                    {
                        State s = {target: unit.id, spell: aura.spell, row: &row};
                        // A player entering sight may already be near the end of the aura.
                        s.age = toMs(aura.length - (aura.ends - world.now));
                        items ~= s;
                        found = &items[$ - 1];
                    }
                    found.seen = true;
                    found.caster = aura.caster;
                    found.slot = aura.id;
                    found.fall = 0;
                    found.fade = 1;
                    foreach (hit; landed)
                        if (hit.target == unit.id && hit.caster == aura.caster && hit.spell == aura.spell)
                        {
                            const kit = tables.kit(state);
                            found.size = hit.outcome == Outcome.critical ? kit.criticalSize : 1;
                            found.light = hit.outcome == Outcome.critical ? kit.criticalLight : 1;
                        }
                }
            }
        }
        landed = null;
        items = items.remove!(s => world.ended || !world.unit(s.target).alive ||
            !s.seen && (!s.fall || s.fade <= 0));
        foreach (i, ref s; items)
        {
            s.place = 0;
            foreach (ref other; items[0 .. i])
                if (other.target == s.target && other.row == s.row)
                    ++s.place;
        }
    }
}
