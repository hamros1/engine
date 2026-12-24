/// Units that begin with passives of their own, as an offer or a talent would give them. For the tests of those.
module engine.apps.studio.test.given;

import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.defs;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.unit;
import engine.game.world : World;
import std.math : PI;

/// As duel in livingweapon.d: three yards apart on the court, face to face.
package World given(ClassId attacker, const SpellId[] his, ClassId target, const SpellId[] theirs = null)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto world = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 1);
    world.spawn(attacker, 80, 0, Body(Vec3(-3, -3, 0), 0), his);
    world.spawn(target, 80, 1, Body(Vec3(0, -3, 0), PI), theirs);
    return world;
}

package bool has(const World w, UnitId who, SpellId spell)
{
    import std.algorithm : any;
    return w.unit(who).auras.any!(a => a.spell == spell);
}

package E[] eventsOf(E)(World world)
{
    import std.sumtype : match;
    E[] found;
    foreach (ref event; world.events)
        event.match!((ref E it) { found ~= it; }, (ref _) {});
    return found;
}
