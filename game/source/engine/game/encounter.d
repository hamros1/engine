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
import engine.game.helpless : isHelpless;
import engine.game.mind : Mind;
import engine.game.practiceways : towards;
import engine.game.rules : Rules;
import engine.game.space : canSee, isClear, mayAttack;
import engine.game.step : Command, StopCasting, UseSpell;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, sort;
import std.math : atan2;
import std.sumtype : match;

@Table("encounter_phases") struct EncounterPhaseDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ubyte fromPercent;                      /// of its health, and below
    @Optional @Ref!SpellDef SpellId begins; /// it uses this first, and nothing else until that is over
}

@Table("encounter_moves") struct EncounterMoveDef
{
    @Key @Numbered uint id;
    @Ref!EncounterPhaseDef uint phase;
    ubyte order;                    /// of those that are due and possible, the lowest
    @Ref!SpellDef SpellId spell;
    uint firstMs, everyMs;          /// after the phase has begun, and then from one use to the next
    float within = 0;               /// yards: only when its enemy is as near as this. 0: does not matter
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
    private const(EncounterPhaseDef)[] phases;      /// the highest share of health first
    private const(EncounterMoveDef)[][] moves;      /// for each phase, by order
    private Tick[] due;                             /// for each move of the running phase
    private size_t phase;
    private bool begun, clocked;                    /// what begins its phase went off, and the clock of its moves runs
    private bool engaged;
    private Tick since;                             /// it fights
    private uint request;
    private int turn = 1;
    private Command[2] commands;

    this(ClassId class_, const EncounterPhaseDef[] phases, const EncounterMoveDef[] all, const EncounterRageDef[] rages, const Rules rules)
    {
        this.class_ = class_;
        EncounterPhaseDef[] own;
        foreach (ref row; phases)
            if (row.class_ == class_)
                own ~= row;
        own.sort!((a, b) => a.fromPercent > b.fromPercent);
        this.phases = own;
        foreach (ref row; own)
        {
            EncounterMoveDef[] list;
            foreach (ref move; all)
                if (move.phase == row.id)
                    list ~= move;
            list.sort!((a, b) => a.order < b.order);
            moves ~= list;
        }
        foreach (ref row; rages)
            if (row.class_ == class_)
                this.rages ~= row;
        check(rules);
    }

    void check(const Rules rules) const
    {
        import engine.game.forms : buttonsOf;
        import std.conv : text;
        import std.exception : enforce;

        const known = buttonsOf(rules, class_, 80);
        enforce(phases.length && phases[0].fromPercent == 100, "a creature needs a phase from 100% on");
        foreach (i, ref row; phases)
        {
            enforce(!i || row.fromPercent < phases[i - 1].fromPercent, text("encounter phase ", row.id, " begins together with another"));
            enforce(!row.begins || known.canFind(row.begins), text("encounter phase ", row.id, " begins with an unknown spell"));
            enforce(moves[i].length, text("encounter phase ", row.id, " has no moves"));
            foreach (n, ref move; moves[i])
                enforce(known.canFind(move.spell) && move.everyMs && (!n || moves[i][n - 1].order != move.order),
                    text("encounter phase ", row.id, " needs a known spell, a time and an order of its own for move ", move.order));
        }
        foreach (ref row; rages)
            enforce(known.canFind(row.spell) && row.afterMs && !rules.spell(row.spell).durationMs, text("encounter rage ", row.id, " needs a time and a known aura that stays"));
    }

    void reset()
    {
        engaged = false;
        turn = 1;
        phase = 0;
        due = null;
        begun = clocked = false;
        request = 0;
    }

    Command[] think(const World world, UnitId self, UnitId enemy, bool fights)
    {
        const unit = world.unit(self), other = world.unit(enemy);
        if (!unit.alive)
            return null;
        MoveInput stand = {facing: unit.body_.facing};
        if (!fights || !mayAttack(unit, other) || !canSee(world, unit, other))
            return unit.isCasting ? press(self, stand, StopCasting(0)) : steer(self, stand);

        while (phase + 1 < phases.length && unit.health * 100L <= cast(long) unit.stat(Stat.maxHealth) * phases[phase + 1].fromPercent)
        {
            phase++;
            begun = clocked = false;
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
        if (!begun && phases[phase].begins)
        {
            if (unit.isCasting)
                return press(self, stand, StopCasting(0));
            if (whyNot(world, unit, phases[phase].begins, self, false) != CastFailure.none)
                return steer(self, stand);
            return press(self, stand, UseSpell(phases[phase].begins, self, ++request));
        }
        foreach (ref row; rages)
            if (world.now - since >= fromMs(row.afterMs) && !carries(unit, row.spell) && whyNot(world, unit, row.spell, self, false) == CastFailure.none)
                return press(self, stand, UseSpell(row.spell, self, ++request));
        if (helpless || isBusy(world, unit))
            return steer(self, stand);
        if (!clocked)
        {
            clocked = true;
            due = null;
            foreach (ref move; moves[phase])
                due ~= world.now + fromMs(move.firstMs);
        }

        const to = other.body_.position - unit.body_.position;
        const gap = length(to);
        MoveInput look = {facing: to.x || to.y ? cast(float) atan2(to.y, to.x) : unit.body_.facing};
        foreach (i, ref move; moves[phase])
        {
            if (due[i] > world.now || move.within && gap > move.within || whyNot(world, unit, move.spell, enemy, false) != CastFailure.none)
                continue;
            due[i] = world.now + fromMs(move.everyMs);
            return press(self, look, UseSpell(move.spell, enemy, ++request));
        }
        enum float inside = 1;      // ours, yards nearer than it reaches
        const near = world.rules.combat.meleeReachMin + world.rules.moreReach(unit.class_) - inside;
        return steer(self, gap > near || !isClear(world, unit, other) ? towards(world, unit.body_.position, other.body_.position, turn) : look);
    }

    private static bool carries(const ref Unit unit, SpellId spell)
    {
        return unit.auras.any!((ref const aura) => aura.spell == spell);
    }

    /// In the last step, or it is still there.
    private static bool wentOff(const World world, const ref Unit unit, SpellId spell)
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
