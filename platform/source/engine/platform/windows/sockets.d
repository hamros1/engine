/// TCP sockets of Windows. Like the Linux half they never wait, and tell what is ready at the moment one asks.
module engine.platform.windows.sockets;

import core.sys.windows.winsock2;
import core.time : Duration, MonoTime;
import std.string : fromStringz, indexOf, toStringz;

struct Endpoint
{
    string ip;
    ushort port;
}

enum SocketState { connecting, connected, closed }

struct SocketReady
{
    bool read, write;
}

struct TcpStatistics
{
    uint roundTripUs, resent;
}

/// Windows wants to hear once from every program that uses its sockets.
shared static this()
{
    WSADATA data;
    WSAStartup(0x0202, &data);          // version 2.2
}

bool isIpAddress(string ip)
{
    Address addr;
    return addr.parse(Endpoint(ip, 0));
}

private struct Address
{
    align (8) ubyte[128] storage;       // SOCKADDR_STORAGE
    int length;

    bool parse(Endpoint endpoint)
    {
        if (endpoint.ip.indexOf('\0') != -1)
            return false;
        const ip = endpoint.ip.toStringz;
        if (inet_pton(AF_INET, ip, &v4.sin_addr) == 1)
        {
            v4.sin_family = AF_INET;
            v4.sin_port = htons(endpoint.port);
            length = sockaddr_in.sizeof;
            return true;
        }
        if (inet_pton(AF_INET6, ip, &v6.sin6_addr) == 1)
        {
            v6.sin6_family = AF_INET6;
            v6.sin6_port = htons(endpoint.port);
            length = sockaddr_in6.sizeof;
            return true;
        }
        return false;
    }

    auto ptr() { return cast(sockaddr*) storage.ptr; }
    auto v4() { return cast(sockaddr_in*) storage.ptr; }
    auto v6() { return cast(sockaddr_in6*) storage.ptr; }
    int family() { return v4.sin_family; }
}

/// For the socket of a library that opens its own. Waits until something can be read from it or written to it, or it is broken, but no longer than so long. False: nothing.
bool awaitSocket(int fd, bool toRead, bool toWrite, Duration most)
{
    const until = MonoTime.currTime + most;
    for (;;)
    {
        const left = until - MonoTime.currTime;
        WSAPOLLFD one = {cast(SOCKET) fd, cast(short)((toRead ? POLLRDNORM : 0) | (toWrite ? POLLWRNORM : 0))};
        const ready = WSAPoll(&one, 1, left > Duration.zero ? cast(int) left.total!"msecs" + 1 : 0);
        if (ready != 0)
            return true;            // whoever reads from it hears what is wrong with it
        if (MonoTime.currTime >= until)
            return false;
    }
}

unittest
{
    import core.time : msecs;

    auto listener = TcpListener.listen(Endpoint("127.0.0.1", 0));
    auto near = TcpSocket.connect(Endpoint("127.0.0.1", listener.port));
    assert(awaitSocket(cast(int) listener.fd, true, false, 2000.msecs));
    auto far = listener.receive();
    const from = MonoTime.currTime;
    assert(!awaitSocket(cast(int) far.fd, true, false, 30.msecs) && MonoTime.currTime - from >= 30.msecs);
    assert(awaitSocket(cast(int) far.fd, true, true, 30.msecs));        // it can be written to
    near.close();
    assert(awaitSocket(cast(int) far.fd, true, false, 2000.msecs));     // nobody is there any more
}

private bool wouldWait()
{
    const error = WSAGetLastError();
    return error == WSAEWOULDBLOCK || error == WSAEINTR;
}

/// Nobody inherits it, and it never waits.
private SOCKET openSocket(int family)
{
    enum uint overlapped = 1, noInherit = 0x80;     // WSA_FLAG_OVERLAPPED, WSA_FLAG_NO_HANDLE_INHERIT
    const made = WSASocketW(family, SOCK_STREAM, IPPROTO_TCP, null, 0, overlapped | noInherit);
    if (made == INVALID_SOCKET || neverWaits(made))
        return made;
    closesocket(made);
    return INVALID_SOCKET;
}

private bool neverWaits(SOCKET socket)
{
    uint on = 1;
    return ioctlsocket(socket, FIONBIO, &on) == 0;
}

