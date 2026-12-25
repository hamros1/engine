
in vec3 place;
flat in float veiled;
flat in float person;
flat in vec4 left;
flat in float pale;
flat in float kept;
flat in float gives;
flat in vec4 shade;
out vec4 result;

void main()
{
    if (gl_FrontFacing || veiled > 0.5 && !toned(gl_FragCoord.xy) || person < 0.5 && beyondCut(place)
        || left.w > 0.0 && gone(gl_FragCoord.xy, left.w)
        || kept < 1.0 && (isFoot(gives, place) || gone(gl_FragCoord.xy, thinned(kept, place)))
        || gives > 1.5 || gives > 0.5 && tooClose(gl_FragCoord.xy, place))
        discard;
    if (shade.w > 0.0)
    {
        result = vec4(shade.rgb * 12.0, shade.w);
        return;
    }
    vec3 colour = fogged(mix(vec3(0.03, 0.01, 0.05), vec3(0.42, 0.41, 0.40), pale), place);
    float depth;
    int realm = person < 0.5 && forward.w > 0.5 ? realmOf(place, depth) : -1;
    if (realm >= 0 && depth > 0.0)
    {
        if (distance(place, eye.xyz) > 18.0)
            discard;            // the realm draws its own lines
        colour = styleColour(realm, LINE);
    }
    if (left.w > 0.0)
        colour = mix(left.rgb, vec3(1.0), 0.65);
    result = vec4(fog.z > 0.5 ? vec3(0.0) : colour, 1.0);
}
