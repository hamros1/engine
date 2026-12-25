/// Timing of the real ability rows and the same poses, cues and vertices that Studio uses.
module engine.apps.studio.test.abilities;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.online : ofSpells, Pair;
import engine.apps.studio.test.rows : castSteps, drawnAtRest, growthsLeft, heldSteps, lastingSteps;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.input.controls : Controls;
import engine.client.sounds : SoundId, SoundGroup, SpellMoment;
import engine.client.view.matter : isMatter;
import engine.client.view.fighter : Side;
import engine.client.view.presentation : Presentation;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Kind, Visuals;
import engine.core.input : Key;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events;
import engine.game.unit : PowerPool, UnitId;
import engine.scene.frame : Frame, Fill;
import std.algorithm : any, count;
import std.conv : text;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), second = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), bind = SpellId(56), infest = SpellId(58), beam = SpellId(59),
    burst = SpellId(60), pinned = SpellId(61), harden = SpellId(62), shard = SpellId(65);

private SoundId land(const ref LookTables looks, SpellId spell)
{
    foreach (ref row; looks.spellSounds)
        if (row.spell == spell && row.moment == SpellMoment.land)
            return row.sound;
    assert(0);
}

unittest // Both views. The auto and both abilities use clip 17. Swing 6/30 s, hit 7.45/30 s.
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto body_ = assemble(new Meshes(content.files), looks.motions, scene.bodies[2], scene.heldItems, (path, mesh, colour) => Fill.init);
    const sides = [Side(body_, melee), Side(body_, melee)];
    auto pair = new Pair(false, melee, melee, 3, "free");
    auto world = pair.connections[0].view.world;
    const slashSound = land(looks, slash), rendSound = land(looks, rend);
    foreach (own; [first, second])
    foreach (order; 0 .. 4)
    {
        auto view = new Presentation(new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks),
            hudOf(looks, content), looks.marks[0].picture, soundsOf(looks), null, visualsOf(looks));
        view.begin(world, own, sides);
        Controls controls;
        view.observe(controls, 0);
        Damaged blow = {source: first, target: second, amount: 125};
        void hear(GameEvent e, bool predicted) { view.heard(e, predicted); }
        void ability(SpellId spell, uint request, bool refuse = false)
        {
            if (own == first)
                view.press(spell, UnitId.init, request);
            if (refuse)
            {
                if (own == first)
                    view.refused(request); // a watched refusal never produces CastLaunched
                return;
            }
            hear(GameEvent(CastLaunched(first, spell, second)), own == first);
            hear(GameEvent(SpellLanded(first, second, spell, Outcome.hit)), false);
        }
        if (order == 0 || order == 3)
        {
            hear(GameEvent(blow), false);
            ability(slash, 1, order == 3);
        }
        else
        {
            ability(slash, 1);
            if (order == 2)
                ability(rend, 2);
            hear(GameEvent(blow), false);
        }
        int trails, flashes, autos, firstTrail, firstFlash, replaced;
        foreach (step; 1 .. 121)
        {
            foreach (hit; view.advance(1f / 60))
                if (!hit.spell)
                    ++autos;
            foreach (ref v; view.visuals.active)
                if (v.age == 0)
                {
                    if (v.row.kind == Kind.sweep)
                    {
                        ++trails;
                        firstTrail = step;
                        assert(!v.row.ragged);
                    }
                    if (v.row.kind == Kind.flash)
                    {
                        if (order == 2 && step == 1)
                            ++replaced;
                        else
                        {
                            ++flashes;
                            firstFlash = step;
                        }
                    }
                }
            // Both land rows use the same sword impact. The auto attack has its own sound group.
            const heard = view.cues.count!(c => c.group == SoundGroup.general &&
                (c.sound == slashSound || c.sound == rendSound));
            assert(heard == flashes + replaced);
        }
        assert(autos == 1 && replaced == (order == 2));
        assert(trails == (order != 3) && flashes == trails);
        if (order == 0)
            assert(firstTrail > 12 && firstFlash == firstTrail + 3);
        // Twice the rate for the first strike. Its contact holds both for 45 ms, so that the second one comes 3 steps later.
        if (order == 1 || order == 2)
            assert(firstTrail == (order == 1 ? 6 : 9) && firstFlash == firstTrail + 2);
    }
}

