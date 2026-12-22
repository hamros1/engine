#version 450 core

layout(std140, binding = 0) uniform Shared
{
    mat4 projection;
    vec4 eye;
    vec4 towardsSun;
    vec4 sun;
    vec4 ambient;
    vec4 fog;           // start and end in yards, and above 0 in a black frame
    vec4 bands[6];      // from straight above to the horizon
    vec4 forward;
    vec4 right;         // as long as half the picture is wide, one yard away
    vec4 up;
};
