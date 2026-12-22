/// The parts of Xlib, XInput 2 and GLX that the window uses, declared by hand from their documentation.
module engine.platform.linux.x11;

import core.stdc.config : c_long, c_ulong;

extern (C) nothrow @nogc:

struct Display;
struct Visual;
struct Screen;
struct GlxConfig;
struct GlxContext;
alias Id = c_ulong;

struct XVisualInfo
{
    Visual* visual;
    c_ulong visualId;
    int screen, depth, class_;
    c_ulong red, green, blue;
    int colormapSize, bitsPerRgb;
}

struct XSetWindowAttributes
{
    Id backgroundPixmap;
    c_ulong backgroundPixel;
    Id borderPixmap;
    c_ulong borderPixel;
    int bitGravity, winGravity, backingStore;
    c_ulong backingPlanes, backingPixel;
    int saveUnder;
    c_long eventMask, doNotPropagateMask;
    int overrideRedirect;
    Id colormap, cursor;
}

struct XKeyEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    Id window, root, subwindow;
    c_ulong time;
    int x, y, xRoot, yRoot;
    uint state;
    uint detail;        /// key or button
    int sameScreen;
}

struct XKeymapEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    Id window;
    ubyte[32] keys;
}

/// Motion and crossing events share this prefix through the coordinates.
struct XMotionEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    Id window, root, subwindow;
    c_ulong time;
    int x, y, xRoot, yRoot;
}

struct XConfigureEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    Id event, window;
    int x, y, width, height;
}

struct XClientMessageEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    Id window, messageType;
    int format;
    c_long[5] data;
}

struct XGenericEventCookie
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    int extension, eventType;
    uint cookie;
    void* data;
}

union XEvent
{
    int type;
    XKeyEvent key;
    XKeymapEvent keymap;
    XMotionEvent motion;
    XConfigureEvent configure;
    XClientMessageEvent message;
    XGenericEventCookie cookie;
    c_long[24] size;
}

struct XIEventMask
{
    int deviceId, maskLength;
    ubyte* mask;
}

struct XIRawEvent
{
    int type;
    c_ulong serial;
    int sendEvent;
    Display* display;
    int extension, eventType;
    c_ulong time;
    int deviceId, sourceId, detail, flags;
    int maskLength;
    ubyte* mask;
    double* values;
    double* rawValues;
}

struct XColor
{
    c_ulong pixel;
    ushort red, green, blue;
    char flags, pad;
}

enum
{
    keyPress = 2, keyRelease = 3, buttonPress = 4, buttonRelease = 5, motionNotify = 6,
    enterNotify = 7, leaveNotify = 8, focusIn = 9, focusOut = 10, keymapNotify = 11, configureNotify = 22,
    clientMessage = 33, genericEvent = 35,
}

enum c_long keyMask = 0b11, buttonMask = 0b1100, crossingMask = 1 << 4 | 1 << 5, motionMask = 1 << 6;
enum c_long keymapStateMask = 1 << 14, structureMask = 1 << 17, focusMask = 1 << 21;
enum c_ulong withBackground = 1 << 1, withBorder = 1 << 3, withEvents = 1 << 11, withColormap = 1 << 13;
enum inputOutput = 1, grabAsync = 1, rawMotion = 17, allMasterDevices = 1;

Display* XOpenDisplay(const(char)*);
int XCloseDisplay(Display*);
int XDefaultScreen(Display*);
Id XRootWindow(Display*, int);
Id XCreateColormap(Display*, Id, Visual*, int);
Id XCreateWindow(Display*, Id, int, int, uint, uint, uint, int, uint, Visual*, c_ulong, XSetWindowAttributes*);
int XDestroyWindow(Display*, Id);
int XStoreName(Display*, Id, const(char)*);
int XMapWindow(Display*, Id);
Id XInternAtom(Display*, const(char)*, int);
int XSetWMProtocols(Display*, Id, Id*, int);
int XPending(Display*);
int XNextEvent(Display*, XEvent*);
int XSync(Display*, int);
int XFlush(Display*);
int XFree(void*);
int XGrabPointer(Display*, Id, int, uint, int, int, Id, Id, c_ulong);
int XUngrabPointer(Display*, c_ulong);
int XWarpPointer(Display*, Id, Id, int, int, uint, uint, int, int);
Id XCreateBitmapFromData(Display*, Id, const(char)*, uint, uint);
Id XCreatePixmapCursor(Display*, Id, Id, XColor*, XColor*, uint, uint);
int XFreePixmap(Display*, Id);
int XFreeCursor(Display*, Id);
int XQueryExtension(Display*, const(char)*, int*, int*, int*);
int XGetEventData(Display*, XGenericEventCookie*);
void XFreeEventData(Display*, XGenericEventCookie*);
int XLookupString(XKeyEvent*, char*, int, c_ulong*, void*);
int XkbSetDetectableAutoRepeat(Display*, int, int*);

int XISelectEvents(Display*, Id, XIEventMask*, int);
int XIQueryVersion(Display*, int*, int*);

GlxConfig** glXChooseFBConfig(Display*, int, const(int)*, int*);
XVisualInfo* glXGetVisualFromFBConfig(Display*, GlxConfig*);
void* glXGetProcAddressARB(const(char)*);
int glXMakeCurrent(Display*, Id, GlxContext*);
void glXDestroyContext(Display*, GlxContext*);
void glXSwapBuffers(Display*, Id);

alias CreateContext = GlxContext* function(Display*, GlxConfig*, GlxContext*, int, const(int)*);
alias SwapInterval = void function(Display*, Id, int);
