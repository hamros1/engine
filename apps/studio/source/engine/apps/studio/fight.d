/// Wires Studio to a fight, runs the local opponent and reports what happens.
module engine.apps.studio.fight;

import engine.client.online : Online;
import engine.game.partner : Partner;
import engine.game.mind : Mind;
import engine.client.view.drift : drawDrift;
import engine.client.view.thinning : othersOf, Thinning;
import engine.scene.effects : Triangles;
import engine.client.view.fighter : Side;
import engine.apps.studio.hunted : Hunted;
import engine.apps.studio.starts : floorAt, startOf;
import engine.apps.studio.world : Place;
import engine.client.bars : Bar, Bars;
import engine.client.builder : Builder;
import engine.client.camera : FollowCamera;
import engine.client.ending : CountDown;
import engine.client.forge.scene : isForging, overForge, showForge;
import engine.client.hud : Hud;
import engine.client.play : Play;
import engine.client.tooltips : Tooltips;
import engine.client.macros : Macros;
import engine.client.looks : Looks;
import engine.client.sounds : Cue, SoundTables;
import engine.client.speaker : Speaker;
import engine.client.targeting : Targeting;
import engine.client.view.moves : Moves;
import engine.client.view.presentation : Presentation;
import engine.client.view.visuals : Visuals, VisualTables;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, lerp, Mat4, Vec2, Vec3;
import engine.core.time : ticksPerSecond, toMs;
import wire = engine.protocol.messages;
import engine.game.control : moveOf, MoveInput;
import engine.game.defs : ModeId, SpellId, Stat;
import engine.game.events;
import engine.game.rounds : isBreak, isBroughtBack, isPause;
import engine.game.rules : Rules;
import engine.game.step : Command, step;
import engine.game.unit : Body, Medium, Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList;
import engine.scene.frame : Frame, Instance;
import engine.uimodel.views : ScreenView;
import std.algorithm : canFind, max;
import std.conv : text;
import std.sumtype : match;
import std.typecons : Rebindable;

final class Fight
{
    package Play play;
    package enum other = UnitId(2);       /// offline, without a team the one across
    private Online online;

    private const(Place)* place;
    private Thinning thinning;
    private Rebindable!(const Rules) rules;
    private const Looks looks;
    private const(Side)[] sides;
    private const string[SpellId] names;
    private const Vec3 start;
    private Body[] before;          /// where each unit was one step ago
    private Partner[] partners;     /// everybody but the player, from unit 2
    private const size_t ours;      /// the first of the units are on the player's side
    private Hunted hunted;          /// if the other side is the enemy of a mission
    private const size_t began;     /// so many units were there at the beginning of a match
    private Command[] waiting;      /// for the next step
    private float[2] viewport = 0;
    private float left = 0;         /// time that did not fill a step yet
    private string last;            /// what was told last
    void delegate(string) tell;     /// takes a line about what happened
    const(Rules) delegate() reread; /// the rows as they are on disk now, for the next match
    void delegate(const Cue[]) listen;      /// takes what is about to be played
    private CountDown countDown;    /// offline. The last thing that it was told:
    private wire.MatchState standing;
    private bool quiet;             /// the player was told that the server says nothing

    this(const(Place)* place, const Rules rules, const(Side)[] sides, const string[SpellId] names, Vec3 start,
        Stage delegate() newStage, const Looks looks, Hud hud, string circle, const SoundTables soundTables, Speaker speaker,
        Online online = null, VisualTables visuals = VisualTables.init, float shakeScale = 1,
        Mind[] minds = null, size_t ours = 1, Hunted hunted = Hunted.init)
    in (ours && ours <= sides.length)
    {
        this.ours = ours;
        this.hunted = hunted;
        began = sides.length;
        this.place = place;
        this.rules = rules;
        this.looks = looks;
        this.sides = sides;
        this.names = names;
        this.start = start;
        play = new Play(new Presentation(newStage(), looks, hud, circle, soundTables, speaker, visuals, shakeScale));
        play.presentation.tooltips = new Tooltips(rules, looks);
        play.presentation.shows = &thinning.shows;
        play.presentation.begins = (ref Triangles to, const ref Frame frame) {
            if (!frame.black) drawDrift(to, this.place.drift, frame.camera, frame.follows, play.elapsedSteps / ticksPerSecond);
        };
        tell = (line) {};
        listen = (cues) {};
        this.online = online;
        if (online)
            online.begin(sides);
        else
        {
            foreach (i; 1 .. sides.length)
                partners ~= Partner(false, i <= minds.length ? minds[i - 1] : null);
            play.own = UnitId(1);
            play.actions.controls.camera = FollowCamera(sides[0].fighter.eyes, rules.movement.bodyHeight);
            begin();
        }
    }

