
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 where;     // in the picture, and from the lowest to the highest point that it reaches
layout(location = 2) in vec4 colour;

out vec3 at;
out vec4 tint;

void main()
{
    at = where;
    tint = colour;
    gl_Position = projection * vec4(position, 1.0);
    gl_Position.z *= 1.002;             // a little nearer than the ground itself: 2 cm at 10 yards. Ours
}
