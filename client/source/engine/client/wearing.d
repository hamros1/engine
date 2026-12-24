/// What the player asks of the server about their own spirits.
module engine.client.wearing;

import engine.client.naturepage : choosing, hexagonOf, standOf;
import engine.client.online : Online;
import engine.game.defs : TalentId;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : openIn;
import engine.game.talents : isVow;
import engine.game.world : World;
import engine.protocol.whole : ChooseWhole;
import std.algorithm : filter, map;
import std.array : array;
import std.traits : EnumMembers;

/// The spirits and their vow as one, for this ground. The answer is in the client's state.
void wear(Online online, Ground ground, const TalentId[] all)
{
    online.send(ChooseWhole(ground, all.map!(id => uint(id.value)).array));
}

/// This one here, and its nature on the other ground too: there is one nature for matches and missions. The spirits and the vow that are kept there stay.
void wearWith(Online online, const World world, const TalentId[] all)
{
    const rules = world.rules, hexagon = hexagonOf(rules), stand = standOf(hexagon, all), here = openIn(rules, world.mode).ground;
    foreach (ground; EnumMembers!Ground)
    {
        const kept = (ground == Ground.missions ? online.client.whole.missions : online.client.whole.matches).map!(id => TalentId(id)).array;
        const other = kept.length ? kept : all.filter!(id => isVow(rules, id)).array;
        wear(online, ground, ground == here ? all : choosing(rules, hexagon, other, stand));
    }
}
