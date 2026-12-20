/// The match as told to one player. Only the local movement and cast bar run ahead.
module engine.client.state;

import engine.client.predict.casting : CastPrediction;
import engine.client.predict.moving : Prediction = Mover;
import engine.client.view.track : Pose, ServerClock, Track;
import engine.core.bytes : WireException;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : fromMs, Tick, ticksPerSecond, toMs;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, OwnState;
import engine.game.defs : MovementDef, SpellId;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body, Medium, Stored;
import engine.protocol;

struct SeenAura
{
    AuraState data;
    Tick at;

    uint remaining(Tick now) const
    {
        return toMs(at + fromMs(data.remainingMs) - now);
    }
}

struct SeenCast
{
    uint spell;
    ushort target;
    Tick start, end;
}

struct SeenUnit
{
    UnitKind kind;
    uint definition;
    ushort owner;
    ubyte side, level;
    string name;
    uint maxHealth;
    PowerKind powerKind;
    ushort maxPower;
    Vitals vitals;
    SeenAura[ubyte] auras;             /// by the server's slot
    SeenCast casting;
    Pose pose;                         /// last received, before interpolation
    Flags!MoverFlag flags;
    Track track;
}

/// Replaced as a whole on every EnterArea, even on the same connection.
struct Picture
{
    EnterArea area;
    MatchState match;
    SeenUnit[ushort] units;
    Tick latest, globalEnds;
    Stored[SpellId] uses;
    SpellId[uint] corrected;          /// an instant prediction became a cast
    Tick[uint] cooldowns;              /// when each spell is ready, including school locks
    uint lastSnapshot;
    OwnState reported;
    Prediction* own;                   /// null until the first full movement state on re-entry
    ServerClock clock;
    CastPrediction casts;
    CombatHit[] hits;
    CastAnswer[] answers;
    // tell pairs a success with our next start or instant launch, even across reads.
    private CastAnswer accepted;
    uint castRequest;                /// owner only, never inherited with a visible cast
    CastEnded[] ended;
    uint[] endRequests;
    size_t[] hitsBeforeEnd;            /// Number of hits already received at each cast ending in this step.
    AuraChanged[] removed;

    uint cooldownLeft(uint spell, Tick now) const
    {
        return toMs(cooldowns.get(spell, Tick.init) - now);
    }
}

/// Audit 8, section 5.3. Ours, like the server's.
enum uint warnsAfter = 3 * ticksPerSecond, givesUpAfter = 10 * ticksPerSecond;

/// One per connection. The app supplies local step numbers and drains packets on the main thread.
struct ClientState
{
    private const(CollisionMap) map;
    private MovementDef movement;
    private ulong step;
    private uint nextRequest;
    private uint silentFor;             /// steps that the app ran. A pause of its own says nothing about the server
    private Input[] inputs;

    State state = State.newConnection;
    Welcome welcome;
    Pong pong;
    bool closed;
    Refused refusal;
    Goodbye goodbye;
    Picture world;

    this(const CollisionMap map, const MovementDef movement)
    {
        this.map = map;
        this.movement = movement;
        inputs = new Input[1];
    }

    /// Events last until the next local step. Persistent state uses server ticks.
    void beginStep(ulong step)
    {
        this.step = step;
        silentFor++;
        world.corrected = null;
        world.hits.length = world.answers.length = world.removed.length = 0;
        world.ended.length = world.endRequests.length = world.hitsBeforeEnd.length = 0;
    }

    /// Send a nonzero reply before any commands for the new match.
    AreaReady read(ushort op, const(ubyte)[] bytes)
    {
        if (closed)
            throw new WireException("message after disconnect");
        silentFor = 0;
        Dispatcher!(Direction.toClient, ClientState).dispatch(this, state, op, bytes);
        return op == Opcode.enterArea ? AreaReady(world.area.matchId) : AreaReady.init;
    }

