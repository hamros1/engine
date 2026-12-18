
layout(binding = 0) uniform sampler2D picture;

in vec3 place;
in vec3 direction;
in vec2 at;
flat in vec4 looks;
out vec4 result;

void main()
{
    vec4 colour = texture(picture, at);
    if (colour.a < looks.z)
        discard;
    vec3 normal = gl_FrontFacing ? direction : -direction;
    vec3 shown = looks.x > 0.5 ? colour.rgb : lit(colour.rgb, normal);
    result = vec4(looks.y > 0.5 ? shown : fogged(shown, place), colour.a);
}
