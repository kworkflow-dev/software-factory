# prototype

`Prototype.tla` models the [prototype stage table](../../docs/design.md#the-prototype-blueprint). TLC checks 27 states.

| Rule | Says | Result |
|---|---|---|
| `NeverMerges` | the run merges nothing | holds |
| `EveryOutcomeHasANextStage` | each gate answer and deploy has a next stage | holds |
| `EndsOrRetires` | every run ends or reaches `retire` | holds |
| `Terminates` | every run ends | breaks, as intended |

`NeverMerges` holds because no stage in the table merges. The model can't check more than
the table says. `build` runs at most 10 times, counting thread replies, failed deploys and
another round. The model caps it at 3.

**`Terminates`.** `retire` keeps the run open while the prototype is in use. The design
intends this, so `breaks.txt` marks the rule `intended`:
1. The designer says build it, the coder builds, the deploy turns healthy, the screenshots
   are taken, and the designer shares it.
2. Every 14 days the owner says it is still in use, for ever.

## Leaves out

Which repository `repo` uses, and the remind interval.

## Chart

```mermaid
---
title: "prototype"
---
stateDiagram-v2
  state "Legend" as legend {
    lg0: Path to the Terminates bug
    lg1: Repeats forever, so Terminates breaks
  }
  class lg0 bugPath
  class lg1 repeats
  s0: brief
  s1: end
  s2: repo
  s3: build
  s4: deploy
  s5: proof
  s6: share
  s7: retire
  [*] --> s0
  s0 --> s1: the designer says no
  s0 --> s2: the designer says build it
  s2 --> s3: the branch or repository is ready
  s3 --> s4: the coder finishes
  s3 --> s3: a reply in the thread
  s4 --> s3: the deployment never turns healthy
  s4 --> s5: the deployment turns healthy
  s5 --> s6: the screenshots are taken
  s6 --> s3: the designer asks for another round
  s6 --> s7: the designer shares it
  s4 --> s6: the deployment never turns healthy [at the cap]
  s7 --> s1: the owner removes it
  s7 --> s7: the owner says it is still in use
  class s0 bugPath
  class s2 bugPath
  class s3 bugPath
  class s4 bugPath
  class s6 bugPath
  class s7 repeats
```
