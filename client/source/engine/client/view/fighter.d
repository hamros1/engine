/// A prepared body, its equipment and the instances it contributes to a frame.
module engine.client.view.fighter;

import engine.assets.animation : Bone;
import engine.assets.model : Attachment, Vertex;
import engine.client.sounds : SoundingBody;
import engine.client.view.bodies : BodyChange;
import engine.client.view.fitting : Fit;
import engine.client.view.motions : Motion, MotionSet;
import engine.client.view.stage : Look;
import engine.core.math : Mat4, Quat, Vec3;
import engine.game.defs : ClassId, Hand, SpellId;
import engine.game.looks : LookId;
import engine.scene.frame : AssetId, Fill, Instance;
import engine.uimodel.views : barPlaces;
import std.algorithm : canFind, countUntil;
import std.conv : text;

/// Somebody who takes part.
struct Side
{
    const(Fighter)* fighter;
    ClassId class_;
    SpellId[barPlaces] bar;
    LookId look;            /// only for whoever has this look. Without one it is the body of the class
    Motion stance;          /// with a look: how they stand, whatever stance the class has
}

/// The body of somebody of this class with these looks.
ref const(Side) bodyFor(return const Side[] bodies, ClassId class_, const uint[] looks)
{
    const own = bodies.countUntil!(side => side.look && looks.canFind(side.look.value));
    const at = own >= 0 ? own : bodies.countUntil!(side => side.class_ == class_ && !side.look);
    if (at < 0)
        throw new Exception(text("there is no body for class ", class_.value));
    return bodies[at];
}

/// What carries an item, and how it sits there.
private struct Grip
{
    int bone = -1;
    Mat4 place;
}

/// A body that can move, with what it wears and holds.
struct Fighter
{
    AssetId model;
    const(ushort)[] shapes;
    bool isCut;                     /// it can wear clothes: see clothing
    const(Fill)[] fills;
    const(Attachment)[] attachments;
    private Instance[] attached;    /// their places are not used
    uint[Hand.max + 1] handPoints;
    private bool[] grown;           /// those that grow out of the arm
    private uint[] points;          /// where each of them is, as an attachment
    private Grip[] grips;
    const(Bone)[] bones;
    MotionSet motions;
    uint[Hand.max + 1] weapons;
    uint armour;            /// WoW's number for the material on the chest
    float eyes = 0;                 /// the height that the camera looks from
    float circle = 0;               /// the radius of the circle under it
    float size = 1;                 /// of the whole body, against its mesh
    const(BodyChange)[] changes;    /// what an aura makes of it

    Fit fit;
    Vec3 bladeTip;                  /// of the main hand's weapon, in the space of the bone that carries it
    int bladeBone = -1;

    void attach(uint point, Instance item, const(Vertex)[] vertices, bool forearm = false)
    {
        const grip = gripOf(point, forearm);
        points ~= point;
        attached ~= item;
        grown ~= forearm;
        grips ~= grip;
        if (point == handPoints[Hand.main])
        {
            import engine.core.math : lengthSquared;
            Vec3 far;
            foreach (ref v; vertices)
                if (lengthSquared(v.position) > lengthSquared(far))
                    far = v.position;
            bladeTip = grip.place.transformPoint(far);
            bladeBone = grip.bone;
        }
    }

    /// In the hand, or along the arm from the elbow. Items and bodies share the bind pose.
    private Grip gripOf(uint point, bool forearm) const
    {
        import engine.core.math : cross, normalized;
        foreach (ref at; attachments)
            if (at.id == point)
            {
                const elbow = forearm ? bones[at.bone].parent : -1;
                if (elbow < 0)
                    return Grip(at.bone, Mat4.transform(at.position));
                const along = normalized(bones[at.bone].pivot - bones[elbow].pivot);
                const side = normalized(cross(Vec3(0, 0, 1), along)), back = cross(along, side);
                const from = bones[elbow].pivot;
                Mat4 place;
                place.m = [along.x, along.y, along.z, 0, side.x, side.y, side.z, 0, back.x, back.y, back.z, 0, from.x, from.y, from.z, 1];
                return Grip(elbow, place);
            }
        return Grip.init;
    }

    /// Something grows out of its arm.
    bool isArmed() const
    {
        return grown.canFind(true);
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

    static Mat4 placeAt(Vec3 feet, float hips, float size)
    {
        return Mat4.transform(feet, Quat.around(Vec3(0, 0, 1), hips), Vec3(size, size, size));
    }

    /// Where its name belongs, over the head: WoW's point 18, which follows the bones.
    Vec3 nameAt(Vec3 feet, float hips, const(Mat4)[] matrices, float size = 1) const
    {
        foreach (ref point; attachments)
            if (point.id == 18)
                return (placeAt(feet, hips, size) * matrices[point.bone]).transformPoint(point.position);
        return feet + Vec3(0, 0, eyes + 0.4f) * size;
    }

    /// The body and what hangs on it, standing there with these bones. Changed: its forearms are something else now.
    Instance[] instances(Vec3 feet, float hips, const(Mat4)[] matrices, bool changed = false, float size = 1, const(BodyChange)* change = null) const
    {
        const place = placeAt(feet, hips, size);
        Instance body_ = {model: model, place: place, shapes: shapes, fills: fills, bones: matrices};
        if (change)
        {
            body_.fills = change.fills;
            if (change.model != AssetId.init)
                body_.model = change.model;
        }
        Instance[] all;
        all.reserve(1 + attached.length);
        all ~= body_;
        foreach (i, ref thing; attached)
        {
            if (grips[i].bone < 0 || changed && grown[i])
                continue;
            Instance one = {model: thing.model, fills: thing.fills};
            one.place = place * matrices[grips[i].bone] * grips[i].place;
            all ~= one;
        }
        return all;
    }
}
