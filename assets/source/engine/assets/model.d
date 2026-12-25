/// Anything made of triangles: a body, a sword, a prop, a building. Yards, z up, the front towards +x, counter-clockwise from outside.
module engine.assets.model;

import engine.core.math : Mat4, Vec2, Vec3;

struct Vertex
{
    Vec3 position;
    Vec3 normal;
    Vec2 uv;                /// v grows downwards
    ubyte[4] bones;
    ubyte[4] weights;       /// add up to 255; for what has no skeleton all 0, or the way of its outline from 0 to 255 and then 255, or 128 to 254 for how wide a hand drew it
}

enum Blend : ubyte
{
    opaque,
    cutout,         /// a pixel is there or not
    alpha,
    add,            /// ignores alpha
    addAlpha,
    multiply,
    multiplyTwice,  /// a middle grey changes nothing
}

align(8) struct Material
{
    Blend blend;
    bool unlit, noFog, twoSided, noDepthTest, noDepthWrite;
    bool shines;            /// the clearer its picture, down to a half, the less shadow and fog change the colour. Ours
    ushort texture;         /// number in Model.textures
}

/// A range of triangles with one material. Parts with the same shape number belong together.
struct Part
{
    ushort shape;           /// 0 always shows; others are chosen, such as a hairstyle or gloves
    ubyte layer;            /// above 0: drawn on top of the same triangles again
    uint firstIndex, indexCount;
    Material material;
}

/// What fills a texture that the model does not name itself.
enum TextureSlot : ubyte
{
    file = 0,
    body_ = 1,
    item = 2,
    hair = 6,
    extraSkin = 8,
    creature1 = 11, creature2 = 12, creature3 = 13,
    other = 255,
}

struct TextureUse
{
    TextureSlot slot;
    string path;            /// only for TextureSlot.file
    bool repeatU, repeatV;
}

/// A named place on a body, such as a hand.
struct Attachment
{
    uint id;
    ushort bone;
    Vec3 position;
}

struct Model
{
    Vertex[] vertices;
    uint[] indices;
    Part[] parts;
    TextureUse[] textures;
    Attachment[] attachments;
    /// What blocks movement: corners of triangles, three by three. Not the triangles that are drawn.
    Vec3[] solid;
}

/// One model in the world.
struct Placement
{
    uint id;                /// the same thing listed twice has the same id
    string path;
    Mat4 place;
}
