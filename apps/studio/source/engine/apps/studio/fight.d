/// The shared controls and presentation of a Studio fight, local or through the gate.
module engine.apps.studio.fight;

import engine.apps.studio.online : Online;
import engine.apps.studio.partner : Partner;
import engine.client.view.fighter : Fighter, Side;
import engine.apps.studio.world : Place;
import engine.client.camera : FollowCamera;
import engine.client.hud : Hud;
import engine.client.input.actions : Actions;
import engine.client.input.controls : Controls;
import engine.client.models : Looks;
import engine.client.sounds : Cue, SoundTables;
import engine.client.speaker : Speaker;
import engine.client.targeting : candidatesOf, pick, Targeting;
import engine.client.view.presentation : Presentation;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : lerp, Mat4, Vec3;
import engine.core.time : ticksPerSecond;
import engine.client.predict.feedback : Feedback;
import wire = engine.protocol.messages;
import engine.game.control : moveOf, MoveInput, OwnState, predict;
import engine.game.defs : ClassId, SpellFlag, SpellId, Stat;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.step : Command, StartAttack, step, StopAttack, StopCasting, UseSpell;
import engine.game.unit : Body, Medium, Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList;
import engine.scene.frame : Frame, Instance;
import engine.uimodel.views : ScreenView;
import std.conv : text;
import std.sumtype : match;

final class Fight
{
    private UnitId own;
    private enum other = UnitId(2);       /// offline partner
    private Online online;
    private Side[ClassId] outfits;
    private ulong localStep;
    private Feedback feedback;
    private bool finished;
    private ubyte points;

    private const(Place)* place;
    private const Rules rules;
    private const(Side)[] sides;
    private SpellId[12] bar;
    private const string[SpellId] names;
    private const Vec3 start;
    private World world;
    private Presentation presentation;
    private Vec3[] before;          /// where each unit was one step ago
    private Targeting targeting;
    private Partner partner;
    private Actions actions;
    private Command[] waiting;      /// for the next step
    private float left = 0;         /// time that did not fill a step yet
    private double elapsedSteps = 0;   /// includes the fraction between pictures
    private string last;            /// what was told last
    void delegate(string) tell;     /// takes a line about what happened
    void delegate(const Cue[]) listen;      /// takes what is about to be played
    private bool quiet;             /// the player was told that the server says nothing

    this(const(Place)* place, const Rules rules, const(Side)[] sides, const string[SpellId] names, Vec3 start,
        Stage delegate() newStage, const Looks looks, Hud hud, string circle, const SoundTables soundTables, Speaker speaker,
        Online online = null)
    {
        this.place = place;
        this.rules = rules;
        this.sides = sides;
        this.names = names;
        this.start = start;
        presentation = new Presentation(newStage(), looks, hud, circle, soundTables, speaker);
        tell = (line) {};
        listen = (cues) {};
        this.online = online;
        if (online)
        {
            foreach (side; sides)
                outfits[side.class_] = side;
        }
        else
        {
            own = UnitId(1);
            bar = sides[0].bar;
            actions.controls.camera = FollowCamera(sides[0].fighter.eyes, rules.movement.bodyHeight);
            begin();
        }
    }

    /// A new match, with everybody back where they began.
    private void begin()
    {
        import std.math : PI;

        world = new World(rules, place.collision, rules.tables.matchModes[0].id, cast(ulong)(elapsedSteps * 1000 / ticksPerSecond) + 1);
        presentation.speaker.hush();
        before = null;
        foreach (i, ref side; sides)
        {
            Body body_ = {position: floorAt(start + Vec3(i * 10.0f, 0, 0)), facing: i * float(PI)};     // ten yards apart
            world.spawn(side.class_, 80, cast(ubyte) i, body_);
            before ~= body_.position;
        }
        presentation.begin(world, own, sides);
        actions.controls.facing = 0;
        targeting = Targeting.init;
        waiting = null;
        observe();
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
        return actions.controls.wantsMouse;
    }

