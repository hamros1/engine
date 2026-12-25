/// Applies the events, poses and positions of a fight to the scene, sounds and HUD.
module engine.client.view.presentation;

import engine.client.builder : Builder;
import engine.client.predict.jumps : Flight;
import engine.client.targeting : Candidate, candidatesOf, PickFrame;
import engine.client.tooltips : Tooltips;
import engine.client.hud : Hud;
import engine.client.input.controls : Controls;
import engine.client.looks : Looks;
import engine.client.models : Models;
import engine.client.banner : Mood;
import engine.client.sounds : Cue, SoundEvent, SoundingBody, Sounds, SoundTables;
import engine.client.speaker : Speaker;
import engine.client.view.airjumps : AirJumps, floorUnder;
import engine.client.view.attachments : pointsOf;
import engine.client.view.bentpose : Bend;
import engine.client.view.carrying : carriedBy;
import engine.client.view.bearing : bear;
import engine.client.view.clothing : clothed, Worn;
import engine.client.view.finishstage : wornBy;
import engine.client.view.bodies : Bodies, changeOf;
import engine.client.view.crowd : oneAtATime;
import engine.client.view.duelflags : DuelFlags;
import engine.client.view.effects : drawEffects;
import engine.client.view.inrealm : ringsInRealms;
import engine.client.view.placelight : placeLight;
import engine.client.view.visuals : Visuals, VisualTables;
import engine.client.view.animator : Showing;
import engine.client.view.fighter : Fighter, Side;
import engine.client.view.heldplace : marksOf;
import engine.client.view.leap : carry;
import engine.client.view.impact : Drama;
import engine.client.view.missile : leechedOf;
import engine.client.view.moves : Moves;
import engine.client.view.onlookers : standAside;
import engine.client.view.reaction : react;
import engine.client.view.showing : showingOf;
import engine.client.view.presses : Presses;
import engine.client.view.spoken : flyUp;
import engine.client.view.stage : Stage;
import engine.client.view.things : Things;
import engine.client.view.travel : Travel;
import engine.client.view.zones : GroundZones;
import engine.core.math : length, Mat4, Vec3;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, SpellFlag, SpellId, Stat;
import engine.game.events;
import engine.game.mapdata : MapMarkerDef;
import engine.game.space : canSee, mayTurn;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.effects : Triangles;
import engine.scene.flat : DrawList;
import engine.scene.frame : AssetId, Frame, Instance;
import std.algorithm : max;
import std.sumtype : match;

final class Presentation
{
    package UnitId own;
    package const(Side)[] sides;
    Things things;                /// that one can use
    private Vec3[] positions;
    private Candidate[] candidates;
    PickFrame displayed;
    typeof(PickFrame.shows) shows;      /// from whoever draws the things thin
    const Looks looks;
    Hud hud;
    private Vec3[] heads;         /// where each unit's name belongs, as of the last picture
    private const string circle;    /// the picture under the target
    private const SoundTables soundTables;
    Speaker speaker;
    Models models;
    Tooltips tooltips;
    Builder builder;                /// where one is in a world that somebody builds
    private Sounds sounds;
    package World world;
    package Stage stage;
    package VisualTables tables;
    private float shakeScale;
    Visuals visuals;
    GroundZones ground;
    Triangles corners;              /// of the effects of the last picture
    private Instance[] kept;        /// where it had what it showed
    private size_t many;            /// and how much that was
    void delegate(ref Triangles, const ref Frame) begins;   /// puts what the place itself has under them
    DuelFlags duels;
    const(MapMarkerDef)[] delegate() markers;       /// the named places of the map where they are
    private Bodies sizes;
    private AirJumps airJumps;
    private Presses presses;
    Worn[] wears;                   /// what each unit wears and brings, by its place. See wornBy
    package Showing[] showings;
    Flight flight;
    private Flight previousFlight;

