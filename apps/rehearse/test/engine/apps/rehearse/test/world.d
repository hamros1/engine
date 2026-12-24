/// The two ends meet only here. No server state ever goes to ClientState.
module engine.apps.rehearse.test.world;

import engine.apps.rehearse.files : baseline, meleePlan;
import engine.apps.rehearse.test.accounts : playersNamed;
import engine.assets.content : Content;
import engine.client.state : ClientState, Picture;
import engine.client.view.track : Track;
import engine.core.bytes : ByteWriter, WireException;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick, ticksPerSecond, toMs;
import engine.game.cast_ : freeFrom;
import engine.game.control : Button, ownState, OwnState;
import engine.game.defs : ClassId, SpellId, Stat;
import engine.game.events : PowerGained;
import engine.game.rules : Rules;
import engine.game.space : canSee;
import engine.game.unit : Aura, Medium, Unit, UnitId;
import engine.game.world : World;
import engine.net : Connection, LinkSimulation, memoryPair, NetChannel = Channel, Packet, ServerConnection, simulate;
import engine.protocol;
import engine.server.gate : Admission, FromGate, Gate, GateRules;
import engine.server.areamaker : AreaMaker;
import engine.server.arearows : AreaPlan;
import engine.server.parties : PartyTables;
import engine.server.test.early : Early;
import engine.server.whereabouts : Entrants, Whereabouts;
import std.algorithm : canFind, filter;
import std.array : array;
import std.math : abs, PI;
import std.conv : to;
import std.sumtype : match;

private enum root = "../..";
private enum mage = ClassId(1), rogue = ClassId(2);
// data/baseline/spells.txt
private enum fireball = SpellId(1), bolt = SpellId(2), lance = SpellId(3), blast = SpellId(4), nova = SpellId(5), barrier = SpellId(7), strike = SpellId(16),
    kick = SpellId(21), stealth = SpellId(22), sprint = SpellId(24);

/// A copy of the changing rule values at a tick, before the next step can overwrite them.
/// The arena fits entirely inside sight. In these fights everyone targets their opponent.
private struct Sample
{
    ulong through;                          // cumulative frames at the end of this tick
    Tick at;
    OwnState self;
    struct Saved
    {
        int maxPower;
        bool mayTurn, held, gained;
        const Unit unit;                    // only its value fields are used
        const(Aura)[] auras;                // copy the changing elements too
    }
    Saved[] visible;
    Tick[uint] ready;
    bool over;
    ubyte winner = ubyte.max;
    ushort[] deaths;
    uint sendEvery;

    static Sample take(const World world, ushort you, ulong through, uint sendEvery)
    {
        const viewer = &world.unit(UnitId(you));
        Sample s;
        s.through = through;
        s.at = world.now;
        s.self = ownState(world, viewer.id, 0);
        s.over = world.ended;
        if (s.over)
        {
            import engine.game.events : MatchEnded;
            foreach (ref event; world.events)
                event.match!(
                    (const MatchEnded result) { if (!result.draw) s.winner = result.winner; },
                    (const _) {});
            foreach (ref unit; world.units)
            {
                if (s.deaths.length <= unit.side)
                    s.deaths.length = unit.side + 1;
                if (!unit.alive)
                    ++s.deaths[unit.side];
            }
        }
        s.sendEvery = sendEvery;
        foreach (ref unit; world.units)
            if (canSee(world, *viewer, unit))
            {
                const state = ownState(world, unit.id, 0);
                const power = world.rules.class_(unit.class_).power;
                const gained = world.events.canFind!((ref event) => event.match!(
                    (const PowerGained gain) => gain.unit == unit.id && gain.power == power && gain.amount > 0, (const _) => false));
                s.visible ~= Saved(world.maximumOf(unit, power), state.mayTurn, state.limits.held, gained,
                    unit, unit.auras.filter!(a => !world.rules.isPassive(a.spell)).array);
            }
        foreach (ref row; world.rules.tables.classSpells)
            if (row.class_ == viewer.class_ && row.level <= viewer.level && !world.rules.isPassive(row.spell))
                s.ready[row.spell.value] = freeFrom(world, *viewer, row.spell);
        return s;
    }

    void check(const ref Picture view, const Rules rules, ushort you) const
    {
        assert(view.area.you == you && view.units.length == visible.length);
        assert(view.match.phase == (over ? MatchPhase.over : MatchPhase.running));
        // The baseline limit is 1,500,000 ms. The packet gives whole seconds left, rounded up at its own tick.
        assert(view.match.secondsLeft == 1500 - view.match.tick / ticksPerSecond);
        assert(view.match.winner == winner);
        if (over)
            assert(view.match.tick == at.number && view.match.deaths == deaths);
        assert(view.latest <= at);
        foreach (spell, end; ready)
            assert(view.cooldownLeft(spell, at) == toMs(end - at));
        foreach (ref saved; visible)
        {
            const unit = &saved.unit;
            const id = cast(ushort) unit.id.value;
            const own = id == you;
            assert(id in view.units);
            const seen = &view.units[id];
            assert(seen.definition == unit.class_.value && seen.side == unit.side && seen.level == unit.level);
            assert(seen.maxHealth == cast(uint) unit.stat(Stat.maxHealth));
            assert(seen.maxPower == saved.maxPower);
            assert(seen.powerKind.to!string == rules.class_(unit.class_).power.to!string);
            assert(seen.vitals.health == unit.health);
            assert(seen.vitals.comboPoints == (own ? unit.comboPoints : 0));
            const power = unit.powers[rules.class_(unit.class_).power].whole;
            // Only regeneration can wait for the next 10 Hz report.
            assert(seen.vitals.power == power || (!over && !saved.gained && seen.vitals.power < power && at.number - seen.vitals.tick < 6));
            assert(seen.casting.spell == unit.cast_.spell.value);
            if (unit.isCasting)
            {
                assert(seen.casting.end == unit.cast_.ends && seen.casting.target == unit.cast_.target.value);
                assert(seen.casting.start == unit.cast_.ends - unit.cast_.length);
            }
            if (own)
                assert(toMs(view.globalEnds - at) == toMs(unit.globalCooldownEnds - at));
            assert(seen.auras.length == saved.auras.length);
            foreach (ref aura; saved.auras)
            {
                bool found;
                foreach (slot, ref shown; seen.auras)
                    if (shown.data.spell == aura.spell.value && shown.data.caster == aura.caster.value)
                    {
                        assert(slot == shown.data.slot);
                        assert(shown.data.stacks == (rules.spell(aura.spell).maxStacks > 1 ? aura.stacks : aura.charges));
                        assert(shown.data.durationMs == toMs(aura.length));
                        assert(shown.remaining(at) == (aura.length.count ? toMs(aura.ends - at) : 0));
                        found = true;
                    }
                assert(found);
            }
            if (over || at.number % sendEvery == 0)
            {
                assert(view.lastSnapshot == at.number && seen.pose.at == at);
                const body_ = unit.body_;
                assert(seen.flags.has(MoverFlag.alive) == unit.alive);
                assert(seen.flags.has(MoverFlag.held) == saved.held);
                assert(seen.flags.has(MoverFlag.mayTurn) == saved.mayTurn);
                assert(seen.flags.has(MoverFlag.inAir) == (body_.medium == Medium.air));
                assert(seen.flags.has(MoverFlag.inWater) == (body_.medium == Medium.water));
                if (own)
                {
                    assert(view.reported.body_.position == body_.position && view.reported.body_.velocity == body_.velocity);
                    assert(view.reported.body_.facing == cast(float) decodeFacing(encodeFacing(body_.facing)));
                    if (over)
                    {
                        assert(view.own.state == view.reported);
                        assert(view.own.shown == body_.position);
                    }
                    assert(view.reported.limits == self.limits && view.reported.mayTurn == self.mayTurn && view.reported.alive == self.alive);
                }
                else
                {
                    // Nearest 1/32 yard and 1/65536 turn, allowing float rounding at the area origin.
                    const difference = seen.pose.position - body_.position;
                    foreach (axis; difference.tupleof)
                        assert(abs(axis) <= 1.0 / 64 + 0.0001);
                    assert(abs(seen.pose.facing - body_.facing) <= PI / 65536 + 0.00001);
                    assert(seen.track.shown(at.number + Track.delay).position == seen.pose.position);
                    if (over)
                    {
                        // The normal six-step interpolation delay ends with the result.
                        assert(seen.track.shown(at.number) == seen.pose);
                        assert(seen.track.shown(at.number + 2 * ticksPerSecond) == seen.pose);
                    }
                }
                assert(seen.pose.medium == body_.medium);
            }
        }
    }
}

private final class Player
{
    ClientState client;
    Connection link;
    ServerConnection server;
    const(Rules) rules;
    ushort you;
    uint session;
    ulong received = 1, checked;            // the list of characters came too, and Early kept it
    Sample[] due;
    bool finished;
    uint hits, answers, starts;
    uint[ushort] damage;

    this(const Rules rules, const ref AreaPlan plan)
    {
        this.rules = rules;
        client = ClientState(plan.map, rules.movement);
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        link.send(cast(NetChannel) info.channel, info.op, writer.bytes);
        link.flush();
    }

    void castSpell(SpellId id, ushort target)
    {
        const spell = rules.spell(id);
        send(client.press(id, target, spell.castMs, spell.globalCooldownMs));
    }

    // Each event packet adds exactly one record, with every field from the wire.
    private static void checkEvents(T)(const ref Packet packet, size_t before, const(T)[] events)
    {
        if (packet.op == Opcode.enterArea || packet.op == Opcode.goodbye)
            assert(!events.length);
        else if (packet.op == messageInfoFor!T.op)
        {
            assert(events.length == before + 1);
            ByteWriter writer;
            encode(writer, events[$ - 1]);
            assert(writer.bytes == packet.body_);
        }
        else
            assert(events.length == before);
    }

