/// The game's opaque network transport.
module engine.net;

public import engine.net.connection;
public import engine.net.memory;
public import engine.net.simulate;
public import engine.net.tcp;
public import engine.net.tls : TlsIdentity, TlsTrust, gateAlpn, authAlpn;

version (DevelopmentTrust)
    public import engine.net.tls : certificateFingerprint, developmentIdentity;
