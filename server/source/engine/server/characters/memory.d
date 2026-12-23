/// Records that are gone when the server stops. They can be given to a second Characters, as a database is to a second start.
module engine.server.characters.memory;

import engine.game.defs : ClassId;
import engine.server.characters.records;
import std.algorithm : find;
import std.conv : text;
import std.uni : toLower;

final class Memory : Records
{
    private uint runs;
    private ulong lastCharacter;
    private ulong[string] names;            /// accounts, by the name in small letters
    private Character[ulong] characters;    /// by account
    private static struct Receipt
    {
        RunArea area;
        ulong account;
    }

    private bool[Receipt] receipts;
    private Answer[] fresh, due;            /// asked since the last taking began, and before it
    private bool taking;

    /// A character without asking for it. For tests also with the name of another one.
    void add(ulong account, string name, ClassId class_ = ClassId.init)
    in (account)
    {
        characters[account] = Character(name, class_, 0, ++lastCharacter);
        names.require(name.toLower, account);
    }

    void ask(const Request request)
    {
        Answer answer = {request: request};
        final switch (request.kind)
        {
        case Request.Kind.run:
            answer.run = ++runs;
            break;
        case Request.Kind.look:
            answer.character = characters.get(request.account, Character.init);
            break;
        case Request.Kind.create:
            const key = request.name.toLower, owner = names.get(key, 0);
            if (request.account in characters)
                answer.made = owner == request.account ? Made.done : Made.hasOne;
            else if (owner)
                answer.made = Made.nameTaken;
            else
                add(request.account, request.name, request.class_);
            answer.character = characters.get(request.account, Character.init);
            break;
        case Request.Kind.play:
            if (auto character = request.account in characters)
                character.class_ = request.class_;
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.swear:
            if (auto character = request.account in characters)
                character.vow = request.vow;
            else
                answer.fault = text("account ", request.account, " has no character");
            break;
        case Request.Kind.matchEnded:
            const stranger = request.end.parts.find!(part => part.account !in characters);
            if (stranger.length)
            {
                answer.fault = text("account ", stranger[0].account, " has no character");
                break;
            }
            answer.result = Result.already;
            foreach (ref part; request.end.parts)
            {
                auto character = part.account in characters;
                const receipt = Receipt(request.end.area, part.account);
                if (receipt !in receipts)
                {
                    receipts[receipt] = true;
                    character.played++;
                    answer.result = Result.done;
                }
                answer.played ~= character.played;
            }
            break;
        }
        fresh ~= answer;
    }

    bool next(out Answer answer)
    {
        if (!taking)
        {
            taking = true;
            due = fresh;
            fresh = null;
        }
        if (!due.length)
            return taking = false;
        answer = due[0];
        due = due[1 .. $];
        return true;
    }
}
