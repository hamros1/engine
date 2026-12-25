/// Plays a creature from rows: phases that begin at a share of its health, and in each of them moves by the clock. CMaNGOS looks through a list of
/// spells for the first that is ready and fits (UnitAI::UpdateSpellLists), and so does this.
module engine.game.encounter;

import engine.core.math : length, Vec3;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.core.time : fromMs, Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : MoveInput, moveOf;
import engine.game.defs;
import engine.game.events : CastFailure, CastLaunched;
import engine.game.helpers : EncounterHelperDef;
import engine.game.helpless : isHelpless;
import engine.game.kindstops : stopOf;
import engine.game.mind : Mind;
import engine.game.missionforms : isIn, MissionFormDef;
import engine.game.practiceways : towards;
import engine.game.rules : Rules;
import engine.game.space : canSee, isClear, mayAttack;
import engine.game.step : Command, StopCasting, UseSpell;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, filter, map, max, sort;
import std.array : array;
import std.math : atan2;
import std.sumtype : match;

@Table("encounter_phases") struct EncounterPhaseDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ubyte fromPercent;                      /// of its health, and below
    @Optional @Ref!SpellDef SpellId begins; /// it uses this first, and nothing else until that is over
    ubyte fromForm, toForm;                 /// only in these forms of a mission, see mission_forms. 0: from the first, and up to the last
}

@Table("encounter_moves") struct EncounterMoveDef
{
    @Key @Numbered uint id;
    @Ref!EncounterPhaseDef uint phase;
    ubyte order;                    /// of those that are due and possible, the lowest
    @Ref!SpellDef SpellId spell;
    uint firstMs, everyMs;          /// after the phase has begun, and then from one use to the next
    float within = 0;               /// yards: only when its enemy is as near as this. 0: does not matter
    float allWithin = 0;            /// the same for every enemy who lives. Until then it goes to the farthest
    uint waitsMs;                   /// but no longer than this, or whoever keeps away would never see it
    ubyte fromForm, toForm;         /// as in encounter_phases
}

/// Ours. After so long a fight it uses this on itself, in whichever phase it is.
@Table("encounter_rages") struct EncounterRageDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    uint afterMs;
    @Ref!SpellDef SpellId spell;            /// an aura that stays
}

final class Encounter : Mind
{
    private const ClassId class_;
    private const(EncounterRageDef)[] rages;
    private const(EncounterPhaseDef)[] allPhases;   /// of every form
    private const(EncounterMoveDef)[] allMoves;
    private const(EncounterHelperDef)[] helpers;
    private MissionFormDef form;
    private const(EncounterPhaseDef)[] phases;      /// of this form, the highest share of health first
    private const(EncounterMoveDef)[][] moves;      /// for each phase, by order
    private Tick[] due;                             /// for each move of the running phase
    private size_t phase;
    private bool winds, begun, clocked;             /// it has begun to cast what begins its phase, that went off or was stopped, and the clock of its moves runs
    private Tick clockedAt;
    private const(uint)[] called;                   /// the helpers who have come
    private SpellId owed;                           /// it uses this as soon as it can
    private bool engaged;
    private Tick since;                             /// it fights
    private uint request;
    private Command[2] commands;
    private int turn = 1;

    this(ClassId class_, const EncounterPhaseDef[] phases, const EncounterMoveDef[] all, const EncounterRageDef[] rages, const EncounterHelperDef[] helpers, const Rules rules)
    {
        this.class_ = class_;
        allPhases = phases.filter!((ref const row) => row.class_ == class_).array;
        allMoves = all.filter!((ref const move) => allPhases.any!((ref const row) => row.id == move.phase)).array;
        this.rages = rages.filter!((ref const row) => row.class_ == class_).array;
        this.helpers = helpers.filter!((ref const helper) => allPhases.any!((ref const row) => row.id == helper.phase)).array;
        showForm(MissionFormDef.init);
        check(rules);
    }

    uint reactMs() const @safe
    {
        return 0;
    }

    /// Before the fight. Without it, it is the first one.
    void showForm(const MissionFormDef form) @safe
    {
        this.form = form;
        phases = phasesIn(form.order);
        moves = phases.map!((ref const row) => movesIn(row, form.order)).array;
        reset();
    }

    private const(EncounterPhaseDef)[] phasesIn(ubyte form) const @safe
    {
        auto own = allPhases.filter!((ref const row) => isIn(form, row.fromForm, row.toForm)).array.dup;
        own.sort!((a, b) => a.fromPercent > b.fromPercent);
        return own;
    }

