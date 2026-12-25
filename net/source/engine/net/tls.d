/// The OpenSSL boundary. Memory BIOs keep socket calls, readiness and SIGPIPE handling in platform.
module engine.net.tls;

import core.stdc.config : c_long;
import engine.net.connection : LinkFault;
import engine.platform.sockets : isIpAddress;
import std.exception : enforce;
import std.string : indexOf, toStringz, strip;

enum gateAlpn = "engine-gate/1";
enum authAlpn = "engine-auth/1";

struct TlsIdentity
{
    string certificatePem;    /// Leaf first, followed by any intermediate certificates.
    string keyPem;
}

final class TlsTrust
{
    private string[] certificates;
    private string host;

    private this() {}

    static TlsTrust roots(scope const(string)[] certificates, string host)
    {
        enforce(certificates.length && host.length && host.indexOf('\0') < 0,
            "TLS requires trust roots and a host name");
        auto trust = new TlsTrust;
        trust.certificates = certificates.dup;
        trust.host = host;
        return trust;
    }

    version (DevelopmentTrust)
    {
        private bool pinned;
        private ubyte[32] fingerprint;

        static TlsTrust pin(string fingerprint)
        {
            enforce(fingerprint.length == 64, "TLS certificate pin must have 64 hexadecimal digits");
            auto trust = new TlsTrust;
            foreach (i; 0 .. trust.fingerprint.length)
                trust.fingerprint[i] = cast(ubyte)(hexDigit(fingerprint[i * 2]) * 16 + hexDigit(fingerprint[i * 2 + 1]));
            trust.pinned = true;
            return trust;
        }

        private static uint hexDigit(char c)
        {
            if (c >= '0' && c <= '9')
                return c - '0';
            if (c >= 'a' && c <= 'f')
                return c - 'a' + 10;
            if (c >= 'A' && c <= 'F')
                return c - 'A' + 10;
            throw new Exception("TLS certificate pin must be hexadecimal");
        }
    }
}

version (DevelopmentTrust) {}
else
    static assert(!__traits(compiles, TlsTrust.pin(
        "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")),
        "pins must not be available in library");

package final class TlsContext
{
    private SSL_CTX* context;
    private immutable(ubyte)[] alpn;
    private const TlsTrust trust;       // Keeps the data read by the verification callback alive.

    private this(string name, const TlsTrust trust = null, int version_ = tls13)
    {
        this.trust = trust;
        enforce(name.length > 0 && name.length <= ubyte.max, "TLS requires a single ALPN name");
        alpn = ([cast(ubyte) name.length] ~ cast(const(ubyte)[]) name).idup;
        context = SSL_CTX_new(TLS_method());
        enforce(context !is null, "cannot create TLS context");
        scope (failure) dispose();
        require(SSL_CTX_ctrl(context, setMinVersion, version_, null) == 1 &&
            SSL_CTX_ctrl(context, setMaxVersion, version_, null) == 1 &&
            SSL_CTX_ctrl(context, setGroups, 0, cast(void*) "X25519".ptr) == 1 &&
            SSL_CTX_set_ciphersuites(context, "TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256") == 1 &&
            SSL_CTX_set_max_early_data(context, 0) == 1 &&
            SSL_CTX_set_num_tickets(context, 0) == 1, "cannot configure TLS");
        if (trust is null)
            SSL_CTX_set_alpn_select_cb(context, &selectAlpn, cast(void*) this);
    }

    ~this() { dispose(); }

    private void dispose()
    {
        SSL_CTX_free(context);
        context = null;
    }

    static TlsContext client(const TlsTrust trust, string name)
    {
        enforce(trust !is null, "TLS requires an explicit trust policy");
        auto result = new TlsContext(name, trust);
        scope (failure) result.dispose();
        SSL_CTX_set_verify(result.context, verifyPeer, null);
        version (DevelopmentTrust)
        {
            if (trust.pinned)
            {
                SSL_CTX_set_cert_verify_callback(result.context, &verifyPin, cast(void*) trust);
                return result;
            }
        }
        foreach (pem; trust.certificates)
        {
            string remaining = pem;
            enforce(remaining.strip.length != 0, "empty TLS trust root");
            while (remaining.strip.length)
            {
                auto cert = readCertificate(remaining);
                scope (exit) X509_free(cert);
                require(X509_STORE_add_cert(SSL_CTX_get_cert_store(result.context), cert) == 1,
                    "cannot load TLS trust root");
            }
        }
        return result;
    }

    static TlsContext server(TlsIdentity identity, string name)
    {
        auto result = new TlsContext(name);
        scope (failure) result.dispose();
        result.loadIdentity(identity);
        return result;
    }

    private void loadIdentity(TlsIdentity identity)
    {
        auto key = readKey(identity.keyPem);
        scope (exit) EVP_PKEY_free(key);
        string remaining = identity.certificatePem;
        auto leaf = readCertificate(remaining);
        scope (exit) X509_free(leaf);
        require(SSL_CTX_use_certificate(context, leaf) == 1 && SSL_CTX_use_PrivateKey(context, key) == 1 &&
            SSL_CTX_check_private_key(context) == 1, "invalid TLS server identity");
        while (remaining.strip.length)
        {
            auto intermediate = readCertificate(remaining);
            // OpenSSL owns the intermediate only on success.
            if (SSL_CTX_ctrl(context, addChainCertificate, 0, intermediate) != 1)
            {
                X509_free(intermediate);
                require(false, "cannot load TLS intermediate certificate");
            }
        }
    }
}

