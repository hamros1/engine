// The outline: the same model a little larger, seen from inside. Follows model.vert.
void inked(vec3 normal, float drawn)       // drawn: how wide a hand has made it here, or -1 for a line by no hand
{
    vec4 way = projection * vec4(normal, 0.0);
    float aspect = length(right.xyz) / length(up.xyz);
    vec2 across = vec2(way.x * aspect, way.y);
    float wide = (look.w >= 0.0 ? 2.0 : 1.1) * fog.w / 900.0 *      // places about half as wide as bodies
        clamp(16.0 / gl_Position.w, 0.35, 1.0);
    if (drawn >= 0.0)
        wide *= drawn * (1.35 - 0.7 * smoothstep(-0.2, 0.9, dot(normalize(normal), towardsSun.xyz)));      // thinner towards the light. Ours
    float depth;
    if (person < 0.5 && forward.w > 0.5 && realmOf(place, depth) >= 0 && depth > 0.0)
        wide *= 1.3 + 0.9 * chanceAt(floor(place * 2.0) + mod(towardsSun.w, 4.0));      // a rougher hand, never still
    gl_Position.xy += across / max(length(across), 0.0001) * wide * gl_Position.w / vec2(aspect, 1.0);
    if (look.w >= 0.0)
    {
        // All ours, in yards. Far away the ink of each lock of hair would cover the face. So it sinks behind what is just behind it, and the outline of the whole stays.
        sink(place, 0.14 * clamp((gl_Position.w - 5.0) / 10.0, 0.0, 1.0) + (left.w > 0.0 ? 0.3 : 0.0));
    }
}
