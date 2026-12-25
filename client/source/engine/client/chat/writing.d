/// The line that the player writes, and what it means when it is sent. After WoW's ChatFrame.lua: ChatEdit_ParseText, ChatEdit_HandleChatType,
/// ChatEdit_ExtractTellTarget and the sticky types of ChatTypeInfo. It draws nothing.
module engine.client.chat.writing;

import engine.client.chat.rows : ChatCommandDef, ChatDoing;
import engine.core.input : Key;
import engine.protocol.duels : Challenge;
import engine.protocol.flags : Forfeit;
import engine.protocol.party : AnswerQuestion, PartyAct, PartyWish;
import engine.protocol.social;
import engine.protocol.worlds : VisitWorld;
import engine.ui.textfield : TextField;
import std.algorithm : canFind, findSplit;
import std.string : strip, stripLeft;
import std.sumtype : SumType;
import std.uni : toLower;

/// There is no such word after a stroke.
struct NoCommand {}

alias Sent = SumType!(NoCommand, Speak, Relate, Report, PartyWish, AnswerQuestion, Challenge, Forfeit, VisitWorld, StartBuilding);

/// Opens the tool, where one may build. It goes nowhere.
struct StartBuilding
{
}

struct Writing
{
    private enum size_t mostRemembered = 32;    /// historyLines, ChatFrame.xml

    bool isOpen;
    TextField field;
    SpeakKind kind = SpeakKind.say;
    string to;                                  /// of a whisper
    string lastFrom;                            /// who whispered to the player last
    private SpeakKind usual = SpeakKind.say;    /// what the next line begins as
    private string usualTo;
    private string[] sent;                      /// the oldest first
    private size_t shown;                       /// of those, or their number for none

    /// With something in it already, which is read as if it had been typed.
    void open(const ChatCommandDef[] commands, string text = null)
    {
        isOpen = true;
        kind = usual;
        to = usualTo;
        field = TextField(longestLine);
        field.set(text);
        shown = sent.length;
        read(commands, false);
    }

    void close()
    {
        isOpen = false;
        field.set(null);
    }

    void type(const ChatCommandDef[] commands, dchar letter)
    {
        const before = field;
        field.type(letter);
        if (field.text.length > longestLine)    // which counts bytes
            field = before;
        read(commands, false);
    }

    /// Up and down go through what was sent before.
    void move(const ChatCommandDef[] commands, Key key)
    {
        if (key != Key.up && key != Key.down)
            return field.move(key);
        if (key == Key.up ? !shown : shown == sent.length)
            return;
        shown += key == Key.up ? -1 : 1;
        kind = SpeakKind.say;
        field.set(shown < sent.length ? sent[shown] : null);
        read(commands, false);
    }

    /// The line is over. Nothing when there was nothing in it.
    Sent[] send(const ChatCommandDef[] commands)
    {
        const written = field.text;
        auto result = read(commands, true);
        const words = field.text;
        if (!result.length && tidyLine(words).length && (kind != SpeakKind.whisper || to.length))
            result = [Sent(Speak(kind, kind == SpeakKind.whisper ? to : null, words))];
        if (kind != SpeakKind.yell)             // as in WoW, where a yell does not stay
        {
            usual = kind;
            usualTo = kind == SpeakKind.whisper ? to : null;
        }
        if (result.length)
            remember(words == written ? before ~ words : written);
        close();
        return result;
    }

    /// What was chosen before the words, as it would be written.
    private string before() const
    {
        return kind == SpeakKind.whisper ? "/w " ~ to ~ " " : kind == SpeakKind.yell ? "/y " : kind == SpeakKind.party ? "/p " : field.text.length && field.text[0] == '/' ? "" : "/s ";
    }

    private void remember(string line)
    {
        sent ~= line;
        if (sent.length > mostRemembered)
            sent = sent[$ - mostRemembered .. $];
    }

