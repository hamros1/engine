#version 450 core

layout(std140, binding = 0) uniform Shared
{
    mat4 projection;
    vec4 eye;           // and how strong the speed lines are
    vec4 towardsSun;    // and the number of their drawing
    vec4 sun;           // and how far the moon has gone dark, 0 to 1
    vec4 ambient;       // and 1 at night
    vec4 fog;           // start and end in yards, above 0 in a black frame, and the width of the ink
    vec4 bands[6];      // from straight above to the horizon
    vec4 forward;       // and how many realms there are
    vec4 right;         // as long as half the picture is wide, one yard away
    vec4 up;
    vec4 lampLight;     // and how many lamps there are
    vec4 lamps[32];     // place and reach
    vec4 realms[4];     // the middle and how far each reaches
    vec4 realmLooks[4]; // the age in seconds
    vec4 realmColours[40];  // eight for each, in the order of styles.glsl. The last eight are for what is behind a cut
    vec4 cutFrom;       // and how far each half is moved 10 yards away
    vec4 cutAlong;      // and which half this is
    vec4 cutAcross;
};
