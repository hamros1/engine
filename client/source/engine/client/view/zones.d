/// Places on the ground: a line that fills until it goes off, and pieces to pick up or tread on. Only a picture, the rules are in game.zones.
module engine.client.view.zones;

import engine.client.view.attachments : Points;
import engine.client.view.eclipse : Eclipse;
import engine.client.view.kits : KitEffectDef, VisualTables, ZoneLookDef;
import engine.client.view.drawn : drift, strip;
import engine.client.view.matter : isMatter, Matter;
import engine.client.view.outbreak : breakOut, lastsMs, scattered;
import engine.client.view.shapes : crystal, cut;
import engine.client.view.visuals : Kind, Visuals;
import engine.core.math : length, lerp, normalized, Vec2, Vec3, Vec4;
import engine.core.time : fromMs, Ticks;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events : CastLaunched;
import engine.game.space : stretchOf;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.game.zones : beside, Zone;
import engine.protocol.duels : watchedZones;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera, Instance;
import std.algorithm : canFind, filter, max, min, remove;
import std.array : array;
import std.math : ceil, cos, PI, sin, sqrt;

// All of these are ours.
private enum lanes = 5;                 /// lines along a line. Each ends where the caster's sight does
private enum float lift = 0.05f;        /// yards over the ground
private enum float rim = 0.12f;         /// yards, of the bright edge
private enum float fadeSeconds = 0.18f;
private enum float dashSeconds = 0.3f;  /// so long an image runs along a line that strikes at its end
private enum Vec4 pale = Vec4(0.80f, 0.79f, 0.75f, 1);     /// of whoever only looks on
private enum float hurrySeconds = 2;    /// so long before its end a piece begins to blink

private struct Shown
{
    Zone zone;
    Vec3[lanes][] rows;                 /// of a line: the ground across it, a yard apart
    size_t[lanes] clear;                /// rows that the caster can see
    float gone = 0;                     /// seconds since it went
    bool there = true;
    Points[] owner;                     /// one: how whoever laid it down stood then
    bool struck;                        /// it went because it had come to its end
    float stays = 0;                    /// seconds that what breaks out of the ground then needs
}

final class GroundZones
{
    private Shown[] shown;
    private float clock = 0;
    private Matter matter;
    private Triangles vertices, crystals;       /// of one picture, always in the same memory
    Eclipse eclipse;

    void advance(const World world, float seconds, UnitId own = UnitId.init)
    {
        clock += seconds;
        eclipse.advance(world, seconds, own);
        foreach (ref one; shown)
        {
            one.there = false;
            foreach (ref zone; world.zones)
                if (zone.id == one.zone.id)
                {
                    one.zone = zone;
                    one.there = true;
                }
            if (!one.there)
            {
                if (!one.gone)
                    one.struck = one.zone.ends <= world.now;
                one.gone += seconds;
            }
        }
        shown = shown.remove!(one => one.gone > max(one.struck ? one.stays : 0, one.rows.length && world.rules.zone(one.zone.def).endSpell ? dashSeconds : fadeSeconds));
        foreach (ref zone; world.zones)
            if (!shown.canFind!(one => one.zone.id == zone.id))
                shown ~= surveyed(world, zone);
    }

    /// What fires along a line flies along it, whether somebody stands there or not.
    void launched(Visuals visuals, const CastLaunched done, const World world)
    {
        foreach (ref one; shown)
        {
            const def = world.rules.zone(one.zone.def);
            if (one.zone.owner != done.caster || def.spell != done.spell || def.shape != ZoneShape.line)
                continue;
            const last = one.clear[lanes / 2];
            foreach (ref v; visuals.active)
                if (v.owner == done.caster && v.row.kind == Kind.ray && !v.aimed && !v.age)
                {
                    v.aimed = true;
                    v.end = one.rows[last ? last - 1 : 0][lanes / 2] + Vec3(0, 0, world.rules.movement.bodyHeight / 2);
                }
        }
    }