    void collect()
    {
        // A simulated stream can accept another frame without delivering one yet.
        for (;;)
        {
            Packet packet;
            const before = link.statistics.receivedPackets;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    return;
                continue;
            }
            const oldHits = client.world.hits.length, oldAnswers = client.world.answers.length, oldEnds = client.world.ended.length;
            const ready = client.read(packet.op, packet.body_);
            checkEvents(packet, oldHits, client.world.hits);
            checkEvents(packet, oldAnswers, client.world.answers);
            checkEvents(packet, oldEnds, client.world.ended);
            if (ready.matchId)
                send(ready);
            ++received;
            if (packet.op == Opcode.spawnUnit)
                foreach (ref unit; client.world.units)
                    assert(unit.flags.has(MoverFlag.alive) == (unit.vitals.health != 0));
            // Health zero must take effect even if the following snapshot is still in flight.
            if (packet.op == Opcode.vitals)
                foreach (id, ref unit; client.world.units)
                    if (id != you && !unit.vitals.health && unit.pose.medium != Medium.air)
                        assert(unit.track.shown(unit.vitals.tick + 2 * Track.delay).position == unit.pose.position);
            if (client.world.own && !client.world.units[you].vitals.health)
            {
                assert(!client.world.own.state.alive && !client.world.own.state.mayTurn);
                assert(client.world.own.shown == client.world.own.state.body_.position);
                assert(!client.world.units[you].flags.has(MoverFlag.alive) && !client.world.casts.shown.spell);
            }
            if (packet.op == Opcode.matchState && client.world.match.phase == MatchPhase.over)
            {
                // Even when the last snapshot is delayed, there is nothing left to predict.
                if (client.world.area.tick && !client.world.lastSnapshot)
                    assert(client.world.own is null);
                else
                {
                    assert(client.world.own.state == client.world.reported);
                    assert(client.world.own.shown == client.world.reported.body_.position);
                }
            }
            if (packet.op == Opcode.combatHit)
            {
                assert(client.world.hits.length && client.world.hits[$ - 1].target in client.world.units);
                const hit = client.world.hits[$ - 1];
                damage[hit.target] += hit.amount;
                ++hits;
            }
            answers += packet.op == Opcode.castAnswer;
            starts += packet.op == Opcode.castStarted;
            verify();
        }
    }

    void verify()
    {
        while (due.length && due[0].through <= received)
        {
            assert(due[0].through == received);
            due[0].check(client.world, rules, you);
            // These fights have no healing. Absorbed damage and overkill cost no health.
            foreach (id, ref unit; client.world.units)
                assert(damage.get(id, 0) == unit.maxHealth - unit.vitals.health);
            finished = due[0].over;
            ++checked;
            due[0] = Sample.init;           // a slice can keep the earlier samples and their arrays alive
            due = due[1 .. $];
        }
    }
}

private final class Fight
{
    Gate gate;
    Whereabouts matches;
    const Rules rules;
    AreaPlan plan;
    Player[] players;
    ulong step;
    double seconds = 0;
    LinkSimulation line;
    ulong lineSeed;
    ushort[ulong] seats;
    private const(ClassId)[] classes;       /// by account
    bool compare;

    this(ulong seed = 1, const ClassId[] roster = [mage, rogue], LinkSimulation line = LinkSimulation.init, ulong lineSeed = 0,
        uint perSide = 1, bool pool = false)
    in (perSide && roster.length % perSide == 0)
    {
        this.line = line;
        this.lineSeed = lineSeed;
        rules = new Rules(baseline(root));
        plan = meleePlan(root, perSide, roster.length / perSide, pool);
        auto characters = playersNamed(roster.length);
        gate = new Gate(GateRules.init, (const(ubyte)[] ticket) {
            return Admission(true, ticket[0]);
        });
        matches = new Whereabouts(new AreaMaker(rules, 1, [plan], seed), characters, Entrants(classes = roster.dup, null), Content.named(root).load!PartyTables.partyRules[0]);
        foreach (i; 0 .. roster.length)
            players ~= login(cast(ubyte)(i + 1));
    }

    Player login(ubyte account)
    {
        auto pair = memoryPair();
        gate.connected(pair.server);
        auto p = new Player(rules, plan);
        p.server = pair.server;
        Connection near = new Early(pair.client, classes[account - 1]);
        p.link = line.delayMs ? simulate(near, line, lineSeed + account, () => seconds) : near;
        p.send(Hello(protocolHash, 1, [account]));
        return p;
    }

    void run(uint count = 1, Player paused = null)
    {
        foreach (_; 0 .. count)
        {
            ++step;
            seconds = step / 60.0;
            foreach (p; players)
            {
                if (p is paused)
                    continue;
                p.client.beginStep(step);
                assert(!p.client.world.hits.length && !p.client.world.answers.length && !p.client.world.ended.length);
                if (step % ticksPerSecond == 0 && p.client.state != State.newConnection)
                    p.send(Ping(cast(uint) step, cast(uint) p.client.nowMs));
                p.link.flush();
            }
            const events = gate.poll(seconds, &matches.tickOf);
            foreach (ref event; events)
                if (event.kind == FromGate.Kind.arrived)
                {
                    // Seats follow arrival at the gate. Jitter can reverse two logins.
                    if (event.account !in seats)
                        seats[event.account] = cast(ushort)(seats.length + 1);
                    auto p = players[event.account - 1];
                    p.you = seats[event.account];
                    p.session = event.session;
                }
            matches.step(gate, events, seconds);
            // Who logs in is loaded a step later. While nothing runs that step takes no time, so that every number below counts from the login.
            if (events.length && !matches.count)
                matches.step(gate, null, seconds);
            gate.flush();
            foreach (p; players)
            {
                const state = matches.stateOf(p.session);
                if (compare && state && state.now.number > p.checked + p.due.length)
                {
                    p.due ~= Sample.take(state, p.you, p.server.statistics.sentPackets, plan.kind.sendEvery);
                    p.verify();                             // even a step in which nothing was sent
                }
                if (p !is paused)
                    p.collect();
            }
        }
    }
}

unittest // Whole fights through the gate. Every tick is checked once, after its last frame arrives.
{
    // Our seeds for two additional delivery orders. The gate assigns seats in login order.
    struct Example
    {
        ulong seed = 1;
        LinkSimulation line;
        ulong lineSeed;
        bool reversed, split;
    }
    const loss = LinkSimulation(100, 0, 2, 100);
    const jitter = LinkSimulation(100, 20, 2, 100);
    foreach (example; [Example.init, Example(1, loss), Example(8, jitter, 80, true), Example(5, jitter, 83, false, true)])
    {
        const delayed = example.line.delayMs > 0;
        auto fight = new Fight(example.seed, line: example.line, lineSeed: example.lineSeed);
        fight.compare = true;
        auto one = fight.players[0], two = fight.players[1];
        fight.run(60);
        foreach (p; fight.players)
        {
            assert(p.client.world.units[one.you].name == "Player1");
            assert(p.client.world.units[two.you].name == "Player2");
        }
        one.send(SetTarget(two.you));
        two.send(SetTarget(one.you));
        fight.run(30);
        one.castSpell(barrier, 0);
        fight.run(100);
        one.castSpell(bolt, two.you);
        fight.run(30);
        two.castSpell(kick, one.you);
        two.send(SetAttack(one.you));
        bool resultBeforeSnapshot;
        foreach (i; 0 .. 60 * 90)
        {
            const firstOver = one.client.world.match.phase == MatchPhase.over;
            const secondOver = two.client.world.match.phase == MatchPhase.over;
            resultBeforeSnapshot |= firstOver && !one.finished || secondOver && !two.finished;
            if (!secondOver && i % 75 == 0)
                two.castSpell(strike, one.you);
            if (!firstOver && i % 120 == 0)
                one.castSpell(i % 360 ? lance : bolt, two.you);
            if (!firstOver)
                one.send(one.client.move(Flags!Button.init, one.you == 1 ? 0.12345f : PI + 0.12345f));
            // Strafe for six steps (0.7 yards), then return. Positions change during the bad line too.
            if (!secondOver)
                two.send(two.client.move(Flags!Button(i % 12 < 6 ? Button.left : Button.right), two.you == 1 ? 0 : PI));
            fight.run();
            if (one.finished && two.finished)
                break;
        }
        if (example.reversed)
            assert(one.you == 2 && two.you == 1);
        if (example.split)
            assert(resultBeforeSnapshot);
        foreach (p; fight.players)
        {
            assert(p.finished && p.checked == p.client.world.match.tick && !p.due.length);
            assert(p.hits && p.answers && p.starts && p.client.world.lastSnapshot);
            assert((p.link.statistics.resent > 0) == delayed);
        }
        fight.compare = false;
        const previous = one.client.world.area.matchId;
        const session = one.client.welcome.session;
        // Old input already on its way when the second area starts cannot seed its queue.
        const old = MoveInput(one.client.world.own.state.lastInput, one.client.world.lastSnapshot, [Input.init]);
        foreach (_; 0 .. 11 * ticksPerSecond)
        {
            const waiting = one.client.world.area.matchId == previous;
            if (waiting)
                one.send(old);
            fight.run();
            const time = one.client.world.clock.tick(fight.step);
            two.client.world.clock.tick(fight.step);
            // Nothing of tick zero starts the clock. The first news from a later one does, at that tick: with 100 ms on the way no more than
            // a few snapshots come at once.
            if (waiting && one.client.world.area.matchId != previous)
                assert(time >= 0 && time <= 9);
        }
        const view = &one.client.world;
        assert(one.client.welcome.session == session && view.area.matchId != previous);
        assert(view.match.phase == MatchPhase.running && view.match.deaths == [0, 0]);
        assert(view.units.length == 2 && !view.cooldowns.length && !view.casts.shown.spell);
        assert(view.casts.shown.globalLeft(one.client.nowMs) == 0 && view.globalEnds == Tick.init);
        assert(view.lastSnapshot > 0 && view.lastSnapshot < 2 * ticksPerSecond && view.own.state.lastInput == 0);
        foreach (ref unit; view.units)
            assert(unit.vitals.health == unit.maxHealth && !unit.auras.length);
        const start = view.own.state.body_.position;
        foreach (i; 0 .. 90)
        {
            one.send(one.client.move(i < 60 ? Flags!Button(Button.forward) : Flags!Button.init, 0));
            fight.run();
            assert(view.reported.lastInput <= view.own.state.lastInput);
            const time = two.client.world.clock.tick(fight.step);
            if (!delayed && i == 59)
            {
                // After one second the other player sees 54 steps of running. 7 * 54/60 = 6.3 yards.
                const shown = two.client.world.units[view.area.you].track.shown(time);
                assert(abs(shown.position.x - start.x - 6.3) <= 1.0 / 64 + 0.0001);
            }
        }
        // One second's run followed by half a second at rest, allowing a retry across the transition.
        assert(view.reported.lastInput >= 60 && view.own.state.lastInput == 90);
        const travelled = fight.matches.stateOf(one.session).units[view.area.you - 1].body_.position.x - start.x;
        assert(abs(travelled - 7) < (delayed ? 0.8 : 0.0001));
        assert(view.own.state.body_.position == view.reported.body_.position);
    }
}

