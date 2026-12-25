/// Who plays a unit in the place of a person: the rows of its class decide. Studio and the server ask the same.
module engine.game.minds;

import engine.core.random : Random;
import engine.game.defs : ClassId;
import engine.game.encounter : Encounter;
import engine.game.mind : Mind;
import engine.game.practice : Practice;
import engine.game.rules : Rules;
import std.algorithm : any;

/// A creature follows its phases, and anybody else practises. Null without rows.
/// Rows: any struct that has the tables of practice and encounters among its own.
Mind mindOf(Rows)(const Rows rows, ClassId class_, const Rules rules, Random random)
{
    if (rows.encounterPhases.any!((ref const row) => row.class_ == class_))
        return new Encounter(class_, rows.encounterPhases, rows.encounterMoves, rows.encounterRages, rows.encounterHelpers, rules);
    foreach (ref row; rows.practice)
        if (row.class_ == class_)
            return new Practice(row, rows.practiceMoves, rules, random);
    return null;
}