    void draw(ref Triangles to, const World world, UnitId own, const VisualTables tables, const Visuals visuals, const Camera camera, Vec4 friendly, Vec4 hostile, const(Instance)[]* echoes = null)
    {
        vertices.clear();
        crystals.clear();
        matter.begin(camera, echoes);
        const side = world.unit(own).side;
        const feet = world.unit(own).body_.position;
        eclipse.draw(vertices, world, side, friendly, hostile);
        foreach (ref one; shown)
        {
            const def = world.rules.zone(one.zone.def);
            const beside = world.mode && one.zone.id >= watchedZones;       // it reaches nobody who fights here
            const colour = beside ? pale : one.zone.side == side ? friendly : hostile;
            const alpha = max(0, 1 - one.gone / fadeSeconds) * (beside ? 0.5f : 1);
            const total = (one.zone.ends - one.zone.begins).count;
            const share = total > 0 ? min(1f, float((world.now - one.zone.begins).count) / total) : 1;
            if (!one.owner.length && one.zone.owner)
            {
                one.owner = [visuals.points[one.zone.owner.value - 1]];
                one.owner[0].pose = null;
                one.owner[0].plates = null;
            }
            images(matter, one, def, tables, colour, alpha, share);
            outbreak(crystals, one, def, tables, camera.position, feet);
            if (def.shape == ZoneShape.line && one.there && comesLater(one.zone, world))
                line(vertices, one, def.width, -1, Vec4(0.75f, 0.45f, 1, 1), alpha * 0.7f);
            else if (def.shape == ZoneShape.line)
                line(vertices, one, def.width, one.there && def.place != ZonePlace.path ? share : 1, colour, alpha);
            else
            {
                const look = tables.zone(def.spell);
                const own_ = look.id && !beside ? Vec4(look.colour.x / 255, look.colour.y / 255, look.colour.z / 255, 1) : colour;
                // A place that takes hold at its end fills up to its edge until then.
                if (def.endSpell)
                    disc(vertices, one.zone.at, def.innerRadius, lerp(def.innerRadius, def.radius, share), own_, alpha * 0.35f);
                piece(vertices, crystals, world, one, def, tables, own_, colour, alpha);
                if (!def.innerRadius)
                    walls(vertices, one, def.radius, look, def.endSpell ? colour : own_, alpha);
            }
        }
        foreach (ref unit; world.units)
            foreach (ref def; world.rules.zonesOf(unit.cast_.spell))
                if (def.shape == ZoneShape.line && !shown.canFind!(one => one.there && one.zone.owner == unit.id && one.zone.def == def.id))
                    follow(vertices, world, unit, def, world.mode && unit.apart ? pale : unit.side == side ? friendly : hostile);
        drift(to, camera, matter.clouds);
        to ~= matter.solid.all;
        to ~= vertices.all;
        cut(to, camera, crystals);
        to ~= matter.loose.all;
    }

    /// What the kit of a place puts there. A line that strikes at its end holds an image of its owner, which then runs along it.
    private void images(ref Matter matter, const ref Shown one, const ref SpellZoneDef def, const VisualTables tables, Vec4 side, float alpha, float share)
    {
        foreach (shape; tables.of(tables.find(def.spell).ground))
            if (shape.kind.isMatter)
            {
                const row = *shape;
                const at = one.zone.at, middle = at + Vec3(0, 0, row.clearance);
                if (def.place == ZonePlace.path)        // all along it
                    foreach (i, ref across; one.rows)
                        matter.standing(row, across[lanes / 2] + Vec3(0, 0, row.clearance), across[lanes / 2], 1, 1, alpha, clock + i);
                else if (row.kind != Kind.afterimage)
                    matter.standing(row, middle, at, share, 1, alpha, clock);
                else if (one.owner.length)
                {
                    Vec3 moved = at - one.owner[0].feet;
                    const runs = one.rows.length && !one.there;
                    if (runs)
                        moved += (one.rows[$ - 1][lanes / 2] - one.rows[0][lanes / 2]) * min(1, one.gone / dashSeconds);
                    matter.standing(row, middle, at, 1, 1, 0, clock);       // its colours
                    matter.silhouette(one.owner[0], moved, runs ? 0.9f : 0.6f + 0.15f * sin(clock * 5));
                }
            }
    }

