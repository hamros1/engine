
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
