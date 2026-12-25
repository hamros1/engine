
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

// Stars as small hard points, one in every second cell of a net over the sky.
float stars(vec3 look)
{
    vec2 net = vec2(atan(look.y, look.x) * 26.0 * sqrt(max(1.0 - look.z * look.z, 0.05)), asin(look.z) * 26.0);
    vec2 cell = floor(net), at = fract(net) - 0.2 - 0.6 * vec2(dots(cell + 3.0), dots(cell + 11.0));
    float size = 0.03 + 0.07 * pow(dots(cell + 5.0), 6.0);
    // the large ones have four points
    float cross_ = min(abs(at.x) + 5.0 * abs(at.y), abs(at.y) + 5.0 * abs(at.x));
    return step(dots(cell), 0.5) * max(step(length(at), size), step(cross_, size * 3.0 - 0.12));
}

// The grey seas of a moon that stands there.
vec3 moonlike(vec3 look, vec2 flatWay)
{
    float seas = step(0.57, heaps(vec2(dot(look, vec3(-flatWay.y, flatWay.x, 0.0)), look.z) * 9.0 + 2.6));
    return mix(vec3(1.0, 0.97, 0.86), vec3(0.86, 0.84, 0.80), seas);
}

// Where day meets night: opposite the sun the stars are out and a full moon has risen, two thirds as wide. Ours.
vec3 dusk(vec3 colour, vec3 look, float dark)
{
    vec2 flatMoon = -normalize(towardsSun.xy);
    float up = smoothstep(0.0, 0.75, look.z), near = acos(clamp(dot(look, normalize(vec3(flatMoon, 0.27))), -1.0, 1.0));
    colour = mix(colour, mix(moonrise.rgb, moonrise.rgb * vec3(0.16, 0.20, 0.34), sqrt(up)), dark);
    colour = mix(colour, vec3(0.92, 0.95, 1.0), stars(look) * step(0.05, look.z) * dark * dark);
    colour = mix(colour, mix(moonrise.rgb, vec3(0.75, 0.82, 1.0), 0.45), 0.5 * step(near, 0.25));
    return mix(colour, moonlike(look, flatMoon), step(near, 0.20));
}

// A huge moon or sun low over the horizon and soft clouds.
vec3 drawn(vec3 colour, vec3 look)
{
    vec2 flatSun = normalize(towardsSun.xy);
    vec3 middle = normalize(vec3(flatSun, 0.3));
    float near = acos(clamp(dot(look, middle), -1.0, 1.0));
    bool night = ambient.w > 0.5;
    if (night && look.z > 0.02)
        colour = mix(colour, vec3(0.92, 0.95, 1.0), stars(look));
    colour = mix(colour, bands[5].rgb * vec3(1.0, 1.1, 1.1), 0.5 * step(near, 0.42));
    if (night)
    {
        colour = mix(colour, bands[5].rgb * 1.5, 0.5 * step(near, 0.355));
        colour = mix(colour, moonlike(look, flatSun), step(near, 0.30));
    }
    else
        colour = mix(colour, vec3(1.0, 0.93, 0.72), step(near, 0.30));
    if (sun.w > 0.0)
    {
        // A black disc moves over it from one side. When it lies there, light breaks out all round.
        vec3 across = vec3(-flatSun.y, flatSun.x, 0.0);
        vec3 before = normalize(middle + across * (1.0 - sun.w) * 0.75);
        float covered = acos(clamp(dot(look, before), -1.0, 1.0));
        float turn = atan(look.z - middle.z, dot(look, across));
        float torn = 0.035 + 0.07 * waves(vec2(turn * 5.0 + 20.0, 3.0)) + 0.10 * step(0.72, waves(vec2(turn * 13.0 + 50.0, 7.0)));
        colour = mix(colour, vec3(1.0, 0.16, 0.12), step(near, 0.30 + torn) * step(0.95, sun.w));
        colour = mix(colour, vec3(0.03, 0.0, 0.03), step(covered, 0.305));
        if (near < 0.42)
            return colour;
    }
    float dark = nightward(look);
    if (dark > 0.0)
        colour = dusk(colour, look, dark);
    if (look.z < 0.02)
        return colour;
    vec2 at = look.xy / (look.z + 0.22) * 1.5;
    float here = heaps(at), sunward = heaps(at + flatSun * 0.22);
    float cloud = 0.8 * smoothstep(0.48, 0.72, here) * smoothstep(0.02, 0.17, look.z);     // thinner towards the horizon, so that they do not end in a line
    vec3 low = mix(bands[5].rgb, moonrise.rgb, dark);
    vec3 tone = mix(mix(bands[0].rgb, low, 0.42), low * vec3(0.95, 1.2, 1.25), smoothstep(-0.05, 0.08, here - sunward));
    return mix(colour, tone, cloud);
}

void main()
{
    vec3 look = normalize(way);
    if (fog.z < 0.5 && throughCut(look))
    {
        result = vec4(behindCut(look), 1.0);
        return;
    }
    float angle = acos(clamp(look.z, -1.0, 1.0)) / 6.2831853;
    vec3 colour = bands[0].rgb;
    for (int i = 1; i < 6; i++)
        colour = mix(colour, bands[i].rgb, clamp((angle - starts[i - 1]) / (starts[i] - starts[i - 1]), 0.0, 1.0));
    if (fog.w > 0.0)
        colour = drawn(colour, look);
    result = vec4(fog.z > 0.5 ? vec3(0.0) : realmSky(colour, look), 1.0);
}
