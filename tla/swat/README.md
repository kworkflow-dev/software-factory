# swat

`Swat.tla` models the [swat stage table and rules](../../docs/design.md#the-swat-blueprint). TLC checks 354 states.

| Rule | Says | Result |
|---|---|---|
| `ActsOnlyAfterDecide` | `act` opens issues only after the owner picks an option at `decide` | holds |
| `ChallengeLoopsAtMostTwice` | `challenge` sends the run back to `investigate` at most twice | holds |
| `EveryOutcomeHasANextStage` | each gate answer has a next stage | holds |
| `Terminates` | every run ends | holds |

A rejected framing goes back to the thread twice at most. After two loops, missing evidence
goes to `decide`. The owner can send the run back to `investigate` twice. The time box sends
the run to `decide` once, from `investigate`, `synthesize` or `challenge`.

## Leaves out

The parallel `investigate` branches and the metric check after `act`.

## Chart

```mermaid
---
title: "swat"
---
stateDiagram-v2
  s0: frame
  s1: investigate
  s2: synthesize
  s3: decide
  s4: challenge
  s5: end
  s6: act
  [*] --> s0
  s0 --> s1: the people agree on the problem
  s1 --> s2: the agents return findings
  s1 --> s3: the time box ends
  s2 --> s3: the time box ends
  s2 --> s4: the agent writes the options
  s0 --> s5: the people reject the framing [at the cap]
  s3 --> s5: the owner drops the problem
  s3 --> s1: the owner asks for more evidence
  s3 --> s6: the owner picks an option
  s4 --> s3: the time box ends or the recommendation holds or evidence is missing [after two loops]
  s4 --> s1: evidence is missing
  s6 --> s5: the issues open
```
