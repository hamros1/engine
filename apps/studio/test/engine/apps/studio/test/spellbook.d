/// The spellbook and moving abilities, through the same windows as two players.
module engine.apps.studio.test.spellbook;

import engine.apps.studio.screen : barsOf;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.clicks : slot, Table, unit;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.client.bars : Bar, Bars, barWith;
import engine.client.macros : Macros;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.rules : Rules;
import std.array : replicate;

private enum melee = ClassId(3), caster = ClassId(4);
private enum float[2] sky = [800, 60];
private enum shard = SpellId(65), infest = SpellId(58), beam = SpellId(59);

/// Of the living weapon's caster: Shard, Infest; Beam, Open Core, Split Off; Burst, Pin, Tether, Swallow; Harden, Break Free; Lunge, Dash, Burrow. Two stand
/// side by side, so there are 5 headings of 22 and 8 rows of 38 under a head of 36, and 8 below: 458, 36 above the middle of the window's left side, 16
/// from the edge. Entries of 190 begin at 14, the icon is their first 34.
private float[2] entry(int i)
{
    static immutable int[2][14] places = [[1, 0], [1, 0], [2, 1], [2, 1], [2, 2], [3, 3], [3, 3], [3, 4], [3, 4], [4, 5], [4, 5], [5, 6], [5, 6], [5, 7]];
    static immutable int[14] columns = [0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0];
    return [(16 + 14 + 190 * columns[i] + 17) * unit, 450 + (-265 + 36 + 22 * places[i][0] + 38 * places[i][1] + 19) * unit];
}

private void move(Table t, float[2] at)
{
    InputEvent event = {kind: InputEvent.Kind.pointer, x: at[0], y: at[1]};
    assert(t.fight.handle(event));
}

private void drag(Table t, float[2] from, float[2] to)
{
    t.move(from);
    t.mouse(true, from);
    t.move(to);
    t.run(1);
    t.mouse(false, to);
    t.run(1);
}

unittest // From the book to an empty place. The key belongs to the place, the old one still works, and the change is kept.
{
    foreach (delayed; [false, true])
    {
        auto t = new Table(delayed);
        const content = Content.named("../..", "free");
        auto bars = barsOf(content.load!LookTables, content);
        string kept;
        bars.store = (text) { kept = text; };
        t.fight.useBars(bars, new Macros);
        t.tap(Key.p);
        t.drag(entry(0), slot(10));
        assert(t.fight.bar[0].spell == shard && t.fight.bar[10].spell == shard && !t.fight.display.carried.what.spell);
        assert(kept == "living_weapon_caster = living_weapon_shard, living_weapon_infest, living_weapon_beam, living_weapon_burst, living_weapon_pin, "
            ~ "living_weapon_harden, living_weapon_caster_lunge, living_weapon_open_core, living_weapon_break_free, living_weapon_tether, living_weapon_shard, living_weapon_swallow, living_weapon_split_off, -, -, living_weapon_burrow" ~ ", -".replicate(32) ~ "\n");
        t.tap(Key.tab);
        t.run(3);
        assert(t.growths == 4);
        t.tap(Key.minus);
        t.run(20);
        assert(t.growths < 4);
    }
}

unittest // Onto a full place: what lay there hangs on the pointer, and the next click puts it down. Nothing is cast on the way.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.tap(Key.p);
    t.drag(entry(2), slot(0));
    assert(t.fight.bar[0].spell == beam && t.fight.display.carried.what.spell == shard);
    t.click(slot(10));
    assert(t.fight.bar[10].spell == shard && !t.fight.display.carried.what.spell);
    // The same one onto itself stays, and the pointer is empty.
    t.drag(entry(2), slot(0));
    assert(t.fight.bar[0].spell == beam && !t.fight.display.carried.what.spell);
    t.run(20);
    assert(t.growths == 4 && t.fight.screen.hasTarget && !t.fight.screen.player.cast_.active);
}

