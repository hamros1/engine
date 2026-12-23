/// A beast of shadow that runs over the ground: a pointed body on four legs, with burning eyes. Only a picture, every size is ours.
module engine.client.view.beast;

import engine.client.view.kits : KitEffectDef;
import engine.client.view.shapes : crystal;
import engine.core.math : cross, normalized, Vec3;
import engine.scene.effects : EffectVertex;
import std.math : cos, PI, sin;

/// startSize is its height at the shoulder, speed how many strides it makes in a second.
void beast(ref EffectVertex[] vertices, const ref KitEffectDef row, Vec3 at, Vec3 direction, float fade, float clock)
{
    const up = Vec3(0, 0, 1), high = row.startSize;
    const ahead = normalized(Vec3(direction.x, direction.y, 0), Vec3(1, 0, 0)), side = cross(up, ahead);
    const stride = 2 * float(PI) * row.speed * clock, bound = 0.12f * high * sin(2 * stride);
    void part(Vec3 from, Vec3 way, float length, float width, bool burns = false)
    {
        KitEffectDef piece = row;
        piece.length = length * high;
        piece.width = width * high;
        if (burns)
            piece.colour = Vec3(255, 240, 255);
        crystal(vertices, piece, from, normalized(way), 1, burns ? 1.4f : 1, fade);
    }
    const back = at + up * (0.85f * high + bound), nape = back + ahead * (0.75f * high) + up * (0.12f * high);
    part(back - ahead * (0.8f * high), ahead + up * 0.08f, 1.9f, 0.55f);        // the body
    part(back + ahead * (0.1f * high) + up * (0.16f * high), up * 0.8f - ahead, 0.7f, 0.24f);      // hackles
    part(back - ahead * (0.7f * high), up * (0.7f + 0.3f * sin(stride)) - ahead, 1.1f, 0.18f);     // the tail
    part(nape, ahead + up * 0.1f, 0.85f, 0.4f);                                 // the head, and its jaws
    part(nape + ahead * (0.2f * high) - up * (0.1f * high), ahead - up * 0.35f, 0.55f, 0.18f);
    foreach (i; 0 .. 2)
    {
        const way = side * (i ? 1f : -1f);
        part(nape + way * (0.13f * high) + up * (0.12f * high), up + way * 0.3f - ahead * 0.3f, 0.42f, 0.14f);
        part(nape + way * (0.12f * high) + ahead * (0.36f * high) + up * (0.1f * high), ahead, 0.16f, 0.1f, true);
        foreach (front; 0 .. 2)
        {
            const swing = sin(stride + (front ? 0 : float(PI) * 0.8f) + i * 0.5f);
            const hip = back + way * (0.2f * high) + ahead * ((front ? 0.55f : -0.6f) * high);
            const knee = hip - up * (0.42f * high) + ahead * (0.28f * high * swing);
            part(hip + up * (0.1f * high), knee - hip - up * (0.1f * high), 0.62f, 0.24f);
            part(knee, ahead * (0.5f * swing - 0.25f * cos(stride)) - up, 0.5f, 0.14f);
        }
    }
}
