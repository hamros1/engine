# First-slice protocol questions

1. Which opcodes are assigned to the remaining slice messages? Architecture freezes `Hello = 1`
   and `Refused = 2` and illustrates `CastSpell = 3` and `SpawnUnit = 4`. Are the illustrative
   assignments binding? The audit gives directions and channels, including bidirectional `Goodbye`,
   with no opcode column. [Architecture §3.2](../ARCHITECTURE.md#32-packets),
   [Audit 8 §4.2](../docs/audit/audit-8-connection.md#42-the-slice-23).
2. What is the exact body encoding for variable-length fields? `Hello`'s size implies a four-byte
   ticket count, while the 37-byte `MoveInput` with six inputs implies a one-byte count. Are those
   size estimates or count-width requirements? Is `SpawnUnit.name` capped at 24 UTF-8 bytes
   or 24 characters? Which wire types should the fields with omitted types use, such
   as `SpawnUnit.facing`, `power kind`, `speed` and the fields of each aura? Which values are valid
   for reason and result fields, including the frozen `Refused` reason for a protocol mismatch?
   Does Audit 8's `ushort` unit ID apply throughout the slice? The architecture examples use `uint`
   for `CastSpell.target` and `SpawnUnit.unit`, and the `CastSpell` example omits the audit's `tick`.
3. What maximum count should `Snapshot.movers` declare? Architecture requires a bound, and the
   listed snapshot fields already occupy 34 body bytes before the mover count. With the audit's
   four-byte frame overhead that exceeds its listed 37-byte empty snapshot. Should per-message
   byte ceilings be derived from the exact layouts and counts, with the audit's Bytes column
   treated as estimates? For example, 64 `SpawnUnit` auras with the field widths shown on
   `AuraChanged` would occupy 1,024 bytes by themselves, above the listed 600 bytes.
4. Which events need a tick field, and which commands need a request number and a corresponding
   answer? Architecture §3.2 and Audit 8 §4.1 give both rules. The §4.2 rows for `SpawnUnit`,
   `RemoveUnit` and `MatchState` omit a tick. `StopCasting` carries a request number, but its
   matching answer is unspecified. `SetAttack`, `CancelAura` and `SetTarget` use the reliable
   channel without request numbers. Are any of those commands intended to be exempt?
5. What is the allowed receive state and maximum rate for each opcode? The server design names the
   `new`, `logged in` and `in an area` states. Audit 8 §4.2 describes when messages are
   sent, but leaves questions such as whether `Ping`/`Pong` and `Goodbye` are legal before
   acceptance, whether `EnterArea` may arrive while already in an area during a handover, and
   the hard receive-rate ceilings for actions listed as `Key press` or `On change`.
   [Server §2](../SERVER.md#2-design).
