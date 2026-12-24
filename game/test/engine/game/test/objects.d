/// Things that one uses. The cast is WoW's: 1 s, 60 steps, and a blow or a step ends it.
module engine.game.test.objects;

import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.events : CastFailure;
import engine.game.movement : Move;
import engine.game.objects;
import engine.game.step;
import engine.game.talks;
import engine.game.test.support;
import engine.game.unit;
import engine.game.world : World;
import std.conv : text;

private enum board = ObjectId(1), box = ObjectId(2), latch = ObjectId(3);

/// A box at 3, 0 that is used up for 2 s, a latch at 0, 5 that stays used, and a board at 0, -5.5
private ObjectsPlan things() @safe
{
    ObjectDef one(ObjectId id, string opens, uint backMs)
    {
        ObjectDef def = {id: id, name: "it", restThing: "it", backMs: backMs};
        if (opens.length)
            def.spell = spell(opens);
        return def;
    }
    ObjectsPlan plan = {all: [ObjectPlan(one(board, null, 0), Body(Vec3(0, -5.5f, 0))), ObjectPlan(one(box, "opening_cast", 2000), Body(Vec3(3, 0, 0))),
        ObjectPlan(one(latch, null, 0), Body(Vec3(0, 5, 0)))]};
    plan.talks.talks = [TalkDef(TalkId(1), typeof(TalkDef.person).init, 1, null, board)];
    return plan;
}

private struct Place
{
    World world;
    Objects objects;
    ObjectId[] used;

@safe:

    /// The steps until something is used, or 0 if nothing is within so many.
    int go(int steps, scope Command[] delegate(int step) @safe also = null)
    {
        foreach (i; 1 .. steps + 1)
        {
            Command[] commands = also ? also(i) : null;
            objects.command(world, commands);
            step(world, commands);
            used = objects.after(world);
            if (used.length)
                return i;
        }
        return 0;
    }

    bool isUsed(ObjectId id)
    {
        bool found;
        objects.each((ref plan, isIt, closed) { found |= plan.def.id == id && isIt; });
        return found;
    }
}

@safe unittest // it begins in the first step and ends 60 later. After 2 s, 120 steps, it is at rest again. What has no spell is used at once, and stays so
{
    auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
    place.objects.use(place.world, first, box);
    const took = place.go(100);
    assert(took == 61 && place.used == [box] && place.isUsed(box) && !place.world.unit(first).lent, text(took));
    place.objects.use(place.world, second, box);        // nothing left to do
    assert(!place.go(119) && place.isUsed(box));
    place.go(1);
    assert(!place.isUsed(box));

    place.objects.use(place.world, first, latch);
    assert(place.go(1) == 1 && place.used == [latch]);
    assert(!place.go(1000) && place.isUsed(latch));
}

@safe unittest // a blow in the last step but one ends it, and so does a step to the side. Nobody has the spell by themselves
{
    foreach (moves; [false, true])
    {
        auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
        place.objects.use(place.world, second, box);
        const took = place.go(200, i => i != 59 ? null : moves ? [Command(second, typeof(Command.action)(Move(Vec3(0, 1, 0), 0)))] : [use(first, "fire_blast", second)]);
        assert(!took && !place.isUsed(box) && !place.world.unit(second).isCasting, text(moves));
    }
    auto world = duel(withoutLuck(), mage, rogue, 4);
    step(world, [use(first, "opening_cast", first)]);
    assert(!world.unit(first).isCasting);
}

@safe unittest // pressed in the last 0.4 s of another cast it waits for its end, and takes its own 60 steps from there. When somebody else is faster, that cast goes on
{
    foreach (faster; [false, true])
    {
        auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
        step(place.world, [use(first, "frostbolt", second)]);
        const ends = place.world.unit(first).cast_.ends;
        while (ends - place.world.now > Ticks(20))
        {
            if (faster && ends - place.world.now == Ticks(70))
                place.objects.use(place.world, second, box);
            place.go(1);
        }
        assert(place.objects.use(place.world, first, box) == CastFailure.none);
        const took = place.go(200);
        assert(place.used == [box] && (faster ? took >= 9 && took <= 12 : took >= 60 + 18 && took <= 60 + 22), text(faster, " ", took));
        if (!faster)
            continue;
        place.go(1);
        assert(!place.world.unit(first).queued.spell && place.world.unit(first).cast_.ends == ends);
        place.go(30);
        assert(!place.world.unit(first).isCasting);
    }
}

