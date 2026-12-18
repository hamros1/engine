/// Instantiate once per receiver with its annotated handlers.
module engine.protocol.dispatch;

import engine.core.bytes : WireException;
import engine.protocol.catalog : checkIncoming, messageInfoFor, protocolHash;
import engine.protocol.codec : decode, helloProtocol;
import engine.protocol.messages : Messages;
import engine.protocol.schema : Direction, Opcode, State;
import std.meta : Filter, staticIndexOf, staticMap;
import std.traits : getUDAs, hasUDA, Parameters, ReturnType, Unqual;

struct Handles { State states; }
enum DispatchResult { handled, wrongProtocol }

struct Dispatcher(Direction direction, Handlers)
{
    static assert(direction == Direction.toServer || direction == Direction.toClient,
        "dispatch needs one receiver");

    private alias Methods = HandlerMethods!Handlers;

    static foreach (fn; Methods)
        static assert(validHandler!(direction, fn));

    private template HandlerFor(T)
    {
        enum accepts(alias fn) = is(Unqual!(Parameters!fn[0]) == T);
        alias Matches = Filter!(accepts, Methods);
        static assert(Matches.length == 1, T.stringof ~ " must have exactly one handler");
        alias HandlerFor = Matches[0];
    }

    static foreach (T; Messages)
        static if (messageInfoFor!T.direction & direction)
            static assert(is(typeof(HandlerFor!T)), T.stringof ~ " must have exactly one handler");

    /// A Hello with a different hash returns wrongProtocol so the server can send the frozen Refused.
    static DispatchResult dispatch(ref Handlers handlers, State state, ushort op, const(ubyte)[] body_)
    {
        checkIncoming(direction, state, op, body_.length);
        static if (direction == Direction.toServer)
            if (op == Opcode.hello && helloProtocol(body_) != protocolHash)
                return DispatchResult.wrongProtocol;

        switch (op)
        {
            static foreach (T; Messages)
            {
                static if (messageInfoFor!T.direction & direction)
                {
                    case messageInfoFor!T.op:
                        const message = decode!T(body_);
                        __traits(child, handlers, HandlerFor!T)(message);
                        return DispatchResult.handled;
                }
            }
            default:
                throw new WireException("opcode has no handler on this receiver");
        }
    }
}

private bool validHandler(Direction direction, alias fn)()
{
    static assert(Parameters!fn.length == 1 && is(ReturnType!fn == void),
        "a handler takes one message and returns void");
    alias Message = Unqual!(Parameters!fn[0]);
    static assert(staticIndexOf!(Message, Messages) >= 0, "handler parameter is not a gate message");
    static assert(messageInfoFor!Message.direction & direction, Message.stringof ~ " is for the other receiver");
    static assert(getUDAs!(fn, Handles).length == 1 &&
        getUDAs!(fn, Handles)[0].states == messageInfoFor!Message.states,
        Message.stringof ~ " handler states must match the message");
    return true;
}

private template HandlerMethods(H)
{
    alias Overloads(string name) = __traits(getOverloads, H, name);
    enum marked(alias fn) = hasUDA!(fn, Handles);
    alias HandlerMethods = Filter!(marked, staticMap!(Overloads, __traits(allMembers, H)));
}
