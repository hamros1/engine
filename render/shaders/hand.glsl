// What a hand has done to a thing: strokes of paint along its shape, and wear. The same places always, since all of it hangs on the thing. Numbers are ours.
float hashed(vec2 at)
{
    vec3 p = fract(at.xyx * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

// One layer of strokes, -1 to 1: along and across in yards, each as long and wide as said. Pixel is how many yards one is there.
float layer(vec2 at, vec2 size, vec2 pixel, float number)
{
    // a hand is never quite straight, and no two rows of strokes lie alike
    at.y += size.y * (0.30 * sin(at.x * 1.7 / size.x + number * 2.0) + 0.16 * sin(at.x * 4.1 / size.x + at.y * 0.9 / size.y));
    float lane = floor(at.y / size.y), across = fract(at.y / size.y);
    float along = at.x / size.x + hashed(vec2(lane, number)) * 7.0;
    float bristle = hashed(vec2(floor(at.y / size.y * 6.0), number + 3.0)); // the end of a stroke is torn
    along += (bristle - 0.5) * 0.18 * (1.0 - smoothstep(0.3, 1.0, pixel.y / (size.y / 6.0)));
    float one = floor(along), part = fract(along);
    float chosen = hashed(vec2(lane, one + number * 17.0)), narrow = 0.28 * hashed(vec2(one, lane + number * 5.0));
    float much = chosen > 0.60 ? 1.0 : chosen < 0.28 ? -0.85 : 0.0;
    vec2 soft = max(vec2(0.012, 0.10), 1.2 * pixel / size);
    float inside = smoothstep(0.0, soft.x, part) * smoothstep(0.0, soft.x, 1.0 - part) * smoothstep(narrow, narrow + soft.y, across) * smoothstep(0.0, soft.y, 1.0 - across);
    // it runs dry towards its end, and is gone before it would be narrower than two pixels
    return much * inside * (1.0 - 0.5 * part) * (1.0 - smoothstep(0.35, 0.8, pixel.y / size.y));
}

float strokes(vec2 at, vec2 pixel)
{
    // far away each layer is gone, and nothing has to be worked out for it
    float wide = pixel.y < 0.32 ? 0.75 * layer(at, vec2(2.7, 0.40), pixel, 1.0) : 0.0;
    return pixel.y < 0.136 ? wide + 0.45 * layer(at, vec2(1.3, 0.17), pixel, 2.0) : wide;
}

// Hand: how strong the strokes are, moss, soot, and paint that is gone. Soft: how fast the last three change within a pixel. Wear ends where a stroke ends, with an edge.
vec3 handled(vec3 colour, float stroke, vec4 hand, vec3 soft)
{
    float torn = 0.26 * stroke;
    soft = max(soft, vec3(0.004));
    vec3 shown = colour * (1.0 + hand.x * stroke) + hand.x * stroke * vec3(0.012, 0.0, -0.008);
    if (hand.w > 0.0)
    {
        // paint pales first, and then the wood under it shows. Stone has no paint and only pales
        float bare = hand.w + 2.4 * torn, painted = smoothstep(0.25, 0.5, max(colour.r, max(colour.g, colour.b)) - min(colour.r, min(colour.g, colour.b)));
        vec3 pale = mix(shown, vec3(dot(shown, vec3(0.30, 0.59, 0.11))), 0.3) * 1.14 + 0.035;
        shown = mix(shown, pale, smoothstep(0.28 - soft.z, 0.28 + soft.z, bare));
        shown = mix(shown, vec3(0.56, 0.35, 0.24) * (1.0 + 0.3 * stroke), painted * smoothstep(0.52 - soft.z, 0.52 + soft.z, bare));
    }
    if (hand.z > 0.0)
        shown *= 1.0 - 0.34 * smoothstep(0.22 - soft.y, 0.22 + soft.y, hand.z + 1.4 * torn) - 0.30 * smoothstep(0.52 - soft.y, 0.52 + soft.y, hand.z + 1.4 * torn);
    if (hand.y > 0.0)
    {
        float moss = hand.y + 1.7 * torn;
        shown = mix(shown, vec3(0.15, 0.27, 0.17) * (1.0 + 0.30 * smoothstep(0.60 - soft.x, 0.60 + soft.x, moss)), smoothstep(0.32 - soft.x, 0.32 + soft.x, moss));
    }
    return shown;
}

// A clump of leaves as painters of backgrounds do it: dark below and inside, and a light edge where the sun or the moon catches it.
vec3 crowned(vec3 colour, vec3 normal, vec3 towardsEye)
{
    float edge = smoothstep(0.55, 1.0, 1.0 - abs(dot(normal, towardsEye))) * smoothstep(-0.1, 0.6, dot(normal, towardsSun.xyz));
    return colour * (0.70 + 0.34 * smoothstep(-0.75, 0.45, normal.z) + 0.34 * edge);
}