    /// One packet per step on our ordered stream. Encode it before the next step reuses the buffer.
    MoveInput move(Flags!Button buttons, float facing)
    in (world.own !is null && world.match.phase != MatchPhase.over)
    {
        const angle = encodeFacing(facing);
        world.own.step(buttons, cast(float) decodeFacing(angle));
        Flags!MoveButton flags;
        static foreach (name; __traits(allMembers, Button))
            if (buttons.has(__traits(getMember, Button, name)))
                flags.add(__traits(getMember, MoveButton, name));
        inputs[0] = Input(flags, angle);
        return MoveInput(world.own.state.lastInput, world.lastSnapshot, inputs);
    }

    /// After local checks. The caller supplies the expected times, never a result.
    CastSpell press(SpellId spell, ushort target, uint castMs, uint globalMs, bool waitForStart = false)
    in (world.own !is null && world.match.phase != MatchPhase.over)
    {
        world.casts.press(++nextRequest, spell, castMs, globalMs, nowMs, waitForStart);
        return CastSpell(nextRequest, spell.value, target, cast(uint) world.latest.number);
    }

    /// The server answers every ping, so it has said nothing for too long.
    bool isQuiet() const
    {
        return silentFor > warnsAfter;
    }

    bool isLost() const
    {
        return silentFor > givesUpAfter;
    }

    double nowMs() const
    {
        return step * 1000.0 / ticksPerSecond;
    }

    @Handles(State.newConnection) void on(in Welcome m)
    {
        welcome = m;
        state = State.loggedIn;
    }

    @Handles(State.newConnection) void on(in Refused m)
    {
        refusal = m;
        closed = true;
    }

    @Handles(State.afterLogin) void on(in Pong m)
    {
        pong = m;
        if (state == State.inArea && m.tick)
            heard(m.tick);
    }

    @Handles(State.all) void on(in Goodbye m)
    {
        goodbye = m;
        closed = true;
        world = Picture.init;
    }

    @Handles(State.afterLogin) void on(in EnterArea m)
    {
        state = State.inArea;
        world = Picture.init;
        world.area = m;
        heard(m.tick);
    }

    @Handles(State.inArea) void on(in SpawnUnit m)
    {
        if (!m.unit || m.unit in world.units)
            throw new WireException("invalid spawn");
        const at = heard(m.tick);
        SeenUnit unit = SeenUnit(m.kind, m.definition, m.owner, m.side, m.level, m.name, m.maxHealth, m.powerKind, m.maxPower);
        unit.vitals = Vitals(m.tick, m.unit, m.health, m.power);
        unit.flags = m.flags;
        foreach (aura; m.auras)
            unit.auras[aura.slot] = SeenAura(aura, at);
        unit.pose = Pose(at, vector(m.position), cast(float) decodeFacing(m.facing), medium(m.flags));
        if (m.unit != world.area.you)
            unit.track.heard(unit.pose);
        else if (!world.area.tick)
        {
            // Only a new match starts at rest. Re-entry needs velocity and limits from the snapshot.
            Body body_ = {position: unit.pose.position, facing: unit.pose.facing, medium: unit.pose.medium};
            world.reported = OwnState(at, 0, body_, MoveLimits(m.flags.has(MoverFlag.held)),
                m.flags.has(MoverFlag.mayTurn), m.flags.has(MoverFlag.alive));
            world.own = new Prediction(map, movement, world.reported);
        }
        world.units[m.unit] = unit;
    }

    @Handles(State.inArea) void on(in RemoveUnit m)
    {
        heard(m.tick);
        world.units.remove(m.unit);
        foreach (ref unit; world.units)
        {
            if (unit.casting.target == m.unit)
                unit.casting.target = 0;
            foreach (ref aura; unit.auras)
                if (aura.data.caster == m.unit)
                    aura.data.caster = 0;
        }
        if (m.unit == world.area.you)
            world.own = null;
    }

