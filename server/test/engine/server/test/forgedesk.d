/// Forging on a whole server: near the smith and in calm, for oneself and for a friend who says yes. One stands at 0, the other at 5 yards, and the smith at 2.
/// Coats, mantles and masks are the kinds 17, 18 and 19, their looks in road cloth 115, 118 and 121. Without a mission everybody knows road cloth and nothing else.
module engine.server.test.forgedesk;

import engine.core.math : Vec3;
import engine.game.defs : MapId;
import engine.game.people : PersonDef, PersonId;
import engine.game.talks : TalkDef, TalkId, TalkRows;
import engine.game.unit : Body;
import engine.protocol;
import engine.server.gate : GateRules;
import engine.server.items.bags : ItemRules;
import engine.server.items.forging : ForgeRules;
import engine.server.people : PersonPlan;
import engine.server.test.house;
import engine.server.test.support;
import std.algorithm : canFind, count, filter, map, sort;
import std.array : array;
import std.conv : text;

private enum rain = DesignRow(1, 1, 4, 6, 1, "Night Rain"), face = DesignRow(3, 1, 4, 4, 0, "For Bo");

private struct Smithy
{
    House house;
    Guest erna, bo;
    private uint number = 100;

    static Smithy open(float smith = 2)
    {
        PersonDef person = {id: PersonId(1), map: MapId(3), name: "Smith", class_: mage, level: 80, forges: true};
        PersonPlan[] people = [PersonPlan(person, [Body(Vec3(smith, 0, 0), 0)], TalkRows(null, [TalkDef(id: TalkId(7), person: PersonId(1), order: 1)]))];
        Smithy t;
        t.house = House.open(GateRules.init, true, people, false, null, null, null, null, new const ItemRules(itemRows, new const ForgeRules(forgeRows)));
        t.erna = t.house.login(1);
        t.bo = t.house.login(2);
        t.run(1);
        return t;
    }

    void run(double seconds)
    {
        for (; seconds > 0; seconds -= 1)
        {
            if (seconds >= 1)
                foreach (guest; [&erna, &bo])
                    guest.send(Ping(1, 1));
            house.run(seconds < 1 ? seconds : 1, &erna, &bo);
        }
    }

    ItemResult asks(T)(T message)
    {
        message.request = ++number;
        const before = erna.itemAnswers.length;
        erna.send(message);
        run(0.6);                               // two of these a second are the most
        assert(erna.itemAnswers.length == before + 1 && erna.itemAnswers[$ - 1].request == number, text(erna.itemAnswers));
        return erna.itemAnswers[$ - 1].result;
    }

    SocialNotice[] told()
    {
        auto all = erna.notices;
        erna.notices = null;
        return all;
    }

    ItemResult offers(string name, DesignRow design)
    {
        erna.notices = null;
        return asks(OfferForge(0, name, design));
    }
}