unittest // Half a wire step is pi / 65536 = 0.00004794 radians. Below that the run is exactly along x.
{
    auto fight = new Fight;
    fight.run(3);
    auto p = fight.players[0];
    const start = p.client.world.own.state.body_.position;
    foreach (uint i; 1 .. 61)
    {
        const input = p.client.move(Flags!Button(Button.forward), 0.00004f);
        assert(input.newest == i && input.inputs[0].facing == 0);
        const predicted = p.client.world.own.state.body_;
        assert(predicted.facing == 0 && predicted.position.y == start.y);
        p.send(input);
        fight.run();
        assert(predicted.position == fight.matches.stateOf(p.session).units[0].body_.position);
    }
    assert(p.client.world.reported.lastInput == 60);
    assert(abs(p.client.world.own.shown.x - start.x - 7) < 0.0001);   // 60 steps at 7 yards per second
    assert(fight.players[1].client.world.units[1].pose.position.x == start.x + 7);
}

unittest // The old answer must not take back the next press, even for the same spell.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[0];
    auto view = &p.client.world;
    const spell = p.rules.spell(bolt);
    p.castSpell(bolt, 0);
    p.client.beginStep(fight.step + 1);         // next press just before the old answer arrives
    const next = p.client.press(bolt, 2, spell.castMs, spell.globalCooldownMs);
    assert(view.casts.shown.spell == bolt && view.casts.shown.globalLeft(p.client.nowMs) == 1500);
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].result == CastResult.noTarget);
    assert(view.casts.shown.spell == bolt && !view.units[1].casting.spell);
    assert(view.casts.shown.filled(p.client.nowMs) == 0);   // the older bar would be 1/180 full
    const filled = 1.0 / 180;                              // one step of the predicted three seconds
    p.send(next);
    fight.run();
    assert(view.answers[0].request == next.request && view.answers[0].result == CastResult.done);
    assert(abs(view.casts.shown.filled(p.client.nowMs) - filled) < 1e-9);    // no jump when confirmed
    // Frostbolt with the baseline talents and haste takes 1856 ms. At 928 ms the remaining part is half full.
    assert(abs(view.casts.shown.filled(p.client.nowMs + 928) - (filled + (1 - filled) / 2)) < 1e-9);

    // A later refusal uncovers this confirmed bar, with its original progress and global deadline.
    const confirmedAt = p.client.nowMs;
    fight.run(11);
    p.castSpell(fireball, 2);
    assert(view.casts.shown.spell == fireball && view.casts.shown.globalLeft(p.client.nowMs) == 1500);
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].request == 3 && view.answers[0].result == CastResult.casting);
    const now = p.client.nowMs;
    assert(abs(now - confirmedAt - 200) < 1e-9);        // 12 steps
    assert(view.casts.shown.spell == bolt && abs(view.casts.shown.filled(now) - (filled + (1 - filled) * 200 / 1856)) < 1e-9);
    assert(abs(view.casts.shown.globalLeft(now) - (1216 - 200)) < 1e-9);
    p.send(StopCasting(next.request));
    fight.run();
    assert(!view.casts.shown.spell && view.casts.shown.globalLeft(p.client.nowMs) == 0);
    assert(!view.units[1].casting.spell && view.ended[0].how == CastEnd.stopped);

    p.castSpell(bolt, 0);
    fight.run();
    assert(view.answers[0].result == CastResult.noTarget);
    assert(!view.casts.shown.spell && view.casts.shown.globalLeft(p.client.nowMs) == 0);
    assert(!view.cooldowns.length && !view.units[1].casting.spell);
}

unittest // A hidden unit goes away with its track. A new spawn brings its current aura slots and position.
{
    auto fight = new Fight;
    fight.run(3);
    auto p = fight.players[0], other = fight.players[1];
    p.send(p.client.move(Flags!Button.init, PI));                 // looking away
    other.castSpell(stealth, 0);
    fight.run();
    assert(2 !in p.client.world.units && other.client.world.units[2].auras[0].data.spell == stealth.value);
    const start = fight.matches.stateOf(p.session).units[1].body_.position;
    other.castSpell(sprint, 0);
    foreach (_; 0 .. 12)
    {
        other.send(other.client.move(Flags!Button(Button.forward), 0));
        fight.run();
        assert(2 !in p.client.world.units);
    }
    other.send(CancelAura(stealth.value));
    fight.run();
    const seen = &p.client.world.units[2];
    assert(seen.auras.length == 1 && seen.auras[1].data.spell == sprint.value);
    assert(seen.auras[1].remaining(p.client.world.latest) == 14_800);  // 15 s minus 12 steps
    // 12 steps in stealth then one out, at sprint speed. 7 * 1.7 * (12 * 0.7 + 1) / 60 = 1.86433 yards.
    assert(abs(fight.matches.stateOf(p.session).units[1].body_.position.x - start.x - 1.86433) < 0.0001);
    assert(seen.pose.position == start + Vec3(60.0f / 32, 0, 0) && seen.track.shown(0).position == seen.pose.position);
    other.send(CancelAura(sprint.value));
    fight.run();
    assert(!p.client.world.units[2].auras.length);
}

unittest // A stationary unit emerging from stealth must not drift if the second snapshot is delayed.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[0], other = fight.players[1];
    p.send(p.client.move(Flags!Button.init, PI));
    other.castSpell(stealth, 0);
    fight.run();
    other.send(other.client.move(Flags!Button(Button.forward), PI / 2));
    fight.run();
    other.send(other.client.move(Flags!Button.init, PI / 2));
    fight.run();
    assert(2 !in p.client.world.units);
    other.send(CancelAura(stealth.value));
    fight.run();
    // One step north at 70% of 7 yd/s gives 0.081667 yards. The nearest 1/32 yard is 3/32.
    assert(abs(fight.matches.stateOf(p.session).units[1].body_.position.y - 0.081667) < 0.00001);
    const first = p.client.world.units[2].pose;
    assert(first.at == Tick(5) && first.position.y == 3.0 / 32 && first.facing == cast(float)(PI / 2));
    fight.run();
    const seen = &p.client.world.units[2];
    assert(seen.pose.at == Tick(6) && seen.pose.position.y == 3.0 / 32);
    assert(seen.track.shown(6 + 2 * Track.delay).position == seen.pose.position);
}

unittest // Take over a running match. A previous connection's predictions cannot fill in missing messages.
{
    auto fight = new Fight;
    fight.run();
    auto old = fight.players[0];
    old.castSpell(barrier, 0);
    fight.run(100);
    old.castSpell(bolt, 2);
    fight.run(30);          // 30 ticks elapsed, or 500 ms, when somebody is back: a login takes two steps
    const original = old.client.world.units[1].casting;
    assert(original.spell == bolt.value);
    const matchId = old.client.world.area.matchId;
    auto back = fight.login(1);
    fight.players[0] = back;
    fight.run(2);
    old.collect();
    assert(old.client.closed && old.client.goodbye.reason == GoodbyeReason.replaced && !old.client.world.units.length);
    auto view = &back.client.world;
    assert(view.area.matchId == matchId && view.match.phase == MatchPhase.running && view.units.length == 2);
    assert(view.units[1].auras[0].data.spell == barrier.value);
    const state = fight.matches.stateOf(back.session);
    assert(view.cooldownLeft(barrier.value, view.latest) == toMs(freeFrom(state, state.units[0], barrier) - view.latest));
    assert(view.cooldownLeft(barrier.value, view.latest) > 0);
    assert(view.units[1].casting == original && view.casts.shown.spell == bolt);
    // 112 steps of duration give 1866 whole milliseconds. Resuming supplies no request number.
    assert(abs(view.casts.shown.filled(back.client.nowMs) - 500.0 / 1866) < 1e-9 && !back.answers);
    back.send(StopCasting(0));
    fight.run();
    assert(view.ended[0].how == CastEnd.stopped);
    back.castSpell(bolt, 2);
    fight.run();
    assert(view.answers[0].request == 1 && view.answers[0].result == CastResult.done);
}

