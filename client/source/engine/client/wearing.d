/// What the player asks of the server about their own spirits.
module engine.client.wearing;

import engine.client.naturepage : choosing, hexagonOf, standOf;
import engine.client.online : Online;
import engine.game.defs : TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : isPart, openIn, sworn;
import engine.game.talents : isVow;
import engine.game.world : World;
import engine.protocol.whole : ChooseWhole;
import std.algorithm : any, filter, find, map;
import std.array : array;
import std.traits : EnumMembers;

/// The spirits and their vow as one, for this ground. The answer is in the client's state.
void wear(Online online, Ground ground, const TalentId[] all)
{
    online.send(ChooseWhole(ground, all.map!(id => uint(id.value)).array));
}

/// This one here, and its nature on the other ground too: there is one nature for matches and missions. An ordinary vow counts on both as well. The spirits
/// that are kept there stay, and so does a vow that pays for them.
void wearWith(Online online, const World world, const TalentId[] all)
{
    wearOn(online, world, openIn(world.rules, world.mode).ground, all);
}

/// The same for the ground that one is not on.
void wearElsewhere(Online online, const World world, const TalentId[] all)
{
    wearOn(online, world, openIn(world.rules, world.mode).ground == Ground.matches ? Ground.missions : Ground.matches, all);
}

private void wearOn(Online online, const World world, Ground here, const TalentId[] all)
{
    const rules = world.rules, hexagon = hexagonOf(rules), stand = standOf(hexagon, all);
    foreach (ground; EnumMembers!Ground)
    {
        if (ground == here)
        {
            wear(online, ground, all);
            continue;
        }
        const kept = (ground == Ground.missions ? online.client.whole.missions : online.client.whole.matches).map!(id => TalentId(id)).array;
        if (!kept.length && stand.whole < 0)
            continue;                       // what is chosen by itself counts there, and that is the vow of here
        const vow = all.find!(id => isVow(rules, id) && !isPart(rules, id));
        const other = choosing(rules, hexagon, kept, stand);
        // Whoever gives up their vow gives it up on both.
        const none = !all.any!(id => isVow(rules, id));
        wear(online, ground, vow.length ? sworn(rules, world.unit(online.view.own).class_, other, vow[0])
            : none ? other.filter!(id => !isVow(rules, id) || isPart(rules, id)).array : other);
    }
}
