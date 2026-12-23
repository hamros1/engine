/// Wires Studio to a fight, runs the local opponent and reports what happens.
module engine.apps.studio.fight;

import engine.client.online : Online;
import engine.game.partner : Partner;
import engine.game.mind : Mind;
import engine.client.view.drift : drawDrift;
import engine.scene.effects : EffectVertex;
import engine.client.view.fighter : Fighter, Side;
import engine.apps.studio.world : Place;
import engine.client.bars : Bar, Bars;
import engine.client.camera : FollowCamera;
import engine.client.hud : Hud;
import engine.client.play : Play;
import engine.client.tooltips : Tooltips;
import engine.client.macros : Macros;
import engine.client.looks : Looks;
import engine.client.sounds : Cue, SoundTables;
import engine.client.speaker : Speaker;
import engine.client.targeting : Targeting;
import engine.client.view.presentation : Presentation;
import engine.client.view.visuals : Visuals, VisualTables;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : lerp, Mat4, Vec3;
import engine.core.time : ticksPerSecond;
import wire = engine.protocol.messages;
import engine.game.control : moveOf, MoveInput, OwnState, predict;
import engine.game.defs : SpellId, Stat;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.step : Command, step;
import engine.game.unit : Body, Medium, Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList;
import engine.scene.frame : Frame, Instance;
import engine.uimodel.views : ScreenView;
import std.conv : text;
import std.sumtype : match;
import std.typecons : Rebindable;

final class Fight
{
    private Play play;
    private enum other = UnitId(2);       /// offline, without a team the one across
    private Online online;

    private const(Place)* place;
    private EffectVertex[] drifting;
    private Rebindable!(const Rules) rules;
    private const Looks looks;
    private const(Side)[] sides;
    private const string[SpellId] names;
    private const Vec3 start;
    private Body[] before;          /// where each unit was one step ago
    private Partner[] partners;     /// everybody but the player, from unit 2
    private const size_t ours;      /// the first of the units are on the player's side
    private Command[] waiting;      /// for the next step
    private float[2] viewport = 0;
    private float left = 0;         /// time that did not fill a step yet
    private string last;            /// what was told last
    void delegate(string) tell;     /// takes a line about what happened
    const(Rules) delegate() reread; /// the rows as they are on disk now, for the next match
    void delegate(const Cue[]) listen;      /// takes what is about to be played
    private bool quiet;             /// the player was told that the server says nothing

    this(const(Place)* place, const Rules rules, const(Side)[] sides, const string[SpellId] names, Vec3 start,
        Stage delegate() newStage, const Looks looks, Hud hud, string circle, const SoundTables soundTables, Speaker speaker,
        Online online = null, VisualTables visuals = VisualTables.init, float shakeScale = 1,
        Mind[] minds = null, size_t ours = 1)
    in (ours && ours <= sides.length)
    {
        this.ours = ours;
        this.place = place;
        this.rules = rules;
        this.looks = looks;
        this.sides = sides;
        this.names = names;
        this.start = start;
        play = new Play(new Presentation(newStage(), looks, hud, circle, soundTables, speaker, visuals, shakeScale));
        play.presentation.tooltips = new Tooltips(rules, looks);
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
        import std.math : PI;

        last = null;
        play.notices = null;
        play.presentation.hud.clearFeedback();
        foreach (ref partner; partners)
            partner.reset();
        play.world = new World(rules, place.collision, rules.tables.matchModes[0].id, cast(ulong)(play.elapsedSteps * 1000 / ticksPerSecond) + 1);
        play.presentation.speaker.hush();
        before = null;
        foreach (i, ref side; sides)
        {
            const theirs = i >= ours;
            const place = theirs ? i - ours : i;        // ten yards apart, and three beside a friend
            Body body_ = {position: floorAt(start + Vec3(theirs * 10.0f, place * 3.0f, 0)), facing: theirs * float(PI)};
            play.world.spawn(side.class_, 80, theirs, body_);
            before ~= body_;
        }
        play.presentation.begin(play.world, play.own, sides);
        play.fillBar(sides[play.own.value - 1].bar);
        play.actions.controls.facing = 0;
        play.targeting = Targeting.init;
        waiting = null;
        foreach (ref unit; play.world.units)
            play.presentation.feet(unit.id, feet(unit.id));
        play.presentation.observe(play.actions.controls, play.actions.controls.facing);
    }

    private Vec3 floorAt(Vec3 position)
    {
        OwnState state;
        state.body_.position = position;
        state.body_.medium = Medium.air;
        foreach (i; 0 .. 10 * ticksPerSecond)
            if (state.body_.medium == Medium.air)
                predict(place.collision, rules.movement, state, MoveInput(i + 1));
        return state.body_.position;
    }

    bool wantsMouse() const
    {
        return play.actions.controls.wantsMouse;
    }

