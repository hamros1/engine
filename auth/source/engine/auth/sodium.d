/// The few functions of libsodium 1.0.18 that we call, and what we make of them.
module engine.auth.sodium;

import std.string : fromStringz, toStringz;

private extern (C) nothrow @nogc @system
{
    int sodium_init();
    void randombytes_buf(void* buffer, size_t size);
    uint randombytes_uniform(uint upper);
    int sodium_memcmp(const void* one, const void* other, size_t length);
    int crypto_generichash(ubyte* output, size_t outputLength, const ubyte* input, ulong inputLength, const ubyte* key, size_t keyLength);
    int crypto_pwhash_str_alg(char* output, const char* password, ulong length, ulong passes, size_t memory, int algorithm);
    int crypto_pwhash_str_verify(const char* hash, const char* password, ulong length);
    int crypto_pwhash_str_needs_rehash(const char* hash, ulong passes, size_t memory);
    int crypto_sign_seed_keypair(ubyte* publicKey, ubyte* secretKey, const ubyte* seed);
    int crypto_sign_detached(ubyte* signature, ulong* length, const ubyte* message, ulong messageLength, const ubyte* secretKey);
    int crypto_sign_verify_detached(const ubyte* signature, const ubyte* message, ulong messageLength, const ubyte* publicKey);
}

private enum argon2id = 2, hashBytes = 128;

shared static this()
{
    if (sodium_init() < 0)
        throw new Exception("libsodium does not start");
}

package:

ubyte[size] random(size_t size)() @trusted
{
    ubyte[size] bytes;
    randombytes_buf(bytes.ptr, size);
    return bytes;
}

/// Eight digits, each as likely as the others.
string randomCode() @trusted
{
    import std.format : format;

    return format!"%08d"(randombytes_uniform(100_000_000));
}

/// BLAKE2b in hexadecimal letters. With a key nobody can try values without having it.
string digest(scope const(ubyte)[] value, scope const(ubyte)[] key = null) @trusted
{
    import std.digest : LetterCase, toHexString;

    ubyte[32] output;
    crypto_generichash(output.ptr, output.length, value.ptr, value.length, key.ptr, key.length);
    return output.toHexString!(LetterCase.lower).idup;
}

/// In the same time wherever they differ.
bool isSame(scope const(char)[] one, scope const(char)[] other) @trusted
{
    return one.length == other.length && sodium_memcmp(one.ptr, other.ptr, one.length) == 0;
}

/// What a password costs to try: passes, and bytes of memory.
struct Cost
{
    ulong passes;
    size_t memory;
}

string hashPassword(string password, const Cost cost) @trusted
{
    char[hashBytes] output;
    if (crypto_pwhash_str_alg(output.ptr, password.ptr, password.length, cost.passes, cost.memory, argon2id) != 0)
        throw new Exception("not enough memory for a password");
    return output.ptr.fromStringz.idup;
}

bool isPassword(string hash, string password) @trusted
{
    return crypto_pwhash_str_verify(hash.toStringz, password.ptr, password.length) == 0;
}

bool isOutdated(string hash, const Cost cost) @trusted
{
    return crypto_pwhash_str_needs_rehash(hash.toStringz, cost.passes, cost.memory) != 0;
}

struct KeyPair
{
    ubyte[32] open;
    private ubyte[64] secret;

    this(const ubyte[32] seed) @trusted
    {
        crypto_sign_seed_keypair(open.ptr, secret.ptr, seed.ptr);
    }

    ubyte[64] sign(scope const(ubyte)[] message) const @trusted
    {
        ubyte[64] signature;
        crypto_sign_detached(signature.ptr, null, message.ptr, message.length, secret.ptr);
        return signature;
    }
}

bool isSignedBy(const ubyte[32] open, const ubyte[64] signature, scope const(ubyte)[] message) @trusted
{
    return crypto_sign_verify_detached(signature.ptr, message.ptr, message.length, open.ptr) == 0;
}

unittest // RFC 8032, section 7.1, the second test, and Argon2id from the reference program (phc-winner-argon2, 1.3): 2 passes, 64 MiB, one lane
{
    import std.conv : hexString;

    const ubyte[32] seed = cast(const(ubyte)[]) hexString!"4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb";
    const pair = KeyPair(seed);
    assert(pair.open == cast(const(ubyte)[]) hexString!"3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c");
    const signature = pair.sign([0x72]);
    assert(signature == cast(const(ubyte)[]) hexString!("92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da"
        ~ "085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"));
    assert(isSignedBy(pair.open, signature, [0x72]) && !isSignedBy(pair.open, signature, [0x73]));
    enum known = "$argon2id$v=19$m=65536,t=2,p=1$c29tZXNhbHQ$CTFhFdXPJO1aFaMaO6Mm5c8y7cJHAph8ArZWb2GRPPc";
    assert(isPassword(known, "password") && !isPassword(known, "Password"));
    const cost = Cost(2, 65_536 * 1024);
    assert(!isOutdated(known, cost) && isOutdated(known, Cost(3, 65_536 * 1024)));
    const one = hashPassword("correct horse battery", Cost(1, 8192)), other = hashPassword("correct horse battery", Cost(1, 8192));
    assert(one != other && isPassword(one, "correct horse battery"));       // a salt of its own
}
