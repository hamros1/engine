/// Every loose piece that the real rows ask for, at every age: numbers only, and not too many.
module engine.apps.studio.test.matter;

import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.view.matter;
import engine.core.math : Mat4, Vec3;
import engine.scene.frame : AssetId, Camera, Instance;
import std.conv : text;
import std.math : isClose, isFinite;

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

unittest // The psychic's ghost: the body and the blade that it held, in the edge colour of the row, 0.6 of it at first and 0.3 at half of its 600 ms.
{
    import engine.client.view.attachments : Points;
    import engine.client.view.kits : Kind;

    const looks = Content.named("../..", "free").load!LookTables;
    const(Instance)[] echoes;
    const Mat4[1] pose = [Mat4.transform(Vec3(0, 0, 1))];
    Points left = {drawn: [Instance(AssetId(1), Mat4.transform(Vec3(5, 0, 0)), null, null, pose[], true, true), Instance(AssetId(2))]};
    foreach (ref row; looks.kitEffects)
        if (row.kind == Kind.afterimage && row.colour == Vec3(235, 245, 255) && row.durationMs == 600)
            foreach (age; [0, 300, 600])
            {
                Matter one = {echoes: &echoes};
                Burst burst = {age: age, body_: &left};
                one.bursting(row, burst);
                assert(!one.solid.length && !one.loose.length);
            }
    assert(echoes.length == 4, text(echoes.length));        // nothing at its end
    assert(echoes[0].model == AssetId(1) && echoes[1].model == AssetId(2) && echoes[0].bones == pose[]);
    assert(echoes[0].place.transformPoint(Vec3.init) == Vec3(5, 0, 0));
    assert(echoes[0].person && !echoes[0].white && !echoes[0].veiled);
    assert(isClose(echoes[0].echo.x, 150 / 255.0, 1e-5) && isClose(echoes[0].echo.z, 215 / 255.0, 1e-5) && isClose(echoes[0].echo.w, 0.6, 1e-5) && isClose(echoes[2].echo.w, 0.3, 1e-5), text(echoes[0].echo, echoes[2].echo));
}
