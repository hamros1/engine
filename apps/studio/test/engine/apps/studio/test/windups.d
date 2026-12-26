/// While somebody winds up, no joint of their body goes below the ground, on every body and with the real rows.
module engine.apps.studio.test.windups;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.effects : bodyOf;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.animator : Showing;
import engine.client.view.bodystrain : BodyStrain, Effort, Strains;
import engine.client.view.motiontables : windShare;
import engine.client.view.stage : AimMarker;
import engine.core.math : Mat4;
import engine.game.defs : SpellId, Tables;
import engine.scene.frame : Fill;
import std.algorithm : any;
import std.conv : text;

unittest // Feet, knees, hands and head, from the moment in which the clip has taken over from standing, 150 ms, until the end of the cast
{
    const content = Content.named("../..", "free");
    const rules = content.load!Tables;
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    const strains = Strains(looks.bodyStrains);
    auto meshes = new Meshes(content.files);
    bool[SpellId] wound;
    foreach (ref row; scene.bodies)
    {
        if (row.look)
            continue;
        auto fighter = assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, scene.classMotions);
        foreach (ref motion; looks.spellMotions)
            foreach (ref spell; rules.spells)
            {
                if (spell.id != motion.spell || !spell.castMs || !motion.aim
                    || !rules.classSpells.any!((ref const one) => one.class_ == row.class_ && (one.spell == spell.id || spell.formOf && one.spell == spell.formOf)))
                    continue;
                const wind = strains.find(spell.id, Effort.windUp);
                auto animator = bodyOf(fighter);
                BodyStrain strain;
                Showing unit = {atEase: row.stance};
                foreach (_; 0 .. 60)
                    animator.advance(unit, 1.0f / 60);
                if (motion.aimMarker == AimMarker.swing)
                    animator.aimAtMarker(motion.aim);
                else
                    animator.act(motion.aim);
                Mat4[] at;
                foreach (step; 1 .. spell.castMs * 60 / 1000 + 1)
                {
                    const ms = step * 1000 / 60, progress = float(ms) / spell.castMs;
                    strain.tense(wind, progress);
                    if (motion.aimMarker == AimMarker.end)
                        animator.windTo(motion.aim, windShare(progress, spell.castMs - ms));
                    animator.advance(unit, 1.0f / 60);
                    strain.advance(unit, [0, 0], 1.0f / 60);
                    if (ms <= 150)
                        continue;
                    animator.show(unit, at, strain.bend);
                    foreach (i, ref bone; fighter.bones)
                        if (bone.parent >= 0)               // the root is where the unit stands, and nothing hangs on it but the hips
                        {
                            const height = at[i].transformPoint(bone.pivot).z;
                            assert(height >= 0, text("class ", row.class_, ", spell ", spell.id, " at ", ms, " ms, bone ", i, ": ", height));
                        }
                }
                if (wind)
                    wound[spell.id] = true;
            }
    }
    assert(SpellId(131) in wound && SpellId(314) in wound && SpellId(72) in wound && wound.length >= 18, text(wound.length));
}