    this(Stage stage, const Looks looks, Hud hud, string circle, const SoundTables soundTables, Speaker speaker,
        VisualTables tables = VisualTables.init, float shakeScale = 1)
    {
        this.stage = stage;
        this.tables = tables;
        this.shakeScale = shakeScale;
        hud.unquiet = shakeScale;
        this.looks = looks;
        this.hud = hud;
        this.circle = circle;
        this.soundTables = soundTables;
        this.speaker = speaker;
    }

    /// Where the marker with this name stands. False: this place has none.
    bool placeCalled(string name, out Vec3 at) const
    {
        foreach (ref row; markers ? markers() : null)
            if (row.name == name)
            {
                at = row.position;
                return true;
            }
        return false;
    }

    private SoundingBody[] bodies(UnitId own, const(Side)[] sides)
    {
        this.own = own;
        this.sides = sides;
        heads = new Vec3[sides.length];
        positions.length = sides.length;
        SoundingBody[] bodies;
        foreach (ref side; sides)
            bodies ~= side.fighter.sounding;
        return bodies;
    }

    void begin(World world, UnitId own, const(Side)[] sides)
    {
        this.world = world;
        displayed = PickFrame.init;
        previousFlight = flight = null;
        const sounding = bodies(own, sides);
        sizes.forget();
        stage = stage.newStage();
        const before = visuals ? visuals.drama : Drama.init;
        visuals = new Visuals(tables, stage, own, sides.length, world);
        visuals.drama = before.renewed;
        ground = new GroundZones;
        airJumps = AirJumps.init;
        presses = Presses.init;
        foreach (i, ref unit; world.units)
            stage.add(sides[i].fighter.look, unit.body_.facing);
        models = new Models(looks, hud.colourNames, tooltips, world);
        sounds = new Sounds(world.rules, soundTables, sounding, own);
    }

    void arrange(UnitId own, const(Side)[] sides, const Moves moves)
    {
        const sounding = bodies(own, sides);
        sizes.forget();
        displayed.renumber(moves);
        stage.arrange(moves, id => sides[id.value - 1].fighter.look, id => world.unit(id).body_.facing);
        visuals.arrange(own, moves);
        airJumps.arrange(moves);
        presses.arrange(moves);
        models.arrange(moves);
        sounds.arrange(moves, sounding, own);
        speaker.arrange(moves);
        hud.renumber(unit => moves.now(UnitId(unit)).value);
    }

    void selected(UnitId target, bool enemy)
    {
        hud.targetChanged();
        sounds.selected(target.value != 0, enemy);
    }

    void focused()
    {
        hud.focusChanged();
    }

    bool press(SpellId spell, UnitId target, uint request)
    {
        sounds.press(own, spell);
        if (request)
            visuals.leap(world, own, spell, target, feet(own), request);
        if (request && isBeside(own, spell))
            return true;
        return request && visuals.press(own, spell, request);
    }

    /// Does this unit go on winding up another spell meanwhile? Then only the legs show it, and the hands keep their work.
    private bool isBeside(UnitId id, SpellId spell) const
    {
        const aimed = visuals.aims[id.value - 1].spell;
        return world.rules.spell(spell).flags.has(SpellFlag.keepsCast) && (aimed && aimed != spell || world.unit(id).isCasting);
    }

    private bool isBeside(const ref GameEvent event) const
    {
        return event.match!((const CastLaunched done) => isBeside(done.caster, done.spell), (const _) => false);
    }

    /// Across the whole screen, with its sound.
    void say(string words, Mood mood, string why = null, bool raised = false)
    {
        hud.banner.say(words, mood, why, raised);
        final switch (mood)
        {
            case Mood.count: return sounds.said(SoundEvent.count);
            case Mood.fight: return sounds.said(SoundEvent.fight);
            case Mood.won: return sounds.said(SoundEvent.win);
            case Mood.lost, Mood.draw: return sounds.said(SoundEvent.lose);
            case Mood.order, Mood.broken: return;       // the spell has its own
        }
    }

    void struck() { sounds.said(SoundEvent.forge); }    /// on the anvil

    void refused(uint request)
    {
        visuals.refused(own, request);
    }

