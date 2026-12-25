/// What the loader cannot see in the tables of a whole choice.
module engine.game.spiritcheck;

import engine.game.defs;
import engine.game.rules : Rules, RulesException;
import engine.game.spirits : mostOf, spiritOf, termsOf;
import std.algorithm : canFind, count;
import std.conv : text;

@safe:

package void checkSpirits(const Rules rules)
{
    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }

    with (rules)
    {
        require(tables.spiritRules.length == (tables.spirits.length ? 1 : 0), "spirit_rules has one row, and only where there are spirits");
        foreach (ref row; tables.choiceRows)
        {
            require(row.most && talentRow(row.row).moment == ChoiceMoment.inCalm && tables.choiceRows.count!(other => other.row == row.row) == 1,
                text("choice_rows: talent row ", row.row.value, " needs a number, once, and is chosen in calm"));
            // whoever chooses one by itself has one of the row at most, so what comes in larger numbers must be part of the whole
            require(row.most == 1 || !tables.talents.canFind!(talent => talent.row == row.row && !spiritOf(rules, talent.id)),
                text("choice_rows: talent row ", row.row.value, " holds several, and then each is a spirit"));
        }
        foreach (ref row; tables.spirits)
        {
            const def = talent(row.talent);
            require(mostOf(rules, def.row) && !def.class_ && row.cost && row.cost <= tables.spiritRules[0].points && tables.spirits.count!(other => other.talent == row.talent) == 1,
                text("spirits: talent ", row.talent.value, " is for every class, in a row of the whole choice, and costs something that can be paid"));
            require((row.kind == SpiritKind.borrowed) == !isPassive(def.spell) && (row.kind == SpiritKind.borrowed) == (row.notFor.length > 0),
                text("spirits: talent ", row.talent.value, ": a borrowed spirit is a button and comes from a class, and every other is a passive"));
            foreach (ref known; tables.classSpells)
                require(known.spell != def.spell || row.notFor.canFind(known.class_), text("spirits: class ", known.class_.value, " has the button of talent ", row.talent.value, " already"));
        }
        foreach (ref row; tables.vowTerms)
            require(row.points && !talent(row.talent).class_ && mostOf(rules, talent(row.talent).row) == 1 && !spiritOf(rules, row.talent)
                && tables.vowTerms.count!(other => other.talent == row.talent) == 1, text("vow_terms: talent ", row.talent.value, " gives points, and is a vow"));
        foreach (ref row; tables.openChoices)
            require(tables.openChoices.count!(other => other.mode == row.mode) == 1, text("open_choices: mode ", row.mode.value, " has two rows"));
    }
}
