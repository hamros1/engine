/// The little-endian output of apps/cook/import_scene.py. One matte surface, optional colours of its own and optional rigid joints.
module engine.assets.cooked;

import engine.assets.animation : Bone, BoneRole, Clip, Marker, Track;
import engine.assets.files : FileSource;
import engine.assets.model : Model, Part, TextureSlot, TextureUse;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.bytes : ByteReader, WireException;
import engine.core.math : length, Quat, Vec2, Vec3;
import std.conv : text;
import std.math : isFinite;

struct Mesh
{
    Model model;
    TextureData colours;    /// one pixel for each colour that the mesh brings, where its corners point. Without a level it has the colour of its row
    Bone[] bones;
    Clip[] clips;
    string clipsOf;         /// the file whose clips it moves with, instead of its own. See Meshes
}

/// The meshes of one source of files. Each file is read once, and bodies that share clips hold the same ones.
final class Meshes
{
    private FileSource files;
    private Mesh[string] known;

    this(FileSource files)
    {
        this.files = files;
    }

    Mesh read(string path)
    {
        auto mesh = alone(path);
        if (mesh.clipsOf.length == 0)
            return mesh;
        const where = text(path, " cannot take the clips of ", mesh.clipsOf, ": ");
        auto other = alone(mesh.clipsOf);
        if (other.clips.length == 0)
            throw new WireException(where ~ "that has none of its own");
        if (mesh.bones.length != other.bones.length)
            throw new WireException(text(where, "it has ", mesh.bones.length, " joints and not ", other.bones.length));
        foreach (i, ref bone; mesh.bones)
            if (bone.parent != other.bones[i].parent || length(bone.pivot - other.bones[i].pivot) > 0.001f)
                throw new WireException(text(where, "joint ", i, " differs"));
        mesh.clips = other.clips;
        return mesh;
    }

    private Mesh alone(string path)
    {
        if (auto found = path in known)
            return *found;
        return known[path] = readMesh(files.read(path));
    }
}

private void check(bool valid) @safe
{
    if (!valid)
        throw new WireException("invalid cooked asset");
}

private float scalar(ref ByteReader input) @safe
{
    const value = input.get!float;
    check(value.isFinite);
    return value;
}

private Vec3 vector(ref ByteReader input) @safe
{
    return Vec3(scalar(input), scalar(input), scalar(input));
}

Mesh readMesh(const(ubyte)[] bytes) @safe
{
    auto input = ByteReader(bytes);
    check(input.take(4) == cast(const(ubyte)[]) "MSH4");
    const vertices = input.get!uint, indices = input.get!uint;
    const joints = input.get!ushort, actions = input.get!ushort;
    check(vertices > 0 && vertices <= 1_000_000 && indices > 0 && indices <= 3_000_000 && indices % 3 == 0);
    check(joints <= 256 && actions <= 256 && (joints != 0 || actions == 0));
    check(vertices * 32 + indices * 4 <= input.remaining);
    Mesh mesh;
    mesh.model.vertices.length = vertices;
    foreach (ref v; mesh.model.vertices)
    {
        v.position = vector(input);
        v.normal = vector(input);
        v.bones[] = input.take(4);
        v.weights[] = input.take(4);
        uint sum;
        foreach (i, bone; v.bones)
        {
            check(joints ? bone < joints : bone == 0);
            sum += v.weights[i];
        }
        check(sum == (joints ? 255 : 0));
    }
    mesh.model.indices.length = indices;
    foreach (ref index; mesh.model.indices)
    {
        index = input.get!uint;
        check(index < vertices);
    }
    const colours = cast(uint) input.count!ushort(256, 4);
    if (colours)
    {
        ubyte[] row;
        foreach (_; 0 .. colours)
            row ~= input.take(4);
        mesh.colours = TextureData(PixelFormat.rgba8, colours, 1, [row]);
        foreach (ref v; mesh.model.vertices)
        {
            const colour = input.get!ubyte;
            check(colour < colours);
            v.uv = Vec2((colour + 0.5f) / colours, 0.5f);
        }
    }
    Part part = {indexCount: indices};
    part.material.shines = colours > 0;
    mesh.model.parts = [part];
    mesh.model.textures = [TextureUse(TextureSlot.other)];
    mesh.bones.length = joints;
    foreach (i, ref bone; mesh.bones)
    {
        bone.parent = input.get!short;
        check(bone.parent >= -1 && bone.parent < cast(int) i);
        bone.pivot = vector(input);
        bone.role = input.get!BoneRole;
    }
    // A point belongs to one bone. Items and bodies share the same bind space.
    enum pointBytes = uint.sizeof + ushort.sizeof + 3 * float.sizeof;
    mesh.model.attachments.length = input.count!ushort(ushort.max, pointBytes);
    bool[uint] seen;
    foreach (ref point; mesh.model.attachments)
    {
        point.id = input.get!uint;
        check(point.id !in seen);
        seen[point.id] = true;
        point.bone = input.get!ushort;
        check(point.bone < joints);
        point.position = vector(input);
    }
    mesh.clipsOf = input.text!ubyte(ubyte.max);
    check(mesh.clipsOf.length == 0 || (joints != 0 && actions == 0));
    mesh.clips.length = actions;
    foreach (ref clip; mesh.clips)
    {
        clip.number = input.get!ushort;
        clip.blend = input.get!ushort;
        clip.weight = 1;
        const frames = input.get!ushort, markers = input.get!ushort;
        check(frames >= 2 && markers <= frames && frames * (4 + 28 * joints) + 6 * markers <= input.remaining);
        uint previous;
        foreach (_; 0 .. markers)
        {
            const name = input.text!ubyte(ubyte.max);
            const at = input.get!uint;
            check(name.length && at >= previous);
            clip.markers ~= Marker(name, at);
            previous = at;
        }
        auto times = new uint[frames];
        auto moves = new Vec3[][](joints, frames);
        auto turns = new Quat[][](joints, frames);
        foreach (i, ref time; times)
        {
            time = input.get!uint;
            check(i ? time > times[i - 1] : time == 0);
            foreach (j; 0 .. joints)
            {
                moves[j][i] = vector(input);
                const q = vector(input);
                turns[j][i] = Quat(q.x, q.y, q.z, scalar(input));
            }
        }
        clip.length = times[$ - 1];
        check(previous <= clip.length);
        clip.bones.length = joints;
        foreach (j, ref track; clip.bones)
        {
            track.move = Track!Vec3(times, moves[j]);
            track.turn = Track!Quat(times, turns[j]);
        }
    }
    check(input.empty);
    return mesh;
}

/// A single square RGBA8 level, tightly packed top to bottom.
TextureData readSquare(const(ubyte)[] bytes) @safe
{
    for (uint side = 1; side <= 4096; side *= 2)
        if (bytes.length == 4 * side * side)
            return TextureData(PixelFormat.rgba8, side, side, [bytes]);
    throw new WireException("invalid RGBA picture size");
}
