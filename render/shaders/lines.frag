
in vec3 way;
out vec4 result;

float chance(float n)
{
    return fract(sin(n * 91.345 + towardsSun.w * 17.13) * 43758.5453);
}

void main()
{
    // From the middle of the picture: 1 at its upper edge.
    vec3 seen = way - forward.xyz;
    vec2 from = vec2(dot(seen, right.xyz), dot(seen, up.xyz)) / dot(up.xyz, up.xyz);
    float turn = (atan(from.y, from.x) / 6.2831853 + 0.5) * 150.0;
    float ray = floor(turn);
    float middle = abs(fract(turn) - 0.5) * 2.0;
    // Each is a wedge with its point inwards, and about every second one is left out.
    float start = 0.75 + 0.7 * chance(ray) + (1.0 - eye.w) * 0.5;
    float wide = clamp((length(from) - start) * 1.1, 0.0, 0.9) * step(0.5, chance(ray + 0.37));
    result = vec4(vec3(1.0), step(middle, wide) * 0.75 * min(1.0, eye.w * 2.0));
}
