
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 row0;      // of the matrix to the world
layout(location = 4) in vec4 row1;
layout(location = 5) in vec4 row2;
layout(location = 6) in vec4 look;      // unlit, no fog, least alpha, number of the first bone or -1
layout(location = 7) in uvec4 bones;
layout(location = 8) in vec4 weights;

layout(std430, binding = 1) readonly buffer Bones
{
    vec4 boneRows[];    // three for each bone
};

out vec3 place;
out vec3 direction;
out vec2 at;
flat out vec4 looks;

#ifdef INK
void inked(vec3 normal);
#endif

void main()
{
    vec4 p = vec4(position, 1.0);
    vec3 n = normal;
    if (look.w >= 0.0)
    {
        vec4 rows[3] = vec4[](vec4(0.0), vec4(0.0), vec4(0.0));
        for (int i = 0; i < 4; i++)
        {
            int first = (int(look.w) + int(bones[i])) * 3;
            for (int row = 0; row < 3; row++)
                rows[row] += boneRows[first + row] * weights[i];
        }
        n = vec3(dot(rows[0].xyz, normal), dot(rows[1].xyz, normal), dot(rows[2].xyz, normal));
        p = vec4(dot(rows[0], p), dot(rows[1], p), dot(rows[2], p), 1.0);
    }
    place = vec3(dot(row0, p), dot(row1, p), dot(row2, p));
    direction = vec3(dot(row0.xyz, n), dot(row1.xyz, n), dot(row2.xyz, n));
    at = uv;
    looks = look;
    gl_Position = projection * vec4(place, 1.0);
#ifdef INK
    inked(direction);
#endif
}
