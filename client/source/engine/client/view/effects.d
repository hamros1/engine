/// Translucent world geometry. No textures, lights or screen-wide filters.
module engine.client.view.effects;

import drawn = engine.client.view.drawn;
import light = engine.client.view.bladelight;
import engine.client.view.bladelight : gather;
import engine.client.view.currents : current;
import engine.client.view.footing : Footing;
import engine.client.view.matter : Burst, chance, isMatter, Matter;
import engine.client.view.outbreak : shine;
import engine.client.view.signatures : isSignature;
import engine.client.view.solids : Solids;
import engine.client.view.states : State;
import engine.client.view.scars : burn, scar;
import engine.client.view.sweep : sample, sweep;
import engine.client.view.shapes : bodyShape, crystal, cut, ring, stab;
import engine.client.view.attachments : leftBehind, Points;
import engine.client.view.visuals : isLimb, Kind, KitEffectDef, Point, Visual, Visuals;
import engine.core.math : cross, length, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Triangles;
import engine.scene.frame : Camera, Flare, Instance;
import std.algorithm : max, min;
import std.math : cos, isNaN, PI, sin, sqrt;

private Vec3 anchor(const Points body_, Point point)
{
    final switch (point)
    {
        case Point.lowerBack: return body_.waist;
        case Point.shoulders: return (body_.shoulder + body_.leftShoulder) / 2;
        case Point.forearms: return (body_.elbow + body_.leftElbow) / 2;
        case Point.feet: return body_.feet;
        case Point.chest: return body_.chest;
        case Point.mainHand: return body_.hand;
        case Point.offHand: return body_.leftHand;
        case Point.mainArm: return body_.elbow;
        case Point.mainBlade: return body_.tip;
        case Point.head: return body_.head;
    }
}

/// A fragment's trajectory is fixed when the hit is seen. A ribbon remembers the actual tip positions.
private void locate(ref Visual v, const Points owner, const Points other)
{
    if (!v.placed)
    {
        v.origin = anchor(owner, v.row.point);
        v.direction = v.row.point == Point.feet ? Vec3(0, 0, 1) : normalized(v.origin - other.chest, Vec3(1, 0, 0));
        if (isNaN(v.ground))
            v.ground = owner.feet.z;
        if (v.row.kind == Kind.afterimage || v.row.kind.isSignature)
        {
            v.body_ = [leftBehind(v.row.kind == Kind.passing ? other : owner)];
        }
        v.placed = true;
    }
    if (v.row.kind == Kind.cocoon)          // it goes with whom it covers
    {
        v.body_[0].feet = owner.feet;
        v.body_[0].chest = owner.chest;
    }
    if (v.row.kind == Kind.smoke && v.row.trailLength && (!v.path.length || length(owner.feet - v.path[$ - 1]) > v.row.trailLength))
    {
        v.path ~= owner.feet;
        v.hands ~= Vec3(v.age, 0, 0);
    }
    if (v.row.kind == Kind.sweep)
        v.sample(owner);
    if (v.row.kind == Kind.fan)
        v.gather(owner);
    if (v.row.kind == Kind.trail)
    {
        const at = anchor(owner, v.row.point);
        if (!v.path.length || at != v.path[$ - 1])
            v.path ~= at;
    }
}

