/// The caster's Lunge during its own cast, on the real rows. 15 yards in 27 steps; the first is 0.983539 yards. See PLANS §73.
module engine.apps.studio.test.midcast;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.force : offerForce;
import engine.game.objectdefs : ObjectDef, ObjectId;
import engine.game.objects : ObjectPlan, Objects, ObjectsPlan;
import engine.game.step;
import engine.game.unit;
import engine.game.world : World;
import engine.game.zones : Zone;
import std.algorithm : canFind, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4), healer = ClassId(5);
private enum first = UnitId(1), other = UnitId(2);
private enum lunge = SpellId(69), beam = SpellId(59), core = SpellId(72), swallow = SpellId(471);
private enum leap = 27;             // steps
private enum firstStep = 0.983539f; // yards

private World at(float x, float gap, SpellId spell)
{
    auto world = duel(caster, 1, melee);
    world.unit(first).body_.position.x = x;
    world.unit(other).body_.position.x = x + gap;
    if (spell == core)
        world.unit(first).powers[Power.strain].parts = 100 * powerUnit;
    return world;
}

private Tick began(World world, SpellId spell)
{
    step(world, [use(first, spell.value)]);
    assert(world.unit(first).cast_.spell == spell);
    return world.unit(first).cast_.ends;
}

private bool has(T)(const GameEvent[] events, scope bool delegate(const T) wanted)
{
    foreach (ref event; events)
        if (event.match!((const T one) => wanted(one), (const _) => false))
            return true;
    return false;
}

/// Steps until the cast is over, and why it failed.
private int finish(World world, out CastFailure why, Command[] commands...)
{
    foreach (n; 1 .. 400)
    {
        foreach (ref event; step(world, commands))
            event.match!((const CastFailed failed) { why = failed.reason; }, (const _) {});
        if (!world.unit(first).isCasting)
            return n;
    }
    assert(false);
}

unittest // One spell of all has it. The melee's and the healer's wait as ever
{
    auto world = duel(melee, 1, healer);
    assert(world.rules.tables.spells.filter!(row => row.flags.has(SpellFlag.keepsCast)).map!(row => row.id).array == [lunge]);
    auto a = &world.unit(first);
    a.body_.position.x = -10;
    a.cast_ = Cast(beam, other, Tick(1000));
    assert(whyNot(world, *a, SpellId(68), other, false) == CastFailure.casting);
}

unittest // Beam: 1.94 s with a Control of 6, 117 steps. Early, late and in its last 0.4 s one jumps at once, and it still ends on its own step, from the new place
{
    foreach (pressed; [10, 70, 110, 116])
    {
        auto world = at(-5, 10, beam);
        auto a = &world.unit(first);
        const ends = began(world, beam);
        assert(castSteps(world, first, beam) == 117);
        play(world, pressed - 1);
        const uses = a.uses.length;
        step(world, [use(first, 69)]);
        assert(abs(a.body_.position.x + 5 + firstStep) < 0.0001f, text(pressed));
        assert(a.uses.length == uses + 1 && !a.queued.spell);
        uint steps = pressed + 1;
        Damaged[] hits;
        for (; a.isCasting; steps++)
        {
            assert(a.cast_.ends == ends && !a.cast_.delays);
            hits ~= play(world, 1);
        }
        assert(world.now == ends && steps == 118 && hits.length == 1 && hits[0].spell == beam, text(pressed, " ", steps));
        play(world, leap);
        assert(abs(a.body_.position.x + 20) < 0.001f);
    }
}

unittest // The end asks for range as always: 35 yards and 1.5 for each body. 22.9 and the 15 of the leap are just near enough, 23.1 are not
{
    foreach (gap; [22.9f, 23.1f])
    {
        auto world = at(-6, gap, beam);
        began(world, beam);
        play(world, 30, use(first, 69));
        CastFailure why;
        assert(finish(world, why) == 87);
        assert(why == (gap < 23 ? CastFailure.none : CastFailure.outOfRange), text(gap, " ", why));
        assert(!world.unit(first).cooldowns.canFind!(row => row.spell == beam) == (why != CastFailure.none));     // what is lost is not paid for
    }
}

unittest // and for sight, if a wall comes between before half of the cast is over. The pillar stands at 6, 6
{
    auto world = at(-5, 10, beam);
    began(world, beam);
    play(world, 28, use(first, 69));
    world.unit(first).body_.position = Vec3(0, 6, 0);
    world.unit(other).body_.position = Vec3(12, 6, 0);
    CastFailure why;
    finish(world, why);
    assert(why == CastFailure.notInSight);
}

