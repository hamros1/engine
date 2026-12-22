/// What both players see of a stun, of the next one that would be shorter, and of a lock after an interrupt.
module engine.apps.studio.test.controlonline;

import engine.apps.studio.test.online : Pair;
import engine.core.input : Key;
import engine.game.defs : ClassId;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.views : UnitView;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // Pin: 2 s, then 15 s in which the next one lasts half. Lash: 5 s, on the caster's own frame and on the melee's target.
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, caster, melee, 3, "free");
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        foreach (i; 0 .. 2)
            press(pair, i, Key.tab);
        pair.run(delay ? 20 : 2);
        UnitView[2] of(UnitId unit)
        {
            auto a = pair.windows[0].screen, b = pair.windows[1].screen;
            UnitView[2] views;              // the first window belongs to unit one
            views[0] = unit == one ? a.player : a.target;
            views[1] = unit == one ? b.target : b.player;
            return views;
        }
        press(pair, 0, Key.digit5);
        while (!server.unit(two).auras.length || !server.unit(two).diminishing.length)
            pair.run(1);
        pair.run(delay ? 30 : 6);
        foreach (view; of(two))
        {
            assert(view.controls.length == 1 && view.controls[0].share == "1/2" && view.controls[0].left == 0);
            assert(view.important.picture == "crystal-growth-blue.rgba" && abs(view.important.total - 2.12f) < 0.02f && view.important.left > 1);
        }
        while (server.unit(two).diminishing[0].active)
            pair.run(1);
        pair.run(60);
        foreach (view; of(two))
        {
            // one second of the fifteen is gone, and with delay the client is up to 0.2 s behind
            assert(!view.important.picture.length && abs(view.controls[0].left - 14) < 0.25f && view.controls[0].total == 15 && view.controls[0].picture == "knocked-out-stars.rgba");
        }

        press(pair, 0, Key.digit3);
        while (!server.unit(one).isCasting)
            pair.run(1);
        pair.run(delay ? 30 : 6);
        press(pair, 1, Key.digit5);
        while (!server.unit(one).lockedBy)
            pair.run(1);
        pair.run(delay ? 30 : 6);
        foreach (view; of(one))
            assert(view.important.picture == "whiplash-bone.rgba" && view.important.total == 5 && view.important.left > 4.3f);
        assert(!pair.windows[0].screen.slots[2].usable);        // Beam is of the locked school

        while (server.unit(two).diminishing[0].resets > server.now)
            pair.run(1);
        pair.run(delay ? 30 : 6);
        foreach (view; of(two))
            assert(!view.controls.length);
        foreach (view; of(one))
            assert(!view.important.picture.length);
    }
}

unittest // Somebody who comes back is told talents, shortened control and a lock again. The other one's plan stays unknown.
{
    import engine.core.math : Vec3;
    import engine.game.unit : Body;
    import engine.protocol.codec : decode;
    import engine.protocol.schema : Opcode;
    import engine.server.area : Area, AreaDef, Seat;
    import wire = engine.protocol.messages;

    auto pair = new Pair(false, melee, caster, 3, "free");
    auto rules = pair.connections[0].view.world;
    const seats = [Seat("A", melee, 80, 0, Body(Vec3(-5, -3, 0))), Seat("B", caster, 80, 1, Body(Vec3(-2, -3, 0), 3.14f))];
    auto area = new Area(AreaDef(1, 533, 543, 3), rules.rules, rules.map, rules.rules.tables.matchModes[0].id, 1, 1, seats, 1);
    area.enter(one);
    area.enter(two);
    area.receive(one, wire.ChooseTalent(2));
    area.receive(one, wire.ChooseTalent(4));
    area.advance();
    area.receive(two, wire.CastSpell(1, 61, 1));
    area.advance();
    area.advance();
    foreach (again; [false, true])
    {
        if (again)
            foreach (who; [one, two])
            {
                area.leave(who);
                area.take(who);
                area.enter(who);
            }
        area.advance();
        foreach (who; [one, two])
        {
            int talents, controls;
            foreach (event; area.take(who))
            {
                if (event.op == Opcode.talents)
                {
                    const m = decode!(wire.Talents)(event.body_);
                    assert(m.unit == 1 && m.active == [2] && m.planned == (who == one ? [4u] : null));
                    ++talents;
                }
                if (event.op == Opcode.controlState)
                {
                    const m = decode!(wire.ControlState)(event.body_);
                    assert(m.unit == 1 && m.groups == [wire.Diminished(1, 1, 0)] && !m.lockedMs);
                    ++controls;
                }
            }
            assert(talents == 1 && controls == 1);
        }
    }
}
