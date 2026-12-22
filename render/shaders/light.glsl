
vec3 lit(vec3 colour, vec3 normal)
{
    float facing = max(dot(normalize(normal), towardsSun.xyz), 0.0);
    if (fog.w > 0.0)
        facing = smoothstep(0.16, 0.19, facing);       // in light or in shadow, nothing between
    return colour * min(ambient.rgb + sun.rgb * facing, vec3(1.0));
}

vec3 fogged(vec3 colour, vec3 place)
{
    float far = clamp((distance(place, eye.xyz) - fog.x) / (fog.y - fog.x), 0.0, 1.0);
    return mix(colour, bands[5].rgb, far);
}
