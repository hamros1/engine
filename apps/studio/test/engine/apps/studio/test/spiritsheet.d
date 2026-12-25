/// The window of the spirits: the same clicks as a player, and what the server keeps after them.
module engine.apps.studio.test.spiritsheet;

import engine.apps.studio.test.clicks : Table, unit;
import engine.apps.studio.test.yard : Yard;
import engine.client.spiritwindow : SpiritWindow;
import engine.core.input : Key;
import engine.uimodel.spirits : CardKind;
import std.algorithm : canFind, count, countUntil, filter, map;
import std.array : array;
import std.conv : text;

private enum uint echo = 101, longArm = 103, patience = 104, hunger = 105, halfMask = 106, bare = 125;       // talents

// The window is 720 by 500 in the middle of the screen
private float[2] at(float x, float y)
{
    return [800 + (x - 360) * unit, 450 + (y - 250) * unit];
}

/// The attack spirits are the first row, its middle 65 from the top and each 75 further. The vows are 41 apart, 355 from the top
private float[2] attack(int n)
{
    return at(287.5f + 75 * n, 65);
}

private float[2] vow(int n)
{
    return at(271 + 41 * n, 355);
}

unittest // N opens it. A click puts one in, a click on its socket takes it out, the points count, and nothing holds before Take it. A set for missions is closed
{
    foreach (slow; [false, true])
    {
        auto table = new Table(slow, turned: true, yard: Yard.empty);
        const wait = slow ? 40 : 20;
        auto hud = table.fight.play.presentation.hud;
        auto sheet() => hud.windows.spirits;
        auto view() => table.fight.screen.spirits;
        ref kept() => table.pair.connections[0].client.whole;
        table.tap(Key.n);
        table.run(2);
        assert(sheet.isOpen && view.there && !view.inMatch && view.bothGrounds && view.here == 0, text(view.there, view.inMatch));
        const(uint)[] row;
        foreach (ref card; view.cards)
            if (card.kind == CardKind.attack)
                row ~= card.talent;
        int place(uint which) { return cast(int) row.countUntil(which); }
        assert(row.canFind(echo) && !view.cards.canFind!(card => card.title == "Shed Skin"));      // nobody borrows from themselves
        void put(uint which) { table.click(attack(place(which))); }
        put(echo);                              // 2 of 12
        put(halfMask);                          // 6
        put(hunger);                            // 9
        put(longArm);                           // 11
        put(patience);                          // would be 13
        const vows = view.cards.count!(card => card.kind == CardKind.vow);
        assert(!kept.matches.length && vows >= 10);
        table.click(at(24 + 80, 500 - 16 - 14));
        table.run(wait);
        assert(!kept.failure && kept.matches == [echo, longArm, hunger, halfMask] && !kept.missions.length, text(kept));
        // A vow that pays 4 makes room for it
        const which = cast(int) view.cards.filter!(card => card.kind == CardKind.vow).map!(card => card.talent).array.countUntil(bare);
        table.click(vow(which));
        put(patience);
        table.click(at(24 + 80, 500 - 16 - 14));
        table.run(wait);
        assert(!kept.failure && kept.matches == [echo, longArm, patience, hunger, halfMask, bare], text(kept, " ", which));
        assert(table.fight.screen.goods.sockets.length == 5);
        // Without it the spirits are 1 too dear, and nothing can be confirmed. The first socket holds the first of the row
        table.click(vow(which));
        table.click(at(24 + 80, 500 - 16 - 14));
        table.run(wait);
        assert(kept.matches.length == 6);
        table.click(at(99, 48 + 0.09f * 306));
        table.click(at(24 + 80, 500 - 16 - 14));
        table.run(wait);
        assert(!kept.failure && kept.matches.length == 4 && !kept.matches.canFind(bare) && !kept.matches.canFind(row[0]), text(kept));
        // The other ground: nothing is earned yet, so nothing goes in
        table.click(at(516 + 96 + 48, 19));
        assert(sheet.onGround == 1 && view.closed[1]);
        put(echo);
        table.click(at(24 + 80, 500 - 16 - 14));
        table.run(wait);
        assert(!kept.missions.length);
        // The other leaf lies in the same place
        table.click(at(12 + 48, 19));
        assert(hud.windows.natures.isOpen && !sheet.isOpen);
        table.click(at(12 + 96 + 48, 19));
        assert(!hud.windows.natures.isOpen && sheet.isOpen);
        table.tap(Key.n);
        assert(!sheet.isOpen && !hud.talents.isOpen);
    }
}
