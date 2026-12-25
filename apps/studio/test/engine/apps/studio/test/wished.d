/// The talents for the rows of a match belong to the character: chosen in the village, they are there after a new start of the game, and a match begins with them. Over the wire.
module engine.apps.studio.test.wished;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : seekBoth, Yard;
import engine.game.defs : ChoiceMoment, ClassId, TalentId;
import engine.game.unit : Unit;
import engine.game.world : World;
import engine.protocol : ChooseTalent;
import std.algorithm : all, canFind, find;
import std.conv : text;

unittest
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 6;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit mine() => world.units.find!(unit => unit.class_ == ClassId(3) && !unit.gone)[0];
        const(TalentId)[] kept() => pair.characters.of('A').kept;
        pair.run(wait);
        const rules = world.rules;
        TalentId[] first, second;                               // of each row of a match, for the class that they play
        foreach (ref row; rules.tables.talentRows)
        {
            const(TalentId)[] options;
            foreach (ref talent; rules.tables.talents)
                if (talent.row == row.id && talent.class_ == ClassId(3) && row.moment != ChoiceMoment.inCalm)
                    options ~= talent.id;
            if (options.length)
            {
                first ~= options[0];
                second ~= options[1];
            }
        }
        assert(first.length == 3);
        foreach (id; first ~ second[0] ~ TalentId(9999))        // the first row twice: the last wish counts. And a number that is nobody's
            pair.connections[0].send(ChooseTalent(id.value));
        pair.run(wait);
        const wishes = second[0] ~ first[1 .. $];
        assert(kept.length == 3 && wishes.all!(id => kept.canFind(id)), text(kept));
        assert(mine.planned.length == 3 && !mine.talents.length);

        // the program starts again and knows nothing. In the village they are told, and in the match the server brings them: the row that opens at once, and two that wait
        pair.reconnect(0);
        pair.run(wait);
        const own = &pair.connections[0].client.world.units[pair.connections[0].client.world.area.you];
        assert(own.planned.length == 3 && wishes.all!(id => own.planned.canFind(id.value)), text(own.planned));
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && mine.talents == [second[0]] && mine.planned.length == 2 && wishes[1 .. $].all!(id => mine.planned.canFind(id)), text(mine.talents, mine.planned, wishes));
        // Of another class, or in force already: it is a wish for the next match all the same, and nothing changes in this one
        pair.connections[0].send(ChooseTalent(first[0].value));
        pair.run(wait);
        assert(mine.talents == [second[0]] && kept.canFind(first[0]) && !kept.canFind(second[0]), text(mine.talents, kept));
    }
}