    /// The bars and macros that the player made earlier.
    void useBars(Bars bars, Macros macros)
    {
        play.bars = bars;
        play.useMacros(macros);
        if (!online)
            play.fillBar(sides[play.own.value - 1].bar);
    }

    /// Takes the numbers from the rows again, so that they can be changed while one plays. A mistake in them changes nothing.
    private void renew()
    {
        if (!reread)
            return;
        try
        {
            const fresh = reread();
            auto tooltips = new Tooltips(fresh, looks);
            foreach (ref partner; partners)
                if (partner.mind)
                    partner.mind.check(fresh);
            play.presentation.tooltips = tooltips;
            rules = fresh;
            say("read the numbers again");
        }
        catch (Exception problem)
            say("kept the old numbers: " ~ problem.msg);
    }

    /// A new match, with everybody back where they began.
    private void begin()
    {
        import engine.core.random : Random;
        import engine.game.practiceways : anyVow;

        last = null;
        play.targeting = Targeting.init;
        play.notices = null;
        play.presentation.hud.clearFeedback();
        sides = sides[0 .. began];
        if (!online)
            partners = partners[0 .. began - 1];
        foreach (ref partner; partners)
            partner.reset();
        hunted.begin(partners);
        const mode = play.presentation.builder ? ModeId.init : place.mode ? place.mode : rules.tables.matchModes[0].id;
        play.world = new World(rules, place.collision, mode, cast(ulong)(play.elapsedSteps * 1000 / ticksPerSecond) + 1);
        play.world.holding.at = place.held;
        play.presentation.speaker.hush();
        auto dice = Random(cast(ulong)(play.elapsedSteps * 1000 / ticksPerSecond) + 1, uint.max);
        foreach (i, ref side; sides)
        {
            const theirs = i >= ours;
            Body body_ = startOf(*this.place, start, theirs, theirs ? i - ours : i);
            body_.position = floorAt(*this.place, rules, body_.position);
            play.world.spawn(side.class_, 80, theirs, body_, theirs ? hunted.given : null, !i ? play.kept(rules) : theirs && hunted ? null : [anyVow(rules, dice)]);
        }
        countDown = CountDown.init;
        standing = wire.MatchState.init;
        arrange();
    }

    /// In a world that somebody builds there is no match: nothing counts down, and one may go at once.
    void buildsIn(Builder builder)
    {
        play.comesTo(builder);
        if (builder && !online)
            begin();
    }

    /// Everybody stands where they begin, in a new match or a new round.
    private void arrange()
    {
        before = null;
        foreach (ref unit; play.world.units)
            before ~= unit.body_;
        play.presentation.begin(play.world, play.own, sides);
        play.fillBar(sides[play.own.value - 1].bar);
        play.actions.controls.restart(play.world.unit(play.own).body_.facing);
        waiting = null;
        foreach (ref unit; play.world.units)
            play.presentation.feet(unit.id, feet(unit.id));
        play.presentation.observe(play.actions.controls, play.actions.controls.facing);
    }

    /// Somebody has come in the middle of it.
    private void welcome()
    {
        Moves moves;
        foreach (i, ref unit; play.world.units)
            moves.before ~= i < before.length ? unit.id : UnitId.init;
        foreach (ref unit; play.world.units[before.length .. $])
            before ~= unit.body_;
        play.presentation.arrange(play.own, sides, moves);
        foreach (ref unit; play.world.units)
            play.presentation.feet(unit.id, feet(unit.id));
    }

    bool wantsMouse() const
    {
        return play.presentation.builder && play.presentation.builder.isOpen ? play.presentation.builder.turns : play.actions.controls.wantsMouse;
    }

    /// Returns false when the player leaves.
    bool handle(const InputEvent event)
    {
        if (online && !online.playing && !online.isStarting && !online.goesOn)
            return play.waits(event);
        const canStop = online ? online.client.world.casts.canStop : cast(bool) play.world.unit(play.own).cast_.spell;
        const handled = play.handle(event, canStop);
        if (!online && play.unused)
        {
            if (event.key == Key.o)
            {
                foreach (ref partner; partners)
                    partner.fights = !partner.fights;
                say(partners[0].fights ? "the other one fights" : "the other one stands still");
            }
            if (event.key == Key.r)
            {
                renew();
                begin();
            }
        }
        give();
        drain();
        return handled;
    }

