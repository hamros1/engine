
layout(binding = 0) uniform sampler2D picture;

in vec3 place;
in vec3 surface;
in vec3 direction;
in vec2 at;
flat in vec4 looks;
flat in float veiled;
flat in float person;
flat in vec4 left;
flat in vec4 shade;
flat in float shines;
flat in float pale;
flat in float kept;
flat in float dyedTo;
flat in float gives;
flat in int own;
in vec4 hand;
out vec4 result;

void main()
{
    vec2 pixel = fwidth(at);        // before anything is left out
    vec3 soft = fwidth(hand.yzw);
    vec4 colour = own > 0 ? texelFetch(picture, ivec2(own - 1, 0), 0) : texture(picture, place.z > dyedTo ? vec2(at.x, 1.0) : at);
    vec3 lies = cross(dFdx(place), dFdy(place));
    bool leaves = looks.w < 0.0 && looks.z >= 0.5 && looks.z < 0.8;     // of a crown
    if (leaves)
        colour.rgb *= hand.rgb;
    if (leaves)                         // a card that one sees from its side is a streak, and fades before
        colour.a -= 0.5 * (1.0 - smoothstep(0.12, 0.45, abs(dot(lies, eye.xyz - place)) / max(length(lies) * distance(eye.xyz, place), 1e-9)));
    float slope = fwidth(colour.a);
    if (veiled > 0.5 && !toned(gl_FragCoord.xy) || person < 0.5 && beyondCut(place)
        || left.w > 0.0 && gone(gl_FragCoord.xy, left.w)
        || kept < 1.0 && !isFoot(gives, place) && !staysAhead(gives, place) && gone(gl_FragCoord.xy, thinned(kept, place))
        || gives > 0.5 && tooClose(gl_FragCoord.xy, place))
        discard;
    if (leaves)                         // an edge half a pixel wide on each side, for the samples of the pixel
        colour.a = clamp((colour.a - 0.5) / max(slope, 0.001) + 0.5, 0.0, 1.0);
    if (leaves ? colour.a <= 0.0 : colour.a < looks.z)
        discard;
    // both sides of a card have the light of the crown
    vec3 normal = gl_FrontFacing || leaves ? direction : -direction;
    if (shade.w > 0.0)
    {
        // Two flat tones with a little of its own drawing in them, a line of its own colour, much brighter, where the body turns away, and whatever burns on it burns on.
        vec3 n = normalize(normal);
        float turned = 1.0 - abs(dot(n, normalize(eye.xyz - place)));
        vec3 tone = shade.rgb * (dot(n, towardsSun.xyz) > 0.1 ? 1.0 : 0.6);
        tone = mix(mix(tone, colour.rgb, 0.05), shade.rgb * 8.0, 0.8 * smoothstep(0.72, 0.95, turned));
        float burns = step(0.62, colour.r - colour.b) * step(0.3, colour.g);
        result = vec4(mix(tone, colour.rgb, burns), min(1.0, shade.w * (1.0 + burns)));
        return;
    }
    if (fog.z > 0.5)
    {
        // Ink: a white fighter with hard black shadows, and nothing else. What somebody left behind is as white as an effect in effect.frag.
        if (left.w > 0.0)
        {
            result = vec4(vec3(step(0.35, max(left.r, max(left.g, left.b)))), 1.0);
            return;
        }
        float light = dot(normalize(normal), normalize(towardsSun.xyz + vec3(0.0, 0.0, 0.5)));
        result = vec4(vec3(looks.x > 1.5 ? step(-0.25, light) : 0.0), colour.a);
        return;
    }
    if (left.w > 0.0)
    {
        result = vec4(left.rgb * (dot(normalize(normal), towardsSun.xyz) > 0.0 ? 1.0 : 0.6), 1.0);
        return;
    }
    bool byHand = fog.w > 0.0 && !leaves && max(max(hand.x, hand.y), max(hand.z, hand.w)) > 0.0;
    float stroke = byHand && hand.x > 0.0 ? strokes(at, pixel) : 0.0;
    vec3 painted = byHand ? handled(colour.rgb, stroke, hand, soft, at, pixel) : colour.rgb;
    if (byHand)
        normal = normalize(normal) + 0.25 * hand.x * stroke * vec3(0.5, 0.3, 0.8);     // the edge of light and shadow is painted too
    vec3 shown = looks.x > 0.5 || leaves ? painted : lit(looks.w < 0.0 && hand.x == 0.0 ? worn(painted, surface) : painted, normal, place);
    if (fog.w > 0.0 && looks.w >= 0.0 && looks.x < 0.5)
    {
        // A bright edge on a body, on the side of the sun.
        vec3 n = normalize(normal);
        float edge = 1.0 - abs(dot(n, normalize(eye.xyz - place)));
        shown = mix(shown, vec3(1.0, 0.93, 0.85), 0.45 * smoothstep(0.5, 1.0, edge) * smoothstep(-0.2, 0.4, dot(n, towardsSun.xyz)));
        shown = flaredBody(shown, colour.rgb, n, place, edge);
    }
    shown = mix(shown, vec3(0.80, 0.79, 0.75), 0.45 * pale);        // ours
    shown = mix(shown, vec3(1.0, 0.95, 0.80), 1.0 - smoothstep(0.02, 0.05, abs(place.z - dyedTo)));     // in yards. Ours
    shown = looks.y > 0.5 ? shown : fogged(shown, place);
    if (shines > 0.5)       // half clear: all of its own light. Three quarters: half of it
    {
        shown = mix(shown, colour.rgb, clamp(2.0 - 2.0 * colour.a, 0.0, 1.0));
        colour.a = 1.0;
    }
    result = vec4(person > 0.5 ? shown : cutEdge(realmSurface(shown, normal, place), place), colour.a);
}
