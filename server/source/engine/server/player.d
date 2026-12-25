/// State and messages for one connection to an area.
module engine.server.player;

import engine.core.bytes : ByteWriter;
import engine.core.time : Tick;
import engine.game.control : moveOf;
import engine.game.defs : SpellId;
import engine.game.events : CastFailure;
import engine.game.step : Command, UseSpell;
import engine.game.unit : Medium, Unit, UnitId;
import engine.game.world : World;
import engine.protocol;
import engine.protocol.schema : Channel;
import engine.server.controls : ControlNews;
import engine.server.cooldowns : OpenTimers, Timers;
import engine.server.intent : InputQueue;
import engine.server.pointnews : PointNews;
import engine.server.stops : StopEvidence;
import engine.server.luck : LuckNews;
import engine.server.talents : TalentNews;
import engine.server.translate;
import std.algorithm : canFind, filter;
import std.array : array;
import std.sumtype : match;

/// A message for one player. The unit is the player's own.
struct Outgoing
{
    UnitId to;
    ushort op;
    Channel channel;
    immutable(ubyte)[] body_;
}

package struct Told
{
    bool known;                         /// the unit is there for this player
    uint health;
    ushort power;
    ubyte comboPoints, secondary;
    Tick at;
    Tick nextPower;                     /// the owner's next whole point
    bool isRenewed;                     /// it was there, and is another now. To be told in this step
}

package struct Request
{
    uint number;
    SpellId spell;
}

package struct Player
{
    bool present, moves, ready, rejoining;
    InputQueue inputs;
    private StopEvidence stops;
    uint[uint] stopInputs;              /// hints by request, only until this poll is complete
    Command[] commands;
    Told[] told;                        /// by unit
    UnitId target;
    ushort[size_t] after;               /// for each place, whom that one goes for, as last told
    uint newestRequest;
    uint answered;                      /// the request of the cast that runs now
    Request[] open;                     /// not answered yet
    SpellId[] spells;
    Tick globalEnds;                    /// as last told
    Timers timers;
    TalentNews talents;
    LuckNews luck;
    OpenTimers opened;                  /// of enemies who show theirs
    ControlNews controls;
    PointNews point;
    Outgoing[] outgoing;

@safe:

    /// The last movement packet of a poll may follow its cast. Bind hints
    /// only now, before passing any command on to the simulation.
    void append(ref Command[] batch, const ref Unit unit)
    {
        if (moves)
        {
            const input = inputs.take();
            stops.observe(inputs, input);
            batch ~= Command(unit.id, typeof(Command.action)(moveOf(input, inputs.late)));
        }
        if (stopInputs.length)
        {
            foreach (ref command; commands)
                command.action.match!(
                    (ref UseSpell use) { use.stopAt = stops.boundary(inputs, stopInputs.get(use.request, 0)); },
                    (ref _) {});
            stopInputs = null;
        }
        batch ~= commands;
        commands = null;

        // A fresh start, reservation or cancellation may supersede this
        // specific request in the simulation. Never act on its replacement.
        auto decision = stops.decision(unit.waitingStop);
        if (unit.waitingStop.request && unit.body_.medium != Medium.ground)
            decision.request = unit.waitingStop.request;
        if (decision.request)
            batch ~= Command(unit.id, typeof(Command.action)(decision));
    }

    // ---- the player's own casts

    void answer(World world, UnitId who, uint request, SpellId spell, CastFailure reason)
    {
        if (!request || reason == CastFailure.none && request == answered)
            return;                         // a cast that began was answered then
        if (reason == CastFailure.none)
            answered = request;
        open = open.filter!(item => item.number != request).array;
        sendAnswer(world, who, Request(request, spell), resultOf(reason));
    }

    /// Those that nothing became of: the dead are not asked, and a later press takes the place of one that waits.
    void answerTheRest(World world, UnitId who)
    {
        const unit = &world.unit(who);
        Request[] waiting;
        foreach (item; open)
        {
            if ((unit.queued.spell && unit.queued.request == item.number) ||
                unit.waitingStop.request == item.number)
                waiting ~= item;
            else
                sendAnswer(world, who, item, unit.alive ? CastResult.dropped : CastResult.dead);
        }
        open = waiting;
    }

    private void sendAnswer(World world, UnitId who, Request request, CastResult result)
    {
        const unit = &world.unit(who);
        uint cooldownMs;
        if (spells.canFind(request.spell))
            cooldownMs = timers.answer(world, *unit, request.spell);
        globalEnds = unit.globalCooldownEnds;
        send(who, CastAnswer(cast(uint) world.now.number, request.number, request.spell.value, result, cooldownMs,
            fitting!ushort(msUntil(unit.globalCooldownEnds, world.now))));
    }

    void tellCooldowns(World world, UnitId who)
    {
        auto list = timers.changes(world, world.unit(who), spells);
        // A queue can start a cast after a reconnect, with no request to answer.
        const global = world.unit(who).globalCooldownEnds;
        const changed = global != globalEnds && (global > world.now || globalEnds > world.now);
        if (list.length || changed)
            send(who, Cooldowns(cast(uint) world.now.number, list, fitting!ushort(msUntil(global, world.now))));
        globalEnds = global;
        LuckCount counted;
        if (luck.changes(cast(uint) world.now.number, world.unit(who), counted))
            send(who, counted);
    }

    void send(T)(UnitId to, const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        outgoing ~= Outgoing(to, info.op, info.channel, writer.bytes.idup);
    }
}
