/// Who is online and where, and what passes between people wherever they are: whispers, friends, ignoring, silence and reports. It knows no places:
/// whoever says something nearby is heard by those whom the area names. Accounts are the only names in here, characters' names only for people.
module engine.server.presence;

import engine.core.bytes : ByteWriter;
import engine.protocol;
import engine.protocol.schema : Channel, Opcode;
import engine.server.characters;
import engine.server.characters : Characters;       // and not the message
import std.algorithm : filter;
import std.array : array;
import std.uni : toLower;

/// To one account, wherever its connection is.
struct Letter
{
    ulong account;
    Opcode op;
    Channel channel;
    immutable(ubyte)[] body_;
}

final class Presence
{
    /// World.cpp of TrinityCore: ListenRange.Say and ListenRange.Yell, in yards.
    enum float sayYards = 25, yellYards = 300;
    private enum size_t mostHeard = 200, mostReported = 20, mostWishes = 8;         // ours
    private enum double askedAgain = 600;                           // seconds until somebody reads again that the same one asks. Ours

    private static struct Here
    {
        string name;
        uint class_, map;
    }

    private static struct Heard
    {
        ulong from;
        string name, line;
    }

    private Characters characters;
    private Here[ulong] here;
    private ulong[string] named;            /// those who are here, by the name in small letters
    private Voice[ulong] voices;
    private Heard[][ulong] heard;           /// by who heard it, the oldest first
    private Relate[][ulong] wishes;         /// by account. The first is on its way to be saved
    private string[ulong] reports;          /// likewise: the name of whoever it is about
    private double[ulong[2]] toldAt;        /// who asked whom, when it was last said in words
    private Letter[] letters;
    private uint questions;                 /// how many there have been
    private double now = 0;

    this(Characters characters)
    {
        this.characters = characters;
    }

    /// Once in every step, after characters has taken its answers.
    void step(double now)
    {
        this.now = now;
        foreach (ref one; characters.related)
            related(one);
        foreach (ref one; characters.reported)
            reported(one);
        ulong[2][] old;
        foreach (pair, at; toldAt)
            if (now - at >= askedAgain)
                old ~= pair;
        foreach (pair; old)
            toldAt.remove(pair);
        ulong[] quiet;
        foreach (account, ref voice; voices)
            if (account !in here && voice.isForgotten(now))
                quiet ~= account;
        foreach (account; quiet)
            voices.remove(account);
    }

    /// What is to be sent. Asking empties it.
    Letter[] take()
    {
        auto taken = letters;
        letters = null;
        return taken;
    }

    /// In the world, on this map, or on the way with 0. Their friends hear of it when that is new.
    void arrive(ulong account, uint map)
    {
        if (auto known = account in here)
        {
            if (known.map == map)
                return;
            known.map = map;
            tellFriends(account);
            return;
        }
        const character = characters.of(account);
        here[account] = Here(character.name, character.class_.value, map);
        named[character.name.toLower] = account;
        Relation[] all;
        foreach (other, ref one; characters.known(account))
            if (one.tie.kind != RelationKind.none)
                all ~= relationTo(one);
        if (all.length)
            send(account, Relations(all));
        tellFriends(account, SocialResult.online);
    }

    void leave(ulong account)
    {
        const one = account in here;
        if (!one)
            return;
        const name = one.name;
        if (named.get(name.toLower, 0) == account)
            named.remove(name.toLower);
        here.remove(account);
        wishes.remove(account);
        tellFriends(account, SocialResult.offline, name);
    }

    /// Nobody waits for them any more.
    void forget(ulong account)
    {
        heard.remove(account);
        reports.remove(account);
    }

