/// The player against one other unit, under the rules of the game, in one program and without a server.
module engine.apps.studio.fight;

import engine.apps.studio.partner : Partner;
import engine.apps.studio.world : Fighter, Place;
import engine.client.camera : FollowCamera;
import engine.client.hud : Hud, NumberKind;
import engine.client.input.controls : Controls;
import engine.client.models : Looks, Models, PlateChoice;
import engine.client.sounds : Sounds, SoundTables;
import engine.client.speaker : Speaker;
import engine.client.targeting : candidatesOf, pick, Targeting;
import engine.client.view.animator : Showing;
import engine.client.view.marks : markUnder;
import engine.client.view.stage : showingOf, Stage;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, lerp, Mat4, Vec3;
import engine.core.time : ticksPerSecond;
import engine.game.auras : hasAura;
import engine.game.control : moveOf, MoveInput, OwnState, predict;
import engine.game.defs : AuraKind, ClassId, MovementDef, Power, SpellFlag, SpellId, Stat;
import engine.game.events;
import engine.game.rules : Rules;
import engine.game.space : canSee, mayAttack, mayTurn;
import engine.game.step : Command, StartAttack, step, StopAttack, StopCasting, UseSpell;
import engine.game.unit : Body, Medium, Unit, UnitId;
import engine.game.world : World;
import engine.scene.flat : DrawList;
import engine.scene.frame : AssetId, Frame, GroundMark, Instance;
import engine.uimodel.views : CastEnd;
import std.conv : text;
import std.sumtype : match;

/// Somebody who takes part.
struct Side
{
    const(Fighter)* fighter;
    ClassId class_;
}

final class Fight
{
    private enum own = UnitId(1), other = UnitId(2);

    private const(Place)* place;
    private const Rules rules;
    private const Side[2] sides;
    private const SpellId[12] bar;
    private const string[SpellId] names;
    private const Vec3 start;
    private Stage delegate() newStage;
    private const Looks looks;
    private Hud hud;
    private Vec3[2] heads;         /// where each unit's name belongs, as of the last picture
    private PlateChoice plates = {everyDistance: true};     // an arena
    private const string circle;    /// the picture under the target
    private const SoundTables soundTables;
    private Speaker speaker;

    private Models models;
    private Sounds sounds;
    private World world;
    private Stage stage;
    private Showing[] showings;
    private Vec3[] before;          /// where each unit was one step ago
    private Targeting targeting;
    private Partner partner;
    private Controls controls;
    private Command[] waiting;      /// for the next step
    private float left = 0;         /// time that did not fill a step yet
    private double time = 0;        /// seconds
    private bool shift, control;
    private string last;            /// what was told last
    void delegate(string) tell;     /// takes a line about what happened

    this(const(Place)* place, const Rules rules, const Side[2] sides, const SpellId[12] bar, const string[SpellId] names, Vec3 start,
        Stage delegate() newStage, const Looks looks, Hud hud, string circle, const SoundTables soundTables, Speaker speaker)
    {
        this.place = place;
        this.rules = rules;
        this.sides = sides;
        this.bar = bar;
        this.names = names;
        this.start = start;
        this.newStage = newStage;
        this.looks = looks;
        this.hud = hud;
        this.circle = circle;
        this.soundTables = soundTables;
        this.speaker = speaker;
        tell = (line) {};
        controls.camera = FollowCamera(sides[0].fighter.eyes, rules.movement.bodyHeight);
        begin();
    }

    /// A new match, with everybody back where they began.
    private void begin()
    {
        import std.math : PI;

        world = new World(rules, place.collision, rules.tables.matchModes[0].id, cast(ulong)(time * 1000) + 1);
        stage = newStage();
        models = new Models(looks, hud.colourNames);
        sounds = new Sounds(rules, soundTables, [sides[0].fighter.sounding, sides[1].fighter.sounding], own);
        speaker.hush();
        before = null;
        foreach (i, ref side; sides)
        {
            Body body_ = {position: floorAt(start + Vec3(i * 10.0f, 0, 0)), facing: i * float(PI)};     // ten yards apart
            world.spawn(side.class_, 80, cast(ubyte) i, body_);
            stage.add(side.fighter.look, body_.facing);
            before ~= body_.position;
        }
        controls.facing = 0;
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
        return controls.wantsMouse;
    }