package enum tlsPlaintextLimit = 16_384;
package enum tlsCiphertextLimit = tlsPlaintextLimit + 256 + 5;

package enum TlsProgress { done, wantRead, wantWrite, closed }

package final class TlsSession
{
    private TlsContext context;
    private SSL* ssl;
    private BIO* wire;
    LinkFault fault;

    this(TlsContext context)
    {
        this.context = context;
        ssl = SSL_new(context.context);
        enforce(ssl !is null, "cannot create TLS session");
        scope (failure) close();
        BIO* tls;
        require(BIO_new_bio_pair(&tls, 32_768, &wire, 32_768) == 1, "cannot create TLS buffers");
        SSL_set_bio(ssl, tls, tls);

        if (context.trust is null)
        {
            SSL_set_accept_state(ssl);
            return;
        }

        SSL_set_connect_state(ssl);
        require(SSL_set_alpn_protos(ssl, context.alpn.ptr, cast(uint) context.alpn.length) == 0,
            "cannot set TLS ALPN");

        const host = context.trust.host;
        if (host.length)
        {
            const name = host.toStringz;
            if (isIpAddress(host))
                require(X509_VERIFY_PARAM_set1_ip_asc(SSL_get0_param(ssl), name) == 1, "invalid TLS IP address");
            else
                require(SSL_set1_host(ssl, name) == 1 &&
                    SSL_ctrl(ssl, setServerName, 0, cast(void*) name) == 1, "invalid TLS host name");
        }
    }

    ~this() { close(); }

    void close()
    {
        SSL_free(ssl);
        BIO_free(wire);
        ssl = null;
        wire = null;
    }

    /// Queue close_notify without waiting for the peer's reply.
    void notifyClose()
    {
        ERR_clear_error();
        SSL_shutdown(ssl);
    }

    TlsProgress handshake()
    {
        ERR_clear_error();
        const result = SSL_do_handshake(ssl);
        if (result != 1)
            return progress(result);
        const(ubyte)* selected;
        uint length;
        SSL_get0_alpn_selected(ssl, &selected, &length);
        const same = length == context.alpn.length - 1 && selected[0 .. length] == context.alpn[1 .. $];
        return same ? TlsProgress.done : TlsProgress.closed;
    }

    TlsProgress read(scope ubyte[] bytes, out size_t length)
    {
        ERR_clear_error();
        return progress(SSL_read_ex(ssl, bytes.ptr, bytes.length, &length));
    }

    TlsProgress write(scope const(ubyte)[] bytes, out size_t length)
    {
        ERR_clear_error();
        return progress(SSL_write_ex(ssl, bytes.ptr, bytes.length, &length));
    }

    bool updateKey()
    {
        ERR_clear_error();
        return SSL_key_update(ssl, 1) == 1;    // SSL_KEY_UPDATE_REQUESTED
    }

    size_t inputSpace() { return BIO_ctrl_get_write_guarantee(wire); }
    bool feed(scope const(ubyte)[] bytes)
    {
        return BIO_write(wire, bytes.ptr, cast(int) bytes.length) == bytes.length;
    }

    size_t drain(scope ubyte[] bytes)
    {
        const size = BIO_read(wire, bytes.ptr, cast(int) bytes.length);
        return size > 0 ? cast(size_t) size : 0;
    }

    private TlsProgress progress(int result)
    {
        const error = SSL_get_error(ssl, result);   // Before any other OpenSSL call.
        if (result == 1)
            return TlsProgress.done;
        if (error == wantRead || error == wantWrite)
            return error == wantRead ? TlsProgress.wantRead : TlsProgress.wantWrite;
        fault = SSL_get_verify_result(ssl) != 0 ? LinkFault.otherServer
            : (ERR_peek_last_error() & 0x7F_FFFF) == noSuchVersion ? LinkFault.otherVersion : LinkFault.none;
        return TlsProgress.closed;
    }
}

