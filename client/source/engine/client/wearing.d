/// What the player asks of the server about their own spirits.
module engine.client.wearing;

import engine.client.online : Online;
import engine.game.defs : TalentId;
import engine.game.spiritdefs : Ground;
import engine.protocol.whole : ChooseWhole;
import std.algorithm : map;
import std.array : array;

/// The spirits and their vow as one, for this ground. The answer is in the client's state.
void wear(Online online, Ground ground, const TalentId[] all)
{
    online.send(ChooseWhole(ground, all.map!(id => uint(id.value)).array));
}
