
// A lamp lights what is turned to it in two flat steps, with a hard edge where each ends.
float lamplit(vec3 normal, vec3 place)
{
    float most = 0.0;
    for (int i = 0; i < int(lampLight.w); i++)
    {
        vec3 way = lamps[i].xyz - place;
        float share = length(way) / lamps[i].w;
        if (share < 1.0 && dot(normal, way) > -0.15 * lamps[i].w * share)
            most = max(most, share < 0.55 ? 1.0 : 0.45);
    }
    return most;
}

vec3 lit(vec3 colour, vec3 normal, vec3 place)
{
    float facing = max(dot(normalize(normal), towardsSun.xyz), 0.0);
    if (fog.w > 0.0)
        facing = smoothstep(0.16, 0.19, facing);       // in light or in shadow, nothing between
    vec3 light = min(ambient.rgb + sun.rgb * facing, vec3(1.0));
    return colour * max(light, lampLight.rgb * lamplit(normalize(normal), place));
}

vec3 fogged(vec3 colour, vec3 place)
{
    float far = clamp((distance(place, eye.xyz) - fog.x) / (fog.y - fog.x), 0.0, 1.0);
    return mix(colour, bands[5].rgb, far);
}
