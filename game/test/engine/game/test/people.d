/// People who walk by themselves and are spoken to. A walk is 2.5 yards a second, a twenty-fourth of a yard in each step.
module engine.game.test.people;

import engine.core.math : length, Vec3;
import engine.game.defs : MapId;
import engine.game.looks : LookId;
import engine.game.people;
import engine.game.step;
import engine.game.talks;
import engine.game.test.support;
import engine.game.unit;
import std.conv : text;
import std.math : abs, PI;

@safe unittest // From 0 to 10 at a walk: within 0.3 yards of it after 9.7 / 2.5 * 60 = 232.8 steps. A rest of 1 s, and back
{
    auto world = duel(withoutLuck(), mage, rogue, 50);
    const who = first;
    world.unit(who).body_.position = Vec3(0, 0, 0);
    auto stroll = Stroll([Body(Vec3(10, 0, 0), 2), Body(Vec3(0, 0, 0), 1)], 1000, 3000);
    void go(int steps)
    {
        foreach (_; 0 .. steps)
            step(world, [Command(who, typeof(Command.action)(stroll.next(world, world.unit(who))))]);
    }
    auto body_ = &world.unit(who).body_;
    go(24);
    assert(abs(body_.position.x - 1) < 1e-3 && abs(body_.facing) < 1e-6);
    go(208);
    assert(body_.position.x < 9.7f && body_.facing == 0, text(body_.position.x));
    go(2);
    const stands = body_.position.x;
    assert(stands >= 9.7f && stands < 9.75f && body_.facing == 2, text(stands));
    go(58);
    assert(body_.position.x == stands);
    go(26);
    assert(abs(stands - body_.position.x - 1) < 0.1 && abs(abs(body_.facing) - PI) < 1e-5);

    // Somebody speaks: it stands for 3 s, 180 steps, and looks at them wherever they go. They stand 30 yards to the north
    const before = body_.position.x;
    world.unit(second).body_.position = Vec3(before, 30, 0);
    stroll.hear(world, second);
    go(180);
    assert(body_.position.x == before && abs(body_.facing - PI / 2) < 1e-5);
    go(24);
    assert(abs(before - body_.position.x - 1) < 0.05);
}

@safe unittest // A way that is blocked is given up after twice its time and 5 s, and the next one taken. From -7 to 10 are 17 yards, 6.8 s: 18.6 s
{
    auto world = duel(withoutLuck(), mage, rogue, 50);
    auto stroll = Stroll([Body(Vec3(10, 0, 0), 0), Body(Vec3(0, 20, 0), 0)], 0, 0);
    auto unit = &world.unit(first);
    foreach (i; 0 .. 1120)
    {
        unit.body_.position = Vec3(-7, 0, 0);
        const move = stroll.next(world, *unit);
        assert(move.walks && (move.direction.y == 0) == (i <= 1116 - 1), text(i));
        step(world, [Command(first, typeof(Command.action)(move))]);
    }
}

@safe unittest // Spoken to twice on the way, 1 s apart, for 12 s each: 10 yards would be given up after 13 s, but it goes on where it wanted to
{
    auto world = duel(withoutLuck(), mage, rogue, 50);
    world.unit(first).body_.position = Vec3(0, 0, 0);
    auto stroll = Stroll([Body(Vec3(10, 0, 0), 0), Body(Vec3(0, 20, 0), 0)], 60_000, 12_000);
    void go(int steps)
    {
        foreach (_; 0 .. steps)
            step(world, [Command(first, typeof(Command.action)(stroll.next(world, world.unit(first))))]);
    }
    go(120);
    stroll.hear(world, second);
    go(60);
    stroll.hear(world, second);
    go(720 + 120);
    const at = world.unit(first).body_.position;        // 4 s at a walk
    assert(abs(at.x - 10) < 0.35 && abs(at.y) < 1e-3, text(at));
}

@safe unittest // Spoken to every second she stands for 30 s in all, 1800 steps, then walks for 10 s whoever speaks, and then can be held again
{
    auto world = duel(withoutLuck(), mage, rogue, 50);
    world.unit(first).body_.position = Vec3(0, 0, 0);
    auto stroll = Stroll([Body(Vec3(100, 0, 0), 0), Body(Vec3(0, 0, 0), 0)], 0, 12_000);
    float go(int steps)
    {
        foreach (i; 0 .. steps)
        {
            if (i % 60 == 0)
                stroll.hear(world, second);
            step(world, [Command(first, typeof(Command.action)(stroll.next(world, world.unit(first))))]);
        }
        return world.unit(first).body_.position.x;
    }
    assert(go(1800) == 0);
    assert(abs(go(600) - 25) < 0.1, text(world.unit(first).body_.position.x));       // 10 s at 2.5 yards a second
    const at = world.unit(first).body_.position.x;
    assert(go(600) == at);
}