/// Supply a single message through the same generated codecs for ordering cases.
private void deliver(T)(ref ClientState client, const T message)
{
    ByteWriter writer;
    encode(writer, message);
    client.read(messageInfoFor!T.op, writer.bytes);
}

unittest // The gate answers a ping before advancing the match, then closes both views on shutdown.
{
    auto fight = new Fight;
    foreach (uint second; 1 .. 3)
    {
        fight.run(60);
        foreach (p; fight.players)
        {
            assert(p.client.welcome == Welcome(p.session, 0, 60));
            // At 1000 and 2000 ms the clients send sequences 60 and 120. The gate sees ticks 59 and 119.
            assert(p.client.pong == Pong(60 * second, 1000 * second, 60 * second - 1));
            assert(p.client.world.lastSnapshot == 60 * second);
        }
    }
    fight.gate.close();
    fight.gate.flush();
    foreach (p; fight.players)
    {
        p.collect();
        assert(p.client.closed && p.client.goodbye.reason == GoodbyeReason.closing);
        assert(!p.client.world.own && !p.client.world.units.length);
    }
}

unittest // The dispatcher enforces session state. A refusal closes the connection.
{
    import std.exception : assertThrown;
    auto fight = new Fight;
    auto p = fight.players[0];
    assertThrown!WireException(p.client.deliver(SetTarget(2)));
    assertThrown!WireException(p.client.deliver(MatchState(1, MatchPhase.running)));
    p.client.deliver(Refused(RefusedReason.full, 30));
    assert(p.client.closed && p.client.refusal.retrySeconds == 30);
    assertThrown!WireException(p.client.deliver(Welcome(1, 0, 60)));
}

unittest // The real server splits 91 other units into 90 and 1 (audit 8, section 4.5).
{
    ClassId[92] roster = mage;
    auto fight = new Fight(roster: roster, perSide: 46);
    fight.run(2);
    foreach (p; fight.players)
        assert(p.client.world.units.length == 92 && !p.client.world.lastSnapshot);
    fight.run();                                // the first scheduled snapshot, tick 3
    foreach (p; fight.players)
    {
        const view = &p.client.world;
        assert(view.lastSnapshot == 3);
        foreach (ref unit; view.units)
            assert(unit.pose.at == Tick(3) && unit.flags.has(MoverFlag.alive));
    }
}

unittest // A split snapshot has one correction, and older poses cannot undo a new one.
{
    auto fight = new Fight;
    fight.run(3);
    auto p = fight.players[0];
    auto view = &p.client.world;
    const old = view.units[2].pose;
    const body_ = view.reported.body_;
    const posOwn = body_.position;
    Self self = {position: [posOwn.x, posOwn.y, posOwn.z], velocity: [0, 0, 0], forwardSpeed: 1, backwardSpeed: 1,
        flags: Flags!MoverFlag(MoverFlag.alive, MoverFlag.mayTurn)};
    p.client.deliver(Snapshot(6, 0, self, []));
    const reported = view.reported;
    const pos = old.position;
    auto packed = encodePosition([pos.x + 0.25f, pos.y, pos.z], view.area.origin);
    auto mover = Mover(2, packed, 0, Flags!MoverFlag(MoverFlag.alive));
    p.client.deliver(Snapshot(6, 0, self, [mover]));
    assert(view.reported == reported && view.units[2].pose.position.x == pos.x + 0.25f);
    mover.position[0] += 8;
    p.client.deliver(Snapshot(3, 0, self, [mover]));
    assert(view.lastSnapshot == 6 && view.units[2].pose.position.x == pos.x + 0.25f);
}

unittest // A later rejection arrives before the earlier queued request gets its answer.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[0];
    auto view = &p.client.world;
    p.castSpell(lance, 2);
    fight.run();
    const left = view.globalEnds.number - view.latest.number;
    fight.run(cast(uint) left - 12);          // 200 ms early, inside the queue
    p.castSpell(bolt, 2);
    fight.run();
    assert(!view.answers.length && view.casts.shown.spell == bolt);
    // An unknown spell is refused at once, even during the global cooldown.
    p.castSpell(strike, 2);
    fight.run();
    assert(view.answers[0].request == 3 && view.answers[0].result == CastResult.unknownSpell);
    assert(view.casts.shown.spell == bolt);
    fight.run(10);
    assert(view.answers[0].request == 2 && view.answers[0].result == CastResult.done);
    assert(view.units[1].casting.spell == bolt.value);
    fight.run(12);                              // 200 ms of the confirmed cast
    const before = view.units[1].casting;
    const filled = view.casts.shown.filled(p.client.nowMs);
    p.client.deliver(CastDelayed(cast(uint) view.latest.number, 1, 100));
    assert((view.units[1].casting.start - before.start).count == 6);
    assert((view.units[1].casting.end - before.end).count == 6);
    assert(abs(view.casts.shown.filled(p.client.nowMs + 100) - filled) < 1e-9);
}

unittest // An old cast launching cannot answer request 1 of the replacement connection.
{
    foreach (queueEarly; [true, false])
    {
        auto fight = new Fight;
        fight.run();
        fight.players[0].castSpell(bolt, 2);
        fight.run();
        auto back = fight.login(1);
        fight.players[0] = back;
        fight.run(2);
        const state = fight.matches.stateOf(back.session);
        const untilLaunch = (state.units[0].cast_.ends - state.now).count;
        fight.run(cast(uint) untilLaunch - (queueEarly ? 12 : 0));
        assert(!back.answers);
        back.castSpell(fireball, 2);
        fight.run(queueEarly ? 12 : 1);
        const view = &back.client.world;
        assert(back.answers == 1 && view.answers.length == 1);
        const answer = view.answers[0];
        assert(answer.request == 1 && answer.spell == fireball.value && answer.result == CastResult.done);
        assert(view.units[1].casting.spell == fireball.value && view.casts.shown.spell == fireball);
        // 12 steps = 200 ms, or one step, of a 3500 ms prediction.
        assert(abs(view.casts.shown.filled(back.client.nowMs) - (queueEarly ? 12 : 1) / 210.0) < 1e-9);
    }
}

unittest // Leaving stealth on a snapshot tick and on the two ticks between snapshots.
{
    foreach (swim; [false, true])
    {
        foreach (tick; 3 .. 6)
        {
            auto fight = new Fight(pool: swim);
            fight.run();
            auto p = fight.players[0], other = fight.players[1];
            p.send(p.client.move(Flags!Button.init, PI));
            other.castSpell(stealth, 0);
            fight.run(tick - 2);
            assert(2 !in p.client.world.units);
            const keys = swim ? Flags!Button(Button.forward) : Flags!Button(Button.forward, Button.jump);
            other.send(other.client.move(keys, 0));
            other.send(CancelAura(stealth.value));
            fight.run();
            const seen = &p.client.world.units[2];
            const expected = swim ? Medium.water : Medium.air;
            assert(seen.pose.at == Tick(tick) && seen.pose.medium == expected);
            assert(seen.flags.has(swim ? MoverFlag.inWater : MoverFlag.inAir) && seen.flags.has(MoverFlag.mayTurn));
            assert(seen.track.shown(tick + Track.delay) == seen.pose);
            fight.run(6 - tick);
            assert(p.client.world.units[2].track.shown(tick + Track.delay).medium == expected);
        }
    }
}

unittest // The first pose distinguishes a root from a stun before the next snapshot.
{
    foreach (stun; [false, true])
    {
        auto fight = new Fight(1, [mage, stun ? rogue : mage, rogue]);
        auto caster = fight.players[1], observer = fight.players[2];
        fight.run();
        if (stun)
            caster.castSpell(stealth, 0);
        // Three steps cover 0.35 yards. The observer enters sight on tick 4, with snapshot 3 still current.
        foreach (tick; 2 .. 5)
        {
            assert(1 !in observer.client.world.units);
            observer.send(observer.client.move(Flags!Button(Button.forward), 0));
            if (tick == 4)
                caster.castSpell(stun ? SpellId(20) : nova, stun ? 1 : 0);    // Cheap Shot or Frost Nova
            fight.run();
        }
        const view = &observer.client.world;
        const seen = &view.units[1];
        assert(view.lastSnapshot == 3 && seen.pose.at == Tick(4));
        assert(seen.flags.has(MoverFlag.held) && seen.flags.has(MoverFlag.mayTurn) == !stun);
    }
}

unittest // A root arrived after four predicted steps. The server used two. Replay the rest while held.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[1];
    auto view = &p.client.world;
    const start = view.own.state.body_.position;
    const forward = Flags!Button(Button.forward);
    fight.players[0].castSpell(nova, 0);
    p.send(p.client.move(forward, 0));
    fight.run();
    p.send(p.client.move(forward, 0));
    p.client.move(forward, 0);
    p.client.move(forward, 0);
    assert(abs(view.own.state.body_.position.x - start.x - 4 * 7.0 / 60) < 0.0001);
    fight.run();
    assert(view.reported.lastInput == 2 && view.own.state.lastInput == 4);
    assert(view.own.state.limits.held && view.own.state.body_.position == start);
}

