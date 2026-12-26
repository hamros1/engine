
// Other drawings of the same world. A realm is a ball in which everything that stands there is drawn in another style; people keep their own drawing.
// The border is torn, and torn anew twelve times a second.

float chanceAt(vec3 p)
{
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

float cloudAt(vec3 p)
{
    vec3 cell = floor(p), part = fract(p);
    part = part * part * (3.0 - 2.0 * part);
    vec4 low = vec4(chanceAt(cell), chanceAt(cell + vec3(1, 0, 0)), chanceAt(cell + vec3(0, 1, 0)), chanceAt(cell + vec3(1, 1, 0)));
    vec4 high = vec4(chanceAt(cell + vec3(0, 0, 1)), chanceAt(cell + vec3(1, 0, 1)), chanceAt(cell + vec3(0, 1, 1)), chanceAt(cell + vec3(1, 1, 1)));
    vec4 level = mix(low, high, part.z);
    vec2 row = mix(level.xz, level.yw, part.x);
    return mix(row.x, row.y, part.y);
}

// How deep a place lies inside a realm, in yards. Below 0 it is outside.
float depthIn(int realm, vec3 place)
{
    float torn = mod(towardsSun.w, 8.0) * 3.7;
    vec3 way = place - realms[realm].xyz;
    return realms[realm].w - length(way) + (cloudAt(place * 0.45) - 0.5) * 5.0 + (cloudAt(place * 1.7 + torn) - 0.5) * 1.5;
}

// How much of what shines for a moment reaches a place, from which side on: 0.35 is a little round the corner.
vec3 flareAt(vec3 normal, vec3 place, float from, float to)
{
    vec3 sum = vec3(0.0);
    float much = 0.0, dark = 1.0;
    for (int i = 0; i < 8 && flares[i].w > 0.0; i++)
    {
        vec3 way = flares[i].xyz - place;
        float far = length(way), share = far / flares[i].w;
        if (share < 1.0)
        {
            vec3 one = flareColours[i].rgb * (1.0 - smoothstep(0.1, 1.0, share)) * smoothstep(from, to, dot(normal, way) / max(far, 0.001));
            float strong = min(max(one.r, max(one.g, one.b)), 1.0);
            sum += one;
            much += strong;
            dark *= 1.0 - strong;
        }
    }
    return much > 0.0 ? min(sum * ((1.0 - dark) / much), vec3(1.0)) : sum;      // the strongest whole, and the others only fill up to one full light
}

// So much brighter that no channel goes over the limit. The colour stays, for all of it is scaled.
vec3 brighter(vec3 shown, vec3 more, float most)
{
    vec3 sum = shown + more;
    float limit = max(most, max(shown.r, max(shown.g, shown.b)));
    return sum * min(1.0, limit / max(sum.r, max(sum.g, max(sum.b, 0.001))));
}

// It lies over the light that is there, in its own colour, also by day. Less on what is bright already, and never cut off at white: the lines of the ground stay.
vec3 flared(vec3 shown, vec3 colour, vec3 normal, vec3 place, float much)
{
    vec3 more = flareAt(normal, place, -0.35, 0.5) * (0.22 + 0.9 * colour) * much;
    more *= 1.0 - 0.45 * smoothstep(0.35, 0.9, dot(shown, vec3(0.30, 0.59, 0.11)));
    return brighter(shown, more, min(0.4 + 0.95 * max(shown.r, max(shown.g, shown.b)), 1.0));       // the darker the ground, the lower its limit
}

// On a body as anime draws it: one flat tone with a hard edge on the side towards the light, and brighter where the body turns away. That edge shows on pale clothes too.
vec3 flaredBody(vec3 shown, vec3 colour, vec3 normal, vec3 place, float turned)
{
    float edge = step(0.6, turned);
    return brighter(shown, flareAt(normal, place, 0.0, 0.06) * (0.14 + 0.45 * colour + 0.50 * edge), 0.84 + 0.16 * edge);
}

// The realm that holds this place, or that comes nearest to it. Between two, the one that reaches deeper wins.
int realmOf(vec3 place, out float depth)
{
    int found = -1;
    depth = -1000.0;
    for (int i = 0; i < int(forward.w); i++)
    {
        float here = depthIn(i, place);
        if (here > depth)
        {
            depth = here;
            found = i;
        }
    }
    return found;
}

vec3 styleColour(int realm, int which) { return realmColours[realm * 8 + which].rgb; }
#define GROUND 0
#define GROUND_SHADE 1
#define LINE 2
#define WALL 3
#define WALL_SHADE 4
#define SKY_LOW 5
#define SKY_HIGH 6
#define GLOW 7
