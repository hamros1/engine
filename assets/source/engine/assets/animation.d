/// Bones and how they move. Nothing here knows which clip means what.
module engine.assets.animation;

import engine.core.math : Quat, Vec3;

/// Bones that code may ask for by what they are.
enum BoneRole : ubyte
{
    none,
    root,       /// above everything that moves
    spine,      /// the upper body: beside the legs, not above them
    waist,      /// the legs
    head,
    rightFinger,    /// the first bone of each, thumb included
    leftFinger,
}

struct Bone
{
    int parent = -1;        /// always an earlier bone
    Vec3 pivot;             /// what it turns around, in the model
    BoneRole role;
}

/// Values at times, in milliseconds. Without any the bone rests.
struct Track(T)
{
    const(uint)[] times;
    const(T)[] values;
}

struct BoneMotion
{
    Track!Vec3 move;
    Track!Quat turn;
    Track!Vec3 size;
}

/// Something that happens at one moment of a clip, such as the hit. The names are those of the file it came from.
struct Marker
{
    string name;
    uint at;                /// in milliseconds
}

struct Clip
{
    uint number;            /// of the kind of clip; several variations share it
    uint variation;
    uint length;            /// in milliseconds, never 0
    uint blend;             /// how long it takes to fade in
    uint weight;            /// how often this variation is chosen
    float groundSpeed = 0;  /// yards a second at which its feet stay in place. 0 where they do not walk
    BoneMotion[] bones;     /// one for each bone
    Marker[] markers;       /// in the order of time
}

/// The bone with that role, or -1.
int find(const Bone[] bones, BoneRole role) pure nothrow @nogc @safe
{
    foreach (i, ref bone; bones)
        if (bone.role == role)
            return cast(int) i;
    return -1;
}
