/// Owner-only files and atomic replacement for local credentials.
module engine.platform.securefiles;

version (linux)
    public import engine.platform.linux.securefiles : PrivateDirectoryLock, readPrivateText, TemporaryDirectory, writePrivateText;