    /// Rows with a duration in the kit of a place are not there while it waits. They break out all over it when it takes hold.
    private void outbreak(ref Triangles vertices, ref Shown one, const ref SpellZoneDef def, const VisualTables tables, Vec3 eye, Vec3 feet)
    {
        foreach (shape; tables.of(tables.find(def.spell).ground))
        {
            const row = *shape;
            if (row.kind != Kind.crystal || !row.durationMs)
                continue;
            one.stays = max(one.stays, lastsMs(row, one.rows.length ? def.length : def.radius) / 1000);
            if (one.there || !one.struck)
                continue;
            Vec3[] places;
            if (one.rows.length)        // along the line, a little to either side
                foreach (i; 0 .. row.count)
                {
                    const at = min(one.rows.length - 1, cast(size_t)((i + 0.5f) / row.count * one.rows.length)), lane = 1 + (i * 2 + i / 3) % (lanes - 2);
                    if (at < one.clear[lane])
                        places ~= one.rows[at][lane];
                }
            else
                places = scattered(one.zone.at, def.innerRadius, def.radius * 0.96f, row.count);
            // Between the camera and the player they stay low, or nobody sees the fight for them.
            enum float room = 3, low = 0.25f;          // ours, yards and a share
            bool isInView(Vec3 at) { return beside(eye, feet, at) < room; }
            KitEffectDef small = row;
            small.length *= low;
            breakOut(vertices, row, places.filter!(at => !isInView(at)).array, one.zone.at, one.gone * 1000);
            breakOut(vertices, small, places.filter!(at => isInView(at)).array, one.zone.at, one.gone * 1000);
        }
    }

    /// Until the line lies still it follows the target, and is only an outline.
    private void follow(ref Triangles vertices, const World world, const ref Unit caster, const ref SpellZoneDef def, Vec4 colour)
    {
        import std.math : atan2;
        if (!world.exists(caster.cast_.target))
            return;
        const way = world.unit(caster.cast_.target).body_.position - caster.body_.position;
        Zone zone = {def: def.id, owner: caster.id, at: caster.body_.position, facing: atan2(way.y, way.x)};
        const one = surveyed(world, zone);
        line(vertices, one, def.width, 0, colour, 0.35f);
    }

    /// Does the same caster's same spell strike elsewhere before this?
    private static bool comesLater(const Zone zone, const World world)
    {
        foreach (ref other; world.zones)
            if (other.owner == zone.owner && other.def != zone.def && world.rules.zone(other.def).spell == world.rules.zone(zone.def).spell
                && world.rules.zone(zone.def).endSpell && other.ends < zone.ends)
                return true;
        return false;
    }

    private static void line(ref Triangles vertices, const ref Shown one, float width, float share, Vec4 colour, float alpha)
    {
        const inward = rim / (width / (lanes - 1));
        foreach (i; 1 .. one.rows.length)
            foreach (j; 0 .. lanes - 1)
            {
                if (i >= min(one.clear[j], one.clear[j + 1]))
                    continue;
                const a = one.rows[i - 1][j], b = one.rows[i - 1][j + 1], c = one.rows[i][j], d = one.rows[i][j + 1];
                const filled = share * (one.rows.length - 1) >= i;
                if (share >= 0 || i / 2 % 2)        // what comes later is only hatched
                    quad(vertices, a, b, c, d, colour, alpha * (filled ? 0.42f : 0.13f));
                if (j == 0)
                    quad(vertices, a, lerp(a, b, inward), c, lerp(c, d, inward), colour, alpha * 0.9f);
                if (j == lanes - 2)
                    quad(vertices, lerp(b, a, inward), b, lerp(d, c, inward), d, colour, alpha * 0.9f);
            }
    }