    private const(EncounterMoveDef)[] movesIn(const ref EncounterPhaseDef phase, ubyte form) const @safe
    {
        auto own = allMoves.filter!((ref const move) => move.phase == phase.id && isIn(form, move.fromForm, move.toForm)).array.dup;
        own.sort!((a, b) => a.order < b.order);
        return own;
    }

    /// In each form that a row names, and in the one after them all.
    void check(const Rules rules) const
    {
        import std.algorithm : maxElement;

        const last = max(allPhases.map!(row => max(row.fromForm, row.toForm)).maxElement(0), allMoves.map!(row => max(row.fromForm, row.toForm)).maxElement(0));
        foreach (form; 1 .. last + 2)
            check(rules, cast(ubyte) form);
    }

    private void check(const Rules rules, ubyte form) const
    {
        import engine.game.forms : buttonsOf;
        import std.conv : text;
        import std.exception : enforce;

        const known = buttonsOf(rules, class_, 80);
        const phases = phasesIn(form);
        enforce(phases.length && phases[0].fromPercent == 100, "a creature needs a phase from 100% on");
        foreach (i, ref row; phases)
        {
            const where = text("encounter phase ", row.id, " in form ", form);
            enforce(!i || row.fromPercent < phases[i - 1].fromPercent, where ~ " begins together with another");
            enforce(!row.begins || known.canFind(row.begins), where ~ " begins with an unknown spell");
            const moves = movesIn(row, form);
            enforce(moves.length, where ~ " has no moves");
            foreach (n, ref move; moves)
                enforce(known.canFind(move.spell) && move.everyMs && !move.allWithin == !move.waitsMs && (!n || moves[n - 1].order != move.order),
                    text(where, " needs a known spell, a time and an order of its own for move ", move.order));
        }
        foreach (ref row; helpers)
            enforce(known.canFind(row.late) && !rules.isHarmful(row.late) && row.limitMs && row.class_ != class_ && row.name.length,
                text("encounter helper ", row.id, " needs a name, a class of its own, a time, and a known spell for whom it helps"));
        foreach (ref row; rages)
            enforce(known.canFind(row.spell) && row.afterMs && !rules.spell(row.spell).durationMs, text("encounter rage ", row.id, " needs a time and a known aura that stays"));
    }

    void reset() @safe
    {
        engaged = false;
        turn = 1;
        phase = 0;
        due = null;
        winds = begun = clocked = false;
        called = null;
        owed = SpellId.init;
        request = 0;
    }

    /// The helpers whose time has come, each of them once.
    package const(EncounterHelperDef)[] takeCalls(const World world) @safe
    {
        const(EncounterHelperDef)[] due;
        foreach (ref row; helpers)
            if (clocked && row.phase == phases[phase].id && isIn(form.order, row.fromForm, row.toForm) && !called.canFind(row.id)
                && world.now >= clockedAt + fromMs(row.afterMs))
            {
                due ~= row;
                called ~= row.id;
            }
        return due;
    }

    /// None: it owes nothing any more.
    package void owe(SpellId spell) @safe
    {
        owed = spell;
    }

