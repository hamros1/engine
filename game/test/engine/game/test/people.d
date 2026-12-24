/// People who walk by themselves and are spoken to. A walk is 2.5 yards a second, a twenty-fourth of a yard in each step.
module engine.game.test.people;

import engine.core.math : length, Vec3;
import engine.game.defs : MapId;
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

@safe unittest // the lowest order that fits, whichever row comes first
{
    const talks = [TalkDef(TalkId(1), PersonId(1), 3), TalkDef(TalkId(2), PersonId(1), 2), TalkDef(TalkId(3), PersonId(1), 1, TalkWhen.newcomer),
        TalkDef(TalkId(4), PersonId(2), 1, TalkWhen.newcomer)];
    TalkId said(uint person, uint played) { return talkFor(talks, PersonId(person), TalkFacts(played)).id; }
    assert(said(1, 0) == TalkId(3) && said(1, 1) == TalkId(2));
    assert(said(2, 0) == TalkId(4) && !said(2, 1) && !said(3, 0));
}

@safe unittest // a mission is offered to who has not done it, and again to who has. Whoever took it or has just said no hears something else
{
    const errand = MissionId(1), another = MissionId(2);
    TalkDef row(uint id, ubyte order, TalkWhen when, MissionId mission = MissionId.init) { return TalkDef(TalkId(id), PersonId(1), order, when, mission); }
    const talks = [row(1, 1, TalkWhen.offer, errand), row(2, 1, TalkWhen.done, errand), row(3, 1, TalkWhen.taken, errand), row(4, 2, TalkWhen.always),
        row(5, 0, TalkWhen.told, errand)];
    uint said(TalkFacts facts, bool declined = false) { return talkFor(talks, PersonId(1), facts, declined).id.value; }
    assert(said(TalkFacts(0)) == 1 && said(TalkFacts(0, [errand])) == 2 && said(TalkFacts(0, [another], [another])) == 1);
    assert(said(TalkFacts(0, null, [errand])) == 3 && said(TalkFacts(0, [errand], [errand])) == 3);
    assert(said(TalkFacts(0), true) == 4 && said(TalkFacts(0, [errand]), true) == 4 && said(TalkFacts(0, null, [errand]), true) == 3);
    assert(isOffer(talks[0]) && isOffer(talks[1]) && !isOffer(talks[2]));
}
