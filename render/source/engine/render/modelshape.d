/// How the corners of models lie in memory for the graphics card, and the programs that draw them.
module engine.render.modelshape;

import engine.assets.model : Vertex;
import engine.core.math : Vec4;
import engine.gpu.gpu;

package struct InstanceData
{
    Vec4[3] rows;
    Vec4 look, echo;
    float dye = 0;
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
        Attribute(10, 1, AttributeKind.float1, InstanceData.dye.offsetof),
    ];
    return shape;
}