    Command[] think(const World world, UnitId self, UnitId enemy, bool fights)
    {
        const unit = world.unit(self), other = world.unit(enemy);
        if (!unit.alive)
            return null;
        MoveInput stand = {facing: unit.body_.facing};
        // What needs nobody in its eyes goes on without: the opening of a phase, and what reaches everywhere.
        const goesOn = unit.isCasting && (unit.cast_.spell == phases[phase].begins || world.rules.isEverywhere(unit.cast_.spell));
        if (!fights || !goesOn && (!mayAttack(unit, other) || !canSee(world, unit, other)))
            return unit.isCasting ? press(self, stand, StopCasting(0)) : steer(self, stand);

        while (phase + 1 < phases.length && unit.health * 100L <= cast(long) unit.stat(Stat.maxHealth) * phases[phase + 1].fromPercent)
        {
            phase++;
            winds = begun = clocked = false;
        }
        if (!engaged)
        {
            engaged = true;
            since = world.now;
        }
        const helpless = isHelpless(world, unit) || hasAura(world, unit, AuraKind.pacifySilence);
        // A press can come to nothing, as when its ring breaks in the same step. Only what went off counts.
        if (!begun && phases[phase].begins && wentOff(world, unit, phases[phase].begins))
            begun = true;
        // A cast that was stopped is over as well.
        const winding = !begun && phases[phase].begins && unit.cast_.spell == phases[phase].begins;
        if (!begun && winds && !winding)
            begun = true;
        winds = winding;
        if (winding)
            return steer(self, stand);
        if (!begun && phases[phase].begins)
        {
            if (unit.isCasting)
                return press(self, stand, StopCasting(0));
            if (stopOf(world, phases[phase].begins) && hasAura(world, unit, AuraKind.counter))
                return steer(self, stand);      // what it holds would take a blow that should count against the cast
            if (whyNot(world, unit, phases[phase].begins, self, false) != CastFailure.none)
                return steer(self, stand);
            return press(self, stand, UseSpell(phases[phase].begins, self, ++request));
        }
        foreach (ref row; rages)
            if (world.now - since >= fromMs(form.rageMs ? form.rageMs : row.afterMs) && !carries(unit, row.spell) && whyNot(world, unit, row.spell, self, false) == CastFailure.none)
                return press(self, stand, UseSpell(row.spell, self, ++request));
        if (owed && wentOff(world, unit, owed))
            owed = SpellId.init;
        if (owed && !isBusy(world, unit) && whyNot(world, unit, owed, self, false) == CastFailure.none)
            return press(self, stand, UseSpell(owed, self, ++request));
        if (helpless || isBusy(world, unit) || unit.helps && laysPlaces(world, unit.helps))
            return steer(self, stand);      // two who strike the ground at once would leave nobody a safe place
        if (!clocked)
        {
            clocked = true;
            clockedAt = world.now;
            due = null;
            foreach (ref move; moves[phase])
                due ~= world.now + fromMs(move.firstMs);
        }

        const to = other.body_.position - unit.body_.position;
        const gap = length(to);
        MoveInput look = {facing: to.x || to.y ? cast(float) atan2(to.y, to.x) : unit.body_.facing};
        UnitId farthest;
        foreach (i, ref move; moves[phase])
        {
            if (move.allWithin && due[i] <= world.now && world.now < due[i] + fromMs(move.waitsMs))
                if (const who = beyond(world, unit, move.allWithin))
                {
                    farthest = who;
                    continue;
                }
            if (due[i] > world.now || move.within && gap > move.within || whyNot(world, unit, move.spell, enemy, false) != CastFailure.none)
                continue;
            due[i] = world.now + fromMs(move.everyMs);
            return press(self, look, UseSpell(move.spell, enemy, ++request));
        }
        if (farthest)
            return steer(self, towards(world, unit.body_.position, world.unit(farthest).body_.position, turn));
        enum float inside = 1;      // ours, yards nearer than it reaches
        const near = world.rules.combat.meleeReachMin + world.rules.moreReach(unit.class_) - inside;
        return steer(self, gap > near || !isClear(world, unit, other) ? towards(world, unit.body_.position, other.body_.position, turn) : look);
    }

    /// Does it wind something up, or are there places of its own on the ground that are still to strike?
    private static bool laysPlaces(const World world, UnitId who)
    {
        return world.exists(who) && world.unit(who).isCasting || world.zones.any!((ref const zone) => zone.owner == who && world.rules.zone(zone.def).endSpell);
    }

    /// The farthest of its enemies, if that one is further away than this.
    private static UnitId beyond(const World world, const ref Unit unit, float yards)
    {
        UnitId who;
        foreach (ref other; world.units)
            if (other.side != unit.side && other.alive && !other.gone && length(other.body_.position - unit.body_.position) > yards)
            {
                yards = length(other.body_.position - unit.body_.position);
                who = other.id;
            }
        return who;
    }

    private static bool carries(const ref Unit unit, SpellId spell) @safe
    {
        return unit.auras.any!((ref const aura) => aura.spell == spell);
    }

    /// In the last step, or it is still there.
    package static bool wentOff(const World world, const ref Unit unit, SpellId spell) @safe
    {
        if (carries(unit, spell))
            return true;
        foreach (ref event; world.events)
            if (event.match!((const CastLaunched go) => go.caster == unit.id && go.spell == spell, (const _) => false))
                return true;
        return false;
    }

    /// One attack at a time: it waits for its cast, for what it has laid on the ground, and for an answer that it is holding.
    private static bool isBusy(const World world, const ref Unit unit)
    {
        const id = unit.id;
        return unit.isCasting || hasAura(world, unit, AuraKind.counter)
            || world.zones.any!((ref const zone) => zone.owner == id && world.rules.zone(zone.def).endSpell);
    }

    private Command[] steer(UnitId self, MoveInput movement)
    {
        commands[0] = Command(self, typeof(Command.action)(moveOf(movement)));
        return commands[0 .. 1];
    }

    private Command[] press(T)(UnitId self, MoveInput movement, T action)
    {
        steer(self, movement);
        commands[1] = Command(self, typeof(Command.action)(action));
        return commands[];
    }
}
