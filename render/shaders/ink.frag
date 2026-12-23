
in vec3 place;
flat in float veiled;
flat in float person;
out vec4 result;

void main()
{
    if (gl_FrontFacing || veiled > 0.5 && !toned(gl_FragCoord.xy) || person < 0.5 && beyondCut(place))
        discard;
    vec3 colour = fogged(vec3(0.03, 0.01, 0.05), place);
    float depth;
    int realm = person < 0.5 && forward.w > 0.5 ? realmOf(place, depth) : -1;
    if (realm >= 0 && depth > 0.0)
    {
        if (distance(place, eye.xyz) > 18.0)
            discard;            // the realm draws its own lines
        colour = styleColour(realm, LINE);
    }
    result = vec4(fog.z > 0.5 ? vec3(0.0) : colour, 1.0);
}
