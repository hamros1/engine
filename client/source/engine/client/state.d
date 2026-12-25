/// The match as told to one player. Only the local movement and cast bar run ahead.
module engine.client.state;

import engine.client.areanews : AreaNews;
import engine.client.castnews : Begun, CastNews;
import engine.client.flagnews : FlagNews;
import engine.client.goodsnews : GoodsNews, OwnGoods;
import engine.client.levelviews : copyOf, LevelNews;
import engine.client.movenews : MoveNews;
import engine.client.predict.casting : CastPrediction, MidCast;
import engine.client.deeds : copyOf, DeedNews;
import engine.client.predict.moving : Prediction = Mover;
public import engine.client.seen : SeenAura, SeenCast, SeenUnit;
import engine.client.standing : Heard, Standing;
import engine.client.together : Together;
import engine.client.unitnews : UnitNews;
import engine.client.view.track : Pose, ServerClock, Track;
import engine.client.worldnews : WorldHandlers, WorldNews;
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
    TalkPage talk;                     /// the last that somebody said to the player
    PersonActs[] acts;                 /// what people said of their own accord, since somebody last looked
    MarkRow[] marks;                   /// who has a mission for the player
    ObjectRow[] objects;               /// what stands here and can be used
    PointState point;                  /// the place that is held
    Returning returning;               /// and one's own way back to life
    Tick latest, globalEnds;
    Stored[SpellId] uses;
    Counted[] luck;                    /// how far the player's own luck has counted
    SpellId[uint] corrected;          /// an instant prediction became a cast
    Tick[uint] cooldowns;              /// when each spell is ready, including school locks
    uint lastSnapshot;
    OwnState reported;
    Prediction* own;                   /// null until the first full movement state on re-entry
    TravelPoint inheritedEnd;
    ServerClock clock;
    ServerClock beside;                /// of the place where people meet, for whoever is seen in or around a duel. It goes on while that of a duel stands
    Tick besideLatest;
    CastPrediction casts;
    CombatHit[] hits;
    CastAnswer[] answers;
    // tell pairs a success with our next start or instant launch, even across reads.
    private CastAnswer accepted;
    uint castRequest;                /// owner only, never inherited with a visible cast
    CastEnded[] ended;
    uint[] endRequests;
    Begun[] begun;                     /// casts, in this step
    size_t[] hitsBeforeEnd;            /// Number of hits already received at each cast ending in this step.
    AuraChanged[] removed;
    ZoneAppeared[uint] zones;          /// by the server's number
    ZoneGone[] zonesGone;
    WorldNews[] built;                 /// of a world that somebody has built, since somebody last looked, the oldest first
    DuelFlag[uint] flags;              /// that stand or lie here, by the server's number
    double fledAt = 0;                 /// when the player will have left their duel, on the client's clock. 0: they are near enough

    /// Whoever is in another place is nobody's enemy, so they are on the player's own side.
    ubyte sideOf(ushort unit, ubyte told) const
    {
        const own = area.you in units;
        return own && isWatched(unit) ? own.side : told;
    }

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
    BookRow[] book;                     /// what they have taken and done
    Rewarded[] rewards;                 /// since somebody last looked, the oldest first
    uint wholeRefusals;                 /// how often the server has refused a whole choice
    ubyte wholeRefusal;                 /// why it did the last time
    WholeKept whole;                    /// the player's own spirits and their vow, for matches and for missions
    DeedNews deeds;
    LevelNews levels;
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
        world.ended.length = world.endRequests.length = world.hitsBeforeEnd.length = world.begun.length = 0;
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
    CastSpell press(SpellId spell, ushort target, uint castMs, uint globalMs, bool waitForStart = false, MidCast during = MidCast.ordinary)
    in (world.own !is null && world.match.phase != MatchPhase.over)
    {
        world.casts.press(++nextRequest, spell, castMs, globalMs, nowMs, waitForStart, during);
        return CastSpell(nextRequest, spell.value, target, cast(uint) world.latest.number);
    }

    /// The server answers every ping, so it has said nothing for too long.
    bool isQuiet() const
    {
        return silentFor > warnsAfter;
    }

    /// Seconds from the beginning to the last thing that was heard.
    double heldFor() const
    {
        return (step - silentFor) / double(ticksPerSecond);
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
    mixin UnitNews unitNews;
    mixin MoveNews moveNews;
    mixin CastNews castNews;
    mixin AreaNews areaNews;
    mixin FlagNews flagNews;
    mixin WorldHandlers worldHandlers;
    mixin GoodsNews goodsNews;
    alias on = standing.on;             /// Joins those above, or the dispatcher would not see them. Written after them: before them, on(message) finds only these
    alias on = unitNews.on;
    alias on = moveNews.on;
    alias on = castNews.on;
    alias on = areaNews.on;
    alias on = flagNews.on;
    alias on = worldHandlers.on;
    alias on = goodsNews.on;
}