unittest // It is made once, black. Worn for the first time everybody near sees its colours rise, and later only that it is worn
{
    auto t = Smithy.open;
    with (t)
    {
        assert(erna.materials == [ForgeKnown([1])] && bo.materials == [ForgeKnown([1])]);
        const before = erna.own.items.length;
        assert(asks(Forge(0, rain)) == ItemResult.done && erna.own.items.length == before + 1);
        const id = erna.own.forged[0].id;
        assert(erna.own.forged == [ForgedRow(id, rain, "Erna", true)] && erna.own.items.filter!(row => row.id == id).front.item == item("forged_coat").value);
        const who = erna.area.you;
        bo.dressed = null;
        assert(asks(UseItem(0, id)) == ItemResult.done && !erna.own.forged[0].isBlack);
        // 4 + 256 * 6 + 65,536 * 1 + 16,777,216 * 3, and it rises on the body, which is the third place
        assert(bo.dressed.map!(one => UnitLooks(0, one.tupleof[1 .. $])).array == [UnitLooks(0, who, [115], [50_398_724], 3)], text(bo.dressed));
        bo.dressed = null;
        assert(asks(UseItem(0, id)) == ItemResult.done && asks(UseItem(0, id)) == ItemResult.done);
        assert(bo.dressed.length == 2 && !bo.dressed[0].colours.length && bo.dressed[1].colours == [50_398_724] && !bo.dressed[1].rising);
        // whoever comes later sees it at once
        bo = house.login(2);
        run(1);
        assert(bo.units[who].looks == [115] && bo.units[who].colours == [50_398_724]);

        // of gold now, and with another name. It is worn, so everybody sees it
        assert(asks(Remake(0, id, DesignRow(1, 1, 6, 6, 0, "Day"))) == ItemResult.done && erna.own.forged == [ForgedRow(id, DesignRow(1, 1, 6, 6, 0, "Day"), "Erna", false)]);
        assert(bo.dressed[$ - 1].colours == [3 * 16_777_216 + 6 * 256 + 6] && !bo.dressed[$ - 1].rising);
        assert(asks(Melt(0, id)) == ItemResult.done && !erna.own.forged.length && erna.own.items.length == before && !bo.dressed[$ - 1].looks.length);
        assert(asks(Melt(0, id)) == ItemResult.notThere);
    }
}

unittest // What cannot be, and nothing has changed after any of it
{
    auto t = Smithy.open;
    with (t)
    {
        const before = erna.own;
        DesignRow but(string field, T)(T value) { DesignRow other = rain; __traits(getMember, other, field) = value; return other; }
        assert(asks(Forge(0, but!"material"(2u))) == ItemResult.notKnown);         // for The oil cart
        assert(asks(Forge(0, but!"shape"(4u))) == ItemResult.notKnown && asks(Forge(0, but!"cloth"(13u))) == ItemResult.notKnown && asks(Forge(0, but!"sign"(9u))) == ItemResult.notKnown);
        foreach (name; ["", "Ab", "Computer", "The computer", "Rain  Coat", "Raaain"])
            assert(asks(Forge(0, but!"name"(name))) == (name.canFind("omputer") ? ItemResult.takenName : ItemResult.badName), name);
        foreach (name; ["Com puter", "Computers", "Cornputer", "Test Hood"])     // the last is a thing of the game
            assert(asks(Forge(0, but!"name"(name))) == ItemResult.takenName, name);
        assert(erna.own == before);
    }
    auto far = Smithy.open(60);
    assert(far.asks(Forge(0, rain)) == ItemResult.tooFar && far.asks(Melt(0, 1)) == ItemResult.tooFar && far.offers("Bo", face) == ItemResult.tooFar);
}

unittest // For a friend: a no, too early, a yes. It is theirs, and says who made it
{
    auto t = Smithy.open;
    with (t)
    {
        assert(offers("bo", face) == ItemResult.done && !told.length);
        assert(bo.offers == [ForgeOffer(bo.questions[0].number, face)] && bo.questions == [Question(bo.offers[0].question, QuestionKind.forge, "Erna", 60)]);
        assert(offers("Bo", face) == ItemResult.notThere && told == [SocialNotice(SocialResult.forgeBusy, "Bo")]);
        erna.send(AnswerQuestion(bo.questions[0].number, true));        // it is not hers to answer
        run(0.2);
        assert(bo.questions.length == 1 && !bo.own.forged.length);
        bo.send(AnswerQuestion(bo.questions[0].number, false));
        run(0.2);
        assert(told == [SocialNotice(SocialResult.forgeDeclined, "Bo")] && !bo.questions.length);
        assert(offers("Bo", face) == ItemResult.notThere && told == [SocialNotice(SocialResult.saidNo, "Bo")]);
        run(partyRow.askAgainMs / 1000.0);
        assert(offers("Bo", face) == ItemResult.done);
        const question = bo.questions[0].number;
        bo.notices = null;
        bo.send(AnswerQuestion(question, true));
        bo.send(AnswerQuestion(question, true));                        // twice there is one
        foreach (_; 0 .. 60)
        {
            run(1 / 60.0);
            assert(bo.notices.length <= bo.own.forged.length);          // Bo hears of it once, and never before it is theirs
        }
        assert(bo.notices == [SocialNotice(SocialResult.forgedForYou, "Erna")]);
        assert(told == [SocialNotice(SocialResult.forgedFor, "Bo")] && bo.own.forged.length == 1 && bo.own.forged[0].maker == "Erna" && bo.own.forged[0].design == face && !erna.own.forged.length);

        assert(offers("Bo", DesignRow(3, 2, 4, 4, 0, "Of Paper")) == ItemResult.notThere && told == [SocialNotice(SocialResult.lacksMaterial, "Bo")]);
        assert(offers("Nobody", face) == ItemResult.notThere && told[0].result == SocialResult.notPlaying);
        assert(offers("Erna", face) == ItemResult.notThere && told[0].result == SocialResult.forgeYourself);

        // whoever is asked and goes away has not said yes
        assert(offers("Bo", face) == ItemResult.done);
        bo.link.close();
        run(0.3);
        assert(told[0].result == SocialResult.forgeDeclined);
    }
}

