/// The window on Windows: Win32 with WGL.
module engine.platform.windows.window;

import core.sync.mutex : Mutex;
import core.sync.semaphore : Semaphore;
import core.sys.windows.windows;
import core.thread : Thread;
import engine.core.input : InputEvent, Key;
import engine.platform.windows.graphics : Graphics;
import engine.platform.windows.keys : isDown;
import engine.platform.windows.messages : Messages;
import std.conv : text;
import std.utf : toUTF16z;

/// While somebody drags a window, Windows does not come back from handling its messages. So they are handled on a thread of their own, and the game,
/// its connection and its picture go on. What both threads touch is behind the door.
final class Window
{
    enum Shown : bool { no, yes }

    private HWND window;
    private Graphics graphics;
    private Thread thread;
    private string failure;
    private uint currentWidth, currentHeight;   /// as the game knows them: they change only in poll

    private Mutex door;
    private Messages messages;                  /// behind the door
    private InputEvent[] handedOut;

    private bool held;                          /// the pointer. Of the window's thread, like the next one
    private POINT heldAt;

    this(string title, uint width, uint height, Shown shown)
    {
        door = new Mutex;
        beSharp();
        auto opened = new Semaphore;
        thread = new Thread({ run(title, width, height, shown, opened); });
        thread.isDaemon = true;
        thread.start();
        opened.wait();
        if (!window)
        {
            thread.join();
            throw new Exception(failure);
        }
        scope (failure)
            close();
        graphics.open(window);
        synchronized (door)
        {
            messages.events = null;
            currentWidth = messages.width;
            currentHeight = messages.height;
        }
        if (shown)
            PostMessageW(window, showIt, 0, 0);
    }

    void close()
    {
        if (!window)
            return;
        graphics.close(window);
        PostMessageW(window, endIt, 0, 0);
        thread.join();
        window = null;
    }

    uint width() const pure nothrow @nogc @safe
    {
        return currentWidth;
    }

    uint height() const pure nothrow @nogc @safe
    {
        return currentHeight;
    }

    void* findFunction(const(char)* name) nothrow @nogc
    {
        return graphics.find(name);
    }

    void swap()
    {
        graphics.swap();
        if (IsIconic(window))           // no screen makes a minimised window wait
            Sleep(10);
    }

    /// Show a picture only when the screen starts a new one.
    void waitForScreen(bool wait)
    {
        graphics.waitForScreen(wait);
    }

    void title(string text)
    {
        SetWindowTextW(window, text.toUTF16z);
    }

    /// Hides the pointer and reports how far the mouse moves. Afterwards the pointer is where it was.
    void captureMouse(bool capture)
    {
        synchronized (door)
        {
            // Without the focus the pointer is somebody else's. Whoever still wants it then asks again.
            if (capture == messages.captured || capture && !messages.focused)
                return;
            messages.captured = capture;
        }
        PostMessageW(window, holdIt, 0, 0);
    }

    const(InputEvent)[] poll()
    {
        synchronized (door)
        {
            messages.checkShift((key) nothrow => isDown(key));
            auto filled = messages.events;
            messages.events = handedOut[0 .. 0].assumeSafeAppend;
            handedOut = filled;
            currentWidth = messages.width;
            currentHeight = messages.height;
        }
        return handedOut;
    }

    // From here on everything runs on the window's thread.

    private void run(string title, uint width, uint height, bool shown, Semaphore opened)
    {
        try
            open(title, width, height, shown);
        catch (Exception problem)
            failure = problem.msg;
        const works = window !is null;
        opened.notify();
        if (!works)
            return;
        MSG message;
        while (GetMessageW(&message, null, 0, 0) > 0)
        {
            TranslateMessage(&message);         // puts the letter behind the key
            DispatchMessageW(&message);
        }
    }

