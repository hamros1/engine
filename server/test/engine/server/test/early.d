/// The line of somebody who always enters as the same class: it says so right behind Hello, and keeps the answer to itself. So what a simulated line
/// above it does to all later packets depends on none of this.
module engine.server.test.early;

import engine.core.bytes : ByteWriter;
import engine.game.defs : ClassId;
import engine.net : Connection, LinkState, LinkStatistics, NetChannel = Channel, Packet;
import engine.protocol : encode, messageInfoFor, Opcode, PlayCharacter;

final class Early : Connection
{
    private Connection line;
    private const ClassId class_;

    this(Connection line, ClassId class_)
    {
        this.line = line;
        this.class_ = class_;
    }

    override void send(NetChannel channel, ushort op, scope const(ubyte)[] body_)
    {
        line.send(channel, op, body_);
        if (op != Opcode.hello)
            return;
        ByteWriter writer;
        const message = PlayCharacter(1, class_.value);
        encode(writer, message);
        enum info = messageInfoFor!PlayCharacter;
        line.send(cast(NetChannel) info.channel, info.op, writer.bytes);
    }

    override bool receive(out Packet packet)
    {
        while (line.receive(packet))
            if (packet.op != Opcode.characters)
                return true;
        return false;
    }

    override void flush() { line.flush(); }
    override LinkState state() const { return line.state; }
    override LinkStatistics statistics() const { return line.statistics; }
    override void close() { line.close(); }
}