unittest // Both the global cooldown on entry and a new one from the old queue come without CastAnswer.
{
    foreach (queued; [bolt, blast])                       // a long cast and an instant
    {
        auto fight = new Fight;
        fight.run(2);
        auto old = fight.players[0];
        old.castSpell(lance, 2);
        fight.run(61);                                      // tick 63, global cooldown ends at 76
        old.castSpell(queued, 2);
        fight.run();
        assert(!old.client.world.answers.length);
        auto back = fight.login(1);
        fight.players[0] = back;
        fight.run(2);                                       // tick 66, 10 steps = 166 whole ms
        const view = &back.client.world;
        assert(view.globalEnds == Tick(76) && view.casts.shown.globalLeft(back.client.nowMs) == 166);
        fight.run(10);                                      // tick 76, new global cooldown of 73 steps
        assert(!back.answers);
        if (queued == bolt)
            assert(view.units[1].casting.spell == bolt.value);
        else
            assert(!view.units[1].casting.spell && view.cooldownLeft(blast.value, view.latest) > 0);
        assert(view.globalEnds == Tick(149) && abs(view.casts.shown.globalLeft(back.client.nowMs) - 1216) < 1e-9);
        assert(fight.players[1].client.world.globalEnds == Tick.init);
    }
}

unittest // On entry the owner retains combo points, and every visible aura caster has an identity.
{
    auto fight = new Fight;
    fight.run(3);
    auto one = fight.players[0], two = fight.players[1];
    two.castSpell(strike, 1);
    fight.run();
    two.send(SetAttack(0));
    fight.run(4 * ticksPerSecond);
    assert(two.client.world.units[2].vitals.comboPoints == 1 && !one.client.world.units[2].vitals.comboPoints);
    one.castSpell(nova, 0);
    fight.run();
    assert(two.client.world.units[2].auras.length);
    // Rejoin with auras from the opponent, then rejoin the other way round to cover spawn order.
    auto back = fight.login(2);
    fight.players[1] = back;
    fight.run(2);
    assert(back.client.world.units[2].vitals.comboPoints == 1);
    assert(back.client.world.units[2].auras.length);
    foreach (ref aura; back.client.world.units[2].auras)
        assert(aura.data.caster == 1);
    fight.players[0] = fight.login(1);
    fight.run(2);
    assert(!fight.players[0].client.world.units[2].vitals.comboPoints);
    foreach (ref aura; fight.players[0].client.world.units[2].auras)
        assert(aura.data.caster == 1);
}

unittest // An old refusal arrives after the global cooldown ended on the client.
{
    auto fight = new Fight;
    fight.run(3);
    auto p = fight.players[0];
    p.castSpell(lance, 2);
    fight.run();
    auto view = &p.client.world;
    assert(view.globalEnds == Tick(77));               // tick 4 + 73 steps
    fight.run(69);
    const counter = p.rules.spell(SpellId(6));        // Counterspell, no global cooldown
    const press = p.client.press(counter.id, 2, counter.castMs, counter.globalCooldownMs);
    p.client.beginStep(80);
    assert(view.casts.shown.globalLeft(p.client.nowMs) == 0);
    // Four steps remained at tick 73. The delayed answer cannot add those 66 ms a second time.
    p.client.deliver(CastAnswer(73, press.request, counter.id.value, CastResult.cannotSee, 0, 66));
    assert(view.globalEnds == Tick(77) && view.casts.shown.globalLeft(p.client.nowMs) == 0);
}

unittest // The first turn after the stun is predicted before the client learns it must face east.
{
    auto fight = new Fight;
    auto one = fight.players[0], two = fight.players[1];
    fight.run();
    two.castSpell(stealth, 0);
    fight.run(2);
    two.castSpell(SpellId(20), 1);              // Cheap Shot
    fight.run();
    auto view = &one.client.world;
    foreach (tick; 5 .. 34)
    {
        one.send(one.client.move(Flags!Button.init, PI));
        if (tick == 5)
            assert(abs(view.own.state.body_.facing - PI) < 0.00001);
        fight.run();
        assert(fight.matches.stateOf(one.session).units[0].body_.facing == 0);
        if (tick >= 6)                          // first snapshot after the stun
        {
            assert(!view.reported.mayTurn && view.reported.body_.facing == 0 && view.own.state.body_.facing == 0);
            const flags = two.client.world.units[1].flags;
            assert(flags.has(MoverFlag.alive) && flags.has(MoverFlag.held) && !flags.has(MoverFlag.mayTurn));
        }
    }

    // Replace the connection at tick 34. They are back at 35, between snapshots 33 and 36.
    auto back = fight.login(1);
    fight.players[0] = back;
    fight.run(2);
    const before = back.client.world.own.state.body_.position;
    assert(back.client.world.lastSnapshot == 35 && back.client.world.own.state.limits.held);
    back.send(back.client.move(Flags!Button(Button.forward), PI));
    assert(back.client.world.own.state.body_.position == before && back.client.world.own.state.body_.facing == 0);
    fight.run();
    assert(fight.matches.stateOf(back.session).units[0].body_.position == before);
}

unittest // One refusal, a stop and the old queue starting, all in one step after a reconnect.
{
    auto fight = new Fight;
    fight.run();
    auto old = fight.players[0];
    old.castSpell(bolt, 2);
    fight.run(99);
    old.castSpell(fireball, 2);
    fight.run();
    assert(!old.client.world.answers.length);
    auto back = fight.login(1);
    fight.players[0] = back;
    fight.players[1].castSpell(strike, 1);
    fight.run(2);
    back.castSpell(SpellId(6), 2);              // Counterspell
    back.send(StopCasting(0));
    fight.run();
    const view = &back.client.world;
    assert(view.answers.length == 1 && view.answers[0].result == CastResult.casting);
    assert(view.ended[0].how == CastEnd.stopped && view.units[1].casting.spell == fireball.value);
    // 73 steps from tick 104 are 1216 whole ms, until tick 177.
    assert(fight.matches.stateOf(back.session).units[0].globalCooldownEnds == Tick(177));
    assert(view.globalEnds == Tick(177) && abs(view.casts.shown.globalLeft(back.client.nowMs) - 1216) < 1e-9);
}

unittest // A hidden unit becomes identifiable again after a reconnect, without a new cast or aura.
{
    foreach (casting; [false, true])
    {
        auto fight = new Fight(casting ? 1 : 0);
        auto one = fight.players[0], two = fight.players[1];
        fight.run();
        if (casting)
            one.castSpell(bolt, 2);
        else
        {
            one.send(one.client.move(Flags!Button.init, PI));
            two.castSpell(strike, 1);
        }
        fight.run();
        if (casting)
            one.send(one.client.move(Flags!Button.init, PI));
        else
            two.send(SetAttack(0));
        const hide = casting ? stealth : SpellId(23);     // Vanish
        two.castSpell(hide, 0);
        fight.run();
        assert(2 !in one.client.world.units);
        if (casting)
            assert(!one.client.world.units[1].casting.target);
        else
            assert(!one.client.world.units[1].auras[0].data.caster);
        auto back = fight.login(1);
        fight.players[0] = back;
        fight.run(2);
        auto view = &back.client.world;
        assert(2 !in view.units);
        const running = view.units[1].casting;
        if (casting)
            assert(running.spell == bolt.value && !running.target);
        else
            assert(view.units[1].auras[0].data.spell == 48 && !view.units[1].auras[0].data.caster);  // Savage Combat
        const bar = view.casts.shown;
        two.send(CancelAura(hide.value));
        fight.run();
        assert(2 in view.units);
        if (casting)
        {
            const restored = view.units[1].casting;
            assert(restored.target == 2 && restored.start == Tick(2) && restored.end == Tick(114));
            assert(view.casts.shown.filled(back.client.nowMs) == bar.filled(back.client.nowMs));
        }
        else
            assert(view.units[1].auras[0].data.caster == 2);
    }
}

unittest // A third player moves into sight after the cast started.
{
    auto fight = new Fight(1, [mage, rogue, rogue]);
    auto observer = fight.players[2];
    fight.run();
    fight.players[0].castSpell(bolt, 2);
    fight.run();
    assert(observer.client.world.units.length == 1);
    // Three steps forward at 7 yards per second cover 0.35 yards, crossing the 0.3 yard gap.
    foreach (_; 0 .. 3)
    {
        observer.send(observer.client.move(Flags!Button(Button.forward), 0));
        fight.run();
    }
    const seen = observer.client.world.units[1].casting;
    assert(seen.spell == bolt.value && seen.start == Tick(2) && seen.end == Tick(114));
    assert(!seen.target && 2 !in observer.client.world.units);
    // 30 steps in all cover 3.5 yards. The target was 3 yards beyond the caster.
    foreach (_; 3 .. 30)
    {
        observer.send(observer.client.move(Flags!Button(Button.forward), 0));
        fight.run();
    }
    const updated = observer.client.world.units[1].casting;
    assert(2 in observer.client.world.units && updated.target == 2);
    assert(updated.start == seen.start && updated.end == seen.end);
}

unittest // A missile ends the match while the next cast is in progress.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[0];
    const view = &p.client.world;
    foreach (i; 0 .. 60 * 60)
    {
        if (i % 20 == 0)
            p.castSpell(bolt, 2);
        fight.run();
        if (view.match.phase == MatchPhase.over)
            break;
    }
    assert(view.match.phase == MatchPhase.over && view.units[1].casting.spell == bolt.value);
    assert(!view.casts.shown.spell);
    fight.run(5 * ticksPerSecond);              // halfway through the ten-second wait
    assert(view.match.phase == MatchPhase.over && !view.casts.shown.spell);

    // Replay the result arriving between a press and its answer.
    auto late = new Fight;
    late.run();
    auto other = late.players[0];
    other.castSpell(bolt, 2);
    assert(other.client.world.casts.shown.spell == bolt);
    other.client.deliver(view.match);
    assert(!other.client.world.casts.shown.spell && other.client.world.casts.shown.globalLeft(other.client.nowMs) == 0);
}

