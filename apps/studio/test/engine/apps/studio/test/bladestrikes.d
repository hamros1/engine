/// The blade of light in the strikes as the body does them, and on what the village is made of. The real rows, timed as in the game.
module engine.apps.studio.test.bladestrikes;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.effects : bodyOf;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.active : Visual;
import engine.client.view.animator : Showing;
import engine.client.view.attachments : Points, pointsOf;
import engine.client.view.bladelight : gather;
import engine.client.view.bodystrain : BodyStrain, Effort, Strains;
import engine.client.view.kits : Kind, KitEffectDef;
import engine.client.view.scars : burn;
import engine.core.math : length, Mat4, Vec3;
import engine.game.collision : CollisionMap, Triangle;
import engine.game.defs : ClassId;
import engine.game.mapdata : buildCollision, MapTables;
import engine.scene.frame : Fill;
import std.algorithm : filter, find;
import std.array : front;
import std.conv : text;
import std.math : abs;

unittest // While the light of a strike is gathered, the hand and the light stay above the ground, and Cut and Execute burn a cut into the floor: 0.05 over it, no longer than its row
// says, and at least half as long. For both, the body sank deeper until 26 December 2026, and the hand of Execute went into the floor
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    const strains = Strains(looks.bodyStrains);
    const row = scene.bodies.find!(row => row.class_ == ClassId(8) && !row.look).front;
    auto fighter = assemble(new Meshes(content.files), looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, scene.classMotions);
    const place = fighter.placeAt(Vec3(0, 0, 0), 0, fighter.size);
    Triangle one = {a: Vec3(-20, -20, 0), b: Vec3(20, -20, 0), c: Vec3(20, 20, 0)}, other = {a: Vec3(-20, -20, 0), b: Vec3(20, 20, 0), c: Vec3(-20, 20, 0)};
    const floor = new CollisionMap([one, other], []);
    uint fans, scars;
    foreach (ref shown; looks.spellVisuals.filter!(row => row.launch))
        foreach (ref effect; looks.kitEffects.filter!(row => row.kit == shown.launch && (row.kind == Kind.fan || row.kind == Kind.scar)))
        {
            auto animator = bodyOf(fighter);
            BodyStrain strain;
            Showing unit = {atEase: row.stance};
            foreach (_; 0 .. 60)
                animator.advance(unit, 1.0f / 60);
            const motion = looks.spellMotions.find!(row => row.spell == shown.spell).front;
            strain.strikes(strains.find(shown.spell, Effort.strike), animator.act(motion.launch, 1, strains.snap(shown.spell), true));
            Visual v = {row: &effect};
            Mat4[] bones;
            for (; v.age <= effect.riseMs; v.age += 1000f / 60)
            {
                animator.advance(unit, 1.0f / 60);
                strain.advance(unit, animator.strikes, 1.0f / 60);
                animator.show(unit, bones, strain.bend);
                const body_ = pointsOf(fighter.bones, fighter.attachments, fighter.handPoints[0], fighter.handPoints[1], fighter.bladeBone, fighter.bladeTip, place, bones);
                assert(body_.hand.z > 0, text(effect.id, " ", v.age, " ", body_.hand));
                if (effect.kind == Kind.fan)
                    gather(v, body_);
                else
                    burn(v, body_, floor);
            }
            float run = 0;
            foreach (i, at; v.path)
            {
                assert(effect.kind == Kind.fan ? at.z > 0 : abs(at.z - 0.05f) < 1e-3f, text(effect.id, " ", at));
                run += i ? length(at - v.path[i - 1]) : 0;
            }
            assert(run > effect.trailLength / 2 && (effect.kind == Kind.fan || run < effect.trailLength + 1e-3f), text(effect.id, " ", run));
            (effect.kind == Kind.fan ? fans : scars)++;
        }
    assert(fans == 3 && scars == 2, text(fans, " ", scars));
}

unittest // A cut lies on what is drawn. The rail of the village's bridge is solid up to 2.9 along its whole length, and drawn up to 2.85 in the middle but only 1.6 at its foot.
// In the middle, at 2.7, the cut is in the handrail, whose face is at 2.25, 0.05 before it. At the foot, at 2.2, it goes over the rail and down to the ground behind, at 1.5 and 1.2 more
{
    const map = buildCollision(Content.named("../..", "free").at("tomoshibi").load!MapTables);
    KitEffectDef row = {length: 1.5, travel: 1.2, riseMs: 200, durationMs: 1000};
    Vec3 cutFrom(Vec3 chest)
    {
        Visual v = {row: &row};
        const Points body_ = {hand: chest, chest: chest, head: chest, feet: chest - Vec3(0, 0, 1.3), ahead: Vec3(0, -1, 0)};
        burn(v, body_, map);
        assert(v.path.length == 1);
        return v.path[0];
    }
    const middle = cutFrom(Vec3(-12, 0, 2.7)), foot = cutFrom(Vec3(-18.4, 0, 2.2));
    assert(length(middle - Vec3(-12, -2.2, 2.7)) < 2e-3, text(middle));
    assert(length(foot - Vec3(-18.4, -2.7, 0.05)) < 2e-3, text(foot));
}