unittest // Keys held in the air break nothing. The first step after the landing does, in the second half, and so do a jump, Dash and a throw
{
    const run = order(first, Move(Vec3(0, 1, 0), 0));
    const thrown = PendingForce(Vec3(0, 30, 0), 5, 30, other);
    const stay = order(first, Move(Vec3.init, 0));
    foreach (how; ["walk", "jump", "throw", "none"])
    {
        auto world = at(-5, 10, beam);
        auto a = &world.unit(first);
        began(world, beam);
        play(world, 69);
        play(world, leap, use(first, 69), how == "walk" ? run : stay);
        assert(a.isCasting && !a.body_.travel.remaining && abs(a.body_.position.x + 20) < 0.001f, how);
        if (how == "jump")
            play(world, 1, order(first, Move(Vec3.init, 0, true)));
        else if (how == "throw")
            offerForce(world, *a, thrown);
        if (how != "jump")
            play(world, 2);         // a throw begins on the step after the blow
        assert(a.isCasting == (how == "none"), how);
    }

    // A throw in the middle of the leap has a path of its own
    auto world = at(-5, 10, beam);
    began(world, beam);
    play(world, 10, use(first, 69));
    offerForce(world, world.unit(first), thrown);
    play(world, 2);
    assert(!world.unit(first).isCasting);

    // Dash is refused as before
    world = at(-5, 10, beam);
    began(world, beam);
    UseSpell dash = {spell: SpellId(70), travelInput: MoveInput(0, typeof(MoveInput.buttons)(Button.left), 0)};
    assert(whyNot(world, world.unit(first), dash.spell, UnitId.init, false, false, dash.travelInput) == CastFailure.casting);
}

unittest // A press that waits for the end of the cast still waits, and begins then
{
    auto world = at(-5, 10, beam);
    auto a = &world.unit(first);
    began(world, beam);
    play(world, 100);
    step(world, [use(first, 58)]);
    assert(a.queued.spell == SpellId(58));
    play(world, 5, use(first, 69));
    assert(a.queued.spell == SpellId(58) && a.isCasting && a.body_.travel.remaining);
    bool launched;
    foreach (_; 0 .. 40)
        launched |= step(world, null).has!CastLaunched(done => done.caster == first && done.spell == SpellId(58));
    assert(launched);
}

/// The step on which the line lies, and the one on which the beam comes, counted from the press of Open Core.
private void follow(World world, Command[] commands, int from, out int lies, out int fires, out Zone line)
{
    foreach (n; from .. 400)
    {
        const events = step(world, n == from ? commands : null);
        if (!lies && world.zones.length)
        {
            lies = n;
            line = world.zones[0];
        }
        if (events.has!CastLaunched(done => done.spell == core))
        {
            fires = n;
            return;
        }
    }
}

unittest // Open Core: 187 steps, and the line lies for the last 60. A leap before that changes no time. One across its beginning waits for the landing, and the line still lies for 60
{
    int lies, fires;
    Zone line;
    auto world = at(-5, 10, core);
    began(world, core);
    follow(world, null, 2, lies, fires, line);
    assert(lies == 128 && fires == 188, text(lies, " ", fires));
    assert(line.at.x == -5);

    foreach (pressed; [2, 101, 102, 115, 128])
    {
        world = at(-5, 10, core);
        const ends = began(world, core);
        play(world, pressed - 2);
        lies = fires = 0;
        follow(world, [use(first, 69)], pressed, lies, fires, line);
        const lands = pressed + leap - 1;       // the press moves already
        assert(lies == (lands > 128 ? lands : 128) && fires == lies + 60, text(pressed, " ", lies, " ", fires));
        assert(world.now == ends + Ticks(lies - 128));
        assert(abs(line.at.x + 20) < 0.001f && abs(line.facing) < 0.0001f);
        assert(fires - 188 <= leap - 1);        // never longer than the leap
    }
}

unittest // A root ends the leap in the middle of the way, and the line begins there on that step
{
    import engine.game.auras : applyAura;
    auto world = at(-5, 10, core);
    auto a = &world.unit(first);
    began(world, core);
    play(world, 118);                           // 119 steps are over
    play(world, 12, use(first, 69));            // 131: the line should lie since 128
    assert(!world.zones.length && a.isCasting && a.body_.travel.remaining);
    const spell = world.rules.spell(SpellId(78));
    const effect = world.rules.effectsOf(spell.id)[$ - 1];
    applyAura(world, other, *a, spell, [AuraEffect(effect.id, effect.min)], 0);
    const x = a.body_.position.x;
    assert(x < -6 && x > -19);
    play(world, 1);
    assert(world.zones.length == 1 && abs(world.zones[0].at.x - a.body_.position.x) < 0.0001f && abs(a.body_.position.x - x) < 0.0001f);
    assert(a.cast_.ends - world.now == Ticks(60));
}