unittest // The measured hand release is 100 ms. At 19 yards the normal flight takes half a second.
{
    foreach (loss; [false, true])
    {
        auto pair = new Pair(loss, melee, caster, 19, "free");
        pair.key(1, Key.tab);
        pair.key(1, Key.digit1);
        bool[2] flew, hit;
        foreach (step; 1 .. 81)
        {
            pair.run(1);
            foreach (i, fight; pair.windows)
            {
                Frame frame;
                fight.show(frame, null, 16f / 9);
                auto fx = fight.visuals;
                if (fx.missiles.any!(m => m.speed > 0))
                {
                    assert(step >= 6 && fx.missiles[0].speed <= 76 && frame.effects.length);
                    flew[i] = true;
                }
                if (fx.active.any!(v => v.row.kind == Kind.flash))
                {
                    assert(flew[i] && !fx.missiles.length);
                    assert(fx.active.any!(v => v.row.kind == Kind.fragments && v.row.count == 5));
                    hit[i] = true;
                }
            }
        }
        assert(hit[0] && hit[1]);
    }
}

unittest // The first bleed and crystal ticks come after three seconds. No repeating flinch.
{
    foreach (loss; [false, true])
    {
        auto pair = new Pair(loss, melee, caster, 3, "free");
        const rest = drawnAtRest(pair);
        pair.key(1, Key.tab);
        pair.key(1, Key.digit2);
        pair.run(20);
        pair.key(0, Key.tab);
        pair.key(0, Key.digit2);
        pair.run(45);
        foreach (fight; pair.windows)
        {
            auto fx = fight.visuals;
            assert(fx.ofSpells.length == 1 && fx.ofSpells[0].row.count == 5);
            assert(!fx.active.any!(v => v.row.kind == Kind.flash));
            Frame frame;
            fight.show(frame, null, 16f / 9);
            assert(frame.effects.length == 5 * 24 + rest);
        }
        pair.run(115);
        bool[2] bled, pulsed;
        foreach (_; 0 .. 55)
        {
            pair.run(1);
            foreach (i, fight; pair.windows)
            {
                auto fx = fight.visuals;
                bled[i] |= fx.active.any!(v => v.row.kind == Kind.fragments && v.row.count == 4);
                pulsed[i] |= fx.ofSpells[0].pulse > 0;
            }
        }
        assert(bled[0] && bled[1] && pulsed[0] && pulsed[1]);
    }
}

unittest // At 30 Hz the free hand release is frame 3. Movement and the target's slot can change in flight.
{
    import engine.client.view.moves : Moves;
    auto pair = new Pair(false, melee, caster, 19, "free");
    pair.key(1, Key.tab);
    pair.key(1, Key.digit1);
    auto fx = pair.windows[1].visuals;
    pair.run(5);
    assert(fx.missiles.length == 1 && !fx.missiles[0].speed);
    pair.run(1);
    assert(fx.missiles[0].release == "releaseLeft" && fx.missiles[0].speed > 0);
    auto shot = fx.missiles[0];
    assert(!shot.arrange(Moves([second])));
    fx.arrange(first, Moves([second]));
    assert(!fx.missiles.length && !fx.active.length);
}

unittest // Aura re-entry, refresh, overlapping casters, capped drawings and an ordinary expiration.
{
    import engine.client.view.states : States;
    import engine.client.view.shapes : bodyShape;
    import engine.client.view.attachments : Points;
    import engine.scene.effects : EffectVertex;
    import engine.core.time : Ticks;
    import engine.game.unit : Aura;
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto world = pair.connections[0].view.world;
    auto states = States(visualsOf(Content.named("../..", "free").load!LookTables));
    auto target = &world.units[0];
    target.auras = null;
    foreach (ref unit; world.units)
        unit.powers[Power.growths] = unit.powers[Power.strain] = PowerPool.init;    // only the auras show
    foreach (uint i; 1 .. 5)
    {
        Aura a = {id: i, spell: infest, caster: UnitId(i), length: Ticks(1080), ends: world.now + Ticks(600)};
        target.auras ~= a;
    }
    states.advance(world, 0);
    assert(states.items.length == 4 && states.items[0].age == 8000);
    EffectVertex[] vertices;
    foreach (ref s; states.items)
        bodyShape(vertices, s, Points.init);
    assert(vertices.length == 3 * 5 * 24 && vertices[1] != vertices[121]);
    target.auras[0].ends = world.now + Ticks(1080);
    states.advance(world, 0);
    assert(states.items[0].growth == 1 && states.items[0].age == 8000);
    states.pulse(Damaged(UnitId(4), first, infest));
    assert(states.items[3].pulse == 200 && !states.items[0].pulse);
    states.removed(AuraRemoved(first, first, infest, AuraEnd.expired));
    target.auras = target.auras[1 .. $];
    states.advance(world, 0.15f);
    assert(states.items.length == 4 && abs(states.items[0].fade - 0.5f) < 0.001f);
    states.advance(world, 0.15f);
    assert(states.items.length == 3);
    world.ended = true;
    states.advance(world, 0);
    assert(!states.items.length);
}