    @Handles(State.inArea) void on(in Snapshot m)
    {
        if (m.tick < world.lastSnapshot || m.tick < world.area.tick)
            return;
        const at = heard(m.tick);
        // More than one packet can carry the movers of a single tick.
        if (m.tick > world.lastSnapshot && world.area.you in world.units)
        {
            const flags = m.self.flags;
            Body body_ = {position: vector(m.self.position), facing: cast(float) decodeFacing(m.self.facing),
                velocity: vector(m.self.velocity), medium: medium(flags)};
            const limits = MoveLimits(flags.has(MoverFlag.held), m.self.forwardSpeed, m.self.backwardSpeed);
            world.reported = OwnState(at, m.lastInput, body_, limits, flags.has(MoverFlag.mayTurn), flags.has(MoverFlag.alive));
            if (!world.own)
                world.own = new Prediction(map, movement, world.reported);
            else if (world.match.phase == MatchPhase.over)
                world.own.reset(world.reported);
            else
                world.own.answer(world.reported);
            auto unit = &known(world.area.you);
            unit.pose = Pose(at, body_.position, body_.facing, body_.medium);
            unit.flags = flags;
        }
        world.lastSnapshot = m.tick;
        foreach (ref mover; m.movers)
        {
            auto unit = mover.unit in world.units;
            if (!unit || mover.unit == world.area.you || unit.pose.at > at)
                continue;
            const position = decodePosition(mover.position, world.area.origin);
            unit.pose = Pose(at, vector(position), cast(float) decodeFacing(mover.facing), medium(mover.flags));
            unit.flags = mover.flags;
            unit.track.heard(unit.pose);
            if (!unit.flags.has(MoverFlag.alive))
                unit.track.stop();
        }
    }

    @Handles(State.inArea) void on(in Vitals m)
    {
        heard(m.tick);
        auto unit = &known(m.unit);
        unit.vitals = m;
        if (!m.health)
        {
            unit.flags.remove(MoverFlag.alive);
            unit.flags.remove(MoverFlag.mayTurn);
            if (m.unit == world.area.you)
            {
                // A match result can restore this pose before the last snapshot arrives.
                world.reported.alive = world.reported.mayTurn = false;
                if (world.own)
                    world.own.died();
                world.casts.finish();
            }
            else
                unit.track.stop();
        }
    }

    @Handles(State.inArea) void on(in AuraChanged m)
    {
        const at = heard(m.tick);
        auto unit = &known(m.unit);
        if (m.change == AuraChange.applied)
            unit.auras[m.slot] = SeenAura(AuraState(m.slot, m.spell, m.caster, m.stacks, m.remainingMs, m.durationMs), at);
        else
        {
            world.removed ~= m;
            unit.auras.remove(m.slot);
        }
    }

    @Handles(State.inArea) void on(in CastAnswer m)
    {
        const at = heard(m.tick);
        world.answers ~= m;
        if (m.result == CastResult.done)
            world.accepted = m;
        cooldown(m.spell, at, m.cooldownMs);
        world.casts.answer(m.request, m.result == CastResult.done);
        globalCooldown(at, m.globalMs);
    }

    private uint takeAnswer(uint tick, uint spell)
    {
        const answer = world.accepted;
        if (answer.spell != spell || answer.tick != tick)
            return 0;
        world.accepted = CastAnswer.init;
        return answer.request;
    }

    @Handles(State.inArea) void on(in CastStarted m)
    {
        const at = heard(m.tick);
        if (m.elapsedMs > m.castMs)
            throw new WireException("cast duration exceeded");
        const start = at - fromMs(m.elapsedMs);
        auto running = &known(m.caster).casting;
        const end = start + fromMs(m.castMs);
        // A refresh can restore the target of an existing cast without a new answer.
        if (running.spell == m.spell && running.start == start && running.end == end)
        {
            running.target = m.target;
            return;
        }
        *running = SeenCast(m.spell, m.target, start, end);
        if (m.caster == world.area.you)
        {
            world.castRequest = takeAnswer(m.tick, m.spell);
            if (const request = world.casts.started(SpellId(m.spell), m.castMs, nowMs - m.elapsedMs))
                world.corrected[request] = SpellId(m.spell);
        }
    }

