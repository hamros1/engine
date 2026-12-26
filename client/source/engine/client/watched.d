/// What the player has seen enemies use of the three things that fights are traded with. Nothing hidden is told: it all comes from
/// events that anybody in sight gets.
module engine.client.watched;

import engine.client.looks : Looks, Tracked;
import engine.client.view.moves : Moves;
import engine.core.time : fromMs, Tick, Ticks, ticksPerSecond;
import engine.game.amounts : cooldownMs;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : buttonsOf;
import engine.game.rules : Rules;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.uimodel.views : ControlView;
import std.algorithm : any, canFind, max;
import std.sumtype : match;
import std.traits : EnumMembers;
import std.typecons : Rebindable;

struct Watched
{
    private static struct Use
    {
        Tick at, ends;
        Tick stands;                    /// what it left on the ground still brings its owner back until then
        Ticks total;
    }

    private static struct Wind
    {
        SpellId spell;
        Tick ripe;
    }

    private static struct Kind
    {
        Tracked kind;
        string picture;
    }

    private Use[Tracked.max + 1][uint] uses;    /// by unit
    private Kind[][uint] kinds;                 /// by class and level, in these rules
    private Rebindable!(const Rules) kindsIn;
    private Wind[uint] winds;

@safe:

    /// Somebody came or left.
    void arrange(const Moves moves)
    {
        typeof(uses) kept;
        foreach (unit, use; uses)
            if (const now = moves.now(UnitId(unit)))
                kept[now.value] = use;
        uses = kept;
        winds = null;
    }

    void heard(const World world, const Looks looks, const GameEvent[] events)
    {
        foreach (ref event; events)
            event.match!(
                (const CastStarted e) { winds[e.caster.value] = Wind(e.spell, world.now + fromMs(e.castMs)); },
                (const CastLaunched e) { used(world, looks, e.caster, e.spell); },
                (const SpellLanded e) {
                    if (e.triggered && world.rules.tables.zones.any!(def => def.luckSpell && def.luckSpell == e.spell))
                        givenBack(world, e.caster);
                },
                (const CastStopped e) {
                    // Whoever stops earlier has only feinted, and pays nothing. Neither does one whom somebody else has stopped.
                    enum late = Ticks(6);
                    const wind = winds.get(e.caster.value, Wind.init);
                    if (wind.spell == e.spell && e.by == e.caster && world.now + late >= wind.ripe && world.rules.spell(e.spell).flags.has(SpellFlag.spentWhenEvaded))
                        used(world, looks, e.caster, e.spell);
                },
                (const _) {},
            );
    }

    private void used(const World world, const Looks looks, UnitId caster, SpellId id)
    {
        const look = looks.spell(id);
        if (!look || look.tracked == Tracked.no || !world.exists(caster))
            return;
        const spell = world.rules.spell(id);
        const total = fromMs(cooldownMs(world.rules, world.unit(caster), spell));
        Ticks stands;
        foreach (ref def; world.rules.zonesOf(id))
            if (def.returns)
                stands = fromMs(def.durationMs);
        auto all = uses.get(caster.value, (Use[Tracked.max + 1]).init);
        const back = all[look.tracked].stands > world.now;      // the second use of the same thing
        const from = back ? world.now : world.now + stands;
        all[look.tracked] = Use(world.now, from + total, back ? Tick.init : from, total);
        uses[caster.value] = all;
    }

    /// Its luck gave back what it has just used.
    private void givenBack(const World world, UnitId caster)
    {
        enum just = Ticks(6);
        if (auto all = caster.value in uses)
            foreach (ref use; *all)
                if (use.at.number && use.at + just >= world.now)
                    use = Use.init;
    }

    /// One for each kind that this class has: its way out, its shield, its setup. In that order.
    ControlView[] marksOf(const World world, const Looks looks, const ref Unit unit, ControlView[] views = null)
    {
        const used = uses.get(unit.id.value, (Use[Tracked.max + 1]).init);
        foreach (ref one; kindsOf(world.rules, looks, unit.class_, unit.level))
            views ~= viewOf(world, one.picture, used[one.kind]);
        return views;
    }

    /// Which of them a class has at a level does not change, and it takes a walk through all spells.
    private const(Kind)[] kindsOf(const Rules rules, const Looks looks, ClassId class_, ubyte level)
    {
        if (kindsIn !is rules)
        {
            kindsIn = rules;
            kinds = null;
        }
        const key = class_.value << 8 | level;
        if (const known = key in kinds)
            return *known;
        Kind[] all;
        const buttons = buttonsOf(rules, class_, level);
        foreach (kind; [EnumMembers!Tracked][1 .. $])
            foreach (ref look; looks.spells)
                if (look.tracked == kind && (buttons.canFind(look.spell) || buttons.canFind(rules.spell(look.spell).formOf)))
                {
                    all ~= Kind(kind, look.picture);
                    break;
                }
        return kinds[key] = all;
    }

    private static ControlView viewOf(const World world, string picture, const Use use)
    {
        enum float flash = 0.5;         // ours, seconds
        ControlView view = {picture: picture};
        if (!use.at.number)
            return view;
        const since = (world.now - use.at).count / float(ticksPerSecond);
        view.fresh = max(0f, 1 - since / flash);
        if (use.ends > world.now && use.stands <= world.now)
        {
            view.left = (use.ends - world.now).count / float(ticksPerSecond);
            view.total = use.total.count / float(ticksPerSecond);
        }
        return view;
    }
}