private extern (C) int selectAlpn(SSL*, const(ubyte)** selected, ubyte* length, const(ubyte)* bytes,
    uint size, void* context) nothrow @nogc
{
    const expected = (cast(TlsContext) context).alpn[1 .. $];
    size_t i;
    while (i < size)
    {
        const count = bytes[i++];
        if (count == 0 || count > size - i)
            break;
        if (bytes[i .. i + count] == expected)
        {
            *selected = bytes + i;
            *length = count;
            return 0;      // SSL_TLSEXT_ERR_OK
        }
        i += count;
    }
    return 2;              // SSL_TLSEXT_ERR_ALERT_FATAL
}

version (DevelopmentTrust)
{
    private extern (C) int verifyPin(X509_STORE_CTX* store, void* data) nothrow @nogc
    {
        const cert = X509_STORE_CTX_get0_cert(store);
        ubyte[32] fingerprint;
        if (cert !is null && validDates(cert) && digest(cert, fingerprint) &&
            fingerprint == (cast(const TlsTrust) data).fingerprint)
            return 1;
        X509_STORE_CTX_set_error(store, 50);    // X509_V_ERR_APPLICATION_VERIFICATION
        return 0;
    }

    /// The caller chooses the folder. Reading --trust or a local fingerprint belongs to apps.
    TlsIdentity developmentIdentity(string folder)
    {
        import engine.platform.securefiles : PrivateDirectoryLock, readPrivateText, writePrivateText;
        import std.path : buildPath;

        auto lock = new PrivateDirectoryLock(folder);
        scope (exit) lock.release();
        const keyPath = buildPath(folder, "key.pem");
        const certPath = buildPath(folder, "certificate.pem");
        const pinPath = buildPath(folder, "fingerprint.txt");
        auto identity = TlsIdentity(readPrivateText(certPath), readPrivateText(keyPath));
        if (!reusable(identity))
        {
            identity = createIdentity("localhost", -60, 180 * day, false);     // ours. The user, 25 December 2026
            writePrivateText(keyPath, identity.keyPem);
            writePrivateText(certPath, identity.certificatePem);
        }
        const pin = certificateFingerprint(identity.certificatePem) ~ "\n";
        if (readPrivateText(pinPath) != pin)
            writePrivateText(pinPath, pin);
        return identity;
    }

    string certificateFingerprint(string certificatePem)
    {
        auto cert = readCertificate(certificatePem);
        scope (exit) X509_free(cert);
        ubyte[32] bytes;
        require(digest(cert, bytes), "cannot make TLS certificate fingerprint");
        enum hex = "0123456789abcdef";
        char[64] text;
        foreach (i, b; bytes)
        {
            text[i * 2] = hex[b >> 4];
            text[i * 2 + 1] = hex[b & 0xF];
        }
        return text[].idup;
    }

    private bool reusable(TlsIdentity identity)
    {
        if (!identity.certificatePem.length || !identity.keyPem.length)
            return false;
        try
        {
            auto cert = readCertificate(identity.certificatePem);
            scope (exit) X509_free(cert);
            auto key = readKey(identity.keyPem);
            scope (exit) EVP_PKEY_free(key);
            return validDates(cert) && daysLeft(cert) >= 1 && X509_check_private_key(cert, key) == 1;
        }
        catch (Exception)
            return false;
    }

    /// Whole ones. 0 also when it cannot be read.
    private int daysLeft(const X509* cert)
    {
        int days, seconds;
        return ASN1_TIME_diff(&days, &seconds, null, X509_get0_notAfter(cert)) == 1 ? days : 0;
    }
    version (unittest) package int daysLeft(string pem) { return daysLeft(readCertificate(pem)); }

    private bool digest(const X509* cert, ref ubyte[32] bytes) nothrow @nogc
    {
        uint count;
        return X509_digest(cert, EVP_sha256(), bytes.ptr, &count) == 1 && count == bytes.length;
    }

    private bool validDates(const X509* cert) nothrow @nogc
    {
        return X509_cmp_current_time(X509_get0_notBefore(cert)) == -1 &&
            X509_cmp_current_time(X509_get0_notAfter(cert)) == 1;
    }
}

