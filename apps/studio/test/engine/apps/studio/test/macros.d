/// Macros: written in their window, put on the bar and used, through the same windows as two players.
module engine.apps.studio.test.macros;

import engine.apps.studio.test.clicks : slot, Table, unit;
import engine.apps.studio.screen : barsOf, macrosOf;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.core.input : InputEvent, Key;
import engine.game.defs : ClassId;
import std.algorithm : canFind;

private enum melee = ClassId(3), caster = ClassId(4);
private enum float[2] sky = [800, 60];

// The window is 372 by 550 units and lies 16 from the right edge, 60 above the middle, of 1600 by 900 pixels.
private float[2] at(float x, float down)
{
    return [1600 + (x - 388) * unit, 450 + (down - 335) * unit];
}

private float[2] cell(int number)
{
    const own = number > 36, i = own ? number - 37 : number - 1;
    return at(15 + 38 * (i % 9) + 19, (own ? 222 : 50) + 38 * (i / 9) + 19);
}

private enum float[2] nameField = at(150, 315), textField = at(300, 480), save = at(55, 524), undo = at(142, 524), remove = at(230, 524),
    close = at(317, 524);

private void type(Table t, string text)
{
    foreach (dchar letter; text)
    {
        InputEvent event = {kind: InputEvent.Kind.text, letter: letter == '\n' ? '\r' : letter};
        assert(t.fight.handle(event));
    }
    t.run(1);
}

/// Through the menu, as a player does.
private void open(Table t)
{
    t.tap(Key.escape);
    t.click([800, 450 - 22 * unit]);                            // the fifth of eleven options
    assert(t.fight.display.macros.isOpen);
}

private void write(Table t, int number, string name, string text)
{
    t.click(cell(number));
    t.click(nameField);
    t.type(name);
    t.click(textField);
    t.type(text);
    t.click(save);
}

private void drag(Table t, float[2] from, float[2] to)
{
    InputEvent event = {kind: InputEvent.Kind.pointer, x: from[0], y: from[1]};
    t.fight.handle(event);
    t.mouse(true, from);
    event.x = to[0];
    event.y = to[1];
    t.fight.handle(event);
    t.run(1);
    t.mouse(false, to);
    t.run(1);
}

unittest // Written, saved, dragged to the bar and used by its key. While one writes no key does anything else.
{
    foreach (delayed; [false, true])
    {
        auto t = new Table(delayed);
        string kept;
        t.open();
        t.fight.display.macros.macros.store = (text) { kept = text; };
        t.click(cell(1));
        t.click(nameField);
        t.tap(Key.p);
        t.tap(Key.digit1);
        assert(!t.fight.display.book.isOpen && t.growths == 4);
        t.write(1, "One", "/cast Shard");
        assert(kept == "[shared 1]\nname = One\ntext = /cast Shard\n");
        t.drag(cell(1), slot(10));
        assert(t.fight.bar[10].macro_ == 1 && t.fight.screen.slots[10].name == "One");
        assert(t.fight.screen.slots[10].picture == t.fight.screen.slots[0].picture);
        t.click(close);
        assert(!t.fight.display.macros.isOpen);
        t.tap(Key.tab);
        t.run(3);
        t.tap(Key.minus);
        t.run(20);
        assert(t.growths < 4);
    }
}

unittest // A mistake is refused with its line, and what was written stays until it is right. Undo brings back what is kept.
{
    auto t = new Table(false);
    auto macros = { return t.fight.display.macros.macros; };
    t.open();
    t.write(37, "Mine", "/cast Shard\n/cast Baem");
    assert(!macros().at(caster, 37).name.length);
    t.click(cell(2));               // stays where it is, for the same reason
    t.click(textField);
    foreach (_; 0 .. 4)
        t.type("\b");
    t.type("beam");
    t.click(cell(2));               // now it is kept on the way
    assert(macros().at(caster, 37).text == "/cast Shard\n/cast beam" && !macros().at(melee, 37).name.length);
    t.click(cell(37));
    t.click(textField);
    t.type("x");
    t.click(undo);
    t.click(save);
    assert(macros().at(caster, 37).text == "/cast Shard\n/cast beam");
    // Dash has its own key, and a macro of the melee is no mistake in what everybody shares.
    t.write(3, "Dash", "/cast Dash");
    assert(!macros().at(caster, 3).name.length);
    t.click(undo);
    t.write(4, "Other", "/cast Impale");
    assert(macros().at(caster, 4).name == "Other");
    t.write(38, "Other", "/cast Impale");
    assert(!macros().at(caster, 38).name.length);
}

