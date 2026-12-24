/// The match as told to one player. Only the local movement and cast bar run ahead.
module engine.client.state;

import engine.client.predict.casting : CastPrediction;
import engine.client.predict.moving : Prediction = Mover;
public import engine.client.seen : SeenAura, SeenCast, SeenUnit;
import engine.client.standing : Heard, Standing;
import engine.client.together : Together;
import engine.client.view.track : Pose, ServerClock, Track;
import engine.core.bytes : WireException;
import engine.core.flags : Flags;
import engine.client.predict.snapshots : inputOf, medium, receiveOwner, vector, remote, boundary;
import engine.core.time : fromMs, Tick, ticksPerSecond, toMs;
import engine.game.collision : CollisionMap;
import engine.game.control : Button, OwnState;
import engine.game.defs : MovementDef, SpellId;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body, Stored;
import engine.protocol;
import std.typecons : Rebindable;

/// Replaced as a whole on every EnterArea, even on the same connection.
struct Picture
{
    EnterArea area;
    MatchState match;
    bool hasMatch;                     /// there is something to win here
    MissionState mission;              /// how it stands. Without a mission it names none
    PlaceRow[] places;                 /// where the map leads that one stands in front of
    uint placesTold;                   /// how often the server has said it
    SeenUnit[ushort] units;
    TalkPage talk;                     /// the last that somebody said
    Tick latest, globalEnds;
    Stored[SpellId] uses;
    SpellId[uint] corrected;          /// an instant prediction became a cast
    Tick[uint] cooldowns;              /// when each spell is ready, including school locks
    uint lastSnapshot;
    OwnState reported;
    Prediction* own;                   /// null until the first full movement state on re-entry
    TravelPoint inheritedEnd;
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
    ZoneAppeared[uint] zones;          /// by the server's number
    ZoneGone[] zonesGone;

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
    private Rebindable!(const CollisionMap) map;
    const(CollisionMap) delegate(uint number) mapOf;    /// for each area that the server names. Without it all lie on the same one
    private MovementDef movement;
    private ulong step;
    private uint nextRequest;
    private uint silentFor;             /// steps that the app ran. A pause of its own says nothing about the server
    private Input[] inputs;

    State state = State.newConnection;
    Welcome welcome;
    CharacterRow[] characters;          /// whom this account has, once isListed
    bool isListed;
    CharacterAnswer choice;             /// the last one
    Pong pong;
    Heard[] said;                       /// to this player since somebody last looked, the oldest first
    Relation[string] others;            /// friends and the ignored, by name
    bool isOthersNew;                   /// since somebody last looked
    Together together;
    Rewarded[] rewards;                 /// since somebody last looked, the oldest first
    WholeKept whole;                    /// the player's own spirits and their vow, for matches and for missions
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
        together.step();
        world.corrected = null;
        world.hits.length = world.answers.length = world.removed.length = world.zonesGone.length = 0;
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
        inputs[0] = inputOf(buttons, facing);
        world.own.step(buttons, cast(float) decodeFacing(inputs[0].facing));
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

    @Handles(State.afterLogin) void on(in EnterArea m)
    {
        state = State.inArea;
        world = Picture.init;
        world.area = m;
        together.seeks = SeekState.init;
        together.arrive();
        if (mapOf)
            map = mapOf(m.map);
        heard(m.tick);
    }

    @Handles(State.inArea) void on(in SpawnUnit m)
    {
        if (!m.unit || m.unit in world.units)
            throw new WireException("invalid spawn");
        const at = heard(m.tick);
        SeenUnit unit = SeenUnit(m.kind, m.definition, m.owner, m.side, m.level, m.name, m.maxHealth, m.powerKind, m.maxPower);
        unit.vitals = Vitals(m.tick, m.unit, m.health, m.power, 0, m.secondary);
        unit.flags = m.flags;
        unit.looks = m.looks.dup;
        foreach (aura; m.auras)
            unit.auras[aura.slot] = SeenAura(aura, at);
        unit.appeared = at;
        unit.pose = Pose(at, vector(m.position), cast(float) decodeFacing(m.facing), medium(m.flags),
            m.flags.has(MoverFlag.travelling), m.flags.has(MoverFlag.forced), m.flags.has(MoverFlag.airJumped));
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
        // Another one can take the number before this step is shown. What was heard is not about them.
        void forget(ref ushort number)
        {
            if (number == m.unit)
                number = 0;
        }
        foreach (ref hit; world.hits)
        {
            forget(hit.source);
            forget(hit.target);
        }
        foreach (ref end; world.ended)
        {
            forget(end.caster);
            forget(end.target);
            forget(end.by);
        }
        foreach (ref change; world.removed)
        {
            forget(change.unit);
            forget(change.caster);
        }
        foreach (ref gone; world.zonesGone)
            forget(gone.by);
        if (m.unit == world.area.you)
            world.own = null;
    }

