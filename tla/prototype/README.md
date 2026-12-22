# prototype

`Prototype.tla` models the [prototype stage table](../../docs/design.md#the-prototype-blueprint). TLC checks 16 states.

| Rule | Says | Result |
|---|---|---|
| `NeverMerges` | the run merges nothing | holds |
| `EveryOutcomeHasANextStage` | each gate answer and deploy has a next stage | breaks |
| `Terminates` | every run ends | breaks, as intended |

## Shortest paths to each broken rule

`NeverMerges` holds because no stage in the table merges. The model can't check more than
the table says.

**`EveryOutcomeHasANextStage`.** The table gives no next stage to a designer who says no
at `brief`, or to a deploy that never turns healthy:
1. The designer says no.

**`Terminates`.** `retire` keeps the run open while the prototype is in use. The design
intends this, so `breaks.txt` marks the rule `intended`:
1. The designer says build it, the coder builds, the deploy turns healthy, the screenshots
   are taken, and the designer shares it.
2. Every 14 days the owner says it is still in use, for ever.

`build`'s thread replies and `share`'s "another round" also loop with no cap.

## Leaves out

Which repository `repo` uses, and the remind interval.

## Chart

```mermaid
---
title: "prototype"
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
  s0: brief
  s1: repo
  s2: unspecified
  s3: build
  s4: deploy
  s5: proof
  s6: share
  s7: retire
  s8: end
  [*] --> s0
  s0 --> s1: the designer says build it
  s0 --> s2: the designer says no
  s1 --> s3: the branch or repository is ready
  s3 --> s4: the coder finishes
  s4 --> s2: the deployment never turns healthy
  s4 --> s5: the deployment turns healthy
  s5 --> s6: the screenshots are taken
  s6 --> s3: the designer asks for another round
  s6 --> s7: the designer shares it
  s7 --> s8: the owner removes it
  s7 --> s7: the owner says it is still in use
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  class s0 bugPath
  class s1 bugPath
  class s2 breaks
  class s2 bugPath
  class s3 bugPath
  class s4 bugPath
  class s5 bugPath
  class s6 bugPath
  class s7 repeats
```
