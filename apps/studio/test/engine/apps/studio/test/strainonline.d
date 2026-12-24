/// Key 8 through both clients, on real rigs and visible stock.
module engine.apps.studio.test.strainonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.client.view.visuals : Point;
import engine.core.input : Key;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame;
import engine.uimodel.views : Glow;
import std.algorithm : any;
import std.conv : text;

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // The owner reads whole points. The opponent sees growth and can Harden from the activation cue.
{
    auto bodies = Bodies.load();
    foreach (lag; [false, true])
    {
        auto pair = new Pair(lag, ClassId(3), ClassId(4), 3, "free", bodies.sides, 2, false, float.nan, -5);
        auto world = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const context = text(lag);
        foreach (i; 0 .. 2)
            press(pair, i, Key.tab);
        int full = -1, offer = -1, launched = -1, cue = -1, absorbed = -1;
        bool[2] stored, active;
        foreach (int i; 0 .. 1000)
        {
            auto owner = pair.connections[0].view;
            if (full < 0 && owner.world.unit(owner.own).powers[Power.strain].whole == 100)
            {
                full = i;
                assert(pair.windows[0].screen.player.secondaryLabel == "100 Strain" && pair.windows[0].screen.slots[7].glow == Glow.ultimate && pair.windows[0].screen.player.sides.ready);
            }
            const wants = full >= 0 && i >= full + 12 && !active[0];
            if (wants && (offer < 0 || i - offer >= 15))
            {
                press(pair, 0, Key.digit8);
                offer = i;
            }
            else if (!wants && i >= 6 && (i - 6) % 66 == 0)
                press(pair, 0, i == 6 ? Key.digit2 : Key.digit1);
            if (cue >= 0 && i == cue + 12)
                press(pair, 1, Key.digit6);
            // One Beam at the start. A later one would be under way when the Harden is due.
            if (i >= 6 && (i - 6) % 78 == 0)
                press(pair, 1, i == 6 ? Key.digit2 : i == 84 ? Key.digit3 : Key.digit1);
            pair.run(1);
            if (launched < 0 && world.units[0].auras.any!(a => a.spell == SpellId(71)))
                launched = i + 1;
            if (absorbed < 0 && world.units[1].auras.any!(a => a.spell == SpellId(62)))
                absorbed = i + 1;
            foreach (seat, ref fight; pair.windows)
            {
                const states = fight.visuals.states.items;
                const stock = states.any!(s => s.row.point == Point.lowerBack && s.row.minStacks == 4);
                const transformed = states.any!(s => s.row.point == Point.lowerBack && s.spell == SpellId(71));
                if ((stock && !stored[seat]) || (transformed && !active[seat]))
                {
                    Frame frame;
                    fight.show(frame, null, 16f / 9);
                    assert(fight.visuals.points[0].backFound && fight.visuals.points[1].shouldersFound, context);
                    assert(frame.effects.length, context);
                    if (stock)
                        assert(states.any!(s => s.row.point == Point.shoulders), context);
                }
                stored[seat] |= stock;
                active[seat] |= transformed;
            }
            if (cue < 0 && active[1])
                cue = i + 1;
            if (cue >= 0 && i > cue + 30)
                break;
        }
        assert(stored == [true, true] && active == [true, true], context);
        assert(full >= 0 && launched >= full + 12 && cue >= launched, context);
        assert(allowed(launched, cue, absorbed), text(context, " ", launched, " ", cue, " ", absorbed));
    }
}

private bool allowed(int launch, int cue, int shield)
{
    return cue <= launch + 30 && shield >= cue + 12 && shield < launch + 90;
}

unittest // Return to a live match with an existing bleed, an exact owner value and public quarters.
{
    import engine.apps.studio.test.livingweapon : duel;
    import engine.core.math : Vec3;
    import engine.game.unit : Body;
    import engine.protocol : Opcode, decode;
    import wire = engine.protocol.messages;
    import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
    import std.math : PI;

    const first = UnitId(1), other = UnitId(2);
    {
        auto w = duel(ClassId(3), 1, ClassId(4));
        const seats = [Seat("A", ClassId(3), 80, 0, Body(Vec3(-5, -3, 0))),
            Seat("B", ClassId(4), 80, 1, Body(Vec3(-2, -3, 0), PI))];
        auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), w.rules, w.map,
            w.rules.tables.matchModes[0].id, 1, 1, seats, 1);
        area.enter(first);
        area.enter(other);
        area.advance();
        area.receive(first, wire.CastSpell(1, 54, 2));
        foreach (step; 0 .. 183)
            area.advance();
        foreach (who; [first, other])
        {
            area.take(who);
            area.leave(who);
            area.enter(who);
            uint seen;
            foreach (event; area.take(who))
                if (event.op == Opcode.spawnUnit)
                {
                    const m = decode!(wire.SpawnUnit)(event.body_);
                    const amount = area.state.unit(UnitId(m.unit)).powers[Power.strain].whole;
                    assert(amount > 50 && amount < 75);
                    assert(m.secondary == (who.value == m.unit ? amount : 50));
                    if (m.unit == 2)
                        assert(m.auras.any!(a => a.spell == 54 && a.tickDamage == 5408));
                    ++seen;
                }
            assert(seen == 2);
        }
    }
}
