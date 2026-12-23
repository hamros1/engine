
// All numbers are ours. The world cut in two along a leaning plane, as if the picture were a drawing: ahead of whoever cut it the halves part, wider the further away.
// Everything but people is drawn once for each half, and cutAlong.w says which: 1 or -1, and 0 while there is no cut.

// How far each half has moved there, in yards.
float parted(vec3 place)
{
    return cutFrom.w * clamp(dot(place - cutFrom.xyz, cutAlong.xyz), 0.0, 60.0) * 0.1;
}

// The cut leans, but the halves only slide aside. Were one lifted, it would hide people and danger on the ground.
vec3 cutAside() { return normalize(vec3(cutAcross.xy, 0.0)); }

// Which side a place lies on, and how far from the cut, in yards. The cut is not quite straight.
float sideOf(vec3 place)
{
    float ahead = clamp(dot(place - cutFrom.xyz, cutAlong.xyz) * 0.2, 0.0, 1.0);
    return dot(place - cutFrom.xyz, cutAcross.xyz) + (cloudAt(place * 0.45 + 5.0) - 0.5) * 0.9 * ahead;
}

vec3 movedByCut(vec3 place, float still)
{
    return cutAlong.w == 0.0 || still > 0.5 ? place : place + cutAside() * (cutAlong.w * parted(place));
}

bool beyondCut(vec3 place)
{
    return cutAlong.w != 0.0 && sideOf(place) * cutAlong.w < 0.0;
}

// A white edge with ink behind it where the halves came apart.
vec3 cutEdge(vec3 colour, vec3 place)
{
    if (cutAlong.w == 0.0 || dot(place - cutFrom.xyz, cutAlong.xyz) < 0.3)
        return colour;
    float wide = 0.03 + 0.007 * distance(place, eye.xyz), far = abs(sideOf(place));
    return far < wide ? vec3(1.0) : far < 1.8 * wide ? styleColour(4, LINE) : colour;
}
