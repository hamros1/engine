/// Linux TCP sockets and level-triggered readiness with a zero-timeout epoll wait.
module engine.platform.linux.sockets;

import core.stdc.errno : errno, EAGAIN, EINPROGRESS, EINTR;
import core.sys.linux.epoll;
import core.sys.linux.netinet.tcp : TCP_INFO;
import core.sys.posix.arpa.inet : inet_pton, htons, ntohs;
import core.sys.posix.fcntl : O_CLOEXEC, O_NONBLOCK;
import core.sys.posix.netinet.in_;
import core.sys.posix.netinet.tcp : TCP_NODELAY;
import core.sys.posix.poll : pollfd, POLLIN, POLLOUT, waitFor = poll;
import core.sys.posix.sys.socket;
import core.sys.posix.unistd : closeFd = close;
import core.time : Duration, MonoTime;
import std.string : indexOf, toStringz;

private extern (C) int accept4(int fd, sockaddr* address, socklen_t* length, int flags) nothrow @nogc;
private enum socketFlags = O_NONBLOCK | O_CLOEXEC;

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

bool isIpAddress(string ip)
{
    Address addr;
    return addr.parse(Endpoint(ip, 0));
}

private struct Address
{
    sockaddr_storage storage;
    socklen_t length;

    bool parse(Endpoint endpoint)
    {
        if (endpoint.ip.indexOf('\0') != -1)
            return false;
        const ip = endpoint.ip.toStringz;
        auto v4 = cast(sockaddr_in*) &storage;
        if (inet_pton(AF_INET, ip, &v4.sin_addr) == 1)
        {
            v4.sin_family = AF_INET;
            v4.sin_port = htons(endpoint.port);
            length = sockaddr_in.sizeof;
            return true;
        }
        auto v6 = cast(sockaddr_in6*) &storage;
        if (inet_pton(AF_INET6, ip, &v6.sin6_addr) == 1)
        {
            v6.sin6_family = AF_INET6;
            v6.sin6_port = htons(endpoint.port);
            length = sockaddr_in6.sizeof;
            return true;
        }
        return false;
    }

    auto ptr() { return cast(sockaddr*) &storage; }
}

/// For the socket of a library that opens its own. Waits until something can be read from it or written to it, or it is broken, but no longer than so long. False: nothing.
bool awaitSocket(int fd, bool toRead, bool toWrite, Duration most)
{
    const until = MonoTime.currTime + most;
    for (;;)
    {
        const left = until - MonoTime.currTime;
        pollfd one = {fd, cast(short)((toRead ? POLLIN : 0) | (toWrite ? POLLOUT : 0))};
        const ready = waitFor(&one, 1, left > Duration.zero ? cast(int) left.total!"msecs" + 1 : 0);
        if (ready > 0 || ready < 0 && errno != EINTR)
            return true;            // whoever reads from it hears what is wrong with it
        if (MonoTime.currTime >= until)
            return false;
    }
}

unittest
{
    import core.time : msecs;

    int[2] ends;
    assert(socketpair(AF_UNIX, SOCK_STREAM, 0, ends) == 0);
    scope (exit)
        closeFd(ends[0]);
    const from = MonoTime.currTime;
    assert(!awaitSocket(ends[0], true, false, 30.msecs) && MonoTime.currTime - from >= 30.msecs);
    assert(awaitSocket(ends[0], true, true, 30.msecs));         // it can be written to
    closeFd(ends[1]);
    assert(awaitSocket(ends[0], true, false, 30.msecs));        // nobody is there any more
}

private int watch(int fd, uint events)
{
    const pollFd = epoll_create1(EPOLL_CLOEXEC);
    if (pollFd < 0)
        return -1;
    epoll_event event;
    event.events = events;
    if (epoll_ctl(pollFd, EPOLL_CTL_ADD, fd, &event) == 0)
        return pollFd;
    closeFd(pollFd);
    return -1;
}

private uint readiness(int pollFd)
{
    epoll_event event;
    return epoll_wait(pollFd, &event, 1, 0) > 0 ? event.events : 0;
}

final class TcpSocket
{
    private int fd = -1;
    private int pollFd = -1;
    private SocketState status = SocketState.closed;

