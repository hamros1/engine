
out vec3 way;

void main()
{
    vec2 corner = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
    way = forward.xyz + right.xyz * corner.x + up.xyz * corner.y;
    gl_Position = vec4(corner, 0.0, 1.0);       // infinitely far away
}
