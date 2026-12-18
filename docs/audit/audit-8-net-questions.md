# Transport questions before implementing `net`

1. **Who raises the 512-byte frame limit, and when?** Architecture §3.2 counts the opcode
   and body toward the limit until the server accepts the client. Audit 8 §7 says "before
   `Welcome`." The exact `Connection` interface has no operation for that transition, and
   the transport has no knowledge of `Welcome`. Should the caller raise its local send and
   receive limits through a separate transport control after accepting or receiving
   `Welcome`, including for the in-memory pair? In particular, if `Welcome` and the first
   larger frame arrive together, should the transport leave the second frame unparsed
   until the caller has handled `Welcome`? [Architecture §3.2](../../ARCHITECTURE.md#32-packets),
   [Audit 8 §7](audit-8-connection.md#7-our-documents-contradictions-and-gaps).
2. **Where does a development client obtain a trusted local fingerprint?** The server
   prints the fingerprint and keeps its certificate and key in its state directory. The
   audit requires automatic discovery on the same machine but does not name a discovery
   source, how its provenance is checked, or how separate server and client users access
   it. What source is authorized? Should an explicit pin authorize only the matching
   development certificate, with identity and validity checks still required? Which
   host names or IP addresses should the generated certificate cover? With the client
   and studio out of scope, should `net` provide the development-only option parser for
   callers to wire in later?
   [Audit 8 §6.3](audit-8-connection.md#63-details).
3. **What ALPN identifier does the listener require?** The audit requires negotiation but
   gives no identifier. Should `net` take a required opaque ALPN value and the project
   trust roots from its caller, or is there a fixed identifier and a source for the
   primary and spare roots on this branch? [Audit 8 §6.3](audit-8-connection.md#63-details).
4. **What should the counters measure?** Should byte counters count bodies, frames
   including their four-byte headers, or encrypted transport bytes? Should the real connection
   expose TCP round-trip time and the simulator expose its injected delay, or is a
   different measurement intended for all `Connection` implementations?
   [Audit 8 §8](audit-8-connection.md#8-port-plan).

Audit 8 §4.5 was read from the staged changes in the original `main` checkout. It is
absent from the committed `main` revision used as the base of `net`.
