# ai-dlc

`AiDlc.tla` models the [ai-dlc stage table](../../docs/design.md#the-ai-dlc-blueprint). TLC checks 324 states.

| Rule | Says | Result |
|---|---|---|
| `ConstructOnlyApprovedUnits` | `construct` starts unit runs only after `units_approval` approved the latest units | holds |
| `EveryOutcomeHasANextStage` | each gate answer has a next stage | holds |
| `Terminates` | every run ends | holds |

A rejected intent goes back to `elaborate`, and a third rejection ends the run. `decompose`
runs at most 4 times, so the units and integrate loops end. The thread ends after 14 days
with no ready intent. The model bounds the thread at 3 replies before those days run out.

## Leaves out

The child `issue-to-merge` runs, which `construct` only waits for. A unit run that fails or is abandoned still reaches `integrate`.

## Chart

```mermaid
---
title: "ai-dlc"
---
stateDiagram-v2
  s0: elaborate
  s1: end
  s2: intent_approval
  s3: decompose
  s4: units_approval
  s5: construct
  s6: integrate
  [*] --> s0
  s0 --> s1: 14 days pass with no ready intent
  s0 --> s2: someone says the intent is ready
  s2 --> s3: a person approves the intent
  s2 --> s0: a person rejects the intent
  s3 --> s4: the agent splits the intent into units
  s4 --> s5: a person approves the units
  s4 --> s3: a person rejects the units
  s5 --> s6: the unit runs finish
  s6 --> s1: a person says the intent is met or a person says units are missing [at the cap]
  s6 --> s3: a person says units are missing
  s2 --> s1: a person rejects the intent [at the cap]
  s4 --> s1: a person rejects the units [at the cap]
```
