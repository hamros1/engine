/// One match: everything that changes while it is played.
module engine.game.world;

import engine.core.random : Random;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : addPassives;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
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
}

struct Projectile
{
    UnitId caster, target;
    SpellId spell;
    Impact impact;
    Tick arrives;
    Ticks waits;            /// of several missiles: this long behind the first
    Vec3 from;              /// likewise: where its caster stood
}

final class World
{
    const Rules rules;
    const CollisionMap map;
    const ModeId mode;
    Tick now;
    Random random;
    Unit[] units;               /// by place, see UnitId
    Projectile[] projectiles;
    GameEvent[] events;         /// of the latest step
    uint lastAuraId, lastZoneId;
    Zone[] zones;               /// in the order in which they came
    bool ended;

@safe:

    this(const Rules rules, const CollisionMap map, ModeId mode, ulong seed)
    {
        this.rules = rules;
        this.map = map;
        this.mode = mode;
        random = Random(seed);
    }

    ref inout(Unit) unit(UnitId id) inout
    in (id.place && units[id.place - 1].id == id)
    {
        return units[id.place - 1];
    }

    /// This one, and not another who has or had the same place.
    bool exists(UnitId id) const
    {
        return id && at(id.place) == id;
    }

    /// Whoever is in this place now, or nobody. For a number from outside, which knows no lives.
    UnitId at(ushort place) const
    {
        return place && place <= units.length ? units[place - 1].id : UnitId.init;
    }

    /// Only before the first step.
    UnitId spawn(ClassId class_, ubyte level, ubyte side, Body body_)
    in (now == Tick.init)
    {
        Unit unit;
        unit.id = unitId(cast(uint) units.length + 1, 0);
        unit.class_ = class_;
        unit.level = level;
        unit.side = side;
        unit.body_ = body_;
        addPassives(this, unit);
        refreshStats(rules, unit);
        unit.health = cast(int) unit.stat(Stat.maxHealth);
        const power = rules.class_(class_).power;
        unit.powers[power].parts = rules.powers[power].startsEmpty ? 0 : maximumOf(unit, power) * powerUnit;
        if (auto row = rules.secondary(class_))
            unit.powers[row.power].parts = row.atStart * powerUnit;
        units ~= unit;
        return unit.id;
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