/// The pictures that bodies leave behind go to echoes. Returns what lights its surroundings, in memory that the next picture fills again.
const(Flare)[] drawEffects(ref Triangles to, Visuals visuals, const Camera camera, const(Instance)[]* echoes = null)
{
    visuals.layers.begin(camera, echoes);
    auto paint = &visuals.layers.paint;
    auto matter = &visuals.layers.matter;
    auto solids = &visuals.layers.solids;
    auto footing = &visuals.layers.footing;
    auto crystals = &visuals.layers.crystals, flying = &visuals.layers.flying, bubbles = &visuals.layers.bubbles;
    foreach (i, ref aim; visuals.aims)
    {
        if (!aim.kit || visuals.points[i].unseen)
            continue;
        const target = aim.target && aim.target.value <= visuals.points.length ? &visuals.points[aim.target.value - 1] : null;
        foreach (shape; visuals.of(aim.kit))
        {
            const row = *shape;
            if (!row.darkMs || aim.left > row.darkMs)
            {
                if (row.kind == Kind.cracks && isNaN(aim.laid.x))
                    aim.laid = visuals.points[i].feet;
                if (row.kind.isMatter)
                    matter.standing(row, anchor(visuals.points[i], row.point), row.kind == Kind.cracks ? aim.laid : visuals.points[i].feet, aim.progress, 1, 1, visuals.clock, &visuals.points[i], target);
                else if (row.kind == Kind.crystal)      // grows as long as one aims: the blade itself, or crystals out of the body
                {
                    State grows = {row: shape, size: aim.progress};
                    bodyShape(*crystals, grows, visuals.points[i]);
                }
                else if (row.kind == Kind.blade)
                    light.blade(paint.vertices, camera, row, visuals.points[i], aim.progress, 1, visuals.clock);
                else if (row.kind != Kind.whip)
                    paint.charge(row, visuals.points[i], aim.progress);
                else if (target)     // a line that creeps to whom it is meant for
                {
                    const from = anchor(visuals.points[i], row.point);
                    paint.whip(row, from, lerp(from, target.chest, aim.progress), 1, 0, 1);
                }
            }
        }
    }
    foreach (ref s; visuals.states.items)
    {
        const points = &visuals.points[s.target.value - 1];
        if (points.unseen)
            continue;
        if (s.row.kind.isMatter)
        {
            if (s.row.kind != Kind.afterimage)      // those are left behind, see States
            {
                // Whoever has sunk into the ground still has the floor above the feet.
                const floor = Vec3(0, 0, -min(0, visuals.states.hover(s.target)));
                matter.within = s.target == visuals.own;
                matter.standing(*s.row, anchor(*points, s.row.point) + (s.row.point == Point.feet ? floor : Vec3.init), points.feet + floor, s.growth, s.light, s.fade, visuals.clock, points);
            }
        }
        else if (s.row.kind == Kind.glow)
        {
            paint.colours(*s.row, s.light);
            const at = anchor(*points, s.row.point), size = s.row.startSize * s.size * s.beat;
            const isBubble = s.row.startSize > 1 && s.row.point == Point.chest;     // one of light with a drawn rim. Ours
            paint.disc(at, size, isBubble ? 0.3f * s.fade : s.fade);
            if (isBubble)
                drawn.ring(*bubbles, camera, at, camera.right, camera.up, size / 2, 0.09f * size * s.fade, s.spell.value, paint.core, paint.edge);
        }
        else if (s.row.kind == Kind.blade)
            light.blade(paint.vertices, camera, *s.row, *points, s.growth * s.fade, s.light, visuals.clock);
        else if (s.row.kind == Kind.current)
            current(paint.vertices, camera, *s.row, *points, s.tint * s.light, s.fade, visuals.clock);
        else if (s.row.kind == Kind.rays)
            shine(paint.vertices, s, anchor(*points, s.row.point), camera);
        else if (s.row.kind == Kind.whip)
        {
            // From whoever holds to whoever is held, if both are in sight.
            if (s.caster)
            {
                KitEffectDef row = *s.row;
                float light = s.light;
                if (s.snapsAt)
                {
                    // Thin when stretched, and bright from two yards before the end. Ours.
                    const gap = length(visuals.points[s.caster.value - 1].chest - points.chest);
                    row.width *= 1 - 0.7f * min(1, gap / s.snapsAt);
                    light *= gap > s.snapsAt - 2 ? 1.6f : 1;
                }
                paint.whip(row, anchor(visuals.points[s.caster.value - 1], row.point), points.chest, light, 0, s.fade);
            }
        }
        else if (s.row.kind == Kind.plates || s.row.kind == Kind.tendrils || s.row.kind.isLimb)
            solids.add(s, *points);
        else
            bodyShape(*crystals, s, *points);
    }
    foreach (ref v; visuals.active)
    {
        const owner = &visuals.points[v.owner.value - 1];
        locate(v, *owner, visuals.points[v.other.value - 1]);
        if (v.row.kind == Kind.stilt)
            solids.stilt(v, *owner);
    }
    solids.draw(paint.vertices);
    paint.vertices ~= bubbles.all;
    foreach (ref m; visuals.missiles)
        if (m.speed && m.row.kind == Kind.beast)
        {
            import engine.client.view.beast : beast;
            beast(*flying, *m.row, m.at, m.direction, m.fade, visuals.clock);
            matter.trailing(*m.row, m.at, m.direction, m.fade);
        }
        else if (m.speed && m.row.kind == Kind.rocks)
            matter.hurled(*m.row, m.at, m.direction, m.fade, visuals.clock);
        else if (m.speed)
        {
            const tail = m.at - m.direction * m.row.length;
            paint.colours(*m.row, 1);
            const Vec3[2] behind = [tail - m.direction * m.row.trailLength, tail];
            const float[2] wide = [0, m.row.width * m.fade];
            drawn.ribbon(paint.vertices, camera, behind, wide, paint.edge, 0.5f, paint.core);
            // Several fly side by side, the later ones a little behind.
            foreach (i; 0 .. max(1, m.row.count))
                crystal(*flying, *m.row, tail + camera.right * (m.row.spread * ((i + 1) / 2) * (i % 2 ? 1 : -1)) - m.direction * (0.6f * m.row.length * i), m.direction, 1, 1, m.fade);
        }
    foreach (ref v; visuals.active)
    {
        const owner = &visuals.points[v.owner.value - 1], other = &visuals.points[v.other.value - 1];
        if (v.row.kind == Kind.spikes)
            ring(*flying, v);
        else if (v.row.kind == Kind.crystal)
        {
            const from = anchor(*owner, v.row.point);
            // Out of an elbow it goes on along the forearm and outwards, as a bent arm strikes; out of anything else it goes to the other.
            const outward = normalized(owner.shoulder - owner.leftShoulder, Vec3(0, 1, 0));
            stab(*flying, v, from, v.row.point == Point.mainArm ? normalized(owner.elbow - owner.hand, outward) + outward + Vec3(0, 0, 0.5f) : other.chest - from);
        }
        else if (v.row.kind == Kind.jet || v.row.kind == Kind.charm || v.row.kind == Kind.gust)
            footing.draw(v, *owner);
        else if (v.row.kind.isMatter)
            matter.bursting(v.palette ? *v.palette : *v.row, Burst(v.origin, v.direction, v.ground, v.age, v.size, v.light, v.path, v.hands, v.body_.length ? &v.body_[0] : null));
        else if (v.row.kind == Kind.scar)
        {
            burn(v, *owner, visuals.world ? visuals.world.map : null);
            scar(footing.solid, camera, v);
        }
        else if (v.row.kind == Kind.sparks)
            light.sparks(footing.loose, camera, v);     // over all the rest: they say that it was stopped
        else
            paint.play(v, *owner, *other, visuals.clock);
        light.shed(visuals.layers.flares, v, *owner, *other);
    }
    drawn.drift(to, camera, matter.clouds);
    cut(to, camera, crystals.all);
    to ~= matter.solid.all;
    to ~= footing.solid.all;
    to ~= paint.vertices.all;
    cut(to, camera, flying.all);
    to ~= matter.loose.all;
    to ~= footing.loose.all;
    return visuals.layers.flares;
}

