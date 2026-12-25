/// Who has a seat in a match that goes on without them: how the computer lets go of it, whom the match counts for, a line that is lost, and what others see of it. The first round is fought from step 481.
module engine.server.test.standins;

import engine.core.math : Vec3;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.protocol;
import engine.server.test.house;
import engine.server.test.seats : Field, hold;
import engine.server.test.support;
import std.conv : text;

unittest // Taken back in the middle of a step of the computer: it goes on until the client has loaded, and with the first input the unit does only what that says
{
    auto t = Field(2, 1);
    t.begin;
    auto world = t.world(0);
    const match = t.guests[0].area.matchId, who = world.at(t.guests[0].area.you);
    t.leave(0);
    world.unit(who).body_.position = Vec3(-40, 0, 0);
    world.unit(who).body_.direction = Vec3(1, 0, 0);
    t.guests[0].loads = true;
    t.guests[0].send(TakeSeat(match));
    t.run(0.1);
    assert(t.guests[0].area.matchId == match);
    world.unit(who).body_.direction = Vec3(0, 1, 0);        // the computer thinks better of it at once
    t.run(2);
    const by = world.unit(who).body_.position;
    assert(by.x > -30 && by.y < 1 && by.y > -1, text(by));  // 7 yards a second, to the point
    t.guests[0].loads = false;
    t.guests[0].send(AreaReady(match));
    t.run(0.1);
    t.guests[0].send(MoveInput(1, 0, [Input()]));
    t.run(0.1);
    const there = world.unit(who).body_.position;
    t.run(2);
    assert(world.unit(who).body_.position == there, text(there, world.unit(who).body_.position));
}

unittest // There for 60 of about 69 s, and gone at the end: it counts for her, whether she stands in the village or has no line at all. And whoever had a line for less than half of it has nothing
{
    foreach (isLost; [false, true])
    {
        auto t = Field(2, 1);
        t.begin;
        auto world = t.world(0);
        t.run(60);
        t.leave(0);
        if (isLost)
            t.guests[0].link.close();
        t.run(1);
        t.end(world);
        assert(t.counted == [[1UL, 2]], text(t.counted));
    }
    auto t = Field(2, 1);
    t.begin;                                                // about 9 s
    auto world = t.world(0);
    t.guests[0].link.close();
    t.run(30);
    t.end(world);
    assert(t.counted == [[2UL]], text(t.counted));
}

unittest // A line that is lost: for 60 s nothing happens, then it is as if they had left, and the seat waits for them
{
    auto t = Field(2, 1);
    t.begin;
    auto world = t.world(0);
    const match = t.guests[0].area.matchId, number = t.guests[0].area.you;
    t.guests[0].link.close();
    t.run(59);
    assert(t.guests[1].units[number].name == "Anna");
    t.run(2);
    assert(t.guests[1].units[number].name == "Computer" && t.guests[1].got(Opcode.removeUnit) == 0);
    t.guests[0] = t.house.login(1);
    t.run(0.3);
    assert(!t.guests[0].area.mode && t.guests[0].seat == SeatNews(SeatState.kept, match), text(t.guests[0].seat));
    t.guests[0].send(TakeSeat(match));
    t.run(0.2);
    assert(t.guests[0].area.matchId == match && t.guests[0].area.you == number && t.guests[1].units[number].name == "Anna");
}

unittest // One has left and the line of the other is lost: after a minute nobody is there any more, and the match is over and counts for nobody
{
    auto t = Field(2, 1);
    t.begin;
    t.leave(0);
    t.guests[1].link.close();
    t.run(59);
    assert(t.house.matches.count == 1);
    t.run(2);
    assert(!t.house.matches.count && t.guests[0].seat == SeatNews.init);
    t.run(1);
    assert(!t.counted.length);
}

unittest // The leader of a party looks for a match and thinks better of it: the seat of the other is still there. When one really begins, it is given up
{
    auto t = Field(3, 1);
    t.guests[0].send(SeekMode(hold.value, true));
    t.guests[1].send(SeekMode(hold.value, true));
    t.run(9);
    const match = t.guests[0].area.matchId;
    assert(t.guests[0].area.mode == hold.value && t.guests[1].area.matchId == match);
    t.leave(0);
    t.guests[2].send(PartyWish(PartyAct.invite, "Anna"));
    t.run(0.1);
    t.guests[0].send(AnswerQuestion(t.guests[0].questions[0].number, true));
    t.run(0.1);
    t.guests[2].send(SeekMatch(true));
    t.run(0.1);
    t.guests[2].send(SeekMatch(false));
    t.run(0.1);
    assert(!t.guests[0].seeks.on && t.guests[0].seat == SeatNews(SeatState.kept, match), text(t.guests[0].seat));
    t.guests[0].send(PartyWish(PartyAct.leave));
    t.run(0.1);
    t.guests[0].send(SeekMode(hold.value, true));
    t.guests[2].send(SeekMode(hold.value, true));
    t.run(1);
    const next = t.guests[0].area.matchId;
    assert(t.guests[0].area.mode == hold.value && next != match && t.guests[2].area.matchId == next);
    t.leave(0);
    assert(t.guests[0].seat == SeatNews(SeatState.kept, next), text(t.guests[0].seat));
}

unittest // Nobody else plays: the question says that the match ends, and it does. When the other one goes while it is open, it is asked anew and truly
{
    auto t = Field(2, 1);
    t.begin;
    t.ask(1);
    t.run(0.05);
    const first = t.guests[1].questions[0];
    assert(first.kind == QuestionKind.leaveMatch && first.seconds == 60);
    t.run(10);
    t.leave(0);
    assert(t.guests[1].questions.length == 1 && t.guests[1].questions[0].kind == QuestionKind.endMatch, text(t.guests[1].questions));
    assert(t.guests[1].questions[0].number != first.number && t.guests[1].questions[0].seconds <= 50 && t.guests[1].questions[0].seconds >= 49);
    t.guests[1].send(AnswerQuestion(t.guests[1].questions[0].number, true));
    t.run(0.1);
    assert(!t.guests[1].area.mode && !t.house.matches.count && !t.counted.length);
}

unittest // A second line while the question is open: the first one's is gone, and it can be asked at once
{
    auto t = Field(2, 1);
    t.begin;
    t.ask(0);
    t.run(0.1);
    assert(t.guests[0].questions.length == 1);
    t.guests[0] = t.house.login(1);
    t.run(1);
    assert(t.guests[0].area.mode == hold.value);
    t.leave(0);
}

unittest // Out, back, dead, another class and alive again: for whoever looks on it is the same unit all the time
{
    auto t = Field(2, 1);
    t.begin;
    auto world = t.world(0);
    const number = t.guests[0].area.you, match = t.guests[0].area.matchId;
    const who = world.at(number);
    const spawns = t.guests[1].got(Opcode.spawnUnit);
    t.leave(0);
    t.guests[0].send(TakeSeat(match));
    t.run(0.2);
    assert(t.guests[1].units[number].name == "Anna" && t.guests[1].got(Opcode.renamed) == 2 && t.guests[1].got(Opcode.spawnUnit) == spawns);
    Hit hit = {source: who, target: who, schools: Schools(School.fire), amount: 1e8};
    apply(world, hit);
    t.run(0.1);
    t.guests[0].send(ChooseClass(rogue.value));
    t.run(11);
    assert(world.unit(who).alive && t.guests[1].units[number].definition == rogue.value && t.guests[1].units[number].health);
    assert(t.guests[1].got(Opcode.removeUnit) == 0 && t.guests[1].got(Opcode.spawnUnit) == spawns + 1);
}