    @Handles(State.inArea) void on(in CastDelayed m)
    {
        heard(m.tick);
        auto running = &known(m.caster).casting;
        if (!running.spell)
            return;                         // no start in view
        running.start = running.start + fromMs(m.ms);
        running.end = running.end + fromMs(m.ms);
        if (m.caster == world.area.you)
            world.casts.delay(m.ms, nowMs);
    }

    @Handles(State.inArea) void on(in CastEnded m)
    {
        const at = heard(m.tick);
        world.ended ~= m;
        world.hitsBeforeEnd ~= world.hits.length;
        auto running = &known(m.caster).casting;
        uint request;
        if (m.caster == world.area.you)
        {
            const stopped = m.how != CastEnd.launched;
            request = stopped ? 0 : takeAnswer(m.tick, m.spell);
            if (!request && running.spell == m.spell)
                request = world.castRequest;
            world.castRequest = 0;
            if (stopped)
                world.globalEnds = at;
            world.casts.over(stopped);
        }
        world.endRequests ~= request;
        *running = SeenCast.init;
    }

    @Handles(State.inArea) void on(in Cooldowns m)
    {
        const at = heard(m.tick);
        globalCooldown(at, m.globalMs);
        foreach (entry; m.list)
        {
            cooldown(entry.spell, at, entry.ms);
            if (entry.uses || entry.rechargeMs)
                world.uses[SpellId(entry.spell)] = Stored(entry.uses, entry.rechargeMs ? at + fromMs(entry.rechargeMs) : Tick.init);
        }
    }

    @Handles(State.inArea) void on(in CombatHit m)
    {
        heard(m.tick);
        world.hits ~= m;
    }

    @Handles(State.inArea) void on(in MatchState m)
    {
        heard(m.tick);
        world.match = MatchState(m.tick, m.phase, m.secondsLeft, m.winner, m.deaths.dup);
        if (m.phase == MatchPhase.over)
        {
            world.casts.finish();
            if (world.own)
                world.own.reset(world.reported);
            foreach (ref unit; world.units)
                unit.track.finish();
        }
    }

    private Tick heard(uint tick)
    {
        const at = Tick(tick);
        if (at > world.latest)
        {
            const own = world.area.you in world.units;
            const castMs = own ? toMs(own.casting.end - at) : 0;
            world.casts.limit(toMs(world.globalEnds - at), castMs, nowMs);
            world.latest = at;
        }
        world.clock.heard(at, step);
        return at;
    }

    private ref SeenUnit known(ushort id)
    {
        auto unit = id in world.units;
        if (!unit)
            throw new WireException("unknown unit");
        return *unit;
    }

    private void globalCooldown(Tick at, uint ms)
    {
        const end = at + fromMs(ms);
        if (end == world.globalEnds)
            return;                         // a late refusal cannot restart the same timer
        world.globalEnds = end;
        world.casts.global(toMs(end - world.latest), nowMs);
    }

    private void cooldown(uint spell, Tick at, uint ms)
    {
        if (ms)
            world.cooldowns[spell] = at + fromMs(ms);
        else
            world.cooldowns.remove(spell);
    }

    private static Vec3 vector(float[3] v) => Vec3(v[0], v[1], v[2]);

    private static Medium medium(Flags!MoverFlag flags)
    {
        return flags.has(MoverFlag.inAir) ? Medium.air : flags.has(MoverFlag.inWater) ? Medium.water : Medium.ground;
    }
}

unittest // quiet after 3 s of steps and lost after 10. A message ends it, and a leap in the step numbers is a pause of our own
{
    import engine.core.bytes : ByteWriter;

    ClientState client;
    ulong step;
    void wait(uint steps)
    {
        foreach (_; 0 .. steps)
            client.beginStep(++step);
    }
    step = 5000;
    wait(180);
    assert(!client.isQuiet);
    wait(1);
    assert(client.isQuiet && !client.isLost);
    ByteWriter writer;
    const welcome = Welcome(1, 0, 60, 20);
    encode(writer, welcome);
    client.read(Opcode.welcome, writer.bytes);
    assert(!client.isQuiet);
    wait(600);
    assert(!client.isLost);
    wait(1);
    assert(client.isLost);
}