@safe unittest // Whoever stands in one place goes back to it when somebody has moved them
{
    auto world = duel(withoutLuck(), mage, rogue, 50);
    auto stroll = Stroll([Body(Vec3(0, 0, 0), 1)], 0, 0);
    world.unit(first).body_.position = Vec3(0, -5, 0);
    foreach (_; 0 .. 120)               // 4.7 yards are 112.8 steps
        step(world, [Command(first, typeof(Command.action)(stroll.next(world, world.unit(first))))]);
    assert(length(world.unit(first).body_.position) <= 0.3f && world.unit(first).body_.facing == 1);
}

@safe unittest // The reach of one body and 4 yards, 5.5, and nobody speaks with the dead
{
    auto world = duel(withoutLuck(), mage, rogue, 5.4);
    assert(mayTalk(world, world.unit(first), world.unit(second)));
    world.unit(second).body_.position = world.unit(first).body_.position + Vec3(5.6, 0, 0);
    assert(!mayTalk(world, world.unit(first), world.unit(second)));
    world.unit(second).body_.position = world.unit(first).body_.position;
    world.unit(second).alive = false;
    assert(!mayTalk(world, world.unit(first), world.unit(second)));
}

private enum errand = MissionId(1), another = MissionId(2);

/// A person who greets, and has work behind two answers: one for whoever never did it, one for the others.
private TalkRows rows() @safe
{
    TalkRows all;
    all.conditions = [ConditionDef(ConditionId(1), ConditionTest.played, MissionId.init, 1, true), ConditionDef(ConditionId(2), ConditionTest.missionDone, errand, 1, true),
        ConditionDef(ConditionId(3), ConditionTest.missionDone, errand), ConditionDef(ConditionId(4), ConditionTest.missionTaken, errand),
        ConditionDef(ConditionId(5), ConditionTest.partySize, MissionId.init, 2)];
    all.talks = [TalkDef(TalkId(1), PersonId(1), 3), TalkDef(TalkId(2), PersonId(1), 2, [ConditionId(1)]), TalkDef(TalkId(3), PersonId(1), 1, [ConditionId(4)]),
        TalkDef(TalkId(4), PersonId(1)), TalkDef(TalkId(5), PersonId(1)), TalkDef(TalkId(6), PersonId(2), 1, [ConditionId(1), ConditionId(5)])];
    all.options = [TalkOptionDef(TalkOptionId(1), [TalkId(4), TalkId(5)], 2, null, OptionDoes.close),
        TalkOptionDef(TalkOptionId(2), [TalkId(4), TalkId(5)], 1, null, OptionDoes.take, TalkId(3), errand),
        TalkOptionDef(TalkOptionId(3), [TalkId(1), TalkId(2)], 1, [ConditionId(2)], OptionDoes.say, TalkId(4)),
        TalkOptionDef(TalkOptionId(4), [TalkId(1), TalkId(2)], 1, [ConditionId(3)], OptionDoes.say, TalkId(5))];
    all.missions = [MissionDef(errand, 3), MissionDef(another, 3)];
    return all;
}

@safe unittest // the lowest order that fits, whichever row comes first. Without an order nobody says it unasked, and all conditions must hold
{
    const all = rows;
    assert(!all.problem, all.problem);
    uint said(uint person, TalkFacts facts) { return all.greeting(PersonId(person), facts).id.value; }
    assert(said(1, TalkFacts(0)) == 2 && said(1, TalkFacts(1)) == 1 && said(1, TalkFacts(0, null, [errand])) == 3);
    assert(!said(2, TalkFacts(0)) && said(2, TalkFacts(0, null, null, 2)) == 6 && !said(2, TalkFacts(1, null, null, 2)) && !said(3, TalkFacts(0)));
}

@safe unittest // the answers in their order: another one for whoever has done it, and none that takes a mission for whoever has it already
{
    const all = rows;
    uint[] under(uint talk, TalkFacts facts)
    {
        uint[] ids;
        foreach (answer; all.answers(TalkId(talk), facts))
            ids ~= answer.id.value;
        return ids;
    }
    assert(under(1, TalkFacts(0)) == [3] && under(1, TalkFacts(0, [MissionDone(errand, 2)])) == [4] && under(1, TalkFacts(0, [MissionDone(another, 1)])) == [3]);
    assert(under(4, TalkFacts(0)) == [2, 1] && under(4, TalkFacts(0, null, [errand])) == [1] && !under(3, TalkFacts(0)).length);
}

