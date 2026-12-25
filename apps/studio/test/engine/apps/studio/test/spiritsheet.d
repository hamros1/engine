/// The window of the spirits: the same clicks as a player, and what the server keeps after them.
module engine.apps.studio.test.spiritsheet;

import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.yard : Yard;
import engine.client.spiritwindow : SpiritWindow;
import engine.core.input : Key;
import engine.game.defs : TalentId;
import engine.uimodel.spirits : CardKind;
import std.algorithm : canFind, countUntil, filter, map, sort;
import std.array : array;
import std.conv : text;

private enum uint echo = 101, longArm = 103, patience = 104, hunger = 105, crackedMask = 106, feint = 114, circle = 123, bare = 125, standing = 13;       // talents

// The window is 880 by 624, with its middle 50 over that of the screen. The other leaves are as wide and begin at the same height.
package float[2] at(float x, float y)
{
    return [800 + (x - 440) * unit, 450 + (y - 312 - 50) * unit];
}

/// The names at its head: 72 wide each, from 186.
package float[2] leaf(int n)
{
    return at(186 + 72 * n + 36, 19);
}

/// The attack spirits are the first row: 340 from the left, each 88 wide, their pictures 38 high at 68 from the top. The control spirits are the second, and the borrowed ones the third or fourth
private float[2] attack(int n)
{
    return at(340 + 44 + 88 * n, 68 + 19);
}

/// Three beside each other, 176 by 36, from 340 and 404 on
package float[2] vow(int n)
{
    return at(340 + 86 + 176 * (n % 3), 404 + 17 + 36 * (n / 3));
}

package enum float[2] takeIt = [24 + 75, 624 - 16 - 14];