unittest // A spell restores energy between the normal regeneration updates.
{
    auto fight = new Fight(3, [rogue, rogue]);
    auto one = fight.players[0], two = fight.players[1];
    fight.run();
    one.castSpell(strike, 2);
    fight.run();
    const injured = two.client.world.units[2].vitals.health;
    assert(injured < one.client.world.units[2].vitals.health);
    one.send(SetTarget(2));
    fight.run();
    assert(one.client.world.units[2].vitals.health == injured);

    // Unit 1 is unselected. The first update is due 15 steps after the spawn at tick 1.
    fight.run(12);
    assert(two.client.world.units[1].vitals.power == 100);
    fight.run();
    const energy = two.client.world.units[1].vitals;
    // 45 energy spent, 36 refunded and 15 steps of 12.5 energy per second.
    assert(energy.tick == 16 && energy.power == 94);
    two.send(SetTarget(1));
    fight.run(45);
    one.castSpell(strike, 2);
    fight.run(29);
    const state = fight.matches.stateOf(one.session);
    const power = state.rules.class_(rogue).power;
    // Back at 100 before tick 62. After spending 45, 29 steps restore 6.04 energy.
    assert(state.now == Tick(90) && state.units[0].powers[power].whole == 61);
    foreach (p; fight.players)
        assert(p.client.world.units[1].vitals.power == 60);  // one regenerated point is still waiting
    fight.run();
    // Combat Potency grants 15 at tick 91. Both viewers must get all 61 + 15 immediately.
    assert(state.units[0].powers[power].whole == 76);
    foreach (p; fight.players)
    {
        const seen = p.client.world.units[1].vitals;
        assert(seen.tick == 91 && seen.power == 76);
    }
}

unittest // A viewer selects a unit one step after a power gain that has yet to reach observers.
{
    auto fight = new Fight(3, [rogue, rogue]);
    auto one = fight.players[0], two = fight.players[1];
    fight.run(3);
    one.castSpell(strike, 2);
    fight.run(60);
    one.castSpell(strike, 2);
    fight.run(30);
    // The same 61 + 15 as above, two ticks later. Unit 2 has only seen the report from tick 91.
    assert(one.client.world.units[1].vitals.power == 76 && one.client.world.units[1].vitals.tick == 93);
    assert(two.client.world.units[1].vitals.power == 60 && two.client.world.units[1].vitals.tick == 91);
    two.send(SetTarget(1));
    fight.run();
    const seen = two.client.world.units[1].vitals;
    assert(seen.power == 76 && seen.tick == 94 && !seen.comboPoints);
}

unittest // Neither player selects a target. The last hit can land between the usual 15-step updates.
{
    auto fight = new Fight(70, [rogue, rogue]);
    auto one = fight.players[0], two = fight.players[1];
    fight.run(2);
    one.send(SetAttack(2));
    two.send(SetAttack(1));
    foreach (i; 0 .. 60 * ticksPerSecond)
    {
        if (i % ticksPerSecond == 0)
            one.castSpell(strike, 2);
        if (i % ticksPerSecond == 8)
            two.castSpell(strike, 1);
        fight.run();
        if (one.client.world.match.phase == MatchPhase.over)
            break;
    }
    const state = fight.matches.stateOf(one.session);
    assert(state.ended);
    foreach (p; fight.players)
        foreach (ref unit; state.units)
        {
            const seen = p.client.world.units[cast(ushort) unit.id.value].vitals;
            assert(seen.health == unit.health);
            assert(seen.health + p.damage[seen.unit] == p.client.world.units[seen.unit].maxHealth);
            assert(seen.power == unit.powers[state.rules.class_(unit.class_).power].whole);
            assert(seen.comboPoints == (unit.id.value == p.you ? unit.comboPoints : 0));
        }
}

unittest // Time runs out with both sides alive. The match clock comes from the last MatchState.
{
    auto fight = new Fight;
    fight.run();
    const start = fight.players[0].client.world.match;
    assert(start.tick == 1 && start.phase == MatchPhase.running && start.secondsLeft == 1500);
    fight.run(60 * ticksPerSecond - 1);
    fight.players[0] = fight.login(1);
    fight.run(2);
    const back = fight.players[0].client.world.match;
    assert(back.tick == 3601 && back.secondsLeft == 1440);
    // 1,500 seconds at 60 steps per second. The draw is on tick 90,000.
    fight.run(90_000 - 3602 - 1);
    foreach (p; fight.players)
        assert(p.client.world.match.phase == MatchPhase.running);
    fight.run();
    foreach (p; fight.players)
    {
        const view = &p.client.world;
        const state = fight.matches.stateOf(p.session);
        assert(state.ended && state.now == Tick(90_000));
        assert(view.match.secondsLeft == 0 && view.match.winner == 255 && view.match.deaths == [0, 0]);
        const last = Sample.take(state, p.you, p.received, fight.plan.kind.sendEvery);
        last.check(*view, p.rules, p.you);
    }
}

unittest // Rejoin a jump between scheduled snapshots. The first prediction must continue the arc.
{
    auto fight = new Fight;
    fight.run(5);
    auto old = fight.players[0];
    const start = old.client.world.own.state.body_.position.z;
    old.send(old.client.move(Flags!Button(Button.jump), 0));
    fight.run();
    auto back = fight.login(1);
    fight.players[0] = back;
    fight.run(2);                                     // tick 8, normally between snapshots 6 and 9
    auto view = &back.client.world;
    const state = fight.matches.stateOf(back.session);
    const body_ = state.units[0].body_;
    assert(view.lastSnapshot == 8 && view.own.state.body_.medium == Medium.air);
    assert(view.own.state.body_.velocity == body_.velocity && view.own.shown == body_.position);
    // data/baseline/movement.txt. Height at 3/60 and 4/60 seconds is 7.9555 t - 19.2911 t² / 2.
    assert(abs(view.own.shown.z - start - 0.373661) < 0.00001);
    back.send(back.client.move(Flags!Button.init, 0));
    const predicted = view.own.state.body_.position;
    assert(abs(predicted.z - start - 0.487498) < 0.00001);
    fight.run();
    assert(state.units[0].body_.position == predicted);
}

unittest // On rejoining, a delayed first snapshot must not allow movement with guessed limits.
{
    auto fight = new Fight;
    fight.run(2);
    auto two = fight.players[1];
    two.castSpell(stealth, 0);
    fight.run();
    two.castSpell(SpellId(20), 1);              // Cheap Shot
    fight.run();
    fight.line = LinkSimulation(100, 0, 2, 100);
    fight.lineSeed = 17;                        // ours, seed 18 separates spawn and snapshot for account 1
    auto back = fight.login(1);
    fight.players[0] = back;
    auto view = &back.client.world;
    bool waited;
    foreach (_; 0 .. ticksPerSecond)
    {
        fight.run();
        if (view.lastSnapshot)
            break;
        if (1 in view.units)
        {
            waited = true;
            assert(view.own is null);
        }
    }
    assert(waited && view.own && view.own.state.limits.held && !view.own.state.mayTurn);
    const start = view.own.shown;
    back.send(back.client.move(Flags!Button(Button.forward), PI));
    assert(view.own.shown == start && view.own.state.body_.facing == 0);
}

unittest // Loss holds the start and a later refusal until both arrive in the same step.
{
    auto fight = new Fight(1, [mage, mage], LinkSimulation(100, 0, 2, 100), 24);
    auto one = fight.players[0], two = fight.players[1];
    fight.run(61);
    one.castSpell(bolt, two.you);
    two.castSpell(bolt, one.you);
    fight.run(5);
    one.castSpell(fireball, two.you);
    two.castSpell(fireball, one.you);
    fight.run(13);
    const view = &two.client.world;
    assert(view.answers.length == 2 && view.answers[0].tick == 62 && view.answers[0].result == CastResult.done);
    assert(view.answers[1].tick == 68 && view.answers[1].result == CastResult.casting);
    assert(view.latest == Tick(68) && view.globalEnds == Tick(135) && view.units[two.you].casting.end == Tick(174));
    const bar = view.casts.shown;
    const now = two.client.nowMs;
    // 67 steps of global cooldown and 106 of cast time remain. The key was pressed 18 steps ago.
    assert(abs(bar.globalLeft(now) - 1116) < 1e-9);
    assert(bar.spell == bolt && abs(bar.filled(now) - 18.0 / 180) < 1e-9);
    assert(bar.filled(now + 1750) < 1 && bar.filled(now + 1767) == 1);
}

unittest // Damage on or just before the launch tick can still push the cast back after a burst.
{
    foreach (hit; [113, 114])
    {
        auto fight = new Fight(1, [mage, mage]);
        auto one = fight.players[0], two = fight.players[1];
        fight.run();
        one.castSpell(bolt, 2);
        fight.run(110);
        const view = &one.client.world;
        assert(view.units[1].casting.end == Tick(114));
        // Server ticks 111 through the hit arrive in one local step.
        foreach (tick; 112 .. hit + 1)
        {
            if (tick == hit)
                two.castSpell(blast, 1);
            --fight.step;
            fight.run();
        }
        assert(view.latest == Tick(hit) && view.units[1].casting.end == Tick(144));
        const bar = view.casts.shown;
        const now = one.client.nowMs;
        // The first step filled 1/180. Confirmation left 1856 ms. At step 111 another 109 steps have passed.
        const rate = (179.0 / 180) / 1856;
        const before = hit == 114 ? 1 : 1.0 / 180 + rate * (109 * 1000.0 / 60);
        const after = before - rate * 500;
        const left = hit == 114 ? 500 : 516;
        assert(abs(bar.filled(now) - after) < 1e-9);
        assert(abs(bar.filled(now + 200) - (after + (1 - after) * 200 / left)) < 1e-9);
        assert(abs(bar.filled(now + left) - 1) < 1e-9);
        fight.run(144 - hit);
        assert(view.ended[0].how == CastEnd.launched && !view.casts.shown.spell);
    }
}

