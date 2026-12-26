/// Confirmed damage, private movement and both visible bodies.
module engine.apps.studio.test.forceonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : castSteps, dashStep;
import engine.client.sounds : Cue, SoundGroup;
import engine.client.view.motions : Motion;
import engine.core.flags : Flags;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.game.defs : ClassId, School, SpellId;
import engine.game.unit : Body, Medium, UnitId;
import engine.protocol : Opcode, decode;
import wire = engine.protocol.messages;
import engine.server.area : Area, AreaKindDef, Seat;
    import engine.server.arearows : AreaKindId;
import std.algorithm : any;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), other = UnitId(2), third = UnitId(3);

private void press(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

private bool near(float actual, float expected) => abs(actual - expected) < 0.0001f;

unittest // Both clients. No gait on the shove, one real landing, and ordinary steps afterwards.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    foreach (scenario; ["open", "jump", "wall", "flush", "close"])
    {
        const flush = scenario == "flush", wall = scenario == "wall", jump = scenario == "jump";
        const gap = scenario == "close" ? 2f : wall || jump ? 3f : 4.75f;
        const room = flush ? 0f : wall ? 1.25f : 5f;
        const left = wall || flush ? 22 - 1f / 3 - room - gap : -5f;
        const start = left + gap;
        auto pair = new Pair(delay, melee, caster, gap, "free", bodies.sides, 2, false, float.nan, left);
        const server = pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const context = text(delay, " ", scenario);
        uint[2] steps, heard, blows, lands;
        Motion[2] prior;
        void watch(size_t i)
        {
            pair.windows[i].listen = (const Cue[] cues) {
                foreach (cue; cues)
                    if (cue.at == other)
                    {
                        if (cue.sound == bodies.landing && cue.group == SoundGroup.general) ++blows[i];
                        if (cue.group == SoundGroup.ownStep || cue.group == SoundGroup.otherStep)
                            ++heard[i];
                    }
            };
        }
        watch(0);
        watch(1);
        press(pair, 0, Key.tab);
        press(pair, 1, Key.tab);
        press(pair, 0, Key.digit3);
        int contact = -1;
        int[2] firstMoved = -1, settled = -1;
        foreach (int i; 0 .. 183)
        {
            if (jump && i == 66)
                press(pair, 1, Key.space);
            pair.run(1);
            const victim = &server.unit(other);
            const path = victim.body_.travel;
            if (contact < 0 && path.forced)
            {
                assert(path.remaining == 10 && !path.request && (victim.body_.medium == Medium.air) == jump, context);
                contact = i;
            }
            if (contact >= 0)
            {
                import std.algorithm : min;
                const x = start + min(room, 0.5f * (i - contact));
                assert(near(victim.body_.position.x, x), text(context, i, victim.body_, x));
            }
            foreach (view, fight; pair.windows)
            {
                const x = fight.feet(other).x;
                if (firstMoved[view] < 0 && abs(x - start) > 0.032f)
                    firstMoved[view] = i;
                if (settled[view] < 0 && abs(x - start - room) < 0.032f)
                    settled[view] = i;
                const anim = &fight.visuals.animation(other);
                const motion = anim.baseMotion;
                if (motion != prior[view] && (motion == Motion.landStanding || motion == Motion.landRunning))
                    ++lands[view];
                prior[view] = motion;
                steps[view] += anim.steps;
            }
        }
        const own = &pair.connections[1].client.world;
        const actor = &server.unit(other);
        assert((contact < 0) == flush && actor.body_.travel.serial == !flush, context);
        assert(near(actor.body_.position.x, start + room) && own.own.state.body_.position == actor.body_.position, context);
        assert(!own.own.movementUncertain && !own.own.state.body_.travel.remaining);
        foreach (i, fight; pair.windows)
        {
            assert(abs(fight.feet(other).x - start - room) < 0.032 && settled[i] >= 0, context);
            assert(blows[i] == 1 && lands[i] == jump && steps[i] == heard[i], context);
            assert(jump || !steps[i], context);
            assert((firstMoved[i] < 0) == flush, context);
        }
        if (scenario == "open")
        {
            press(pair, 0, Key.digit7);
            pair.run(50);
            assert(near(server.unit(first).body_.position.x, start + room - 1.5f), context);
            assert(!server.unit(first).body_.travel.remaining);
        }
        if (wall)
        {
            import engine.game.defs : Power;
            import engine.game.powers : gain;
            import engine.game.world : World;
            gain(cast(World) server, (cast(World) server).unit(first), Power.growths, 4);       // for Lash. Impale took them all
            press(pair, 1, Key.digit3);
            pair.run(22);
            assert(actor.isCasting, context);
            press(pair, 0, Key.digit5);
            pair.run(22);
            assert(!actor.isCasting && actor.cooldowns.length > 0, context);
        }
        if (!wall && !flush)
        {
            pair.key(1, Key.w);
            pair.run(60);
            foreach (i; 0 .. 2)
                assert(heard[i] > steps[i], context);
        }
    }
}

