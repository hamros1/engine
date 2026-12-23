#version 450 core

layout(std140, binding = 0) uniform Shared
{
    mat4 projection;
    vec4 eye;           // and how strong the speed lines are
    vec4 towardsSun;    // and the number of their drawing
    vec4 sun;
    vec4 ambient;       // and 1 at night
    vec4 fog;           // start and end in yards, above 0 in a black frame, and the width of the ink
    vec4 bands[6];      // from straight above to the horizon
    vec4 forward;
    vec4 right;         // as long as half the picture is wide, one yard away
    vec4 up;
    vec4 lampLight;     // and how many lamps there are
    vec4 lamps[32];     // place and reach
};
