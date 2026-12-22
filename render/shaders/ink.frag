
in vec3 place;
out vec4 result;

void main()
{
    if (gl_FrontFacing)
        discard;
    result = vec4(fog.z > 0.5 ? vec3(0.0) : fogged(vec3(0.03, 0.01, 0.05), place), 1.0);
}
