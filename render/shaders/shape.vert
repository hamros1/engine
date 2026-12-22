#version 450 core

layout(location = 0) in vec2 place;     // -1 to 1
layout(location = 1) in vec4 colour;
out vec4 tint;

void main()
{
    tint = colour;
    gl_Position = vec4(place, 0.0, 1.0);
}
