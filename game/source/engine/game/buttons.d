/// Ours. Kinds of buttons, such as the main attack of a spec. What changes a kind names no spec and no spell.
module engine.game.buttons;

import engine.game.defs;
import engine.game.modifiers : shareTag;
import engine.game.rules : Rules, RulesException;
import std.algorithm : canFind, count;
import std.conv : text;

@safe:

/// Does this spell carry one of the tags, or is it such a button for the class?
bool isAny(const Rules rules, ClassId class_, const ref SpellDef spell, const TagId[] tags) pure
{
    return shareTag(tags, spell.tags) || shareTag(tags, rules.kindsOf(class_, spell));
}

/// The power that the ultimate of this class needs, or else the class's own.
Power mainPower(const Rules rules, ClassId class_) pure
{
    foreach (ref row; rules.tables.classButtons)
        if (row.class_ == class_ && rules.tables.tags.canFind!(tag => tag.id == row.tag && tag.great))
            return rules.spell(row.spell).power;
    return rules.class_(class_).power;
}

package void checkButtons(const Rules rules)
{
    foreach (ref row; rules.tables.classButtons)
        if (rules.isPassive(row.spell) || rules.spell(row.spell).formOf
            || !rules.tables.classSpells.canFind!(known => known.class_ == row.class_ && known.spell == row.spell)
            || rules.tables.classButtons.count!(other => other.class_ == row.class_ && other.tag == row.tag) != 1)
            throw new RulesException(text("class_buttons: spell ", row.spell.value, " is not a button that class ", row.class_.value, " always has, or the class has two of that kind"));
}
