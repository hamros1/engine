/// One ordered connection. The app supplies the open link and elapsed local steps.
module engine.client.online;

import engine.client.commands : Commands;
import engine.client.ending : CountDown;
import engine.client.deedviews : DeedTeller;
import engine.client.errand : Errand;
import engine.client.goods.keeper : Keeper;
import engine.client.input.controls : Controls;
import engine.client.view.duelflags : colourOf;
import engine.client.view.clothing : Worn;
import engine.client.view.fighter : Side;
import engine.client.levelviews : LevelTeller;
import engine.client.onscreen : arrange, screenOf;
import engine.client.play : Notice, Play;
import engine.client.seats : followSeat;
import engine.client.social : Social;
import engine.client.using : Using;
import engine.client.state : ClientState;
import engine.client.view.matchview : MatchView;
import engine.client.worlds : Worlds;
import engine.core.bytes : ByteWriter;
import engine.core.flags : Flags;
import engine.core.time : ticksPerSecond;
import engine.game.collision : CollisionMap;
import engine.game.control : Button;
import engine.game.defs : ClassId, TalentId;
import engine.game.itemdefs : ItemPlace;
import engine.game.rules : Rules;
import engine.game.unit : Medium, UnitId;
import engine.uimodel.views : ScreenView;
import engine.net : Connection, LinkState, LinkStatistics, NetChannel = Channel, Packet;
import engine.protocol;
import wire = engine.protocol.messages;
import std.conv : text;

final class Online
{
    private Connection link;
    private ulong nextPing;
    private uint sequence;
    private uint choices;           /// requests about characters
    private const(Side)[] outfits;
    private ulong cameAt;           /// the step in which they came to another map
    private ulong localStep, waited;        /// steps since the login, and those of them before there was a fight
    private float passed = 0;               /// of the step that has begun, already shown
    private bool finished;
    private ubyte points;
    ClientState client;
    MatchView view;
    private bool entered, begun;
    private bool again;             /// into the match that is on the screen already: the next round of it
    private bool stays;             /// on the map that is on the screen already. There is nothing to load
    private AreaReady arrival;      /// not answered yet
    bool loads;                     /// the app calls arrived when it shows the place, and until then nobody plays
    private Commands commands;
    package Social social;
    package Errand errand;
    package Using using;
    package Keeper goods;
    package DeedTeller deeds;
    Worlds worlds;
    package LevelTeller levels;
    private CountDown countDown;
    private Flags!Button walked, tapped;    /// the keys of the last step, and those seen down since. A tap counts for one whole step, as it was drawn
    string stopped;

    /// The map that a number stands for is needed at once, the picture of it only for arrived. Build: the number of the rows that this program plays by, which
    /// must be the server's.
    this(Connection link, const(ubyte)[] ticket, const Rules rules, const(CollisionMap) delegate(uint number) mapOf, uint build = 1)
    {
        this.link = link;
        client = ClientState(null, rules.movement);
        client.mapOf = mapOf;
        view = new MatchView(rules, null);
        social = new Social(this);
        errand = new Errand(this);
        using = new Using(this);
        goods = new Keeper(this);
        deeds = new DeedTeller(this);
        worlds = new Worlds(this);
        levels = new LevelTeller(this);
        commands = new Commands(this);
        send(Hello(protocolHash, build, ticket.dup));
        link.flush();
    }

    void send(T)(const T message)
    {
        ByteWriter writer;
        encode(writer, message);
        enum info = messageInfoFor!T;
        link.send(cast(NetChannel) info.channel, info.op, writer.bytes);
    }

    /// Into the world as this class. The server need not have said yet whom they have. Gives the number of the request.
    uint enter(ClassId class_)
    {
        send(wire.PlayCharacter(++choices, class_.value));
        link.flush();
        return choices;
    }

    /// The answer is in client.choice.
    uint create(string name, ClassId class_)
    {
        send(wire.CreateCharacter(++choices, name, class_.value));
        link.flush();
        return choices;
    }

    /// Before one goes into the world. The server says it back in client.characters.
    void swear(TalentId vow)
    {
        send(wire.ChooseTalent(vow.value));
        link.flush();
    }

    /// The server has put them somewhere.
    bool hasArea() const
    {
        return client.world.area.matchId != 0;
    }

    /// One step while there is no fight yet to show.
    void attend()
    {
        waited++;
        read(++localStep);
    }

    /// There is something to play with, and the fight has seen it. All of it can have come while one still attended.
    bool ready() const
    {
        return isTold && begun;
    }