    private this(int fd, SocketState status)
    {
        this.fd = fd;
        int on = 1;
        pollFd = watch(fd, EPOLLIN | EPOLLOUT | EPOLLRDHUP);
        if (pollFd < 0 || setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, on.sizeof) != 0)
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
        const fd = socket(addr.storage.ss_family, SOCK_STREAM | socketFlags, IPPROTO_TCP);
        if (fd < 0)
            return null;
        const result = .connect(fd, addr.ptr, addr.length);
        if (result != 0 && errno != EINPROGRESS && errno != EINTR)
        {
            closeFd(fd);
            return null;
        }
        return new TcpSocket(fd, result == 0 ? SocketState.connected : SocketState.connecting);
    }

    SocketState state() const { return status; }

    /// Also completes a pending connect, checking SO_ERROR before declaring it connected.
    SocketReady poll()
    {
        if (status == SocketState.closed)
            return SocketReady.init;
        const events = readiness(pollFd);
        if (status == SocketState.connecting && events != 0)
        {
            int error;
            socklen_t size = error.sizeof;
            if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &size) != 0 || error != 0)
                close();
            else
                status = SocketState.connected;
        }
        return SocketReady((events & (EPOLLIN | EPOLLERR | EPOLLHUP | EPOLLRDHUP)) != 0,
            (events & EPOLLOUT) != 0);
    }

    /// Positive bytes, zero for would-block, or -1 for EOF or failure. Slices must be nonempty.
    ptrdiff_t read(scope ubyte[] bytes)
    {
        if (status != SocketState.connected)
            return -1;
        const n = recv(fd, bytes.ptr, bytes.length, 0);
        if (n > 0)
            return n;
        if (n < 0 && (errno == EAGAIN || errno == EINTR))
            return 0;
        return -1;
    }

    ptrdiff_t write(scope const(ubyte)[] bytes)
    {
        if (status != SocketState.connected)
            return -1;
        const n = send(fd, bytes.ptr, bytes.length, MSG_NOSIGNAL);
        if (n >= 0)
            return n;
        return errno == EAGAIN || errno == EINTR ? 0 : -1;
    }

    /// Of the other side, without its port. Empty when nobody is there.
    string address() const
    {
        import core.sys.posix.arpa.inet : inet_ntop;
        import std.string : fromStringz;

        Address addr;
        addr.length = addr.storage.sizeof;
        if (fd < 0 || getpeername(fd, addr.ptr, &addr.length) != 0)
            return "";
        char[INET6_ADDRSTRLEN] text;
        const isV4 = addr.storage.ss_family == AF_INET;
        const void* bytes = isV4 ? cast(void*) &(cast(sockaddr_in*) &addr.storage).sin_addr : cast(void*) &(cast(sockaddr_in6*) &addr.storage).sin6_addr;
        return inet_ntop(addr.storage.ss_family, bytes, text.ptr, text.length) ? text.ptr.fromStringz.idup : "";
    }

    TcpStatistics statistics() const
    {
        // Stable prefix of Linux tcp_info, through tcpi_total_retrans.
        struct TcpInfo
        {
            ubyte[8] flags;
            uint[15] beforeRtt;
            uint rtt;
            uint[7] beforeTotalRetrans;
            uint totalRetrans;
        }
        static assert(TcpInfo.rtt.offsetof == 68 && TcpInfo.totalRetrans.offsetof == 100);
        TcpInfo info;
        socklen_t size = info.sizeof;
        if (fd < 0 || getsockopt(fd, IPPROTO_TCP, TCP_INFO, &info, &size) != 0 || size < info.sizeof)
            return TcpStatistics.init;
        return TcpStatistics(info.rtt, info.totalRetrans);
    }

    void close()
    {
        if (pollFd >= 0)
            closeFd(pollFd);
        if (fd >= 0)
            closeFd(fd);
        pollFd = fd = -1;
        status = SocketState.closed;
    }
}

final class TcpListener
{
    private int fd = -1;
    private int pollFd = -1;

    private this(int fd, int pollFd)
    {
        this.fd = fd;
        this.pollFd = pollFd;
    }

    ~this() { close(); }

    static TcpListener listen(Endpoint endpoint)
    {
        Address addr;
        if (!addr.parse(endpoint))
            return null;
        const fd = socket(addr.storage.ss_family, SOCK_STREAM | socketFlags, IPPROTO_TCP);
        if (fd < 0)
            return null;
        int on = 1;
        if (setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &on, on.sizeof) == 0 &&
            bind(fd, addr.ptr, addr.length) == 0 && .listen(fd, SOMAXCONN) == 0)
        {
            const pollFd = watch(fd, EPOLLIN);
            if (pollFd >= 0)
                return new TcpListener(fd, pollFd);
        }
        closeFd(fd);
        return null;
    }

    TcpSocket receive()
    {
        if (fd < 0 || !(readiness(pollFd) & EPOLLIN))
            return null;
        const peer = accept4(fd, null, null, socketFlags);
        return peer < 0 ? null : new TcpSocket(peer, SocketState.connected);
    }

    ushort port() const
    {
        Address addr;
        addr.length = addr.storage.sizeof;
        if (fd < 0 || getsockname(fd, addr.ptr, &addr.length) != 0)
            return 0;
        if (addr.storage.ss_family == AF_INET)
            return ntohs((cast(sockaddr_in*) addr.ptr).sin_port);
        return ntohs((cast(sockaddr_in6*) addr.ptr).sin6_port);
    }

    void close()
    {
        if (pollFd >= 0)
            closeFd(pollFd);
        if (fd >= 0)
            closeFd(fd);
        pollFd = fd = -1;
    }
}
