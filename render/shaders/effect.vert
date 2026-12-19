layout(location = 0) in vec3 position;
layout(location = 1) in vec4 colour;
out vec4 tint;

void main()
{
    gl_Position = projection * vec4(position, 1.0);
    tint = colour;
}
