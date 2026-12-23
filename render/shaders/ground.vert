
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 cell;      // 0 to 8 across a chunk
layout(location = 3) in float chunk;

out vec3 place;
out vec3 direction;
out vec2 at;
flat out float layer;

void main()
{
    place = position;
    direction = normal;
    at = cell;
    layer = chunk;
    gl_Position = projection * vec4(movedByCut(position, 0.0), 1.0);
}