    private bool isTold() const
    {
        return !stopped.length && client.world.own !is null;
    }

    bool playing() const
    {
        return ready && !arriving && client.world.match.phase != MatchPhase.over && !isStarting;
    }

    /// The match has not begun, or the next round. One looks around and chooses a target, and keys that are held count when it does. The server would hear no command.
    bool isStarting() const
    {
        return ready && !arriving && client.world.hasMatch && client.world.match.phase == MatchPhase.waiting;
    }

    /// The server tells everything anew for the next round or for another place on the same map, and the last picture stays until it is all there.
    bool goesOn() const
    {
        return stays && !ready && !stopped.length;
    }

    /// The number of the map that is to be loaded before anybody can play, or 0.
    uint arriving() const
    {
        return arrival.matchId ? client.world.area.map : 0;
    }

    /// The place is there. From now on the server listens.
    void arrived()
    {
        send(arrival);
        arrival = AreaReady.init;
    }

    /// The simulated transport can consume a packet without delivering one yet.
    private void read(ulong step)
    {
        client.beginStep(step);
        while (!client.closed)
        {
            Packet packet;
            const before = link.statistics.receivedPackets, match = client.world.area.matchId, map = client.world.area.map;
            if (!link.receive(packet))
            {
                if (before == link.statistics.receivedPackets)
                    break;
                continue;
            }
            const reply = client.read(packet.op, packet.body_);
            if (reply.matchId)
            {
                // A place that is still being loaded, or not shown yet, is not on the screen
                stays = client.world.area.map == map && !arrival.matchId && (!entered || stays);
                again = reply.matchId == match && stays && (!entered || again);
                arrival = reply;
                entered = true;
                if (!loads || stays)
                    arrived();
            }
        }
        if (client.closed || link.state == LinkState.closed)
        {
            stopped = client.refusal.reason ? text("refused: ", cast(RefusedReason) client.refusal.reason)
                : client.goodbye.reason == GoodbyeReason.noStorage ? "the server cannot save right now, try again later"
                : client.closed ? text("goodbye: ", client.goodbye.reason) : "connection closed";
            return;
        }
        if (client.isLost)
        {
            stopped = "the server does not answer";
            link.close();
            return;
        }
        if (client.welcome.session && step >= nextPing)
        {
            send(Ping(++sequence, cast(uint) client.nowMs));
            nextPing = step + ticksPerSecond;
        }
        link.flush();
    }

    void flush() { link.flush(); }

    void close()
    {
        if (!client.closed && link.state == LinkState.open)
            send(Goodbye(GoodbyeReason.leaving));
        link.close();
    }

    LinkStatistics line() const { return link.statistics; }

    ulong retries() const { return link.statistics.resent; }

    void give(Play play)
    {
        commands.give(play);
    }

    void begin(const(Side)[] sides)
    {
        outfits = sides;
    }

    /// Animation time can be capped, but beginStep counts even a pause. Do not
    /// send a burst of old inputs after the server has already guessed them.
    bool read(Play play)
    {
        const until = waited + cast(ulong) play.elapsedSteps;
        if (until > localStep + ticksPerSecond / 4)
            localStep = until - 1;
        while (localStep < until && !stopped.length)
        {
            read(++localStep);
            if (!isTold)
            {
                play.presentation.speaker.hush();
                continue;
            }
            if (client.isQuiet)
                play.presentation.hud.error("The server does not answer");
            if (entered)
                play.notices ~= Notice(client.world.area);
            return begun = true;
        }
        return false;
    }

