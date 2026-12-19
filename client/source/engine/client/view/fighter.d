/// A prepared body, its equipment and the instances it contributes to a frame.
module engine.client.view.fighter;

import engine.assets.animation : Bone;
import engine.assets.model : Attachment, Vertex;
import engine.client.sounds : SoundingBody;
import engine.client.view.fitting : Fit;
import engine.client.view.motions : MotionSet;
import engine.client.view.stage : Look;
import engine.core.math : Mat4, Quat, Vec3;
import engine.game.defs : ClassId, Hand, SpellId;
import engine.scene.frame : AssetId, Fill, Instance;
import std.algorithm : canFind;

/// Somebody who takes part.
struct Side
{
    const(Fighter)* fighter;
    ClassId class_;
    SpellId[12] bar;
}

/// A body that can move, with what it wears and holds.
struct Fighter
{
    AssetId model;
    const(ushort)[] shapes;
    const(Fill)[] fills;
    const(Attachment)[] attachments;
    private Instance[] attached;    /// their places are not used
    uint[Hand.max + 1] handPoints;
    private uint[] points;          /// where each of them is, as an attachment
    const(Bone)[] bones;
    MotionSet motions;
    uint[Hand.max + 1] weapons;
    uint armour;            /// WoW's number for the material on the chest
    float eyes = 0;                 /// the height that the camera looks from
    float circle = 0;               /// the radius of the circle under it

    Fit fit;
    Vec3 bladeTip;

    void attach(uint point, Instance item, const(Vertex)[] vertices)
    {
        points ~= point;
        attached ~= item;
        if (point == handPoints[Hand.main])
        {
            import engine.core.math : lengthSquared;
            foreach (ref v; vertices)
                if (lengthSquared(v.position) > lengthSquared(bladeTip))
                    bladeTip = v.position;
        }
    }

    bool holds(uint hand) const
    {
        return points.canFind(hand);
    }

    Look look() const return
    {
        Look result = {bones: bones, motions: &motions, weapons: weapons};
        result.holds = [holds(handPoints[Hand.main]), holds(handPoints[Hand.off])];
        return result;
    }

    SoundingBody sounding() const
    {
        return SoundingBody(weapons, armour);
    }

    /// Where its name belongs, over the head: WoW's point 18, which follows the bones.
    Vec3 nameAt(Vec3 feet, float hips, const(Mat4)[] matrices) const
    {
        foreach (ref point; attachments)
            if (point.id == 18)
                return (Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips)) * matrices[point.bone]).transformPoint(point.position);
        return feet + Vec3(0, 0, eyes + 0.4f);
    }

    /// The body and what hangs on it, standing there with these bones.
    Instance[] instances(Vec3 feet, float hips, const(Mat4)[] matrices) const
    {
        const place = Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips));
        Instance body_ = {model: model, place: place, shapes: shapes, fills: fills, bones: matrices};
        Instance[] all = [body_];
        foreach (i, ref thing; attached)
            foreach (ref point; attachments)
                if (point.id == points[i])
                {
                    Instance one = {model: thing.model, fills: thing.fills};
                    one.place = place * matrices[point.bone] * Mat4.transform(point.position);
                    all ~= one;
                }
        return all;
    }
}