unittest // A ping reply can bring a newer area tick while the next snapshot is still in flight.
{
    auto fight = new Fight(1, [mage, mage], LinkSimulation(100, 55, 2, 100), 53);
    fight.run(52);
    auto p = fight.players[0];
    p.castSpell(bolt, fight.players[1].you);
    fight.run(18);
    const view = &p.client.world;
    assert(p.client.pong.tick == 61 && view.lastSnapshot == 60);
    assert(view.globalEnds == Tick(126) && view.units[p.you].casting.end == Tick(165));
    // At 60 Hz the global cooldown has 65 steps (1083 ms) left and the cast has 104 (1733 ms).
    const bar = view.casts.shown;
    assert(abs(bar.globalLeft(p.client.nowMs) - 1083) < 1e-9);
    assert(bar.filled(p.client.nowMs + 1716) < 1 && abs(bar.filled(p.client.nowMs + 1733) - 1) < 1e-9);
    const spell = p.rules.spell(fireball);
    const press = p.client.press(fireball, fight.players[1].you, spell.castMs, spell.globalCooldownMs);
    assert(view.latest == Tick(61) && press.tick == 61);
}

unittest // Two inputs arrive together. The snapshot acknowledges the backstep but not the jump.
{
    auto fight = new Fight;
    fight.run(2);
    auto p = fight.players[0];
    auto view = &p.client.world;
    const start = view.own.state.body_.position;
    const back = p.client.move(Flags!Button(Button.back), 0);
    assert(back.newest == 1 && back.inputs[0].flags == Flags!MoveButton(MoveButton.back));
    p.send(back);
    const jump = p.client.move(Flags!Button(Button.back, Button.jump), 0);
    assert(jump.newest == 2 && jump.inputs[0].flags == Flags!MoveButton(MoveButton.back, MoveButton.jump));
    p.send(jump);

    // movement.txt gives 4.5 / 60 yards per step and 7.9555 / 60 - 19.2911 / (2 * 60²) yards up.
    const predicted = view.own.state.body_;
    assert(predicted.medium == Medium.air && predicted.velocity.x == -4.5f);
    assert(abs(predicted.position.x - start.x + 0.15) < 0.00001);
    assert(abs(predicted.position.z - start.z - 0.129912) < 0.00001);
    fight.run();
    assert(view.reported.lastInput == 1 && view.reported.body_.medium == Medium.ground);
    assert(abs(view.reported.body_.position.x - start.x + 0.075) < 0.00001);
    assert(view.own.state.at == Tick(3) && view.own.state.lastInput == 2);
    assert(view.own.state.body_ == predicted && view.own.shown == predicted.position);
    fight.run();
    assert(fight.matches.stateOf(p.session).units[0].body_ == predicted);
}

unittest // While one client paused the server used six guesses. The next local press must be number 8.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[1];
    auto view = &p.client.world;
    const start = view.own.state.body_.position;
    p.send(p.client.move(Flags!Button(Button.forward), 0));
    fight.run();
    fight.run(6, p);                                // ticks 3 through 8
    const late = p.client.move(Flags!Button.init, 0);
    assert(late.newest == 2);
    p.send(late);
    fight.run();                                    // tick 9, stopped after the six guesses
    assert(view.reported.lastInput == 7 && view.reported.at == Tick(9));
    assert(abs(view.reported.body_.position.x - start.x - 7 * 7.0 / 60) < 0.00001);
    assert(view.own.state == view.reported);
    assert(!view.own.recent(8).length);
    // Show the correction gradually. The local unit had run for just one step before the reply.
    assert(abs(view.own.shown.x - start.x - 7.0 / 60) < 0.00001);
    const fresh = p.client.move(Flags!Button(Button.left), 0);
    assert(fresh.newest == 8 && fresh.lastSnapshot == 9);
    const recent = view.own.recent(8);
    assert(recent.length == 1 && recent[0].number == 8);
    p.send(fresh);
    fight.run();
    const position = fight.matches.stateOf(p.session).units[1].body_.position;
    assert(abs(position.y - start.y - 7.0 / 60) < 0.00001 && view.own.state.body_.position == position);
    // After one step, 85% of the six guessed steps remains. 6 * 7/60 * 0.85 = 0.595 yards.
    assert(abs(position.x - view.own.shown.x - 0.595) < 0.00001 && view.own.shown.y == position.y);
}

unittest // Draining three seconds of snapshots at once should leave a correct prediction in place.
{
    auto fight = new Fight;
    fight.run(3);
    auto p = fight.players[0];
    auto view = &p.client.world;
    const start = view.own.state.body_.position;
    foreach (_; 0 .. 180)
    {
        p.client.beginStep(fight.step + 1);
        p.send(p.client.move(Flags!Button(Button.forward), 0));
        fight.run(1, p);                            // the player keeps sending but reads nothing
    }
    const predicted = view.own.state.body_.position;
    assert(abs(predicted.x - start.x - 21) < 0.0001);   // three seconds at 7 yards per second
    assert(view.lastSnapshot == 3 && view.own.shown == predicted);
    const pending = view.own.recent(180);
    assert(pending.length == 180 && pending[0].number == 1 && pending[$ - 1].number == 180);
    assert(fight.matches.stateOf(p.session).units[0].body_.position == predicted);
    p.collect();
    assert(view.lastSnapshot == 183 && view.reported.lastInput == 180);
    assert(view.own.state.body_.position == predicted && view.own.shown == predicted);
}

unittest // Each key must reach both the local input history and the packet, even on dry ground.
{
    auto fight = new Fight;
    fight.run();
    auto p = fight.players[0];
    const keys = [Button.forward, Button.back, Button.left, Button.right, Button.rise, Button.sink, Button.jump];
    const wire = [MoveButton.forward, MoveButton.back, MoveButton.left, MoveButton.right, MoveButton.rise, MoveButton.sink, MoveButton.jump];
    foreach (i, key; keys)
    {
        const buttons = Flags!Button(key);
        const packet = p.client.move(buttons, 0);
        const saved = p.client.world.own.recent(1);
        assert(saved.length == 1 && saved[0].number == i + 1 && saved[0].buttons == buttons);
        assert(packet.newest == i + 1 && packet.inputs[0].flags == Flags!MoveButton(wire[i]));
        const predicted = p.client.world.own.state.body_;
        if (key == Button.right)
            assert(predicted.velocity.y == -7);      // strafe south while facing east
        p.send(packet);
        fight.run();
        assert(fight.matches.stateOf(p.session).units[0].body_ == predicted);
    }
}

unittest // A root corrects a prediction just below or just above the three-yard smoothing limit.
{
    foreach (steps; [25, 26])
    {
        auto fight = new Fight;
        fight.run();
        auto p = fight.players[1];
        auto view = &p.client.world;
        const start = view.own.state.body_.position;
        fight.players[0].castSpell(nova, 0);
        fight.run(1, p);
        foreach (_; 0 .. steps)
        {
            p.client.beginStep(fight.step + 1);
            p.send(p.client.move(Flags!Button(Button.forward), 0));
            fight.run(1, p);
        }
        // 25 steps cover 2.91667 yards, 26 cover 3.03333.
        const predicted = view.own.shown;
        assert(abs(predicted.x - start.x - steps * 7.0 / 60) < 0.0001);
        p.collect();
        assert(view.own.state.limits.held && view.own.state.body_.position == start);
        assert(view.own.shown == (steps == 25 ? predicted : start));
    }
}

unittest // An interrupt clears the local bar and global timer immediately. The school stays locked.
{
    auto fight = new Fight(1, [mage, mage]);
    auto one = fight.players[0], two = fight.players[1];
    const counter = SpellId(6);                       // Counterspell
    fight.run();
    one.castSpell(barrier, 0);
    fight.run(100);
    auto view = &one.client.world;
    const barrierEnd = view.cooldowns[barrier.value];
    one.castSpell(bolt, 2);
    fight.run(20);                                    // started at tick 102, still casting at 121
    assert(view.casts.shown.spell == bolt && view.casts.shown.globalLeft(one.client.nowMs) > 0);
    two.castSpell(counter, 1);
    fight.run();
    assert(view.latest == Tick(122) && !view.units[1].casting.spell);
    assert(!view.casts.shown.spell && view.casts.shown.globalLeft(one.client.nowMs) == 0);
    // Eight seconds lock frost through tick 601. Fire remains available and the longer barrier timer survives.
    assert(view.cooldownLeft(bolt.value, view.latest) == 8000 && view.cooldowns[lance.value] == Tick(602));
    assert(!view.cooldownLeft(fireball.value, view.latest));
    assert(barrierEnd > Tick(602) && view.cooldowns[barrier.value] == barrierEnd);
    assert(!two.client.world.cooldownLeft(bolt.value, view.latest));
    one.castSpell(bolt, 2);
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].result == CastResult.lockedOut);
    assert(!view.casts.shown.spell && view.casts.shown.globalLeft(one.client.nowMs) == 0);
    assert(view.cooldowns[bolt.value] == Tick(602));
}

