/// Non-blocking TCP with numeric IP endpoints. The transport supplies the TLS host name separately.
module engine.platform.sockets;

version (linux)
    public import engine.platform.linux.sockets : Endpoint, SocketState, SocketReady, TcpStatistics,
        TcpSocket, TcpListener, isIpAddress, awaitSocket;
else version (Windows)
    public import engine.platform.windows.sockets : Endpoint, SocketState, SocketReady, TcpStatistics,
        TcpSocket, TcpListener, isIpAddress, awaitSocket;
