/// What is said or shown to one player alone, who can answer it.
module engine.server.speech;

import engine.game.objectdefs : ObjectId;
import engine.game.talks : Mark, TalkFacts, TalkId, TalkOptionDef, TalkRows;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol : ChooseOption, MarkKind, MarkRow, TalkPage;
import engine.server.people : People;
import engine.server.things : Things;
import engine.server.translate : idOf;

/// Whole eights of bytes: ARCHITECTURE.md, section 4.
align(8) package struct Page
{
    UnitId unit;
    ObjectId object;                    /// or it is written on this
    TalkId talk;
}

/// The last page of everybody.
package struct Speech
{
    private Page[UnitId] pages;

@safe:

    void keep(UnitId who, const Page page)
    {
        pages[who] = page;
    }

    /// The answer that they give, or null: the page was not the last one, they stand too far away by now, or it is not open to them any more.
    /// WoW's client sends the numbers of the page and the answer likewise, and the emulators do not ask the conditions again. Ours does. The page is used up.
    const(TalkOptionDef)* chosen(const World world, const ref People people, const ref Things things, UnitId who, const ChooseOption message, const TalkFacts facts)
    {
        const was = pages.get(who, Page.init);
        pages.remove(who);
        if (!was.talk || world.at(message.unit) != was.unit || message.talk != was.talk.value
            || !(was.object ? things.objects.isOpen(world, who, was.object) : people.mayAnswer(world, who, was.unit)))
            return null;
        foreach (answer; rowsOf(people, things, was).answers(was.talk, facts))
            if (answer.id.value == message.option)
                return answer;
        return null;
    }
}

/// With everything that they can answer.
package TalkPage pageOf(const World world, const ref People people, const ref Things things, const Page page, const TalkFacts facts) @safe
{
    uint[] options;
    foreach (answer; rowsOf(people, things, page).answers(page.talk, facts))
        options ~= answer.id.value;
    return TalkPage(cast(uint) world.now.number, page.unit ? idOf(page.unit) : 0, page.object.value, page.talk.value, options);
}

/// Who, or what, has a mission for whoever these facts are about.
package MarkRow[] marksOf(const ref People people, const ref Things things, const TalkFacts facts) @safe
{
    MarkRow[] rows;
    MarkKind kindOf(Mark mark) { return mark == Mark.first ? MarkKind.first : MarkKind.again; }
    people.eachMark(facts, (unit, mark) { rows ~= MarkRow(idOf(unit), 0, kindOf(mark)); });
    things.objects.eachMark(facts, (id, mark) { rows ~= MarkRow(0, id.value, kindOf(mark)); });
    return rows;
}

private TalkRows rowsOf(const ref People people, const ref Things things, const Page page) @safe
{
    return page.object ? things.objects.rows : people.rowsOf(page.unit);
}