    /// Returns false when escape had nothing to stop.
    bool handle(const InputEvent event)
    {
        if (online && !online.playing)
            return event.kind != InputEvent.Kind.keyDown || event.key != Key.escape;
        actions.handle(event);
        if (!online && event.kind == InputEvent.Kind.keyDown)
        {
            if (event.key == Key.p)
            {
                partner.fights = !partner.fights;
                say(partner.fights ? "the other one fights" : "the other one stands still");
            }
            if (event.key == Key.r)
                begin();
        }
        if (actions.toggle)
            say(presentation.speaker.toggle() ? "sound off" : "sound on");
        if (actions.press)
        {
            presentation.hud.press(actions.slot);
            use(bar[actions.slot]);
        }
        if (actions.next)
            next(actions.shift);
        if (actions.attack)
        {
            if (world.unit(own).attacking)
                give(StopAttack());
            else
                attack();
        }
        if (actions.escape)
        {
            if (online && online.client.world.casts.shown.spell)
                online.send(wire.StopCasting(online.client.world.casts.shown.requestNumber));
            else if (!online && world.unit(own).isCasting)
                give(StopCasting());
            else if (targeting.target)
                select(UnitId.init);
            else
                return false;
        }
        return true;
    }

    private void give(T)(T action)
    {
        if (!online)
            waiting ~= Command(own, typeof(Command.action)(action));
        else static if (is(T == StartAttack) || is(T == StopAttack))
        {
            static if (is(T == StartAttack))
                const target = action.target;
            else
                const target = UnitId.init;
            online.view.attack(target);
            online.send(wire.SetAttack(online.view.number(target)));
        }
    }

    private bool next(bool back)
    {
        bool selected;
        const found = targeting.next(candidatesOf(world, own), world.unit(own), elapsedSteps, back, selected);
        if (selected)
            changed();
        return found;
    }

    private void select(UnitId target)
    {
        if (targeting.select(target))
            changed();
    }

    private void changed()
    {
        if (online)
            online.send(wire.SetTarget(online.view.number(targeting.target)));
        presentation.selected(targeting.target, hasEnemy);
        UnitId target;
        if (targeting.attack(world.unit(own), world.units, target))
        {
            if (target)
                give(StartAttack(target));
            else
                give(StopAttack());
        }
    }

    private bool hasEnemy() const
    {
        return targeting.hasEnemy(world.unit(own), world.units);
    }

    /// As in WoW, whoever attacks nobody gets the nearest enemy.
    private void attack()
    {
        if (hasEnemy || next(false))
            give(StartAttack(targeting.target));
    }

    private void use(SpellId spell)
    {
        if (!spell)
            return;
        if (rules.spell(spell).flags.has(SpellFlag.startsAttack) && !hasEnemy)
            next(false);
        if (!online)
        {
            give(UseSpell(spell, targeting.target));
            return;
        }
        wire.CastSpell message;
        const reason = feedback.press(online.client, world, own, spell, targeting.target, online.view.number(targeting.target), message);
        if (reason)
        {
            const failed = GameEvent(CastFailed(own, spell, reason));
            presentation.failed(failed);
            describe(failed);
            return;
        }
        online.send(message);
        presentation.press(spell, feedback.predictInstant(message.request) ? message.request : 0);
        followCast();
        say(text("press ", message.request, " ", names[spell]));
    }

    /// Aspect is the width of the window for each height, and size both in points.
    void advance(double elapsed, float[2] size)
    {
        import std.algorithm : min;

        elapsedSteps += elapsed * ticksPerSecond;
        const seconds = cast(float) min(elapsed, 0.25);
        if (online)
        {
            throughGate(size);
            if (!online.ready)
                return;
        }
        else
            offline(seconds, size);
        observe();
        foreach (ref result; presentation.advance(seconds))
        {
            say(text(whoIs(result.source), " ", result.spell ? names[result.spell] : "auto attack", ": ", result.outcome.landed
                ? text(result.amount + result.overkill, result.outcome == Outcome.critical ? " critical" : "", result.absorbed ? text(", ", result.absorbed, " absorbed") : "")
                : text(result.outcome)));
        }
        listen(presentation.cues);
        presentation.play(actions.controls);
        presentation.hud.show(screen(), seconds);
    }

