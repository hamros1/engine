/// Bodies that are bent by effort and blows, on the cooked body and with the real rows.
module engine.apps.studio.test.givesway;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.effects : armed, bodyOf, has;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : castSteps;
import engine.assets.content : Content;
import engine.client.view.animator : Showing;
import engine.client.view.bentpose : Bend, Legs;
import engine.client.view.bodystrain : Effort;
import engine.client.view.motions : Motion;
import engine.client.view.visuals : Kind;
import engine.core.input : Key;
import engine.core.math : length, Mat4, Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.launch : trigger;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.conv : text;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4), first = UnitId(1), second = UnitId(2), impale = SpellId(55), beam = SpellId(59);

unittest // Check the drawn head against the real critical flinch at contact, through the freeze and afterwards.
{
    import engine.assets.animation : BoneRole, find;
    import engine.core.math : length, Mat4, Vec3;
    import std.algorithm : any, count, filter;
    import std.range : drop;
    auto fighter = armed();
    const head = find(fighter.bones, BoneRole.head);
    const pivot = fighter.bones[head].pivot;
    foreach (attacker; 0 .. 2) // Impale in the open, then Beam. At a wall a second blow follows, see walls.d.
    {
        auto pair = new Pair(false, melee, caster, 3, "free", null, 2);
        auto fight = pair.windows[attacker];
        const victim = attacker == 0 ? second : first;
        const view = pair.connections[attacker].view, windUp = castSteps(view.world, view.own, attacker ? beam : impale);
        pair.run(windUp < 122 ? 122 - windUp : 0); // land just after the idle clip began again, not just before
        pair.key(attacker, Key.tab);
        pair.key(attacker, Key.digit3);
        foreach (_; 0 .. windUp + 23)
            if (!fight.visuals.has(Kind.flash))
                pair.run(1);
        assert(fight.visuals.has(Kind.flash));
        const start = fight.motionOf(victim)[1];
        // An idle body and the same body starting its flinch on this frame.
        auto idle = bodyOf(fighter), hurt = bodyOf(fighter);
        Showing unit = {atEase: Motion.stanceLow};
        idle.advance(unit, start / 1000);
        hurt.advance(unit, start / 1000);
        hurt.flinch(Motion.flinchCritical, unit);
        float previous = 0;
        foreach (step; 0 .. 13)
        {
            if (step)
                pair.run(1);
            const played = fight.motionOf(victim)[1] - start;
            if (step <= 3) // 50 ms
                assert(played == 0);
            if (step == 12) // 200 ms less the freeze, 130 for Impale and 110 for Beam, within one frame of when contact was received
                assert(played >= (attacker ? 89 : 69) && played < (attacker ? 107 : 87));
            idle.advance(unit, (played - previous) / 1000);
            hurt.advance(unit, (played - previous) / 1000);
            previous = played;
            Mat4[] normal, expected;
            idle.show(unit, normal);
            const bend = fight.bendOf(victim);
            Mat4[] flinched;
            hurt.show(unit, flinched);
            hurt.show(unit, expected, bend);
            Frame frame;
            fight.show(frame, null, 16f / 9);
            auto bodies = frame.instances.filter!(instance => instance.bones.length);
            if (step == 3)              // black is for a great blow that finds an opening, and nobody is stunned here
                assert(!frame.black && bodies.count == 2 && !bodies.any!(instance => instance.white));
            const actual = bodies.drop(victim.value - 1).front.bones[head].transformPoint(pivot);
            assert(length(actual - expected[head].transformPoint(pivot)) < 0.0001f);
            const shift = length(flinched[head].transformPoint(pivot) - normal[head].transformPoint(pivot));
            assert(step > 2 || !bend.any);          // the freeze holds this back too
            if (step == 12)
            {
                // Impale takes over 10% and slides a yard, Beam over 18% and slides 1.6. At least three frames of the 70 ms there are over: 0.92 of it.
                const part = length(bend.shift) / (attacker ? 1.6f : 1);
                assert(part > 0.9f && part < 1.001f, text(attacker, bend));
            }
            if (step == 0)
                assert(shift > 0.0001f); // the contact frame itself
            if (step == 12)
                assert(shift > 0.01f);
        }
    }
}

unittest // An Impale into a stun is an impact frame: the world black and both fighters white. The same blow at somebody free is not.
{
    foreach (opened; [true, false])
    {
        auto pair = new Pair(false, melee, caster, 3, "free", null, 2);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        pair.key(0, Key.tab);
        pair.key(0, Key.digit3);
        pair.run(castSteps(server, first, impale) - 10);
        if (opened)
            trigger(server, server.unit(first), SpellId(61), second);       // Pin, two seconds
        int black;
        foreach (_; 0 .. 40)
        {
            pair.run(1);
            Frame frame;
            pair.windows[0].show(frame, null, 16f / 9);
            black += frame.black;
        }
        assert((black > 0) == opened, text(opened, " ", black));
    }
}

