/// The effect pass blends in submission order without writing depth. Collect the visible
/// faces across the whole scene and sort each plate or piece of a coil as one surface.
module engine.client.view.solids;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : solid;
import engine.client.view.footing : stiltOf;
import engine.client.view.limbs : LimbRing, limbOf, limbRings, limbSides;
import engine.client.view.states : State;
import engine.client.view.visuals : isLimb, Kind, Point, Visual;
import engine.core.math : cross, dot, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Grown, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : min, sort;
import std.math : cos, sin, PI;

private enum segments = 16, sides = 6; // ours, tessellation of the coils
private enum corners = 6; // ours, hexagonal plates

private Vec3 radial(float turn)
{
    const angle = 2 * float(PI) * turn;
    return Vec3(cos(angle), sin(angle), 0);
}

struct Solids
{
    private struct Surface
    {
        float depth;
        size_t first, end;
    }

    Camera camera;
    private Triangles faces;
    private Grown!Surface surfaces;
    private Vec4 bright, edge;

    void begin(const Camera camera)
    {
        this.camera = camera;
        faces.clear();
        surfaces.clear();
    }

    void add(const ref State state, const ref Points points)
    {
        const row = state.row;
        const c = row.colour * (state.light / 255), e = row.edgeColour * (state.light / 255);
        const alpha = row.kind == Kind.tendrils ? 1 : state.fade;
        bright = Vec4(c.x, c.y, c.z, alpha);
        edge = Vec4(e.x, e.y, e.z, alpha);
        if (row.kind == Kind.tendrils)
            coils(state, points);
        else if (row.kind == Kind.plates)
            armour(state, points);
        else if (row.kind.isLimb)
            foreach (left; [false, true])
                limb(state, points, left);
    }

    private void limb(const ref State s, const ref Points points, bool left)
    {
        LimbRing[limbRings] rings;
        if (limbOf(s, points, left, rings))
            tube(rings);
    }

    /// The tendril that kicks the ground.
    void stilt(const ref Visual v, const ref Points owner)
    {
        const row = v.row;
        const c = row.colour * (v.light / 255), e = row.edgeColour * (v.light / 255);
        bright = Vec4(c.x, c.y, c.z, 1);
        edge = Vec4(e.x, e.y, e.z, 1);
        const rings = stiltOf(v, owner);
        tube(rings);
    }

    /// With a black edge like everything solid: the far faces of a thicker one, behind it.
    private void tube(const ref LimbRing[limbRings] rings)
    {
        enum float ink = 0.022f, behind = 0.15f;
        EffectVertex[limbSides][limbRings] corner = void, rim = void;
        foreach (j, ref ring; rings)
            foreach (k, at; ring.rim)
            {
                corner[j][k] = EffectVertex(at, lerp(edge, bright, ring.shade[k]));
                rim[j][k] = EffectVertex(at + normalized(at - ring.middle, Vec3(0, 0, 1)) * ink, Vec4(0.03f, 0.02f, 0.05f, bright.w));
            }
        foreach (j; 1 .. limbRings)
        {
            const middle = (rings[j - 1].middle + rings[j].middle) / 2;
            auto start = faces.length;
            foreach (k; 0 .. limbSides)
            {
                const next = (k + 1) % limbSides;
                face(corner[j - 1][k], corner[j - 1][next], corner[j][k]);
                face(corner[j - 1][next], corner[j][next], corner[j][k]);
            }
            group(start, middle);
            start = faces.length;
            foreach (k; 0 .. limbSides)
            {
                const next = (k + 1) % limbSides;
                face(rim[j][k], rim[j - 1][next], rim[j - 1][k]);
                face(rim[j][k], rim[j][next], rim[j - 1][next]);
            }
            group(start, middle + camera.forward * behind);
        }
    }

    private void face(const ref EffectVertex a, const ref EffectVertex b, const ref EffectVertex c)
    {
        const normal = cross(b.position - a.position, c.position - a.position);
        if (dot(normal, camera.position - a.position) <= 0)
            return;
        auto three = faces.more(3);
        three[0] = a;
        three[1] = b;
        three[2] = c;
    }

    private void group(size_t start, Vec3 at)
    {
        if (faces.length > start)
            surfaces ~= Surface(dot(at - camera.position, camera.forward), start, faces.length);
    }

    void draw(ref Triangles output)
    {
        surfaces.all.sort!((a, b) => a.depth > b.depth);
        foreach (ref part; surfaces)
            output ~= faces[part.first .. part.end];
    }