    @Handles(State.inArea) void on(in Snapshot m)
    {
        if (m.tick < world.lastSnapshot || m.tick < world.area.tick)
            return;
        const at = heard(m.tick);
        // More than one packet can carry the movers of a single tick.
        if (m.tick > world.lastSnapshot)
            receiveOwner(world, m, at, map, movement);
        world.lastSnapshot = m.tick;
        foreach (ref mover; m.movers)
            remote(world, mover, at);
    }

    @Handles(State.inArea) void on(in ForcedOwner m)
    {
        if (m.tick >= world.area.tick && world.match.phase != MatchPhase.over)
            receiveOwner(world, m, heard(m.tick), map, movement);
    }

    @Handles(State.inArea) void on(in TravelPoint m)
    {
        if (m.tick >= world.area.tick && world.match.phase != MatchPhase.over)
            boundary(world, m, heard(m.tick));
    }

    @Handles(State.inArea) void on(in JumpResult m)
    {
        if (world.own && world.match.phase != MatchPhase.over)
            world.own.result(m);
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
            unit.auras[m.slot] = SeenAura(AuraState(m.slot, m.spell, m.caster, m.stacks, m.remainingMs, m.durationMs, m.tickDamage), at);
        else
        {
            world.removed ~= m;
            unit.auras.remove(m.slot);
        }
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
        if (m.how == CastEnd.triggered)     // it ends no cast
        {
            world.endRequests ~= 0;
            return;
        }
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
            world.casts.over(stopped, request);
        }
        world.endRequests ~= request;
        *running = SeenCast.init;
    }

    @Handles(State.inArea) void on(in CombatHit m)
    {
        heard(m.tick);
        world.hits ~= m;
    }

    @Handles(State.inArea) void on(in ControlState m)
    {
        heard(m.tick);
        if (auto unit = m.unit in world.units)
            unit.controls = ControlState(m.tick, m.unit, m.groups.dup, m.lockedBy, m.lockedSchools, m.lockedMs);
    }

    @Handles(State.inArea) void on(in Talents m)
    {
        heard(m.tick);
        if (auto unit = m.unit in world.units)
        {
            unit.talents = m.active.dup;
            unit.planned = m.planned.dup;
            unit.later = m.later.dup;
        }
    }

    @Handles(State.inArea) void on(in OpenCooldowns m)
    {
        const at = heard(m.tick);
        if (auto unit = m.unit in world.units)
            foreach (entry; m.list)
                unit.cooldowns[entry.spell] = at + fromMs(entry.ms);
    }

    @Handles(State.inArea) void on(in ZoneAppeared m)
    {
        heard(m.tick);
        world.zones[m.zone] = m;
    }

    @Handles(State.inArea) void on(in ZoneGone m)
    {
        heard(m.tick);
        world.zones.remove(m.zone);
        world.zonesGone ~= m;
    }

    @Handles(State.inArea) void on(in MatchState m)
    {
        heard(m.tick);
        world.hasMatch = true;
        world.match = MatchState(m.tick, m.phase, m.secondsLeft, m.winner, m.deaths.dup, m.startsInMs, m.round, m.won.dup, m.begins);
        if (m.phase == MatchPhase.over)
        {
            world.casts.finish();
            if (world.own)
                world.own.reset(world.reported);
            foreach (ref unit; world.units)
                unit.track.finish();
        }
    }

    @Handles(State.inArea) void on(in TalkPage m)
    {
        known(m.unit);
        world.talk = m;
    }

    @Handles(State.inArea) void on(in PlaceList m)
    {
        world.places = m.all.dup;
        world.placesTold++;
    }

    @Handles(State.inArea) void on(in MissionState m)
    {
        heard(m.tick);
        world.mission = MissionState(m.tick, m.mission, m.stage, m.outcome, m.goals.dup);
    }

    @Handles(State.inArea) void on(in UnitLooks m)
    {
        heard(m.tick);
        known(m.unit).looks = m.looks.dup;
    }

    @Handles(State.inArea) void on(in WatchedMoves m)
    {
        const at = heard(m.tick);
        foreach (ref mover; m.movers)
            remote(world, mover, at);
    }
    @Handles(State.inArea) void on(in Attention m)
    {
        heard(m.tick);
        known(m.unit).after = m.target;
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

    mixin Standing standing;
    alias on = standing.on;             /// Joins those above, or the dispatcher would not see them. Written after them: before them, on(message) finds only these
}
