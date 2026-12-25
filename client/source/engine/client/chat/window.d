/// The chat at the left: what was said, the newest at the foot, and the line that one writes in. Times and colours are WoW's (ChatFrame.xml, ChatFrame.cpp).
module engine.client.chat.window;

import engine.client.chat.rows;
import engine.client.chat.writing : NoCommand, Sent, Writing;
import engine.client.input.bindings : Chord;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.protocol.flags : DuelFlag;
import engine.protocol.social;
import engine.ui.defs : ColourId;
import engine.ui.ui : Ui, WidgetId;
import engine.ui.wrap : wrapLetters;
import std.algorithm : clamp, max, min;
import std.array : replace;
import std.math : round;
import std.sumtype : match;

final class ChatWindow
{
    private enum size_t rows = 9, mostLines = 128;              /// maxLines
    private enum float stays = 120, fades = 3;                  /// displayDuration, and MessageFrameConstants.h

    private static struct Line
    {
        string text;
        Vec4 colour;
        float age = 0;
        const(char)[][] wrapped;                   /// for this width
    }

    bool isThere;                           /// somebody can hear it
    bool isAway;                            /// it makes way for a large window
    Writing writing;
    private const ChatRows words;
    private const(Vec4) delegate(ColourId) colourOf;
    WidgetId root;
    private WidgetId box, header, typed, cursor;
    private WidgetId[rows] places;
    private string noCommand;               /// what is said to a word that nobody knows
    private Vec4 plain;
    private Line[] lines;                   /// the oldest first
    private Sent[] sent;
    private size_t back;                    /// rows that it was turned back
    private float width = 0, blink = 0;
    private bool opening;                   /// the letter of the key that opened the line may still come

    this(Ui ui, const ChatRows words, Vec4 plain)
    {
        this.words = words;
        this.plain = plain;
        colourOf = (id) => ui.colour(id);
        root = ui.create("chat");
        box = ui.part(root, "box");
        header = ui.part(root, "header");
        typed = ui.part(root, "typed");
        cursor = ui.part(root, "cursor");
        noCommand = ui[ui.part(root, "noCommand")].text.idup;
        foreach (i, ref place; places)
        {
            place = ui.create("chatRow", root);
            ui[place].offset = ui[place].offset + Vec2(0, i * ui[place].size.y);
        }
    }

    /// What somebody said, or the player to somebody.
    void add(const Spoken spoken)
    {
        const row = &words.of(spoken.kind);
        add(row.text.replace("{name}", spoken.name).replace("{words}", spoken.words), colourOf(row.colour));
        if (spoken.kind == SpokenKind.whisper)
            writing.lastFrom = spoken.name.idup;
    }

    /// What the game says to the player.
    string add(const SocialNotice notice, string piece = null)
    {
        const line = words.textOf(notice.result, notice.name, piece);
        add(line, plain);
        return line;
    }

    /// How a duel came out, for everybody around it.
    void add(const DuelFlag flag)
    {
        const isWon = flag.sides.length == 2;
        add(words.textOf(flag.end, isWon ? flag.sides[0].name : null, isWon ? flag.sides[1].name : null), plain);
    }

    /// Something of the game's own that no answer asks for.
    void note(string text)
    {
        add(text, plain);
    }

    private void add(string text, Vec4 colour)
    {
        lines ~= Line(text.idup, colour);
        if (lines.length > mostLines)
            lines = lines[$ - mostLines .. $].dup;
    }

    void open(string text = null)
    {
        if (!isThere)
            return;
        writing.open(words.commands, text);
        blink = 0;
        back = 0;
        opening = true;
    }

    /// Something that the player asked for with a button.
    void send(Sent one)
    {
        sent ~= one;
    }

    /// What stands in it, the oldest first.
    const(string)[] all() const
    {
        import std.algorithm : map;
        import std.array : array;
        return lines.map!((const ref line) => line.text).array;
    }

    /// What was sent since the last time.
    Sent[] take()
    {
        auto all = sent;
        sent = null;
        return all;
    }

