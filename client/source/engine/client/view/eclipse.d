/// A blow that spares only whoever stands close to its caster, while it is wound up: the light in the sky goes out, the ground says deadly out to every
/// side, and the shadow in the middle says safe. Only a picture. Which spells do this the rules say, see TargetRule. Everything here is ours.
module engine.client.view.eclipse;

import engine.core.math : lerp, Vec3, Vec4;
import engine.game.defs : EffectKind, Shape;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.scene.effects : EffectVertex, Triangles;
import std.algorithm : clamp, max, min;
import std.math : cos, PI, sin;

struct Eclipse
{
    private enum float falls = 0.5f, lifts = 0.4f;      /// seconds until it is dark, and until it is light again
    private float dark_ = 0, clock = 0;

    /// 0: the light is as always. 1: it is out.
    float dark() const pure nothrow @nogc @safe
    {
        return dark_;
    }

    /// In a crowd it is dark only for its caster and for the other side.
    void advance(const World world, float seconds, UnitId own = UnitId.init) @safe
    {
        clock += seconds;
        bool isCast;
        foreach (ref unit; world.units)
            if (!own || unit.id == own || unit.side != world.unit(own).side)
                isCast |= shadowOf(world, unit) > 0;
        dark_ = clamp(dark_ + (isCast ? seconds / falls : -seconds / lifts), 0, 1);
    }

    void draw(ref Triangles vertices, const World world, ubyte side, Vec4 friendly, Vec4 hostile) const
    {
        foreach (ref unit; world.units)
            if (const inner = shadowOf(world, unit))
                floor(vertices, unit, inner, unit.cast_.length.count ? 1 - (unit.cast_.ends - world.now).count / float(unit.cast_.length.count) : 1,
                    unit.side == side ? friendly : hostile, unit.side == side ? hostile : friendly);
    }

    private void floor(ref Triangles vertices, const ref Unit unit, float inner, float share, Vec4 deadly, Vec4 safe) const
    {
        enum float lift = 0.06f, far = 45, rim = 0.35f;
        const centre = unit.body_.position + Vec3(0, 0, lift);
        void ring(float from, float to, Vec4 colour, float alpha)
        {
            enum sides = 64;
            const tint = Vec4(colour.x, colour.y, colour.z, alpha);
            Vec3 at(size_t i, float out_) { return centre + Vec3(cos(2 * PI * i / sides), sin(2 * PI * i / sides), 0) * out_; }
            foreach (i; 0 .. sides)
                foreach (corner; [at(i, from), at(i + 1, from), at(i, to), at(i, to), at(i + 1, from), at(i + 1, to)])
                    vertices ~= EffectVertex(corner, tint);
        }
        const blood = Vec4(deadly.x * 0.75f, deadly.y * 0.12f, deadly.z * 0.3f, 1);
        // It closes in from far away and has reached the shadow when the blow falls.
        const front = lerp(far, inner + rim, min(1, share * 1.05f));
        ring(inner + rim, far, blood, 0.20f);
        if (front < far)
            ring(front, far, blood, 0.34f);
        ring(front, front + 0.5f, deadly, 0.9f);
        // Arrows on the ground run into the shadow.
        enum arrows = 12;
        foreach (i; 0 .. arrows)
            foreach (n; 0 .. 2)
            {
                const angle = 2 * PI * i / arrows, run = 1 - (clock * 0.9f + n * 0.5f) % 1.0f, near = inner + 0.8f + run * 6;
                const outward = Vec3(cos(angle), sin(angle), 0), across = Vec3(-outward.y, outward.x, 0);
                const tint = Vec4(safe.x, safe.y, safe.z, 0.85f * min(1, 4 * min(run, 1 - run)));
                const lifted = centre + Vec3(0, 0, 0.02f);
                foreach (corner; [lifted + outward * near, lifted + outward * (near + 1.1f) + across * 0.6f, lifted + outward * (near + 1.1f) - across * 0.6f])
                    vertices ~= EffectVertex(corner, tint);
            }
        // Inside it is calm, in the colour of friends.
        const beat = 0.85f + 0.15f * sin(clock * 6);
        ring(0, inner, Vec4(safe.x * 0.35f, safe.y * 0.45f, safe.z * 0.7f, 1), 0.42f);
        ring(inner - 0.9f, inner - 0.55f, safe, 0.55f * beat);
        ring(inner - rim, inner, Vec4(1, 1, 1, 1), 0.95f);
        ring(inner, inner + rim, deadly, 1);
    }
}

/// How far the shadow reaches of what this unit winds up. 0: it winds up nothing of the kind.
private float shadowOf(const World world, const ref Unit unit) @safe
{
    if (unit.alive && !unit.gone && unit.cast_.spell)
        foreach (ref effect; world.rules.effectsOf(unit.cast_.spell))
            if (effect.kind == EffectKind.schoolDamage && effect.targets.shape == Shape.circle && effect.targets.everywhere && effect.targets.innerRadius)
                return effect.targets.innerRadius;
    return 0;
}