    private void armour(const ref State s, const ref Points points)
    {
        const row = s.row;
        const distance = row.clearance + row.travel * (1 - s.growth);
        foreach (ref p; points.plates)
        {
            const transform = points.place * points.pose[p.bone];
            const base = p.centre + p.normal * distance;
            // A dark line, a rim in the colour of the edge, and inside it a hexagon cut into two tones. What fades becomes small.
            const size = min(1f, bright.w), start = faces.length;
            Vec3 on(size_t k, float share, float high)
            {
                const r = radial(float(k) / corners);
                return transform.transformPoint(base + (p.across * r.x + p.along * r.y) * (share * size) + p.normal * high);
            }
            const light = Vec3(bright.x, bright.y, bright.z), dark = Vec3(edge.x, edge.y, edge.z);
            static immutable float[3] shares = [1.14f, 1, 0.76f];
            foreach (layer, share; shares)
            {
                const middle = on(0, 0, layer == 2 ? row.relief : 0);
                Vec3 last = on(0, share, 0);
                foreach (k; 0 .. corners)
                {
                    const colour = layer == 0 ? Vec3(0.02f, 0.01f, 0.04f) : layer == 1 ? dark : k < corners / 2 ? light : lerp(dark, light, 0.62f);
                    const next = on(k + 1, share, 0);
                    const a = solid(middle, colour), b = solid(last, colour), c = solid(next, colour);
                    face(a, b, c);
                    last = next;
                }
            }
            group(start, on(0, 0, 0));
        }
    }

    private void coils(const ref State s, const ref Points points)
    {
        const width = s.row.width * s.size;
        const radius = width + width / 2; // keep the inside of the tube a width from the shin axis
        const base = (points.ankles[0] + points.ankles[1]) / 2;
        const rise = (points.knees[0] + points.knees[1]) / 2 - base;
        const back = s.row.point == Point.lowerBack;
        if (back ? !points.backFound : rise.z <= 0)
            return;
        const offset = Vec3(0, 0, rise.z * (1 - s.growth * s.fade));
        Vec3[sides] turns = void;
        foreach (k, ref turn; turns)
            turn = radial(float(k) / sides);
        foreach (i; 0 .. s.row.count)
        {
            EffectVertex[sides] last;
            Vec3 previous;
            foreach (j; 0 .. segments + 1)
            {
                const t = float(j) / segments;
                Vec3 way, at, tangent;
                if (back)
                {
                    const rear = normalized(points.feet - points.place.transformPoint(Vec3(1, 0, 0)), Vec3(-1, 0, 0));
                    const up = normalized(points.chest - points.waist, Vec3(0, 0, 1));
                    const across = normalized(cross(rear, up)) * (i % 2 ? 1f : -1f);
                    const lift = s.row.relief + float(i / 2) / s.row.count;
                    const centre = across + up * lift;
                    const curl = rear - up;
                    const u = t * s.growth;
                    at = points.waist + (centre * u + curl * (u * (1 - u)) + rear / 2 * u) * s.row.length;
                    tangent = normalized(centre + curl * (1 - 2 * u) + rear / 2);
                    way = rear;
                }
                else
                {
                    way = radial(float(i) / s.row.count + t);
                    // Stretch the turn along the line between the two posed shins.
                    auto span = lerp(points.ankles[0] - points.ankles[1], points.knees[0] - points.knees[1], t) / 2;
                    span.z = 0;
                    const line = normalized(span);
                    at = base + rise * t + way * radius + span * dot(way, line) - offset;
                    const turn = Vec3(-way.y, way.x, 0);
                    tangent = normalized(rise + (turn * radius + span * dot(turn, line)) * (2 * float(PI)));
                }
                const y = normalized(cross(tangent, way)), x = cross(y, tangent);
                EffectVertex[sides] ring;
                foreach (k, ref v; ring)
                {
                    const r = turns[k];
                    const outwards = x * r.x + y * r.y;
                    v = EffectVertex(at + outwards * (width * (1 - t) / 2), lerp(edge, bright, (1 + r.x) / 2));
                }
                if (j)
                {
                    const start = faces.length;
                    foreach (k; 0 .. sides)
                    {
                        const next = (k + 1) % sides;
                        face(last[k], last[next], ring[k]);
                        if (j != segments)
                            face(last[next], ring[next], ring[k]);
                    }
                    group(start, (previous + at) / 2);
                }
                last = ring;
                previous = at;
            }
        }
    }
}