/// What is drawn one over the other. Visuals keeps it, so that every picture uses the same memory.
package struct Layers
{
    private Paint paint;
    private Matter matter = {ofBody: true};
    private Solids solids;
    private Footing footing;
    private Triangles crystals, flying, bubbles;
    private Flare[] flares;         /// what lights its surroundings in this picture

    private void begin(const Camera camera, const(Instance)[]* echoes)
    {
        paint.camera = camera;
        paint.vertices.clear();
        matter.begin(camera, echoes);
        solids.begin(camera);
        footing.begin(camera);
        crystals.clear();
        flying.clear();
        bubbles.clear();
        flares.length = 0;
        flares.assumeSafeAppend;
    }
}

private struct Paint
{
    Camera camera;
    Triangles vertices;
    Vec3 core, edge;

    void colours(const ref KitEffectDef row, float light)
    {
        core = row.colour * (light / 255);
        edge = row.edgeColour * (light / 255);
    }

    void charge(const ref KitEffectDef row, const ref Points body_, float fraction)
    {
        colours(row, 1);
        const intensity = (1 + fraction) / 2;
        final switch (row.point)
        {
            case Point.head:
            case Point.lowerBack:
            case Point.shoulders:
            case Point.forearms:
            case Point.feet:
            case Point.mainHand:
            case Point.offHand:
            case Point.chest:
                const size = row.startSize + (row.endSize - row.startSize) * fraction;
                // Even the first small light must clear the chest, seen from either side.
                const at = anchor(body_, row.point);
                const front = normalized(camera.position - at);
                disc(at + front * ((row.endSize - size) / 2), size, intensity);
                break;
            case Point.mainArm:
                disc(body_.shoulder, row.width, intensity);
                stroke(body_.shoulder, body_.elbow, row.width, intensity);
                disc(body_.elbow, row.width, intensity);
                stroke(body_.elbow, body_.hand, row.width, intensity);
                break;
            case Point.mainBlade:
                const end = lerp(body_.hand, body_.tip, fraction);
                stroke(body_.hand, end, row.width, intensity);
                disc(end, row.width, intensity);
                break;
        }
    }