    /// A stroke and a word at the beginning. While one writes it is looked at after each letter, and only kinds of speech are taken from it.
    private Sent[] read(const ChatCommandDef[] commands, bool isWhole)
    {
        const text = field.text;
        if (!text.length || text[0] != '/')
            return null;
        const parts = text[1 .. $].findSplit(" ");
        if (!parts[1].length && !isWhole)
            return null;
        const word = parts[0].toLower, rest = parts[2].stripLeft;
        foreach (ref row; commands)
            if (row.words.canFind(word))
                return doWhat(row.does, rest, isWhole);
        return isWhole ? [Sent(NoCommand())] : null;
    }

    private Sent[] doWhat(ChatDoing does, string rest, bool isWhole)
    {
        final switch (does)
        {
        case ChatDoing.say:
        case ChatDoing.yell:
        case ChatDoing.party:
            kind = does == ChatDoing.say ? SpeakKind.say : does == ChatDoing.yell ? SpeakKind.yell : SpeakKind.party;
            field.set(rest);
            return null;
        case ChatDoing.whisper:
            const parts = rest.findSplit(" ");
            if (parts[1].length || isWhole && rest.length)
                whisper(parts[0], parts[2]);
            else if (isWhole)
                field.set(null);
            return null;
        case ChatDoing.reply:
            if (lastFrom.length)
                whisper(lastFrom, rest);
            else if (isWhole)
                field.set(null);
            return null;
        case ChatDoing.ask:
        case ChatDoing.part:
        case ChatDoing.ignore:
        case ChatDoing.unignore:
            enum Wish[ChatDoing.max + 1] wishes = [ChatDoing.ask: Wish.ask, ChatDoing.part: Wish.part, ChatDoing.ignore: Wish.ignore, ChatDoing.unignore: Wish.unignore];
            return isWhole && rest.strip.length ? [Sent(Relate(wishes[does], asName(rest)))] : isWhole ? [Sent(NoCommand())] : null;
        case ChatDoing.leave:
            return isWhole ? [Sent(PartyWish(PartyAct.leave))] : null;
        case ChatDoing.invite:
        case ChatDoing.remove:
        case ChatDoing.lead:
            const act = does == ChatDoing.invite ? PartyAct.invite : does == ChatDoing.remove ? PartyAct.remove : PartyAct.lead;
            return isWhole && rest.strip.length ? [Sent(PartyWish(act, asName(rest)))] : isWhole ? [Sent(NoCommand())] : null;
        case ChatDoing.forfeit:
            return isWhole ? [Sent(Forfeit())] : null;
        case ChatDoing.duel:                    // without a name it is the target
            return isWhole ? [Sent(Challenge(asName(rest)))] : null;
        case ChatDoing.home:
            return isWhole ? [Sent(VisitWorld())] : null;
        case ChatDoing.visit:
            return isWhole && rest.strip.length ? [Sent(VisitWorld(asName(rest)))] : isWhole ? [Sent(NoCommand())] : null;
        case ChatDoing.build:
            return isWhole ? [Sent(StartBuilding())] : null;
        case ChatDoing.report:
            return isWhole && rest.strip.length ? [Sent(Report(asName(rest)))] : isWhole ? [Sent(NoCommand())] : null;
        }
    }

    private void whisper(string name, string words)
    {
        kind = SpeakKind.whisper;
        to = asName(name);
        field.set(words);
    }
}

/// As a name would be written, and never longer than its message takes.
private string asName(string typed)
{
    import engine.protocol.names : longestName, tidyName;
    import std.conv : text;
    import std.range : take;

    return tidyName(typed.strip.take(4 * longestName).text).take(longestName).text;
}

version (unittest)
{
    private immutable ChatCommandDef[] words = [
        {1, ChatDoing.say, ["s", "say"]}, {2, ChatDoing.yell, ["y"]}, {3, ChatDoing.whisper, ["w", "tell"]}, {4, ChatDoing.reply, ["r"]},
        {5, ChatDoing.ask, ["friend"]}, {6, ChatDoing.ignore, ["ignore"]}, {7, ChatDoing.report, ["report"]}, {8, ChatDoing.party, ["p"]}, {9, ChatDoing.invite, ["invite"]}, {10, ChatDoing.leave, ["leave"]}, {11, ChatDoing.duel, ["duel"]},
    ];

    private void write(ref Writing line, string text)
    {
        foreach (dchar letter; text)
            line.type(words, letter);
    }

    private Sent[] sends(ref Writing line, string text)
    {
        line.open(words);
        write(line, text);
        return line.send(words);
    }
}

