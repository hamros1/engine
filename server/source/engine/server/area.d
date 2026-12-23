/// One place where people play. Runs the rules, and decides what each player is told. Knows nothing of connections.
module engine.server.area;

public import engine.server.arearows : AreaKindDef;
public import engine.server.player : Outgoing;
import engine.server.player : Player, Request, Told;
import engine.core.time : fromMs, Ticks, ticksPerSecond, toMs;
import engine.game.collision : CollisionMap;
import engine.game.defs : ClassId, MapId, ModeId, SpellId, TalentId;
import engine.game.mind : Mind;
import engine.game.partner : Aim;
import engine.game.rounds : hasRounds, isBroughtBack;
import engine.game.rules : Rules;
import engine.game.step : CancelAuraAction = CancelAura, ChooseTalentAction = ChooseTalent, Command, StartAttack, step, StopAttack, StopCastingAction = StopCasting, UseSpell;
import engine.game.unit : Body, place, UnitId, WaitingStop;
import engine.game.world : World;
import engine.protocol;
import Wire = engine.protocol.messages;
import engine.server.observing : Observing;
import engine.server.computers : Computers;
import engine.server.people : People, PersonPlan;
import engine.server.results : phaseOf;
import engine.server.score : Score;
import engine.server.translate;
import std.algorithm : all;
import std.range : iota;

/// Who takes part, and where they begin.
struct Seat
{
    string name;
    ClassId class_;
    ubyte level, side;
    Body start;
    TalentId vow;
}

final class Area
{
    private const AreaKindDef kind;
    private const MapId mapId;
    private const uint matchId, rulesNumber;
    private const float[3] origin;
    private World world;
    private Observing observing;
    private Score score;
    private People people;
    private Computers computers;
    private uint waited, counted;           /// steps, before the rules run

@safe:

    /// Without a mode no rule ends it, and nobody is told how it stands. The map's number is what the players load it by.
    this(const AreaKindDef kind, const Rules rules, const CollisionMap map, ModeId mode, uint matchId, uint rulesNumber, const Seat[] seats, ulong seed,
        MapId mapId = MapId.init)
    in (seats.length > 0 && seats.length < ushort.max && kind.sendEvery > 0)
    {
        this.kind = kind;
        this.mapId = mapId;
        this.matchId = matchId;
        this.rulesNumber = rulesNumber;
        world = new World(rules, map, mode, seed);
        // positions of others are counted from here, and reach 2048 yards
        const middle = seats[0].start.position;
        origin = [middle.x - 1024, middle.y - 1024, middle.z - 1024];
        observing = Observing(world, kind, origin);
        foreach (ref seat; seats)
            join(seat);
    }

    // ---- between two steps

    /// Somebody new, also while it runs. They are told of it by enter, and the others in the next step.
    UnitId join(const Seat seat)
    {
        const who = world.spawn(seat.class_, seat.level, seat.side, seat.start, null, seat.vow);
        score.enlist(seat.side);
        observing.settle(who, seat.name, UnitKind.player);
        return who;
    }

    /// Somebody whom nobody plays. They stay for as long as the area.
    void add(const(PersonPlan)* person)
    {
        const def = &person.def;
        const who = world.spawn(def.class_, def.level, person.side, person.stops[0]);
        score.enlist(person.side);
        observing.settle(who, def.name, UnitKind.creature);
        people.add(who, person);
    }

    /// This seat is a computer's. The ward is the one whom it goes for with the aim of that name.
    void seat(UnitId who, Mind mind, Aim aim = Aim.nearest, UnitId ward = UnitId.init)
    {
        computers.add(who, mind, aim, ward);
    }

    /// For good. Everybody who knows this unit is told at once.
    void remove(UnitId who)
    {
        world.leave(who);
        observing.forget(who);
    }

    /// The player is there, for the first time or again, and is told everything.
    void enter(UnitId who)
    {
        auto player = &observing.players[who.place - 1];
        Player empty = {present: true, told: new Told[world.units.length], spells: player.spells};
        *player = empty;
        observing.send(who, EnterArea(now, mapId.value, matchId, rulesNumber, idOf(who), origin, cast(ubyte)(ticksPerSecond / kind.sendEvery)));
        if (world.mode)
            observing.send(who, standing);
        observing.introduce(who);
        if (counted && !now)
            observing.meet(who);
    }