    void followCast(SpellId stopped, SpellId spell)
    {
        if (stopped)
        {
            visuals.stop(own);
            stage.heard([GameEvent(CastStopped(own, stopped))]);
            sounds.ended(own);
        }
        if (spell)
        {
            const start = GameEvent(CastStarted(own, spell));
            visuals.begin(CastStarted(own, spell));
            stage.heard([start]);
            sounds.heard([start], true);
        }
    }

    void heard(const GameEvent[] events)
    {
        // Preserve the step's event order and give each listener its whole batch.
        const(GameEvent)[] motions, audible;
        foreach (ref event; events)
        {
            bool timed;
            if (deferContact(event, timed))
                continue;
            if (!timed && !isBeside(event))
                motions ~= event;
            audible ~= event;
        }
        stage.heard(motions);
        models.heard(events);
        sounds.heard(audible);
    }

    /// Something flies from whoever was hit to whom a leech heals for it. The rules heal at once after the blow, so of the step's events the last one
    /// before this heal is the one.
    package(engine.client) void leeched(const ref GameEvent heal, const Healed help)
    {
        const kit = tables.find(help.spell).leech;
        UnitId from;
        if (kit)
            foreach (ref event; world.events)
            {
                if (&event is &heal)
                {
                    if (from)
                        visuals.missiles ~= leechedOf(visuals.of(kit), help.spell, from, help.target, visuals.points);
                    return;
                }
                event.match!((const Damaged blow) { if (blow.source == help.target && !blow.periodic) from = blow.target; }, (const _) {});
            }
    }

    void heard(const ref GameEvent event, bool predicted, uint request = 0)
    {
        models.heard([event]);
        bool timed;
        // Aura removal reasons are for the persistent shapes only.
        if (event.match!((const AuraRemoved e) { visuals.states.removed(e); return true; }, (const _) => false))
            return;
        if (deferContact(event, timed, predicted, request))
            return;
        if (!predicted && !timed && !isBeside(event))
            stage.heard([event]);
        sounds.heard([event], true);
    }

    private bool deferContact(const ref GameEvent event, out bool timed, bool predicted = false, uint request = 0)
    {
        bool waiting;
        event.match!(
            (const CastStarted e) => visuals.begin(e),
            (const CastStopped e) {
                visuals.states.stopped(e);
                visuals.stop(e.caster);
            },
            (const CastLaunched e) {
                if (!predicted)
                    visuals.leap(world, e.caster, e.spell, e.target, feet(e.caster));
                presses.launched(e.caster, e.spell);        // also when its motion was shown before
                timed = visuals.launch(e, predicted, world, request);
                ground.launched(visuals, e, world);
            },
            (const SpellTriggered e) => visuals.triggered(e, world),
            (const SpellLanded e) { waiting = visuals.defer(e); },
            (const Damaged e) => visuals.tick(e),
            (const AuraRemoved e) => visuals.states.removed(e),
            (const UnitDied e) => visuals.stop(e.unit),
            (const _) {},
        );
        return waiting;
    }

    void failed(const ref GameEvent event)
    {
        sounds.heard([event]);
    }

    ref Travel travel(UnitId id) { return stage.travel(id); }

    /// Supply the positions used for this frame, including any interpolation.
    void feet(UnitId id, Vec3 position)
    {
        positions[id.value - 1] = position;
    }

    package Vec3 feet(UnitId id) const @safe
    {
        return positions[id.value - 1];
    }

    /// Of the player's own body.
    package(engine.client) Vec3 eyes() const { return feet(own) + Vec3(0, 0, sides[own.value - 1].fighter.eyes); }

    /// Where the body is drawn, which a leap lifts over the place that counts.
    private Vec3 drawn(UnitId id) const @safe
    {
        return feet(id) + Vec3(0, 0, visuals.leaps[id.value - 1].lift + visuals.states.hover(id));
    }