final class TcpSocket
{
    private SOCKET fd = INVALID_SOCKET;
    private SocketState status = SocketState.closed;

    private this(SOCKET fd, SocketState status)
    {
        this.fd = fd;
        int on = 1;
        if (setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, on.sizeof) != 0)
            close();
        else
            this.status = status;
    }

    ~this() { close(); }

    static TcpSocket connect(Endpoint endpoint)
    {
        Address addr;
        if (!addr.parse(endpoint))
            return null;
        const fd = openSocket(addr.family);
        if (fd == INVALID_SOCKET)
            return null;
        const result = .connect(fd, addr.ptr, addr.length);
        if (result != 0 && !wouldWait)
        {
            closesocket(fd);
            return null;
        }
        return new TcpSocket(fd, result == 0 ? SocketState.connected : SocketState.connecting);
    }

    SocketState state() const { return status; }

    /// Also completes a pending connect, checking that it succeeded before declaring it connected.
    SocketReady poll()
    {
        if (status == SocketState.connecting)
            finishConnect();
        if (status != SocketState.connected)
            return SocketReady.init;
        WSAPOLLFD one = {fd, POLLRDNORM | POLLWRNORM};
        if (WSAPoll(&one, 1, 0) <= 0)
            return SocketReady.init;
        return SocketReady((one.revents & (POLLRDNORM | POLLERR | POLLHUP | POLLNVAL)) != 0, (one.revents & POLLWRNORM) != 0);
    }

    /// By select: before Windows 10 version 2004, WSAPoll says nothing about a connect that failed.
    private void finishConnect()
    {
        fd_set writable, failed;
        FD_SET(fd, &writable);
        FD_SET(fd, &failed);
        timeval now;
        const ready = select(0, null, &writable, &failed, &now);
        if (ready == 0)
            return;
        int error;
        int size = error.sizeof;
        if (ready < 0 || FD_ISSET(fd, &failed) || getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &size) != 0 || error != 0)
            close();
        else
            status = SocketState.connected;
    }

    /// Positive bytes, zero for would-block, or -1 for EOF or failure. Slices must be nonempty.
    ptrdiff_t read(scope ubyte[] bytes)
    {
        if (status != SocketState.connected)
            return -1;
        const n = recv(fd, bytes.ptr, atMost(bytes.length), 0);
        if (n > 0)
            return n;
        return n < 0 && wouldWait ? 0 : -1;
    }

    ptrdiff_t write(scope const(ubyte)[] bytes)
    {
        if (status != SocketState.connected)
            return -1;
        const n = send(fd, bytes.ptr, atMost(bytes.length), 0);
        if (n >= 0)
            return n;
        return wouldWait ? 0 : -1;
    }

    /// Of the other side, without its port. Empty when nobody is there.
    string address() const
    {
        Address addr;
        addr.length = addr.storage.sizeof;
        if (fd == INVALID_SOCKET || getpeername(fd, addr.ptr, &addr.length) != 0)
            return "";
        char[46] text = 0;              // INET6_ADDRSTRLEN
        const void* bytes = addr.family == AF_INET ? cast(void*) &addr.v4.sin_addr : cast(void*) &addr.v6.sin6_addr;
        return inet_ntop(addr.family, bytes, text.ptr, text.length) ? text.ptr.fromStringz.idup : "";
    }

    /// Since Windows 10 1703. Windows counts resent bytes and not packets, so what was resent is how many full packets those are.
    TcpStatistics statistics() const
    {
        static struct TcpInfo           // TCP_INFO_v0
        {
            uint state, packetSize;
            ulong connectedMs;
            bool timestamps;
            uint roundTripUs, leastRoundTripUs, inFlight, window, sendWindow, receiveWindow, receiveBuffer;
            ulong bytesOut, bytesIn;
            uint reordered, resentBytes, fastResent, repeatedAnswers, timeouts;
            ubyte resentOpenings;
        }
        static assert(TcpInfo.sizeof == 88 && TcpInfo.roundTripUs.offsetof == 20 && TcpInfo.resentBytes.offsetof == 68);
        enum uint tcpInfo = 0xD800_0027;        // SIO_TCP_INFO
        uint version_, size;
        TcpInfo info;
        if (fd == INVALID_SOCKET || WSAIoctl(fd, tcpInfo, &version_, version_.sizeof, &info, info.sizeof, &size, null, null) != 0 || size < info.sizeof)
            return TcpStatistics.init;
        return TcpStatistics(info.roundTripUs, info.packetSize ? (info.resentBytes + info.packetSize - 1) / info.packetSize : 0);
    }

    void close()
    {
        if (fd != INVALID_SOCKET)
            closesocket(fd);
        fd = INVALID_SOCKET;
        status = SocketState.closed;
    }
}

