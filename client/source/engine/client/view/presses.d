/// Which words fly up over whoever stopped an ability. One press never says two things over the same enemy.
module engine.client.view.presses;

import engine.client.view.moves : Moves;
import engine.game.defs : SpellId;
import engine.game.events : Damaged, landed, Outcome;
import engine.game.unit : UnitId;
import std.algorithm : canFind, countUntil, remove;

/// Is it shown as a word, such as Immune, and not as a number?
package bool isWord(const ref Damaged result) pure nothrow @nogc
{
    return !result.outcome.landed || result.amount + result.overkill == 0 && result.absorbed > 0;
}

/// Ours. WoW says it again for each missile and each tick (CGUnit_C::AddWorldText).
package struct Presses
{
    private static struct Press
    {
        UnitId source;
        SpellId spell;
        UnitId[] told;          /// over whom something of it has flown up
    }

    private Press[] presses;    /// the last of each unit with each spell, the newest at the end

    void launched(UnitId source, SpellId spell)
    {
        const old = presses.countUntil!(p => p.source == source && p.spell == spell);
        if (old >= 0)
            presses = presses.remove(old);
        presses ~= Press(source, spell);
    }

    /// Those of the results that are shown. A number always is, and it comes before a word of the same moment.
    const(Damaged)[] shown(const(Damaged)[] results)
    {
        foreach (ref result; results)
            if (result.spell && !result.periodic && !isWord(result))
                tell(result);
        const(Damaged)[] left;
        foreach (ref result; results)
            if (!isWord(result) || !result.spell || (result.periodic ? result.outcome.landed : tell(result)))
                left ~= result;
        return left;
    }

    /// Is it the first of its press over this target? What no press of its own set off belongs to the last press of whoever did it.
    private bool tell(const ref Damaged result)
    {
        Press* of;
        foreach (ref press; presses)
            if (press.source == result.source && (press.spell == result.spell || !of || of.spell != result.spell))
                of = &press;
        if (!of)
            return true;
        if (of.told.canFind(result.target))
            return false;
        of.told ~= result.target;
        return true;
    }

    void arrange(const Moves moves)
    {
        Press[] left;
        foreach (ref press; presses)
        {
            const source = moves.now(press.source);
            if (!source)
                continue;
            UnitId[] told;
            foreach (unit; press.told)
                if (const now = moves.now(unit))
                    told ~= now;
            left ~= Press(source, press.spell, told);
        }
        presses = left;
    }
}

unittest // Six missiles at one enemy who is immune say it once, and the next press again. An area says it over each. A tick never does, and a number leaves no room for a word
{
    enum me = UnitId(1), first = UnitId(2), second = UnitId(3), volley = SpellId(7), other = SpellId(8), rider = SpellId(9);
    Damaged stopped(UnitId target, SpellId spell, bool periodic = false)
    {
        Damaged result = {source: me, target: target, spell: spell, outcome: Outcome.immune, periodic: periodic};
        return result;
    }
    Damaged hurt(UnitId target, SpellId spell)
    {
        Damaged result = {source: me, target: target, spell: spell, amount: 5};
        return result;
    }

    Presses presses;
    presses.launched(me, volley);
    size_t words;
    foreach (_; 0 .. 6)
        words += presses.shown([stopped(first, volley)]).length;
    assert(words == 1);
    assert(presses.shown([stopped(second, volley)]).length == 1);
    // another press flies at the same time, and has its own word
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other), stopped(first, volley)]).length == 1);
    presses.launched(me, volley);
    assert(presses.shown([stopped(first, volley)]).length == 1);
    assert(!presses.shown([stopped(first, volley, true)]).length);
    // the hold was refused, whatever comes first, but the blow hurt. And so did what the blow set off
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other), hurt(first, other)]) == [hurt(first, other)]);
    assert(!presses.shown([stopped(first, rider)]).length);
    // blows of a weapon always say it
    assert(presses.shown([stopped(first, SpellId.init), stopped(first, SpellId.init)]).length == 2);
    // the enemies change places in the list
    presses.arrange(Moves([me, second, first]));
    assert(!presses.shown([stopped(second, other)]).length && presses.shown([stopped(first, other)]).length == 1);
}
