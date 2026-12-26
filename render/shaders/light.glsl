
// A lamp lights what is turned to it, softly less until its reach ends.
float lamplit(vec3 normal, vec3 place)
{
    float most = 0.0;
    for (int i = 0; i < int(lampLight.w); i++)
    {
        vec3 way = lamps[i].xyz - place;
        float share = length(way) / lamps[i].w;
        if (share < 1.0 && dot(normal, way) > -0.15 * lamps[i].w * share)
            most = max(most, 1.0 - smoothstep(0.25, 1.0, share));
    }
    return most;
}

// Soft stains, 0 to 1. Ours.
float stains(vec3 at)
{
    vec3 cell = floor(at), part = fract(at);
    part = part * part * (3.0 - 2.0 * part);
    float corner[8];
    for (int i = 0; i < 8; i++)
        corner[i] = fract(sin(dot(cell + vec3(i & 1, (i >> 1) & 1, i >> 2), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
    vec4 along = mix(vec4(corner[0], corner[2], corner[4], corner[6]), vec4(corner[1], corner[3], corner[5], corner[7]), part.x);
    vec2 across = mix(along.xz, along.yw, part.y);
    return mix(across.x, across.y, part.z);
}

// Stone and ground that have been used: large stains and small ones.
vec3 worn(vec3 colour, vec3 place)
{
    return fog.w > 0.0 ? colour * (0.83 + 0.23 * stains(place * 0.8) + 0.11 * stains(place * 5.5)) : colour;
}

vec3 lit(vec3 colour, vec3 normal, vec3 place)
{
    float facing = max(dot(normalize(normal), towardsSun.xyz), 0.0);
    if (fog.w > 0.0)
    {
        facing = smoothstep(-0.25, 0.85, dot(normalize(normal), towardsSun.xyz));      // from shadow to light without an edge
        colour = mix(vec3(dot(colour, vec3(0.30, 0.59, 0.11))), colour, 0.78);          // a fifth quieter
    }
    vec3 light = min(ambient.rgb + sun.rgb * facing, vec3(1.0));
    return flared(colour * max(light, lampLight.rgb * lamplit(normalize(normal), place)), colour, normalize(normal), place, 1.0);
}

vec3 fogged(vec3 colour, vec3 place)
{
    float far = clamp((distance(place, eye.xyz) - fog.x) / (fog.y - fog.x), 0.0, 1.0);
    return mix(colour, mix(bands[5].rgb, moonrise.rgb, nightward(normalize(place - eye.xyz))), far);
}

// The dots of a printed screen tone, on a grid turned by 45 degrees: a third of the picture. Ours.
bool toned(vec2 pixel)
{
    vec2 grid = vec2(pixel.x + pixel.y, pixel.x - pixel.y) / 7.0;
    return length(fract(grid) - 0.5) < 0.33;
}

// What is left of an echo: dots that shrink until nothing is there. Ours.
bool gone(vec2 pixel, float share)
{
    vec2 grid = vec2(pixel.x + pixel.y, pixel.x - pixel.y) / 9.0;
    return length(fract(grid) - 0.5) > 0.75 * sqrt(share);
}

// What is thin and in the way: nothing of it is left just before the camera, which may stand inside it. Yards, ours.
float thinned(float share, vec3 place)
{
    return share * smoothstep(1.0, 4.0, distance(place, eye.xyz));
}

// Of what gives way, the foot is always drawn, so that one sees where it stands and blocks.
bool isFoot(float gives, vec3 place)
{
    return gives > 0.5 && place.z <= clear.z;
}

// Of ground, and of what players build, only that goes which is no further than the body.
bool staysAhead(float gives, vec3 place)
{
    return gives > 2.5 && dot(place.xy, normalize(forward.xy)) > clear.w;
}

// What gives way and is close before the camera, measured straight ahead, so that a wall goes as a whole.
bool tooClose(vec2 pixel, vec3 place)
{
    float ahead = dot(place - eye.xyz, forward.xyz);
    return ahead < clear.y && !isFoot(1.0, place) && (ahead < clear.x || gone(pixel, (ahead - clear.x) / (clear.y - clear.x)));
}
