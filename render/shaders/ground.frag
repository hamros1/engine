
layout(binding = 0) uniform sampler2D lowest;
layout(binding = 1) uniform sampler2D second;
layout(binding = 2) uniform sampler2D third;
layout(binding = 3) uniform sampler2D fourth;
layout(binding = 4) uniform sampler2DArray amounts;

in vec3 place;
in vec3 direction;
in vec2 at;
flat in float layer;
out vec4 result;

void main()
{
    if (beyondCut(place))
        discard;
    // The first and last of the 64 points lie on the edges of the chunk.
    vec3 amount = texture(amounts, vec3((at / 8.0 * 63.0 + 0.5) / 64.0, layer)).rgb;
    vec3 colour = texture(lowest, at).rgb;
    colour = mix(colour, texture(second, at).rgb, amount.r);
    colour = mix(colour, texture(third, at).rgb, amount.g);
    colour = mix(colour, texture(fourth, at).rgb, amount.b);
    result = vec4(fog.z > 0.5 ? vec3(0.0) : cutEdge(realmSurface(fogged(lit(worn(colour, place), direction, place), place), direction, place), place), 1.0);
}
