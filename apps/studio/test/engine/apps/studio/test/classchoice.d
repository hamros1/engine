/// Whom one can be instead, at the top of the window with the talents.
module engine.apps.studio.test.classchoice;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.classchoice : withClasses;
import engine.game.defs : ClassId, Tables;
import engine.game.rules : Rules;
import engine.game.unit : Unit;
import engine.uimodel.views : TalentRowView, TalentView;
import std.algorithm : all, filter, isSorted, map;
import std.array : array;

unittest // our own ten by title, each with a picture, and in the other set WoW's two. Who one is and who one will be are marked, and what was decided can be chosen again
{
    foreach (set, count; ["free": 10, "wow": 2])
    {
        const content = Content.named("../..", set);
        const looks = looksOf(content.load!LookTables), rules = new Rules(content.load!Tables);
        Unit own;
        own.class_ = ClassId(set == "free" ? 5 : 1);
        own.nextClass = ClassId(set == "free" ? 7 : 2);
        const rows = withClasses([TalentRowView([TalentView(7, 70, "Swift", "", true)])], looks, rules, own);
        assert(rows.length == 2 && rows[0].isClass && rows[1].again && !rows[1].isClass);
        const cards = rows[0].options;
        assert(cards.length == count && cards.map!(one => one.title).isSorted && cards.all!(one => one.picture.length && !one.talent));
        assert(cards.filter!(one => one.chosen).map!(one => one.class_).array == [own.class_.value]);
        assert(cards.filter!(one => one.planned).map!(one => one.class_).array == [own.nextClass.value]);
    }
}
