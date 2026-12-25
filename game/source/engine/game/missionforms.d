/// The forms in which the enemy of a mission shows himself, one harder than the other. Ours.
module engine.game.missionforms;

import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Optional, Ref, Table;
import engine.game.defs : SpellDef, SpellId;
import engine.game.talks : MissionDef, MissionId;
import std.algorithm : any, filter, sort;
import std.array : array;
import std.conv : text;

alias FormId = Id!"mission form";

/// One form of one mission. A mission without rows here has a single one, which is the first and has nothing more than its rows.
@Table("mission_forms") struct MissionFormDef
{
    @Key FormId id;
    @Ref!MissionDef MissionId mission;
    ubyte order = 1;                        /// from 1, each harder than the one before. fromForm and toForm in the tables of encounters count so
    @MaxLength(24) string name;
    @Optional @Ref!MissionFormDef FormId opens;     /// it is there for whoever goes with somebody who has won this one. None: for everybody
    @Optional @Ref!SpellDef SpellId spell;          /// the passive with which every enemy of the mission is born
    uint rageMs;                            /// after so long he rages. 0: after as long as encounter_rages says
}

@safe:

/// Is something with these two columns there in this form? toForm 0 is without an end.
bool isIn(ubyte form, ubyte fromForm, ubyte toForm) pure nothrow @nogc
{
    return form >= fromForm && (!toForm || form <= toForm);
}

/// Of one mission, the first one first.
MissionFormDef[] formsOf(const MissionFormDef[] rows, MissionId mission)
{
    auto own = rows.filter!((ref const row) => row.mission == mission).array.dup;
    own.sort!((a, b) => a.order < b.order);
    return own;
}

/// The one of this order. Without rows there is only the first.
MissionFormDef formAt(const MissionFormDef[] own, ubyte order)
{
    foreach (ref row; own)
        if (row.order == order)
            return row;
    assert(!own.length && order == 1, "there is no such form");
    return MissionFormDef.init;
}

bool hasForm(const MissionFormDef[] own, ubyte order)
{
    return own.length ? own.any!((ref const row) => row.order == order) : order == 1;
}

/// Null, or what is wrong with the rows of one mission.
string problemOf(const MissionFormDef[] own)
{
    foreach (i, ref row; own)
    {
        if (row.order != i + 1)
            return text("form ", row.id.value, ": the orders are 1, 2, 3 and so on");
        if (!row.name.length)
            return text("form ", row.id.value, " needs a name");
        if (row.opens && !own[0 .. i].any!((ref const before) => before.id == row.opens) || !i && row.opens)
            return text("form ", row.id.value, " is opened by one that comes before it in the same mission");
    }
    return null;
}

unittest // the columns count from 1, and 0 is without an end
{
    assert(isIn(1, 0, 0) && isIn(3, 0, 0) && isIn(2, 2, 2) && !isIn(1, 2, 2) && !isIn(3, 2, 2) && isIn(3, 3, 0) && !isIn(2, 3, 0));
}

unittest // without rows there is one form. The others need an order of their own and one before them that opens them
{
    MissionFormDef row(uint id, ubyte order, uint opens)
    {
        MissionFormDef made = {id: FormId(id), mission: MissionId(1), order: order, name: "One", opens: FormId(opens)};
        return made;
    }
    assert(hasForm(null, 1) && !hasForm(null, 2) && !problemOf(null) && !formAt(null, 1).id);
    const good = formsOf([row(7, 2, 5), row(5, 1, 0)], MissionId(1));
    assert(!problemOf(good) && good[0].id == FormId(5) && hasForm(good, 2) && !hasForm(good, 3) && formAt(good, 2).id == FormId(7));
    assert(!formsOf(good, MissionId(2)).length);
    assert(problemOf([row(5, 2, 0)]) && problemOf([row(5, 1, 0), row(7, 1, 5)]) && problemOf([row(5, 1, 7), row(7, 2, 5)]) && problemOf([row(5, 1, 0), row(7, 2, 8)]));
}
