/// How a place is lit at one time of day.
module engine.assets.light;

import engine.core.math : Vec3;

struct Light
{
    Vec3 towardsSun;
    Vec3 sun, ambient;
    Vec3[6] sky;                /// from straight above to the horizon; the last is the fog's
    float fogStart, fogEnd;     /// yards
}