private enum int asManyAsPossible = int.max;        // SOMAXCONN: the system chooses how many may wait to be received

private int atMost(size_t length) pure nothrow @nogc @safe
{
    return length < int.max ? cast(int) length : int.max;
}

final class TcpListener
{
    private SOCKET fd = INVALID_SOCKET;

    private this(SOCKET fd) { this.fd = fd; }

    ~this() { close(); }

    static TcpListener listen(Endpoint endpoint)
    {
        Address addr;
        if (!addr.parse(endpoint))
            return null;
        const fd = openSocket(addr.family);
        if (fd == INVALID_SOCKET)
            return null;
        // SO_REUSEADDR would let another program take the same port here. A port just left is free again without it.
        int on = 1;
        if (setsockopt(fd, SOL_SOCKET, SO_EXCLUSIVEADDRUSE, &on, on.sizeof) == 0 &&
            bind(fd, addr.ptr, addr.length) == 0 && .listen(fd, asManyAsPossible) == 0)
            return new TcpListener(fd);
        closesocket(fd);
        return null;
    }

    TcpSocket receive()
    {
        if (fd == INVALID_SOCKET)
            return null;
        const peer = accept(fd, null, null);        // it never waits, like the socket it comes from
        if (peer == INVALID_SOCKET)
            return null;
        if (neverWaits(peer))
            return new TcpSocket(peer, SocketState.connected);
        closesocket(peer);
        return null;
    }

    ushort port() const
    {
        Address addr;
        addr.length = addr.storage.sizeof;
        if (fd == INVALID_SOCKET || getsockname(fd, addr.ptr, &addr.length) != 0)
            return 0;
        return ntohs(addr.family == AF_INET ? addr.v4.sin_port : addr.v6.sin6_port);
    }

    void close()
    {
        if (fd != INVALID_SOCKET)
            closesocket(fd);
        fd = INVALID_SOCKET;
    }
}

unittest // A connect that nobody answers ends as closed, and one that is answered carries bytes and knows the other side
{
    import core.thread : Thread;
    import core.time : msecs, seconds;

    void until(scope bool delegate() done)
    {
        const last = MonoTime.currTime + 10.seconds;
        while (!done())
        {
            assert(MonoTime.currTime < last, "it takes too long");
            Thread.sleep(1.msecs);
        }
    }
    auto listener = TcpListener.listen(Endpoint("127.0.0.1", 0));
    const port = listener.port;
    auto near = TcpSocket.connect(Endpoint("127.0.0.1", port));
    TcpSocket far;
    until(() => (far = listener.receive()) !is null);
    until(() { near.poll(); return near.state == SocketState.connected; });
    assert(near.address == "127.0.0.1" && !far.poll().read && near.poll().write);
    assert(near.write([1, 2, 3]) == 3);
    until(() => far.poll().read);
    ubyte[8] bytes;
    assert(far.read(bytes) == 3 && bytes[0 .. 3] == [1, 2, 3] && far.read(bytes) == 0);
    near.close();
    until(() => far.poll().read);
    assert(far.read(bytes) == -1);
    listener.close();
    auto alone = TcpSocket.connect(Endpoint("127.0.0.1", port));
    until(() { alone.poll(); return alone.state == SocketState.closed; });
    assert(TcpSocket.connect(Endpoint("nobody", 1)) is null && isIpAddress("::1") && !isIpAddress("localhost"));
}

private extern (Windows) nothrow @nogc
{
    int inet_pton(int family, const(char)* text, void* address);
    const(char)* inet_ntop(int family, const(void)* address, char* text, size_t size);
    SOCKET WSASocketW(int family, int type, int protocol, void* info, uint group, uint flags);
    int WSAIoctl(SOCKET socket, uint code, void* in_, uint inSize, void* out_, uint outSize, uint* size, void* overlapped, void* done);
}