unittest // Cancelling or replacing a queued press uncovers the confirmed cast underneath it.
{
    foreach (replace; [false, true])
    {
        auto fight = new Fight;
        fight.run();
        auto p = fight.players[0];
        auto view = &p.client.world;
        p.castSpell(bolt, 2);
        fight.run(92);                             // Frostbolt started at 2 and launches at 114
        p.castSpell(fireball, 2);                  // request 2 enters the queue at tick 94
        fight.run(5);
        assert(!view.answers.length && view.casts.shown.spell == fireball);
        if (replace)
            p.castSpell(lance, 2);
        else
            p.send(StopCasting(2));
        fight.run();
        assert(view.answers.length == 1 && view.answers[0].request == 2 && view.answers[0].result == CastResult.dropped);
        const bar = view.casts.shown;
        // At tick 99, 97 steps have elapsed since confirmation. Only the replacement can have a global timer.
        const filled = 1.0 / 180 + (179.0 / 180) * (97 * 1000.0 / 60) / 1856;
        assert(bar.spell == bolt && abs(bar.filled(p.client.nowMs) - filled) < 1e-9);
        assert(abs(bar.globalLeft(p.client.nowMs) - (replace ? 1500 - 1000.0 / 60 : 0)) < 1e-9);
        fight.run(15);
        assert(!view.casts.shown.spell);
        if (replace)
            assert(view.answers.length == 1 && view.answers[0].request == 3 && view.answers[0].result == CastResult.done);
        else
            assert(!view.answers.length);
    }
}

unittest // A new press on the first ready tick starts before the spell waiting in the queue.
{
    auto fight = new Fight(1, [mage, mage]);
    fight.run();
    auto p = fight.players[0];
    auto view = &p.client.world;
    p.castSpell(lance, 2);
    fight.run(62);
    assert(view.globalEnds == Tick(75));           // started at tick 2, 73 steps of global cooldown
    p.castSpell(fireball, 2);                      // request 2 reaches the queue at tick 64
    fight.run(11);
    assert(p.answers == 1 && view.casts.shown.spell == fireball);
    p.castSpell(bolt, 2);                          // request 3 arrives exactly on tick 75
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].request == 3 && view.answers[0].result == CastResult.done);
    assert(view.units[1].casting.spell == bolt.value && view.units[1].casting.end == Tick(187));
    const bar = view.casts.shown;
    assert(bar.spell == bolt && abs(bar.filled(p.client.nowMs) - 1.0 / 180) < 1e-9);
    assert(abs(bar.globalLeft(p.client.nowMs) - 1216) < 1e-9);
    fight.run(111);
    assert(view.casts.shown.spell == bolt && !view.casts.shown.globalLeft(p.client.nowMs));
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].request == 2 && view.answers[0].result == CastResult.done);
    assert(view.units[1].casting.spell == fireball.value && view.casts.shown.spell == fireball);
    // 11 steps visible before the newer press, out of 210 steps predicted for Fireball.
    assert(abs(view.casts.shown.filled(p.client.nowMs) - 11.0 / 210) < 1e-9);
}

unittest // Time spent casting another spell must not fill a hidden queued bar before it starts.
{
    auto fight = new Fight(1, [mage, mage]);
    fight.run();
    auto p = fight.players[0];
    auto view = &p.client.world;
    p.castSpell(lance, 2);
    fight.run(62);
    p.castSpell(bolt, 2);
    fight.run(11);
    p.castSpell(fireball, 2);
    fight.run();
    assert(view.units[1].casting.end == Tick(245)); // 2824 ms from tick 75, rounded up to 170 steps
    fight.run(170);
    assert(view.answers.length == 1 && view.answers[0].request == 2 && view.answers[0].result == CastResult.done);
    // 182 steps passed since the key press. Only 11 of those steps were visible.
    assert(view.casts.shown.spell == bolt && abs(view.casts.shown.filled(p.client.nowMs) - 11.0 / 180) < 1e-9);
    // After 928 ms the resumed cast should have filled half the remaining part.
    assert(abs(view.casts.shown.filled(p.client.nowMs + 928) - (11.0 / 180 + 169.0 / 360)) < 1e-9);
}

unittest // A queued cast can wait through several instants on successive global cooldowns.
{
    auto fight = new Fight(1, [mage, mage]);
    fight.run();
    auto p = fight.players[0];
    auto view = &p.client.world;
    p.castSpell(lance, 2);
    fight.run(68);
    p.castSpell(bolt, 2);                         // request 2, pressed at 69 and queued at 70
    fight.run(2);
    p.castSpell(SpellId(6), 2);                   // Counterspell, outside the global cooldown
    fight.run(3);
    assert(p.answers == 2 && view.casts.shown.spell == bolt);
    foreach (tick; [75, 148, 221])
    {
        p.castSpell(lance, 2);
        fight.run();
        assert(view.answers.length == 1 && view.answers[0].tick == tick && view.answers[0].result == CastResult.done);
        assert(abs(view.casts.shown.globalLeft(p.client.nowMs) - 1216) < 1e-9);
        assert(!view.casts.shown.spell && !view.units[1].casting.spell);
        fight.run(72);
    }
    fight.run();
    assert(view.answers.length == 1 && view.answers[0].tick == 294 && view.answers[0].request == 2);
    // Only the five steps before the press at 74 counted towards the predicted three seconds.
    const bar = view.casts.shown;
    assert(bar.spell == bolt && abs(bar.filled(p.client.nowMs) - 5.0 / 180) < 1e-9);
    assert(abs(bar.filled(p.client.nowMs + 928) - (5.0 / 180 + 175.0 / 360)) < 1e-9);
}

unittest // A teammate survives, so the death between snapshots does not end this match.
{
    foreach (medium; [Medium.ground, Medium.air, Medium.water])
    {
        const jump = medium == Medium.air;
        auto fight = new Fight(0, [rogue, rogue, rogue, rogue], perSide: 2, pool: medium == Medium.water);
        fight.run();
        auto attacker = fight.players[0], victim = fight.players[1];
        attacker.send(SetAttack(2));
        foreach (_; 0 .. 42)
        {
            attacker.castSpell(strike, 2);
            fight.run(60);
        }
        attacker.castSpell(strike, 2);
        if (jump)
        {
            // Move 17 * 7/60 yards closer. Only the attacker will be within combat reach during Vanish.
            foreach (_; 0 .. 17)
            {
                attacker.send(attacker.client.move(Flags!Button(Button.forward), 0));
                fight.run();
            }
            attacker.send(attacker.client.move(Flags!Button.init, 0));
            fight.run(42);
            victim.send(victim.client.move(Flags!Button(Button.jump), PI));
            victim.castSpell(SpellId(23), 0);            // Vanish
            fight.run();
            assert(2 !in fight.players[2].client.world.units);
        }
        else
        {
            // Move from tick 2576. On land let the server guess the remaining inputs.
            fight.run(54);
            foreach (tick; 2576 .. 2582)
            {
                if (medium == Medium.water || tick == 2576)
                    victim.send(victim.client.move(Flags!Button(Button.forward), PI));
                fight.run();
            }
        }
        const previous = attacker.client.world.units[2].pose;
        auto view = &victim.client.world;
        assert(view.units[2].vitals.health && view.lastSnapshot == 2580);
        const start = view.reported.body_.position;
        if (medium == Medium.ground)
            assert(abs(view.own.shown.x - start.x - 4 * 0.035) < 0.00001);  // four guessed steps to smooth away
        attacker.castSpell(strike, 2);
        fight.run(1, victim);
        // This input was already guessed on the server. Its late prediction must leave no slide.
        victim.send(victim.client.move(Flags!Button(Button.forward), 0));
        victim.collect();
        assert(view.match.phase == MatchPhase.running && view.match.deaths == [0, 1]);
        assert(view.units[2].vitals.health == 0 && view.units[2].vitals.tick == 2582);
        assert(!view.own.state.alive && !view.own.state.mayTurn);
        foreach (p; fight.players)
            assert(p.client.world.lastSnapshot == 2582 && !p.client.world.units[2].flags.has(MoverFlag.alive));
        assert(view.reported.lastInput == (jump ? 2 : 7));
        // No steering after death. At 2/60 and 3/60 seconds, height is 7.9555 t - 19.2911 t² / 2.
        const at = view.own.state.body_;
        assert(at.medium == medium);
        // Crippling Poison slows by 70%. One step covers 7 * 0.3 / 60 running or 4.722 * 0.3 / 60 swimming.
        const x = start.x - (jump ? 0 : medium == Medium.water ? 0.02361 : 0.035);
        assert(abs(at.position.x - x) < 0.00001 && view.own.shown == at.position);
        const seen = &attacker.client.world.units[2];
        assert(seen.pose.at == Tick(2582) && seen.pose.medium == medium);
        if (jump)
        {
            assert(fight.players[2].client.world.units[2].pose == seen.pose);
            // The first two steps rose 0.254466 yards, rounded to 8/32. Project one step further.
            assert(seen.track.shown(2583 + Track.delay).position.z == seen.pose.position.z + 4.0 / 32);
        }
        else
        {
            // Tick 2581 is halfway between the last two reported positions.
            assert(previous.at == Tick(2580) && previous.position.x > seen.pose.position.x);
            assert(seen.track.shown(2581 + Track.delay).position.x == (previous.position.x + seen.pose.position.x) / 2);
            assert(seen.track.shown(2582 + 2 * Track.delay).position == seen.pose.position);
        }
        assert(abs(at.position.z - start.z - (jump ? 0.254466 : 0)) < 0.00001);
        victim.send(victim.client.move(Flags!Button(Button.forward, Button.jump), 0));
        assert(view.own.state.body_.position.x == at.position.x && view.own.state.body_.facing == at.facing);
        fight.run();
        const position = fight.matches.stateOf(victim.session).units[1].body_.position;
        assert(view.own.shown == position && position.x == at.position.x);
        assert(abs(position.z - start.z - (jump ? 0.373661 : 0)) < 0.00001);
    }
}
