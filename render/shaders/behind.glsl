
// All numbers are ours. What looks out through the cut: darkness with fibres, and one huge eye.
vec3 behindCut(vec3 look)
{
    vec3 ahead = normalize(cutAlong.xyz), side = normalize(vec3(-ahead.y, ahead.x, 0.0));
    float deep = dot(look, ahead);
    if (deep < 0.05)
        return styleColour(4, LINE);
    vec2 at = vec2(dot(look, side), look.z - ahead.z * deep) / deep * 2.3 - vec2(0.0, 0.42);
    float turn = atan(at.y, at.x), far = length(at);
    vec3 colour = abs(fract(turn * 7.0 + cloudAt(vec3(at * 4.0, 1.0)) * 0.8) - 0.5) < 0.16 ? styleColour(4, GROUND_SHADE) : styleColour(4, LINE);
    vec2 lid = at / vec2(1.05, 0.52);
    if (abs(lid.y) > max(1.0 - lid.x * lid.x, 0.0))
        return colour;
    if (far > 0.44)
        return styleColour(4, WALL);
    if (far > 0.40 || abs(at.x) < 0.075 * (1.0 - at.y * at.y * 7.0))
        return styleColour(4, LINE);
    return abs(fract(turn * 6.0) - 0.5) < 0.12 && far > 0.18 || far > 0.35 ? styleColour(4, GLOW) * 0.55 : styleColour(4, GLOW);
}

// The sky parts like the rest, as if it stood 60 yards away. Where neither half is left, one sees through.
bool throughCut(inout vec3 look)
{
    if (cutFrom.w <= 0.0)
        return false;
    if (look.z < -0.02)
        return true;
    vec3 place = eye.xyz + look * 60.0;
    for (float half_ = -1.0; half_ < 2.0; half_ += 2.0)
    {
        vec3 before = place - cutAside() * (half_ * parted(place));
        if (sideOf(before) * half_ >= 0.0)
        {
            look = normalize(before - eye.xyz);
            return false;
        }
    }
    return true;
}
