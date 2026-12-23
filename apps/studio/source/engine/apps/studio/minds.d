/// Who plays a unit in the place of a person: the rows of its class decide.
module engine.apps.studio.minds;

import engine.apps.studio.tables : LookTables;
import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.encounter : Encounter;
import engine.game.mind : Mind;
import engine.game.practice : Practice;
import engine.game.rules : Rules;
import std.algorithm : any;

/// A creature follows its phases, and anybody else practises. Null without rows.
Mind mindOf(const LookTables rows, ClassId class_, const Rules rules, Random random)
{
    if (rows.encounterPhases.any!((ref const row) => row.class_ == class_))
        return new Encounter(class_, rows.encounterPhases, rows.encounterMoves, rows.encounterRages, rules);
    foreach (ref row; rows.practice)
        if (row.class_ == class_)
            return new Practice(row, rows.practiceMoves, rules, random);
    return null;
}
