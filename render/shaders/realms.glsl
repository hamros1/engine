
// What a realm makes of a surface and of the sky: flesh and bone. All numbers are ours.

// Cells of a net: how far to the nearest border, and the way to the middle of the cell.
float cells(vec2 p, out vec2 middle)
{
    vec2 cell = floor(p), part = fract(p);
    float first = 8.0, second = 8.0;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++)
        {
            vec3 at = vec3(cell + vec2(x, y), 1.0);
            vec2 way = vec2(x, y) + vec2(chanceAt(at), chanceAt(at + 17.0)) * 0.8 + 0.1 - part;
            float far = length(way);
            if (far < first)
            {
                second = first;
                first = far;
                middle = way;
            }
            else
                second = min(second, far);
        }
    return second - first;
}

// Two beats, then a rest, as a heart.
float beat(float seconds)
{
    float part = fract(seconds * 0.9);
    return max(1.0 - abs(part - 0.10) * 12.0, 0.7 - abs(part - 0.32) * 9.0);
}

// Lumps of muscle with ink between them, and veins through which light runs outwards with every beat.
vec3 flesh(int realm, vec3 place, vec2 p, bool sunny)
{
    float age = realmLooks[realm].x, away = distance(place, eye.xyz);      // far away only the large shapes are left
    vec2 bent = p + 0.9 * vec2(cloudAt(vec3(p * 0.7, 3.0)), cloudAt(vec3(p * 0.7, 9.0)));
    vec2 middle;
    float border = cells(bent * vec2(0.42, 0.75), middle);
    bool raised = dot(middle, vec2(0.5, 0.85)) < 0.16;
    vec3 colour = sunny && raised ? styleColour(realm, GROUND) : styleColour(realm, GROUND_SHADE);
    // fibres along each lump
    float fibre = abs(fract(bent.y * 3.0 + cloudAt(vec3(bent * 1.3, 5.0)) * 2.0) - 0.5);
    if (sunny && raised && fibre < 0.09 * (1.0 - away / 16.0))
        colour = styleColour(realm, GROUND_SHADE);
    if (border < 0.07 * (1.0 - 0.6 * min(away / 40.0, 1.0)))
        colour = styleColour(realm, LINE);
    float vein = abs(cloudAt(vec3(p * 0.23 + 40.0, 1.0)) + 0.35 * cloudAt(vec3(p * 0.8, 2.0)) - 0.66);
    float run = beat(age - length(place - realms[realm].xyz) * 0.035);
    if (vein < 0.030 && away < 25.0)
        colour = styleColour(realm, LINE);
    if (vein < 0.014 + 0.008 * run)
        colour = mix(styleColour(realm, GLOW) * 0.55, styleColour(realm, GLOW), step(0.25, run));
    return colour;
}

// Ribs that stand side by side, each with its own cracks. Flesh climbs up between and over their feet.
vec3 bone(int realm, vec3 place, vec3 normal, bool sunny)
{
    float along = dot(place.xy, vec2(-normal.y, normal.x));
    float bent = along * 0.8 + (cloudAt(vec3(place.z * 0.35, along * 0.12, 4.0)) - 0.5) * 1.5;
    float rib = floor(bent), across = fract(bent);
    float climbs = 0.7 + 2.6 * cloudAt(vec3(along * 0.55, normal.xy * 3.0));
    float wide = 0.42 - 0.05 * sin(place.z * 1.9 + rib * 2.4);
    if (place.z - realms[realm].z < climbs || abs(across - 0.5) > wide)
        return flesh(realm, place, vec2(along, place.z * 1.4), sunny && place.z - realms[realm].z < climbs - 0.2);
    if (abs(across - 0.5) > wide - 0.05)
        return styleColour(realm, LINE);
    vec3 colour = sunny && across < 0.66 ? styleColour(realm, WALL) : styleColour(realm, WALL_SHADE);
    if (distance(place, eye.xyz) > 28.0)
        return colour;
    float joint = place.z * 0.55 + chanceAt(vec3(rib, 5.0, 1.0)) * 7.0 + (across - 0.5) * (across - 0.5) * 0.9;
    float crack = abs(fract(joint) - 0.5);
    if (crack < 0.028)
        colour = styleColour(realm, LINE);
    float split = abs(across - 0.5 - (cloudAt(vec3(place.z * 1.6, rib, 8.0)) - 0.5) * 0.6);
    if (split < 0.016 && chanceAt(vec3(rib, floor(joint), 2.0)) > 0.55)
        colour = styleColour(realm, LINE);
    return colour;
}

