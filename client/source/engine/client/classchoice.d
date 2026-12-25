/// Whom one fights as, at the top of the window with the talents. Only where the server allows another one now.
module engine.client.classchoice;

import engine.client.looks : Looks;
import engine.game.defs : ClassId;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.uimodel.views : TalentRowView, TalentView;
import std.algorithm : sort;

@safe:

/// What was decided can be decided anew too.
TalentRowView[] withClasses(TalentRowView[] rows, const Looks looks, const Rules rules, const ref Unit own)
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
