[Technical review at d5a833d](README.md#coverage) · [Current roadmap](../../ROADMAP.md) · Historical proposals, 21 December 2026

<a id="references"></a>

# External reading and design implications

The following are source-specific takeaways. New product rules and release choices remain proposals.

- [Blizzard · Serialization and routing](https://www.gdcvault.com/play/1017733/Network-Serialization-and-Routing-in) — Historical precedent for separating routing from world work. Project transport limits come from our schema.

- [Epic · Networked movement](https://dev.epicgames.com/documentation/en-us/unreal-engine/understanding-networked-movement-in-the-character-movement-component-for-unreal-engine) — Saved moves and correction replay are a useful check on what must survive movement prediction. We own the numbered-input protocol.

- [Epic · Gameplay abilities](https://dev.epicgames.com/documentation/en-us/unreal-engine/using-gameplay-abilities-in-unreal-engine) — Use the distinction between local prediction and authority to review costs and cancellations. The project keeps its own typed spell path.

- [Fiedler · Snapshot interpolation](https://gafferongames.com/post/snapshot_interpolation/) — Delayed remote rendering has a timing cost. Diagnose an apparent contact against the render timeline.

- [IETF · TLS 1.3](https://www.rfc-editor.org/rfc/rfc8446.html) — Use the maintained transport stack. Gate admission and one-use tickets remain application concerns.

- [Libsodium · Password hashing](https://doc.libsodium.org/password_hashing/default_phf) — Use the maintained high-level verifier interface and measure memory and runtime on the authentication host.

- [NIST · SP 800-63B-4](https://pages.nist.gov/800-63-4/sp800-63b.html) — Check password-only minimum length, blocklist, throttling and authenticator lifecycle against current guidance before policy adoption.

- [Libsodium · Signature verification](https://doc.libsodium.org/public-key_cryptography/public-key_signatures) — Established verification interface for signed messages. The project still needs scope, single use and key rotation.

- [EDPB · Data protection basics](https://www.edpb.europa.eu/sme-data-protection-guide/data-protection-basics_en) — Use purpose, retention and accountability as design questions. This does not resolve jurisdiction or the product’s legal obligations.

- [Open Match · Matchmaker](https://open-match.dev/site/docs/guides/matchmaker/) — Overlapping proposals require deconfliction and an assignment. Implement the necessary consistency boundary in the existing service.

- [Microsoft Research · TrueSkill](https://www.microsoft.com/en-us/research/publication/trueskilltm-a-bayesian-skill-rating-system/) — Uncertainty and team outcome inference make a useful challenger for offline calibration. No algorithm has been selected.

- [Unity · Rule relaxation](https://docs.unity.com/ugs/en-us/manual/matchmaker/manual/relaxations) — Relax selected matchmaking constraints over wait time. Preserve hard compatibility and consent.

- [AWS · Transactional outbox](https://docs.aws.amazon.com/prescriptive-guidance/latest/cloud-design-patterns/transactional-outbox.html) — Commit the notification intent with the write. Duplicate delivery still needs a consumer identity.

- [PostgreSQL · Serialization failures](https://www.postgresql.org/docs/current/mvcc-serialization-failure-handling.html) — Retry the complete decision and transaction where appropriate. Stable business keys still matter.

- [PostgreSQL · Transaction isolation](https://www.postgresql.org/docs/current/transaction-iso.html) — Select isolation from the consistency requirement. Read checks across related rows need a concurrency design.

- [PostgreSQL · INSERT](https://www.postgresql.org/docs/current/sql-insert.html) — Uniqueness can arbitrate creation. A key collision still requires checking the recorded request and answer.

- [PostgreSQL · Explicit locking](https://www.postgresql.org/docs/current/explicit-locking.html) — Use stable lock order and bounded waits. Treat blocked schema changes as an operational risk.

- [PostgreSQL · Altering tables](https://www.postgresql.org/docs/current/ddl-alter.html) — Stage schema changes and validate existing rows before tightening invariants.

- [PostgreSQL · Continuous archiving](https://www.postgresql.org/docs/current/continuous-archiving.html) — A recoverable history depends on a valid base and WAL coverage. Restore tests must exercise the archive.

- [PostgreSQL · Asynchronous libpq](https://www.postgresql.org/docs/current/libpq-async.html) — Submission and result handling can be separated. Keep connection lifecycle and completion outside the simulation.

- [PostgreSQL · Backup and restore](https://www.postgresql.org/docs/current/backup.html) — Distinguish logical export, file-level backup and continuous archive when deciding recovery objectives.

- [TUF · Secure updates overview](https://theupdateframework.io/docs/overview/) — Use a maintained update system with an explicit trust root and role separation.

- [TUF · Specification](https://theupdateframework.github.io/specification/latest/) — Validate metadata versions, expiration and targets before switching the installed release.

- [Microsoft · Crash dump analysis](https://learn.microsoft.com/en-us/windows/win32/dxtecharts/crash-dump-analysis) — Retain symbols matched to exact builds and consider the data exposed by dump collection.

- [Khronos · Vulkan synchronization](https://docs.vulkan.org/guide/latest/synchronization_examples.html) — Validate the dependency from depth writes to sampled reads in a shadow pass.

- [Microsoft · Raw Input](https://learn.microsoft.com/en-us/windows/win32/inputdev/about-raw-input) — Native input is a platform concern. Translate events to common actions before they reach gameplay.

- [Khronos · glTF skins](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_020_Skins.md) — Rest transforms, joints and skin weights are relevant to retargeting. No runtime format switch is implied.

- [Unicode · UAX 29](https://www.unicode.org/reports/tr29/) — Use extended grapheme boundaries for editing user-perceived characters. Wire limits remain separate.

- [Microsoft · IME composition](https://learn.microsoft.com/en-us/windows/win32/intl/wm-ime-composition) — Composition changes and committed text require separate handling.

- [Xbox accessibility guideline 107](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107) — Remap complete action routes and preserve alternatives when input mechanisms differ.

- [W3C · Use of colour](https://www.w3.org/TR/wcag22/#use-of-color) — Pair colour with another distinguishable signal. Accessibility guidance is used as a design check.

- [W3C · Resize text](https://www.w3.org/TR/wcag22/#resize-text) — Check layout after text enlargement, including hit areas and controls.

- [Blizzard · August 2024 live notes](https://overwatch.blizzard.com/en-us/news/patch-notes/live/2024/08/) — Wave respawn illustrates a design response to staggered returns. Compare time back to contest on our maps.

- [Blizzard · December 2023 live notes](https://overwatch.blizzard.com/en-us/news/patch-notes/live/2023/12/) — Ultimate retention on swap is a real balance variable. Test repeated swaps before choosing our rule.
