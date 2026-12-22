/// The client's patience with a silent server.
module engine.client.statetest;

import engine.client.state : ClientState;
import engine.protocol;

unittest // quiet after 3 s of steps and lost after 10. A message ends it, and a leap in the step numbers is a pause of our own
{
    import engine.core.bytes : ByteWriter;

    ClientState client;
    ulong step;
    void wait(uint steps)
    {
        foreach (_; 0 .. steps)
            client.beginStep(++step);
    }
    step = 5000;
    wait(180);
    assert(!client.isQuiet);
    wait(1);
    assert(client.isQuiet && !client.isLost);
    ByteWriter writer;
    const welcome = Welcome(1, 0, 60, 20);
    encode(writer, welcome);
    client.read(Opcode.welcome, writer.bytes);
    assert(!client.isQuiet);
    wait(600);
    assert(!client.isLost);
    wait(1);
    assert(client.isLost);
}