unittest // Missed before reaching the body. Travel past it and fade, without a landing.
{
    import engine.core.math : Vec3;
    auto pair = new Pair(false, melee, caster, 19, "free");
    pair.key(1, Key.tab);
    pair.key(1, Key.digit1);
    pair.run(10);
    auto fx = pair.windows[1].visuals;
    auto shot = fx.missiles[0];
    const world = pair.connections[1].view.world;
    shot.at = Vec3.init;
    shot.direction = Vec3(1, 0, 0);
    shot.speed = 38;
    shot.missed = true;
    fx.points[0].chest = Vec3(1.9f, 0, 0);
    assert(shot.advance(world, fx.points, 0.06f) && shot.at.x > 1.9f && shot.fade < 1);
    assert(shot.advance(world, fx.points, 0.04f)); // 3.8 yards, still inside 1.9 + 0.8 + 1.2
    assert(!shot.advance(world, fx.points, 0.01f));
}

unittest // Both ends of the connection see the interrupt, in the charge's colours, exactly once.
{
    foreach (loss; [false, true])
    foreach (charging; [false, true])
    {
        auto pair = new Pair(loss, melee, caster, 3, "free");
        pair.key(0, Key.tab);
        pair.key(1, Key.tab);
        if (charging)
            pair.key(1, Key.digit3);
        pair.run(35);
        foreach (i, ref slot; pair.windows[0].screen.slots)
            assert(slot.answers == (charging && i == 4));
        pair.key(0, Key.digit5);
        int[2] whips, pieces;
        foreach (_; 0 .. 60)
        {
            pair.run(1);
            foreach (i, fight; pair.windows)
                foreach (ref v; fight.visuals.active)
                    if (v.age == 0)
                    {
                        if (v.row.kind == Kind.whip)
                        {
                            assert(v.row.durationMs == 200 && v.row.width == 0.15f);
                            ++whips[i];
                        }
                        if (v.row.kind == Kind.fragments)
                        {
                            assert(!fight.visuals.aims[1].spell && v.owner == second);
                            assert(v.row.count == 20 && v.palette && v.palette.colour.x == 221);
                            ++pieces[i];
                        }
                    }
        }
        assert(whips == [1, 1] && pieces == [int(charging), int(charging)]);
    }
}

unittest // The launched ring stays at ten yards, independently of the size and duration of the slow.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    const rest = drawnAtRest(pair), w = pair.connections[0].view.world;
    const paid = growthsLeft(w) - growthsLeft(w, burst);
    pair.key(1, Key.digit4);
    pair.run(15);
    foreach (fight; pair.windows)
    {
        Frame frame;
        fight.show(frame, null, 16f / 9);
        auto fx = fight.visuals;
        assert(fx.active.length == 1 && fx.active[0].radius == 10);
        assert(fx.ofSpells.length == 1 && fx.ofSpells[0].target == first);
        // The growths that Burst cost are gone. A face of a crystal that one sees exactly from its edge may be drawn twice, so less than one crystal more
        const drawn = 24 * 24 + 3 * 24 + rest - paid * 24;
        assert(frame.effects.length >= drawn && frame.effects.length < drawn + 24);
        fx.states.landed ~= SpellLanded(second, first, SpellId(60), Outcome.critical);
    }
    pair.run(1);
    foreach (fight; pair.windows)
    {
        auto fx = fight.visuals;
        assert(fx.active[0].radius == 10 && fx.active[0].size == 1);
        assert(fx.ofSpells[0].size == 1.3f && fx.ofSpells[0].light == 1.3f);
    }
    pair.run(36); // 52 frames, more than 100 + 300 + 400 ms
    foreach (fight; pair.windows)
        assert(!fight.visuals.active.length && fight.visuals.ofSpells.length == 1);
    pair.run(heldSteps(w, first, burst) - 45);
    foreach (fight; pair.windows)
        assert(!fight.visuals.ofSpells.length);
}

unittest // The spike follows the stun, the five coils the root.
{
    foreach (pin; [true])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        const i = pin ? 1 : 0;
        const rest = drawnAtRest(pair), w = pair.connections[0].view.world, spell = pin ? pinned : bind;
        const left = rest - (growthsLeft(w) - growthsLeft(w, spell)) * 24;      // without the growths it cost
        pair.key(i, Key.tab);
        pair.key(i, pin ? Key.digit5 : Key.digit4);
        pair.run(14);
        foreach (fight; pair.windows)
        {
            Frame frame;
            fight.show(frame, null, 16f / 9);
            if (pin)
                assert(frame.effects.length == 24 + left);
            else
                assert(frame.effects.length && frame.effects.length < 5 * (15 * 6 * 6 + 6 * 3) + left);
            const state = fight.visuals.ofSpells[0];
            assert(state.growth == 1 && state.target == (pin ? first : second));
            if (pin)
                assert(state.row.riseMs == 80 && state.row.length == 2 && state.row.width == 0.5f);
        }
        pair.run(heldSteps(pair.matches.stateOf(pair.connections[0].client.welcome.session), pin ? first : second, spell) - 8);     // six steps past the end, in both views
        foreach (fight; pair.windows)
        {
            if (pin)
                assert(!fight.visuals.ofSpells.length);
            else
                assert(fight.visuals.ofSpells[0].fall == 200);
            assert(fight.visuals.active.any!(v => v.row.count == 7) == pin);
        }
        pair.run(12);
        foreach (fight; pair.windows)
            assert(!fight.visuals.ofSpells.length);
    }
}

