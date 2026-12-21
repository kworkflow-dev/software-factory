# swat

`Swat.tla` models the [swat stage table and rules](../../docs/design.md#the-swat-blueprint). TLC checks 44 states.

| Rule | Says | Result |
|---|---|---|
| `ActsOnlyAfterDecide` | `act` opens issues only after the owner picks an option at `decide` | holds |
| `ChallengeLoopsAtMostTwice` | `challenge` sends the run back to `investigate` at most twice | holds |
| `EveryOutcomeHasANextStage` | each gate answer has a next stage | breaks |
| `Terminates` | every run ends | breaks |

## Shortest paths to each broken rule

The table says `challenge` loops back at most twice and not where the third request goes.
The model sends it to `decide`. The time box sends the run to `decide` once, from
`investigate`, `synthesize` or `challenge`.

**`EveryOutcomeHasANextStage`.** The table gives no next stage to a rejected framing:
1. The people reject the framing at `frame`.

**`Terminates`.** `decide` can send the run back to `investigate` with no cap, and the time
box fires only once:
1. The people agree on the problem. The time box ends, and the run goes to `decide`.
2. The owner asks for more evidence. The agents investigate, synthesize and challenge, and
   `challenge` sends the run back twice.
3. The recommendation holds, and the owner asks for more evidence again. Repeat for ever.

## Leaves out

The parallel `investigate` branches and the metric check after `act`.

## Chart

```mermaid
---
title: "swat"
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
  s0: frame
  s1: investigate
  s2: unspecified
  s3: synthesize
  s4: decide
  s5: challenge
  s6: end
  s7: act
  [*] --> s0
  s0 --> s1: the people agree on the problem
  s0 --> s2: the people reject the framing
  s1 --> s3: the agents return findings
  s1 --> s4: the time box ends
  s3 --> s4: the time box ends
  s3 --> s5: the agent writes the options
  s4 --> s6: the owner drops the problem
  s4 --> s1: the owner asks for more evidence
  s4 --> s7: the owner picks an option
  s5 --> s4: the time box ends or the recommendation holds or evidence is missing
  s5 --> s1: evidence is missing
  s7 --> s6: the issues open
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  class s0 bugPath
  class s1 bugPath
  class s1 repeats
  class s2 breaks
  class s2 bugPath
  class s3 bugPath
  class s3 repeats
  class s4 bugPath
  class s4 repeats
  class s5 bugPath
  class s5 repeats
```
