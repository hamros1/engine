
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
out vec4 result;

void main()
{
    if (veiled > 0.5 && !toned(gl_FragCoord.xy) || person < 0.5 && beyondCut(place)
        || left.w > 0.0 && gone(gl_FragCoord.xy, left.w)
        || kept < 1.0 && !isFoot(gives, place) && !staysAhead(gives, place) && gone(gl_FragCoord.xy, thinned(kept, place))
        || gives > 0.5 && tooClose(gl_FragCoord.xy, place))
        discard;
    vec4 colour = texture(picture, place.z > dyedTo ? vec2(at.x, 1.0) : at);
    if (colour.a < looks.z)
        discard;
    vec3 normal = gl_FrontFacing ? direction : -direction;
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
    vec3 shown = looks.x > 0.5 ? colour.rgb : lit(looks.w < 0.0 ? worn(colour.rgb, surface) : colour.rgb, normal, place);
    if (fog.w > 0.0 && looks.w >= 0.0 && looks.x < 0.5)
    {
        // A bright edge on a body, on the side of the sun.
        vec3 n = normalize(normal);
        float edge = 1.0 - abs(dot(n, normalize(eye.xyz - place)));
        shown = mix(shown, vec3(1.0, 0.93, 0.85), 0.45 * smoothstep(0.5, 1.0, edge) * smoothstep(-0.2, 0.4, dot(n, towardsSun.xyz)));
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