    void play(const ref Visual v, const ref Points owner, const ref Points other, float clock)
    {
        const row = v.row;
        const fade = 1 - v.age / row.durationMs;
        colours(v.palette ? *v.palette : *row, v.light);
        final switch (row.kind)
        {
            case Kind.spikes:
                break;  // drawn as crystals
            case Kind.whip:
                // One that grows reaches out at full strength. The other is there at once and fades.
                const origin = anchor(owner, row.point);
                const grown = row.riseMs ? min(1, v.age / row.riseMs) : 1;
                whip(*row, origin, lerp(origin, v.aimed ? v.end : other.chest, grown), v.light, sin(2 * float(PI) * fade), row.riseMs ? 1 : fade);
                break;
            case Kind.ray:
                beam(anchor(owner, row.point), v.aimed ? v.end : other.chest, row.width * sqrt(fade), v.age);
                break;
            case Kind.flash:
                const at = anchor(owner, row.point), size = row.startSize * v.size;
                // In front of the body, as far as half of it.
                drawn.star(vertices, camera, at + normalized(camera.position - at) * min(size / 2, 1), size, 1 - fade, v.owner.value * 31 + v.row.durationMs, core, edge);
                break;
            case Kind.fragments:
                scatter(v, fade);
                break;
            case Kind.sweep:
                sweep(vertices, v, fade);
                break;
            case Kind.blade:
                light.blade(vertices, camera, *row, owner, light.grownOf(*row, v.age), v.light, clock);
                break;
            case Kind.fan:
                light.fan(vertices, camera, v, owner, other);
                break;
            case Kind.trail:
                auto wide = new float[v.path.length];
                foreach (i, ref one; wide)
                    one = row.width * v.size * sqrt(fade) * i / (wide.length - 1);
                drawn.ribbon(vertices, camera, v.path, wide, edge, 0.5f, core);
                break;
            case Kind.slumber, Kind.gullet, Kind.outage, Kind.boulder:
            case Kind.passing, Kind.maw, Kind.torn, Kind.sky, Kind.shade, Kind.turning, Kind.broken, Kind.split, Kind.cocoon:
            case Kind.rays:
            case Kind.tendrils:
            case Kind.lash:
            case Kind.drill:
            case Kind.plates:
            case Kind.crystal:
            case Kind.glow:
            case Kind.stilt:
            case Kind.realm: case Kind.current: case Kind.scar: case Kind.sparks:
                break;  // Drawn with the cast, missile or aura, or by Solids.
            case Kind.jet: case Kind.charm: case Kind.gust: case Kind.beast:
                assert(false, "drawn by Footing");
            case Kind.rocks: case Kind.smoke: case Kind.flames: case Kind.cracks:
            case Kind.wave: case Kind.orb: case Kind.bolts: case Kind.afterimage: case Kind.falling:
                assert(false, "drawn by Matter");
        }
    }

    void whip(const ref KitEffectDef row, Vec3 origin, Vec3 end, float light, float swing, float fade)
    {
        colours(row, light);
        const wave = camera.up * (row.width * swing);
        const one = lerp(origin, end, 1f / 3) + wave, two = lerp(origin, end, 2f / 3) - wave;
        const Vec3[4] at = [origin, one, two, end];
        float[4] wide = row.width * fade;
        drawn.ribbon(vertices, camera, at, wide, edge, 0.5f, core);
    }

    /// Thick light that shudders, a new drawing twenty times a second, narrow where it begins.
    private void beam(Vec3 from, Vec3 end, float width, float age)
    {
        enum parts = 14;
        Vec3[parts + 1] at;
        float[parts + 1] wide;
        foreach (i; 0 .. parts + 1)
        {
            at[i] = lerp(from, end, float(i) / parts);
            wide[i] = width * min(1, 0.45f + 0.3f * i) * (0.8f + 0.4f * chance(cast(uint)(age / 50) * 16 + i, 64));
        }
        drawn.ribbon(vertices, camera, at, wide, edge, 0.6f, core);
    }

