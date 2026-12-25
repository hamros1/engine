/// A whole choice from the village to a match and back, through the real server: kept, refused whole when it is forged, and told to nobody else.
module engine.apps.studio.test.wearing;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : seekBoth, Yard;
import engine.client.wearing : wear;
import engine.game.defs : ClassId, TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : SetFailure;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.protocol.items : SaveSet, WearSet;
import std.algorithm : find, map;
import std.array : array;
import std.conv : text;

private enum standing = 13, open_ = 14, skin = 121, camouflage = 122, circle = 123;

private TalentId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => TalentId(number)).array;
}

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 20;       // no faster than anybody may ask
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit of(uint class_) => world.units.find!(unit => unit.class_ == ClassId(class_) && !unit.gone)[0];
        auto told() => pair.connections[0].client.whole;
        pair.run(wait);
        assert(!of(3).talents.length && !told.matches.length);

        // the village has the ground of the matches
        wear(pair.connections[0], Ground.matches, ids(standing, camouflage));
        pair.run(wait);
        assert(of(3).talents == ids(standing, camouflage) && told.matches == [standing, camouflage] && told.failure == SetFailure.none && !told.missions.length);
        assert(!pair.connections[1].client.whole.matches.length);

        // forged: two borrowed, their own class's, one that nobody has, one twice, 2 + 2 + 2 + 3 + 4 = 13 points of 12, a ground that there is not. Nothing of it counts
        foreach (i, const all; [ids(open_, camouflage, circle), ids(open_, skin), ids(open_, 9999), ids(camouflage, camouflage), ids(open_, 101, 103, 104, 105, 106)])
        {
            wear(pair.connections[0], Ground.matches, all);
            pair.run(wait);
            assert(told.failure == [SetFailure.tooManyBorrowed, SetFailure.ownBorrowed, SetFailure.unknown, SetFailure.twice, SetFailure.tooDear][i], text(i, told));
            assert(of(3).talents == ids(standing, camouflage) && told.matches == [standing, camouflage]);
        }
        wear(pair.connections[0], cast(Ground) 7, ids(open_));
        pair.run(wait);
        assert(told.failure == SetFailure.unknown && of(3).talents == ids(standing, camouflage));

        // for missions it is kept beside the other, and only what one has earned
        wear(pair.connections[0], Ground.missions, ids(open_, camouflage));
        pair.run(wait);
        assert(told.failure == SetFailure.notEarned && !told.missions.length);
        wear(pair.connections[0], Ground.missions, ids(open_));
        pair.run(wait);
        assert(told.failure == SetFailure.none && told.missions == [open_] && told.matches == [standing, camouflage] && of(3).talents == ids(standing, camouflage));

        // an equipment set brings its own, for both grounds. A forged one changes nothing, and one without any leaves them as they are
        void set(uint[] matches, uint[] missions)
        {
            pair.connections[0].send(SaveSet(1, 1, "Mine", 0, matches, missions));
            pair.run(wait);
            pair.connections[0].send(WearSet(2, 1));
            pair.run(wait);
        }
        wear(pair.connections[0], Ground.matches, ids(circle));
        pair.run(wait);
        assert(of(3).talents == ids(circle));
        set([standing, camouflage], [open_]);
        assert(told.failure == SetFailure.none && told.matches == [standing, camouflage] && told.missions == [open_] && of(3).talents == ids(standing, camouflage), text(told));
        set([open_, skin], null);
        assert(told.failure == SetFailure.ownBorrowed && told.matches == [standing, camouflage] && of(3).talents == ids(standing, camouflage), text(told));
        set(null, null);
        assert(told.matches == [standing, camouflage] && told.missions == [open_] && of(3).talents == ids(standing, camouflage));

        // whoever comes back is told, and has it. It goes with them into a match, where another one waits
        pair.reconnect(0);
        pair.run(wait);
        assert(told.matches == [standing, camouflage] && told.missions == [open_] && of(3).talents == ids(standing, camouflage));
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && of(3).talents == ids(standing, camouflage));
        wear(pair.connections[0], Ground.matches, ids(circle));
        pair.run(wait);
        assert(told.matches == [circle] && of(3).talents == ids(standing, camouflage) && of(3).plansWhole);
        of(4).health = 0;
        of(4).alive = false;
        for (uint i; pair.matches.count && i < 60; i++)
            pair.run(60);
        pair.run(60);
        assert(pair.matches.count == 0 && of(3).talents == ids(circle) && !of(3).plansWhole);
    }
}
