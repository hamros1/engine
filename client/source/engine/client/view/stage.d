/// Shows a fight: each event moves the units that it is about, at the moment at which WoW would.
module engine.client.view.stage;

public import engine.client.view.motiontables;
import engine.assets.animation : Bone;
import engine.client.camera : shortWay;
import engine.client.view.animator : Animator, Showing;
public import engine.client.view.bodystrain : BodyStrainDef;
import engine.client.view.bentpose : Bend;
import engine.client.view.bodystrain : Blows, BodyStrain, Effort, Strains;
import engine.client.view.motions : Motion, MotionSet;
import engine.client.view.moves : kept, moved, Moves;
import engine.client.view.travel : Travel;
import engine.core.math : Mat4, Vec3;
import engine.game.defs : Hand, SpellDef, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import std.math : exp2;
import std.sumtype : match;

/// Identity survives queuing and belongs to one actor. Only a local prediction has a request.
package struct Strike
{
    SpellId spell;
    uint number, request;
    bool playing, past, confirmed;
    SpellLanded hit;
    UnitId target;
    string release;
    double remaining = Stage.longest;
}

final class Stage
{
    /// If the strike never gets to its marker, because something cut it off, the result shows anyway. The time is ours.
    package enum float longest = 1;

    private struct Wound { UnitId target; Motion motion; }

    private struct Actor
    {
        Animator animator;
        BodyStrain strain;
        uint[Hand.max + 1] weapons;
        float facing = 0;
        bool aiming;
        Strike[] abilities;
        uint automatic;
        bool waits;                 /// for the marker, to show the blow
        Damaged blow;
        float waited = 0;
    }

    private const(WeaponMotionDef)[] weaponMotions;
    private const(SpellMotionDef)[] spellMotions;
    private const Strains strains;
    Blows blows;                    /// by spells, until the picture gets to their contact
    private Actor[] actors;         /// by the number of the unit, from 1
    private Wound[] wounds;         /// by spells, shown with the next advance
    Damaged[] results;              /// to be shown now as numbers and words. Whoever shows them empties it
    Damaged[] swings;               /// auto attacks whose weapon goes through the air now. Emptied likewise
    UnitId[] steps;                 /// whose foot came down, likewise

    this(const WeaponMotionDef[] weaponMotions, const SpellMotionDef[] spellMotions, const BodyStrainDef[] strains = null)
    {
        this.strains = Strains(strains);
        this.weaponMotions = weaponMotions;
        this.spellMotions = spellMotions;
    }

    /// Fresh intervals for this actor before the next advance.
    ref Travel travel(UnitId id) { return actors[id.value - 1].animator.travel; }

    Stage newStage() const { return new Stage(weaponMotions, spellMotions, strains.rows); }

    /// In the order of the units' numbers.
    void add(const Look look, float facing)
    {
        Actor actor = {weapons: look.weapons, facing: facing};
        actor.animator = Animator(look.bones, look.motions, facing, actors.length + 1);
        actor.animator.hold(look.holds[Hand.main], look.holds[Hand.off]);
        actors ~= actor;
    }

    /// Somebody came or left. Whoever stays goes on with what they do. LookOf and facingOf are asked about newcomers only, by the new number.
    void arrange(const Moves moves, scope Look delegate(UnitId) lookOf, scope float delegate(UnitId) facingOf)
    {
        foreach (i, ref one; actors)
            if (one.waits && !moves.now(UnitId(cast(uint) i + 1)))
                results ~= one.blow;            // its marker never comes
        auto old = actors;
        actors = null;
        foreach (i, before; moves.before)
        {
            const id = UnitId(cast(uint) i + 1);
            if (!before)
            {
                add(lookOf(id), facingOf(id));
                continue;
            }
            actors ~= old[before.value - 1];
            auto one = &actors[$ - 1];
            one.waits = one.waits && moved(one.blow, moves);
        }
        results = kept(results, moves);
        swings = kept(swings, moves);
        blows.arrange(moves);
        Wound[] wounded;
        foreach (wound; wounds)
            if (const target = moves.now(wound.target))
                wounded ~= Wound(target, wound.motion);
        wounds = wounded;
        UnitId[] stepped;
        foreach (unit; steps)
            if (const now = moves.now(unit))
                stepped ~= now;
        steps = stepped;
    }

    /// Milliseconds into the strike or cast that it shows, or -1.
    float intoAction(UnitId id) const { return actors[id.value - 1].animator.intoAction; }
    float intoBase(UnitId id) const { return actors[id.value - 1].animator.intoBase; }

    package ref Strike[] abilities(UnitId id) { return actor(id).abilities; }

