/// How a class of its own moves, winds up and carries its weight, and how anybody is hit, on the cooked bodies and with the real rows.
module engine.apps.studio.test.carriage;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : barOf, LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.effects : bodyOf;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.animator : Showing;
import engine.client.view.bearing : Bearing;
import engine.client.view.bentpose : Bend, Legs;
import engine.client.view.fighter : Fighter, Side;
import engine.client.view.motions : ClassMotionDef, Motion;
import engine.client.view.reaction : Force, From, HitReactionDef, Reaction;
import engine.client.view.stage : AimMarker, Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Mat4, Quat, Vec3;
import engine.game.defs : ClassId, Stat, Tables;
import engine.game.unit : UnitId;
import engine.scene.frame : Fill;
import std.conv : text;
import std.math : abs, PI;

private enum blade = ClassId(3), puncher = ClassId(5), first = UnitId(1), second = UnitId(2);

private struct Rows
{
    LookTables looks;
    SceneryTables scene;
    Meshes meshes;

    static Rows load()
    {
        const content = Content.named("../..", "free");
        return Rows(content.load!LookTables, content.load!SceneryTables, new Meshes(content.files));
    }

    Fighter* body_(ClassId class_, bool own = true, bool looksLikeOneself = false)
    {
        foreach (ref row; scene.bodies)
            if (row.class_ == class_ && !row.look != looksLikeOneself)
                return assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, own ? scene.classMotions : null);
        assert(0, "nobody of that class");
    }
}

unittest // Who has rows moves by them, and everybody else as before: every class, and people of that class with a body of their own.
{
    auto rows = Rows.load();
    int own;
    foreach (ref row; rows.scene.bodies)
    {
        bool plain = !!row.look;
        if (!plain)
        {
            plain = true;
            foreach (ref ClassMotionDef one; rows.scene.classMotions)
                plain = plain && one.class_ != row.class_;
        }
        Fighter* with_(const ClassMotionDef[] motions) => assemble(rows.meshes, rows.looks.motions, row, rows.scene.heldItems, (path, mesh, colour) => Fill.init, null, motions);
        const one = with_(rows.scene.classMotions), common = with_(null);
        own += !plain;
        foreach (i, ref entry; common.motions.entries)
        {
            bool replaced;
            foreach (ref motion; rows.scene.classMotions)
                replaced = replaced || !plain && motion.class_ == row.class_ && motion.motion == i;
            assert((one.motions.entries[i].variations[0].number == entry.variations[0].number) == !replaced, text(row.class_, " ", cast(Motion) i));
        }
    }
    assert(own == 1);
}

unittest // While a foot is down it moves less than 0.05 yards over the ground, in which the body goes one to two: forwards at 2.5, 5.5, 8.5 and 12 yards a second, and backwards at 5.5
{
    auto rows = Rows.load();
    auto fighter = rows.body_(puncher);
    const legs = Legs(fighter.bones);
    foreach (speed; [2.5f, 5.5f, 8.5f, 12, -5.5f])
    {
        auto animator = bodyOf(fighter);
        Showing unit = {velocity: Vec3(speed, 0, 0)};
        Vec3[2] before;
        float[2] slid = 0;
        int[2] stood;
        foreach (step; 0 .. 480)            // at 240 pictures a second, so that few of them hold the moment of coming down
        {
            animator.advance(unit, 1.0f / 240);
            Mat4[] at;
            animator.show(unit, at);
            foreach (l, chain; legs.chains)
            {
                int ball;
                foreach (i, ref bone; fighter.bones)
                    if (bone.parent == chain[2])
                        ball = cast(int) i;
                const now = at[ball].transformPoint(fighter.bones[ball].pivot) + Vec3(speed * step / 240, 0, 0);
                const ground = fighter.bones[ball].pivot.z + 0.001f;
                if (step > 100)             // the change of the clips is over
                {
                    const down = now.z < ground && before[l].z < ground;
                    stood[l] += down;
                    slid[l] = down ? slid[l] + abs(now.x - before[l].x) : 0;
                    assert(slid[l] < 0.05f, text(speed, " ", step, " ", slid));
                    // Between two of the clip's 30 poses a second a leg swings on a bow, and 12 / 30 yards of it are 0.02 deep at a leg of a yard
                    assert(now.z > ground - (speed > 10 ? 0.035f : 0.015f), text(speed, " ", step, " ", now));
                }
                before[l] = now;
            }
        }
        foreach (l; 0 .. 2)                 // a foot is down for 60% of a walk, 28 of a run and 20 of the fastest one, less the pictures at both ends
            assert(stood[l] > 379 * 0.14f, text(speed, stood));
    }
}

