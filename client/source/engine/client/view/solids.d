/// The effect pass blends in submission order without writing depth. Collect the visible
/// faces across the whole scene and sort each plate or piece of a coil as one surface.
module engine.client.view.solids;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : triangle;
import engine.client.view.footing : stiltOf;
import engine.client.view.limbs : LimbRing, limbOf, limbRings, limbSides;
import engine.client.view.states : State;
import engine.client.view.visuals : isLimb, Kind, Point, Visual;
import engine.core.math : cross, dot, lerp, normalized, Vec3, Vec4;
import engine.scene.effects : drawnSolid, EffectVertex, Grown, Triangles;
import engine.scene.frame : Camera;
import std.algorithm : min, sort;
import std.math : cos, sin, PI;
import std.meta : AliasSeq;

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
    private Vec3 forward;               /// of the camera, which works it out anew whenever it is asked

    void begin(const Camera camera)
    {
        this.camera = camera;
        forward = camera.forward;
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
                static immutable black = Vec3(0.03f, 0.02f, 0.05f);
                const tint = lerp(edge, bright, ring.shade[k]), colour = Vec3(tint.x, tint.y, tint.z);
                corner[j][k].set(at, colour, tint.w);
                const further = at + normalized(at - ring.middle, Vec3(0, 0, 1)) * ink;
                rim[j][k].set(further, black, bright.w);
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
            group(start, middle + forward * behind);
        }
    }

    /// Does the camera see the front of this triangle? Number by number, see normalized in core.math.
    private bool sees(const ref Vec3 a, const ref Vec3 b, const ref Vec3 c) const
    {
        const float bx = b.x - a.x, by = b.y - a.y, bz = b.z - a.z, cx = c.x - a.x, cy = c.y - a.y, cz = c.z - a.z;
        const float x = by * cz - bz * cy, y = bz * cx - bx * cz, z = bx * cy - by * cx;
        float sum = x * (camera.position.x - a.x);      // as in dot
        sum += y * (camera.position.y - a.y);
        sum += z * (camera.position.z - a.z);
        return !(sum <= 0);
    }

    private void face(const ref EffectVertex a, const ref EffectVertex b, const ref EffectVertex c)
    {
        if (!sees(a.position, b.position, c.position))
            return;
        auto three = faces.more(3);
        static foreach (i, from; AliasSeq!(a, b, c))        // number by number, see EffectVertex.set
        {
            static foreach (n; 0 .. 3)
                three[i].position.tupleof[n] = from.position.tupleof[n];
            static foreach (n; 0 .. 4)
                three[i].colour.tupleof[n] = from.colour.tupleof[n];
        }
    }

    private void group(size_t start, Vec3 at)
    {
        if (faces.length > start)
            surfaces ~= Surface(dot(at - camera.position, forward), start, faces.length);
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
        Vec3[corners + 1] turns = void;
        foreach (k, ref turn; turns)
            turn = radial(float(k) / corners);
        // A dark line, a rim in the colour of the edge, and inside it a hexagon cut into two tones. What fades becomes small.
        static immutable float[3] shares = [1.14f, 1, 0.76f];
        const light = Vec3(bright.x, bright.y, bright.z), dark = Vec3(edge.x, edge.y, edge.z);
        const Vec3[4] tones = [Vec3(0.02f, 0.01f, 0.04f), dark, light, lerp(dark, light, 0.62f)];
        const size = min(1f, bright.w);
        foreach (ref p; points.plates)
        {
            const transform = points.place * points.pose[p.bone];
            const base = p.centre + p.normal * distance;
            const start = faces.length;
            void put(ref Vec3 to, size_t k, float share, float high)    // into its place number by number, see normalized in core.math
            {
                const r = &turns[k];
                const float far = share * size;
                Vec3 at = void;
                static foreach (n; 0 .. 3)
                    at.tupleof[n] = base.tupleof[n] + (p.across.tupleof[n] * r.x + p.along.tupleof[n] * r.y) * far + p.normal.tupleof[n] * high;
                static foreach (n; 0 .. 3)
                    to.tupleof[n] = transform.m[n] * at.x + transform.m[4 + n] * at.y + transform.m[8 + n] * at.z + transform.m[12 + n];
            }
            foreach (layer, share; shares)
            {
                Vec3 middle = void;
                Vec3[corners + 1] rim = void;
                put(middle, 0, 0, layer == 2 ? row.relief : 0);
                foreach (k, ref at; rim)
                    put(at, k, share, 0);
                foreach (k; 0 .. corners)
                    if (sees(middle, rim[k], rim[k + 1]))
                        triangle(faces, middle, rim[k], rim[k + 1], tones[layer < 2 ? layer : k < corners / 2 ? 2 : 3]);
            }
            Vec3 middle = void;
            put(middle, 0, 0, 0);
            group(start, middle);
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
        Vec4[sides] tints = void;           // all along the tube
        foreach (k, ref turn; turns)
        {
            turn = radial(float(k) / sides);
            const light = (1 + turn.x) / 2;
            static foreach (n; 0 .. 4)
                tints[k].tupleof[n] = edge.tupleof[n] * (1 - light) + bright.tupleof[n] * light;
        }
        foreach (i; 0 .. s.row.count)
        {
            EffectVertex[sides][2] rings = void;        // of this segment and of the one before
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
                auto ring = &rings[j % 2], last = &rings[1 - j % 2];
                const half = width * (1 - t) / 2;
                foreach (k, ref v; *ring)
                {
                    const r = &turns[k];
                    static foreach (n; 0 .. 3)
                        v.position.tupleof[n] = at.tupleof[n] + (x.tupleof[n] * r.x + y.tupleof[n] * r.y) * half;
                    static foreach (n; 0 .. 4)
                        v.colour.tupleof[n] = tints[k].tupleof[n];
                }
                if (j)
                {
                    const start = faces.length;
                    foreach (k; 0 .. sides)
                    {
                        const next = (k + 1) % sides;
                        face((*last)[k], (*last)[next], (*ring)[k]);
                        if (j != segments)
                            face((*last)[next], (*ring)[next], (*ring)[k]);
                    }
                    group(start, (previous + at) / 2);
                }
                previous = at;
            }
        }
    }
}
