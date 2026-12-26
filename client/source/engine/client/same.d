/// The lists that a screen is told, made anew in every picture and mostly the same as in the last one: a game goes on in steps, and pictures come more often.
/// Whoever was given a list may keep it, so a list is never written again. One that says the same is handed out once more.
module engine.client.same;

import engine.uimodel.views : AuraView, ControlView, PlateView, ScreenView, UnitView;

package struct Same(T)
{
    private T[] making;                 /// always in the same memory
    private T[][] last;                 /// by its owner

@safe:

    /// Empty, to be filled and then kept, before the next one is begun.
    T[] room()
    {
        making.length = 0;
        () @trusted { making.assumeSafeAppend; }();
        return making;
    }

    T[] keep(size_t owner, T[] made)
    {
        making = made;
        if (last.length <= owner)
            last.length = owner + 1;
        if (last[owner] != made)
            last[owner] = made.dup;
        return last[owner];
    }
}

/// Those of every unit, and those of the whole screen.
package struct Lists
{
    Same!ControlView controls, vows, cooldowns, watched;
    Same!AuraView auras;
    Same!UnitView friends, enemies;
    Same!PlateView plates;

    /// The three of the whole screen, when nothing more is put into them.
    void keep(ref ScreenView screen) @safe
    {
        screen.friends = friends.keep(0, screen.friends);
        screen.enemies = enemies.keep(0, screen.enemies);
        screen.plates = plates.keep(0, screen.plates);
    }
}

unittest // The same content is the same list, for each owner. Another content is a new one, and the old one still says what it said
{
    Same!int all;
    int[] made(int[] those)
    {
        auto list = all.room;
        foreach (one; those)
            list ~= one;
        return list;
    }
    auto first = all.keep(1, made([1, 2, 3])), other = all.keep(0, made([1, 2, 3]));
    assert(all.keep(1, made([1, 2, 3])) is first && other !is first && other == first);
    auto second = all.keep(1, made([1, 5]));
    assert(second == [1, 5] && first == [1, 2, 3] && other == [1, 2, 3]);
    assert(!all.keep(1, all.room).length && second == [1, 5]);
}
