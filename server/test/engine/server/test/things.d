/// A board with something to read 5 yards from the first and 9 from the second, and a box 4 yards from both that takes 1 s to open.
module engine.server.test.things;

import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.game.defs : MapId, SpellId;
import engine.game.objects;
import engine.game.rules : Rules;
import engine.game.talks;
import engine.game.unit : Body, UnitId;
import engine.protocol;
import engine.server.area : Area, Seat;
import engine.server.test.support;
import std.conv : text;

private ObjectsPlan things()
{
    ObjectDef board = {id: ObjectId(1), map: MapId(3), name: "Board", restThing: "board"};
    ObjectDef box = {id: ObjectId(2), map: MapId(3), name: "Box", restThing: "box", spell: SpellId(spell("opening_cast")), backMs: 3000};
    ObjectsPlan plan = {all: [ObjectPlan(board, Body(Vec3(-5, 0, 0), 0)), ObjectPlan(box, Body(Vec3(2, 3.4f, 0), 0))]};
    plan.talks.talks = [TalkDef(TalkId(1), typeof(TalkDef.person).init, 1, null, ObjectId(1)), TalkDef(TalkId(2), typeof(TalkDef.person).init, 0, null, ObjectId(1))];
    plan.talks.options = [TalkOptionDef(TalkOptionId(1), [TalkId(1)], 1, null, OptionDoes.take, TalkId(2), MissionId(1))];
    plan.talks.missions = [MissionDef(MissionId(1), 3)];
    return plan;
}

private struct Yard
{
    Area area;
    TalkPage[][2] pages;
    ObjectState[][2] states;
    CastAnswer[][2] answers;
    ushort[][2] ops;

    static Yard open()
    {
        const rows = areaRows;
        Yard yard = {area: new Area(rows.kinds[1], new Rules(withoutLuck), flatGround, rows.areas[1].mode, 5, 8,
            [Seat("Erna", mage, 80, 0, Body(Vec3(0, 0, 0), 0)), Seat("Bo", rogue, 80, 0, Body(Vec3(4, 0, 0), 0))], 1)};
        assert(!things.problem, things.problem);
        yard.area.furnish(things);
        yard.area.enter(first);
        yard.area.enter(second);
        yard.go(1);
        return yard;
    }

    void go(int steps)
    {
        foreach (_; 0 .. steps)
        {
            area.advance();
            foreach (i, who; [first, second])
                foreach (message; area.take(who))
                {
                    ops[i] ~= message.op;
                    if (message.op == Opcode.talkPage)
                        pages[i] ~= decode!TalkPage(message.body_);
                    if (message.op == Opcode.castAnswer)
                        answers[i] ~= decode!CastAnswer(message.body_);
                    if (message.op == Opcode.objectState)
                        states[i] ~= decode!ObjectState(message.body_);
                }
        }
    }
}

unittest // whoever comes is told what stands there. The board is read from 5 yards and not from 9, and its answer counts once
{
    auto yard = Yard.open;
    foreach (i; 0 .. 2)
        assert(yard.states[i].length == 1 && yard.states[i][0].all == [ObjectRow(1, false, false, [-5, 0, 0], 0), ObjectRow(2, false, false, [2, 3.4f, 0], 0)], text(yard.states[i]));
    const facts = TalkFacts(0);
    yard.area.receive(first, UseObject(1), facts);
    yard.area.receive(second, UseObject(1), facts);
    yard.area.receive(first, UseObject(9), facts);
    yard.go(1);
    assert(yard.pages[0].length == 1 && yard.pages[0][0].object == 1 && !yard.pages[0][0].unit && yard.pages[0][0].talk == 1 && yard.pages[0][0].options == [1] && !yard.pages[1].length);
    assert(yard.area.marksFor(facts) == [MarkRow(0, 1, MarkKind.first)]);

    assert(!yard.area.chosen(second, ChooseOption(0, 1, 1), facts));
    const answer = yard.area.chosen(first, ChooseOption(0, 1, 1), facts);
    assert(answer && answer.mission == MissionId(1));
    yard.area.goOn(first, ChooseOption(0, 1, 1), answer.next, facts);
    yard.go(1);
    assert(yard.pages[0].length == 2 && yard.pages[0][1].object == 1 && yard.pages[0][1].talk == 2 && !yard.pages[0][1].options.length);
    assert(!yard.area.chosen(first, ChooseOption(0, 1, 1), facts));
}

unittest // 1 s to open: everybody sees the cast and then the box, once each, and 3 s later it is shut again. A blow in between ends it
{
    import std.algorithm : canFind, count;

    auto yard = Yard.open;
    yard.area.receive(first, UseObject(2, 1), TalkFacts(0));
    yard.go(60);
    foreach (i; 0 .. 2)
        assert(yard.ops[i].count(Opcode.castStarted) == 1 && yard.states[i].length == 1, text(i));
    yard.go(1);
    foreach (i; 0 .. 2)
        assert(yard.states[i].length == 2 && yard.states[i][1].all[1].used && !yard.states[i][1].all[0].used, text(i));
    yard.go(179);
    assert(yard.states[0].length == 2);
    yard.go(1);
    assert(yard.states[0].length == 3 && !yard.states[0][2].all[1].used);
    // nobody has the spell without the box, whatever a client says
    yard.area.receive(first, CastSpell(2, spell("opening_cast"), 1, 0));
    yard.go(70);
    assert(yard.states[0].length == 3 && yard.ops[1].count(Opcode.castStarted) == 1);
}

unittest // Every press on it is answered as a cast is: it began, it is under way already, one is too far away, or walks. An old number is none
{
    auto yard = Yard.open;
    CastResult[] results(size_t who)
    {
        CastResult[] all;
        foreach (ref one; yard.answers[who])
            all ~= one.result;
        return all;
    }
    yard.area.receive(first, UseObject(2, 1), TalkFacts(0));
    yard.go(50);
    yard.area.receive(first, UseObject(2, 2), TalkFacts(0));
    yard.area.receive(first, UseObject(2, 2), TalkFacts(0));
    yard.go(100);
    assert(results(0) == [CastResult.done, CastResult.dropped], text(results(0)));
    assert(yard.states[1].length == 2 && yard.states[1][1].all[1].used);
    yard.area.receive(second, UseObject(2, 1), TalkFacts(0));
    yard.go(1);
    assert(results(1) == [CastResult.badTarget], text(results(1)));     // it is open

    // whoever walks reads so, and nothing begins
    yard = Yard.open;
    yard.area.receive(first, MoveInput(1, 0, [Input(Flags!MoveButton(MoveButton.forward), 0)]));
    yard.go(1);
    yard.area.receive(first, MoveInput(2, 0, [Input(Flags!MoveButton(MoveButton.forward), 0)]));
    yard.area.receive(first, UseObject(2, 1), TalkFacts(0));
    yard.go(1);
    assert(results(0) == [CastResult.moving], text(results(0)));
}