    /// The stance while it attacks: by the main hand, or by the other when that has no weapon.
    Motion readyOf(UnitId id) const
    {
        const weapons = actors[id.value - 1].weapons;
        return motionsOf(weapons[Hand.main] != noWeapon ? weapons[Hand.main] : weapons[Hand.off]).ready;
    }

    package ref Animator animation(UnitId id) { return actor(id).animator; }

    /// Every frame in which it winds up this spell.
    package void tense(UnitId id, SpellId spell, float progress) { actor(id).strain.tense(strains.find(spell, Effort.windUp), progress); }

    /// A blow that took so many percent of all health, and which way it went.
    package const(BodyStrainDef)* struck(const Damaged blow, float share, Vec3 way)
    { return actor(blow.target).strain.struck(strains.reaction(blow, share), way); }

    package void timed(UnitId id, SpellId spell, uint swingMs, uint holdMs, uint request = 0)
    {
        auto one = &actor(id);
        if (one.waits)
            results ~= one.blow;
        one.waits = one.aiming = false;
        one.animator.actTimed(motionsOf(spell).launch, swingMs, holdMs, request, strains.snap(spell));
        one.strain.strikes(strains.find(spell, Effort.strike), one.animator.strikes[0]);
    }

    void predictInstant(UnitId id, SpellId spell, uint request) { instant(id, spell, request); }

    package uint instant(UnitId id, SpellId spell, uint request)
    {
        const motion = motionsOf(spell).launch;
        if (motion == Motion.idle)
            return 0;
        const number = actor(id).animator.act(motion, request, strains.snap(spell), true);
        actor(id).strain.strikes(strains.find(spell, Effort.strike), number);
        return number;
    }

    void refused(UnitId id, uint request) { actor(id).animator.refused(request); }

    void heard(const GameEvent[] events)
    {
        foreach (ref event; events)
            event.match!(
                (const Damaged blow) => hear(blow),
                (const SpellLanded landed) => hear(landed),
                (const CastStarted cast_) {
                    const row = motionsOf(cast_.spell);
                    if (row.aim == Motion.idle)
                        return;
                    auto one = &actor(cast_.caster);
                    if (row.aimMarker == AimMarker.swing)
                    {
                        if (one.waits)
                            results ~= one.blow;
                        one.waits = false;
                        one.animator.aimAtMarker(row.aim, cast_.request);
                    }
                    else
                        one.animator.act(row.aim);
                    one.aiming = true;
                },
                (const CastStopped cast_) => lower(cast_.caster),
                (const CastLaunched cast_) {
                    lower(cast_.caster);
                    instant(cast_.caster, cast_.spell, 0);
                },
                (const _) {},
            );
    }

    /// One state for each unit. Own is the unit that the player turns, which needs no smoothing.
    void advance(Showing[] units, UnitId own, float seconds)
    in (units.length == actors.length)
    {
        foreach (i, ref one; actors)
        {
            // WoW halves what is left in every frame; this is the same at 60 a second, and does not depend on the frame rate
            const left = shortWay(units[i].facing - one.facing);
            one.facing = i + 1 == own.value || left < 0.01f && left > -0.01f ? units[i].facing
                : shortWay(one.facing + left * (1 - exp2(-60 * seconds)));
            units[i].facing = one.facing;
        }
        flinches(units);
        foreach (i, ref one; actors)
        {
            const playing = one.animator.strikes[0];
            const still = one.animator.paused;          // a blow stops both for a moment, and then they give way
            one.animator.advance(units[i], seconds);
            one.strain.advance(units[i], one.animator.strikes, still ? 0 : seconds);
            foreach (_; 0 .. one.animator.steps)
                steps ~= UnitId(cast(uint) i + 1);
            // Only marker-driven kits reserve their own markers. Other attacks share the original timing.
            import std.algorithm : any;
            const reserved = one.abilities.any!(s => s.number == playing && playing != one.automatic);
            foreach (marker; one.animator.reached)
            {
                if (!one.waits || reserved) break;
                if (marker.name == "react")
                    react(one, units);
                else if (marker.name == "swing")
                    swings ~= one.blow;
                else if (marker.name == "hit")
                    strike(one, units);
            }
            one.waited += seconds;
            if (one.waits && one.waited > longest)
                strike(one, units);
        }
    }

    package void flinches(const Showing[] units)
    {
        foreach (wound; wounds)
            if (wound.motion != Motion.idle)
                actor(wound.target).animator.flinch(wound.motion, units[wound.target.value - 1]);
        wounds = null;
    }

    Bend bend(UnitId id) const { return actors[id.value - 1].strain.bend(hips(id)); }

    float hips(UnitId id) const { return actors[id.value - 1].animator.hips; }

    /// The matrix of each bone. The unit must be as advance left it.
    void show(const Showing unit, UnitId id, ref Mat4[] matrices)
    {
        actor(id).animator.show(unit, matrices, bend(id));
    }

