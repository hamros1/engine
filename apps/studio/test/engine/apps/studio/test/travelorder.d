/// One complete end followed by a queued start, regardless of snapshot phase.
module engine.apps.studio.test.travelorder;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : cooldownSteps, dashSteps;
import engine.client.view.track : Track;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.unit : Body, UnitId;
import engine.protocol : Opcode, decode;
import engine.protocol.units : decodePosition;
import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
import wire = engine.protocol.messages;
import std.math : abs, PI;

unittest // Lunge at 63/64/65, then a backward Dash that ends as Lunge is ready, with Lunge queued on its second tick.
{
    const melee = ClassId(3), caster = ClassId(4);
    {
        auto pair = new Pair(false, melee, caster, 12, "free");
        auto w = pair.connections[0].view.world;
        foreach (reverse; [false, true])
        foreach (first; 63 .. 66)
        {
            auto a = Seat("A", melee, 80, 0, Body(Vec3(-6, -3, 0)));
            auto b = Seat("B", caster, 80, 1, Body(Vec3(6, -3, 0), PI));
            const who = UnitId(reverse ? 2 : 1), enemy = UnitId(reverse ? 1 : 2);
            auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), w.rules, w.map, w.rules.tables.matchModes[0].id,
                1, 1, reverse ? [b,a] : [a,b], 1);
            foreach (id; [who, enemy])
                area.enter(id);
            const turn = first + cooldownSteps(w, SpellId(68)), away = turn - dashSteps(w) + 1;
            auto observer = &pair.connections[1].client;
            foreach (tick; 1 .. turn + 8)
            {
                if (tick == first || tick == away + 1)
                    area.receive(who, wire.CastSpell(tick == first ? 1 : 3, 68, cast(ushort)enemy.value));
                if (tick == away)
                {
                    auto back = wire.Input(Flags!(wire.MoveButton)(wire.MoveButton.back), 0);
                    area.receive(who, wire.CastSpell(2, 70, 0, 0, 0, [back]));
                }
                area.advance();
                foreach (id; [who, enemy])
                {
                    uint points;
                    foreach (ref event; area.take(id))
                    {
                        if (id == enemy)
                            observer.read(event.op, event.body_);
                        if (tick != turn || event.op != Opcode.travelPoint)
                            continue;
                        const m = decode!(wire.TravelPoint)(event.body_);
                        const x = decodePosition(m.mover.position, observer.world.area.origin)[0];
                        assert(x == -3.5f && m.tick == turn && m.travelSerial == 2 + points);
                        assert(m.mover.flags.has(wire.MoverFlag.travelling) == (points == 1));
                        assert(m.owner.length == (id == who && points == 1));
                        if (m.owner.length)
                            assert(m.owner[0].request == 3);
                        ++points;
                    }
                    if (tick == turn)
                        assert(points == 2);
                }
                if (tick == turn)
                {
                    const body_ = &area.state.unit(who).body_;
                    assert(abs(body_.position.x + 3.5f) < 0.0001 && body_.travel.serial == 3);
                }
                if (tick == turn + Track.delay)
                {
                    const track = &observer.world.units[cast(ushort)who.value].track;
                    assert(track.shown(tick).position.x == -3.5f);
                    assert(track.shown(tick - 1).position.x > -3.5f && track.shown(tick + 1).position.x == -3.5f);
                }
            }
        }
    }
}

unittest // The old stop remains at the contacted wall even when another launch follows.
{
    auto pair = new Pair(false, ClassId(3), ClassId(4), 12, "free");
    auto w = pair.connections[0].view.world;
    const edge = 22 - w.rules.movement.bodyRadius;
    const seats = [Seat("A", ClassId(3), 80, 0, Body(Vec3(edge - 0.25f, -3, 0), PI)),
        Seat("B", ClassId(4), 80, 1, Body(Vec3(6, -3, 0)))];
    auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), w.rules, w.map, w.rules.tables.matchModes[0].id,
        1, 1, seats, 1);
    const who = UnitId(1), viewer = UnitId(2);
    area.enter(who);
    area.enter(viewer);
    area.advance();
    auto east = wire.Input(Flags!(wire.MoveButton)(wire.MoveButton.forward), 0);
    area.receive(who, wire.CastSpell(1, 70, 0, 0, 0, [east]));
    area.advance();
    assert(abs(area.state.unit(who).body_.position.x - edge) < 0.0001);
    area.receive(who, wire.CastSpell(2, 68, 2));
    area.advance();
    foreach (id; [who, viewer])
    {
        uint[] ticks, serials;
        foreach (event; area.take(id))
            if (event.op == Opcode.travelPoint)
            {
                const m = decode!(wire.TravelPoint)(event.body_);
                ticks ~= m.tick;
                serials ~= m.travelSerial;
            }
        assert(ticks == (id == who ? [2,2,3] : [1,2,2]));
        assert(serials == [1,1,2]);
    }
}
