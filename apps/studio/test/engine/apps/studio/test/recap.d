/// The last seconds of a match, and where the player keeps the parts of the interface.
module engine.apps.studio.test.recap;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : slot, Table, unit;
import engine.apps.studio.test.livingweapon : duel, order, use;
import engine.apps.studio.test.keys : leave;
import engine.assets.content : Content;
import engine.client.recap : Recap;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.step : Command, step, StopAttack;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.views : RecapLine, RecapView;
import std.conv : text;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum pin = SpellId(61);

unittest // A Beam stopped by Lash, a Pin, then the end. The caster still had Harden, and hears of it only because they lost.
{
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    auto w = duel(caster, 1, melee);
    Recap[2] recaps;
    void pass(int steps, Command[] commands...)
    {
        foreach (i; 0 .. steps)
        {
            const events = step(w, i ? null : commands);
            foreach (n, ref recap; recaps)
            {
                foreach (ref event; events)
                    recap.heard(w, UnitId(cast(uint) n + 1), looks, event);
                recap.watch(w, UnitId(cast(uint) n + 1));
            }
        }
    }

    void hurt(int amount)
    {
        Hit hit = {source: two, target: one, amount: amount, schools: Schools(School.nature)};
        const before = w.events.length;
        apply(w, hit);
        foreach (n, ref recap; recaps)
            foreach (ref event; w.events[before .. $])
                recap.heard(w, UnitId(cast(uint) n + 1), looks, event);
    }

    hurt(50);
    pass(1);                                        // step 1: older than ten seconds at the end
    pass(500);
    pass(60, use(one, 59));                         // Beam begins in step 502
    pass(30, use(two, 57), order(two, StopAttack()));                         // Lash in step 562
    void pinned()
    {
        const before = w.events.length;
        trigger(w, w.unit(two), pin, one);
        foreach (n, ref recap; recaps)
            foreach (ref event; w.events[before .. $])
                recap.heard(w, UnitId(cast(uint) n + 1), looks, event);
    }
    pinned();                                       // Pin after step 591, 145 steps with a Control of 6
    pass(149);
    w.unit(one).health = 100;
    hurt(400);
    pass(1);                                        // step 741
    const lost = recaps[0].view(looks), won = recaps[1].view(looks);
    assert(recaps[0].isOver && !lost.won && !lost.draw && won.won);

    RecapLine[] of(const RecapView view, RecapLine.Kind kind)
    {
        RecapLine[] lines;
        foreach (line; view.lines)
            if (line.kind == kind)
                lines ~= line;
        return lines;
    }
    foreach (n, view; [lost, won])
    {
        const stopped = of(view, RecapLine.Kind.interrupted), held = of(view, RecapLine.Kind.held);
        assert(stopped.length == 1 && stopped[0].title == "Lash" && stopped[0].stopped == "Beam" && stopped[0].mine == (n == 1));
        assert(held.length == 1 && held[0].title == "Pin" && abs(held[0].amount - 145 / 60f) < 0.01f, text(held));
        assert(abs(stopped[0].before - held[0].before - 29 / 60f) < 1e-4);      // 29 steps apart
        assert(view.lines[$ - 1].before < 0.02f);                           // the match ends a step later
    }
    assert(lost.taken == 100 && won.dealt == 100 && !won.taken);
    assert(lost.unused == ["Harden"] && !won.unused.length);
}

unittest // A bleed is one line with its sum, at its last tick. What is older than ten seconds is gone.
{
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    auto w = duel(melee, 58);
    Recap recap;
    void pass(int steps, Command[] commands...)
    {
        foreach (i; 0 .. steps)
        {
            foreach (ref event; step(w, i ? null : commands))
                recap.heard(w, one, looks, event);
            recap.watch(w, one);
        }
    }
    pass(600, use(one, 54), order(one, StopAttack()));
    // 2,288 at once in step 1, and 5,408 in the steps 181, 361 and 541
    auto view = recap.view(looks);
    assert(view.lines.length == 2 && view.lines[0].amount == 2288);
    assert(view.lines[$ - 1].amount == 3 * 5408 && view.lines[$ - 1].title == "Rend" && view.lines[$ - 1].mine);
    pass(500);
    assert(recap.view(looks).lines.length == 1);
    pass(60);
    assert(!recap.view(looks).lines.length);
}

unittest // Online: it is said across the screen 0.8 s after the end, and the window comes after 3.2 s, for both.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(30);
        auto world = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        Hit hit = {source: two, target: one, amount: 1_000_000, schools: Schools(School.nature)};
        apply(world, hit);
        t.run(50);
        foreach (window; t.pair.windows)
            assert(!window.display.recap.isOpen);
        t.run(30);
        foreach (window; t.pair.windows)
            assert(!window.display.recap.isOpen && window.display.banner.shown == (window is t.pair.windows[0] ? "DEFEAT" : "VICTORY"));
        t.run(150);
        foreach (window; t.pair.windows)
            assert(window.display.recap.isOpen);
        assert(!t.pair.windows[0].display.recap.rating.length);         // it was for practice
    }
}

