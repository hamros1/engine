/// One match: everything that changes while it is played.
module engine.game.world;

import engine.core.random : Random;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.chains : Strikes;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events;
import engine.game.holding : Holding;
import engine.game.respawning : Wave;
import engine.game.rounds : Rounds;
import engine.game.rules : Rules;
import engine.game.spirits : Worn;
import engine.game.unit;
import engine.game.zones : Zone;

/// What a spell will do to one target, rolled when it leaves the caster.
struct Impact
{
    Outcome outcome;
    ubyte comboPoints;
    double[] amounts;       /// one for each effect of the spell
    bool[] reached;         /// whether that effect is for this unit
    double critBonus = 1;   /// times what a critical hit normally adds
    bool sure;              /// no counter takes it
    bool aimed;             /// at this unit, and not only passing or around it
    bool sentBack;          /// by somebody whose own button it was not
}

struct Projectile
{
    UnitId caster, target;
    SpellId spell;
    Impact impact;
    Tick arrives;
    bool triggered;         /// a proc sent it, and no counter answers it
    Ticks waits;            /// of several missiles: this long behind the first
    Vec3 from;              /// likewise: where its caster stood
    bool lit;               /// see Unit
    package Strikes strikes;    /// who is struck by the same use, if that is several
}

/// The part of a blow that comes later, see habits.d.
struct Late
{
    Tick at;
    UnitId caster, target;
    SpellId spell;
    EffectId effect;
    Outcome outcome;
    double amount = 0, critBonus = 1;
    SpellId from;           /// the passive that keeps it back
}

/// How the goals of one side came out. Home: they gave up in time, which is no failure.
enum Verdict : ubyte { none, open, won, home, lost }

final class World
{
    const Rules rules;
    const CollisionMap map;
    const ModeId mode;          /// none: nothing here says when it is over
    Tick now;
    Random random;
    Unit[] units;               /// by place, see UnitId. Whoever has left stays until the place is given again
    Projectile[] projectiles;
    Late[] lates;
    GameEvent[] events;         /// of the latest step
    package GameEvent[] unheard;    /// from after it, when somebody left or came back to life
    UnitId[] risen;             /// of the latest step, whom a friend has raised
    UnitId[] returned;          /// likewise, who has come back with a group or is another class now: nothing that anybody knew of them holds
    uint lastAuraId, lastZoneId;
    Zone[] zones;               /// in the order in which they came
    Verdict[] verdicts;         /// by side, where goals decide. See match
    Rounds rounds;
    package Strikes strikes;    /// whom the same use strikes at this moment, if that is several
    Vec3 middle;                /// of a fight with a border
    Holding holding;            /// where a place decides
    Wave[] waves;               /// by side, where the fallen come back
    bool ended;

@safe:

    this(const Rules rules, const CollisionMap map, ModeId mode, ulong seed)
    {
        this.rules = rules;
        this.map = map;
        this.mode = mode;
        random = Random(seed);
    }

    /// Also one who has left, for as long as an aura names them.
    ref inout(Unit) unit(UnitId id) inout
    in (id.place && units[id.place - 1].id == id)
    {
        return units[id.place - 1];
    }

    /// This one, not gone, and not another who has or had the same place.
    bool exists(UnitId id) const
    {
        return id && at(id.place) == id;
    }

    /// Whoever is in this place now, or nobody. For a number from outside, which knows no lives.
    UnitId at(ushort place) const
    {
        return place && place <= units.length && !units[place - 1].gone ? units[place - 1].id : UnitId.init;
    }

    /// These four between two steps, at any time.
    /// Given: passives besides those of the class, in force before its health is filled. Kept: what the character has chosen in calm. What is not for
    /// this class, or is no more, is left out. Wholes: what it has chosen for its other classes.
    UnitId spawn(ClassId class_, ubyte level, ubyte side, Body body_, const SpellId[] given = null, const TalentId[] kept = null, const(Worn)[] wholes = null)
    {
        import engine.game.presence : spawn;
        return spawn(this, class_, level, side, body_, given, kept, wholes);
    }

    void leave(UnitId id)
    {
        import engine.game.presence : leave;
        leave(this, id);
    }

    /// Back to how the unit began, at this place, with what it was given before and is given now.
    void restore(UnitId id, Body body_, const SpellId[] given = null)
    {
        import engine.game.presence : restore;
        restore(this, id, body_, given);
    }

    /// Without auras of others, out of the fight and with full health at this place. Nobody's cast at it ends.
    void makeWhole(UnitId id, Body body_)
    {
        import engine.game.presence : makeWhole;
        makeWhole(this, id, body_);
    }

    int maximumOf(const ref Unit unit, Power power) const
    {
        const fixed = rules.powers[power].maximum;
        return fixed ? fixed : cast(int) unit.stat(Stat.maxMana);
    }

    void emit(T)(T event)
    {
        events ~= GameEvent(event);
    }
}
