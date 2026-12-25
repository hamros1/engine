/// The words of the chat: what can be written after a stroke, how a line of each kind reads, and what the game says to somebody who asked for something.
module engine.client.chat.rows;

import engine.core.table : Key, MaxLength, Numbered, Ref, Table;
import engine.game.defs : ClassId, MapId;
import engine.game.mapdata : MapDef;
import engine.protocol.flags : DuelEnd;
import engine.protocol.social : SocialResult, SpokenKind;
import engine.ui.defs : ColourDef, ColourId;

/// What a word after a stroke does. The first four and party are ways to speak.
enum ChatDoing : ubyte { say, yell, whisper, reply, ask, part, ignore, unignore, report, party, invite, leave, remove, lead, duel, forfeit, home, visit, build }

@Table("chat_commands") struct ChatCommandDef
{
    @Key @Numbered uint id;
    ChatDoing does;
    @MaxLength(16) string[] words;       /// without the stroke, in small letters
}

@Table("chat_kinds") struct ChatKindDef
{
    @Key @Numbered uint id;
    SpokenKind kind;
    @Ref!ColourDef ColourId colour;
    @MaxLength(40) string text;         /// {name} says: {words}
    @MaxLength(40) string writes;       /// before what the player writes, with {name}
}

@Table("social_texts") struct SocialTextDef
{
    @Key @Numbered uint id;
    SocialResult result;
    @MaxLength(120) string text;        /// {name}, and {piece} for something forged
}

@Table("duel_texts") struct DuelTextDef
{
    @Key @Numbered uint id;
    DuelEnd end;
    @MaxLength(120) string text;        /// {winner}, {loser}
}

@Table("map_looks") struct MapLookDef
{
    @Key @Numbered uint id;
    @Ref!MapDef MapId map;
    @MaxLength(40) string title;
}

struct ChatRows
{
    const(ChatCommandDef)[] commands;
    const(ChatKindDef)[] kinds;
    const(SocialTextDef)[] texts;
    const(MapLookDef)[] maps;
    string[ClassId] classes;     /// their titles
    const(DuelTextDef)[] duels;

    ref const(ChatKindDef) of(SpokenKind kind) const return
    {
        foreach (i, ref row; kinds)
            if (row.kind == kind)
                return kinds[i];
        throw new Exception("there is no row in chat_kinds for a kind of line");
    }

    string textOf(SocialResult result, string name, string piece = null) const
    {
        import std.array : replace;

        foreach (ref row; texts)
            if (row.result == result)
                return row.text.replace("{name}", name).replace("{piece}", piece);
        throw new Exception("there is no row in social_texts for an answer");
    }

    string textOf(DuelEnd end, string winner, string loser) const
    {
        import std.array : replace;

        foreach (ref row; duels)
            if (row.end == end)
                return row.text.replace("{winner}", winner).replace("{loser}", loser);
        throw new Exception("there is no row in duel_texts for an end");
    }

    string titleOf(uint map) const
    {
        foreach (ref row; maps)
            if (row.map.value == map)
                return row.title;
        return null;
    }

    /// Whether every kind and every answer has its words.
    void check() const
    {
        import std.traits : EnumMembers;

        foreach (kind; [EnumMembers!SpokenKind])
            of(kind);
        foreach (result; [EnumMembers!SocialResult])
            textOf(result, null);
        foreach (end; [EnumMembers!DuelEnd])
            if (end)
                textOf(end, null, null);
    }
}
