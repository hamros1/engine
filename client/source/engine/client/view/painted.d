/// What is painted flat, as in client.ink, but stands in the world like a board: whatever is before it hides it. Ours.
module engine.client.view.painted;

import engine.client.view.drawn : solid;
import engine.core.math : dot, Vec3;
import engine.scene.effects : EffectVertex;
import engine.scene.flat : FlatVertex;

/// So many units of the painting are a yard.
enum float perYard = 100;

/// The middle of the painting, 0 0, comes to this place. Right is where its x goes, and it stands upright. From: the eye that sees it. What was painted later lies
/// nearer to that, a little. Nothing in it is seen through.
void stand(ref EffectVertex[] to, const FlatVertex[] paint, Vec3 at, Vec3 right, Vec3 from) @safe
{
    enum float deep = 0.06f;            // yards from the first stroke to the last
    auto ahead = Vec3(-right.y, right.x, 0);
    if (dot(from - at, ahead) < 0)
        ahead = ahead * -1;
    foreach (i, ref corner; paint)
    {
        const layer = i / 3 * deep / (paint.length / 3);
        to ~= solid(at + right * (corner.place.x / perYard) - Vec3(0, 0, corner.place.y / perYard) + ahead * layer, Vec3(corner.colour.x, corner.colour.y, corner.colour.z));
    }
}

@safe unittest // Two triangles: 50 to the right and 100 down are half a yard and one. The second lies 3 cm nearer to the eye, on whichever side that is
{
    import engine.core.math : Vec2, Vec4;
    import std.math : abs;

    const corner = FlatVertex(Vec2(50, 100), Vec4(1, 0, 0, 1));
    const paint = [corner, corner, corner, corner, corner, corner];
    foreach (side; [-1, 1])
    {
        EffectVertex[] all;
        stand(all, paint, Vec3(10, 0, 2), Vec3(0, 1, 0), Vec3(10 + side * 5, 0, 2));
        assert(all.length == 6 && all[0].position == Vec3(10, 0.5f, 1) && all[0].colour.x == 1);
        assert(abs(all[5].position.x - 10 - side * 0.03f) < 1e-5);
    }
}