    /// Near tells the accounts within so many yards, with the speaker's own, and the unit that the speaker is to each. Party: the accounts of theirs, likewise.
    void speak(ulong account, const Speak message, bool isAlive, scope void delegate(float yards, scope void delegate(ulong account, ushort unit) tell) near, const ulong[] party)
    {
        const line = tidyLine(message.words);
        if (!line.length)
            return;
        const isNearby = message.kind == SpeakKind.say || message.kind == SpeakKind.yell;
        if (!isAlive && isNearby || message.kind == SpeakKind.party && !party.length)
        {
            notify(account, isNearby ? SocialResult.dead : SocialResult.noParty);
            return;
        }
        if (!voices.require(account).speaks(now))
        {
            send(account, SocialNotice(SocialResult.silenced));
            return;
        }
        final switch (message.kind)
        {
        case SpeakKind.say:
        case SpeakKind.yell:
            const say = message.kind == SpeakKind.say;
            near(say ? sayYards : yellYards, (listener, unit) => hear(listener, account, Spoken(say ? SpokenKind.say : SpokenKind.yell, unit, here[account].name, line)));
            break;
        case SpeakKind.party:
            foreach (listener; party)
                hear(listener, account, Spoken(SpokenKind.party, 0, here[account].name, line));
            break;
        case SpeakKind.whisper:
            const name = tidyName(message.to), other = named.get(name.toLower, 0);
            if (!other || ignores(other, account))
            {
                send(account, SocialNotice(other ? SocialResult.ignoresYou : SocialResult.notPlaying, told(name)));
                return;
            }
            hear(other, account, Spoken(SpokenKind.whisper, 0, here[account].name, line));
            send(account, Spoken(SpokenKind.told, 0, here[other].name, line));
            break;
        }
    }

    /// The answer comes when it is saved. One wish after the other, so that nobody can fill the database with them.
    void relate(ulong account, const Relate message)
    {
        const name = tidyName(message.name);
        if (faultOf(name) != NameFault.none)
        {
            send(account, SocialNotice(SocialResult.notFound, told(tidyLine(name))));
            return;
        }
        auto waiting = &wishes.require(account);
        if (characters.storage == Storage.away || waiting.length == mostWishes)
        {
            send(account, SocialNotice(SocialResult.cannotSave));
            return;
        }
        *waiting ~= Relate(message.wish, name);
        if (waiting.length == 1)
            characters.relate(account, message.wish, name);
    }

    /// The lines are those that this server sent them. Reported once, they are not there a second time.
    void report(ulong account, const Report message)
    {
        const name = told(tidyLine(tidyName(message.name)));
        auto lines = heard.get(account, null);
        ulong other;
        foreach (ref one; lines)
            if (one.name == name)
                other = one.from;
        if (!other || characters.storage == Storage.away || account in reports)
        {
            send(account, SocialNotice(other ? SocialResult.cannotSave : SocialResult.nothingHeard, name));
            return;
        }
        auto theirs = lines.filter!(one => one.from == other).array;
        string all;
        foreach (ref one; theirs[theirs.length > mostReported ? $ - mostReported : 0 .. $])
            all ~= one.line ~ "\n";
        characters.report(account, other, all);
        reports[account] = name;
    }

    /// Only now are the lines forgotten.
    private void reported(const Characters.Reported one)
    {
        const name = one.account in reports;
        if (!name)
            return;
        if (one.isSaved)
            heard[one.account] = heard.get(one.account, null).filter!(line => line.from != one.other).array;
        send(one.account, SocialNotice(one.isSaved ? SocialResult.reported : SocialResult.cannotSave, *name));
        reports.remove(one.account);
    }

    /// Of somebody who is here, or 0.
    package ulong accountOf(string name) const
    {
        return named.get(name.toLower, 0);
    }

    /// The number of the next question, whoever asks it.
    package uint newQuestion()
    {
        return ++questions;
    }

    /// Also of somebody who has just gone.
    package string nameOf(ulong account) const
    {
        const one = account in here;
        return one ? one.name : characters.isLoaded(account) ? characters.of(account).name : null;
    }

    package uint classOf(ulong account) const
    {
        return here[account].class_;
    }

    package void notify(ulong account, SocialResult result, string name = null)
    {
        send(account, SocialNotice(result, told(name)));
    }

    package bool ignores(ulong account, ulong other) const
    {
        const one = other in characters.known(account);
        return one && one.tie.mine == Bond.ignores;
    }

    private void hear(ulong listener, ulong from, const Spoken spoken)
    {
        import std.conv : text;

        if (listener !in here || listener != from && ignores(listener, from))
            return;
        send(listener, spoken);
        if (listener == from)
            return;
        auto lines = &heard.require(listener);
        *lines ~= Heard(from, spoken.name, text(spoken.kind, ": ", spoken.words));
        if (lines.length > mostHeard)
            *lines = (*lines)[$ - mostHeard .. $];
    }