unittest // A wind-up ends in its strong shape and holds it for the last 100 ms, for a cast of 600, 1000 and 1500 ms
{
    import engine.client.view.motiontables : windShare;
    auto rows = Rows.load();
    auto fighter = rows.body_(puncher);
    int wound;
    foreach (ref row; rows.looks.spellMotions)
        if (row.aimMarker == AimMarker.end)
        {
            wound++;
            foreach (cast_; [600, 1000, 1500])
            {
                auto animator = bodyOf(fighter);
                Showing unit;
                animator.act(row.aim);
                Mat4[] at, last;
                foreach (ms; 0 .. cast_)
                {
                    animator.advance(unit, 0.001f);
                    animator.windTo(row.aim, windShare(float(ms) / cast_, cast_ - ms));
                    assert(animator.shows(row.aim));
                    animator.show(unit, at);
                    if (ms > cast_ - 98)
                        foreach (i, ref bone; fighter.bones)
                            assert(length(at[i].transformPoint(bone.pivot) - last[i].transformPoint(bone.pivot)) < 2e-3);
                    last = at.dup;
                }
            }
        }
    assert(wound == 5);
}

unittest // Weight and heat leave both feet where they are, and so does a blow but for the foot that catches it
{
    auto rows = Rows.load();
    auto fighter = rows.body_(puncher);
    const legs = Legs(fighter.bones);
    auto animator = bodyOf(fighter);
    Showing unit;
    animator.advance(unit, 0.1f);
    Mat4[] plain, bent;
    animator.show(unit, plain);
    void check(const Bend bend)
    {
        animator.show(unit, bent, bend);
        foreach (chain; legs.chains)
        {
            const pivot = fighter.bones[chain[2]].pivot;
            const step = bend.steps[fighter.bones[chain[0]].pivot.y > 0 ? 0 : 1];
            assert(length(bent[chain[2]].transformPoint(pivot) - plain[chain[2]].transformPoint(pivot) - step) < 2e-3, text(bend));
        }
    }
    foreach (ref row; rows.looks.classBearings)
    {
        Bearing one = {row: &row};
        Showing runs = {velocity: Vec3(8.5f, 0, 0)};
        foreach (step; 0 .. 60)
        {
            one.advance(step < 30 ? runs : unit, false, 1.0f / 60);
            Bend bend;
            one.add(bend, 0);
            check(bend);
            assert(length(bend.sway) < 0.17f);      // it stays inside its place
        }
    }
    int forces;
    foreach (ref row; rows.looks.hitReactions)
        foreach (from; [From.front, From.left, From.back, From.right])
        {
            Reaction one;
            forces += one.start((&row)[0 .. 1], row.force == Force.thrown, true, 100, from, unit, 0) !is null;
            foreach (_; 0 .. 60)
            {
                one.advance(unit, 0, 1.0f / 60);
                check(one.now);
                assert(length(one.now.sway) < 0.17f);
            }
        }
    assert(forces == 12);
}