    /// Returns false when escape had nothing to stop.
    bool handle(const InputEvent event)
    {
        if (event.key == Key.leftControl || event.key == Key.rightControl)
            control = event.kind == InputEvent.Kind.keyDown;
        if (event.kind == InputEvent.Kind.focusLost)
            control = shift = false;
        if (control && event.key == Key.s && event.kind == InputEvent.Kind.keyDown)
        {
            say(speaker.toggle() ? "sound off" : "sound on");
            return true;
        }
        controls.handle(event);
        if (event.key == Key.leftShift || event.key == Key.rightShift)
            shift = event.kind == InputEvent.Kind.keyDown;
        if (event.kind != InputEvent.Kind.keyDown)
            return true;
        switch (event.key)
        {
        case Key.digit1: .. case Key.equals:        // the keys 1 to 0, - and = lie side by side
            hud.press(event.key - Key.digit1);
            use(bar[event.key - Key.digit1]);
            break;
        case Key.tab: next(shift); break;
        case Key.t:
            if (world.unit(own).attacking)
                give(StopAttack());
            else
                attack();
            break;
        case Key.p:
            partner.fights = !partner.fights;
            say(partner.fights ? "the other one fights" : "the other one stands still");
            break;
        case Key.v:
            if (shift)
                plates.friends = !plates.friends;
            else
                plates.enemies = !plates.enemies;
            break;
        case Key.r: begin(); break;
        case Key.escape:
            if (world.unit(own).isCasting)
                give(StopCasting());
            else if (targeting.target)
                select(UnitId.init);
            else
                return false;
            break;
        default: break;
        }
        return true;
    }

    private void give(T)(T action)
    {
        waiting ~= Command(own, typeof(Command.action)(action));
    }

    private bool next(bool back)
    {
        const unit = world.unit(own), old = targeting.target;
        const found = targeting.next(candidatesOf(world, own), unit.body_.position, unit.body_.facing, time * 1000, back);
        if (found && old != targeting.target)
            changed();
        return found;
    }

    private void select(UnitId target)
    {
        if (target == targeting.target)
            return;
        targeting.target = target;
        changed();
    }

    /// An attack goes over to the new target, and ends when there is none.
    private void changed()
    {
        hud.targetChanged();
        sounds.selected(targeting.target.value != 0, hasEnemy);
        if (!world.unit(own).attacking)
            return;
        if (targeting.target && mayAttack(world.unit(own), world.unit(targeting.target)))
            give(StartAttack(targeting.target));
        else
            give(StopAttack());
    }

    private bool hasEnemy() const
    {
        return targeting.target && mayAttack(world.unit(own), world.unit(targeting.target));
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
        give(UseSpell(spell, targeting.target));
    }

    /// Aspect is the width of the window for each height, and size both in points.
    void advance(float seconds, float[2] size)
    {
        time += seconds;
        controls.pass(seconds, world.unit(own).body_.medium == Medium.air);
        click(size);
        enum float stepLength = 1.0f / ticksPerSecond;
        left += seconds;
        while (left >= stepLength)
        {
            left -= stepLength;
            foreach (i, ref unit; world.units)
                before[i] = unit.body_.position;
            const move = Command(own, typeof(Command.action)(moveOf(MoveInput(0, controls.take, controls.facing))));
            const events = step(world, move ~ waiting ~ partner.think(world, other, own));
            waiting = null;
            stage.heard(events);
            models.heard(events);
            sounds.heard(events);
            foreach (ref event; events)
                describe(event);
            if (targeting.target && !world.exists(targeting.target))
                targeting.target = UnitId.init;
        }
        observe();
        stage.advance(showings, own, seconds);
        foreach (ref blow; stage.swings)
            sounds.swung(blow);
        foreach (unit; stage.steps)
            if (!hasAura(world, world.unit(unit), AuraKind.stealth))
                sounds.stepped(unit);
        stage.swings = null;
        stage.steps = null;
        foreach (ref result; stage.results)
        {
            sounds.shown(result);
            float_(result);
            say(text(whoIs(result.source), " ", result.spell ? names[result.spell] : "auto attack", ": ", result.outcome.landed
                ? text(result.amount + result.overkill, result.outcome == Outcome.critical ? " critical" : "", result.absorbed ? text(", ", result.absorbed, " absorbed") : "")
                : text(result.outcome)));
        }
        stage.results = null;
        speaker.play(sounds.cues, own, controls.camera.yaw(controls.facing), id => feet(id));
        sounds.cues = null;
        hud.show(models.view(world, own, targeting.target, bar, plates), seconds);
    }

    /// What the player did flies up over whoever got it, and what they took shows on their portrait.
    private void float_(const ref Damaged result)
    {
        const absorbed = result.outcome.landed && result.amount + result.overkill == 0 && result.absorbed > 0;
        const isNumber = result.outcome.landed && !absorbed, critical = isNumber && result.outcome == Outcome.critical;
        const what = isNumber ? text(result.amount + result.overkill) : looks.textOf(result.outcome, absorbed);
        if (result.target == own)
            hud.struck(what, critical);
        else if (result.source == own)
            hud.number(heads[result.target.value - 1], what,
                critical ? NumberKind.critical : isNumber ? NumberKind.damage : NumberKind.word, result.spell.value != 0);
    }