    private void open(string title, uint width, uint height, bool shown)
    {
        enum name = "engine"w;
        auto program = GetModuleHandleW(null);
        WNDCLASSEXW kind = {
            cbSize: WNDCLASSEXW.sizeof, style: CS_OWNDC, lpfnWndProc: &answer, hInstance: program,
            hCursor: LoadCursorW(null, IDC_ARROW), lpszClassName: name.ptr,
        };
        RegisterClassExW(&kind);                // a second window finds it there already
        enum style = WS_OVERLAPPEDWINDOW;
        RECT inner = {right: width, bottom: height};
        AdjustWindowRectEx(&inner, style, 0, 0);
        int wide = inner.right - inner.left, high = inner.bottom - inner.top;
        RECT free;
        if (shown && SystemParametersInfoW(SPI_GETWORKAREA, 0, &free, 0))
        {
            // On a small screen the window is as large as there is room, as a window manager on Linux makes it
            wide = min(wide, free.right - free.left);
            high = min(high, free.bottom - free.top);
        }
        const x = shown ? free.left + (free.right - free.left - wide) / 2 : 0, y = shown ? free.top + (free.bottom - free.top - high) / 2 : 0;
        auto made = CreateWindowExW(0, name.ptr, title.toUTF16z, style, x, y, wide, high, null, null, program, cast(void*) this);
        if (!made)
            throw new Exception(text("Windows opens no window: error ", GetLastError()));
        RAWINPUTDEVICE mouse = {usUsagePage: 1, usUsage: 2, hwndTarget: made};
        if (!RegisterRawInputDevices(&mouse, 1, mouse.sizeof))
        {
            const error = GetLastError();
            DestroyWindow(made);
            throw new Exception(text("Windows gives no raw motion of the mouse: error ", error));
        }
        GetClientRect(made, &inner);            // a window that nobody sees is not told its size
        withDoor({
            messages.width = inner.right;
            messages.height = inner.bottom;
        });
        window = made;
    }

    private LRESULT handle(HWND handle, uint message, WPARAM code, LPARAM details) nothrow
    {
        switch (message)
        {
        case showIt:
            ShowWindow(handle, SW_SHOWNORMAL);
            SetForegroundWindow(handle);
            return 0;
        case holdIt:
            holdPointer(handle);
            return 0;
        case endIt:
            DestroyWindow(handle);
            return 0;
        case WM_DESTROY:
            ClipCursor(null);
            PostQuitMessage(0);
            return 0;
        case WM_GETMINMAXINFO:                  // a window for pictures may be larger than the screen
            auto limits = cast(MINMAXINFO*) details;
            limits.ptMaxTrackSize = POINT(short.max, short.max);
            return 0;
        case WM_ERASEBKGND:
            return 1;
        case dpiChanged:                        // it was moved to a screen with finer points
            const wished = cast(const(RECT)*) details;
            SetWindowPos(handle, null, wished.left, wished.top, wished.right - wished.left, wished.bottom - wished.top, SWP_NOZORDER | SWP_NOACTIVATE);
            return 0;
        case WM_SETCURSOR:
            if (!held || LOWORD(cast(uint) details) != HTCLIENT)
                break;
            SetCursor(null);
            return 1;
        case WM_SYSCOMMAND:
            if ((code & 0xFFF0) == SC_KEYMENU)  // Alt is a key of the game, not the way to a menu
                return 0;
            break;
        case WM_SYSCHAR:                        // would only make a sound
            return 0;
        case WM_INPUT:
            readMouse(cast(HRAWINPUT) details);
            break;
        case WM_SETFOCUS:
            withDoor({ messages.gainFocus((key) nothrow => isDown(key)); });
            return 0;
        case WM_KEYDOWN:
        case WM_KEYUP:
        case WM_SYSKEYDOWN:
        case WM_SYSKEYUP:
            if (isHalfOfAltGr(code, details))
                return 0;
            break;
        case WM_MOUSEMOVE:
            TRACKMOUSEEVENT leaving = {cbSize: TRACKMOUSEEVENT.sizeof, dwFlags: TME_LEAVE, hwndTrack: handle};
            TrackMouseEvent(&leaving);
            if (held)
                keepPointer();
            break;
        default:
            break;
        }

        bool taken, holds;
        withDoor({
            taken = messages.take(message, code, details);
            holds = messages.holdsButton;
        });
        // Whoever presses a button hears of its end, wherever that is
        if (holds && GetCapture() != handle)
            SetCapture(handle);
        else if (!holds && GetCapture() == handle)
            ReleaseCapture();
        if (message == WM_KILLFOCUS)
            holdPointer(handle);
        if (!taken)
            return DefWindowProcW(handle, message, code, details);
        return message == WM_XBUTTONDOWN || message == WM_XBUTTONUP;
    }

