# deploy-watch

`DeployWatch.tla` models the [deploy-watch stage table](../../docs/design.md#the-deploy-watch-blueprint). TLC checks 36 states.

| Rule | Says | Result |
|---|---|---|
| `RevertOnlyAfterApproval` | the revert merges only after `revert_approval` approved it | holds |
| `EveryOutcomeHasANextStage` | each verdict and gate answer has a next stage | holds |
| `Terminates` | every run ends | holds |

`wait_rollout` times out after 24 h, and a rejected revert ends the run. The model lets
`wait_rollout` see no deploy twice before it times out.

## Leaves out

The metrics and the threshold check. `watch` polls 3 times, not 15.

## Chart

```mermaid
---
title: "deploy-watch"
---
stateDiagram-v2
  s0: wait_rollout
  s1: baseline
  s2: end
  s3: watch (0 polls)
  s4: watch (1 polls)
  s5: watch (2 polls)
  s6: watch (3 polls)
  s7: verdict
  s8: revert_approval
  s9: revert
  [*] --> s0
  s0 --> s1: the rollout finishes
  s0 --> s2: no deploy within 24 h
  s1 --> s3: the baseline is recorded
  s3 --> s4: a poll
  s4 --> s5: a poll
  s5 --> s6: a poll
  s6 --> s7: the watch window ends
  s7 --> s2: the metrics are clear
  s7 --> s8: the metrics regressed
  s8 --> s2: a person rejects the revert
  s8 --> s9: a person approves the revert
  s9 --> s2: the revert merges
```
