/// What both forearms have become: a lash that drags behind and curls, or a drill that turns. Rings of points for solids.d, from the elbow to the
/// tip. The shapes are ours.
module engine.client.view.limbs;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : stepsRound;
import engine.client.view.states : State;
import engine.client.view.visuals : Kind;
import engine.core.math : cross, normalized, Vec3;
import std.algorithm : max;
import std.math : cos, PI, sin, sqrt;

package enum limbRings = 22, limbSides = 8;

package struct LimbRing
{
    Vec3 middle;
    Vec3[limbSides] rim;            /// around it
    float[limbSides] shade = 0;     /// 0 the edge colour, 1 the colour
}

/// False without arms.
package bool limbOf(const ref State s, const ref Points points, bool left, out LimbRing[limbRings] rings)
{
    if (!points.shouldersFound)
        return false;
    const elbow = left ? points.leftElbow : points.elbow, hand = left ? points.leftHand : points.hand;
    const ahead = normalized(hand - elbow, Vec3(0, 0, -1)), row = s.row, seconds = s.age / 1000;
    const across = normalized(cross(ahead, Vec3(0, 0, 1)), Vec3(0, 1, 0));
    const reach = row.length * s.growth, arm = hand - elbow;
    Vec3 at(float t)
    {
        const hangs = max(0.0f, t - 0.2f) / 0.8f;
        if (s.row.kind == Kind.drill || t < 0.2f)       // over the arm first
            return elbow + arm * (s.row.kind == Kind.drill ? t * 0.8f : t * 5) + ahead * (s.row.kind == Kind.drill ? reach * t : 0);
        auto place = hand + ahead * (reach * hangs * (1 - 0.45f * hangs)) + Vec3(0, 0, -0.75f * reach * hangs * hangs)
            + across * (sin(hangs * 8 - seconds * 5 + (left ? 2 : 0)) * 0.13f * reach * hangs);
        const ground = points.feet.z + 0.04f + 0.1f * hangs * (1 + sin(hangs * 11 - seconds * 4));
        place.z = max(place.z, ground);
        return place;
    }
    const steps = stepsRound!limbSides[];
    foreach (j, ref ring; rings)
    {
        const t = float(j) / (limbRings - 1);
        ring.middle = at(t);
        const along = normalized(at(t + 0.02f) - at(t - 0.02f), ahead);
        const x = normalized(cross(along, Vec3(0, 0, 1)), across), y = cross(along, x);
        foreach (k, ref point; ring.rim)
        {
            const turn = 2 * float(PI) * k / limbSides, step = &steps[k];
            float thick, light;
            if (row.kind == Kind.drill)
            {
                const ridge = 0.5f + 0.5f * cos(2 * turn - t * 26 + seconds * row.speed * 2 * float(PI));
                thick = row.width / 2 * (t < 0.12f ? 0.45f + t * 4.6f : 1.05f * sqrt(1 - t) * (1 - 0.35f * t)) * (0.72f + 0.42f * ridge);
                light = ridge;
            }
            else
            {
                thick = row.width / 2 * (1 - 0.88f * t) * (j % 3 == 2 ? 1.75f : 1);       // knuckles of bone
                light = j % 3 == 2 ? 1 : 0.35f + 0.4f * max(0.0f, step.y);
            }
            point = ring.middle + (x * step.x + y * step.y) * thick;
            ring.shade[k] = light;
        }
    }
    return true;
}
