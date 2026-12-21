# deploy-watch

`DeployWatch.tla` models the [deploy-watch stage table](../../docs/design.md#the-deploy-watch-blueprint). TLC checks 24 states.

| Rule | Says | Result |
|---|---|---|
| `RevertOnlyAfterApproval` | the revert merges only after `revert_approval` approved it | holds |
| `EveryOutcomeHasANextStage` | each verdict and gate answer has a next stage | breaks |
| `Terminates` | every run ends | breaks |

## Shortest paths to each broken rule

**`EveryOutcomeHasANextStage`.** The table gives a rejected revert no next stage:
1. The rollout finishes, the baseline is recorded, and `watch` polls 3 times.
2. The metrics regressed, and the run goes to `revert_approval`.
3. A person rejects the revert.

The table also doesn't name the stage that merges the revert after approval. The model
adds one, `revert`.

**`Terminates`.** `wait_rollout` has no timeout, so a deploy that never happens keeps the
run waiting for ever.

## Leaves out

The metrics and the threshold check. `watch` polls 3 times, not 15.

## Chart

```mermaid
---
title: "deploy-watch"
---
stateDiagram-v2
  state "Legend" as legend {
    lg0: Breaks EveryOutcomeHasANextStage
    lg1: Path to the EveryOutcomeHasANextStage bug
    lg2: Repeats forever, so Terminates breaks
  }
  class lg0 breaks
  class lg1 bugPath
  class lg2 repeats
  s0: wait_rollout
  s1: baseline
  s2: watch (0 polls)
  s3: watch (1 polls)
  s4: watch (2 polls)
  s5: watch (3 polls)
  s6: verdict
  s7: end
  s8: revert_approval
  s9: unspecified
  s10: revert
  [*] --> s0
  s0 --> s1: the rollout finishes
  s0 --> s0: time passes with no deploy event
  s1 --> s2: the baseline is recorded
  s2 --> s3: a poll
  s3 --> s4: a poll
  s4 --> s5: a poll
  s5 --> s6: the watch window ends
  s6 --> s7: the metrics are clear
  s6 --> s8: the metrics regressed
  s8 --> s9: a person rejects the revert
  s8 --> s10: a person approves the revert
  s10 --> s7: the revert merges
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  class s0 bugPath
  class s0 repeats
  class s1 bugPath
  class s2 bugPath
  class s3 bugPath
  class s4 bugPath
  class s5 bugPath
  class s6 bugPath
  class s8 bugPath
  class s9 breaks
  class s9 bugPath
```