    private void observe()
    {
        showings = null;
        foreach (ref unit; world.units)
            showings ~= showingOf(world, unit, stage.readyOf(unit.id));
        if (mayTurn(world, world.unit(own)))
            showings[0].facing = controls.facing;
        showings[0].steered = controls.steers;
        showings[0].turning = controls.turning;
    }

    private void click(float[2] size)
    {
        float x, y;
        const button = controls.takeClick(x, y);
        if (!button || size[0] <= 0 || size[1] <= 0)
            return;
        const aspect = size[0] / size[1];
        const camera = controls.camera.place(place.collision, feet(own), controls.facing, aspect);
        const found = pick(candidatesOf(world, own), camera.position, camera.towards(x / size[0] * 2 - 1, 1 - y / size[1] * 2, aspect),
            rules.movement.bodyHeight, (from, to) => place.collision.isClear(from, to));
        if (button == MouseButton.left || found)
            select(found);
        if (button == MouseButton.right && found && hasEnemy)
            give(StartAttack(found));
    }

    private Vec3 feet(UnitId id) const @safe
    {
        return lerp(before[id.value - 1], world.unit(id).body_.position, left * ticksPerSecond);
    }

    /// Fills in the camera and adds everybody to what stands there.
    void show(ref Frame frame, const(Instance)[] others, float aspect)
    {
        frame.instances = others;
        frame.marks = marks;
        frame.camera = controls.camera.place(place.collision, feet(own), controls.facing, aspect);
        foreach (i, ref side; sides)
        {
            const id = UnitId(cast(uint) i + 1);
            Mat4[] matrices;
            stage.show(showings[i], id, matrices);
            heads[i] = side.fighter.nameAt(feet(id), stage.hips(id), matrices);
            // WoW fades the body out from two yards on; until the renderer can, it goes at once
            if (id == own && length(frame.camera.position - (feet(own) + Vec3(0, 0, side.fighter.eyes))) < 1.1f)
                continue;
            frame.instances ~= side.fighter.instances(feet(id), stage.hips(id), matrices);
        }
    }

    /// The circle under the target. As in WoW, one's own unit has none.
    private GroundMark[] marks()
    {
        const target = targeting.target;
        if (!target || target == own || !canSee(world, world.unit(own), world.unit(target)))
            return null;
        const side = sides[target.value - 1];
        const colour = hud.colour(world.unit(target).side != world.unit(own).side ? "hostile" : "friendly");
        return [markUnder(place.collision, feet(target), side.fighter.circle, colour, AssetId.of(circle))];
    }

    /// What lies over the picture that show gave. Projection is that of its camera.
    DrawList over(const Mat4 projection)
    {
        return hud.draw(projection, unit => heads[unit - 1]);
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

    private static string whoIs(UnitId id)
    {
        return id == own ? "your" : "the other's";
    }

    private void say(string line)
    {
        last = line;
        tell(line);
    }

    private void ended(UnitId caster, CastEnd how)
    {
        if (caster == own || caster == targeting.target)
            hud.castEnded(caster != own, how);
    }

    private void describe(const ref GameEvent event)
    {
        event.match!(
            (const CastFailed failed) {
                if (failed.caster != own)
                    return;
                hud.error(looks.textOf(failed.reason, rules.spell(failed.spell).power));
                say(text(names[failed.spell], ": ", failed.reason));
            },
            (const CastLaunched done) => ended(done.caster, CastEnd.launched),
            (const CastStopped stopped) => ended(stopped.caster, CastEnd.interrupted),
            (const UnitDied died) => say(died.unit == own ? "you died; R begins again" : "the other one died; R begins again"),
            (const _) {},
        );
    }
}

unittest // a whole fight in Nagrand Arena: tab, an ability, auto attacks, and somebody dies
{
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : soundsOf, speakerOf;
    import engine.audio.mixer : Mixer;
    import engine.apps.studio.tables : looksIn, rulesIn, spellNamesIn;
    import engine.apps.studio.world : solidOf;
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
    const looks = looksIn("../..");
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
    const fighters = [Side(&body_, looks.classes[1].id), Side(&body_, looks.classes[0].id)];
    SpellId[12] bar;
    foreach (ref row; looks.bars)
        if (row.class_ == looks.classes[1].id)
            bar[row.place - 1] = row.spell;
    const Side[2] sides = [fighters[0], fighters[1]];
    auto fight = new Fight(&place, new Rules(rulesIn("../..")), sides, bar, spellNamesIn("../.."), Vec3(4055, 2921, 14),
        () => new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks), hudOf(looks, "../.."), looks.marks[0].picture,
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
    assert(!fight.world.unit(Fight.other).alive && fight.world.unit(Fight.own).alive);
    press(Key.r);
    assert(fight.world.unit(Fight.other).alive && !fight.targeting.target);
}