    /// The connection is lost. The unit stays, and stands.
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
        auto player = &observing.players[who.place - 1];
        Player empty = {spells: player.spells};
        *player = empty;
    }

    package void ready(UnitId who, uint match)
    {
        if (match == matchId)
            observing.players[who.place - 1].ready = true;
    }

    package bool acceptsCommands(UnitId who) const
    {
        return !world.ended && observing.players[who.place - 1].ready && (!kind.ends || !kind.startMs || world.now.number);
    }

    void receive(UnitId who, const MoveInput message)
    {
        auto player = &observing.players[who.place - 1];
        // Catch-up and coalescing can settle a press before the next step.
        foreach (result; player.inputs.receive(inputsOf(message), now))
            observing.send(who, result);
        player.moves = true;
    }

    void receive(UnitId who, const CastSpell message)
    {
        auto player = &observing.players[who.place - 1];
        if (message.request <= player.newestRequest)
            return;
        player.newestRequest = message.request;
        player.open ~= Request(message.request, SpellId(message.spell));
        auto use = UseSpell(SpellId(message.spell), world.at(message.target), message.request);
        use.again = message.again;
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
            ask(who, StartAttack(world.at(message.target)));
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
        observing.players[who.place - 1].target = world.at(message.target);
    }

    /// Played: how many matches, since they came.
    void receive(UnitId who, const Wire.Talk message, uint played)
    {
        const person = world.at(message.unit);
        if (const talk = person ? people.answer(world, who, person, played).value : 0)
            observing.send(who, TalkPage(now, message.unit, talk));
    }

    /// What there is to send to this player, in this order. Asking empties it.
    Outgoing[] take(UnitId who)
    {
        auto taken = observing.players[who.place - 1].outgoing;
        observing.players[who.place - 1].outgoing = null;
        return taken;
    }

    /// How the messages of this area call this unit.
    ushort numberOf(UnitId who) const
    {
        return idOf(who);
    }

    /// Straight through walls, as a voice is.
    bool isNear(UnitId a, UnitId b, float yards) const
    {
        import engine.game.space : distance;
        return a == b || distance(world.unit(a), world.unit(b)) <= yards;
    }

    uint now() const
    {
        return cast(uint) world.now.number;
    }

    /// Players' units that are here.
    size_t count() const
    {
        import std.algorithm : count;
        return world.units.count!(unit => !unit.gone) - people.count;
    }

    bool isOver() const
    {
        return world.ended;
    }

    /// The only side that won. 255 before the end, and after it if none has or several have: the world's verdicts say which.
    ubyte winner() const
    {
        return score.winner;
    }

    const(World) state() const
    {
        return world;
    }

    // ---- one step

    /// What ends does not begin until everybody has been there. With a countdown it waits until they have loaded the place. Never longer than loadMs.
    /// The break before the first round is a countdown of its own.
    private bool hasBegun()
    {
        if (!kind.ends || world.now.number)
            return true;
        bool isNobodys(UnitId who) { return computers.plays(who) || people.has(who); }
        bool here(size_t i) { return isNobodys(world.units[i].id) || (kind.startMs ? observing.players[i].ready : observing.players[i].present); }
        const all = iota(observing.players.length).all!(i => here(i));
        if (!kind.startMs)
            return all || ++waited >= fromMs(kind.loadMs).count;
        if (counted)
            return ++counted > fromMs(kind.startMs).count;
        if (!all && ++waited < fromMs(kind.loadMs).count)
            return false;
        if (hasRounds(world))
            return true;
        counted = 1;
        foreach (i, ref player; observing.players)
            if (player.present)
            {
                observing.meet(world.units[i].id);
                if (world.mode)
                    observing.send(world.units[i].id, standing);
            }
        return false;
    }

    /// How the match stands, and while it counts down how long it still does.
    private MatchState standing() const
    {
        auto state = score.state(world);
        if (counted && !world.now.number)
            state.startsInMs = cast(ushort) toMs(fromMs(kind.startMs) - Ticks(counted - 1));
        return state;
    }

    void advance()
    {
        if (world.ended || !hasBegun)
            return;
        Command[] commands;
        foreach (i, ref player; observing.players)
            if (!world.units[i].gone)
                player.append(commands, world.units[i]);
        people.bringBack(world);
        people.command(world, commands);
        computers.command(world, commands);
        const starts = world.mode && world.now.number == 0, phase = phaseOf(world);
        observing.remember();
        const events = step(world, commands);

        observing.follow(events);
        const matchChanged = score.record(world, events) || starts || world.mode && phase != phaseOf(world);
        const match = score.state(world);
        foreach (i, ref player; observing.players)
        {
            if (!player.present)
                continue;
            const who = world.units[i].id, anew = isBroughtBack(world);
            if (anew)
                enter(who);                     // nothing that they knew still holds, as if they had been away
            if (!anew || world.ended)           // no step comes after the last, and only this one can still say where they stand
                observing.tell(who, events, matchChanged, match);
        }
    }

    private void ask(T)(UnitId who, T action)
    {
        observing.players[who.place - 1].commands ~= Command(who, typeof(Command.action)(action));
    }
}
