#version 450 core

layout(location = 0) in vec4 place;     // left, top, right, bottom: -1 to 1
layout(location = 1) in vec4 part;
layout(location = 2) in vec4 colour;
layout(location = 3) in vec2 look;      // whether it has a picture, and the sweep

out vec2 uv;
out vec2 inside;
out vec4 tint;
flat out vec2 kind;

void main()
{
    vec2 corner = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    inside = corner;
    uv = mix(part.xy, part.zw, corner);
    tint = colour;
    kind = look;
    gl_Position = vec4(mix(place.xy, place.zw, corner), 0.0, 1.0);
}
