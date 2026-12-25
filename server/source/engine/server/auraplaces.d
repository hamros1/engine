/// The places where the client shows a unit's auras. What changed is found by comparing, so nothing can be forgotten.
module engine.server.auraplaces;

import engine.core.time : Tick, toMs;
import engine.game.defs : AuraKind, SpellId;
import engine.game.events : AuraEnd;
import engine.game.rules : Rules;
import engine.game.unit : Aura, forever, UnitId;
import engine.protocol.messages : AuraChange, AuraChanged, AuraState;
import engine.server.translate : changeOf, idOf, msUntil;
import std.algorithm : any, clamp, countUntil, remove;

struct AuraPlaces
{
    private enum most = 64;

    /// One aura as it was last told. No id: the place is free.
    private struct Place
    {
        uint id;
        SpellId spell;
        UnitId caster;
        ubyte number;
        Tick ends;
        uint lengthMs, tickDamage;
        ubyte slow;
    }

    private Place[most] places;

@safe:

    /// Why gives the reason for an aura that is gone. The messages have no tick and no unit yet, and the casters are places in the world.
    AuraChanged[] follow(const Rules rules, const Aura[] auras, Tick now, scope AuraEnd delegate(SpellId, UnitId) @safe why)
    {
        AuraChanged[] changes;
        size_t[] fresh;                     // which of the auras have no place yet
        foreach (i, ref aura; auras)
            if (isTold(rules, aura.spell) && find(aura.id) < 0)
                fresh ~= i;

        foreach (slot, ref place; places)
        {
            if (!place.id)
                continue;
            const same = auras.countUntil!(aura => aura.id == place.id);
            if (same >= 0)
            {
                if (fill(place, rules, auras[same]))
                    changes ~= told(slot, AuraChange.applied, now);
                continue;
            }
            // a renewed one keeps its place
            const renewed = fresh.countUntil!(i => auras[i].spell == place.spell && auras[i].caster == place.caster);
            if (renewed >= 0)
            {
                fill(place, rules, auras[fresh[renewed]]);
                fresh = fresh.remove(renewed);
                changes ~= told(slot, AuraChange.applied, now);
                continue;
            }
            AuraChanged gone = {slot: cast(ubyte) slot, change: changeOf(why(place.spell, place.caster)), spell: place.spell.value,
                caster: idOf(place.caster)};
            changes ~= gone;
            place = Place.init;
        }
        foreach (i; fresh)
        {
            const slot = find(0);
            if (slot < 0)
                break;                      // no place is left
            fill(places[slot], rules, auras[i]);
            changes ~= told(slot, AuraChange.applied, now);
        }
        return changes;
    }

    /// No passive, but for one that makes its unit learn and that it does not have from its class: how many teeth its ring has could not be known otherwise.
    private static bool isTold(const Rules rules, SpellId spell)
    {
        return !rules.isPassive(spell) || rules.tables.lessons.any!((ref const row) => row.spell == spell) && !rules.tables.classSpells.any!((ref const row) => row.spell == spell);
    }

    AuraState[] all(Tick now) const
    {
        AuraState[] states;
        foreach (slot, ref place; places)
            if (place.id)
                states ~= AuraState(cast(ubyte) slot, place.spell.value, idOf(place.caster), place.number, remaining(place, now), place.lengthMs, place.tickDamage, place.slow);
        return states;
    }

    private AuraChanged told(size_t slot, AuraChange change, Tick now) const
    {
        const place = &places[slot];
        AuraChanged message = {slot: cast(ubyte) slot, change: change, spell: place.spell.value, caster: idOf(place.caster),
            stacks: place.number, remainingMs: remaining(*place, now), durationMs: place.lengthMs, tickDamage: place.tickDamage, slow: place.slow};
        return message;
    }

    private static uint remaining(const ref Place place, Tick now)
    {
        return place.lengthMs ? msUntil(place.ends, now) : 0;
    }

    /// Whether that changed anything.
    private static bool fill(ref Place place, const Rules rules, const ref Aura aura)
    {
        const number = rules.spell(aura.spell).maxStacks > 1 ? aura.stacks : aura.charges;
        uint tickDamage;
        ubyte slow;
        foreach (ref effect; aura.effects)
            if (rules.effect(effect.def).aura == AuraKind.periodicDamage)
                tickDamage = cast(uint) effect.amount;
            else if (rules.effect(effect.def).aura == AuraKind.speedDown)
                slow = cast(ubyte) clamp(effect.amount, 0, 100);
        const next = Place(aura.id, aura.spell, aura.caster, number, aura.ends, toMs(aura.length), tickDamage, slow);
        if (place == next)
            return false;
        place = next;
        return true;
    }

    private ptrdiff_t find(uint id) const
    {
        foreach (slot, ref place; places)
            if (place.id == id)
                return slot;
        return -1;
    }
}