unittest // Escape leaves the field, then closes the window. A deleted macro leaves the bar.
{
    auto t = new Table(false);
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    auto bars = barsOf(looks, content);
    string kept;
    bars.store = (text) { kept = text; };
    t.fight.useBars(bars, macrosOf(looks, content));
    t.open();
    t.write(5, "Gone", "/cast Shard");
    t.drag(cell(5), slot(10));
    t.click(textField);
    t.tap(Key.escape);
    assert(t.fight.display.macros.isOpen);
    t.click(cell(5));
    assert(kept.canFind("macro 5"));
    t.click(remove);
    assert(!t.fight.bar[10] && kept.length && !kept.canFind("macro 5"));
    t.tap(Key.escape);
    assert(!t.fight.display.macros.isOpen);
}

unittest // One press uses one ability of those that share the global cooldown: the first that can be used.
{
    enum text = "[shared 1]\nname = a\ntext = /cast Beam\ntext = /cast Shard\n";
    enum bars = "living_weapon_caster = macro 1, living_weapon_beam";
    auto t = new Table(false, 10, bars, text);
    auto fight = t.fight;
    t.tap(Key.tab);
    t.run(3);
    t.tap(Key.digit1);
    t.run(10);
    assert(fight.screen.player.cast_.name == "Beam" && fight.screen.player.power == 4);
    t.run(150);                  // 2.5 s: the Beam is out, and waits 8 s for the next
    const before = fight.screen.player.power;
    assert(!fight.screen.player.cast_.active && fight.screen.slots[1].cooldownLeft > 3);
    t.tap(Key.digit1);
    t.run(10);
    assert(!fight.screen.player.cast_.active && fight.screen.player.power < before);
}

unittest // Both could be used, but the second one neither now nor after the global cooldown.
{
    auto t = new Table(false, 10, "living_weapon_caster = macro 1", "[shared 1]\nname = a\ntext = /cast Infest\ntext = /cast Shard\n");
    t.tap(Key.tab);
    t.run(3);
    const before = t.growths, health = t.fight.screen.target.health;
    t.tap(Key.digit1);
    t.run(120);
    assert(t.fight.screen.target.auras.length == 1 && t.growths >= before - 1 && t.fight.screen.target.health == health);
}

unittest // Conditions: with Control at the focus, which the target survives. A stopped cast makes way for another in the same press.
{
    enum text = "[shared 1]\nname = a\ntext = /cast [mod:ctrl,@focus,harm] Shard; [nomod] Beam\n"
        ~ "[shared 2]\nname = b\ntext = /stopcasting\ntext = /cast Harden\n[shared 3]\nname = c\ntext = /focus\ntext = /target player\n"
        ~ "[shared 4]\nname = d\ntext = /target [@focus]\n";
    enum bars = "living_weapon_caster = macro 1, macro 2, macro 3, macro 4";
    foreach (delayed; [false, true])
    {
        auto t = new Table(delayed, 10, bars, text);
        auto pair = t.pair;
        auto fight = t.fight;
        void tap(Key key)
        {
            t.tap(key);
            t.run(15);
        }
        tap(Key.tab);
        const beam = fight.screen.slots[0].picture;
        tap(Key.digit3);
        assert(!fight.screen.target.hostile && fight.screen.focus.hostile);
        pair.key(0, Key.leftControl);
        assert(fight.screen.slots[0].picture != beam);
        const health = fight.screen.focus.health;
        tap(Key.digit1);
        pair.key(0, Key.leftControl, false);
        t.run(90);
        assert(fight.screen.focus.health < health && !fight.screen.target.hostile);
        tap(Key.digit4);
        assert(fight.screen.target.hostile);
        tap(Key.digit1);
        assert(fight.screen.player.cast_.name == "Beam");
        tap(Key.digit2);
        assert(!fight.screen.player.cast_.active);
        bool hardened;
        foreach (ref aura; fight.screen.player.auras)
            hardened |= aura.picture == fight.screen.slots[1].picture;
        assert(hardened);
    }
}