    private ref Actor actor(UnitId id) { return actors[id.value - 1]; }

    private void hear(const Damaged blow)
    {
        if (blow.source && blow.spell && !blow.periodic)
            blows.hear(blow);
        if (blow.source && !blow.spell && actor(blow.source).animator.timed)
            swings ~= blow;
        if (!blow.source || blow.spell || blow.periodic || actor(blow.source).animator.timed)
        {
            results ~= blow;
            return;
        }
        auto one = &actor(blow.source);
        if (one.waits)
            results ~= one.blow;
        one.blow = blow;
        one.waits = true;
        one.waited = 0;
        const motions = motionsOf(one.weapons[blow.hand]);
        one.automatic = one.animator.act(blow.hand == Hand.main ? motions.main : motions.off);
    }

    private void hear(const SpellLanded landed)
    {
        if (landed.outcome.landed)
        {
            blows.hear(landed);
            wounds ~= Wound(landed.target, motionsOf(landed.spell).flinch);
            return;
        }
        Damaged nothing = {source: landed.caster, target: landed.target, spell: landed.spell, outcome: landed.outcome};
        results ~= nothing;
        avoid(landed.target, landed.outcome);
    }

    private void avoid(UnitId id, Outcome outcome)
    {
        if (outcome == Outcome.dodge)
            actor(id).animator.act(Motion.dodge);
        else if (outcome == Outcome.parry)
            actor(id).animator.act(motionsOf(actor(id).weapons[Hand.main]).parry);
    }

    private void react(const ref Actor one, const Showing[] units)
    {
        if (one.waits && units[one.blow.target.value - 1].alive)
            avoid(one.blow.target, one.blow.outcome);
    }

    private void strike(ref Actor one, const Showing[] units)
    {
        if (!one.waits)
            return;
        one.waits = false;
        results ~= one.blow;
        if (one.blow.outcome == Outcome.miss || one.blow.outcome == Outcome.dodge)
            one.animator.swingThrough();
        if (!one.blow.outcome.landed)
            return;
        const victim = units[one.blow.target.value - 1];
        actor(one.blow.target).animator.flinch(one.blow.outcome == Outcome.critical ? Motion.flinchCritical
            : victim.atEase != Motion.idle ? Motion.flinchFighting : Motion.flinch, victim);
    }

    private void lower(UnitId id)
    {
        if (actor(id).aiming)
            actor(id).animator.stopAction();
        actor(id).aiming = false;
    }

    private WeaponMotionDef motionsOf(uint kind) const
    {
        foreach (ref row; weaponMotions)
            if (row.kind == kind)
                return row;
        throw new Exception("no row in weapon_motions for this kind of weapon");
    }

    package SpellMotionDef motionsOf(SpellId spell) const
    {
        foreach (ref row; spellMotions)
            if (row.spell == spell)
                return row;
        return SpellMotionDef.init;
    }
}

version (unittest)
{
    import engine.client.view.animatortest : sampleBones, sampleSet;

    private enum first = UnitId(1), second = UnitId(2);

    /// Both have the weapon with number 7. Strikes react at 100 and hit at 400 ms.
    private Stage twoFighters()
    {
        auto set = sampleSet;
        const weapons = [
            WeaponMotionDef(1, 7, Motion.strikeOneHand, Motion.strikeOffHand, Motion.readyOneHand, Motion.parryOneHand),
            WeaponMotionDef(2, noWeapon, Motion.strikeEmpty, Motion.strikeOffHand, Motion.readyEmpty, Motion.parryEmpty),
        ];
        auto stage = new Stage(weapons, [SpellMotionDef(1, SpellId(5), Motion.aimAtOne, Motion.launchAtOne, Motion.flinchFighting)]);
        foreach (_; 0 .. 2)
        {
            Look look = {bones: sampleBones, motions: set, weapons: [7, noWeapon]};
            stage.add(look, 0);
        }
        return stage;
    }

    private size_t shownAfter(Stage stage, uint frames, bool alive = true)
    {
        foreach (i; 0 .. frames)
        {
            Showing[2] units;
            units[1].alive = alive;
            stage.advance(units, first, 1.0f / 60);
        }
        return stage.results.length;
    }

    private GameEvent blow(Outcome outcome, int amount = 0)
    {
        Damaged damaged = {source: first, target: second, outcome: outcome, amount: amount};
        return GameEvent(damaged);
    }
}