unittest // Full consumption scatters plates. An unused shield fades at its end instead.
{
    static auto plates(F)(F fight) => fight.visuals.ofSpells.count!(s => s.spell == harden);
    foreach (hit; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 3, "free");
        const rest = drawnAtRest(pair), w = pair.connections[0].view.world;
        pair.key(0, Key.digit6);
        pair.run(18);
        foreach (fight; pair.windows)
        {
            Frame frame;
            fight.show(frame, null, 16f / 9);
            const state = fight.visuals.ofSpells[0];
            assert(state.row.riseMs == 200 && state.growth == 1);
            assert(fight.visuals.points[0].plates.length == 10);
            assert(frame.effects.length && frame.effects.length < 3 * 10 * 6 * 3 + rest - 4 * 24);    // three layers a plate. Harden takes all four
        }
        if (hit)
        {
            // Shard first, so that Beam goes through whatever is left.
            const view = pair.connections[1].view;
            pair.key(1, Key.tab);
            pair.key(1, Key.digit1);
            pair.run(92);
            foreach (fight; pair.windows)
                assert(plates(fight) == 1);
            pair.key(1, Key.digit3);
            pair.run(castSteps(view.world, view.own, beam) + 8);
        }
        else
            pair.run(lastingSteps(w, harden) - 9);
        foreach (fight; pair.windows)
        {
            auto fx = fight.visuals;
            assert(fx.active.any!(v => v.row.kind == Kind.fragments && v.row.count == 24) == hit);
            if (hit)
                assert(!plates(fight));
            else
                assert(fx.ofSpells[0].fall == 300 && fx.ofSpells[0].fade < 1);
        }
        pair.run(30);
        foreach (fight; pair.windows)
            assert(!plates(fight) && !fight.visuals.active.any!(v => !v.row.kind.isMatter));
    }
}

unittest // One target in sight with all four shapes, then removal, death and a new view.
{
    import engine.client.view.states : States;
    import engine.client.view.shapes : bodyShape;
    import engine.client.view.attachments : Points;
    import engine.scene.effects : EffectVertex;
    import engine.core.time : Ticks;
    import engine.game.unit : Aura;
    auto pair = new Pair(false, melee, caster, 3, "free");
    auto world = pair.connections[0].view.world;
    auto states = States(visualsOf(Content.named("../..", "free").load!LookTables));
    auto target = &world.units[0];
    target.auras = null;
    foreach (ref unit; world.units)
        unit.powers[Power.growths] = unit.powers[Power.strain] = PowerPool.init;    // only the auras show
    foreach (uint sp; [58u, 60u, 62u])
    {
        Aura a = {id: sp, spell: SpellId(sp), caster: second, length: Ticks(240), ends: world.now + Ticks(120)};
        target.auras ~= a;
    }
    states.advance(world, 0);
    EffectVertex[] vertices;
    foreach (ref s; states.items)
        bodyShape(vertices, s, Points.init);
    assert(vertices.length == (5 + 3) * 24, text(vertices.length)); // the two sorted surfaces are collected separately
    states.removed(AuraRemoved(first, second, SpellId(62), AuraEnd.removed));
    target.auras = target.auras[0 .. 2];
    states.advance(world, 0);
    assert(states.items.length == 2 && !states.ends.length);
    target.alive = false;
    states.advance(world, 0);
    assert(!states.items.length);
    target.alive = true;
    states.advance(world, 0);
    assert(states.items.length == 2 && states.items[0].growth == 1);
    // A replacement in the same slot from another caster starts from its own age.
    target.auras[0].caster = first;
    target.auras[0].ends = world.now + Ticks(240);
    states.advance(world, 0);
    assert(states.items.any!(s => s.spell == infest && s.growth == 0));
}

unittest // Cancelling one's own charge and stopping a cast without a charge never create fragments.
{
    import engine.client.view.states : States;
    auto states = States(visualsOf(Content.named("../..", "free").load!LookTables));
    foreach (stop; [CastStopped(second, SpellId(59), second), CastStopped(second, shard, first)])
    {
        states.interrupts ~= CastLaunched(first, SpellId(57), second);
        states.stopped(stop);
        assert(!states.ends.length && !states.interrupts.length);
    }
}
