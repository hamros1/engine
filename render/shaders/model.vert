
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 row0;      // of the matrix to the world
layout(location = 4) in vec4 row1;
layout(location = 5) in vec4 row2;
layout(location = 6) in vec4 look;      // unlit, no fog, least alpha

out vec3 place;
out vec3 direction;
out vec2 at;
flat out vec4 looks;

void main()
{
    vec4 p = vec4(position, 1.0);
    place = vec3(dot(row0, p), dot(row1, p), dot(row2, p));
    direction = vec3(dot(row0.xyz, normal), dot(row1.xyz, normal), dot(row2.xyz, normal));
    at = uv;
    looks = look;
    gl_Position = projection * vec4(place, 1.0);
}