    /// Walls, one inside the other, that turn against each other and thin out upwards.
    private void walls(ref Triangles vertices, const ref Shown one, float radius, ZoneLookDef look, Vec4 colour, float alpha)
    {
        enum sides = 24, turning = 5;
        const centre = one.zone.at + Vec3(0, 0, lift);
        foreach (n; 0 .. look.walls)
        {
            const wall = turning - look.walls + n;      // fewer stand further out
            const wide = radius * (wall + 1) / turning, turn = clock * (wall % 2 ? 0.25f : -0.2f) + wall;
            Vec3 around(size_t i, float up)
            {
                const angle = 2 * PI * i / sides + turn, bulge = 1 + 0.06f * sin(5 * (angle - turn) + clock * 1.3f + wall);
                return centre + Vec3(cos(angle), sin(angle), 0) * (wide * bulge * (1 - 0.25f * up)) + Vec3(0, 0, up * look.height);
            }
            enum layers = 3;
            Vec3[layers + 1][sides + 1] places = void;
            foreach (i, ref place; places)
                foreach (layer, ref one_; place)
                    one_ = around(i, float(layer) / layers);
            foreach (i; 0 .. sides)
                foreach (layer; 0 .. layers)
                    quad(vertices, places[i][layer], places[i + 1][layer], places[i][layer + 1], places[i + 1][layer + 1], colour, alpha * 0.2f * (layers - layer) / layers);
        }
    }

    private static void disc(ref Triangles vertices, Vec3 at, float inner, float radius, Vec4 colour, float alpha)
    {
        enum sides = 48;
        const centre = at + Vec3(0, 0, lift);
        Vec3[2][2] places = void;               // of this step and of the one before, inwards and outwards
        foreach (i; 0 .. sides + 1)
        {
            const way = wayRound!sides(i);
            places[i % 2][0] = centre + way * inner;
            places[i % 2][1] = centre + way * radius;
            if (i)
                quad(vertices, places[1 - i % 2][0], places[i % 2][0], places[1 - i % 2][1], places[i % 2][1], colour, alpha);
        }
    }

    private void piece(ref Triangles vertices, ref Triangles crystals, const World world, const ref Shown one, const ref SpellZoneDef def,
        const VisualTables tables, Vec4 inner, Vec4 colour, float alpha)
    {
        enum sides = 48;
        const left = (one.zone.ends - world.now).count, hurries = left < fromMs(cast(uint)(hurrySeconds * 1000)).count;
        const beat = hurries ? 0.55f + 0.45f * sin(clock * 14) : 1;
        const centre = one.zone.at + Vec3(0, 0, lift);
        // Of its own colour inside, so its edge has to say whose it is.
        const wide = inner == colour || !def.endSpell ? rim : 4 * rim;
        Vec3[4][sides + 1] places = void;       // at each step: the two edges, and how far each has a rim
        foreach (i, ref place; places)
        {
            const way = wayRound!sides(i);
            foreach (n, radius; [def.innerRadius, def.radius, def.innerRadius + rim, def.radius - wide])
                place[n] = centre + way * radius;
        }
        foreach (i; 0 .. sides)
        {
            const from = &places[i], to = &places[i + 1];
            quad(vertices, (*from)[0], (*to)[0], (*from)[1], (*to)[1], inner, alpha * beat * (inner == colour ? 0.12f : 0.3f));
            if (def.innerRadius)
                quad(vertices, (*from)[0], (*to)[0], (*from)[2], (*to)[2], colour, alpha * beat * 0.7f);
            quad(vertices, (*from)[3], (*to)[3], (*from)[1], (*to)[1], colour, alpha * beat * (wide > rim ? 1 : 0.7f));
        }
        foreach (shape; tables.of(tables.find(def.spell).ground))
        {
            const row = *shape;
            if (row.kind == Kind.crystal && row.durationMs)
                continue;       // see outbreak
            else if (row.kind == Kind.crystal && row.spread)
            {
                // A whole field, out to so many percent of the place. It breaks out once the place no longer rests.
                const age = float((world.now - one.zone.begins).count) / fromMs(1000).count * 1000 - def.restMs;
                if (def.endSpell || age <= 0)
                    continue;
                foreach (i; 0 .. row.count)
                {
                    const angle = i * 2.39996f, out_ = sqrt((i + 0.5f) / row.count);     // the golden angle leaves no rows
                    const lean = Vec3(cos(angle), sin(angle), 0);
                    const high = min(1, age / max(1u, row.riseMs)) * (0.55f + 0.45f * sin(i * 7.3f) * sin(i * 7.3f));
                    crystal(crystals, row, one.zone.at + lean * (out_ * def.radius * row.spread / 100), normalized(Vec3(0, 0, 1) + Vec3(sin(i * 3.1f), cos(i * 5.7f), 0) * 0.3f), high, 1, alpha);
                }
            }
            else if (row.kind == Kind.crystal)
                foreach (i; 0 .. row.count)
                {
                    // Broken plates that stick in the ground, each leaning its own way.
                    const angle = 2 * PI * i / row.count + one.zone.id;
                    const lean = Vec3(cos(angle), sin(angle), 0);
                    crystal(crystals, row, one.zone.at + lean * (row.width * 0.9f), normalized(Vec3(0, 0, 1) + lean * 0.45f), 1, 1, alpha * beat);
                }
        }
    }
}

