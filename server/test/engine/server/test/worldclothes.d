/// Clothes in worlds that players build. The looks of the test pieces are 101 to 110, in the order of the rows.
module engine.server.test.worldclothes;

import engine.protocol;
import engine.server.items.bags : ItemRules;
import engine.server.test.support;
import engine.server.test.worldtown;
import std.algorithm : filter;
import std.array : array;
import std.conv : text;

unittest // What one wears comes along, a guest sees it, and one may dress there, for it is as calm as the village. At home everybody sees the new clothes
{
    auto t = Town(3, new const ItemRules(itemRows));
    t.befriend(0, 1);
    uint asked;
    ItemResult wears(size_t who, string name)
    {
        const id = t.guests[who].own.items.filter!(row => row.item == item(name).value).array[0].id;
        t.tell(who, UseItem(++asked, id));
        t.run(0.3);
        assert(t.guests[who].itemAnswers[$ - 1].request == asked);
        return t.guests[who].itemAnswers[$ - 1].result;
    }
    const(uint)[] sees(size_t who, size_t whom) => t.guests[who].looks.get(t.guests[whom].area.you, null);

    assert(wears(0, "test_cloak") == ItemResult.done);
    t.tell(0, VisitWorld());
    t.tell(1, VisitWorld("Anna"));
    t.run(0.3);
    assert(t.isIn(1, "Anna") && sees(1, 0) == [108] && sees(0, 0) == [108] && !sees(0, 1).length, text(t.guests[1].looks));
    assert(wears(1, "test_hood") == ItemResult.done && sees(0, 1) == [101] && sees(1, 1) == [101], text(t.guests[0].looks));
    assert(wears(0, "test_cloak") == ItemResult.done && !sees(1, 0).length);
    t.tell(1, LeaveArea(t.guests[1].area.matchId));
    t.run(0.3);
    assert(sees(2, 1) == [101] && !t.wish(0, PlacePieces(0, [post(1)])), text(t.guests[2].looks));
}