@safe unittest // whoever presses twice opens it once. While they are at the first thing they cannot begin with another, and are told so, as is whoever cannot reach
{
    auto plan = things();
    ObjectPlan other = plan.all[1];
    const lid = ObjectId(4);
    other.def.id = lid;
    plan.all ~= other;
    auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(plan));
    assert(place.objects.use(place.world, first, box) == CastFailure.none);
    place.go(50);
    assert(place.objects.use(place.world, first, box) == CastFailure.none && place.objects.use(place.world, first, lid) == CastFailure.casting);
    assert(place.go(100) == 11 && place.used == [box] && !place.go(100) && !place.world.unit(first).isCasting && !place.isUsed(lid));

    place.objects.close(id => id == lid);
    assert(place.objects.use(place.world, first, lid) == CastFailure.badTarget);
    place.objects.close(id => false);
    assert(place.objects.use(place.world, first, lid) == CastFailure.none);
    place.go(30);
    place.objects.close(id => id == lid);
    assert(!place.go(100) && !place.world.unit(first).isCasting);
    place.objects.close(id => false);
    place.world.unit(first).body_.position.x = -10;
    assert(place.objects.use(place.world, first, lid) == CastFailure.outOfRange);
    place.world.unit(first).alive = false;
    assert(place.objects.use(place.world, first, lid) == CastFailure.dead);
}

@safe unittest // of two who begin in the same step one has done it, and the other stops. Whoever begins later comes too late
{
    auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
    place.objects.use(place.world, first, box);
    place.go(30);
    place.objects.use(place.world, second, box);
    assert(place.go(100) == 31 && place.used == [box]);
    place.go(1);
    assert(!place.world.unit(second).isCasting && !place.go(118));

    place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
    place.objects.use(place.world, first, box);
    place.objects.use(place.world, second, box);
    assert(place.go(100) == 61 && place.used == [box] && !place.go(60));
}

@safe unittest // 5.56 yards: the board at 5.5 can be read, and from 0.1 further not. The dead reach nothing. It says something, and has no mission
{
    auto world = duel(withoutLuck(), mage, rogue, 4);
    auto objects = Objects(things());
    assert(objects.isOpen(world, first, board) && objects.read(board, TalkFacts(0)) == TalkId(1) && !objects.read(box, TalkFacts(0)));
    world.unit(first).body_.position.y = 0.1f;
    assert(!objects.isOpen(world, first, board));
    world.unit(first).body_.position.y = 0;
    world.unit(first).alive = false;
    assert(!objects.isOpen(world, first, board));

    assert(!things().problem);
    auto wrong = things();
    wrong.talks.talks ~= TalkDef(TalkId(2), typeof(TalkDef.person).init, 1, null, box);
    assert(wrong.problem);
}

@safe unittest // Opening has no global cooldown, as in WoW. Broken off, it leaves the one of another spell as it was: 1.5 s, 90 steps, from the first step
{
    auto place = Place(duel(withoutLuck(), mage, rogue, 4), Objects(things()));
    step(place.world, [use(first, "fire_blast", second)]);
    const ends = place.world.unit(first).globalCooldownEnds;
    assert(ends > place.world.now);
    place.objects.use(place.world, first, box);
    place.go(10);
    assert(place.world.unit(first).isCasting);
    place.go(1, i => [Command(first, typeof(Command.action)(Move(Vec3(0, 1, 0), 0)))]);
    assert(!place.world.unit(first).isCasting && place.world.unit(first).globalCooldownEnds == ends);
}
