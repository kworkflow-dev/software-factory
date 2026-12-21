# ai-dlc

`AiDlc.tla` models the [ai-dlc stage table](../../docs/design.md#the-ai-dlc-blueprint). TLC checks 18 states.

| Rule | Says | Result |
|---|---|---|
| `ConstructOnlyApprovedUnits` | `construct` starts unit runs only after `units_approval` approved the latest units | holds |
| `EveryOutcomeHasANextStage` | each gate answer has a next stage | breaks |
| `Terminates` | every run ends | breaks |

## Shortest paths to each broken rule

**`EveryOutcomeHasANextStage`.** The table gives a rejected intent no next stage:
1. Someone says the intent is ready, and the run goes to `intent_approval`.
2. A person rejects the intent.

**`Terminates`.** No loop has a cap. The shortest loop:
1. Someone says the intent is ready. A person approves it.
2. The agent splits it into units. A person rejects the units, and the run goes back to
   `decompose`.
3. Repeat step 2 for ever. A missed deadline counts as a rejection, so this loop runs with
   nobody answering. `elaborate`'s thread and `integrate`'s rejection loop the same way.

As kworkflow stages, each loop would end at the default `maxVisits` of 10 with a failed run,
not at `end`.

## Leaves out

The child `issue-to-merge` runs, which `construct` only waits for. A unit run that fails or is abandoned still reaches `integrate`.

## Chart

```mermaid
---
title: "ai-dlc"
---
stateDiagram-v2
  state "Legend" as legend {
    lg0: Breaks EveryOutcomeHasANextStage
    lg1: Path to the EveryOutcomeHasANextStage or Terminates bug
    lg2: Repeats forever, so Terminates breaks
  }
  class lg0 breaks
  class lg1 bugPath
  class lg2 repeats
  s0: elaborate
  s1: intent_approval
  s2: decompose
  s3: unspecified
  s4: units_approval
  s5: construct
  s6: integrate
  s7: end
  [*] --> s0
  s0 --> s1: someone says the intent is ready
  s1 --> s2: a person approves the intent
  s1 --> s3: a person rejects the intent
  s2 --> s4: the agent splits the intent into units
  s4 --> s2: a person rejects the units
  s4 --> s5: a person approves the units
  s5 --> s6: the unit runs finish
  s6 --> s2: a person says units are missing
  s6 --> s7: a person says the intent is met
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  class s0 bugPath
  class s1 bugPath
  class s2 repeats
  class s3 breaks
  class s3 bugPath
  class s4 repeats
```
