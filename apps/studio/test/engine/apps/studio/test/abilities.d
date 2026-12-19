/// Timing of the real ability rows and the same poses, cues and vertices that Studio uses.
module engine.apps.studio.test.abilities;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.client.input.controls : Controls;
import engine.client.sounds : SoundId, SoundGroup, SpellMoment;
import engine.client.view.fighter : Side;
import engine.client.view.presentation : Presentation;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Kind, Visuals;
import engine.core.input : Key;
import engine.game.defs : ClassId, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.scene.frame : Frame, Fill;
import std.algorithm : any, count;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), second = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), infest = SpellId(58), shard = SpellId(65);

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
    auto body_ = assemble(content.files, looks.motions, scene.bodies[2], scene.heldItems, (path, mesh) => Fill.init);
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
                view.press(spell, request);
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
        int trails, flashes, autos, firstTrail, firstFlash;
        foreach (step; 1 .. 121)
        {
            foreach (hit; view.advance(1f / 60))
                if (!hit.spell)
                    ++autos;
            foreach (ref v; view.visuals.active)
                if (v.age == 0)
                {
                    if (v.row.kind == Kind.trail)
                    {
                        ++trails;
                        firstTrail = step;
                        assert(!v.row.ragged);
                    }
                    if (v.row.kind == Kind.flash)
                    {
                        ++flashes;
                        firstFlash = step;
                    }
                }
            // Both land rows use the same sword impact. The auto attack has its own sound group.
            const heard = view.cues.count!(c => c.group == SoundGroup.general &&
                (c.sound == slashSound || c.sound == rendSound));
            assert(heard == flashes + (order == 2 ? 1 : 0));
        }
        assert(autos == 1);
        assert(trails == (order != 3) && flashes == trails);
        if (order == 0)
            assert(firstTrail > 12 && firstFlash == firstTrail + 3);
        if (order == 1 || order == 2)
            assert(firstTrail == 6 && firstFlash == 8); // twice the rate for the first strike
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
                    assert(fx.active.any!(v => v.row.kind == Kind.fragments && v.row.count == 8));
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
        pair.key(1, Key.tab);
        pair.key(1, Key.digit2);
        pair.run(20);
        pair.key(0, Key.tab);
        pair.key(0, Key.digit2);
        pair.run(45);
        foreach (fight; pair.windows)
        {
            auto fx = fight.visuals;
            assert(fx.states.items.length == 1 && fx.states.items[0].row.count == 5);
            assert(!fx.active.any!(v => v.row.kind == Kind.flash));
            Frame frame;
            fight.show(frame, null, 16f / 9);
            assert(frame.effects.length == 5 * 24);
        }
        pair.run(115);
        bool[2] bled, pulsed;
        foreach (_; 0 .. 55)
        {
            pair.run(1);
            foreach (i, fight; pair.windows)
            {
                auto fx = fight.visuals;
                bled[i] |= fx.active.any!(v => v.row.kind == Kind.fragments && v.row.count == 6);
                pulsed[i] |= fx.states.items[0].pulse > 0;
            }
        }
        assert(bled[0] && bled[1] && pulsed[0] && pulsed[1]);
    }
}

unittest // On the same server step the second roll misses. Nothing grows on that player.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    foreach (i; 0 .. 2)
    {
        pair.key(i, Key.tab);
        pair.key(i, Key.digit2);
    }
    pair.run(45);
    foreach (fight; pair.windows)
        assert(!fight.visuals.states.items.length);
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
    assert(fx.missiles[0].release == "$CSL" && fx.missiles[0].speed > 0);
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
    assert(!shot.advance(world, fx.points, 0.02f)); // 3.04 yards clears 1.9 + 0.5 + 0.6
}
