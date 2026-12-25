/// Every arena has room for whole sides: whoever comes stands on the ground, beside the others and in nothing.
module engine.apps.server.test.arenas;

import engine.apps.server.house : plansOf;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.game.collision : Capsule;
import engine.game.defs : Tables;
import engine.game.rules : Rules;
import engine.server.areamaker : beside;
import engine.server.arearows : AreaEntry;
import std.algorithm : canFind;
import std.conv : text;

unittest
{
    foreach (set; ["", "free"])
    {
        const content = Content.named("../..", set);
        const movement = new Rules(content.load!Tables).movement;
        uint[] sizes, rated;
        foreach (ref plan; plansOf(content))
        {
            if (plan.kind.entry != AreaEntry.queue)
                continue;
            (plan.kind.rated ? rated : sizes) ~= plan.area.perSide;
            Vec3[] taken;
            foreach (start; plan.starts)
                foreach (i; 0 .. plan.area.perSide)
                {
                    const place = beside(start, i).position;
                    const ground = plan.map.below(place + Vec3(0, 0, 1), movement.bodyRadius, 2);
                    assert(ground.found, text(set, " ", plan.area.id.value, " ", place));
                    assert(!plan.map.deepest(Capsule(place + Vec3(0, 0, 0.05f), movement.bodyRadius, movement.bodyHeight)).depth > 0, text(set, " ", plan.area.id.value, " ", place));
                    foreach (other; taken)
                        assert(length(place - other) > 2 * movement.bodyRadius);
                    taken ~= place;
                }
        }
        assert(sizes == [1, 2, 3, 5, 6] && rated == [2, 3, 5], text(sizes, rated));       // one against one and the point are only for practice
    }
}
