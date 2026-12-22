
layout(binding = 0) uniform sampler2D picture;

in vec3 at;
in vec4 tint;
out vec4 result;

void main()
{
    if (any(lessThan(at, vec3(0.0))) || any(greaterThan(at, vec3(1.0))))
        discard;
    float fade = clamp(min(at.z, 1.0 - at.z) * 6.0, 0.0, 1.0);
    result = texture(picture, at.xy) * tint;
    result.a *= fog.z > 0.5 ? 0.0 : fade;
}