unittest // From the bar only with Shift. In the world it is gone, and that click selects nobody.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.drag(slot(1), sky);
    assert(t.fight.bar[1].spell == infest);
    t.pair.key(0, Key.leftShift);
    t.drag(slot(1), slot(10));
    assert(!t.fight.bar[1].spell && t.fight.bar[10].spell == infest);
    t.drag(slot(10), sky);
    assert(!t.fight.bar[10].spell && t.fight.screen.hasTarget && !t.fight.wantsMouse);
    // Shift without moving is a click.
    t.click(slot(0));
    t.pair.key(0, Key.leftShift, false);
    t.run(20);
    assert(t.growths < 4 && t.fight.bar[0].spell == shard);
}

unittest // A click in the book uses the ability. Dash has its own key: it can neither be used nor taken from there.
{
    auto t = new Table(false);
    t.tap(Key.tab);
    t.tap(Key.p);
    assert(t.fight.screen.book.length == 14 && t.fight.screen.book[12].title == "Dash" && t.fight.screen.book[12].ownKey);
    t.drag(entry(12), slot(10));
    t.click(entry(12));
    assert(!t.fight.bar[10].spell && !t.fight.display.carried.what.spell);
    // Burrow is a talent that nobody has chosen here: the same
    assert(t.fight.screen.book[13].title == "Burrow" && t.fight.screen.book[13].missing);
    t.drag(entry(13), slot(10));
    t.click(entry(13));
    assert(!t.fight.bar[10].spell && !t.fight.display.carried.what.spell);
    t.click(entry(0));
    t.run(20);
    assert(t.growths < 4);
}

unittest // Escape empties the pointer, then closes the book, then clears the target. The menu opens the book too.
{
    auto t = new Table(false);
    bool open() { size_t none; return t.fight.display.spotAt(entry(0)[0], entry(0)[1]).kind != t.fight.display.spotAt(sky[0], sky[1]).kind; }
    t.tap(Key.tab);
    t.tap(Key.p);
    assert(open);
    t.drag(entry(2), slot(0));
    t.tap(Key.escape);
    assert(open && !t.fight.display.carried.what.spell);
    t.tap(Key.escape);
    assert(!open && t.fight.screen.hasTarget);
    t.tap(Key.escape);
    assert(!t.fight.screen.hasTarget);
    t.tap(Key.escape);
    t.click([800, 450 - 108 * unit]);
    assert(open);
    t.tap(Key.p);
    assert(!open);
}

unittest // The window loses the keyboard in the middle of a drag. The ability is not lost: the next click puts it down.
{
    auto t = new Table(false);
    t.pair.key(0, Key.leftShift);
    t.move(slot(1));
    t.mouse(true, slot(1));
    t.move(slot(5));
    t.fight.handle(InputEvent(InputEvent.Kind.focusLost));
    assert(t.fight.display.carried.what.spell == infest);
    t.run(1);
    t.click(slot(10));
    assert(t.fight.bar[10].spell == infest && !t.fight.bar[1].spell);
}

unittest // The player's own bar is there when a match on the server begins. It is older than the second row, so what it lacks is added: Infest, whose place is taken, in the first free one.
{
    auto pair = new Pair(false, caster, melee, 10, "free", ownBars: "living_weapon_caster = living_weapon_beam, living_weapon_shard");
    assert(pair.windows[0].bar[0].spell == beam && pair.windows[0].bar[1].spell == shard && pair.windows[0].bar[2].spell == infest);
    assert(pair.windows[1].bar[0].spell == SpellId(53));
}

unittest // Abilities of another class, or that have no place, are left out of a kept bar.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const rules = new Rules(content.load!Tables);
    auto bars = barsOf(looks, content);
    bars.load("living_weapon_melee = living_weapon_shard, living_weapon_dash, living_weapon_melee_training, living_weapon_slash");
    const Bar bar = bars.of(melee, 80, barOf(looks, melee), rules, new Macros);
    assert(!bar[0] && !bar[1] && !bar[2] && bar[3].spell == SpellId(53));
    assert(bars.of(caster, 80, barOf(looks, caster), rules, new Macros) == barWith(barOf(looks, caster)));
}
