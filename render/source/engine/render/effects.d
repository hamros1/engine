/// A single transparent pass between the world and the interface.
module engine.render.effects;

import engine.gpu.gpu;
import engine.scene.effects : EffectVertex;

package struct Effects
{
    private Pipeline pipeline;
    private Buffer vertices, indices;
    private uint capacity;

    this(Gpu gpu)
    {
        PipelineShape shape = {name: "effects", depth: DepthMode.test, twoSided: true, blend: BlendMode.alpha};
        shape.vertexShader = import("shared.glsl") ~ import("effect.vert");
        shape.fragmentShader = import("shared.glsl") ~ import("effect.frag");
        shape.slots = [VertexSlot(EffectVertex.sizeof)];
        shape.attributes = [
            Attribute(0, 0, AttributeKind.float3, EffectVertex.position.offsetof),
            Attribute(1, 0, AttributeKind.float4, EffectVertex.colour.offsetof),
        ];
        pipeline = gpu.createPipeline(shape);
        vertices = gpu.createChangingBuffer();
        indices = gpu.createChangingBuffer();
    }

    void draw(Gpu gpu, const(EffectVertex)[] triangles)
    {
        const count = cast(uint) triangles.length;
        if (count > capacity)
        {
            auto order = new uint[count];
            foreach (i; 0 .. count)
                order[i] = i;
            gpu.replace(indices, order);
            capacity = count;
        }
        gpu.replace(vertices, triangles);
        Draw what = {indices: indices, indexCount: count};
        what.vertices = (&vertices)[0 .. 1];
        gpu.draw(pipeline, what);
    }
}