/// The way to each of so many steps round a circle, remembered like stepsRound, whose angles are rounded a little earlier.
private Vec3 wayRound(size_t sides)(size_t i)
{
    static Vec2[sides + 1] steps;
    static bool known;
    if (!known)
        foreach (n, ref step; steps)
            step = Vec2(cos(2 * PI * n / sides), sin(2 * PI * n / sides));
    known = true;
    return Vec3(steps[i].x, steps[i].y, 0);
}

private void quad()(ref Triangles vertices, auto ref const Vec3 a, auto ref const Vec3 b, auto ref const Vec3 c, auto ref const Vec3 d, auto ref const Vec4 colour, float alpha)
{
    const tint = Vec3(colour.x, colour.y, colour.z);
    strip(vertices, a, b, c, d, tint, colour.w * alpha);
}

/// The ground under a line, measured once.
private Shown surveyed(const World world, const Zone zone)
{
    Shown one = {zone: zone};
    const def = world.rules.zone(zone.def);
    if (def.shape != ZoneShape.line)
        return one;
    const forward = Vec3(cos(zone.facing), sin(zone.facing), 0), left = Vec3(-forward.y, forward.x, 0);
    const onPath = def.place == ZonePlace.path;
    const whole = onPath ? length(Vec3(zone.to.x - zone.at.x, zone.to.y - zone.at.y, 0)) : def.length + (world.exists(zone.owner) ? stretchOf(world, world.unit(zone.owner), world.rules.spell(def.spell)) : 0);
    const steps = max(1, cast(size_t) ceil(whole));
    const head = Vec3(0, 0, world.rules.movement.bodyHeight);
    one.rows = new Vec3[lanes][steps + 1];
    one.clear[] = one.rows.length;
    float[lanes] level = zone.at.z;
    foreach (i, ref row; one.rows)
        foreach (j, ref place; row)
        {
            const across = def.width * (float(j) / (lanes - 1) - 0.5f);
            place = zone.at + forward * min(float(i), whole) + left * across;
            const near = onPath ? zone.at.z + (zone.to.z - zone.at.z) * i / steps : level[j];
            place.z = level[j] = groundAt(world.map, Vec3(place.x, place.y, near));
            if (!onPath && one.clear[j] > i && !world.map.isClear(zone.at + head, place + head))
                one.clear[j] = i;
            place.z += lift;
        }
    return one;
}

/// The height of the floor here, near the last one that was found.
package float groundAt(const CollisionMap map, Vec3 place)
{
    enum float ball = 0.05f, up = 1.5f, down = 4;
    const ground = map.below(place + Vec3(0, 0, up), ball, up + down);
    return ground.found ? place.z + up - ground.drop - ball : place.z;
}

unittest // The floor is found from a little above or below, and a block that stands on it counts as floor when it is low.
{
    import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
    import std.math : abs;

    MapTables map;
    map.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(100, 100, 1)), MapSolidDef(2, SolidKind.box, Vec3(10, 2, 0), Vec3(2, 2, 0.8f))];
    CollisionMap collision = buildCollision(map);
    foreach (from; [-0.5f, 0, 0.4f])
        assert(abs(groundAt(collision, Vec3(3, 0, from))) < 0.001f);
    assert(abs(groundAt(collision, Vec3(10, 2, 0)) - 0.8f) < 0.001f);
}
