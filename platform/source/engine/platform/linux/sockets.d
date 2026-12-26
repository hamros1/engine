/// Linux TCP sockets. Each is asked whether it is ready with a poll that does not wait, so a line needs one open file and no second one.
module engine.platform.linux.sockets;

import core.stdc.errno : errno, EAGAIN, EINPROGRESS, EINTR;
import core.sys.linux.netinet.tcp : TCP_INFO;
import core.sys.posix.arpa.inet : inet_pton, htons, ntohs;
import core.sys.posix.fcntl : O_CLOEXEC, O_NONBLOCK;
import core.sys.posix.netinet.in_;
import core.sys.posix.netinet.tcp : TCP_NODELAY;
import core.sys.posix.poll : pollfd, POLLERR, POLLHUP, POLLIN, POLLOUT, waitFor = poll;
import core.sys.posix.sys.socket;
import core.sys.posix.unistd : closeFd = close;
import core.time : Duration, MonoTime;
import std.string : indexOf, toStringz;

private extern (C) int accept4(int fd, sockaddr* address, socklen_t* length, int flags) nothrow @nogc;
private enum socketFlags = O_NONBLOCK | O_CLOEXEC;
private enum short peerStopped = 0x2000;        // Linux's POLLRDHUP: the other side sends nothing more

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

private int readiness(int fd, int events)
{
    pollfd one = {fd, cast(short) events};
    return waitFor(&one, 1, 0) > 0 ? one.revents : 0;
}

/// Whether an accepted line came in through the interface that has the address it was sent to, or from this computer itself. Linux also takes what another
/// network sends for that address, so without this a computer at home could reach a server that listens only in the private network. Asked each time, since
/// a private network that ends and begins again has a new interface.
private bool cameInWhereItMay(int fd)
{
    Address local;
    local.length = local.storage.sizeof;
    if (getsockname(fd, local.ptr, &local.length) != 0)
        return false;
    if (local.storage.ss_family != AF_INET)
        return true;                    // the servers have no address of the other kind (platform.address)
    // Linux tells it among the options of the last packet: the head of a control message, and an in_pktinfo that begins with the number of the interface
    static struct Told
    {
        cmsghdr head;
        int through;
        in_addr[2] addresses;
    }
    int on = 1;
    Told told;
    socklen_t size = told.sizeof;
    enum packetInfo = 8, packetOptions = 9;         // IP_PKTINFO and IP_PKTOPTIONS of linux/in.h
    if (setsockopt(fd, IPPROTO_IP, packetInfo, &on, on.sizeof) != 0 || getsockopt(fd, IPPROTO_IP, packetOptions, &told, &size) != 0
        || size < told.sizeof || told.head.cmsg_type != packetInfo)
        return false;
    return hasAddress(told.through, (cast(sockaddr_in*) &local.storage).sin_addr);
}

private bool hasAddress(uint number, in_addr address)
{
    import core.sys.linux.ifaddrs : freeifaddrs, getifaddrs, ifaddrs;
    import core.sys.posix.net.if_ : if_nametoindex;

    enum isLoopback = 8;                // IFF_LOOPBACK
    ifaddrs* all;
    if (getifaddrs(&all) != 0)
        return false;
    scope (exit)
        freeifaddrs(all);
    for (auto one = all; one; one = one.ifa_next)
        if (one.ifa_addr && one.ifa_addr.sa_family == AF_INET && ((one.ifa_flags & isLoopback) || (cast(sockaddr_in*) one.ifa_addr).sin_addr.s_addr == address.s_addr)
            && if_nametoindex(one.ifa_name) == number)
            return true;
    return false;
}

unittest // this computer's own line may come in at any of its addresses, and through an interface without the address none may
{
    import core.sys.posix.net.if_ : if_nametoindex;

    in_addr here;
    assert(inet_pton(AF_INET, "127.0.0.1", &here) == 1);
    const own = if_nametoindex("lo");
    assert(own && hasAddress(own, here) && !hasAddress(own + 1_000_000, here) && !hasAddress(0, here));
    in_addr other;
    assert(inet_pton(AF_INET, "100.64.9.9", &other) == 1);
    assert(hasAddress(own, other));
}

final class TcpSocket
{
    private int fd = -1;
    private SocketState status = SocketState.closed;

    private this(int fd, SocketState status)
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
        const events = readiness(fd, POLLIN | POLLOUT | peerStopped);
        if (status == SocketState.connecting && events != 0)
        {
            int error;
            socklen_t size = error.sizeof;
            if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &size) != 0 || error != 0)
                close();
            else
                status = SocketState.connected;
        }
        return SocketReady((events & (POLLIN | POLLERR | POLLHUP | peerStopped)) != 0,
            (events & POLLOUT) != 0);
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
        if (fd >= 0)
            closeFd(fd);
        fd = -1;
        status = SocketState.closed;
    }
}

final class TcpListener
{
    private int fd = -1;

    private this(int fd)
    {
        this.fd = fd;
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
            return new TcpListener(fd);
        closeFd(fd);
        return null;
    }

    /// Null: nobody waits, or whoever did came in from a network that has nothing to do here.
    TcpSocket receive()
    {
        foreach (_; 0 .. 64)            // the others keep nobody out, and are too many to be gone through at once
        {
            const peer = fd < 0 ? -1 : accept4(fd, null, null, socketFlags);
            if (peer < 0)
                return null;
            if (cameInWhereItMay(peer))
                return new TcpSocket(peer, SocketState.connected);
            closeFd(peer);
        }
        return null;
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
        if (fd >= 0)
            closeFd(fd);
        fd = -1;
    }
}