    /// Returns false when the player leaves.
    bool handle(const InputEvent event)
    {
        if (online && !online.playing && !online.isStarting)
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
        play.observe(online ? play.world.unit(play.own).body_.facing : play.actions.controls.facing, seconds);
        drain();
        listen(play.presentation.cues);
        play.presentation.play(play.actions.controls);
        play.presentation.hud.show(screen(), seconds);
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
            foreach (i, ref unit; play.world.units)
                before[i] = unit.body_;
            const move = Command(play.own, typeof(Command.action)(moveOf(MoveInput(0, play.actions.controls.take, play.actions.controls.facing))));
            auto commands = move ~ waiting;
            foreach (i, ref partner; partners)
                commands ~= partner.think(play.world, UnitId(cast(uint) i + 2));
            const events = step(play.world, commands);
            waiting = null;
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

    private void travel(float seconds)
    {
        foreach (i, ref unit; play.world.units)
            play.presentation.travel(unit.id).grounded(before[i], unit.body_, seconds);
    }

    package Vec3 headOf(UnitId id)
    {
        return play.presentation.headOf(id);
    }

    package UnitId self() const
    {
        return play.own;
    }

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
        frame.instances = others;
        frame.marks = null;
        frame.effects = null;
        frame.black = false;
        if (between)
        {
            frame.instances = null;
            frame.black = true;
            return;
        }
        play.presentation.show(frame, play.actions.controls, play.targeting.target, aspect, viewport);
        if (!frame.black)
        {
            drawDrift(drifting, place.drift, frame.camera, play.elapsedSteps / ticksPerSecond);
            frame.effects = drifting ~= frame.effects;
        }
    }

    /// On the way from one place to another there is nothing to see.
    private bool between() const
    {
        return online && (!online.ready || online.arriving);
    }

    DrawList over(const Mat4 projection)
    {
        if (between)
            return DrawList.init;
        return play.presentation.over(projection);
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

    private static string healthOf(const ref Unit unit)
    {
        return text(unit.health, " of ", cast(int) unit.stat(Stat.maxHealth));
    }

    private string whoIs(UnitId id) const
    {
        if (online)
            return id ? online.view.names[id.value - 1] : "unknown";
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

unittest // a whole fight in Nagrand Arena: tab, an ability, auto attacks, and somebody dies
{
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : soundsOf, speakerOf;
    import engine.audio.mixer : Mixer;
    import engine.apps.studio.tables : LookTables, spellNamesIn;
    import engine.apps.studio.world : solidOf;
    import engine.assets.content : Content;
    import engine.game.defs : Tables;
    import engine.assets.animation : Bone, BoneMotion, BoneRole, Clip, Marker;
    import engine.client.view.motions : MotionSet;
    import engine.formats.client : clientFiles;
    import engine.formats.map : readMap;
    import engine.game.collision : CollisionMap;
    import engine.platform.files : localSetting, OpenFile;
    import std.algorithm : canFind;
    import std.stdio : writeln;

    const folder = localSetting("../..", "wow");
    if (folder == "")
    {
        writeln("SKIPPED: a fight in Nagrand Arena needs the client's folder in local/wow.txt");
        return;
    }
    const content = Content.named("../..");
    const looks = content.load!LookTables;
    auto files = clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    const map = readMap(files, "pvpzone05");
    Place place = {collision: new CollisionMap(solidOf(map), [])};
    Clip[] clips;
    foreach (ref def; looks.motions)
    {
        Clip clip = {number: def.clip, length: 1000, blend: 150, weight: 1, bones: new BoneMotion[2], markers: [Marker("hit", 400)]};
        clips ~= clip;
    }
    Fighter body_ = {bones: [Bone(-1, Vec3.init, BoneRole.root), Bone(0, Vec3.init, BoneRole.spine)], motions: MotionSet(looks.motions, clips), eyes: 1.9};
    import engine.apps.studio.tables : barOf;
    const sides = [Side(&body_, looks.classes[1].id, barOf(looks, looks.classes[1].id)), Side(&body_, looks.classes[0].id)];
    auto fight = new Fight(&place, new Rules(content.load!Tables), sides, spellNamesIn(content, looks), Vec3(4055, 2921, 14),
        () => new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks), hudOf(looks, content), looks.marks[0].picture,
        soundsOf(looks), speakerOf(new Mixer, files, looks));
    string[] told;
    fight.tell = (line) { told ~= line; };
    void press(Key key, bool down = true)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
        fight.handle(event);
    }

    press(Key.digit1);                      // too far away, but it finds the enemy
    fight.advance(0.1, [1600, 900]);
    assert(fight.play.targeting.target == Fight.other && told.length == 1);
    press(Key.w);
    foreach (i; 0 .. 80)                    // 1.3 s are 9 yards
        fight.advance(1.0f / 60, [1600, 900]);
    press(Key.w, false);
    foreach (i; 0 .. 60 * 60)
    {
        if (i % 60 == 0)
            press(Key.digit1);
        fight.advance(1.0f / 60, [1600, 900]);
    }
    assert(told.canFind!(line => line.canFind("auto attack")) && told.canFind("the other one died; R begins again"));
    assert(!fight.play.world.unit(Fight.other).alive && fight.play.world.unit(fight.play.own).alive);
    press(Key.r);
    assert(fight.play.world.unit(Fight.other).alive && !fight.play.targeting.target);
}