    /// While a line is open no key does anything else. Releases still reach the game.
    bool takes(const InputEvent event)
    {
        if (!writing.isOpen)
            return false;
        if (event.kind == InputEvent.Kind.text)
        {
            if (!opening && event.letter != '\r' && event.letter != '\n')
                writing.type(words.commands, event.letter);
            blink = 0;
            return true;
        }
        if (event.kind != InputEvent.Kind.keyDown)
            return false;
        blink = 0;
        opening = false;
        switch (event.key)
        {
        case Key.escape:
            writing.close();
            break;
        case Key.enter:
            foreach (one; writing.send(words.commands))
                one.match!((NoCommand _) => add(noCommand, plain), (_) { sent ~= one; });
            break;
        case Key.pageUp:
            back += rows - 1;
            break;
        case Key.pageDown:
            back -= min(back, rows - 1);
            break;
        default:
            writing.move(words.commands, event.key);
        }
        return true;
    }

    /// Covered: a large window lies over it. Then it is away, and what is said waits until it can be read, unless one writes.
    void show(Ui ui, float seconds, bool covered)
    {
        const now = round(ui[root].size.x * ui.unit);
        isAway = covered && !writing.isOpen;
        ui[root].shown = isThere && !isAway;
        if (!isThere || !ui.hasLetters)
            return;
        const font = &ui.fontOf(places[0]);
        size_t all;
        foreach (ref line; lines)
        {
            line.age += isAway ? 0 : seconds;
            if (now != width || !line.wrapped.length)
                line.wrapped = wrapLetters(*font, line.text, now);
            all += line.wrapped.length;
        }
        width = now;
        back = writing.isOpen ? min(back, all > rows ? all - rows : 0) : 0;
        size_t row, skipped;
        foreach_reverse (ref line; lines)
            foreach_reverse (part; line.wrapped)
            {
                if (skipped < back)
                {
                    skipped++;
                    continue;
                }
                if (row == rows)
                    break;
                ui[places[row]].text = part;
                ui[places[row]].colour = line.colour;
                ui[places[row]].alpha = writing.isOpen ? 1 : clamp(1 - (line.age - stays) / fades, 0, 1);    // while one writes all of it is there. Ours
                row++;
            }
        foreach (i, widget; places)
            ui[widget].shown = i < row && ui[widget].alpha > 0;
        showLine(ui, seconds);
    }

    /// The end of a long line is what one sees of it.
    private void showLine(Ui ui, float seconds)
    {
        foreach (part; [box, header, typed])
            ui[part].shown = writing.isOpen;
        blink = (blink + seconds) % 1;
        ui[cursor].shown = writing.isOpen && blink < 0.5f;
        if (!writing.isOpen)
            return;
        const kind = writing.kind == SpeakKind.say ? SpokenKind.say : writing.kind == SpeakKind.yell ? SpokenKind.yell
            : writing.kind == SpeakKind.party ? SpokenKind.party : SpokenKind.told;
        const row = &words.of(kind);
        const colour = colourOf(row.colour), font = &ui.fontOf(typed);
        ui[header].text = row.writes.replace("{name}", writing.to);
        ui[header].colour = ui[typed].colour = ui[cursor].colour = colour;
        const one = ui.unit, from = 8 + font.widthOf(ui[header].text) / one + 6;
        const room = ui[box].size.x - from - 8;
        const line = writing.field;
        const upTo = line.place(*font, float.infinity).x / one;
        const over = max(0, upTo - room);
        string seen = line.text;
        float gone = 0;
        while (gone < over && seen.length)
        {
            import std.utf : stride;
            const step = stride(seen);
            gone += font.widthOf(seen[0 .. step]) / one;
            seen = seen[step .. $];
        }
        while (seen.length && font.widthOf(seen) / one > room + 4)
        {
            import std.utf : strideBack;
            seen = seen[0 .. $ - strideBack(seen)];
        }
        ui[typed].text = seen;
        ui[typed].offset.x = ui[header].offset.x + from - 8;
        ui[cursor].offset.x = ui[typed].offset.x + upTo - gone;
    }
}
