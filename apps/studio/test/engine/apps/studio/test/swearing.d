/// A vow from the village to a match and back: the same clicks and messages as two players have, and what is kept of it.
module engine.apps.studio.test.swearing;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.vows : blood, empty_, open_, vowOf;
import engine.apps.studio.test.yard : seekBoth, Yard;
import engine.client.online : Online;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, SpellId, TalentId;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.net : memoryPair;
import std.algorithm : any, find;
import std.conv : text;

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 6;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        /// Who came first to a match is not always who came first to the village.
        ref Unit of(uint class_) => world.units.find!(unit => unit.class_ == ClassId(class_) && !unit.gone)[0];
        const(TalentId)[] mine() => of(3).talents;
        /// What the other sees on me, by what they were told.
        bool sees(SpellId vow)
        {
            const view = pair.connections[1].view.world;
            return view.units.any!(unit => unit.class_ == ClassId(3) && unit.auras.any!(aura => aura.spell == vow));
        }
        uint kept()
        {
            const all = __traits(getMember, pair.matches, "characters").of('A').kept;
            assert(all.length <= 1);
            return all.length ? all[0].value : 0;
        }
        const rules = world.rules;
        TalentId id(SpellId vow) => vowOf(rules, vow);
        pair.run(wait);
        assert(!mine.length && !kept && !pair.windows[0].screen.talents[$ - 1].inMatch);

        // in the village it counts at once, and the next one takes its place
        pair.connections[0].swear(id(open_));
        pair.run(wait);
        assert(mine == [id(open_)] && sees(open_));
        pair.connections[0].swear(id(blood));
        pair.run(wait);
        assert(mine == [id(blood)] && sees(blood) && !sees(open_));

        // a number that is no vow, or nobody's, changes nothing
        pair.connections[0].swear(TalentId(9999));
        pair.run(wait);
        assert(mine == [id(blood)]);

        // it is the character's: whoever logs in again is told of it, and still has it
        pair.reconnect(0);
        pair.run(wait);
        assert(kept == id(blood).value && mine == [id(blood)] && sees(blood));

        // whoever came with one keeps it for the whole match. Another one waits
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && mine == [id(blood)] && sees(blood));
        pair.connections[0].swear(id(empty_));
        pair.run(wait);
        assert(mine == [id(blood)] && of(3).planned == [id(empty_)] && sees(blood) && !sees(empty_));

        // back in the village it is there, though nobody has sworn it again
        of(4).health = 0;
        of(4).alive = false;
        for (uint i; pair.matches.count && i < 60; i++)
            pair.run(60);
        pair.run(60);
        assert(pair.matches.count == 0 && pair.windows[0].screen.seek.there);
        assert(mine == [id(empty_)] && !of(3).planned.length && sees(empty_) && !sees(blood), text(mine));

        // at the choice of the character there is no unit to hear it, but the row says it, and whoever goes in has it
        if (slow)
            continue;
        pair.connections[0].close();
        auto line = memoryPair();
        pair.gate.connected(line.server);
        auto chooser = new Online(line.client, [cast(ubyte) 'A'], rules, _ => CollisionMap.init);
        void choose()
        {
            foreach (_; 0 .. 6)
            {
                pair.run(1);
                chooser.attend();
            }
        }
        choose();
        assert(chooser.client.characters.length == 1 && chooser.client.characters[0].vow == id(empty_).value && !chooser.hasArea);
        chooser.swear(id(open_));
        choose();
        assert(chooser.client.characters[0].vow == id(open_).value && kept == id(open_).value);
        pair.reconnect(0);
        pair.run(wait);
        assert(mine == [id(open_)] && sees(open_));
    }
}