    /// Apply this step's input and answers before showing the corresponding events.
    void advance(Play play)
    {
        auto picture = &client.world;
        if (entered)
            view.map = client.mapOf(picture.area.map);
        const changed = view.arrange(*picture);
        if (entered)
        {
            if (!again)
                play.actions.controls = Controls.init;
            play.actions.controls.restart(picture.own.state.body_.facing);
            commands.restart();
            countDown = CountDown.init;
            finished = false;
            points = 0;
        }
        const before = picture.own.state.body_;
        const rest = (1 - passed) / ticksPerSecond;
        turn(play, rest);
        passed = 0;
        if (entered || !playing)
            tapped = typeof(tapped).init;           // a tap before a pause or in another place moves nobody afterwards
        if (playing)
        {
            const grounded = picture.own.state.body_.medium == Medium.ground;
            walked = play.actions.controls.directions;
            auto sample = client.move(play.actions.controls.take | tapped, play.actions.controls.facing);
            tapped = typeof(tapped).init;
            commands.lastSample = grounded && picture.own.state.body_.medium == Medium.ground ? sample.newest : 0;
            send(sample);
        }
        else if (isStarting)
        {
            play.actions.controls.take();           // a jump is not kept
            picture.own.rest();
        }
        const serverTime = picture.clock.tick(localStep), besideTime = picture.beside.tick(localStep);
        view.update(*picture, serverTime, besideTime, client.whole);
        play.world = view.world;
        if (entered || changed)
            arrange(this, play, outfits, entered, again, changed);
        if (countDown.show(client.world.match, client.nowMs, play.presentation))
            play.changed();                         // the server has not heard of the target yet
        play.signs.left = countDown.left;
        foreach (ref unit; play.world.units)
        {
            auto travel = &play.presentation.travel(unit.id);
            if (unit.id == play.own)
                travel.grounded(before, unit.body_, rest);
            else
                travel.estimated(picture.units[view.number(unit.id)].track, unit.apart ? besideTime : serverTime, localStep);
        }
        play.presentation.wears.length = play.world.units.length;
        foreach (i, ref wears; play.presentation.wears)
        {
            const unit = &picture.units[view.number(UnitId(cast(uint) i + 1))];
            wears = Worn(null, unit.looks, unit.colours, false, cast(ItemPlace) unit.rising, (serverTime - unit.risen.number) / float(ticksPerSecond));
        }
        if (entered && !stays)
            cameAt = localStep;
        play.presentation.duels.follow(picture.flags, localStep - cameAt < ticksPerSecond, class_ => colourOf(play.presentation.looks, class_));
        play.presentation.duels.isOut = picture.fledAt != 0;
        play.presentation.flight = picture.own.currentFlight;
        entered = false;
        act(play);
        if (points != play.world.unit(play.own).comboPoints)
        {
            // Vitals reports the count but not which target owns it.
            points = play.world.unit(play.own).comboPoints;
            play.notices ~= Notice(points);
        }
        commands.answered(play);
    }

    /// Each picture shows its own time, not that of the last step: the camera, the player's own body, and everybody else.
    void glide(Play play)
    {
        if (!ready || arriving)
            return;
        auto picture = &client.world;
        const part = cast(float)(play.elapsedSteps - cast(ulong) play.elapsedSteps), seconds = (part - passed) / ticksPerSecond;
        if (seconds <= 0)
            return;
        turn(play, seconds);
        const now = localStep + double(part);
        const serverTime = picture.clock.tick(now), besideTime = picture.beside.tick(now);
        view.follow(*picture, serverTime, besideTime);
        foreach (ref unit; play.world.units)
        {
            auto travel = &play.presentation.travel(unit.id);
            if (unit.id != play.own)
                travel.estimated(picture.units[view.number(unit.id)].track, unit.apart ? besideTime : serverTime, now);
            else if (playing)
            {
                const held = play.actions.controls.directions;
                tapped.bits |= held.bits & ~walked.bits;
                const next = picture.own.glide(part, held | tapped, play.actions.controls.pendingJump, play.actions.controls.facing);
                travel.grounded(picture.own.state.body_, next, seconds);
            }
            else
                travel.grounded(unit.body_, unit.body_, seconds);
        }
        passed = part;
        act(play);
    }

    private void turn(Play play, float seconds)
    {
        const state = &client.world.own.state();
        if (playing || isStarting)
            play.actions.controls.pass(seconds, playing && state.body_.medium == Medium.air);
        if (playing && !state.mayTurn)
            play.actions.controls.facing = state.body_.facing;
    }

    private void act(Play play)
    {
        if (playing || isStarting)
            play.click();
        if (playing || isStarting && client.world.match.round)
            give(play);
    }

    /// The chat goes on whether they play or a match is over.
    void converse(Play play)
    {
        if (!ready || arriving)
            return;
        social.converse(play);
        using.follow(play);
        errand.follow(play);
        followSeat(this, play);
        goods.follow(play);
        deeds.follow(play);
        worlds.follow(play);
    }

    /// How many motions were shown that the server has not spoken about yet.
    size_t unconfirmed() const { return commands.unconfirmed; }

    void hearServer(Play play)
    {
        commands.heard(play);
        if (play.world.ended && !finished)
        {
            finished = true;
            play.notices ~= Notice(client.world.match);
        }
    }

    ScreenView screen(Play play)
    {
        return screenOf(this, play);
    }
}
