/// Whom an account has, how one is made, and into the world as one of them.
module engine.protocol.characters;

import engine.core.table : MaxLength;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;

enum CharacterResult : ubyte { created = 1, badName = 2, reservedName = 3, nameTaken = 4, hasCharacter = 5, badClass = 6, noCharacter = 7 }

struct CharacterRow
{
    @MaxLength(24) string name;
    uint class_, played;                /// the class that was played last, and matches to their end
    uint vow;                           /// a talent, or 0
}

/// Which ones this account has, after Welcome and whenever that has changed. There is one at the most, as long as that is the rule.
@ToClient(Opcode.characters) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn)
struct Characters
{
    @MaxLength(10) CharacterRow[] all;
}

@ToServer(Opcode.createCharacter) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn) @Rate(2)
struct CreateCharacter
{
    uint request;
    @MaxLength(48) string name;
    uint class_;
}

@ToClient(Opcode.characterAnswer) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn)
struct CharacterAnswer
{
    uint request;
    CharacterResult result;
}

/// Into the world, as this class. It may come before Characters, from somebody who knows already whom they play. EnterArea is the answer, or CharacterAnswer when it cannot be.
@ToServer(Opcode.playCharacter) @OnChannel(Channel.reliable) @AllowedIn(State.loggedIn) @Rate(2)
struct PlayCharacter
{
    uint request, class_;
}
