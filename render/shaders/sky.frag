
in vec3 way;
out vec4 result;

// Where each band begins, as part of a full circle counted from straight above.
const float starts[6] = float[](0.0, 0.17, 0.2, 0.23, 0.24, 0.25);

float dots(vec2 p)
{
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float waves(vec2 p)
{
    vec2 cell = floor(p), part = fract(p);
    part = part * part * (3.0 - 2.0 * part);
    return mix(mix(dots(cell), dots(cell + vec2(1.0, 0.0)), part.x),
        mix(dots(cell + vec2(0.0, 1.0)), dots(cell + vec2(1.0, 1.0)), part.x), part.y);
}

float heaps(vec2 p)
{
    return waves(p) * 0.55 + waves(p * 2.1 + 7.0) * 0.28 + waves(p * 4.3 + 3.0) * 0.17;
}

// A huge sun low over the horizon and clouds in two flat tones with a black edge.
vec3 drawn(vec3 colour, vec3 look)
{
    vec2 flatSun = normalize(towardsSun.xy);
    vec3 low = normalize(vec3(flatSun, 0.3));
    float near = acos(clamp(dot(look, low), -1.0, 1.0));
    colour = mix(colour, bands[5].rgb * vec3(1.0, 1.1, 1.1), 0.5 * step(near, 0.42));
    colour = mix(colour, vec3(1.0, 0.93, 0.72), step(near, 0.30));
    if (look.z < 0.02)
        return colour;
    vec2 at = look.xy / (look.z + 0.22) * 1.5;
    float here = heaps(at), sunward = heaps(at + flatSun * 0.22);
    float cloud = step(0.56, here), edge = step(0.545, here) - cloud;
    vec3 tone = here > sunward + 0.01 ? bands[5].rgb * vec3(1.0, 1.35, 1.35) : mix(bands[0].rgb, bands[5].rgb, 0.42);
    colour = mix(colour, tone, cloud);
    return mix(colour, vec3(0.05, 0.02, 0.08), edge);
}

void main()
{
    float angle = acos(clamp(normalize(way).z, -1.0, 1.0)) / 6.2831853;
    vec3 colour = bands[0].rgb;
    for (int i = 1; i < 6; i++)
        colour = mix(colour, bands[i].rgb, clamp((angle - starts[i - 1]) / (starts[i] - starts[i - 1]), 0.0, 1.0));
    if (fog.w > 0.0)
        colour = drawn(colour, normalize(way));
    result = vec4(fog.z > 0.5 ? vec3(0.0) : colour, 1.0);
}