unittest // N opens it. A click puts one in, a click on its socket takes it out, the points count, and nothing holds before Take it. On missions ordinary vows are open and spirits not
{
    foreach (slow; [false, true])
    {
        auto table = new Table(slow, turned: true, yard: Yard.empty);
        const wait = slow ? 40 : 20;
        auto hud = table.fight.play.presentation.hud;
        auto sheet() => hud.windows.spirits;
        auto view() => table.fight.screen.spirits;
        ref kept() => table.pair.connections[0].client.whole;
        void take()
        {
            table.click(at(takeIt[0], takeIt[1]));
            table.run(wait);
        }
        uint[] inSockets() => __traits(getMember, sheet, "put")[0][].dup;
        table.tap(Key.n);
        assert(hud.talents.isOpen && !sheet.isOpen);
        table.click(leaf(2));
        table.run(2);
        assert(sheet.isOpen && !hud.talents.isOpen && view.there && !view.inMatch && view.bothGrounds && view.here == 0, text(view.there, view.inMatch));
        const(uint)[] row;
        foreach (ref card; view.cards)
            if (card.kind == CardKind.attack)
                row ~= card.talent;
        int place(uint which) { return cast(int) row.countUntil(which); }
        assert(row.canFind(echo) && !view.cards.canFind!(card => card.title == "Shed Skin"));      // nobody borrows from themselves
        void put(uint which) { table.click(attack(place(which))); }
        put(echo);                              // 2 of 12
        const under = attack(place(crackedMask));
        table.click([under[0], under[1] + 32 * unit]);      // its name, 42 to 62 under the upper edge of the picture. 6
        put(hunger);                            // 9
        put(longArm);                           // 11
        put(patience);                          // would be 13
        const vows = view.cards.filter!(card => card.kind == CardKind.vow).map!(card => card.talent).array;
        assert(!kept.matches.length && vows.length >= 10);
        take();
        assert(!kept.failure && kept.matches == [echo, longArm, hunger, crackedMask] && !kept.missions.length, text(kept));
        assert(inSockets == [echo, crackedMask, hunger, longArm, 0, 0], text(inSockets));      // each where it was put
        // A vow that pays 4 makes room for it
        const which = cast(int) vows.countUntil(bare);
        table.click(vow(which));
        put(patience);
        take();
        assert(!kept.failure && kept.matches == [echo, longArm, patience, hunger, crackedMask, bare], text(kept, " ", which));
        assert(table.fight.screen.goods.sockets.length == 5);
        // Without it the spirits are 1 too dear, and nothing can be confirmed. The first socket holds Echo, and is empty after a click: nobody moves up
        table.click(vow(which));
        take();
        assert(kept.matches.length == 6);
        table.click(at(16 + 0.07f * 220, 68 + 0.10f * 341));
        assert(inSockets == [0, crackedMask, hunger, longArm, patience, 0], text(inSockets));
        take();
        assert(!kept.failure && kept.matches == [longArm, patience, hunger, crackedMask], text(kept));
        const shown = sheet.arranged(table.fight.screen.goods.sockets);
        assert(shown.length == 6 && !shown[0].spell && shown[1].spell == 506 && !shown[5].spell);      // the window of the character shows the same
        // Slash is not wound up, and Bone Forest is aimed at the ground: Feint would do nothing for this spec
        assert(view.cards.canFind!(card => card.talent == feint && card.noUse.length) && !view.cards.canFind!(card => card.talent == echo && card.noUse.length));
        // One that is ready: a click puts all of it in the place of what was chosen
        table.click(at(24 + 102, 516 + 9));
        take();
        assert(view.ready.length == 3 && !kept.failure && kept.matches.dup.sort.array == view.ready[0].talents.dup.sort.array, text(kept));
        // Two that fit have no name before they have worked
        assert(view.pairs.length == 4 && !view.pairs.canFind!(pair => pair.title.length));
        sheet.choose(0, [longArm, patience, hunger, crackedMask]);
        table.run(wait);
        // The other ground: no spirit is earned yet, but an ordinary vow is everybody's
        table.click(at(464 + 206 + 100, 32));
        assert(sheet.onGround == 1);
        put(echo);
        take();
        assert(!kept.missions.length);
        table.click(vow(cast(int) vows.countUntil(bare)));
        take();
        assert(!kept.missions.length);
        table.click(vow(cast(int) vows.countUntil(standing)));
        take();
        assert(kept.missions == [standing] && kept.matches == [standing, longArm, patience, hunger, crackedMask], text(kept));     // an ordinary vow is sworn for both
        // The other leaves lie in the same place, one at a time, and N opens the one that was seen last
        table.click(leaf(1));
        assert(hud.windows.natures.isOpen && !sheet.isOpen && !hud.talents.isOpen);
        table.click(leaf(0));
        assert(!hud.windows.natures.isOpen && !sheet.isOpen && hud.talents.isOpen);
        table.click(leaf(2));
        assert(sheet.isOpen && !hud.talents.isOpen);
        table.tap(Key.n);
        assert(!sheet.isOpen && !hud.talents.isOpen);
        table.tap(Key.n);
        assert(sheet.isOpen && !hud.windows.natures.isOpen && !hud.talents.isOpen);
        table.tap(Key.escape);
        assert(!sheet.isOpen);
        // The server refuses 14 points of 12, as from an equipment set. The window is closed, so the red line says so
        sheet.choose(0, [echo, longArm, patience, hunger, crackedMask, 107]);
        table.run(wait);
        assert(kept.matches.length == 5 && view.refusals == 1 && view.refusal, text(kept, " ", view.refusal));
        assert(__traits(getMember, __traits(getMember, hud, "errors"), "message") == "Nothing was changed. It costs more points than you have.");
        // The Half Mask of the class and the Cracked Mask do the same: whoever wears the one cannot have the other
        const technique = TalentId(79);
        assert(table.fight.screen.talents.canFind!(row => row.options.canFind!(one => one.talent == 79 && one.closed)));
        table.pair.connections[0].swear(technique);
        table.run(wait);
        assert(!table.fight.play.world.unit(table.fight.play.own).talents.canFind(technique));
    }
}

unittest // A borrowed button stands in the book of whoever wears the spirit and lies on the first free place of the bar, once
{
    auto table = new Table(false, turned: true, yard: Yard.empty);
    auto play = table.fight.play;
    const spell = play.world.rules.talent(TalentId(circle)).spell;
    bool isInBook() => table.fight.screen.book.canFind!(entry => entry.spell == spell.value);
    assert(!isInBook && !play.bar[].canFind!(place => place.spell == spell));
    const free = play.bar[].countUntil!(place => !place);
    play.presentation.hud.windows.spirits.choose(0, [circle]);
    table.run(20);
    assert(isInBook && play.bar[free].spell == spell);
    play.bar[free] = typeof(play.bar[free]).init;           // the player takes it away
    table.run(20);
    assert(!play.bar[].canFind!(place => place.spell == spell));
    play.presentation.hud.windows.spirits.choose(0, null);
    table.run(20);
    assert(!isInBook);
}
