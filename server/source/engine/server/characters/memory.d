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
    private ulong lastAccount, lastCharacter;
    private ulong[string] accounts;         /// by name in small letters
    private Character[ulong] characters;    /// by account
    private static struct Receipt
    {
        RunArea area;
        ulong account;
    }

    private bool[Receipt] receipts;
    private Answer[] fresh, due;            /// asked since the last taking began, and before it
    private bool taking;

    /// Somebody whose account has this number already. Nothing changes if there is one.
    void add(ulong account, string name)
    in (account)
    {
        if (account in characters)
            return;
        characters[account] = Character(name, ClassId.init, 0, ++lastCharacter);
        if (lastAccount < account)
            lastAccount = account;
    }

    void ask(const Request request)
    {
        Answer answer = {request: request};
        final switch (request.kind)
        {
        case Request.Kind.run:
            answer.run = ++runs;
            break;
        case Request.Kind.account:
            const key = request.name.toLower;
            if (key !in accounts)
            {
                accounts[key] = lastAccount + 1;
                add(lastAccount + 1, request.name);
            }
            answer.account = accounts[key];
            break;
        case Request.Kind.character:
            auto character = request.account in characters;
            if (!character)
            {
                answer.fault = text("there is no account ", request.account);
                break;
            }
            character.class_ = request.class_;
            answer.account = request.account;
            answer.character = *character;
            break;
        case Request.Kind.matchEnded:
            const stranger = request.end.parts.find!(part => part.account !in characters);
            if (stranger.length)
            {
                answer.fault = text("there is no account ", stranger[0].account);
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
