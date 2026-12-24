/// The tables that are rehearsed with: the first set of data/content_sets.txt.
module engine.apps.rehearse.files;

import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.defs : Tables;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.server.arearows : AreaPlan, AreaTables;
import engine.server.parties : PartyRulesDef, PartyTables;

Tables baseline(string root)
{
    return Content.named(root).load!Tables;
}

PartyRulesDef partyRules(string root)
{
    return Content.named(root).load!PartyTables.partyRules[0];
}

MapTables smallArena(string root)
{
    return Content.named(root).at.load!MapTables;
}

/// The first area of the rows, with everybody within melee reach. Whoever has another number of sides than two stands where nobody sees them.
AreaPlan meleePlan(string root, uint perSide, size_t sides, bool pool)
{
    const places = smallArena(root);
    auto rows = Content.named(root).load!AreaTables;
    auto left = standingAt(places, "blue"), right = standingAt(places, "red");
    if (pool)
        left.position = Vec3(-1.5f, -20, -2.2f);          // small_arena pool, 1.9 yards below the surface
    right.position = left.position + Vec3(3, 0, 0);     // within melee reach
    auto plan = AreaPlan(rows.areas[0], rows.kinds[0], buildCollision(places), [left, right]);
    plan.area.perSide = perSide;
    plan.kind.startMs = 0;                              // nobody counts down
    foreach (i; 2 .. sides)
    {
        // The real sight distance exceeds the arena. Put an observer just outside it.
        auto observer = left;
        observer.position.x -= plan.kind.sight + 0.3f;
        plan.starts = plan.starts ~ observer;
    }
    return plan;
}