// In some gaps between the ribs an eye opens, each at its own moment, and looks at where the power began.
vec3 watched(int realm, vec2 at, float gap, vec3 colour)
{
    float number = mod(gap, 18.0), age = realmLooks[realm].x;
    if (chanceAt(vec3(number, 7.0, 2.0)) < 0.35)
        return colour;
    vec2 e = (at - vec2(0.0, 0.14 + 0.10 * chanceAt(vec3(number, 1.0, 4.0)))) / vec2(0.27, 0.062);
    float when = age - 1.7 - 2.0 * chanceAt(vec3(number, 4.0, 4.0));
    float open = clamp(when * 5.0, 0.0, 1.0) * (fract(age * 0.17 + number * 0.37) < 0.03 ? 0.1 : 1.0);
    float outside = abs(e.y) - max(1.0 - e.x * e.x, 0.0) * open;
    if (when < 0.0 || abs(e.x) > 1.1 || outside > 0.22)
        return colour;
    if (outside > 0.0)
        return styleColour(realm, LINE);
    float iris = length(e * vec2(1.35, 1.0));
    return iris > 0.72 ? styleColour(realm, WALL) : iris > 0.62 || abs(e.x) < 0.10 ? styleColour(realm, LINE) : styleColour(realm, GLOW);
}

// Ribs as high as the sky, and between them one eye that opens where the sun was.
vec3 fleshSky(int realm, vec3 look)
{
    float age = realmLooks[realm].x;
    vec2 flatSun = normalize(towardsSun.xy);
    vec3 side = vec3(-flatSun.y, flatSun.x, 0.0), low = normalize(vec3(flatSun, 0.27));
    vec3 upward = cross(low, side) * sign(cross(low, side).z);
    vec2 at = vec2(dot(look, side), dot(look, upward)) / max(dot(look, low), 0.05);
    bool before = dot(look, low) > 0.05;
    float fibres = cloudAt(vec3(look.xy / (look.z + 0.35) * 3.0, age * 0.15));
    vec3 colour = look.z + (fibres - 0.5) * 0.5 < 0.26 ? styleColour(realm, SKY_LOW) : styleColour(realm, SKY_HIGH);

    // the ribs, all but where the eye is
    float turn = atan(look.y, look.x) - atan(flatSun.y, flatSun.x);
    float bent = (turn + 0.9 * look.z * look.z) * 2.864789 + 0.5;       // 18 around
    float across = abs(fract(bent) - 0.5), wide = 0.13 * (1.0 - 0.75 * look.z) * step(look.z, 0.93);
    bool eyeSide = before && length(at * vec2(0.72, 1.35)) < 0.62;
    if (!eyeSide)
        colour = watched(realm, vec2(fract(bent + 0.5) - 0.5, look.z), floor(bent + 0.5), colour);
    if (!eyeSide && across < wide + 0.02)
    {
        float shade = fract(bent) - 0.5;
        colour = across > wide ? styleColour(realm, LINE) : shade > wide * 0.1 ? mix(styleColour(realm, WALL_SHADE), styleColour(realm, SKY_LOW), 0.45) : mix(styleColour(realm, WALL), styleColour(realm, SKY_LOW), 0.3);
        if (abs(fract(look.z * 5.0 + chanceAt(vec3(floor(bent), 3.0, 1.0))) - 0.5) < 0.03 && across < wide)
            colour = styleColour(realm, LINE);
    }
    if (!before)
        return colour;

    float open = clamp(age * 1.6 - 1.6, 0.0, 1.0) * (fract(age * 0.21) < 0.03 ? 0.12 : 1.0);
    vec2 e = at / vec2(0.50, 0.24);
    float lid = max(1.0 - e.x * e.x, 0.0);
    float upper = e.y - lid * open, lower = -e.y - lid * 0.8 * open;
    float outside = max(upper, lower);
    if (abs(e.x) > 1.0)
        outside = max(outside, (abs(e.x) - 1.0) * 2.0);
    // rays of muscle around it
    float around = atan(at.y * 1.8, at.x) * 9.0, far = length(at * vec2(0.72, 1.35));
    if (far < 0.62)
        colour = abs(fract(around + cloudAt(vec3(at * 7.0, 1.0))) - 0.5) < 0.09 ? styleColour(realm, LINE)
            : far + (cloudAt(vec3(at * 9.0, 2.0)) - 0.5) * 0.2 < 0.45 ? styleColour(realm, GROUND) : styleColour(realm, GROUND_SHADE);
    if (far > 0.60 && far < 0.62)
        colour = styleColour(realm, LINE);
    if (outside < 0.22 && abs(e.x) < 1.12)
        colour = styleColour(realm, LINE);
    if (outside < 0.0)
    {
        colour = upper > -0.28 ? styleColour(realm, WALL_SHADE) : styleColour(realm, WALL);
        float iris = length(at * vec2(1.0, 1.0));
        if (iris < 0.235)
            colour = styleColour(realm, LINE);
        if (iris < 0.215)
            colour = abs(fract(atan(at.y, at.x) * 5.0) - 0.5) < 0.12 && iris > 0.10 || iris > 0.185 ? styleColour(realm, GLOW) * 0.55 : styleColour(realm, GLOW);
        if (abs(at.x) < 0.045 * (1.0 - at.y * at.y * 26.0))
            colour = styleColour(realm, LINE);
        if (length(at - vec2(-0.085, 0.10)) < 0.04)
            colour = vec3(1.0);
    }
    return colour;
}

