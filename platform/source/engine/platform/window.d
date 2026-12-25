/// One window with a graphics context. Each system has its own class; this checks that they look the same from outside.
module engine.platform.window;

import engine.core.input : InputEvent;

version (linux)
    public import engine.platform.linux.window : Window;
else version (Windows)
    public import engine.platform.windows.window : Window;

/// Looks up a graphics function by name. Null when the driver lacks it.
alias FindFunction = void* delegate(const(char)* name) nothrow @nogc;

private enum isWindow(T) = is(typeof((T window) {
    window = new T("title", 640, 480, T.Shown.no);
    const(InputEvent)[] events = window.poll();     // valid until the next call
    window.captureMouse(true);                      // hides it and reports InputEvent.Kind.turn
    window.title = "another";
    window.swap();
    window.waitForScreen(true);
    uint size = window.width + window.height;
    FindFunction find = &window.findFunction;
    window.close();
}));
static assert(isWindow!Window);