    private void related(const Characters.Related one)
    {
        if (auto waiting = one.account in wishes)
        {
            *waiting = (*waiting)[1 .. $];
            if (waiting.length)
                characters.relate(one.account, (*waiting)[0].wish, (*waiting)[0].name);
            else
                wishes.remove(one.account);
        }
        send(one.account, SocialNotice(one.result, told(one.other.account ? one.other.name : one.name)));
        if (one.before == one.other.tie)
            return;
        send(one.account, RelationChanged(relationTo(one.other)));
        // The other one learns only what concerns them, and not that they are ignored
        const theirs = Known(one.account, one.by, one.other.tie.turned);
        if (theirs.tie.kind == one.before.turned.kind)
            return;
        send(one.other.account, RelationChanged(relationTo(theirs)));
        const isAsked = one.result == SocialResult.asked;
        if (!isAsked && one.result != SocialResult.friend)
            return;
        const ulong[2] pair = [one.account, one.other.account];
        if (isAsked && pair in toldAt)
            return;
        toldAt[pair] = now;
        send(one.other.account, SocialNotice(isAsked ? SocialResult.asks : SocialResult.friend, theirs.name));
    }

    /// Something about them is new. With a notice also in words.
    private void tellFriends(ulong account)
    {
        foreach (other; friendsHere(account))
            if (auto mine = account in characters.known(other))
                send(other, RelationChanged(relationTo(*mine)));
    }

    private void tellFriends(ulong account, SocialResult news, string name = null)
    {
        tellFriends(account);
        foreach (other; friendsHere(account))
            send(other, SocialNotice(news, name.length ? name : here[account].name));
    }

    private ulong[] friendsHere(ulong account) const
    {
        ulong[] all;
        foreach (other, ref one; characters.known(account))
            if (one.tie.kind == RelationKind.friend && other in here)
                all ~= other;
        return all;
    }

    private Relation relationTo(const Known one) const
    {
        const kind = one.tie.kind, there = kind == RelationKind.friend ? one.account in here : null;
        return there ? Relation(one.name, kind, true, there.class_, there.map) : Relation(one.name, kind);
    }

    /// A name that somebody wrote, as much of it as a name can be.
    private static string told(string name)
    {
        import std.utf : stride;

        size_t end;
        while (end < name.length && end + stride(name, end) <= 24)
            end += stride(name, end);
        return name[0 .. end];
    }

    package void send(T)(ulong account, const T message)
    {
        if (account !in here)
            return;
        ByteWriter writer;
        encode(writer, message);
        letters ~= Letter(account, messageInfoFor!T.op, messageInfoFor!T.channel, writer.bytes.idup);
    }
}

/// How fast somebody speaks, as Player::UpdateSpeakTime: ten lines with a second or less between each, and then ten seconds of silence.
private struct Voice
{
    private enum uint most = 10;                /// ChatFlood.MessageCount
    private enum double gap = 1, silence = 10;  /// ChatFlood.MessageDelay and MuteTime

    private double lastAt = -double.infinity, silentUntil = -double.infinity;
    private uint count;

@safe pure nothrow @nogc:

    /// Whether this line may be heard. The tenth still is.
    bool speaks(double now)
    {
        if (now < silentUntil)
            return false;
        count = now - lastAt <= gap ? count + 1 : 1;
        lastAt = now;
        if (count >= most)
        {
            silentUntil = now + silence;
            count = 0;
        }
        return true;
    }

    bool isForgotten(double now) const
    {
        return now >= silentUntil && now - lastAt > gap;
    }
}

@safe pure nothrow @nogc unittest // nothing is heard for ten seconds after the tenth in a row. A little slower and one can speak for ever
{
    Voice voice;
    foreach (i; 0 .. 10)
        assert(voice.speaks(100 + i));
    assert(!voice.speaks(109.5) && !voice.speaks(118.9) && !voice.isForgotten(118.9) && voice.speaks(119) && voice.isForgotten(120.5));
    Voice slow;
    foreach (i; 0 .. 100)
        assert(slow.speaks(i * 1.01));
}
