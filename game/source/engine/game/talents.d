/// What a player chooses during a match. A talent is a passive spell, as in WoW. The rows open for everybody at once.
module engine.game.talents;

import engine.core.time : fromMs, Tick;
import engine.game.auras : addPassive;
import engine.game.defs;
import engine.game.events : TalentGained;
import engine.game.rules : Rules;
import engine.game.stats : refreshStats;
import engine.game.unit : Unit;
import engine.game.world : World;
import std.algorithm : canFind, filter;
import std.array : array;

@safe:

Tick opensAt(const Rules rules, TalentRowId row) pure
{
    return Tick.init + fromMs(rules.talentRow(row).opensMs);
}

/// Which one of this row, or none.
TalentId inRow(const Rules rules, const TalentId[] from, TalentRowId row) pure
{
    foreach (id; from)
        if (rules.talent(id).row == row)
            return id;
    return TalentId.init;
}

/// From a player, so nothing in it is trusted. While the row is closed the choice is only a plan and can change. Then it is final.
void choose(World world, ref Unit unit, TalentId id)
{
    const def = world.rules.findTalent(id);
    if (!def || def.class_ != unit.class_ || inRow(world.rules, unit.talents, def.row))
        return;
    const row = def.row;
    unit.planned = unit.planned.filter!(other => world.rules.talent(other).row != row).array ~ id;
}

/// What was planned comes into force, in the order in which the rows open.
void openRows(World world, ref Unit unit)
{
    if (!unit.planned.length || !unit.alive)
        return;
    foreach (ref row; world.rules.tables.talentRows)
    {
        const id = inRow(world.rules, unit.planned, row.id);
        if (!id || opensAt(world.rules, row.id) > world.now)
            continue;
        unit.planned = unit.planned.filter!(other => other != id).array;
        unit.talents ~= id;
        addPassive(world.rules, unit, world.rules.talent(id).spell, world.lastAuraId);
        refreshStats(world.rules, unit);
        world.emit(TalentGained(unit.id, id));
    }
}
