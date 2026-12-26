/// A smith says something once and for ever, and greets everybody by what they are. Talk 1 is for whoever has never held the bowl, 2 is the bowl, 3 the water of the
/// one who has the talent 5, and 4 that of the others.
module engine.server.test.hearing;

import engine.core.math : Vec3;
import engine.game.defs : MapId, TalentId;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks;
import engine.game.unit : Body;
import engine.protocol;
import engine.server.characters : Request;
import engine.server.gate : GateRules;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : count, find, map;
import std.array : array;
import std.conv : text;

private TalkRows rows()
{
    TalkRows all;
    const smith = PersonId(1);
    all.conditions = [ConditionDef(ConditionId(1), ConditionTest.heard, MissionId.init, 1, true, TalkId(2)), ConditionDef(id: ConditionId(2), test: ConditionTest.chosen, talent: TalentId(5))];
    all.talks = [TalkDef(TalkId(1), smith, 1, [ConditionId(1)]), TalkDef(id: TalkId(2), person: smith, kept: true), TalkDef(TalkId(3), smith, 2, [ConditionId(2)]), TalkDef(TalkId(4), smith, 3)];
    all.options = [TalkOptionDef(TalkOptionId(1), [TalkId(1)], 1, null, OptionDoes.say, TalkId(2)), TalkOptionDef(TalkOptionId(2), [TalkId(2)], 1, null, OptionDoes.greet),
        TalkOptionDef(TalkOptionId(3), [TalkId(3), TalkId(4)], 1, null, OptionDoes.nature)];
    return all;
}

unittest // The bowl is held once, whoever breaks off before it holds it later, and a new login does not bring it back. An answer that opens a window says nothing more
{
    PersonDef person = {id: PersonId(1), map: MapId(3), name: "Smith", class_: mage, level: 80};
    auto house = House.open(GateRules.init, true, [PersonPlan(person, [Body(Vec3(2, 0, 0), 0)], rows)]);
    auto erna = house.login(1);
    void run()
    {
        erna.send(Ping(1, 1));
        house.run(0.5, &erna);
    }
    uint[] says(T)(T message)
    {
        erna.pages = null;
        erna.send(message);
        run();
        return erna.pages.map!(page => page.talk).array;
    }
    size_t saved() { return house.records.asked.count!(one => one.kind == Request.Kind.heard); }
    foreach (_; 0 .. 2)
        run();
    ushort smith;
    foreach (id, ref unit; erna.units)
        if (unit.name == "Smith")
            smith = id;
    assert(says(Talk(smith)) == [1] && says(Talk(smith)) == [1] && !saved);
    assert(says(ChooseOption(smith, 1, 1)) == [2] && saved == 1);
    assert(says(ChooseOption(smith, 2, 2)) == [4] && says(Talk(smith)) == [4] && says(ChooseOption(smith, 4, 3)) == []);
    assert(says(ChooseOption(smith, 4, 3)) == [] && saved == 1);
    erna.send(Goodbye(GoodbyeReason.leaving));
    house.run(1);
    erna = house.login(1);
    foreach (_; 0 .. 2)
        run();
    foreach (id, ref unit; erna.units)
        if (unit.name == "Smith")
            smith = id;
    assert(says(Talk(smith)) == [4] && saved == 1, text(erna.pages));
}
