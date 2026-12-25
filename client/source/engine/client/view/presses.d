/// Which words fly up over whoever stops an ability: one for each blow that comes as a thing of its own, and never two at the same moment.
module engine.client.view.presses;

import engine.client.view.moves : Moves;
import engine.game.defs : SpellId;
import engine.game.events : Damaged, landed, Outcome;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import std.algorithm : canFind, filter, map;
import std.array : array;

/// Is it shown as a word, such as Immune, and not as a number?
package bool isWord(const ref Damaged result) pure nothrow @nogc
{
    return !result.outcome.landed || result.amount + result.overkill == 0 && result.absorbed > 0;
}

/// Ours. WoW says it again for each missile and each tick (CGUnit_C::AddWorldText).
package struct Presses
{
    private enum float again = 3.5f;    /// seconds without a word from what ticks on by itself: more than the 3 between two ticks
    private enum float flies = 0.6f;    /// how long a word can be read, worldtext.d

    private static struct Told
    {
        UnitId source, target;
        SpellId spell;
        bool isWord;
        float age = 0;
    }

    private static struct Press
    {
        UnitId source;
        SpellId spell;
    }

    private const(SpellId)[] blasts;    /// what a place does once, when its time is over. It never ticks
    private Press[] presses;            /// all that somebody has launched themselves
    private Told[] told;                /// over whom something flew up, since the press if there was one

    this(const(SpellId)[] blasts)
    {
        this.blasts = blasts;
    }

    this(const Rules rules)
    {
        this(rules.tables.zones.map!(zone => zone.endSpell).filter!(spell => spell != SpellId.init).array);
    }

    void launched(UnitId source, SpellId spell)
    {
        if (!presses.canFind(Press(source, spell)))
            presses ~= Press(source, spell);
        told = told.filter!(one => one.source != source || one.spell != spell).array;
    }

    /// Those of the results that are shown now. A number always is, and it comes before a word of the same moment.
    const(Damaged)[] shown(const(Damaged)[] results, float seconds)
    {
        foreach (ref one; told)
            one.age += seconds;
        told = told.filter!(one => one.age < again || presses.canFind(Press(one.source, one.spell))).array;
        foreach (ref result; results)
            if (result.spell && !result.periodic && !isWord(result))
                tell(result);
        const(Damaged)[] left;
        foreach (ref result; results)
            if (!isWord(result) || !result.spell || (result.periodic ? result.outcome.landed : speaks(result)))
                left ~= result;
        return left;
    }

    private bool speaks(const ref Damaged result)
    {
        scope (exit)
            tell(result);
        const pressed = presses.canFind(Press(result.source, result.spell));
        foreach (ref one; told)
            if (one.source == result.source && one.target == result.target)
            {
                const same = one.spell == result.spell;
                if (same && (pressed || !blasts.canFind(result.spell)))
                    return false;
                // What a press sets off at once is part of it. What comes later, such as a blast after two seconds, is a blow of its own
                if (!pressed && one.age < (one.isWord || same ? flies : float.min_normal))
                    return false;
            }
        return true;
    }

    private void tell(const ref Damaged result)
    {
        foreach (ref one; told)
            if (one.source == result.source && one.target == result.target && one.spell == result.spell)
            {
                one.age = 0;
                return;
            }
        told ~= Told(result.source, result.target, result.spell, isWord(result));
    }

    void arrange(const Moves moves)
    {
        Press[] pressed;
        foreach (press; presses)
            if (const source = moves.now(press.source))
                pressed ~= Press(source, press.spell);
        presses = pressed;
        Told[] left;
        foreach (one; told)
        {
            one.source = moves.now(one.source);
            one.target = moves.now(one.target);
            if (one.source && one.target)
                left ~= one;
        }
        told = left;
    }
}

unittest // Six missiles at one enemy who is immune say it once, and the next press again. An area says it over each. A tick never does, and a number leaves no room for a word
{
    enum me = UnitId(1), first = UnitId(2), second = UnitId(3), volley = SpellId(7), other = SpellId(8), rider = SpellId(9), blast = SpellId(10), pulse = SpellId(11);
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

    auto presses = Presses([blast]);
    presses.launched(me, volley);
    size_t words;
    foreach (_; 0 .. 6)
        words += presses.shown([stopped(first, volley)], 1).length;
    assert(words == 1);
    assert(presses.shown([stopped(second, volley)], 1).length == 1);
    // another press flies at the same time, and has its own word
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other), stopped(first, volley)], 1).length == 1);
    presses.launched(me, volley);
    assert(presses.shown([stopped(first, volley)], 1).length == 1);
    assert(!presses.shown([stopped(first, volley, true)], 1).length);
    // the hold was refused, whatever comes first, but the blow hurt. And so did what the blow set off
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other), stopped(first, rider), hurt(first, other)], 1) == [hurt(first, other)]);
    // two seconds after its press hurt comes a blast, which is another blow, and so is a second one. What hits every second from then on says it once
    assert(!presses.shown(null, 1).length);
    foreach (_; 0 .. 2)
        assert(presses.shown([stopped(first, blast)], 1).length == 1);
    foreach (i; 0 .. 5)
        assert(presses.shown([stopped(first, pulse)], 1).length == (i == 0));
    // and what comes while a word still flies says nothing: 0.5 s after it, but 0.7 s after it does
    presses = Presses([blast]);
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other)], 1).length == 1 && !presses.shown([stopped(first, blast)], 0.5f).length);
    presses = Presses([blast]);
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other)], 1).length == 1 && presses.shown([stopped(first, blast)], 0.7f).length == 1);
    // blows of a weapon always say it
    assert(presses.shown([stopped(first, SpellId.init), stopped(first, SpellId.init)], 1).length == 2);
    // the enemies change places in the list
    presses.arrange(Moves([me, second, first]));
    assert(!presses.shown([stopped(second, other)], 1).length && presses.shown([stopped(first, other)], 1).length == 1);
}