    private static EffectVertex vertex(Vec3 at, Vec3 colour, float alpha)
    {
        return EffectVertex(at, Vec4(colour.x, colour.y, colour.z, alpha));
    }

    private void quad(EffectVertex a, EffectVertex b, EffectVertex c, EffectVertex d)
    {
        vertices ~= a;
        vertices ~= b;
        vertices ~= c;
        vertices ~= c;
        vertices ~= b;
        vertices ~= d;
    }

    /// The near hemisphere puts the centre of the light in front of the surface.
    private void disc(Vec3 at, float diameter, float light)
    {
        enum sides = 32;  // tessellation, ours
        const radius = diameter / 2;
        const front = normalized(camera.position - at);
        const centre = at + front * radius;
        const x = camera.right * radius, y = camera.up * radius;
        Vec3[2][2] places = void;       // of this step and of the one before, half way out and at the rim
        foreach (i, step; drawn.stepsRound!sides)
        {
            Vec3* mid = &places[i % 2][0], outer = &places[i % 2][1], inner = &places[1 - i % 2][0], rim = &places[1 - i % 2][1];
            static foreach (n; 0 .. 3)
            {{
                const d = x.tupleof[n] * step.x + y.tupleof[n] * step.y;
                mid.tupleof[n] = at.tupleof[n] + d / 2 + front.tupleof[n] * (radius / 2);
                outer.tupleof[n] = at.tupleof[n] + d;
            }}
            if (!i)
                continue;
            auto corners = vertices.more(9);
            corners[0].set(centre, core, light);
            corners[1].set(*inner, edge, light / 2);
            corners[2].set(*mid, edge, light / 2);
            corners[3].set(*inner, edge, light / 2);
            corners[4].set(*rim, edge, 0);
            corners[5].set(*mid, edge, light / 2);
            corners[6].set(*mid, edge, light / 2);
            corners[7].set(*rim, edge, 0);
            corners[8].set(*outer, edge, 0);
        }
    }

    /// A solid centre and two feathered edges, perpendicular to the line of sight.
    private void stroke(Vec3 a, Vec3 b, float width, float light)
    {
        if (a == b)
            return;
        const front = normalized(camera.position - (a + b) / 2);
        const side = normalized(cross(b - a, front), camera.right) * (width / 2);
        const near = front * (width / 2);
        // A narrow spine of light, feathered all the way to both sides.
        const l = vertex(a + near, core, light), r = vertex(b + near, core, light);
        foreach (sign; [-1, 1])
        {
            const outer = side * sign;
            const mid = (outer + near) / 2;
            const x = vertex(a + mid, edge, light / 2), y = vertex(b + mid, edge, light / 2);
            quad(l, r, x, y);
            quad(x, y, vertex(a + outer, edge, 0), vertex(b + outer, edge, 0));
        }
    }

    /// Spread over the forward cone using the golden angle. No simulation random numbers.
    private void scatter(const ref Visual v, float fade)
    {
        const x = normalized(cross(v.direction, Vec3(0, 0, 1)), Vec3(1, 0, 0));
        const y = cross(v.direction, x);
        const row = v.row;
        const thick = sqrt(fade);
        foreach (i; 0 .. row.count)
        {
            const angle = i * float(PI) * (3 - sqrt(5.0f));
            const share = (i + 1f) / row.count;
            const tilt = row.spread * (float(PI) / 180) * sqrt(share);
            const way = v.direction * cos(tilt) + (x * cos(angle) + y * sin(angle)) * sin(tilt);
            const end = v.origin + way * (v.age / 1000 * row.speed);
            const start = end - way * (row.length * v.size);
            const side = normalized(cross(way, camera.position - end)) * (row.width * v.size / 2);
            const middle = (start + end) / 2;
            const left = middle - side, right = middle + side;
            auto corners = vertices.more(6);
            corners[0].set(start, edge, 0);
            corners[1].set(left, core, thick);
            corners[2].set(right, core, thick);
            corners[3].set(right, core, thick);
            corners[4].set(left, core, thick);
            corners[5].set(end, core, fade);
        }
    }
}