unittest // The real skeleton has both legs. With each row at its most, both ankles stay where the clip has them, or slide together.
{
    auto fighter = armed();
    const legs = Legs(fighter.bones);
    foreach (chain; legs.chains)
        assert(chain[0] >= 0 && chain[1] >= 0 && chain[2] >= 0);
    auto animator = bodyOf(fighter);
    Showing unit;
    animator.advance(unit, 0.1f);
    Mat4[] plain, bent;
    animator.show(unit, plain);
    int winds;
    foreach (ref row; Content.named("../..", "free").load!LookTables.bodyStrains)
    {
        winds += row.effort == Effort.windUp;
        const slide = Vec3(-row.back, 0, 0);
        const bend = Bend(row.sink, row.twist, row.lean, 0, slide);
        animator.show(unit, bent, bend);
        foreach (chain; legs.chains)
        {
            const pivot = fighter.bones[chain[2]].pivot;
            assert(length(bent[chain[2]].transformPoint(pivot) - plain[chain[2]].transformPoint(pivot) - slide) < 1e-3);
        }
        const waist = fighter.bones[legs.waist].pivot;
        assert(abs(plain[legs.waist].transformPoint(waist).z - bent[legs.waist].transformPoint(waist).z - row.sink) < 1e-3);
    }
    assert(winds == 27);
}

unittest // Slash: nobody gives way before the frame of the contact. Its striker stands straight again after the attack that follows.
{
    auto pair = new Pair(false, melee, caster, 2, "free", null, 2);
    auto fight = pair.windows[0];
    pair.run(60);
    pair.key(0, Key.tab);
    pair.key(0, Key.digit1);
    int before;
    while (!fight.visuals.has(Kind.flash))
    {
        assert(!fight.bendOf(second).any && ++before < 60);
        pair.run(1);
    }
    assert(before > 3);
    bool bends;
    foreach (_; 0 .. 12)
    {
        pair.run(1);
        bends = bends || fight.bendOf(second).any;
    }
    assert(bends);
    pair.run(60);
    assert(!fight.bendOf(first).any);
}

unittest // Beam stopped by a step in its last tenth of a second: the body lets go, and stays so.
{
    auto pair = new Pair(false, caster, melee, 3, "free", null, 2);
    auto fight = pair.windows[0];
    pair.run(60);
    pair.key(0, Key.tab);
    pair.key(0, Key.digit3);
    pair.run(castSteps(pair.connections[0].view.world, first, SpellId(59)) - 3);
    assert(fight.bendOf(first).any);
    pair.key(0, Key.w);
    pair.run(30);
    assert(!fight.visuals.has(Kind.flash) && !fight.bendOf(first).any);
}

unittest // Within a spec no two abilities on the bar share a launch movement. Only Release rises as the ultimates do.
{
    import std.algorithm : canFind;
    const looks = Content.named("../..", "free").load!LookTables;
    foreach (id; 3 .. 13)
    {
        Motion[] seen;
        foreach (ref button; looks.bars)
            foreach (ref row; looks.spellMotions)
                if (button.class_.value == id && row.spell == button.spell && row.spell != SpellId(195) && row.launch != Motion.init)
                {
                    assert(!seen.canFind(row.launch), text(id, " ", button.spell, " ", row.launch));
                    seen ~= row.launch;
                }
        assert(seen.length >= 4, text(id));
    }
}

unittest // Whoever hides is a printed tone to themselves, and not there at all for an enemy, also one who still has them in the picture.
{
    import engine.game.defs : Power;
    import engine.game.powers : gain;
    import std.algorithm : any, filter;
    import std.array : array;
    enum camouflage = SpellId(285);
    auto pair = new Pair(false, ClassId(7), melee, 14, "free", null, 2);
    auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
    pair.run(30);
    gain(server, server.unit(pair.connections[0].view.world.unit(UnitId(1)).id), Power.heat, 95);    // it glows and smokes
    pair.run(30);
    foreach (hidden; [false, true])
    {
        foreach (seat; 0 .. 2)
        {
            auto world = cast(World) pair.connections[seat].view.world;
            const who = UnitId(cast(uint) pair.connections[0].view.own.value);
            if (hidden)
                trigger(world, world.unit(who), camouflage, who);
            Frame frame;
            pair.windows[seat].show(frame, null, 16f / 9);
            auto bodies = frame.instances.filter!(instance => instance.bones.length).array;
            assert(bodies.length == (hidden && seat ? 1 : 2), text(hidden, seat, bodies.length));
            assert(bodies.filter!(instance => instance.veiled).array.length == (hidden && !seat));
            const at = world.unit(who).body_.position;
            assert(frame.effects.any!(v => length(v.position - at) < 3) == !(hidden && seat), text(hidden, seat));
        }
    }
}
