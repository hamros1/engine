in vec4 tint;
out vec4 result;

void main()
{
    result = tint;
    if (tint.a > 1.5)
        result.a = 1.0;
    else if (fog.w > 0.0)
    {
        // Flat steps with hard edges, and the thickest is brighter: drawn light, not real light.
        float step_ = floor(tint.a * 4.0 + 0.6) / 4.0;
        result = vec4(mix(tint.rgb, vec3(1.0), 0.45 * step(0.7, step_) * step(0.45, max(tint.r, max(tint.g, tint.b)))), step_);
    }
    if (fog.z > 0.5)
        result.rgb = vec3(step(0.35, max(tint.r, max(tint.g, tint.b))));
}