// The torn border: a bright edge inside, ink outside, and cracks that run ahead of it.
vec3 bordered(vec3 colour, int realm, float depth, vec3 place)
{
    float wide = 1.0 + distance(place, eye.xyz) * 0.03;
    if (depth > 0.0)
        return depth < 0.35 * wide ? mix(styleColour(realm, GLOW), vec3(1.0), 0.65) : depth < 0.75 * wide ? styleColour(realm, GLOW) : colour;
    if (depth > -0.22 * wide)
        return styleColour(realm, LINE);
    if (depth > -7.0)
    {
        float crack = abs(cloudAt(place * 0.8 + 11.0) - 0.5);
        if (crack < 0.03 * (1.0 + depth / 7.0))
            return styleColour(realm, LINE);
    }
    return colour;
}

vec3 realmSurface(vec3 colour, vec3 normal, vec3 place)
{
    if (forward.w < 0.5)
        return colour;
    float depth;
    int realm = realmOf(place, depth);
    if (depth < -7.0)
        return colour;
    if (depth > 0.0)
    {
        vec3 n = normalize(normal);
        bool sunny = dot(n, towardsSun.xyz) > 0.17;
        colour = abs(n.z) > 0.6 && distance(place, eye.xyz) > 18.0 && place.z - realms[realm].z > 0.3 ? styleColour(realm, GROUND_SHADE) : abs(n.z) > 0.6 ? flesh(realm, place, place.xy, sunny || n.z > 0.6) : bone(realm, place, normalize(vec3(n.xy, 0.0)), sunny);
        colour = flared(colour, colour, n, place, 0.6);      // its colours are strong already
        float far = clamp((distance(place, eye.xyz) - fog.x) / (fog.y - fog.x), 0.0, 1.0);
        colour = mix(colour, styleColour(realm, SKY_LOW), far);
    }
    return bordered(colour, realm, depth, place);
}

// The border climbs the sky from the horizon, when it has passed over the ground.
vec3 realmSky(vec3 colour, vec3 look)
{
    if (forward.w < 0.5)
        return colour;
    vec3 place = eye.xyz + look * (45.0 + 60.0 * max(look.z, 0.0));
    float depth;
    int realm = realmOf(place, depth);
    if (depth > 0.0)
        colour = fleshSky(realm, look);
    return bordered(colour, realm, depth, place);
}
