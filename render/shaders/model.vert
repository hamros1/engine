
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 normal;
layout(location = 2) in vec2 uv;
layout(location = 3) in vec4 row0;      // of the matrix to the world
layout(location = 4) in vec4 row1;
layout(location = 5) in vec4 row2;
layout(location = 6) in vec4 look;      // unlit + 2 white + 4 veiled + 8 of a person + 16 shines + 32 of a shade + 64 thin + 128 gives way + 256 cut open + 512 no further than the body, no fog, least alpha (of a crown 0.75 less a quarter of how much of its cards is drawn), number of the first bone or -1
layout(location = 7) in uvec4 bones;
layout(location = 8) in vec4 weights;
layout(location = 9) in vec4 echo;      // colour, and how much is left of it. Of what is thin: 1 if it is pale, and how much is left. Of a shade: colour, and how thick it is
layout(location = 10) in vec2 dye;      // how much further down in the picture its colours are, and up to what height in the world it has them

layout(std430, binding = 1) readonly buffer Bones
{
    vec4 boneRows[];    // three for each bone
};

out vec3 place;
out vec3 surface;       // in yards from the middle of the thing itself, so that its stains go with it
out vec3 direction;
out vec2 at;
flat out vec4 looks;
flat out float veiled;
flat out float person;
flat out vec4 left;
flat out vec4 shade;
flat out float shines;
flat out float pale;
flat out float kept;
flat out float dyedTo;
flat out float gives;           // 2 when it is cut open, 3 when only what is no further than the body is
flat out int own;               // which colour of the picture it has, from 1. 0: where at says
out vec4 hand;                  // of what somebody made: strokes, moss, soot, bare. See hand.glsl

// As if it were so many yards further from the eye, and yet at the same place of the picture.
void sink(vec3 from, float yards)
{
    vec4 deeper = projection * vec4(from + normalize(from - eye.xyz) * yards, 1.0);
    gl_Position.z = deeper.z / deeper.w * gl_Position.w;
}

#ifdef INK
void inked(vec3 normal);
#endif

void main()
{
    vec4 p = vec4(position, 1.0);
    if (look.w < 0.0 && look.z >= 0.5 && look.z < 0.8)      // of a crown: the fewer cards, the larger. Yards, ours
        p.xyz += (weights.xyz * 2.0 - 1.0) * 0.7 * (1.0 / sqrt(3.0 - 4.0 * look.z) - 1.0);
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
    surface = position * vec3(length(vec3(row0.x, row1.x, row2.x)), length(vec3(row0.y, row1.y, row2.y)), length(vec3(row0.z, row1.z, row2.z)));
    direction = vec3(dot(row0.xyz, n), dot(row1.xyz, n), dot(row2.xyz, n));
    at = uv + vec2(0.0, dye.x);
    dyedTo = dye.y;
    hand = look.w < 0.0 && weights.w > 0.5 ? vec4(bones) / 255.0 : vec4(0.0);
    own = look.w < 0.0 && weights.w > 0.5 ? int(round(255.0 * (1.0 - weights.w))) : 0;
    looks = look;
#ifndef INK
    // The light on a crown is that on a soft ball, so its corners are enough. Its cards lie over each other many times, and to ask each pixel of each would cost the most of all.
    if (look.w < 0.0 && look.z >= 0.5 && look.z < 0.8)
    {
        vec3 n = normalize(direction);
        hand.rgb = crowned(lit(worn(hand.rgb, surface), n, place), n, normalize(eye.xyz - place));
    }
#endif
    float behind = step(511.5, looks.x);
    looks.x -= 512.0 * behind;
    float open = step(255.5, looks.x);
    looks.x -= 256.0 * open;
    gives = step(127.5, looks.x);
    looks.x -= 128.0 * gives;
    gives += open + behind;
    float thin = step(63.5, looks.x);
    looks.x -= 64.0 * thin;
    float shaded = step(31.5, looks.x);
    looks.x -= 32.0 * shaded;
    shines = step(15.5, looks.x);
    looks.x -= 16.0 * shines;
    person = step(7.5, looks.x);
    looks.x -= 8.0 * person;
    veiled = step(3.5, looks.x);
    looks.x -= 4.0 * veiled;
    left = echo * (1.0 - thin) * (1.0 - shaded);
    pale = echo.x * thin;
    kept = mix(1.0, echo.w, thin);
    shade = echo * shaded;
    gl_Position = projection * vec4(movedByCut(place, person), 1.0);
    if (left.w > 0.0)
        sink(place, 0.3);              // ours. Whoever left it stands in front of it
#ifdef INK
    // What has no skeleton can say there which way its outline goes, so that it stays closed at sharp edges.
    vec3 out_ = weights.xyz * 2.0 - 1.0;
    inked(look.w < 0.0 && weights.w > 0.5 ? vec3(dot(row0.xyz, out_), dot(row1.xyz, out_), dot(row2.xyz, out_)) : direction);
#endif
}