unittest // While the line lies it breaks the cast: the line goes, one jumps on the same step, the Strain stays and nothing is on cooldown but the Lunge
{
    foreach (pressed; [129, 160, 187])
    {
        auto world = at(-5, 10, core);
        auto a = &world.unit(first);
        began(world, core);
        play(world, pressed - 2);
        assert(world.zones.length == 1);
        const events = step(world, [use(first, 69)]);
        assert(events.has!CastStopped(stop => stop.spell == core) && events.has!CastLaunched(done => done.spell == lunge));
        assert(!a.isCasting && !world.zones.length && a.powers[Power.strain].whole >= 100);
        assert(abs(a.body_.position.x + 5 + firstStep) < 0.0001f);
        assert(a.globalCooldownEnds <= world.now && cooldownEnds(world, *a, world.rules.spell(core)) <= world.now);
        assert(cooldownEnds(world, *a, world.rules.spell(lunge)) > world.now);
    }
}

unittest // Swallow reaches 25 yards and 1.5 for each body: 28. 12.9 and the leap are near enough, 13.1 are not
{
    foreach (gap; [12.9f, 13.1f])
    {
        auto world = at(-5, gap, swallow);
        const ends = began(world, swallow);
        play(world, 5, use(first, 69));
        CastFailure why;
        finish(world, why);
        assert(world.now == ends && why == (gap < 13 ? CastFailure.none : CastFailure.outOfRange), text(gap, " ", why));
    }
}

unittest // Opening a thing, 1 s: it opens if it is still within 5.56 yards of where one lands, and stays shut otherwise. Then it is free for the next
{
    foreach (far; [false, true])
    {
        auto world = at(-5, 10, beam);
        ObjectDef box = {id: ObjectId(1), name: "it", restThing: "it", spell: SpellId(336)};
        ObjectsPlan plan = {all: [ObjectPlan(box, Body(Vec3(far ? -5 : -10, -3, 0)))]};
        auto objects = Objects(plan);
        ObjectId[] used;
        CastFailure why;
        void run(int steps, Command[] commands...)
        {
            foreach (i; 0 .. steps)
            {
                Command[] all = i ? null : commands.dup;
                objects.command(world, all);
                foreach (ref event; step(world, all))
                    event.match!((const CastFailed failed) { why = failed.reason; }, (const _) {});
                used ~= objects.after(world);
            }
        }
        assert(objects.use(world, first, ObjectId(1)) == CastFailure.none);
        run(10);
        assert(world.unit(first).isCasting);
        run(1, use(first, 69));
        if (!far)
        {
            run(12);
            world.unit(first).body_.travel = Travel.init;       // stopped after 13 steps, 10.22 yards: 5.22 from the box
        }
        run(60);
        assert(used == (far ? null : [ObjectId(1)]) && why == (far ? CastFailure.outOfRange : CastFailure.none), text(far, " ", used, " ", why));
        assert(!world.unit(first).isCasting && !world.unit(first).lent);
    }
}

unittest // The spirits that change Dash, Flash Step, Two Steps and Hook, leave Lunge alone: during Beam it goes its 15 yards with an enemy 4 yards off, and the cast lands.
         // Dash waits as without them
{
    import engine.game.spirits : settle;
    foreach (spirit; [118, 119, 120])
    {
        auto world = at(0, 4, beam);
        auto a = &world.unit(first);
        a.talents = [TalentId(spirit)];
        settle(world.rules, *a, world.lastAuraId);
        const context = text(spirit);
        assert(a.auras.canFind!(aura => aura.spell == SpellId(400 + spirit)), context);
        const ends = began(world, beam);
        assert(whyNot(world, *a, SpellId(70), other, false, false, MoveInput(0, typeof(MoveInput.buttons)(Button.forward), 0)) == CastFailure.casting, context);
        const from = a.body_.position.x, health = world.unit(other).health;
        step(world, [use(first, lunge.value)]);
        assert(a.isCasting && a.cast_.spell == beam && a.cast_.ends == ends, context);
        play(world, leap - 1);
        assert(abs(a.body_.position.x - from + 15) < 0.001f && a.isCasting, text(context, " ", a.body_.position.x - from));
        CastFailure why;
        finish(world, why);
        assert(why == CastFailure.init && world.now >= ends && world.unit(other).health < health, text(context, " ", why));
    }
}
