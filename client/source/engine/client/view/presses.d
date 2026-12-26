/// Which words fly up over whoever stops an ability: at most one for each press.
module engine.client.view.presses;

import engine.client.view.moves : Moves;
import engine.game.defs : AuraKind, SpellId;
import engine.game.events : Damaged, landed, Outcome;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import std.algorithm : canFind, filter;
import std.array : array;

/// Is it shown as a word, such as Immune, and not as a number?
package bool isWord(const ref Damaged result) pure nothrow @nogc
{
    return !result.outcome.landed || result.amount + result.overkill == 0 && result.absorbed > 0;
}

/// One spell sets another off, at once or later.
package struct Link
{
    SpellId whole, part;
}

/// Ours. WoW says it again for each missile and each tick (CGUnit_C::AddWorldText).
package struct Presses
{
    private enum float again = 3.5f;    /// seconds without a word from what ticks on by itself: more than the 3 between two ticks
    private enum float flies = 0.6f;    /// how long a word can be read, worldtext.d

    private static struct Press
    {
        UnitId source;
        SpellId spell;
    }

    private static struct Told
    {
        Press press;
        UnitId target;
        SpellId spell;
        bool word;                      /// it was one, or was one before in this press
        float age = 0;
    }

    private const(Link)[] links;
    private Press[] presses;            /// all that somebody has launched themselves, the last one last
    private Told[] told;                /// over whom something came, since the press if there was one

    this(const(Link)[] links)
    {
        this.links = links;
    }

    this(const Rules rules)
    {
        Link[] all;
        void add(SpellId whole, SpellId part)
        {
            if (part && part != whole && !all.canFind(Link(whole, part)))
                all ~= Link(whole, part);
        }
        foreach (ref row; rules.tables.effects)
            if (row.aura != AuraKind.overrides)
                add(row.spell, row.triggerSpell);
        foreach (ref proc; rules.tables.procs)
            add(proc.spell, proc.trigger);
        foreach (ref zone; rules.tables.zones)
            foreach (part; [zone.enemySpell, zone.litSpell, zone.endSpell, zone.restSpell, zone.touchSpell, zone.crossSpell, zone.useSpell])
                add(zone.spell, part);
        this(all);
    }

    void launched(UnitId source, SpellId spell)
    {
        const press = Press(source, spell);
        presses = presses.filter!(one => one != press).array ~ press;
        told = told.filter!(one => one.press != press).array;
    }

    /// Those of the results that are shown now. A number always is, and it comes before a word of the same moment.
    const(Damaged)[] shown(const(Damaged)[] results, float seconds)
    {
        foreach (ref one; told)
            one.age += seconds;
        size_t left_;
        foreach (one; told)             // in its place: this runs in every picture
            if (one.age < again || presses.canFind(one.press))
                told[left_++] = one;
        told = told[0 .. left_];
        told.assumeSafeAppend();
        foreach (ref result; results)
            if (result.spell && !result.periodic && !isWord(result))
                tell(result, false);
        const(Damaged)[] left;
        foreach (ref result; results)
            if (!isWord(result) || !result.spell || (result.periodic ? result.outcome.landed : speaks(result)))
                left ~= result;
        return left;
    }

    private bool speaks(const ref Damaged result)
    {
        bool known;
        const press = pressOf(result, known);
        bool says = true;
        foreach (ref one; told)
        {
            if (one.press.source != result.source || one.target != result.target)
                continue;
            const same = one.spell == result.spell;
            if (one.press == press && (one.word || same || one.age < float.min_normal))
                says = false;           // what a press sets off is part of it, also two seconds later
            else if (!known && one.age < (same ? again : one.word ? flies : float.min_normal))
                says = false;
        }
        tell(result, says);
        return says;
    }

    private void tell(const ref Damaged result, bool word)
    {
        bool known;
        const press = pressOf(result, known);
        foreach (ref one; told)
            if (one.press == press && one.target == result.target && one.spell == result.spell)
            {
                one.word |= word;
                one.age = 0;
                return;
            }
        told ~= Told(press, result.target, result.spell, word);
    }

    /// The last press that sets this off. If none is known to, the last one at all: a talent has added it, or it goes on by itself.
    private Press pressOf(const ref Damaged result, out bool known) const
    {
        auto last = Press(result.source, result.spell);
        bool found;
        foreach_reverse (press; presses)
        {
            if (press.source != result.source)
                continue;
            if (sets(press.spell, result.spell))
            {
                known = true;
                return press;
            }
            if (!found)
                last = press;
            found = true;
        }
        return last;
    }

    /// Is this the spell itself, or something that it sets off, or that one in its turn?
    private bool sets(SpellId whole, SpellId part) const
    {
        auto all = [whole];
        for (size_t i; i < all.length; ++i)         // the list grows meanwhile
        {
            if (all[i] == part)
                return true;
            foreach (ref link; links)
                if (link.whole == all[i] && !all.canFind(link.part))
                    all ~= link.part;
        }
        return false;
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
            one.press.source = moves.now(one.press.source);
            one.target = moves.now(one.target);
            if (one.press.source && one.target)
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

    auto presses = Presses([Link(other, blast)]);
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
    // two seconds after its press hurt comes its blast. That says it once, though another press came between
    presses.launched(me, volley);
    assert(presses.shown([stopped(first, blast)], 2).length == 1);
    presses.launched(me, volley);
    assert(!presses.shown([stopped(first, blast)], 2).length);
    // whoever stopped the press itself hears nothing of its blast, and the next press begins anew
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other)], 1).length == 1 && !presses.shown([stopped(first, blast)], 2).length);
    presses.launched(me, other);
    assert(presses.shown([stopped(first, blast)], 2).length == 1);
    // what no press is known to set off belongs to the last one. It says it once, and never after a number of its own
    foreach (hurts; [false, true])
    {
        presses.launched(me, other);
        assert(presses.shown([hurt(first, other)], 1).length == 1);
        if (hurts)
            assert(presses.shown([hurt(first, pulse)], 4).length == 1);
        foreach (i; 0 .. 5)
            assert(presses.shown([stopped(first, pulse)], 4).length == (!hurts && i == 0));
    }
    presses.launched(me, other);
    assert(presses.shown([stopped(first, other)], 1).length == 1);
    // blows of a weapon always say it
    assert(presses.shown([stopped(first, SpellId.init), stopped(first, SpellId.init)], 1).length == 2);
    // the enemies change places in the list
    presses.arrange(Moves([me, second, first]));
    assert(!presses.shown([stopped(second, other)], 1).length && presses.shown([stopped(first, other)], 1).length == 1);
}

unittest // On the real rows: what a place does at its end belongs to the press that laid it down, to the one it holds and to all others
{
    import engine.assets.content : Content;
    import engine.game.defs : Tables;

    const rules = new Rules(Content.named("..", "free").load!Tables);
    const presses = Presses(rules);
    uint rests;
    foreach (ref zone; rules.tables.zones)
    {
        assert(!zone.endSpell || presses.sets(zone.spell, zone.endSpell));
        assert(!zone.restSpell || presses.sets(zone.spell, zone.restSpell));
        rests += zone.restSpell != SpellId.init;
    }
    assert(rests);
}
