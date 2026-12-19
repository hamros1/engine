/// Persistent kits come from the current aura list, including a full picture on entry.
module engine.client.view.states;

import engine.client.view.moves : Moves;
import engine.client.view.visuals : KitEffectDef, VisualTables;
import engine.core.time : toMs;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : max, min, remove;

struct State
{
    UnitId target, caster;
    SpellId spell;
    uint slot, place;
    const(KitEffectDef)* row;
    float age = 0, pulse = 0, fade = 1, size = 1, light = 1;
    uint fall;
    bool seen;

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

    void arrange(const Moves moves)
    {
        foreach (ref s; items)
        {
            s.target = moves.now(s.target);
            s.caster = moves.now(s.caster);
        }
        items = items.remove!(s => !s.target);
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
                        s.pulse = effect.durationMs;
    }

    void removed(const AuraRemoved end)
    {
        if (end.reason != AuraEnd.expired)
            return;
        const kit = tables.find(end.spell).stateEnd;
        foreach (ref s; items)
            if (s.spell == end.spell && s.target == end.target && s.caster == end.caster)
                foreach (ref effect; tables.effects)
                    if (effect.kit == kit)
                        s.fall = effect.fallMs;
    }

    void advance(const World world, float seconds)
    {
        const ms = seconds * 1000;
        foreach (ref s; items)
        {
            s.seen = false;
            s.age += ms;
            s.pulse = max(0, s.pulse - ms);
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
                    if (row.kit != state)
                        continue;
                    State* found;
                    foreach (ref s; items)
                        if (!s.seen && s.target == unit.id && s.row == &row &&
                            (s.caster == aura.caster && aura.caster || s.slot == aura.id))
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
