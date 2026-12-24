/// Whom one fights as, at the top of the window with the talents. Only where the server allows another one now.
module engine.client.classchoice;

import engine.client.looks : Looks;
import engine.game.changing : classToBe;
import engine.game.defs : ClassId;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.uimodel.views : TalentRowView, TalentView;
import std.algorithm : sort;

@safe:

/// What was decided can be decided anew too.
package TalentRowView[] withClasses(TalentRowView[] rows, const Looks looks, const Rules rules, const ref Unit own)
{
    TalentRowView classes = {isClass: true, again: true};
    foreach (ref row; looks.classes)
        if (looks.isOffered(rules.tables, row.class_))
            classes.options ~= TalentView(0, 0, row.title, pictureOf(looks, rules, row.class_), row.class_ == own.class_, own.nextClass == row.class_, row.class_.value);
    classes.options.sort!((a, b) => a.title < b.title);
    foreach (ref row; rows)
        row.again = true;
    return classes ~ rows;
}

/// That of the first ability that it presses.
private string pictureOf(const Looks looks, const Rules rules, ClassId id)
{
    foreach (ref row; rules.tables.classSpells)
        if (row.class_ == id && !rules.isPassive(row.spell))
            if (const look = looks.spell(row.spell))
                return look.picture;
    return "";
}

version (unittest)
{
    import engine.client.looks : ClassLookDef;
}

unittest // both are offered, by title, and the one that waits is marked. A talent that was decided can be chosen again
{
    import engine.game.defs : ClassDef, Tables;

    Tables tables;
    tables.classes = [ClassDef(ClassId(1)), ClassDef(ClassId(2))];
    Looks looks;
    looks.classes = [ClassLookDef(1, ClassId(1), "Rogue"), ClassLookDef(2, ClassId(2), "Mage")];
    Unit own;
    own.class_ = ClassId(1);
    own.nextClass = ClassId(2);
    const rows = withClasses([TalentRowView([TalentView(7, 70, "Swift", "", true)])], looks, new Rules(tables), own);
    assert(rows.length == 2 && rows[0].isClass && rows[1].again && classToBe(own) == ClassId(2));
    assert(rows[0].options == [TalentView(0, 0, "Mage", "", false, true, 2), TalentView(0, 0, "Rogue", "", true, false, 1)]);
}
