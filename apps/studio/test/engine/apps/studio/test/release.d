/// Casting between the last movement key going up and the next sample.
module engine.apps.studio.test.release;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : castSteps, strainAtStart;
import engine.core.input : InputEvent, Key;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events : CastLaunched;
import engine.game.launch : trigger;
import engine.game.unit : Medium, powerUnit, UnitId;
import engine.game.world : World;
import engine.protocol.messages : CastResult;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3);
private enum beam = SpellId(72), root = SpellId(78), pin = SpellId(61);

private void press(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

private void charge(Pair pair)
{
    auto link = pair.connections[0];
    auto w = cast(World) pair.matches.stateOf(link.client.welcome.session);
    w.unit(UnitId(link.client.world.area.you)).powers[Power.strain].parts = 100 * powerUnit;
}

private Pair running(bool delayed = false, bool charged = true)
{
    // Beam may begin on the run. Open Core must stand.
    auto pair = new Pair(delayed, caster, melee, 12, "free");
    if (charged)
        charge(pair);
    press(pair, Key.tab);
    pair.key(0, Key.w);
    pair.run(12);
    return pair;
}

unittest // Direct: stopped input and request together. With seeds 31/32 the request arrives one tick early.
{
    foreach (delay; [false, true])
    {
        auto pair = running(delay);
        auto client = &pair.connections[0].client;
        auto w = pair.matches.stateOf(client.welcome.session);
        auto own = UnitId(client.world.area.you);
        const before = client.world.own.state.lastInput;
        const power = pair.windows[0].screen.player.power;
        const step = w.now.number;
        pair.key(0, Key.w, false);
        press(pair, Key.digit8);
        assert(client.world.own.state.lastInput == before && !client.world.own.movementUncertain);
        assert(client.world.casts.canStop && !client.world.casts.shown.spell);
        assert(!client.world.casts.shown.globalLeft(client.nowMs) && pair.windows[0].screen.player.power == power);
        int answers, launches;
        // Direct starts at +2. With loss the last moving input is used at +7,
        // the real stop at +8, and both clients see it at +14.
        const length = castSteps(w, own, beam);
        // With 122 steps this link loses nothing at the end. At another length the end can be lost once and sent again,
        // so that a client sees it up to six steps later.
        const again = delay && length != 122 ? 6 : 0;
        foreach (t; 1 .. length + 17 + again)
        {
            pair.run(1);
            const casting = delay ? t >= 8 && t < 8 + length : t >= 2 && t < 2 + length;
            const visible = delay ? t >= 14 && t < 14 + length : casting;
            assert(w.unit(own).isCasting == casting);
            if (t < 14 + length || t >= 14 + length + again)
            {
                assert(!!client.world.casts.shown.spell == visible);
                assert(!!pair.connections[1].client.world.units[client.world.area.you].casting.spell == visible);
            }
            foreach (answer; client.world.answers)
            {
                ++answers;
                assert(answer.request == 1 && answer.tick == step + (delay ? 8 : 2));
                assert(t == (delay ? 14 : 2) && answer.result == CastResult.done);
            }
            foreach (ref event; w.events)
                event.match!(
                    (const CastLaunched e) { assert(e.caster == own && e.request == 1 && t == (delay ? 8 : 2) + length); ++launches; },
                    (const _) {});
        }
        assert(answers == 1 && launches == 1 && !client.world.casts.canStop);
    }
}

unittest // Two actual presses before one sample. Escape stops both by identity, keeping the target.
{
    auto pair = running();
    auto client = &pair.connections[0].client;
    pair.key(0, Key.w, false);
    press(pair, Key.digit8);
    press(pair, Key.digit8);
    press(pair, Key.escape);
    press(pair, Key.escape);
    assert(pair.windows[0].screen.hasTarget);
    pair.run(2);
    assert(!client.world.casts.shown.spell && !client.world.casts.canStop);
    assert(client.world.answers.length == 2);
    assert(client.world.answers[0].request == 1 && client.world.answers[1].request == 2);
    assert(!pair.matches.stateOf(client.welcome.session).unit(UnitId(client.world.area.you)).isCasting);
}

unittest // A real release cannot mask an earlier failure. Movement still precedes Strain.
{
    auto pair = running(false, false);
    auto link = pair.connections[0];
    auto unit = &link.view.world.unit(link.view.own);
    press(pair, Key.digit8);
    assert(!link.client.world.casts.canStop);
    pair.key(0, Key.w, false);
    unit.body_.position.x -= 40;
    press(pair, Key.digit8);
    assert(!link.client.world.casts.canStop);
    unit.body_.position.x += 40;
    assert(unit.powers[Power.strain].whole == strainAtStart(link.view.world));
    press(pair, Key.digit8);
    assert(link.client.world.casts.canStop && !link.client.world.casts.shown.spell);
}

unittest // No extra permission when movement resumes, focus is lost or the owner is in flight.
{
    foreach (alternative; [Key.s, Key.e, Key.up, Key.space, Key.none])
    {
        auto pair = running();
        if (alternative == Key.none)
            pair.windows[0].handle(InputEvent(InputEvent.Kind.focusLost));
        else
            pair.key(0, alternative);
        if (alternative == Key.space)
            pair.run(3);
        if (alternative != Key.s)
            pair.key(0, Key.w, false);
        press(pair, Key.digit8);
        assert(!pair.connections[0].client.world.casts.canStop);
    }
}

unittest // Pending takeoff keeps priority in either input order. The jump still runs once.
{
    foreach (jumpFirst; [false, true])
    {
        auto pair = running();
        auto client = &pair.connections[0].client;
        if (jumpFirst)
            press(pair, Key.space);
        pair.key(0, Key.w, false);
        if (!jumpFirst)
            press(pair, Key.space);
        press(pair, Key.digit8);
        assert(client.world.casts.canStop && !client.world.casts.shown.spell);
        pair.run(2);
        assert(client.world.answers.length == 1 && client.world.answers[0].result == CastResult.moving);
        assert(client.world.own.state.body_.medium == Medium.air);
        pair.run(55);
        assert(client.world.own.state.body_.medium == Medium.ground);
    }
}

unittest // A root makes the jump impossible. A stun also prevents casting.
{
    foreach (restriction; [root, pin])
    {
        auto pair = running();
        auto link = pair.connections[0];
        auto w = link.view.world;
        trigger(w, w.unit(link.view.local(2)), restriction, link.view.own);
        pair.key(0, Key.w, false);
        press(pair, Key.space);
        press(pair, Key.digit8);
        assert(link.client.world.casts.shown.spell == (restriction == root ? beam : SpellId.init));
        assert(link.client.world.casts.canStop == (restriction == root));
    }
}

unittest // A moving instant and a cast after a sampled stop still predict immediately.
{
    foreach (instant; [false, true])
    {
        auto pair = running();
        pair.key(0, Key.w, false);
        if (!instant)
            pair.run(1);
        press(pair, instant ? Key.digit1 : Key.digit8);
        auto client = &pair.connections[0].client;
        const now = client.nowMs;
        assert(client.world.casts.shown.globalLeft(now) == (now + 1200) - now); // the clock's own rounding
        assert(!!client.world.casts.shown.spell == !instant);
    }
}

unittest // Only a live ground transition on a movement-sensitive wind-up identifies a stop.
{
    import engine.client.predict.feedback : Feedback;
    import engine.protocol.messages : CastSpell;

    foreach (sampled; [false, true])
    foreach (jump; [false, true])
    foreach (instant; [false, true])
    {
        auto pair = running();
        auto link = pair.connections[0];
        pair.key(0, Key.w, false);
        if (sampled)
            pair.run(1);
        Feedback feedback;
        CastSpell message;
        bool predicted;
        const id = instant ? SpellId(65) : beam;
        const last = link.client.world.own.state.lastInput;
        assert(!feedback.press(link.client, link.view.world, link.view.own, id, link.view.local(2),
            2, message, predicted, jump, !sampled, last));
        assert(message.stopInput == (jump || instant ? 0 : last));
        assert(predicted == instant);
        assert(!!link.client.world.casts.shown.spell == (sampled && !instant && !jump));
    }
}

unittest // Offset 1. Press at 57, guess 58 at +8. The real stop arrives at +9, too late.
{
    auto pair = new Pair(true, caster, melee, 12, "free");
    charge(pair);
    pair.run(17);
    press(pair, Key.tab);
    pair.key(0, Key.w);
    pair.run(12);
    pair.key(0, Key.w, false);
    auto client = &pair.connections[0].client;
    assert(client.world.own.state.lastInput == 57);
    press(pair, Key.digit8);
    int answers;
    foreach (t; 1 .. 36)
    {
        pair.run(1);
        assert(!client.world.casts.shown.spell);
        assert(!pair.connections[1].client.world.units[client.world.area.you].casting.spell);
        foreach (answer; client.world.answers)
        {
            ++answers;
            assert(answer.request == 1 && answer.tick == 71 && t == 15 && answer.result == CastResult.moving);
        }
    }
    assert(answers == 1 && !client.world.casts.canStop);
}
