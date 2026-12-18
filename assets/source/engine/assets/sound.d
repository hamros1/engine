/// A sound as it is kept in memory.
module engine.assets.sound;

struct SoundData
{
    uint rate;                      /// frames in a second
    uint channels;                  /// 1, or 2 with left before right
    immutable(short)[] samples;

    size_t frames() const pure nothrow @nogc @safe
    {
        return channels ? samples.length / channels : 0;
    }
}
