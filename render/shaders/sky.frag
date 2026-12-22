
in vec3 way;
out vec4 result;

// Where each band begins, as part of a full circle counted from straight above.
const float starts[6] = float[](0.0, 0.17, 0.2, 0.23, 0.24, 0.25);

void main()
{
    float angle = acos(clamp(normalize(way).z, -1.0, 1.0)) / 6.2831853;
    vec3 colour = bands[0].rgb;
    for (int i = 1; i < 6; i++)
        colour = mix(colour, bands[i].rgb, clamp((angle - starts[i - 1]) / (starts[i] - starts[i - 1]), 0.0, 1.0));
    result = vec4(fog.z > 0.5 ? vec3(0.0) : colour, 1.0);
}