    package ScreenView screen()
    {
        if (online)
            return presentation.models.connected(world, own, targeting.target, bar, actions.plates, online.view.names,
                online.client.world.casts.shown, online.client.nowMs);
        return presentation.models.view(world, own, targeting.target, bar, actions.plates);
    }

    /// Animation time can be capped, but beginStep counts even a pause. Do not
    /// send a burst of old inputs after the server has already guessed them.
    private void throughGate(float[2] size)
    {
        const until = cast(ulong) elapsedSteps;
        if (until > localStep + ticksPerSecond / 4)
            localStep = until - 1;
        while (localStep < until && !online.stopped.length)
        {
            online.read(++localStep);
            if (!online.ready)
            {
                presentation.speaker.hush();
                continue;
            }
            if (online.client.isQuiet)
                presentation.hud.error("The server does not answer");
            if (quiet != online.client.isQuiet)
            {
                quiet = !quiet;
                say(quiet ? "the server does not answer" : "the server answers again");
            }
            auto picture = &online.client.world;
            const entered = online.entered;
            const changed = online.view.arrange(*picture);
            if (entered)
            {
                online.entered = false;
                actions.controls = Controls.init;
                actions.controls.facing = picture.own.state.body_.facing;
                feedback = Feedback.init;
                finished = false;
                points = 0;
                say(text("match ", picture.area.matchId, ", unit ", picture.area.you));
            }
            if (online.playing)
            {
                actions.controls.pass(1.0f / ticksPerSecond, picture.own.state.body_.medium == Medium.air);
                if (!picture.own.state.mayTurn)
                    actions.controls.facing = picture.own.state.body_.facing;
                online.send(online.client.move(actions.controls.take, actions.controls.facing));
            }
            online.view.update(*picture, picture.clock.tick(localStep));
            world = online.view.world;
            if (entered || changed)
                arrange(entered);
            if (online.playing)
                click(size);
            if (points != world.unit(own).comboPoints)
            {
                // Vitals reports the count but not which target owns it.
                points = world.unit(own).comboPoints;
                say(text("combo points ", points));
            }
            hearServer();
            followCast();
            if (world.ended && !finished)
            {
                finished = true;
                say(text("match over, winning side ", picture.match.winner, ", retries ", online.retries));
            }
        }
        online.flush();
    }

    private void hearServer()
    {
        foreach (ref answer; online.client.world.answers)
        {
            say(text("answer ", answer.request, " ", names[SpellId(answer.spell)], " ", answer.result));
            if (feedback.refused(answer))
                presentation.refused(answer.request);
        }
        foreach (ref event; world.events)
        {
            presentation.heard(event, feedback.predicted(own, event));
            describe(event);
        }
    }

    /// Somebody came or left, or a match begins. Whoever stays goes on with what they do.
    private void arrange(bool entered)
    {
        own = online.view.own;
        Side[] present;
        foreach (ref unit; world.units)
            present ~= outfits[unit.class_];
        sides = present;
        if (!entered)
        {
            const moves = online.view.moves;
            const selected = targeting.target;
            targeting.renumber(moves);
            if (selected && !targeting.target)
                presentation.hud.targetChanged();
            presentation.arrange(own, sides, moves);
        }
        else
        {
            presentation.speaker.hush();
            targeting = Targeting.init;
            presentation.hud.targetChanged();
            presentation.begin(world, own, sides);
            actions.controls.camera = FollowCamera(sides[own.value - 1].fighter.eyes, rules.movement.bodyHeight);
            bar = sides[own.value - 1].bar;
        }
    }

    /// The bar, pose and loop all follow the same prediction.
    private void followCast()
    {
        const spell = online.client.world.casts.shown.spell;
        SpellId stopped;
        if (!feedback.followCast(spell, stopped))
            return;
        presentation.followCast(stopped, spell);
    }

