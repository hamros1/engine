/// What the real rows give for Narai's forms.
module engine.apps.server.test.rewards;

import engine.assets.content : Content;
import engine.game.deeds;
import engine.game.defs : ClassId;
import engine.game.talks : MissionId;
import engine.server.honourrows;
import std.algorithm : countUntil, filter, map;
import std.array : array;

unittest // Phases begin at 100 and 50% of his health; in the second form also at 25, in the third at 20 and 5. So a win gives 2, 3 and 4 marks. The pieces and what buys them
{
    const rows = Content.named("../..", "free").load!HonourRows;
    const mission = MissionId(2);
    const narai = rows.people[rows.people.countUntil!(one => one.name == "Narai")].class_;
    assert(percentsOf(rows, narai, 1) == [100, 50] && percentsOf(rows, narai, 2) == [100, 50, 25] && percentsOf(rows, narai, 3) == [100, 50, 20, 5]);
    uint[] pieces(ubyte form, RewardWhen when)
    {
        return rows.rewardsOf(FormKey(mission, form)).filter!(one => one.when == when && one.gives == Gives.item).map!(one => one.what + 0).array;
    }
    assert(pieces(1, RewardWhen.won) == [13] && pieces(2, RewardWhen.won) == [14] && pieces(3, RewardWhen.won) == [15] && pieces(3, RewardWhen.fastest) == [16]);
    assert(rows.wares.length == 2 && rows.wares[0].price == 12 && rows.wares[0].item == 14 && rows.wares[1].price == 24 && rows.wares[1].item == 15);
}
