/// OpenGL in a window of Windows, by WGL.
module engine.platform.windows.graphics;

import core.sys.windows.windows;
import core.volatile : volatileLoad;

// Laptops often have two graphics cards. The drivers of NVIDIA and AMD look for these names in a program and then take the strong one.
export extern (C) __gshared uint NvOptimusEnablement = 1;
export extern (C) __gshared uint AmdPowerXpressRequestHighPerformance = 1;

package struct Graphics
{
    private HDC device;
    private HGLRC context;
    private HMODULE library;
    private extern (Windows) int function(int) nothrow @nogc swapInterval;

    /// For the thread that calls it.
    void open(HWND window)
    {
        // The linker leaves out what nobody reads
        volatileLoad(&NvOptimusEnablement);
        volatileLoad(&AmdPowerXpressRequestHighPerformance);
        device = GetDC(window);
        PIXELFORMATDESCRIPTOR wanted = {
            nSize: PIXELFORMATDESCRIPTOR.sizeof, nVersion: 1, dwFlags: PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER,
            iPixelType: PFD_TYPE_RGBA, cColorBits: 24, iLayerType: PFD_MAIN_PLANE,
        };
        const format = ChoosePixelFormat(device, &wanted);
        if (!format || !SetPixelFormat(device, format, &wanted))
            throw new Exception("the graphics driver offers no suitable window");
        library = GetModuleHandleW("opengl32.dll");
        // Only a context can say where the function is that makes a better one
        auto first = wglCreateContext(device);
        if (!first || !wglMakeCurrent(device, first))
            throw new Exception("the graphics driver does not offer OpenGL");
        auto create = cast(CreateContext) wglGetProcAddress("wglCreateContextAttribsARB");
        static immutable int[] attributes = [
            0x2091, 4, 0x2092, 5,   // version 4.5
            0x9126, 1,              // core profile
            0x2094, 1,              // with messages about mistakes
            0,
        ];
        context = create ? create(device, null, attributes.ptr) : null;
        wglMakeCurrent(null, null);
        wglDeleteContext(first);
        if (!context || !wglMakeCurrent(device, context))
            throw new Exception("the graphics driver does not offer OpenGL 4.5");
        swapInterval = cast(typeof(swapInterval)) wglGetProcAddress("wglSwapIntervalEXT");
    }

    void close(HWND window)
    {
        if (context)
        {
            wglMakeCurrent(null, null);
            wglDeleteContext(context);
        }
        if (device)
            ReleaseDC(window, device);
        context = null;
        device = null;
    }

    void* find(const(char)* name) nothrow @nogc
    {
        auto found = cast(void*) wglGetProcAddress(name);
        // Some drivers say 1, 2, 3 or -1 for no. What is as old as OpenGL 1.1 is only in the library itself.
        const number = cast(ptrdiff_t) found;
        return number >= -1 && number <= 3 ? cast(void*) GetProcAddress(library, name) : found;
    }

    void swap()
    {
        SwapBuffers(device);
    }

    void waitForScreen(bool wait)
    {
        if (swapInterval)
            swapInterval(wait);
    }
}

private alias CreateContext = extern (Windows) HGLRC function(HDC device, HGLRC share, const(int)* attributes) nothrow @nogc;