private X509* readCertificate(ref string pem)
{
    enum begin = "-----BEGIN CERTIFICATE-----", end = "-----END CERTIFICATE-----";
    pem = pem.strip;
    const index = pem.indexOf(end);
    enforce(pem.length >= begin.length && pem[0 .. begin.length] == begin && index >= 0,
        "invalid TLS certificate PEM");
    const length = index + end.length;
    enforce(length < int.max, "TLS certificate is too large");
    auto bio = BIO_new_mem_buf(pem.ptr, cast(int) length);
    require(bio !is null, "cannot open certificate PEM");
    scope (exit) BIO_free(bio);
    auto certificate = PEM_read_bio_X509(bio, null, &noPassword, null);
    require(certificate !is null, "cannot read TLS certificate");
    pem = pem[length .. $];
    return certificate;
}

private EVP_PKEY* readKey(string pem)
{
    enforce(pem.length > 0 && pem.length <= int.max, "invalid TLS private key PEM");
    auto bio = BIO_new_mem_buf(pem.ptr, cast(int) pem.length);
    require(bio !is null, "cannot open private key PEM");
    scope (exit) BIO_free(bio);
    auto key = PEM_read_bio_PrivateKey(bio, null, &noPassword, null);
    require(key !is null, "cannot read TLS private key");
    return key;
}

private extern (C) int noPassword(char*, int, int, void*) nothrow @nogc { return 0; }

private void require(bool okay, string message)
{
    if (!okay)
    {
        ERR_clear_error();
        throw new Exception(message);
    }
}

private enum int tls13 = 0x0304, tls12 = 0x0303;
private enum int addChainCertificate = 14, setServerName = 55, setGroups = 92, setMinVersion = 123, setMaxVersion = 124;
private enum int verifyPeer = 1, wantRead = 2, wantWrite = 3, noSuchVersion = 1120;     // SSL_R_TLSV1_ALERT_NO_APPLICATION_PROTOCOL

