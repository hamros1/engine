/// A pair of cubic curves through the sampled hand and blade tip, with a bright outer edge.
module engine.client.view.sweep;

import engine.client.view.attachments : Points;
import engine.client.view.visuals : Visual;
import engine.core.math : lerp, length, normalized, Vec3, Vec4;
import engine.scene.effects : EffectVertex, Triangles;
import std.algorithm : min;

private enum subdivisions = 4; // ours, interior points between successive poses

void sample(ref Visual v, const ref Points p)
{
    if (p.tip != p.hand && (!v.path.length || p.tip != v.path[$ - 1] || p.hand != v.hands[$ - 1]))
    {
        v.path ~= p.tip;
        v.hands ~= p.hand;
    }
}

private Vec3 curve(const(Vec3)[] path, size_t i, float t)
{
    // Catmull-Rom. At the ends continue the last chord to supply the missing neighbour.
    const a = path[i - 1], b = path[i];
    const left = i > 1 ? path[i - 2] : a + (a - b);
    const right = i + 1 < path.length ? path[i + 1] : b + (b - a);
    const start = (b - left) / 2, end = (right - a) / 2;
    return lerp(a, b, t * t * (3 - 2 * t)) + (start * (1 - t) - end * t) * (t * (1 - t));
}

void sweep(ref Triangles vertices, const ref Visual v, float fade)
{
    const row = v.row;
    const red = row.colour * (v.light / 255), edge = row.edgeColour * (v.light / 255);
    EffectVertex[3] previous;
    foreach (i; 1 .. v.path.length)
        foreach (j; 0 .. subdivisions + 2)
        {
            if (i > 1 && j == 0)
                continue;
            const t = float(j) / (subdivisions + 1);
            const share = (i - 1 + t) / (v.path.length - 1);
            const hand = curve(v.hands, i, t);
            // Project the cubic back onto the blade length. A long step between two angles
            // would otherwise cut straight across the turn, especially at 30 frames a second.
            const blade = normalized(curve(v.path, i, t) - hand);
            const reach = lerp(length(v.path[i - 1] - v.hands[i - 1]), length(v.path[i] - v.hands[i]), t);
            const tip = hand + blade * (reach * v.size);
            const inner = tip - blade * (min(row.width, reach) * v.size);
            const torn = row.ragged && ((i - 1) * (subdivisions + 1) + j) % 2;
            const outer = torn ? (tip + inner) / 2 : tip;
            const alpha = share * fade;
            const bright = lerp(edge, red, share);
            EffectVertex[3] next = [
                EffectVertex(hand, Vec4(edge.x, edge.y, edge.z, 0)),
                EffectVertex(inner, Vec4(edge.x, edge.y, edge.z, alpha / 2)),
                EffectVertex(outer, Vec4(bright.x, bright.y, bright.z, alpha))];
            if (j)
                foreach (k; 0 .. 2)
                    vertices ~= [previous[k], previous[k + 1], next[k], next[k], previous[k + 1], next[k + 1]];
            previous = next;
        }
}
