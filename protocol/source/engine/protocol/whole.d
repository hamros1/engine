/// A whole choice of spirits and the vow that pays for them, for the spec that one plays. docs/PLANS.md, section 54.
module engine.protocol.whole;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

enum ubyte mostParts = 16;

/// Everything at once, so that it is taken or refused as one. An empty one takes the choice away. Ground: see engine.game.spiritdefs.
@ToServer(Opcode.chooseWhole) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct ChooseWhole
{
    ubyte ground;
    @MaxLength(mostParts) uint[] talents;
}

/// What is kept for the player's own spec: on the way into the world if there is something, and as the answer to each choice. Nobody else is told.
@ToClient(Opcode.wholeKept) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct WholeKept
{
    ubyte failure;                          /// why the last one was refused, see SetFailure, or 0
    @MaxLength(mostParts) uint[] matches;
    @MaxLength(mostParts) uint[] missions;
}