private extern (C) @nogc nothrow
{
    struct SSL_METHOD; struct SSL_CTX; struct SSL;
    struct BIO; struct BIO_METHOD;
    struct EVP_PKEY; struct EVP_MD; struct EVP_CIPHER;
    struct X509; struct X509_STORE; struct X509_STORE_CTX;
    struct X509_NAME; struct X509_EXTENSION; struct X509V3_CTX;
    struct X509_VERIFY_PARAM;
    struct ASN1_TIME;
    struct ASN1_INTEGER;
    struct OSSL_LIB_CTX;

    alias PasswordCallback = extern(C) int function(char*, int, int, void*) nothrow @nogc;
    alias VerifyCallback = extern(C) int function(int, X509_STORE_CTX*) nothrow @nogc;
    alias CertCallback = extern(C) int function(X509_STORE_CTX*, void*) nothrow @nogc;
    alias AlpnCallback = extern(C) int function(SSL*, const(ubyte)**, ubyte*, const(ubyte)*, uint, void*) nothrow @nogc;

    const(SSL_METHOD)* TLS_method();
    SSL_CTX* SSL_CTX_new(const SSL_METHOD*);
    void SSL_CTX_free(SSL_CTX*);
    c_long SSL_CTX_ctrl(SSL_CTX*, int, c_long, void*);
    int SSL_CTX_set_ciphersuites(SSL_CTX*, const char*);
    int SSL_CTX_set_max_early_data(SSL_CTX*, uint);
    int SSL_CTX_set_num_tickets(SSL_CTX*, size_t);
    void SSL_CTX_set_verify(SSL_CTX*, int, VerifyCallback);
    void SSL_CTX_set_cert_verify_callback(SSL_CTX*, CertCallback, void*);
    void SSL_CTX_set_alpn_select_cb(SSL_CTX*, AlpnCallback, void*);
    int SSL_CTX_use_certificate(SSL_CTX*, X509*);
    int SSL_CTX_use_PrivateKey(SSL_CTX*, EVP_PKEY*);
    int SSL_CTX_check_private_key(const SSL_CTX*);
    X509_STORE* SSL_CTX_get_cert_store(const SSL_CTX*);
    SSL* SSL_new(SSL_CTX*);
    void SSL_free(SSL*);
    void SSL_set_bio(SSL*, BIO*, BIO*);
    void SSL_set_accept_state(SSL*);
    void SSL_set_connect_state(SSL*);
    int SSL_set1_host(SSL*, const char*);
    X509_VERIFY_PARAM* SSL_get0_param(SSL*);
    c_long SSL_ctrl(SSL*, int, c_long, void*);
    int SSL_set_alpn_protos(SSL*, const ubyte*, uint);
    void SSL_get0_alpn_selected(const SSL*, const(ubyte)**, uint*);
    int SSL_do_handshake(SSL*);
    int SSL_shutdown(SSL*);
    int SSL_get_error(const SSL*, int);
    int SSL_read_ex(SSL*, void*, size_t, size_t*);
    int SSL_write_ex(SSL*, const void*, size_t, size_t*);
    int SSL_key_update(SSL*, int);

    int BIO_new_bio_pair(BIO**, size_t, BIO**, size_t);
    int BIO_free(BIO*);
    int BIO_read(BIO*, void*, int);
    int BIO_write(BIO*, const void*, int);
    BIO* BIO_new_mem_buf(const void*, int);
    size_t BIO_ctrl_get_write_guarantee(BIO*);
    size_t BIO_ctrl_pending(BIO*);
    BIO* BIO_new(const BIO_METHOD*);
    const(BIO_METHOD)* BIO_s_mem();

    X509* PEM_read_bio_X509(BIO*, X509**, PasswordCallback, void*);
    EVP_PKEY* PEM_read_bio_PrivateKey(BIO*, EVP_PKEY**, PasswordCallback, void*);
    int PEM_write_bio_X509(BIO*, const X509*);
    int PEM_write_bio_PrivateKey(BIO*, const EVP_PKEY*, const EVP_CIPHER*, const ubyte*, int, PasswordCallback, void*);
    void EVP_PKEY_free(EVP_PKEY*);
    EVP_PKEY* EVP_PKEY_Q_keygen(OSSL_LIB_CTX*, const char*, const char*, ...);
    const(EVP_MD)* EVP_sha256();
    int RAND_bytes(ubyte*, int);
    X509* X509_new();
    void X509_free(X509*);
    int X509_STORE_add_cert(X509_STORE*, X509*);
    X509* X509_STORE_CTX_get0_cert(const X509_STORE_CTX*);
    void X509_STORE_CTX_set_error(X509_STORE_CTX*, int);
    int X509_VERIFY_PARAM_set1_ip_asc(X509_VERIFY_PARAM*, const char*);
    int X509_digest(const X509*, const EVP_MD*, ubyte*, uint*);
    int X509_check_private_key(const X509*, const EVP_PKEY*);
    int X509_cmp_current_time(const ASN1_TIME*);
    const(ASN1_TIME)* X509_get0_notBefore(const X509*);
    const(ASN1_TIME)* X509_get0_notAfter(const X509*);
    ASN1_TIME* X509_getm_notBefore(const X509*);
    ASN1_TIME* X509_getm_notAfter(const X509*);
    ASN1_TIME* X509_gmtime_adj(ASN1_TIME*, c_long);
    int ASN1_TIME_diff(int*, int*, const ASN1_TIME*, const ASN1_TIME*);
    int ASN1_INTEGER_set_uint64(ASN1_INTEGER*, ulong);
    ASN1_INTEGER* X509_get_serialNumber(X509*);
    int X509_set_version(X509*, c_long);
    int X509_set_pubkey(X509*, EVP_PKEY*);
    X509_NAME* X509_get_subject_name(const X509*);
    int X509_NAME_add_entry_by_txt(X509_NAME*, const char*, int, const ubyte*, int, int, int);
    int X509_set_issuer_name(X509*, const X509_NAME*);
    X509_EXTENSION* X509V3_EXT_conf_nid(void*, X509V3_CTX*, int, const char*);
    int X509_add_ext(X509*, X509_EXTENSION*, int);
    void X509_EXTENSION_free(X509_EXTENSION*);
    int X509_sign(X509*, EVP_PKEY*, const EVP_MD*);
    void ERR_clear_error();
    ulong ERR_peek_last_error();
    c_long SSL_get_verify_result(const SSL*);
}

