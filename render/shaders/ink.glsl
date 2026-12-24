// The outline: the same model a little larger, seen from inside. Follows model.vert.
void inked(vec3 normal)
{
    vec4 way = projection * vec4(normal, 0.0);
    float aspect = length(right.xyz) / length(up.xyz);
    vec2 across = vec2(way.x * aspect, way.y);
    float wide = (look.w >= 0.0 ? 2.0 : 1.1) * fog.w / 900.0 *      // places about half as wide as bodies
        clamp(16.0 / gl_Position.w, 0.35, 1.0);
    float depth;
    if (person < 0.5 && forward.w > 0.5 && realmOf(place, depth) >= 0 && depth > 0.0)
        wide *= 1.3 + 0.9 * chanceAt(floor(place * 2.0) + mod(towardsSun.w, 4.0));      // a rougher hand, never still
    gl_Position.xy += across / max(length(across), 0.0001) * wide * gl_Position.w / vec2(aspect, 1.0);
    if (look.w >= 0.0)
    {
        // Far away the ink of each lock of hair would cover the face. So it sinks behind what is just behind it, and the outline of the whole stays.
        vec3 sunk = place + normalize(place - eye.xyz) * 0.14 * clamp((gl_Position.w - 5.0) / 10.0, 0.0, 1.0);
        vec4 deeper = projection * vec4(sunk, 1.0);
        gl_Position.z = deeper.z / deeper.w * gl_Position.w;
    }
}