unittest // The rows: under 5% light, from 5% heavy, and every throw a throw. Over after 0.2 and 0.4 s
{
    import engine.client.view.reaction : reactionTo;
    auto rows = Rows.load().looks.hitReactions;
    assert(rows.length == 3);
    Force of(bool throws, bool critical, float share, float since) => rows[reactionTo(rows, throws, critical, share, since)].force;
    assert(of(false, false, 4.99, 9999) == Force.light && of(false, false, 5, 9999) == Force.heavy && of(false, true, 0.1, 9999) == Force.heavy);
    assert(of(true, false, 0, 0) == Force.thrown && of(false, true, 50, 799) == Force.light);
    foreach (ref row; rows)
        if (row.force != Force.thrown)
            assert(row.riseMs + row.holdMs + row.fallMs == (row.force == Force.light ? 200 : 400));
}

unittest // The same fight with all of this and with none of it: at every step all that the rules know is the same to the bit
{
    import engine.apps.studio.screen : hudOf, looksOf;
    import engine.apps.studio.sound : soundsOf;
    import engine.apps.studio.test.tooltips : testFonts;
    import engine.assets.sound : SoundData;
    import engine.audio.mixer : Mixer;
    import engine.client.speaker : Speaker;
    import engine.core.random : Random;
    import engine.game.mapdata : buildCollision, MapTables;
    import engine.game.minds : mindOf;
    import engine.game.rules : Rules;
    import engine.game.world : World;

    const content = Content.named("../..", "free");
    auto rows = Rows.load();
    const rules = new Rules(content.load!Tables);
    Place place = {collision: buildCollision(content.at.load!MapTables)};
    Fight fight(bool all)
    {
        Side[] sides;
        foreach (class_; [puncher, blade])
            sides ~= Side(rows.body_(class_, all), class_, barOf(rows.looks, class_));
        auto hud = hudOf(rows.looks, content);
        hud.resize(1280, 768, testFonts(rows.looks));
        auto speaker = new Speaker(new Mixer, rows.looks.sounds, rows.looks.soundGroups, new SoundData[][](rows.looks.sounds.length));
        auto visuals = visualsOf(rows.looks);
        if (!all)
            visuals.bearings = null;
        return new Fight(&place, rules, sides, spellNamesIn(content, rows.looks), Vec3(-5, -3, 0),
            () => all ? new Stage(rows.looks.weaponMotions, rows.looks.spellMotions, rows.looks.bodyStrains, rows.looks.hitReactions)
                : new Stage(rows.looks.weaponMotions, rows.looks.spellMotions), looksOf(rows.looks), hud, rows.looks.marks[0].picture,
            soundsOf(rows.looks), speaker, null, visuals, 1, [mindOf(rows.looks, blade, rules, Random(7))]);
    }
    auto with_ = fight(true), without = fight(false);
    int lost;
    bool bends;
    foreach (step; 0 .. 60 * 40)
    {
        foreach (one; [with_, without])
        {
            void press(Key key, bool down)
            {
                InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: key};
                one.handle(event);
            }
            if (step % 30 == 0)
                press(Key.tab, true);
            if (step % 20 == 0)
                press([Key.digit1, Key.digit3, Key.digit2, Key.digit4][step / 20 % 4], true);
            if (step % 240 == 60 || step % 240 == 130)
                press(Key.w, step % 240 == 60);
            one.advance(1.0 / 60, [1280, 768]);
        }
        const World a = with_.play.world, b = without.play.world;
        assert(a.units.length == b.units.length);
        foreach (i, ref unit; a.units)
        {
            const other = &b.units[i];
            assert(unit.health == other.health && unit.body_ == other.body_ && unit.alive == other.alive && unit.powers == other.powers, text(step));
            assert(unit.auras.length == other.auras.length && unit.cast_ == other.cast_, text(step));
            lost += unit.health < unit.stat(Stat.maxHealth);
        }
        bends = bends || with_.bendOf(second).any && !without.bendOf(second).any;
    }
    assert(lost > 100 && bends);
}
