/// What one input event asks for, by the player's own keys. Only movement, modifiers and plate choices persist.
module engine.client.input.actions;

import engine.client.input.bindings;
import engine.client.input.controls : Controls, Way;
import engine.client.models : PlateChoice;
import engine.core.input : InputEvent, Key, MouseButton;

struct Actions
{
    Controls controls;
    Bindings bindings;
    PlateChoice plates = {everyDistance: true};     // an arena
    private ubyte modifiers;                        /// held now
    private size_t[256] keys;                      /// the command that each held key began, counted from 1
    private size_t[MouseButton.max + 1] buttons;

    bool known;                     /// the press belongs to a command
    bool toggle, press, next, back, attack, directional, focus, book, talents, chat, people, bags, character;
    size_t member;                  /// of one's own side, from 1, to select
    size_t slot;

    bool holds(Modifier modifier) const
    {
        return (modifiers & modifier) != 0;
    }

    /// The combination that this press makes, or none.
    Chord chordOf(const InputEvent event) const
    {
        if (event.kind == InputEvent.Kind.keyDown)
            return Chord(event.key, MouseButton.none, modifiers);
        if (event.kind == InputEvent.Kind.buttonDown)
            return Chord(Key.none, event.button, modifiers);
        return Chord.init;
    }

    /// Forgets the last event. Whoever takes the event itself calls only this.
    void hear(const InputEvent event)
    {
        known = toggle = press = next = back = attack = directional = focus = book = talents = chat = people = bags = character = false;
        member = 0;
        if (event.kind == InputEvent.Kind.focusLost)
        {
            modifiers = 0;
            keys[] = 0;
            buttons[] = 0;
        }
        const one = modifierOf(event.key);
        if (event.kind == InputEvent.Kind.keyDown)
            modifiers |= one;
        else if (event.kind == InputEvent.Kind.keyUp)
            modifiers &= ~one;
    }

    /// Whether it is the press for this command. Nothing begins with it.
    bool means(const InputEvent event, Doing what) const
    {
        const chord = chordOf(event);
        ubyte used;
        const found = mayBind(chord) ? bindings.find(chord, used) : Bindings.nobody;
        return found != Bindings.nobody && bindings.commands[found].does == what;
    }

    void handle(const InputEvent event)
    {
        controls.handle(event);
        if (event.kind == InputEvent.Kind.keyUp && event.key < keys.length)
            release(keys[event.key]);
        else if (event.kind == InputEvent.Kind.buttonUp)
            release(buttons[event.button]);
        const chord = chordOf(event);
        if (!mayBind(chord))
            return;
        ubyte used;
        const found = bindings.find(chord, used);
        if (found == Bindings.nobody)
            return;
        known = true;
        const command = &bindings.commands[found];
        final switch (command.does)
        {
        case Doing.forward, Doing.back, Doing.left, Doing.right, Doing.turnLeft, Doing.turnRight, Doing.jump:
            if (chord.key < keys.length)
            {
                (chord.button ? buttons[chord.button] : keys[chord.key]) = found + 1;
                controls.hold(wayOf(command.does), true);
            }
            break;
        case Doing.slot:
            press = true;
            slot = command.slot - 1;
            break;
        case Doing.directional: directional = true; break;
        case Doing.next: next = true; break;
        case Doing.previous: next = back = true; break;
        case Doing.attack: attack = true; break;
        case Doing.focus: focus = true; break;
        case Doing.enemyPlates: plates.enemies = !plates.enemies; break;
        case Doing.friendlyPlates: plates.friends = !plates.friends; break;
        case Doing.sound: toggle = true; break;
        case Doing.spellbook: book = true; break;
        case Doing.talents: talents = true; break;
        case Doing.member: member = command.slot; break;
        case Doing.chat: chat = true; break;
        case Doing.people: people = true; break;
        case Doing.bags: bags = true; break;
        case Doing.character: character = true; break;
        }
    }

    /// The key ends what it began, also when it has another meaning by now.
    private void release(ref size_t began)
    {
        if (began)
            controls.hold(wayOf(bindings.commands[began - 1].does), false);
        began = 0;
    }

    private static Way wayOf(Doing does)
    {
        static assert(cast(int) Doing.jump == cast(int) Way.jump && cast(int) Doing.turnLeft == cast(int) Way.turnLeft);
        return cast(Way) does;
    }
}

version (unittest)
{
    private Actions sample()
    {
        const commands = [CommandDef(CommandId(1), Doing.slot, 1, "One"), CommandDef(CommandId(2), Doing.slot, 2, "Two"),
            CommandDef(CommandId(3), Doing.forward, 0, "Forward")];
        Actions actions;
        actions.bindings = new Bindings(commands, ["one", "two", "forward"], [BindingDef(1, CommandId(1), Key.digit1), BindingDef(2, CommandId(3), Key.w)]);
        return actions;
    }

    private void send(ref Actions actions, Key key, bool down = true)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        actions.hear(event);
        actions.handle(event);
    }
}

unittest // Control means nothing by itself, unless control and the key are a key of their own.
{
    auto actions = sample;
    send(actions, Key.digit1);
    assert(actions.press && actions.slot == 0);
    send(actions, Key.leftControl);
    assert(!actions.press && !actions.known);
    send(actions, Key.digit1);
    assert(actions.press && actions.slot == 0);
    actions.bindings.bind(1, 0, Chord(Key.digit1, MouseButton.none, Modifier.control));
    send(actions, Key.digit1);
    assert(actions.press && actions.slot == 1);
    send(actions, Key.leftControl, false);
    send(actions, Key.digit1);
    assert(actions.slot == 0);
}

unittest // A key ends what it began, although shift came to it or it has another command by now. Two keys can hold the same.
{
    import engine.game.control : Button;

    auto actions = sample;
    actions.bindings.bind(2, 1, Chord(Key.up));
    bool runs() { return actions.controls.directions.has(Button.forward); }
    send(actions, Key.w);
    send(actions, Key.up);
    send(actions, Key.leftShift);
    send(actions, Key.w, false);
    assert(runs);
    actions.bindings.bind(0, 0, Chord(Key.up));
    send(actions, Key.up, false);
    assert(!runs);
}