    private void offline(float seconds, float[2] size)
    {
        actions.controls.pass(seconds, world.unit(own).body_.medium == Medium.air);
        click(size);
        enum float stepLength = 1.0f / ticksPerSecond;
        left += seconds;
        while (left >= stepLength)
        {
            left -= stepLength;
            foreach (i, ref unit; world.units)
                before[i] = unit.body_.position;
            const move = Command(own, typeof(Command.action)(moveOf(MoveInput(0, actions.controls.take, actions.controls.facing))));
            const events = step(world, move ~ waiting ~ partner.think(world, other, own));
            waiting = null;
            presentation.heard(events);
            foreach (ref event; events)
                describe(event);
            if (targeting.target && !world.exists(targeting.target))
                targeting.target = UnitId.init;
        }
    }

    private void observe()
    {
        foreach (ref unit; world.units)
            presentation.feet(unit.id, feet(unit.id));
        presentation.observe(actions.controls, online ? world.unit(own).body_.facing : actions.controls.facing);
    }

    private void click(float[2] size)
    {
        float x, y;
        const button = actions.click(size, x, y);
        if (!button)
            return;
        const aspect = size[0] / size[1];
        const camera = actions.controls.camera.place(place.collision, feet(own), actions.controls.facing, aspect);
        const found = pick(candidatesOf(world, own), camera.position, camera.towards(x, y, aspect),
            rules.movement.bodyHeight, (from, to) => place.collision.isClear(from, to));
        if (button == MouseButton.left || found)
            select(found);
        if (button == MouseButton.right && found && hasEnemy)
            give(StartAttack(found));
    }

    package Vec3 headOf(UnitId id)
    {
        return presentation.headOf(id);
    }

    package UnitId self() const
    {
        return own;
    }

    package const(Hud) display() const
    {
        return presentation.hud;
    }

    /// For the tests: what its body does, in milliseconds.
    package float[2] motionOf(UnitId id) const
    {
        return presentation.motionOf(id);
    }

    private Vec3 feet(UnitId id) const @safe
    {
        if (online)
            return world.unit(id).body_.position;
        return lerp(before[id.value - 1], world.unit(id).body_.position, left * ticksPerSecond);
    }

    /// Fills in the camera and adds everybody to what stands there.
    void show(ref Frame frame, const(Instance)[] others, float aspect)
    {
        frame.instances = others;
        frame.marks = null;
        if (online && !online.ready)
            return;
        presentation.show(frame, actions.controls, targeting.target, aspect);
    }

    DrawList over(const Mat4 projection)
    {
        if (online && !online.ready)
            return DrawList.init;
        return presentation.over(projection);
    }

    /// One line about the state, for the terminal.
    string state() const
    {
        const unit = world.unit(own);
        const power = rules.class_(unit.class_).power;
        auto line = text("You ", healthOf(unit), ", ", power, " ", unit.powers[power].whole);
        if (unit.comboPoints)
            line ~= text(", ", unit.comboPoints, " points");
        if (unit.isCasting)
            line ~= text(", casting ", names[unit.cast_.spell]);
        if (targeting.target)
        {
            const target = world.unit(targeting.target);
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
        return id == own ? "your" : "the other's";
    }

    private void say(string line)
    {
        last = line;
        tell(line);
    }

    private void describe(const ref GameEvent event)
    {
        presentation.describe(event, targeting.target);
        event.match!(
            (const CastFailed failed) {
                if (failed.caster != own)
                    return;
                say(text(names[failed.spell], ": ", failed.reason));
            },
            (const UnitDied died) => say(online ? whoIs(died.unit) ~ " died" : died.unit == own ? "you died; R begins again" : "the other one died; R begins again"),
            (const _) {},
        );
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
    assert(fight.targeting.target == Fight.other && told.length == 1);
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
    assert(!fight.world.unit(Fight.other).alive && fight.world.unit(fight.own).alive);
    press(Key.r);
    assert(fight.world.unit(Fight.other).alive && !fight.targeting.target);
}