unittest // A paid Dash moves first. Its stop and the force start share an attained point.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto world = pair.connections[0].view.world;
    foreach (when; [0, 1, 2]) // none, launch at impact, already moving
    foreach (interrupt; [false, true])
    {
        const seats = [Seat("A", melee, 80, 0, Body(Vec3(-5, -3, 0))),
            Seat("B", caster, 80, 1, Body(Vec3(-2, -3, 0), PI)), Seat("C", caster, 80, 0, Body(Vec3(-6, -3, 0)))];      // the third only pins
        auto area = new Area(AreaKindDef(AreaKindId(1), 533, 543, 3, true), world.rules, world.map,
            world.rules.tables.matchModes[0].id, 1, 1, seats, 1);
        area.enter(third);
        area.enter(first);
        area.enter(other);
        area.advance();
        area.receive(first, wire.CastSpell(1, 55, 2));
        const hit = 2 + castSteps(area.state, first, SpellId(55));     // begun in step 2
        foreach (step; 2 .. hit)
        {
            if (when == 2 && step == hit - 1)
                area.receive(other, dash());
            area.advance();
        }
        area.take(first);
        area.take(other);
        if (when == 1)
            area.receive(other, dash());
        area.advance();
        const body_ = &area.state.unit(other).body_;
        const start = -2 + when * dashStep(world);
        const serial = when ? 2 : 1;
        assert(area.now == hit && near(body_.position.x, start) && body_.travel.forced);
        foreach (id; [first, other])
        {
            uint[] ticks, ids;
            foreach (event; area.take(id))
            {
                if (event.op == Opcode.travelPoint)
                {
                    const point = decode!(wire.TravelPoint)(event.body_);
                    const begin = point.mover.flags.has(wire.MoverFlag.travelling);
                    ticks ~= point.tick;
                    ids ~= point.travelSerial;
                    assert(point.mover.unit == 2);
                    assert(point.owner.length == (id == other && begin));
                    assert(point.mover.flags.has(wire.MoverFlag.forced) == (begin && point.travelSerial == serial));
                    if (point.travelSerial == serial)
                        assert(id == first && begin);
                }
                if (event.op == Opcode.forcedOwner)
                {
                    const m = decode!(wire.ForcedOwner)(event.body_);
                    assert(id == other && m.self.flags.has(wire.MoverFlag.forced));
                    assert(m.self.travel == [wire.TravelState(serial, 0, [30f, 0f], 10, 0, 10, 1)]);
                    assert(near(m.self.position[0], start));
                    assert(m.self.handledRequest == (when ? 1 : 0));
                    ticks ~= m.tick;
                    ids ~= m.travelSerial;
                }
            }
            assert(ids == (!when ? [1] : when == 1 ? [1, 1, 2] : [1, 2]));
            assert(ticks == (!when ? [hit] : when == 1 ? [id == other ? hit : hit - 1, hit, hit] : [hit, hit]));
        }

        if (interrupt)
        {
            area.receive(third, wire.CastSpell(1, 61, 2));
        }
        else
        {
            area.advance();
            area.leave(first);
            area.leave(other);
            area.enter(first);
            area.enter(other);
        }
        area.advance();
        bool resumed, appeared;
        foreach (event; area.take(first))
        {
            if (event.op == Opcode.spawnUnit)
            {
                const spawn = decode!(wire.SpawnUnit)(event.body_);
                if (spawn.unit == 2)
                    appeared = spawn.flags.has(wire.MoverFlag.forced);
            }
            assert(event.op != Opcode.forcedOwner);
            if (!interrupt)
                assert(event.op != Opcode.travelPoint);
        }
        if (!interrupt)
        {
            foreach (event; area.take(other))
            {
                assert(event.op != Opcode.forcedOwner && event.op != Opcode.travelPoint);
                if (event.op == Opcode.snapshot)
                {
                    const m = decode!(wire.Snapshot)(event.body_);
                    assert(m.self.flags.has(wire.MoverFlag.forced) && !m.self.handledRequest);
                    assert(m.self.travel[0].remaining == 8 && m.self.travel[0].travelSerial == serial);
                    resumed = true;
                }
            }
            assert(appeared && resumed);
            foreach (_; 0 .. 8)
                area.advance();
        }
        uint ends;
        foreach (event; area.take(other))
            if (event.op == Opcode.forcedOwner)
            {
                const m = decode!(wire.ForcedOwner)(event.body_);
                assert(!m.self.travel.length && !m.self.flags.has(wire.MoverFlag.forced));
                assert(m.self.flags.has(wire.MoverFlag.held) == interrupt);
                assert(m.tick == hit + (interrupt ? 1 : 10) && m.travelSerial == serial, text(m.tick, " ", hit, " ", m.travelSerial, " ", serial));
                assert(near(m.self.position[0], start + (interrupt ? 0 : 5)));
                ++ends;
            }
        assert(ends == 1 && !body_.travel.remaining, text(ends));
    }
}

