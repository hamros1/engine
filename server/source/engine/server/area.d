/// One place where people play. Runs the rules, and decides what each player is told. Knows nothing of connections.
module engine.server.area;

public import engine.server.player : Outgoing;
import engine.server.player : Player, Request, Told;
import engine.core.table : Key, Table;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, ModeId, SpellId, TalentId;
import engine.game.rules : Rules;
import engine.game.step : CancelAuraAction = CancelAura, ChooseTalentAction = ChooseTalent, Command, StartAttack, step, StopAttack, StopCastingAction = StopCasting, UseSpell;
import engine.game.unit : Body, UnitId, WaitingStop;
import engine.game.world : World;
import engine.protocol;
import Wire = engine.protocol.messages;
import engine.server.observing : Observing;
import engine.server.score : Score;
import engine.server.translate;
import std.algorithm : all;

/// For the server only: data/server.
@Table("areas") struct AreaDef
{
    @Key uint id;
    float sight = 0, sightEnds = 0;         /// yards: another unit appears within the first and goes beyond the second
    uint sendEvery;                         /// steps between two snapshots
}

/// Who takes part, and where they begin.
struct Seat
{
    string name;
    ClassId class_;
    ubyte level, side;
    Body start;
}

final class Area
{
    private const AreaDef def;
    private const uint matchId, rulesNumber;
    private const float[3] origin;
    private World world;
    private Observing observing;
    private Score score;

@safe:

    this(const AreaDef def, const Rules rules, const CollisionMap map, ModeId mode, uint matchId, uint rulesNumber, const Seat[] seats, ulong seed)
    in (seats.length > 0 && seats.length < ushort.max && def.sendEvery > 0)
    {
        this.def = def;
        this.matchId = matchId;
        this.rulesNumber = rulesNumber;
        world = new World(rules, map, mode, seed);
        foreach (ref seat; seats)
        {
            world.spawn(seat.class_, seat.level, seat.side, seat.start);
            score.enlist(seat.side);
        }
        // positions of others are counted from here, and reach 2048 yards
        const middle = seats[0].start.position;
        origin = [middle.x - 1024, middle.y - 1024, middle.z - 1024];
        observing = Observing(world, def, seats, origin);
    }

    // ---- what the gate calls

    /// The player is there, for the first time or again, and is told everything.
    void enter(UnitId who)
    {
        auto player = &observing.players[who.value - 1];
        Player empty = {present: true, told: new Told[observing.players.length], spells: player.spells};
        *player = empty;
        observing.send(who, EnterArea(now, def.id, matchId, rulesNumber, idOf(who), origin));
        observing.send(who, score.state(world));
        observing.introduce(who);
    }

    /// The unit stays, and stands.
    void leave(UnitId who)
    {
        // Request numbers are local to the old connection. Its casts may still finish.
        auto unit = &world.unit(who);
        unit.body_.travel.request = 0;
        unit.body_.direction = typeof(unit.body_.direction).init;
        unit.body_.jump = false;
        unit.cast_.request = 0;
        unit.queued.request = 0;
        unit.waitingStop = WaitingStop.init;
        auto player = &observing.players[who.value - 1];
        Player empty = {spells: player.spells};
        *player = empty;
    }

    package void ready(UnitId who, uint match)
    {
        if (match == matchId)
            observing.players[who.value - 1].ready = true;
    }

    package bool acceptsCommands(UnitId who) const
    {
        return !world.ended && observing.players[who.value - 1].ready;
    }

    void receive(UnitId who, const MoveInput message)
    {
        auto player = &observing.players[who.value - 1];
        // Catch-up and coalescing can settle a press before the next step.
        foreach (result; player.inputs.receive(inputsOf(message), now))
            observing.send(who, result);
        player.moves = true;
    }

    void receive(UnitId who, const CastSpell message)
    {
        auto player = &observing.players[who.value - 1];
        if (message.request <= player.newestRequest)
            return;
        player.newestRequest = message.request;
        player.open ~= Request(message.request, SpellId(message.spell));
        auto use = UseSpell(SpellId(message.spell), UnitId(message.target), message.request);
        if (!travelInputOf(message, world.rules.displacement(use.spell), use.travelInput))
            return; // answerTheRest drops malformed combinations without reserving the queue
        if (message.stopInput)
            player.stopInputs[message.request] = message.stopInput;
        ask(who, use);
    }

    void receive(UnitId who, const Wire.StopCasting message)
    {
        ask(who, StopCastingAction(message.request));
    }

    void receive(UnitId who, const SetAttack message)
    {
        if (message.target)
            ask(who, StartAttack(UnitId(message.target)));
        else
            ask(who, StopAttack());
    }

    void receive(UnitId who, const Wire.CancelAura message)
    {
        ask(who, CancelAuraAction(SpellId(message.spell)));
    }

    void receive(UnitId who, const Wire.ChooseTalent message)
    {
        ask(who, ChooseTalentAction(TalentId(message.talent)));
    }

    void receive(UnitId who, const SetTarget message)
    {
        observing.players[who.value - 1].target = UnitId(message.target);
    }

    /// What there is to send to this player, in this order. Asking empties it.
    Outgoing[] take(UnitId who)
    {
        auto taken = observing.players[who.value - 1].outgoing;
        observing.players[who.value - 1].outgoing = null;
        return taken;
    }

    uint now() const
    {
        return cast(uint) world.now.number;
    }

    bool isOver() const
    {
        return world.ended;
    }

    const(World) state() const
    {
        return world;
    }

    // ---- one step

    /// Nothing happens until everybody has been there.
    void advance()
    {
        if (world.ended || !world.now.number && !observing.players.all!(player => player.present))
            return;
        Command[] commands;
        foreach (i, ref player; observing.players)
        {
            const who = UnitId(cast(uint) i + 1);
            player.append(commands, world.unit(who));
        }
        const starts = world.now.number == 0;
        observing.remember();
        const events = step(world, commands);

        observing.follow(events);
        const matchChanged = score.record(world, events) || starts;
        const match = score.state(world);
        foreach (i, ref player; observing.players)
            if (player.present)
                observing.tell(UnitId(cast(uint) i + 1), events, matchChanged, match);
    }

    private void ask(T)(UnitId who, T action)
    {
        observing.players[who.value - 1].commands ~= Command(who, typeof(Command.action)(action));
    }
}
