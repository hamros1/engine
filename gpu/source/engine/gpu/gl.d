/// The OpenGL 4.5 functions we use. Each field is one function: its name without "gl".
module engine.gpu.gl;

import engine.platform.window : FindFunction;

package struct Gl
{
extern (System) nothrow @nogc:
    void function(uint) Enable, Disable, CompileShader, LinkProgram, UseProgram, DeleteShader, DeleteProgram, BindVertexArray, DepthFunc;
    void function(uint, uint) ClipControl, AttachShader, BindTextureUnit, EnableVertexArrayAttrib, VertexArrayElementBuffer,
        BindFramebuffer, BlendFunc;
    void function(int, uint*) CreateBuffers, CreateVertexArrays, CreateFramebuffers, CreateRenderbuffers;
    void function(int, const(uint)*) DeleteBuffers, DeleteTextures, DeleteFramebuffers, DeleteRenderbuffers;
    void function(uint, ptrdiff_t, const(void)*, uint) NamedBufferStorage, NamedBufferData;
    void function(uint, int, uint*) CreateTextures;
    void function(uint, int, uint, int, int) TextureStorage2D;
    void function(uint, int, uint, int, int, int) TextureStorage3D;
    void function(uint, int, int, int, int, int, uint, uint, const(void)*) TextureSubImage2D;
    void function(uint, int, int, int, int, int, int, int, uint, uint, const(void)*) TextureSubImage3D;
    void function(uint, int, int, int, int, int, uint, int, const(void)*) CompressedTextureSubImage2D;
    void function(uint, uint, int) TextureParameteri;
    void function(uint, uint, int, uint, ubyte, uint) VertexArrayAttribFormat;
    void function(uint, uint, int, uint, uint) VertexArrayAttribIFormat;
    void function(uint, uint, uint) VertexArrayAttribBinding, VertexArrayBindingDivisor, BindBufferBase;
    void function(uint, uint, uint, ptrdiff_t, int) VertexArrayVertexBuffer;
    uint function(uint) CreateShader;
    uint function() CreateProgram;
    void function(uint, int, const(char*)*, const(int)*) ShaderSource;
    void function(uint, uint, int*) GetShaderiv, GetProgramiv;
    void function(uint, int, int*, char*) GetShaderInfoLog, GetProgramInfoLog;
    void function(uint, int, uint, const(void)*, int, int, uint) DrawElementsInstancedBaseVertexBaseInstance;
    void function(uint, int, int) DrawArrays;
    void function(uint, uint, uint, uint) NamedFramebufferRenderbuffer;
    void function(uint, uint, uint, int) NamedFramebufferTexture;
    void function(uint, int, uint, int, int) NamedRenderbufferStorageMultisample;
    uint function(uint, uint) CheckNamedFramebufferStatus;
    void function(uint, uint, int, int, int, int, int, int, int, int, uint, uint) BlitNamedFramebuffer;
    void function(uint, uint, int, const(float)*) ClearNamedFramebufferfv;
    void function(int, int, int, int) Viewport;
    void function(ubyte) DepthMask;
    void function(ubyte, ubyte, ubyte, ubyte) ColorMask;
    void function(int, int, int, int, uint, uint, void*) ReadPixels;
    void function(uint, int) PixelStorei;
    void function(DebugCallback, const(void)*) DebugMessageCallback;
    void function(uint, int*) GetIntegerv;
}

package alias DebugCallback = extern (System) void function(uint source, uint type, uint id, uint severity, int length,
    const(char)* message, const(void)* user) nothrow;

package Gl loadGl(FindFunction find)
{
    Gl gl;
    static foreach (i; 0 .. Gl.tupleof.length)
    {
        gl.tupleof[i] = cast(typeof(gl.tupleof[i])) find("gl" ~ __traits(identifier, Gl.tupleof[i]));
        if (!gl.tupleof[i])
            throw new Exception("the graphics driver lacks gl" ~ __traits(identifier, Gl.tupleof[i]));
    }
    return gl;
}