    private void give()
    {
        if (online)
        {
            online.give(play);
            return;
        }
        bool selected;
        foreach (command; play.take(selected))
            waiting ~= command;
    }

    /// Aspect is the width of the window for each height, and size both in points.
    void advance(double elapsed, float[2] size)
    {
        viewport = size;
        const seconds = play.advance(elapsed);
        if (online)
        {
            throughGate();
            if (!online.ready)
                return;
        }
        else
            offline(seconds);
        foreach (ref unit; play.world.units)
            play.presentation.feet(unit.id, feet(unit.id));
        play.observe(online ? online.client.world.own.shownFacing : play.actions.controls.facing, seconds);
        drain();
        listen(play.presentation.cues);
        play.presentation.play(play.actions.controls);
        play.presentation.hud.show(screen(), seconds);
        if (play.presentation.builder)
            play.presentation.builder.advance(seconds, size);
    }

    package ScreenView screen()
    {
        if (online)
            return online.screen(play);
        return play.macroUse.screen((const ref abilities, targets) => play.presentation.models.view(play.world, play.own, play.targeting.target,
            play.targeting.focus, abilities, play.actions.plates, true, targets));
    }

    /// Report notices at their original points within a step.
    private void throughGate()
    {
        while (online.read(play))
        {
            if (quiet != online.client.isQuiet)
            {
                quiet = !quiet;
                say(quiet ? "the server does not answer" : "the server answers again");
            }
            drain();
            online.advance(play);
            drain();
            online.hearServer(play);
            drain();
        }
        online.glide(play);
        online.converse(play);
        online.flush();
    }

    private void offline(float seconds)
    {
        play.actions.controls.pass(seconds, play.world.unit(play.own).body_.medium == Medium.air);
        play.click();
        give();
        enum float stepLength = 1.0f / ticksPerSecond;
        float shown = left;
        left += seconds;
        while (left >= stepLength)
        {
            left -= stepLength;
            travel(stepLength - shown);
            shown = 0;
            if (hunted && hunted.update(play.world, partners, sides))
                welcome();
            foreach (i, ref unit; play.world.units)
                before[i] = unit.body_;
            const move = Command(play.own, typeof(Command.action)(moveOf(MoveInput(0, play.actions.controls.take, play.actions.controls.facing))));
            auto commands = move ~ waiting;
            foreach (i, ref partner; partners)
                commands ~= partner.think(play.world, UnitId(cast(uint) i + 2));
            const events = step(play.world, commands);
            waiting = null;
            if (isBroughtBack(play.world) || play.world.returned.canFind(play.own))
                arrange();
            else
                foreach (id; play.world.returned)
                    before[id.value - 1] = play.world.unit(id).body_;
            count();
            play.presentation.heard(events);
            foreach (ref event; events)
                play.describe(event);
            drain();
            if (play.targeting.target && !play.world.exists(play.targeting.target))
                play.targeting.target = UnitId.init;
            if (play.targeting.focus && !play.world.exists(play.targeting.focus))
                play.targeting.focus = UnitId.init;
        }
        travel(left - shown);
    }

    /// The break before a round, as the server would tell of it.
    private void count()
    {
        const world = play.world;
        if (!world.rounds.number)
            return;
        const phase = world.ended ? wire.MatchPhase.over : isBreak(world) ? wire.MatchPhase.waiting : wire.MatchPhase.running;
        const counts = phase == wire.MatchPhase.waiting && !isPause(world);
        if (phase != standing.phase || world.rounds.begins.number != standing.begins || counts != (standing.startsInMs > 0))
            standing = wire.MatchState(phase: phase, startsInMs: counts ? cast(ushort) toMs(world.rounds.begins - world.now) : ushort(0),
                begins: cast(uint) world.rounds.begins.number);
        if (countDown.show(standing, world.now.number * 1000.0 / ticksPerSecond, play.presentation))
            play.changed();             // whoever is selected is attacked, as when a match begins on the server
        play.signs.left = countDown.left;
    }

    private void travel(float seconds)
    {
        foreach (i, ref unit; play.world.units)
            play.presentation.travel(unit.id).grounded(before[i], unit.body_, seconds);
    }

    package Vec3 headOf(UnitId id)
    {
        return play.presentation.headOf(id);
    }

    package UnitId self() const => play.own;

    package Visuals visuals() { return play.presentation.visuals; }

    package const(Bar) bar() const
    {
        return play.bar;
    }

    package inout(Hud) display() inout
    {
        return play.presentation.hud;
    }

    /// For the tests: what its body does, in milliseconds.
    package float[2] motionOf(UnitId id) const
    {
        return play.presentation.motionOf(id);
    }

