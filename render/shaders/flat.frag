#version 450 core

layout(binding = 0) uniform sampler2D picture;

in vec2 uv;
in vec2 inside;
in vec4 tint;
flat in vec2 kind;
out vec4 result;

void main()
{
    result = tint;
    if (kind.x > 0.5)
        result *= texture(picture, uv, -0.6);      // a little sharper than the size asks for, so that a small icon stays clear. Ours
    if (kind.y > 0.0)
    {
        // the share of the round that is gone, clockwise from twelve o'clock
        vec2 way = inside - 0.5;
        float gone = fract(atan(way.x, -way.y) / 6.2831853 + 1.0);
        if (gone < 1.0 - kind.y)
            discard;
    }
    else if (kind.y < 0.0 && fract(atan(inside.x - 0.5, 0.5 - inside.y) / 6.2831853 + 1.0) > -kind.y)
        discard;
}