unittest // what is chosen goes away as soon as its space is written, and the name with it
{
    Writing line;
    assert(line.sends("hej") == [Sent(Speak(SpeakKind.say, null, "hej"))] && !line.isOpen);
    line.open(words);
    line.write("/w bo");
    assert(line.kind == SpeakKind.say && line.field.text == "/w bo");
    line.write(" hej");
    assert(line.kind == SpeakKind.whisper && line.to == "Bo" && line.field.text == "hej");
    assert(line.send(words) == [Sent(Speak(SpeakKind.whisper, "Bo", "hej"))]);
    assert(line.sends("hej igen") == [Sent(Speak(SpeakKind.whisper, "Bo", "hej igen"))]);           // it stays
    assert(line.sends("/y HALLÅ") == [Sent(Speak(SpeakKind.yell, null, "HALLÅ"))]);
    assert(line.sends("och") == [Sent(Speak(SpeakKind.whisper, "Bo", "och"))]);                     // a yell does not
    assert(line.sends("/S lugnt") == [Sent(Speak(SpeakKind.say, null, "lugnt"))]);
    assert(!line.sends("").length && !line.sends("   ").length && !line.sends("/w bo").length);
}

unittest // An answer goes to the last one who whispered. Names and nonsense
{
    Writing line;
    assert(!line.sends("/r hej").length);
    line.lastFrom = "Åsa";
    assert(line.sends("/r hej") == [Sent(Speak(SpeakKind.whisper, "Åsa", "hej"))]);
    assert(line.sends("/friend åsa ") == [Sent(Relate(Wish.ask, "Åsa"))] && line.sends("/ignore BO") == [Sent(Relate(Wish.ignore, "Bo"))]);
    assert(line.sends("/report bo") == [Sent(Report("Bo"))]);
    assert(line.sends("/friend") == [Sent(NoCommand())] && line.sends("/dance now") == [Sent(NoCommand())] && line.sends("/") == [Sent(NoCommand())]);
}

unittest // words for the party stay, and leaving needs no name
{
    Writing line;
    assert(line.sends("/p hej") == [Sent(Speak(SpeakKind.party, null, "hej"))] && line.sends("och") == [Sent(Speak(SpeakKind.party, null, "och"))]);
    assert(line.sends("/invite åsa") == [Sent(PartyWish(PartyAct.invite, "Åsa"))] && line.sends("/invite") == [Sent(NoCommand())]);
    assert(line.sends("/leave") == [Sent(PartyWish(PartyAct.leave))]);
    assert(line.sends("/duel bo") == [Sent(Challenge("Bo"))] && line.sends("/duel") == [Sent(Challenge(null))]);
}

unittest // back through what was sent, as what it was, and to an empty line again
{
    Writing line;
    line.sends("ett");
    line.sends("/w bo två");
    line.sends("/ignore carl");
    line.open(words);
    line.move(words, Key.up);
    assert(line.field.text == "/ignore carl");
    line.move(words, Key.up);
    assert(line.kind == SpeakKind.whisper && line.to == "Bo" && line.field.text == "två");
    line.move(words, Key.up);
    line.move(words, Key.up);
    assert(line.kind == SpeakKind.say && line.field.text == "ett");
    foreach (_; 0 .. 4)
        line.move(words, Key.down);
    assert(line.field.text == "");
}

unittest // 255 bytes, so a letter of two takes two
{
    Writing line;
    line.open(words);
    foreach (_; 0 .. 200)
        line.type(words, 'å');
    assert(line.field.length == 127 && line.field.text.length == 254);
    line.type(words, 'a');
    line.type(words, 'a');
    assert(line.field.text.length == 255);
}
