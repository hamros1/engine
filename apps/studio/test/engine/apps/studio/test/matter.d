/// Every loose piece that the real rows ask for, at every age: numbers only, and not too many.
module engine.apps.studio.test.matter;

import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.view.matter;
import engine.core.math : Vec3;
import engine.scene.frame : Camera;
import std.conv : text;
import std.math : isFinite;

unittest
{
    const looks = Content.named("../..", "free").load!LookTables;
    int seen;
    foreach (ref row; looks.kitEffects)
    {
        if (!row.kind.isMatter)
            continue;
        ++seen;
        foreach (n; 0 .. 11)
        {
            Matter one = {camera: Camera(Vec3(-10, 0, 3))};
            one.standing(row, Vec3(1, 2, 1), Vec3(1, 2, 0), n / 10f, 1, 1 - n / 10f, n * 0.37f);
            if (row.durationMs)
                one.bursting(row, Burst(Vec3(1, 2, 1), Vec3(1, 0, 0), 0, row.durationMs * n / 10f));
            assert(one.solid.length + one.loose.length < 30_000, text(row.kind));
            foreach (ref v; one.solid ~ one.loose)
                assert(isFinite(v.position.x + v.position.y + v.position.z + v.colour.x + v.colour.w), text(row.kind, " ", n));
        }
    }
    assert(seen > 30);
}