    Damaged[] advance(float seconds)
    {
        sizes.advance(world, sides, seconds);
        foreach (id; airJumps.begun(world, own))
        {
            const look = tables.look(world.unit(id).class_);
            showings[id.value - 1].takesOff = true;
            visuals.airJump(id, look.airJumpKit, floorUnder(world.map, feet(id)));
            sounds.jumped(id, look.airJumpSound);
        }
        bear(stage, world, sides, tables.bearings);
        carry(visuals.leaps, stage, world, positions, showings, seconds);
        visuals.advance(world, showings, seconds);
        ground.advance(world, seconds, visuals.crowd ? own : UnitId.init);
        foreach (i, ref showing; showings) showing.still = visuals.states.holdsStill(UnitId(cast(uint) i + 1));
        duels.advance(seconds);
        stage.advance(showings, own, seconds);
        foreach (hit; visuals.released(world, seconds))
        {
            const event = GameEvent(hit);
            stage.heard([event]);
            sounds.heard([event]);
        }
        // A hit released by this frame's marker must show in this frame's pose.
        stage.flinches(showings);
        foreach (ref blow; stage.swings)
            sounds.swung(blow);
        foreach (unit; stage.steps)
            if (!hasAura(world, world.unit(unit), AuraKind.stealth))
                sounds.stepped(unit, stage.carriage(unit).bearing.step);
        stage.swings = null;
        stage.steps = null;
        foreach (ref result; stage.results)
            sounds.shown(result);
        foreach (ref result; presses.shown(stage.results))
            flyUp(this, result);
        react(stage, world, positions, showings, visuals.drama, own);
        auto results = stage.results;
        stage.results = null;
        return results;
    }

    const(Cue)[] cues() const { return sounds.cues; }

    void play(const ref Controls controls)
    {
        hud.pointerPosition = controls.pointerPosition;
        speaker.play(sounds.cues, own, controls.camera.yaw(controls.facing), id => feet(id));
        sounds.cues = null;
    }

    void observe(const ref Controls controls, float facing)
    {
        showings = null;
        foreach (i, ref unit; world.units)
            showings ~= showingOf(world, unit, stage.readyOf(unit.id), sides[i].look ? sides[i].stance : tables.look(unit.class_).stance);
        foreach (i, ref showing; showings)      // a larger body takes longer steps
            showing.velocity = showing.velocity / sizes.size(i, sides);
        if (mayTurn(world, world.unit(own)))
            showings[own.value - 1].facing = facing;
        showings[own.value - 1].follow(flight, previousFlight);
        showings[own.value - 1].steered = controls.steers;
        showings[own.value - 1].turning = controls.turning;
    }

    /// Where the name belongs. Asked of the body itself, since a hit can show somebody who was in no picture yet.
    Vec3 headOf(UnitId id)
    {
        Mat4[] matrices;
        stage.show(showings[id.value - 1], id, matrices);
        return sides[id.value - 1].fighter.nameAt(drawn(id), stage.hips(id), matrices, sizes.size(id.value - 1, sides));
    }

    /// For the tests: what its body does, in milliseconds, and how effort and blows bend it.
    float[2] motionOf(UnitId id) const { return [stage.intoAction(id), stage.intoBase(id)]; }
    Bend bendOf(UnitId id) const { return stage.bend(id); }
    bool armed(UnitId id) const { return bodyOf(id).isArmed || visuals.states.changesArms(id); }       // its hands are weapons

    ref const(Fighter) bodyOf(UnitId id) const { return *sides[id.value - 1].fighter; }

