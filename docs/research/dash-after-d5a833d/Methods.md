# Version, inputs and evidence

[Results](Review.md) · [Frozen control](../dash-controls-d5a833d/Controls.md) · Paired inputs

The isolated snapshot included the tracked working files and both untracked Studio tests `dash.d` and `dashonline.d` from `step-4d1-dash/engine` at base `d5a833d903f7ebc776af4190d3baa3b85e3eaa5e`. The 468 file hashes (external) identify the actual build, including uncommitted changes. They matched the source checkout again after running. No checkout writes. Source hashes predate the external observer wiring. The revision alone cannot reproduce uncommitted work.

## Study limits

- Pair runs two normal Studio Fight models through Online, Gate, Matches and server step on the in-memory link. Level 80, free Court, 60 Hz. Seed 1007, seat 0 melee first, 1 caster first. Direct and delayed 100 ms each way, 2% simulated loss, 100 ms retry. Line seeds 31 melee and 32 caster independent of seat. Reused the original research harness and its read-only match access and client press observer in a disposable copy. It records key, local decision, predicted position, remote feet, request answer and server events. This measures client models without human perception, display refresh or live internet.
- All three online controls reproduced the frozen traces after grouping by link and seat and excluding added prediction rows. Field replay also matched both seats after excluding controller annotations and optional position samples. The reducer checks 13,342 comparable rows in total. Neither this nor repeated seat outcomes count as independent population samples.
- The online fixture (external) leaves the original bar setup intact, locks input times to the saved observations and sends actual F down/up. The client gave the same first cue ticks. North uses W+E, close W. Start, Lash and movement release are 317/347/386 direct and 328/358/397 delayed. Only close uses Lash. Baseline is [here](../dash-controls-d5a833d/Methods.md). In chase both move from 0 to release at 60. M starts (−10, −3) facing east and C (−7, −3) facing north. The reply arm detects the first displayed caster advance over 0.28 yd in a step and presses F 15 steps later. This happens at 8→23 direct and 20→35 delayed. All arms retain Bind at 30.
- Field replay loads the original 1,202-row input ledger, selecting the recorded step moves and spell requests, in seat order. The external driver (external) submits the real directional spell 70 using the current right-strafe input. It never writes an outcome or path. The south pair changes only caster steering for 1345–1359, facing east and holding right. The original steering resumes at 1360. No fresh opponent policy after divergence. No comparison assumes a second unrecorded defensive key. Rendered visibility and actual latency of the recatch remain unknown.

## Finding an event

All files below are full traces. Each includes both seat orders. Online files contain delayed `n1` and direct `n0`. Use the directory and filename to identify the path because the legacy case names are reused. `view` samples before the step, with shown x/y for melee, caster seen by melee, caster, melee seen by caster, then Lash too far, target bar active, own caster bar active. `predM` and `predC` sample owner state after the step, x/y, remaining travel, request and uncertainty. `after` gives authoritative sight, clear melee reach and both facing angles. The location columns on the key rows are pre-step. On results they are post-step. The local reason `none` means acceptance by the client. A server launch, impact and useful result are separate.

- North walk and Dash. Close walk and Dash.
- Chase walk, matched, caster only, melee only, later response.
- Recatch original, early, late, south walk, south Dash.

The delayed local Bind failure can be traced through `client/source/engine/client/predict/feedback.d` in `Feedback.press` and `client/source/engine/client/online.d` in `use`. The client checks eligibility against the local world. It can forward disputed spatial failures. The owner uncertainty flag was false just before this key, and the local failure returned before send. The feet values illustrate the conflicting pictures. They are not a log of every internal coordinate used by the eligibility check. The server adjudicated neither the Bind nor a refusal on that key. The trace does not test a fix.
