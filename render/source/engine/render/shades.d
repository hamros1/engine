/// Bodies that one sees through. Drawn as they come, every horn, arm and lock of hair behind another would show through it, and a body would fall apart as it
/// fades. So first all of them leave only their depth, body and outline, and then colour goes to nothing but what was the nearest: each point gets it once.
module engine.render.shades;

import engine.gpu.gpu;

package struct Shades
{
    private Pipeline[2] depth, colour;      /// of the body and of its outline

    /// Both shapes with the vertex layout of models.
    this(Gpu gpu, PipelineShape body_, PipelineShape outline)
    {
        foreach (i, shape; [body_, outline])
        {
            shape.twoSided = true;
            shape.unseen = true;
            shape.depth = DepthMode.testAndWrite;
            depth[i] = gpu.createPipeline(shape);
            shape.unseen = false;
            shape.depth = DepthMode.same;
            shape.blend = BlendMode.alpha;
            colour[i] = gpu.createPipeline(shape);
        }
    }

    /// Gives the number of draws.
    uint draw(Gpu gpu, const Draw[] all) const
    {
        foreach (pass; [&depth, &colour])
            foreach (ref pipeline; *pass)
                foreach (ref what; all)
                    gpu.draw(pipeline, what);
        return cast(uint) all.length * 4;
    }
}
