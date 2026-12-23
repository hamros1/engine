
in vec3 place;
flat in float veiled;
out vec4 result;

void main()
{
    if (gl_FrontFacing || veiled > 0.5 && !toned(gl_FragCoord.xy))
        discard;
    result = vec4(fog.z > 0.5 ? vec3(0.0) : fogged(vec3(0.03, 0.01, 0.05), place), 1.0);
}