unittest // the second unit becomes the first and goes on with its strike, and what was meant for whoever left is dropped
{
    auto stage = twoFighters;
    Damaged back = {source: second, target: first, amount: 7};
    stage.heard([GameEvent(back)]);
    shownAfter(stage, 6);
    assert(stage.intoAction(second) > 99 && stage.intoAction(second) < 101);
    Look look(UnitId) => Look(sampleBones, sampleSet, [7, noWeapon]);
    stage.arrange(Moves([second]), &look, id => 0.0f);
    assert(stage.intoAction(first) > 99 && stage.intoAction(first) < 101 && !stage.results.length);
    Showing[1] alone;
    foreach (_; 0 .. 60)
        stage.advance(alone, first, 1.0f / 60);
    assert(!stage.results.length);

    // the striker leaves before the blade arrives: the blow still shows, from nobody
    stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    shownAfter(stage, 6);
    stage.arrange(Moves([second, UnitId.init]), &look, id => 1.5f);
    assert(stage.results.length == 1 && !stage.results[0].source && stage.results[0].target == first && stage.results[0].amount == 10);
    assert(stage.intoAction(second) == -1);
}

unittest // an auto attack shows at its marker, a spell at once, and the next blow pushes the last one out
{
    auto stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    assert(shownAfter(stage, 23) == 0 && shownAfter(stage, 2) == 1);        // 383 and 417 ms
    assert(shownAfter(stage, 60) == 1);
    Damaged spell = {source: first, target: second, spell: SpellId(5), amount: 20};
    stage.heard([GameEvent(spell)]);
    assert(stage.results.length == 2);
    stage.heard([blow(Outcome.hit, 30)]);
    stage.heard([blow(Outcome.hit, 40)]);
    assert(stage.results.length == 3 && stage.results[2].amount == 30);
    assert(shownAfter(stage, 60) == 4 && stage.results[3].amount == 40);
}

unittest // a strike that is cut off still shows its result, once
{
    auto stage = twoFighters;
    stage.heard([blow(Outcome.hit, 10)]);
    Showing[2] units;
    units[0].alive = false;
    foreach (i; 0 .. 120)
        stage.advance(units, first, 1.0f / 60);
    assert(stage.results.length == 1);
}

unittest // the other one parries at the marker, and the dead do not
{
    auto stage = twoFighters;
    stage.heard([blow(Outcome.parry)]);
    shownAfter(stage, 5);
    const before = stage.actors[1].animator;
    assert(!before.shows(Motion.parryOneHand));
    shownAfter(stage, 2);
    assert(stage.actors[1].animator.shows(Motion.parryOneHand));
    auto other = twoFighters;
    other.heard([blow(Outcome.parry)]);
    shownAfter(other, 10, false);
    assert(!other.actors[1].animator.shows(Motion.parryOneHand));
}

unittest // a cast: aiming until it is launched or stopped
{
    auto stage = twoFighters;
    stage.heard([GameEvent(CastStarted(first, SpellId(5), second, 2000))]);
    shownAfter(stage, 10);
    assert(stage.actors[0].animator.shows(Motion.aimAtOne));
    stage.heard([GameEvent(CastStopped(first, SpellId(5), first))]);
    shownAfter(stage, 1);
    assert(!stage.actors[0].animator.shows(Motion.aimAtOne));
    stage.heard([GameEvent(CastLaunched(first, SpellId(5), second))]);
    shownAfter(stage, 1);
    assert(stage.actors[0].animator.shows(Motion.launchAtOne));
}

unittest // others turn half of what is left in a sixtieth of a second, at any frame rate. One's own unit turns at once
{
    import std.math : abs;

    foreach (rate; [30, 60, 120])
    {
        auto stage = twoFighters;
        foreach (i; 0 .. rate / 30)
        {
            Showing[2] units;
            units[0].facing = units[1].facing = 1;
            stage.advance(units, first, 1.0f / rate);
            assert(units[0].facing == 1);
        }
        assert(abs(stage.actors[1].facing - 0.75) < 1e-4);
    }
}

unittest // A step between two visibility changes belongs only to the survivor.
{
    import engine.game.unit : Body;
    import engine.core.math : Vec3;
    auto stage = twoFighters;
    Look look(UnitId) => Look(sampleBones, sampleSet, [7, noWeapon]);
    Body a, b;
    b.position = Vec3(7.0f / 60, 0, 0);
    stage.travel(second).grounded(a, b);
    stage.arrange(Moves([second, UnitId.init]), &look, id => 0.0f);
    shownAfter(stage, 1);
    assert(stage.actors[0].animator.baseMotion == Motion.run);
    assert(stage.actors[1].animator.baseMotion == Motion.idle);
    stage.arrange(Moves([UnitId.init, first]), &look, id => 0.0f);
    shownAfter(stage, 1);
    assert(stage.actors[1].animator.baseMotion == Motion.run);
    assert(stage.actors[1].animator.intoBase > 16 && stage.actors[1].animator.intoBase < 17);
}
