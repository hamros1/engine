/// A talent that is only for whoever has chosen another one: one leans only towards a neighbour of one's nature. Ours.
module engine.game.leaning;

import engine.game.defs;
import engine.game.rules : Rules, RulesException;
import std.algorithm : all, any, canFind;
import std.conv : text;

@safe:

/// Does everything of this choice have what it needs beside it?
bool stands(const Rules rules, const TalentId[] choice) pure
{
    return choice.all!(id => fits(rules, choice, id));
}

/// Would this one fit beside those?
bool fits(const Rules rules, const TalentId[] choice, TalentId id) pure
{
    const def = rules.findTalent(id);
    return def && (!def.beside.length || def.beside.canFind!(other => choice.canFind(other)));
}

/// Does this row hold what needs something beside it, or what others need?
bool isPaired(const Rules rules, TalentRowId row) pure
{
    return rules.tables.talents.any!((ref const def) => def.beside.length && (def.row == row || rules.talent(def.beside[0]).row == row));
}

/// Opposites never lean towards each other, so whoever needs one of some is never one of them, and those need nothing themselves.
package void checkLeaning(const Rules rules)
{
    foreach (ref row; rules.tables.talents)
        foreach (other; row.beside)
            if (rules.talent(other).row == row.row || rules.talent(other).beside.length || rules.talent(other).class_ != row.class_)
                throw new RulesException(text("talent ", row.id.value, " needs one of another row beside it, that needs none"));
}