    private void withDoor(scope void delegate() nothrow work) nothrow
    {
        door.lock_nothrow();
        scope (exit)
            door.unlock_nothrow();
        work();
    }

    /// Does what the game wants with the pointer now.
    private void holdPointer(HWND handle) nothrow
    {
        bool wanted;
        withDoor({ wanted = messages.captured; });
        if (wanted == held)
            return;
        held = wanted;
        if (held)
        {
            GetCursorPos(&heldAt);
            keepPointer();
            SetCursor(null);
            return;
        }
        ClipCursor(null);
        SetCursorPos(heldAt.x, heldAt.y);
        SetCursor(LoadCursorW(null, IDC_ARROW));
    }

    private void keepPointer() nothrow
    {
        const only = RECT(heldAt.x, heldAt.y, heldAt.x + 1, heldAt.y + 1);
        ClipCursor(&only);
    }

    private void readMouse(HRAWINPUT input) nothrow
    {
        RAWINPUT raw;
        uint size = raw.sizeof;
        if (GetRawInputData(input, RID_INPUT, &raw, &size, RAWINPUTHEADER.sizeof) == uint.max || raw.header.dwType != RIM_TYPEMOUSE)
            return;
        int x = raw.data.mouse.lLastX, y = raw.data.mouse.lLastY;
        const isPlace = (raw.data.mouse.usFlags & MOUSE_MOVE_ABSOLUTE) != 0;
        if (isPlace)                            // from 0 to 65535 over the screen
        {
            const whole = (raw.data.mouse.usFlags & MOUSE_VIRTUAL_DESKTOP) != 0;
            x = MulDiv(x, GetSystemMetrics(whole ? SM_CXVIRTUALSCREEN : SM_CXSCREEN), ushort.max);
            y = MulDiv(y, GetSystemMetrics(whole ? SM_CYVIRTUALSCREEN : SM_CYSCREEN), ushort.max);
        }
        withDoor({ messages.move(x, y, isPlace); });
    }

    /// Before AltGr, Windows tells of a left Control that nobody touched. It comes at the same moment as the right Alt.
    private static bool isHalfOfAltGr(WPARAM code, LPARAM details) nothrow
    {
        enum extended = 1 << 24;
        MSG next;
        return code == VK_CONTROL && !(details & extended) && PeekMessageW(&next, null, WM_KEYFIRST, WM_KEYLAST, PM_NOREMOVE)
            && next.message >= WM_KEYDOWN && next.message <= WM_SYSKEYUP && next.message != WM_CHAR && next.wParam == VK_MENU
            && next.lParam & extended && next.time == cast(DWORD) GetMessageTime();
    }
}

private enum uint showIt = WM_APP, holdIt = WM_APP + 1, endIt = WM_APP + 2;
private enum uint dpiChanged = 0x02E0;          // WM_DPICHANGED

private int min(int a, int b) pure nothrow @nogc @safe
{
    return a < b ? a : b;
}

/// Every point of the picture is one of the screen, also where Windows makes other programs larger. Before the first window.
private void beSharp()
{
    alias SetAwareness = extern (Windows) BOOL function(ptrdiff_t) nothrow @nogc;
    enum ptrdiff_t eachScreen = -4;             // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2, since Windows 10 1703
    if (auto set = cast(SetAwareness) GetProcAddress(GetModuleHandleW("user32.dll"), "SetProcessDpiAwarenessContext"))
        set(eachScreen);
}

private extern (Windows) LRESULT answer(HWND handle, uint message, WPARAM code, LPARAM details) nothrow
{
    if (message == WM_NCCREATE)
        SetWindowLongPtrW(handle, GWLP_USERDATA, cast(LONG_PTR)(cast(const(CREATESTRUCTW)*) details).lpCreateParams);
    auto window = cast(Window) cast(void*) GetWindowLongPtrW(handle, GWLP_USERDATA);
    return window ? window.handle(handle, message, code, details) : DefWindowProcW(handle, message, code, details);
}