version (DevelopmentTrust)
    version = MakeCertificates;
else version (unittest)
    version = MakeCertificates;

version (MakeCertificates)
{
    private enum day = 86_400;

    private TlsIdentity createIdentity(string host, c_long from, c_long until, bool ca,
        TlsIdentity issuer = TlsIdentity.init, bool serverUsage = true)
    {
        auto key = EVP_PKEY_Q_keygen(null, null, "EC", "prime256v1".ptr);
        require(key !is null, "cannot make TLS private key");
        scope (exit) EVP_PKEY_free(key);
        auto cert = X509_new();
        require(cert !is null, "cannot make TLS certificate");
        scope (exit) X509_free(cert);
        ulong serial;
        require(RAND_bytes(cast(ubyte*) &serial, serial.sizeof) == 1 &&
            ASN1_INTEGER_set_uint64(X509_get_serialNumber(cert), serial ? serial : 1) == 1 &&
            X509_set_version(cert, 2) == 1 &&
            X509_gmtime_adj(X509_getm_notBefore(cert), from) !is null &&
            X509_gmtime_adj(X509_getm_notAfter(cert), until) !is null &&
            X509_set_pubkey(cert, key) == 1, "cannot set TLS certificate fields");

        auto subject = X509_get_subject_name(cert);
        require(X509_NAME_add_entry_by_txt(subject, "CN", 0x1000, cast(const(ubyte)*) host.ptr,
            cast(int) host.length, -1, 0) == 1, "cannot set TLS certificate subject");

        EVP_PKEY* issuerKey;
        X509* issuerCert;
        scope (exit)
        {
            EVP_PKEY_free(issuerKey);
            X509_free(issuerCert);
        }
        if (issuer.keyPem.length)
        {
            issuerKey = readKey(issuer.keyPem);
            issuerCert = readCertificate(issuer.certificatePem);
        }

        require(X509_set_issuer_name(cert, issuerCert is null ? subject : X509_get_subject_name(issuerCert)) == 1,
            "cannot set TLS certificate issuer");
        extension(cert, 87, ca ? "critical,CA:TRUE" : "critical,CA:FALSE");      // basic constraints
        extension(cert, 83, ca ? "critical,keyCertSign,cRLSign" : "critical,digitalSignature");
        if (!ca)
        {
            extension(cert, 126, serverUsage ? "serverAuth" : "clientAuth");
            extension(cert, 85, "DNS:localhost,IP:127.0.0.1,IP:::1");
        }
        require(X509_sign(cert, issuerKey is null ? key : issuerKey, EVP_sha256()) > 0, "cannot sign TLS certificate");

        auto certificatePem = BIO_new(BIO_s_mem());
        auto keyPem = BIO_new(BIO_s_mem());
        scope (exit)
        {
            BIO_free(certificatePem);
            BIO_free(keyPem);
        }
        require(certificatePem !is null && keyPem !is null &&
            PEM_write_bio_X509(certificatePem, cert) == 1 &&
            PEM_write_bio_PrivateKey(keyPem, key, null, null, 0, null, null) == 1, "cannot write TLS identity");
        return TlsIdentity(pemText(certificatePem), pemText(keyPem));
    }

    private void extension(X509* cert, int kind, const char* value)
    {
        auto field = X509V3_EXT_conf_nid(null, null, kind, value);
        require(field !is null, "cannot make TLS certificate extension");
        scope (exit) X509_EXTENSION_free(field);
        require(X509_add_ext(cert, field, -1) == 1, "cannot set TLS certificate extension");
    }

    private string pemText(BIO* bio)
    {
        auto bytes = new char[BIO_ctrl_pending(bio)];
        require(BIO_read(bio, bytes.ptr, cast(int) bytes.length) == bytes.length, "cannot read generated PEM");
        return bytes.idup;
    }
}

version (unittest)
{
    package TlsIdentity testRoot() { return createIdentity("Test root", -day, 30 * day, true); }

    package TlsIdentity testIdentity(TlsIdentity issuer = TlsIdentity.init, bool expired = false, bool serverUsage = true)
    {
        return createIdentity("localhost", -2 * day, expired ? -day : 30 * day, false, issuer, serverUsage);
    }

    package TlsContext oldTlsServer(TlsIdentity identity, string alpn)
    {
        auto context = new TlsContext(alpn, null, tls12);
        context.loadIdentity(identity);
        return context;
    }
}
