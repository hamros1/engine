// The outline: the same model a little larger, seen from inside. Follows model.vert.
void inked(vec3 normal)
{
    vec4 way = projection * vec4(normal, 0.0);
    float aspect = length(right.xyz) / length(up.xyz);
    vec2 across = vec2(way.x * aspect, way.y);
    float wide = (look.w >= 0.0 ? 2.0 : 1.1) * fog.w / 900.0 *      // places about half as wide as bodies
        clamp(16.0 / gl_Position.w, 0.35, 1.0);
    gl_Position.xy += across / max(length(across), 0.0001) * wide * gl_Position.w / vec2(aspect, 1.0);
}