@safe unittest // a mission after another: nobody can take it before, and then they can. The mark says what the way through the answers leads to
{
    auto all = rows;
    assert(all.markOf(PersonId(1), TalkFacts(0)) == Mark.first && all.markOf(PersonId(1), TalkFacts(3, [MissionDone(errand, 1)])) == Mark.again);
    assert(all.markOf(PersonId(1), TalkFacts(0, null, [errand])) == Mark.none && all.markOf(PersonId(2), TalkFacts(0)) == Mark.none);
    all.missions = [MissionDef(errand, 3, LookId.init, [another]), MissionDef(another, 3)];
    assert(!all.problem && !all.mayTake(errand, TalkFacts(0)) && all.mayTake(errand, TalkFacts(0, [MissionDone(another, 1)])) && !all.mayTake(MissionId(9), TalkFacts(0)));
    assert(all.answers(TalkId(4), TalkFacts(0)).length == 1 && all.markOf(PersonId(1), TalkFacts(0)) == Mark.none);
}

@safe unittest // Something is said once for ever, and then the greeting is another one. Afterwards it is by what they have chosen
{
    import engine.game.defs : TalentId;
    TalkRows all;
    all.conditions = [ConditionDef(ConditionId(1), ConditionTest.heard, MissionId.init, 1, true, TalkId(2)), ConditionDef(id: ConditionId(2), test: ConditionTest.chosen, talent: TalentId(8))];
    all.talks = [TalkDef(TalkId(1), PersonId(1), 1, [ConditionId(1)]), TalkDef(id: TalkId(2), person: PersonId(1), kept: true), TalkDef(TalkId(3), PersonId(1), 2, [ConditionId(2)]),
        TalkDef(TalkId(4), PersonId(1), 3)];
    all.options = [TalkOptionDef(TalkOptionId(1), [TalkId(1)], 1, null, OptionDoes.say, TalkId(2)), TalkOptionDef(TalkOptionId(2), [TalkId(2)], 1, null, OptionDoes.greet),
        TalkOptionDef(TalkOptionId(3), [TalkId(3), TalkId(4)], 1, null, OptionDoes.nature)];
    assert(!all.problem, all.problem);
    TalkFacts facts = {chosen: [TalentId(8)]};
    uint said() { return all.greeting(PersonId(1), facts).id.value; }
    assert(said == 1 && all.onwards(all.options[0], TalkId(1), facts).id == TalkId(2));
    facts.heard = [TalkId(2)];
    assert(said == 3 && all.onwards(all.options[1], TalkId(2), facts).id == TalkId(3));
    facts.chosen = [TalentId(9)];
    assert(said == 4 && all.onwards(all.options[1], TalkId(2), facts).id == TalkId(4) && !all.onwards(all.options[2], TalkId(4), facts).id);
    assert(all.markOf(PersonId(1), facts) == Mark.none);
    void refused(scope void delegate(ref TalkRows) @safe change)
    {
        auto changed = all;
        change(changed);
        assert(changed.problem);
    }
    refused((ref rows) { rows.conditions ~= ConditionDef(id: ConditionId(3), test: ConditionTest.heard); });
    refused((ref rows) { rows.conditions ~= ConditionDef(id: ConditionId(3), test: ConditionTest.heard, talk: TalkId(4)); });     // nobody keeps that one
    refused((ref rows) { rows.conditions ~= ConditionDef(id: ConditionId(3), test: ConditionTest.played, talent: TalentId(8)); });
    refused((ref rows) { rows.talks ~= TalkDef(id: TalkId(5), person: PersonId(1), order: 4, kept: true); });
    refused((ref rows) { rows.options ~= TalkOptionDef(TalkOptionId(4), [TalkId(1)], 1, null, OptionDoes.nature, TalkId(2)); });
}

@safe unittest // rows that cannot work are refused
{
    void refused(scope void delegate(ref TalkRows) @safe change)
    {
        auto all = rows;
        change(all);
        assert(all.problem);
    }
    refused((ref all) { all.conditions = [ConditionDef(ConditionId(1), ConditionTest.played, errand)]; });
    refused((ref all) { all.conditions = [ConditionDef(ConditionId(1), ConditionTest.missionDone)]; });
    refused((ref all) { all.options ~= TalkOptionDef(TalkOptionId(5), [TalkId(1)], 1, null, OptionDoes.take, TalkId(3)); });     // which one?
    refused((ref all) { all.options ~= TalkOptionDef(TalkOptionId(5), [TalkId(1)], 1, null, OptionDoes.say); });
    refused((ref all) { all.options ~= TalkOptionDef(TalkOptionId(5), [TalkId(1)], 1, null, OptionDoes.close, TalkId(2)); });
    refused((ref all) { all.options ~= TalkOptionDef(TalkOptionId(5), null, 1); });
    refused((ref all) { all.options ~= TalkOptionDef(TalkOptionId(5), [TalkId(1)], 1, null, OptionDoes.say, TalkId(6)); });      // somebody else's words
    refused((ref all) { foreach (i; 5 .. 8) all.options ~= TalkOptionDef(TalkOptionId(i), [TalkId(1)], 1); });                    // five under one talk
    refused((ref all) { all.missions = [MissionDef(errand, 3, LookId.init, [another]), MissionDef(another, 3, LookId.init, [errand])]; });
}
