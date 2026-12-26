/// How the corners of models lie in memory for the graphics card, and the programs that draw them.
module engine.render.modelshape;

import engine.assets.model : Vertex;
import engine.core.math : length, Mat4, Vec3, Vec4;
import engine.gpu.gpu;
import engine.render.ground : least, most;

package struct InstanceData
{
    Vec4[3] rows;
    Vec4 look, echo;
    float dye = 0, dyedTo = float.max;
}

package enum modelVertex = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("light.glsl") ~ import("hand.glsl") ~ import("model.vert");
package enum modelFragment = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("realms.glsl") ~ import("light.glsl") ~ import("hand.glsl") ~ import("model.frag");

/// The same corners for the body and its outline.
package PipelineShape ofModels(PipelineShape shape)
{
    shape.slots = [VertexSlot(Vertex.sizeof), VertexSlot(InstanceData.sizeof, true)];
    shape.attributes = [
        Attribute(0, 0, AttributeKind.float3, Vertex.position.offsetof),
        Attribute(1, 0, AttributeKind.float3, Vertex.normal.offsetof),
        Attribute(2, 0, AttributeKind.float2, Vertex.uv.offsetof),
        Attribute(3, 1, AttributeKind.float4, 0),
        Attribute(4, 1, AttributeKind.float4, 16),
        Attribute(5, 1, AttributeKind.float4, 32),
        Attribute(6, 1, AttributeKind.float4, InstanceData.look.offsetof),
        Attribute(7, 0, AttributeKind.counts4, Vertex.bones.offsetof),
        Attribute(8, 0, AttributeKind.bytes4, Vertex.weights.offsetof),
        Attribute(9, 1, AttributeKind.float4, InstanceData.echo.offsetof),
        Attribute(10, 1, AttributeKind.float2, InstanceData.dye.offsetof),
    ];
    return shape;
}

/// At least so long. It never becomes shorter: one that does is laid somewhere else when it grows again.
package void reach(T)(ref T[] list, size_t count)
{
    if (list.length < count)
        list.length = 2 * count;
}

package void putRows(ref Vec4[3] rows, const ref Mat4 m) pure nothrow @nogc @safe
{
    static foreach (row; 0 .. 3)
        static foreach (column; 0 .. 4)
            rows[row].tupleof[column] = m.m[column * 4 + row];
}

package void boundsOf(const(Vertex)[] vertices, out Vec3 centre, out float radius)
{
    Vec3 low = vertices[0].position, high = low;
    foreach (ref vertex; vertices)
    {
        low = least(low, vertex.position);
        high = most(high, vertex.position);
    }
    centre = (low + high) / 2;
    radius = length(high - low) / 2;
}