    package auto bendOf(UnitId id) const { return play.presentation.bendOf(id); }

    package Vec3 feet(UnitId id) const @safe
    {
        if (online)
            return id == play.own ? online.client.world.own.shown : play.world.unit(id).body_.position;
        return lerp(before[id.value - 1].position, play.world.unit(id).body_.position, left * ticksPerSecond);
    }

    /// Fills in the camera and adds everybody to what stands there.
    void show(ref Frame frame, const(Instance)[] others, float aspect)
    {
        frame.instances = between ? null : others;
        frame.marks = null;
        frame.effects = null;
        frame.black = between;
        if (between)
            return;
        play.presentation.show(frame, play.actions.controls, play.targeting.target, aspect, viewport);
        play.shadows.show(frame, play.world, play.own, play.presentation);
        thinning.show(frame, others.length, place.bulks, play.elapsedSteps / ticksPerSecond, aspect, othersOf(play.world, play.presentation, play.own));
        if (!frame.black)
        {
            play.signs.draw(play.presentation.corners, play.world, play.presentation, frame.camera.position);
            play.presentation.hud.hang(play.presentation.corners, frame.camera.position);
            frame.effects = play.presentation.corners.all;
        }
        play.finish.show(frame, play.presentation, aspect);
        if (!play.finish.runs)
            showForge(frame, play.presentation, play.own, others, aspect);
    }

    /// On the way from one place to another there is nothing to see.
    package bool between() const
    {
        return online && (!online.ready && !online.goesOn || online.arriving);
    }

    DrawList over(const Mat4 projection)
    {
        const window = Vec2(viewport[0], viewport[1]);
        return between ? DrawList.init : play.finish.runs ? play.presentation.hud.drawQuestion(play.finish.over(play.presentation, projection, window))
            : isForging(play.presentation) ? play.presentation.hud.drawQuestion(overForge(play.presentation, projection, window)) : play.presentation.over(projection);
    }

    /// One line about the state, for the terminal.
    string state() const
    {
        const unit = play.world.unit(play.own);
        const power = rules.class_(unit.class_).power;
        auto line = text("You ", healthOf(unit), ", ", power, " ", unit.powers[power].whole);
        if (unit.comboPoints)
            line ~= text(", ", unit.comboPoints, " points");
        if (unit.isCasting)
            line ~= text(", casting ", names[unit.cast_.spell]);
        if (play.targeting.target)
        {
            const target = play.world.unit(play.targeting.target);
            line ~= text("  |  Target ", target.alive ? healthOf(target) : "dead");
            if (target.isCasting)
                line ~= text(", casting ", names[target.cast_.spell]);
        }
        else
            line ~= "  |  No target";
        return line ~ "  |  " ~ last;
    }

    private static string healthOf(const ref Unit unit) => text(unit.health, " of ", cast(int) unit.stat(Stat.maxHealth));

    private string whoIs(UnitId id) const
    {
        if (online)
            return id ? text(online.view.names[id.value - 1], " ", id.value) : "unknown";
        return id == play.own ? "your" : "the other's";
    }

    private void say(string line)
    {
        last = line;
        tell(line);
    }

    private void drain()
    {
        foreach (ref notice; play.notices)
            notice.match!(
                (bool quiet) => say(quiet ? "sound off" : "sound on"),
                (wire.EnterArea area) => say(text(online.client.world.hasMatch ? "match " : "area ", area.matchId, ", unit ", area.you)),
                (wire.CastAnswer answer) => say(text("answer ", answer.request, " ", names[SpellId(answer.spell)], " ", answer.result)),
                (wire.MatchState result) => say(text("match over, winning side ", result.winner, ", retries ", online.retries)),
                (ubyte points) => say(text("combo points ", points)),
                (wire.CastSpell message) => say(text("press ", message.request, " ", names[SpellId(message.spell)])),
                (CastFailed failed) => say(text(names[failed.spell], ": ", failed.reason)),
                (UnitDied died) => say(online ? whoIs(died.unit) ~ " died" : died.unit == play.own ? "you died; R begins again" : "the other one died; R begins again"),
                (Damaged result) {
                    say(text(whoIs(result.source), " ", result.spell ? names[result.spell] : "auto attack", ": ", result.outcome.landed
                        ? text(result.amount + result.overkill, result.outcome == Outcome.critical ? " critical" : "", result.absorbed ? text(", ", result.absorbed, " absorbed") : "")
                        : text(result.outcome)));
                },
            );
        play.notices = null;
    }
}
