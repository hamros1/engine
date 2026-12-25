/// The last seconds of a fight, for whoever wants to know why it ended so. Only what this player saw. Ours: WoW has it in addons.
module engine.client.recap;

import engine.client.looks : Looks;
import engine.core.time : fromMs, Tick, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyUnusable;
import engine.game.defs;
import engine.game.forms : buttonsOf, current;
import engine.game.events;
import engine.game.helpless : isHelpless;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.uimodel.views : RecapLine, RecapView;
import std.algorithm : any, filter, map, sum;
import std.array : array;
import std.sumtype : match;

struct Recap
{
    enum seconds = 10;              /// that are kept
    enum most = 12;                 /// lines

    private static struct Entry
    {
        Tick at;
        RecapLine line;
        SpellId spell;
        UnitId target;
        bool sums;
    }

    private Entry[] entries;
    private Tick[SpellId] ready;    /// when each defence could last be used
    private Tick ended;
    private bool over, won, draw;

@safe:

    void heard(const World world, UnitId own, const Looks looks, const ref GameEvent event)
    {
        if (over)
            return;
        void add(SpellId spell, UnitId target, UnitId source, RecapLine.Kind kind, float amount, bool periodic = false, SpellId stopped = SpellId.init)
        {
            if (source != own && target != own)
                return;
            RecapLine line = {kind: kind, mine: source == own, amount: amount};
            const look = looks.spell(spell);
            if (spell && !look)
                return;
            if (look)
            {
                line.title = look.title;
                line.picture = look.picture;
            }
            if (const other = looks.spell(stopped))
                line.stopped = other.title;
            entries ~= Entry(world.now, line, spell, target, periodic || !spell && kind != RecapLine.Kind.interrupted);
        }

        event.match!(
            (const Damaged hit) {
                if (hit.outcome.landed && hit.amount + hit.absorbed > 0)
                    add(hit.spell, hit.target, hit.source, hit.amount ? RecapLine.Kind.damage : RecapLine.Kind.absorbed,
                        hit.amount ? hit.amount : hit.absorbed, hit.periodic);
            },
            (const AuraApplied aura) {
                foreach (ref effect; world.rules.effectsOf(aura.spell))
                    if (isHelpless(effect.aura) || effect.aura == AuraKind.root)
                    {
                        foreach (ref one; world.unit(aura.target).auras)
                            if (one.spell == aura.spell && one.caster == aura.caster)
                            {
                                if (isHelpless(effect.aura))
                                    blame(world.now, aura.target, looks, aura.spell);
                                add(aura.spell, aura.target, aura.caster, RecapLine.Kind.held, one.length.count / float(ticksPerSecond));
                            }
                        return;
                    }
            },
            (const CastStopped stop) {
                if (stop.by && stop.by != stop.caster)
                    add(stopper(world, stop), stop.caster, stop.by, RecapLine.Kind.interrupted, 0, false, stop.spell);
            },
            (const MatchEnded end) {
                over = true;
                ended = world.now;
                draw = end.draw;
                won = !draw && end.winner == world.unit(own).side;
            },
            (const _) {},
        );
        if (over)
            forget(world.now);
    }

    /// The stun came after the end of the cast that it stopped.
    private void blame(Tick now, UnitId target, const Looks looks, SpellId spell)
    {
        const look = looks.spell(spell);
        foreach (ref one; entries)
            if (look && one.line.kind == RecapLine.Kind.interrupted && one.at == now && one.target == target)
            {
                one.spell = spell;
                one.line.title = look.title;
                one.line.picture = look.picture;
            }
    }

    private void forget(Tick now)
    {
        entries = entries.filter!(one => one.at + fromMs(seconds * 1000) >= now).array;
    }

    /// Once for each picture: which defence could be used now? And what is too long ago?
    void watch(const World world, UnitId own)
    {
        if (!over)
            forget(world.now);
        const unit = &world.unit(own);
        if (over || !unit.alive)
            return;
        foreach (button; buttonsOf(world.rules, unit.class_, unit.level))
        {
            const spell = current(world, *unit, button);
            if (defends(world, spell) && whyUnusable(world, *unit, spell) == CastFailure.none)
                ready[spell] = world.now;
        }
    }

    bool isOver() const pure
    {
        return over;
    }

    RecapView view(const Looks looks) const
    {
        RecapView result = {won: won, draw: draw, seconds: seconds};
        return told(result, looks, ended);
    }

    /// The same for somebody who fell and will be back.
    RecapView viewOfFall(const Looks looks, Tick now) const
    {
        RecapView result = {fell: true, seconds: seconds};
        return told(result, looks, now);
    }

    private RecapView told(RecapView result, const Looks looks, Tick ended) const
    {
        // Ticks and plain attacks are one line each, which stands where it hurt last.
        foreach (i, ref entry; entries)
        {
            bool same(const ref Entry one)
            {
                return one.sums && one.spell == entry.spell && one.target == entry.target && one.line.kind == entry.line.kind && one.line.mine == entry.line.mine;
            }
            if (entry.sums && entries[i + 1 .. $].any!same)
                continue;
            RecapLine line = entry.line;
            line.before = (ended - entry.at).count / float(ticksPerSecond);
            if (entry.sums)
                line.amount = entries[0 .. i + 1].filter!same.map!(one => one.line.amount).sum;
            result.lines ~= line;
        }
        result.lines = result.lines[result.lines.length > most ? $ - most : 0 .. $];
        foreach (ref entry; entries)
            if (entry.line.kind == RecapLine.Kind.damage)
                (entry.line.mine ? result.dealt : result.taken) += cast(int) entry.line.amount;
        if (!result.won)
            foreach (spell, at; ready)
                if (at + fromMs(3000) >= ended)         // ours: later than that it was too late to think of it
                    if (const look = looks.spell(spell))
                        result.unused ~= look.title;
        return result;
    }
}

/// What ended a cast: a stun by the one who did it, else the last interrupt.
private SpellId stopper(const World world, const CastStopped stop) @safe
{
    const unit = &world.unit(stop.caster);
    foreach (ref aura; unit.auras)
        if (aura.caster == stop.by)
            foreach (ref effect; world.rules.effectsOf(aura.spell))
                if (isHelpless(effect.aura))
                    return aura.spell;
    // Whatever ate it is gone, but it has just fed its caster.
    foreach (ref row; world.rules.tables.effects)
        if (row.aura == AuraKind.eats && world.unit(stop.by).auras.any!((ref aura) => aura.spell == row.triggerSpell))
            return row.spell;
    return unit.lockedUntil[].any!(until => until > world.now) ? unit.lockedBy : SpellId.init;
}

/// Something that takes damage in its owner's place.
private bool defends(const World world, SpellId spell) @safe
{
    foreach (ref effect; world.rules.effectsOf(spell))
        if (effect.aura == AuraKind.absorb && !world.rules.needsTarget(spell))
            return !world.rules.isPassive(spell);
    return false;
}
