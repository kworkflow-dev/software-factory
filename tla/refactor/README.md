# refactor

`Refactor.tla` models the [refactor stage table](../../docs/design.md#the-refactor-blueprint). TLC checks 124 states.

| Rule | Says | Result |
|---|---|---|
| `MergeOnlyAfterMergeOrder` | no pull request merges before `merge_order` is approved | holds |
| `MergesFollowApprovedOrder` | the pull requests merge in the approved order | holds |
| `MergesRespectDependencies` | each pull request merges after the ones it depends on | holds |
| `EveryOutcomeHasANextStage` | each check, gate answer and merge has a next stage | holds |
| `Terminates` | every run ends | holds |

The model has three repositories: `api`, a `client` that depends on it, and an `app` that
depends on the client. A deterministic step sorts the units by the plan's dependencies, so
the model offers `merge_order` only orders that respect them, and
`MergesRespectDependencies` holds by that construction. `plan` and `change` run at most 3
times each. A failed merge ends the run part way, with some repositories changed.

## Leaves out

CI and review inside `change`, and the `forEach` limits.

## Chart

```mermaid
---
title: "refactor"
---
stateDiagram-v2
  s0: plan
  s1: plan_approval
  s2: change
  s3: cross_check
  s4: merge_order
  s5: merge
  s6: end
  s7: merge, in dependency order
  s8: end, in dependency order
  [*] --> s0
  s0 --> s1: the agent returns a plan
  s1 --> s2: a person approves the plan
  s1 --> s0: a person rejects the plan
  s2 --> s3: the pull requests open
  s3 --> s2: the cross-check fails
  s3 --> s4: the cross-check passes and the plan's order is sorted
  s4 --> s5: a person approves the order
  s4 --> s0: a person rejects the order
  s5 --> s6: a merge fails
  s5 --> s7: the next pull request in the order merges
  s1 --> s6: a person rejects the plan [at the cap] or a person approves the plan [at the cap]
  s7 --> s8: a merge fails or the next pull request in the order merges
  s3 --> s6: the cross-check fails [at the cap]
  s4 --> s6: a person rejects the order [at the cap]
```
