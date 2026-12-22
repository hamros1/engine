/// The last seconds of a fight, for whoever wants to know why it ended so. Only what this player saw. Ours: WoW has it in addons.
module engine.client.recap;

import engine.client.looks : Looks;
import engine.core.time : fromMs, Tick, ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyUnusable;
import engine.game.defs;
import engine.game.events;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.uimodel.views : RecapLine, RecapView;
import std.algorithm : filter, remove;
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
            const sums = periodic || !spell;            // ticks and plain attacks are one line each
            if (sums)
                foreach (i, ref old; entries)
                    if (old.sums && old.spell == spell && old.target == target)
                    {
                        line.amount += old.line.amount;
                        entries = entries.remove(i);    // the sum stands where it hurt last
                        break;
                    }
            entries ~= Entry(world.now, line, spell, target, sums);
        }

        event.match!(
            (const Damaged hit) {
                if (hit.outcome.landed && hit.amount + hit.absorbed > 0)
                    add(hit.spell, hit.target, hit.source, hit.amount ? RecapLine.Kind.damage : RecapLine.Kind.absorbed,
                        hit.amount ? hit.amount : hit.absorbed, hit.periodic);
            },
            (const AuraApplied aura) {
                foreach (ref effect; world.rules.effectsOf(aura.spell))
                    if (effect.aura == AuraKind.stun || effect.aura == AuraKind.root)
                    {
                        foreach (ref one; world.unit(aura.target).auras)
                            if (one.spell == aura.spell && one.caster == aura.caster)
                                add(aura.spell, aura.target, aura.caster, RecapLine.Kind.held, one.length.count / float(ticksPerSecond));
                        return;
                    }
            },
            (const CastStopped stop) {
                if (stop.by && stop.by != stop.caster)
                    add(world.unit(stop.caster).lockedBy, stop.caster, stop.by, RecapLine.Kind.interrupted, 0, false, stop.spell);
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
        foreach (ref row; world.rules.tables.classSpells)
            if (row.class_ == unit.class_ && row.level <= unit.level && defends(world, row.spell) && whyUnusable(world, *unit, row.spell) == CastFailure.none)
                ready[row.spell] = world.now;
    }

    bool isOver() const pure
    {
        return over;
    }

    RecapView view(const Looks looks) const
    {
        RecapView result = {won: won, draw: draw, seconds: seconds};
        foreach (ref entry; entries[entries.length > most ? $ - most : 0 .. $])
        {
            RecapLine line = entry.line;
            line.before = (ended - entry.at).count / float(ticksPerSecond);
            result.lines ~= line;
        }
        foreach (ref entry; entries)
            if (entry.line.kind == RecapLine.Kind.damage)
                (entry.line.mine ? result.dealt : result.taken) += cast(int) entry.line.amount;
        if (!won)
            foreach (spell, at; ready)
                if (at + fromMs(3000) >= ended)         // ours: later than that it was too late to think of it
                    if (const look = looks.spell(spell))
                        result.unused ~= look.title;
        return result;
    }
}

/// Something that takes damage in its owner's place.
private bool defends(const World world, SpellId spell) @safe
{
    foreach (ref effect; world.rules.effectsOf(spell))
        if (effect.aura == AuraKind.absorb && !world.rules.needsTarget(spell))
            return !world.rules.isPassive(spell);
    return false;
}