unittest // The action bar follows the pointer, works in its new place, stays in the window, and a right click puts it back.
{
    auto t = new Table(false);
    string kept;
    t.fight.display.places.store = (text) { kept = text; };
    void pointer(float[2] at)
    {
        InputEvent event = {kind: InputEvent.Kind.pointer, x: at[0], y: at[1]};
        t.fight.handle(event);
    }
    void drag(float[2] from, float[2] to)
    {
        t.mouse(true, from);
        pointer([(from[0] + to[0]) / 2, (from[1] + to[1]) / 2]);
        pointer(to);
        t.mouse(false, to);
        t.run(2);
    }
    t.tap(Key.escape);
    t.click([800, 450 + 114 * unit]);                           // the ninth of eleven options
    t.run(2);
    assert(t.fight.display.places.isOpen);
    const old = slot(0);
    drag(old, [old[0] + 100, old[1] - 200]);
    assert(kept[0 .. 12] == "actionBar = ");
    t.tap(Key.escape);
    assert(!t.fight.display.places.isOpen);
    import engine.client.hud : Spot;
    assert(t.fight.display.spotAt(old[0], old[1]).kind == Spot.Kind.none);
    const spot = t.fight.display.spotAt(old[0] + 100, old[1] - 200);
    assert(spot.kind == Spot.Kind.button && spot.slot == 0);

    // Another start with what was kept, and beyond the edge.
    auto next = new Table(false);
    next.fight.display.loadPlaces(kept ~ "nobody = 1, 2\ntarget = x, 3\n");
    next.run(1);
    assert(next.fight.display.spotAt(old[0] + 100, old[1] - 200).kind == Spot.Kind.button);
    t.tap(Key.escape);
    t.click([800, 450 + 114 * unit]);
    t.run(2);
    drag([old[0] + 100, old[1] - 200], [old[0] + 5000, old[1] + 5000]);
    assert(t.fight.display.spotAt(1600 - 5 * unit, 900 - 5 * unit).kind != Spot.Kind.none);
    t.click([1600 - 5 * unit, 900 - 5 * unit], MouseButton.right);
    t.run(1);
    t.tap(Key.escape);
    assert(!kept.length && t.fight.display.spotAt(old[0], old[1]).kind == Spot.Kind.button);
}

unittest // Plain attacks count for ten seconds each, and a stun that stops a cast is no interrupt from before.
{
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    auto w = duel(caster, 1, melee);
    Recap recap;
    void pass(int steps, scope void delegate() first = null, Command[] commands...)
    {
        foreach (i; 0 .. steps)
        {
            step(w, i ? null : commands);
            if (!i && first)
                first();
            foreach (ref event; w.events)
                recap.heard(w, one, looks, event);
            recap.watch(w, one);
        }
    }
    foreach (_; 0 .. 30)
        pass(120, {
            Hit hit = {source: two, target: one, amount: 100, schools: Schools(School.nature)};
            apply(w, hit);
        });
    // One minute, and the last ten seconds hold the blows of 0, 2, 4, 6 and 8 seconds before the last.
    auto view = recap.view(looks);
    assert(view.lines.length == 1 && view.lines[0].amount == 500 && view.taken == 500);

    pass(60, null, use(one, 59));
    import engine.game.effects : endsIt = stops;
    assert(w.unit(one).isCasting && endsIt(w, w.rules.spell(pin), w.unit(one)) && !endsIt(w, w.rules.spell(pin), w.unit(two)));
    pass(1, { trigger(w, w.unit(two), pin, one); });
    assert(!w.unit(one).isCasting);
    size_t stops;
    foreach (line; recap.view(looks).lines)
        if (line.kind == RecapLine.Kind.interrupted)
        {
            stops++;
            assert(line.title == looks.spell(pin).title && line.stopped == "Beam" && line.amount == 0);
        }
    assert(stops == 1);
}

unittest // A place outside the window comes back in, from the file and when the window shrinks.
{
    import engine.client.hud : Spot;

    auto t = new Table(false);
    t.fight.display.loadPlaces("actionBar = 5000, 5000\n");
    t.run(3);
    bool found()
    {
        foreach (x; 0 .. 160)
            foreach (y; 0 .. 90)
                if (t.fight.display.spotAt(x * 10 + 5, y * 10 + 5).kind == Spot.Kind.button)
                    return true;
        return false;
    }
    assert(found);
}

unittest // After the end Escape closes the recap and only then opens the menu. Ctrl let go in between is let go.
{
    auto t = new Table(false);
    t.run(30);
    auto world = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
    t.pair.key(0, Key.leftControl);
    Hit hit = {source: two, target: one, amount: 1_000_000, schools: Schools(School.nature)};
    apply(world, hit);
    t.run(215);
    assert(t.fight.display.recap.isOpen);
    t.pair.key(0, Key.leftControl, false);
    InputEvent escape = {kind: InputEvent.Kind.keyDown, key: Key.escape};
    assert(t.fight.handle(escape) && !t.fight.display.recap.isOpen);
    bool leaves()
    {
        InputEvent event = {kind: InputEvent.Kind.buttonDown, button: MouseButton.left, x: leave[0], y: leave[1]};
        t.run(1);
        assert(t.fight.handle(event));
        event.kind = InputEvent.Kind.buttonUp;
        const stays = t.fight.handle(event);
        t.fight.display.menu.leaves = false;
        return !stays;
    }
    assert(!leaves);
    assert(t.fight.handle(escape) && leaves);           // the menu, and only its own option leaves
    assert(t.fight.handle(escape) && !leaves);          // closed again
    t.run(700);         // the next match
    t.tap(Key.tab);
    t.tap(Key.digit1);
    t.run(3);
    assert(t.fight.screen.player.cast_.active || t.fight.screen.slots[0].cooldownLeft > 0);
}
