/// Check contact ownership and the actual geometry submitted to the effect pass.
module engine.apps.studio.test.surfaces;

import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.client.view.effects : drawEffects;
import engine.client.view.shapes : bodyShape;
import engine.client.view.states : State;
import engine.client.view.sweep : sweep;
import engine.client.view.visuals : Kind, Point, Visual;
import engine.core.input : Key;
import engine.core.math : cross, dot, length, Vec3;
import engine.game.defs : ClassId, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.scene.effects : drawnSolid, Triangles;
import engine.scene.frame : Frame;
import std.algorithm : any, filter, find;
import std.array : array;
import std.math : abs;

private enum melee = ClassId(3), caster = ClassId(4);
private enum first = UnitId(1), second = UnitId(2), slash = SpellId(53);

unittest // No result, or no answer at all. The new strike owns its own hit in either case.
{
    foreach (confirmed; [false, true])
    {
        auto pair = new Pair(false, melee, caster, 2, "free");
        auto fx = pair.windows[0].visuals;
        const launched = CastLaunched(first, slash, second);
        fx.press(first, slash, 1);
        if (confirmed)
            assert(fx.launch(launched, true));
        pair.run(60);
        fx.press(first, slash, 2);
        assert(fx.launch(launched, true));
        assert(fx.defer(SpellLanded(first, second, slash, Outcome.hit)));
        // At 30 Hz the hit on frame 7.45 is 248 ms into the clip, which goes twice as fast.
        pair.run(7);
        assert(!fx.active.any!(v => v.row.kind == Kind.flash));
        pair.run(1);
        assert(fx.active.any!(v => v.row.kind == Kind.flash && v.age == 0));
        pair.run(8);
        assert(!fx.active.length);
    }
}

unittest // Four interior samples per span, two strips with two triangles each. Only the rim is torn.
{
    const tables = visualsOf(Content.named("../..", "free").load!LookTables);
    int arcs;
    foreach (ref row; tables.effects)
        if (row.kind == Kind.sweep)
        {
            ++arcs;
            Visual v = {row: &row};
            v.hands = [Vec3.init, Vec3.init, Vec3.init];
            v.path = [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(-1, 0, 0)];
            Triangles vertices;
            sweep(vertices, v, 1);
            assert(vertices.length == 2 * 5 * 2 * 2 * 3);
            assert(vertices[0].colour.w == 0 && vertices[$ - 1].colour.w == 1);
            assert(vertices[$ - 1].position == v.path[$ - 1]);
            assert(abs(length(vertices[59].position) - (row.ragged ? 1 - row.width / 2 : 1)) < 0.0001f);
            // At 2/5 the cubic is (0.6, 0.496), projected back to a one-yard blade.
            const rim = vertices[23].position;
            assert(abs(length(rim) - 1) < 0.0001f && abs(rim.y / rim.x - 0.496f / 0.6f) < 0.0001f);
        }
    assert(arcs == 4);          // Cut, Execute and Hundred Cuts have a blade of light instead
}

unittest // Full light between ticks, 1.5 times the light and 1.2 times the size for 200 ms.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    pair.key(1, Key.tab);
    pair.key(1, Key.digit2);
    pair.run(30);
    auto fx = pair.windows[0].visuals;
    Frame frame;
    pair.windows[0].show(frame, null, 16f / 9);
    const points = fx.points[0];
    auto world = pair.connections[0].view.world;
    fx.states.pulse(Damaged(second, first, SpellId(58)));
    fx.states.advance(world, 0);
    foreach (elapsed; [0.199f, 0.002f])
    {
        fx.states.advance(world, elapsed);
        Triangles vertices;
        bodyShape(vertices, fx.states.items.find!(s => s.spell == SpellId(58))[0], points);
        const lit = elapsed == 0.199f;
        assert(abs(length(vertices[5].position - points.chest) - (lit ? 0.54f : 0.45f)) < 0.0001f);
        assert(vertices[5].colour.z == (lit ? 1.5f : 1));
    }
}

unittest // Two bodies, four shapes. Cull faces before blending, even while the plates fly in.
{
    auto pair = new Pair(false, melee, caster, 3, "free");
    foreach (i; 0 .. 2)
        pair.key(i, Key.digit6);
    pair.run(22);
    Frame frame;
    pair.windows[0].show(frame, null, 16f / 9);
    auto fx = pair.windows[0].visuals;
    fx.states.items = fx.states.items.filter!(s => s.spell.value != 0).array;   // without Strain and growths
    assert(fx.states.items.length == 2);
    auto camera = frame.camera;
    camera.position = fx.points[0].chest - Vec3(4, 0, 0);
    camera.yaw = camera.pitch = 0;
    const tables = visualsOf(Content.named("../..", "free").load!LookTables);
    foreach (ref row; tables.effects)
        if (row.kind == Kind.tendrils && row.point == Point.feet && row.riseMs == 120)
            foreach (id; [first, second])
            {
                State coil = {row: &row, age: 150, target: id};
                fx.states.items ~= coil;
            }
    assert(fx.states.items.length == 4); // two shields and two coils around the shins
    Triangles vertices, all;
    drawEffects(vertices, fx, camera);
    assert(vertices.length > 2 * 10 * 18 && vertices.length < 2 * (2790 + 180));
    bool other;
    for (size_t i; i < vertices.length; i += 3)
    {
        const a = vertices[i].position, b = vertices[i + 1].position, c = vertices[i + 2].position;
        assert(dot(cross(b - a, c - a), camera.position - a) > 0);
        const far = dot(a - fx.points[0].chest, camera.forward) > 1.5f;
        if (!i)
            assert(far);
        if (far)
            assert(!other);
        else
            other = true;
    }
    assert(other);
    // Launch a flash on the nearer body. Its whole star, from 7 to 11 points in two layers, must follow the plates.
    foreach (ref row; tables.effects)
        if (row.kind == Kind.flash && row.startSize == 0.52f)
            fx.active ~= Visual(&row, first, second);
    drawEffects(all, fx, camera);
    const star = all.length - vertices.length, points = star / (2 * 2 * 6);
    assert(star % (2 * 2 * 6) == 0 && points >= 7 && points <= 11);
    assert(all[0 .. vertices.length] == vertices);
    assert(all[vertices.length].colour.w == drawnSolid);
}

unittest // An absent hand attachment omits just that shoulder, upper arm and forearm.
{
    import engine.apps.studio.scenery : SceneryTables;
    import engine.assets.cooked : readMesh;
    import engine.client.view.fitting : Fit;
    import engine.formats.armour : Point;
    const content = Content.named("../..", "free");
    const scene = content.load!SceneryTables;
    auto mesh = readMesh(content.files.read(scene.bodies[2].mesh));
    assert(mesh.model.attachments.length == 2);
    mesh.model.attachments = mesh.model.attachments[0 .. 1];
    Fit fit;
    fit.measure(mesh.bones, mesh.model, null, [Point.rightHand, Point.leftHand]);
    assert(fit.plates.length == 7);
}