unittest // Five fast clicks, and more than that with every one of the four wishes: two are heard, the others are told to wait, and nobody is sent away
{
    auto t = Smithy.open;
    with (t)
    {
        const before = erna.own.forged.length;
        foreach (request; 1 .. 6)
            erna.send(Forge(request, rain));
        run(0.4);
        assert(erna.itemAnswers.dup.sort!((a, b) => a.request < b.request).map!(one => one.result).array == [ItemResult.done, ItemResult.done, ItemResult.tooFast, ItemResult.tooFast, ItemResult.tooFast], text(erna.itemAnswers));
        assert(erna.own.forged.length == before + 2);
        run(2);
        erna.itemAnswers = null;
        erna.send(Remake(1, 0, rain));
        erna.send(Melt(2, 0));
        erna.send(OfferForge(3, "Bo", face));
        erna.send(Forge(4, rain));
        run(0.4);
        assert(erna.itemAnswers.dup.sort!((a, b) => a.request < b.request).map!(one => one.result).array == [ItemResult.notThere, ItemResult.notThere, ItemResult.tooFast, ItemResult.tooFast], text(erna.itemAnswers));
        run(2);
        assert(asks(Melt(0, erna.own.forged[0].id)) == ItemResult.done);
    }
}

unittest // Called away to a match, and it is not there yet: whatever they wish for is answered all the same, and nothing is made
{
    auto t = Smithy.open;
    with (t)
    {
        const before = erna.own, village = erna.area.matchId;
        foreach (guest; [&erna, &bo])
        {
            guest.loads = true;
            guest.send(SeekMatch(true, 1, 1));
        }
        run(1);
        assert(erna.area.matchId != village);
        assert(asks(Forge(0, rain)) == ItemResult.tooFar && asks(Remake(0, 1, rain)) == ItemResult.tooFar && asks(Melt(0, 1)) == ItemResult.tooFar && offers("Bo", face) == ItemResult.tooFar);
        assert(erna.own == before);
    }
}

unittest // The friend says yes and their line breaks in the same moment. Whoever forged hears what came of it, once: it is being saved already, so it is theirs
{
    auto t = Smithy.open;
    with (t)
    {
        assert(offers("Bo", face) == ItemResult.done);
        bo.send(AnswerQuestion(bo.questions[0].number, true));
        house.step();
        bo.link.close();
        run(0.5);
        assert(told == [SocialNotice(SocialResult.forgedFor, "Bo")]);
        bo = house.login(2);
        run(1);
        assert(bo.own.forged.length == 1 && bo.own.forged[0].design == face);
        assert(!bo.notices.canFind!(one => one.result == SocialResult.forgedForYou));    // whoever comes back finds it in the bags
    }
}