private wire.CastSpell dash()
{
    auto straight = wire.Input(Flags!(wire.MoveButton)(wire.MoveButton.forward), 0);
    return wire.CastSpell(1, 70, 0, 0, 0, [straight]);
}

unittest // First physical release. The picture, authoritative body and input receipt can disagree.
{
    auto bodies = Bodies.load();
    foreach (delay; [false, true])
    foreach (wall; [false, true])
    foreach (who; [0, 1])
    {
        const gap = wall ? 3f : 4.75f;
        const left = wall ? 22 - 1f / 3 - 1.25f - gap : -5f;
        auto pair = new Pair(delay, melee, caster, gap, "free", bodies.sides, 2, false, float.nan, left);
        auto attacker = pair.connections[0], victim = pair.connections[1];
        const server = pair.matches.stateOf(attacker.client.welcome.session);
        auto own = victim.client.world.own;
        press(pair, 0, Key.tab);
        press(pair, 1, Key.tab);
        press(pair, 0, Key.digit3);
        int hit = -1, key = -1, got = -1, answer = -1;
        bool slammed;
        wire.CastResult result;
        foreach (int i; 0 .. 220)
        {
            const b = &server.unit(other).body_;
            const physical = own.state.body_.position.x;
            // The wall stuns for a second. The first press after that must count.
            const stunned = victim.view.world.unit(victim.view.own).auras.any!(aura => aura.spell == SpellId(73));
            slammed |= stunned;
            const released = who ? physical > left + gap && !own.state.body_.travel.remaining && slammed == wall && !stunned :
                b.travel.serial && !b.travel.remaining && pair.connections[0].client.world.units.byValue.any!(unit => unit.pose.travelling || unit.pose.position.x > left + gap);
            // A message of the throw can be lost, and is sent again. Before it is there nobody could know that the target has gone from too near to far enough.
            if (key < 0 && released)
            {
                key = i;
                press(pair, who, who ? Key.digit3 : wall ? Key.digit5 : Key.digit7);
            }
            pair.run(1, (batch) {
                if (key >= 0)
                    foreach (ref event; batch)
                        if (event.op == Opcode.castSpell)
                        {
                            assert(got < 0 && event.session == pair.connections[who].client.welcome.session);
                            got = i;
                        }
            });
            if (hit < 0 && b.travel.forced)
            {
                import engine.game.defs : Power;
                import engine.game.powers : gain;
                import engine.game.world : World;
                gain(cast(World) server, (cast(World) server).unit(first), Power.growths, 4);       // for Lash. Impale took them all
                hit = i;
            }
            if (key >= 0)
                foreach (ref reply; pair.connections[who].client.world.answers)
                    if (reply.spell != 55)
                    {
                        assert(answer < 0);
                        answer = i;
                        result = reply.result;
                    }
        }
        assert(slammed == wall);
        assert(hit > 0 && key > hit && (got >= 0) == (answer >= 0));
        // A public forced transition can explain the apparent shortfall
        // at the near limit. Check the original press through both ends.
        assert(got >= key && answer >= got && result == wire.CastResult.done, text(who, " ", wall, " ", key, " ", got, " ", answer, " ", result));
        if (!who && !wall)
        {
            assert(server.unit(first).body_.travel.serial == 1);
            assert(near(server.unit(first).body_.position.x, left + gap + 5 - 1.5f));
        }
    }
}