    /// Fills in the camera and adds everybody to what stands there.
    void show(ref Frame frame, ref Controls controls, UnitId target, float aspect, float[2] size = [0, 0])
    {
        frame.marks = marksOf(world, own, target, AssetId.of(circle), [hud.colour("friendly"), hud.colour("hostile")], id => feet(id),
            id => sides[id.value - 1].fighter.circle * sizes.size(id.value - 1, sides));
        frame.camera = controls.camera.place(world.map, feet(own), controls.facing, aspect);
        visuals.shake.apply(frame.camera, shakeScale);
        visuals.drama.apply(frame.camera, eyes, shakeScale);
        const builds = builder && builder.isOpen;
        frame.camera = builds ? builder.camera : frame.camera;
        const away = length(frame.camera.position - eyes);
        frame.follows = builds ? 0 : away;              // the fog begins behind the body, or before whoever builds
        visuals.drama.show(frame, shakeScale, tables.style(visuals.drama.cutStyle));
        frame.sky.eclipse = ground.eclipse.dark;
        frame.realms = visuals.states.realms.shown(tables.styles);
        if (visuals.crowd)
            oneAtATime(frame, visuals.states.realms, world.unit(own).alive);
        frame.marks ~= ringsInRealms(world, own, target, frame.realms, AssetId.of(circle), id => feet(id), id => sides[id.value - 1].fighter.circle * sizes.size(id.value - 1, sides));
        candidates.length = max(candidates.length, sides.length);
        auto visible = candidatesOf(world, own, candidates);
        foreach (ref one; visible)
            one.feet = feet(one.id);
        displayed = PickFrame(frame.camera, size, aspect, visible, shows);
        // What stands there and who stands in it, in the memory of the last picture.
        kept.length = 0;
        kept.assumeSafeAppend;
        kept.reserve(max(many, frame.instances.length));
        kept.length = frame.instances.length;
        kept[] = frame.instances[];
        frame.instances = kept;
        foreach (i, ref side; sides)
        {
            const id = UnitId(cast(uint) i + 1);
            Mat4[] matrices;
            stage.show(showings[i], id, matrices);
            const size_ = sizes.size(i, sides);
            heads[i] = side.fighter.nameAt(drawn(id), stage.hips(id), matrices, size_);
            const f = side.fighter;
            const place = f.placeAt(drawn(id), stage.hips(id), size_);
            visuals.points[i] = pointsOf(f.bones, f.attachments, f.handPoints[0], f.handPoints[1], f.bladeBone, f.bladeTip, place, matrices);
            auto points = &visuals.points[i];
            points.plates = f.fit.plates;
            points.pose = matrices;
            points.place = place;
            points.unseen = !canSee(world, world.unit(own), world.unit(id));
            f.fit.legsAt(f.bones, matrices, place, points.knees, points.ankles, points.lifted);
            // WoW fades the body out from two yards on; until the renderer can, it goes at once
            const hidden = points.unseen || id == own && away < 1.1f;
            auto body_ = clothed(f.instances(drawn(id), stage.hips(id), matrices, visuals.states.changesArms(id), size_, changeOf(sides[i], world.units[i])), *f, wornBy(this, id));
            const veiled = hasAura(world, world.unit(id), AuraKind.stealth);
            foreach (ref part; body_)
                part.veiled = veiled, part.person = true;
            body_ ~= carriedBy(veiled, looks.errands.shapes, wornBy(this, id).looks, f.bones, *points, showings[i].facing, size_);
            if (world.mode && world.units[i].apart)
                standAside(body_, world, frame.camera.position, drawn(id), who => feet(who));
            foreach (ref part; body_)
                part.white = frame.black;
            points.drawn = body_;           // what it leaves behind may be seen when it is not
            if (!hidden)
                frame.instances ~= body_;
        }
        frame.instances ~= things.draw(hud.clock, frame.camera.position);
        frame.sky.lamps = things.light(frame.sky.lamps);
        corners.clear();
        if (begins)
            begins(corners, frame);
        ground.draw(corners, world, own, tables, visuals, frame.camera, hud.colour("zoneOwn"), hud.colour("zoneEnemy"), &frame.instances);
        placeLight(corners, world, world.unit(own).side, frame.camera, hud.colour("friendly"), hud.colour("hostile"));
        duels.draw(corners, frame.camera, world, feet(own));
        drawEffects(corners, visuals, frame.camera, &frame.instances);
        frame.effects = corners.all;
        many = frame.instances.length;
        if (builder)
            builder.show(frame);
    }

    /// What lies over the picture that show gave. Projection is that of its camera.
    DrawList over(const Mat4 projection)
    {
        const above = (uint unit) => Things.has(unit) ? things.over(unit) : heads[unit - 1];
        return builder && builder.isOpen ? hud.drawBuilding(projection, above, builder.draw()) : hud.draw(projection, above, models);
    }
}
