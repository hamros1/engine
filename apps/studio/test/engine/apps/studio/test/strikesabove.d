/// A strike takes no joint below the ground, unless it is a blow into the ground. On every body, with the real rows, timed as in the game.
module engine.apps.studio.test.strikesabove;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.effects : bodyOf;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.animator : Showing;
import engine.client.view.bodystrain : BodyStrain, Effort, Strains;
import engine.client.view.motions : Motion;
import engine.core.math : Mat4;
import engine.game.defs : SpellId, Tables;
import engine.scene.frame : Fill;
import std.algorithm : any, min;
import std.conv : text;

unittest // What the clip does by itself does not count: with some a toe dips for a moment. Only the bend is measured, for 1.6 s, which is longer than any
{
    enum float slight = 0.05f;                              // yards, less than a hand is thick
    const content = Content.named("../..", "free");
    const rules = content.load!Tables;
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    const strains = Strains(looks.bodyStrains);
    auto meshes = new Meshes(content.files);
    bool[uint] above, below;
    string wrong;
    foreach (ref row; scene.bodies)
    {
        if (row.look)
            continue;
        auto fighter = assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, scene.classMotions);
        foreach (ref motion; looks.spellMotions)
            foreach (ref spell; rules.spells)
            {
                const strike = strains.find(spell.id, Effort.strike);
                if (spell.id != motion.spell || motion.launch == Motion.idle || !strike
                    || !rules.classSpells.any!((ref const one) => one.class_ == row.class_ && (one.spell == spell.id || spell.formOf && one.spell == spell.formOf)))
                    continue;
                auto animator = bodyOf(fighter);
                BodyStrain strain;
                Showing unit = {atEase: row.stance};
                foreach (_; 0 .. 60)
                    animator.advance(unit, 1.0f / 60);
                strain.strikes(strike, animator.act(motion.launch, 1, strains.snap(spell.id), true));
                float lowest(const Mat4[] at)
                {
                    float z = float.infinity;
                    foreach (i, ref bone; fighter.bones)
                        if (bone.parent >= 0)               // nothing hangs on the root but the hips
                            z = min(z, at[i].transformPoint(bone.pivot).z);
                    return z;
                }
                Mat4[] plain, bent;
                float worst = 0;
                foreach (_; 0 .. 96)
                {
                    animator.advance(unit, 1.0f / 60);
                    strain.advance(unit, animator.strikes, 1.0f / 60);
                    animator.show(unit, plain);
                    animator.show(unit, bent, strain.bend);
                    worst = min(worst, lowest(bent) - min(0, lowest(plain)));
                }
                if (worst < -slight)
                    below[spell.id.value] = true;
                else
                    above[spell.id.value] = true;
                if (worst < -slight && !intoGround(spell.id))
                    wrong ~= text("class ", row.class_.value, ", spell ", spell.id.value, " goes ", -worst, " yards below the ground\n");
            }
    }
    assert(!wrong.length, wrong);
    assert(below.length == 3 && above.length > 60, text(below, " ", above.length));
}

/// Gravity digs its hand into the earth. The second Meteor and the chambered Pile Bunker break the ground around whoever strikes.
private bool intoGround(SpellId spell)
{
    return spell.value == 252 || spell.value == 374 || spell.value == 385;
}
