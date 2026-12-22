# refactor

`Refactor.tla` models the [refactor stage table](../../docs/design.md#the-refactor-blueprint). TLC checks 118 states.

| Rule | Says | Result |
|---|---|---|
| `MergeOnlyAfterMergeOrder` | no pull request merges before `merge_order` is approved | holds |
| `MergesFollowApprovedOrder` | the pull requests merge in the approved order | holds |
| `MergesRespectDependencies` | each pull request merges after the ones it depends on | breaks |
| `EveryOutcomeHasANextStage` | each check, gate answer and merge has a next stage | breaks |
| `Terminates` | every run ends | breaks |

## Shortest paths to each broken rule

The model has three repositories: `api`, a `client` that depends on it, and an `app` that
depends on the client. An agent proposes the merge order at `cross_check`.

**`MergesRespectDependencies`.** The table says `merge` merges in dependency order, and `plan`
returns each unit's dependencies, but no stage says who turns them into the order that
`merge_order` shows. The model lets `cross_check` propose any order, so only the person at
`merge_order` checks it:
1. The plan is approved, the pull requests open, and the cross-check passes and proposes
   `client` first.
2. A person approves the order.
3. `client` merges before `api`.

**`EveryOutcomeHasANextStage`.** The table gives no next stage to a failed cross-check, a
rejected order, or a failed merge:
1. The plan is approved, the pull requests open, and the cross-check fails.

A failed merge part way through leaves some repositories changed and the rest not.

**`Terminates`.** A rejected plan goes back to `plan` with no cap:
1. The agent returns a plan. A person rejects it. Repeat for ever.

## Leaves out

CI and review inside `change`, and the `forEach` limits.

## Chart

```mermaid
---
title: "refactor"
---
stateDiagram-v2
  state "Legend" as legend {
    lg0: Breaks EveryOutcomeHasANextStage or MergesRespectDependencies
    lg1: Path to the EveryOutcomeHasANextStage or MergesRespectDependencies bug
    lg2: Repeats forever, so Terminates breaks
  }
  class lg0 breaks
  class lg1 bugPath
  class lg2 repeats
  s0: plan
  s1: plan_approval
  s2: change
  s3: cross_check
  s4: merge_order
  s5: unspecified
  s6: merge
  s7: merge, in dependency order
  s8: merge, out of dependency order
  s9: end, out of dependency order
  s10: end, in dependency order
  [*] --> s0
  s0 --> s1: the agent returns a plan
  s1 --> s2: a person approves the plan
  s1 --> s0: a person rejects the plan
  s2 --> s3: the pull requests open
  s3 --> s4: the cross-check passes and proposes an order
  s3 --> s5: the cross-check fails
  s4 --> s6: a person approves the order
  s4 --> s5: a person rejects the order
  s6 --> s7: the next pull request in the order merges
  s6 --> s5: a merge fails
  s6 --> s8: the next pull request in the order merges
  s7 --> s8: the next pull request in the order merges
  s7 --> s5: a merge fails
  s8 --> s5: a merge fails
  s8 --> s9: the next pull request in the order merges
  s7 --> s10: the next pull request in the order merges
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  class s0 bugPath
  class s0 repeats
  class s1 bugPath
  class s1 repeats
  class s2 bugPath
  class s3 bugPath
  class s4 bugPath
  class s5 breaks
  class s5 bugPath
  class s6 bugPath
  class s8 breaks
  class s8 bugPath
  class s9 breaks
```
