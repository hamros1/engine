in vec4 tint;
out vec4 result;

void main()
{
    result = fog.z > 0.5 ? vec4(vec3(step(0.35, max(tint.r, max(tint.g, tint.b)))), tint.a) : tint;
}
