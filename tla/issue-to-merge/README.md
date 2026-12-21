# issue-to-merge

`IssueToMerge.tla` models the Workflow YAML in [docs/design.md](../../docs/design.md#the-workflow),
not the stage table. It follows kworkflow's [stage semantics](https://github.com/kworkflow-dev/kworkflow/blob/main/docs/stages.md):
- The run takes the first transition whose `when` is true.
- `visits` counts the current visit in a stage's own `if` and `next`.
- A transition into a stage at its `maxVisits` fails the run with `MaxVisitsExceeded`. The
  default is 10.
- A skipped visit leaves the stage's output empty.
- A wait never takes an event that an earlier visit of the same wait took.
- A rejection or a missed deadline continues with `approved` false.
- A `when` or template that reads a missing key fails the run.
- No stage sets `retry`, so a failed agent call fails the run.

The state holds the current stage, each stage's visits, the latest outputs that a later stage
reads, the commit the run last heard of, whether that commit is the pull request's head, what
passed on the head, the highest risk any review returned, and who answered the two review
gates. `ann` and `bob` are in both the `maintainers` and `reviewers` groups.

## Rules

| Rule | Says | Result |
|---|---|---|
| `MergeOnApprovedHead` | `merge` runs only after `approve` approved the pull request's current head | holds |
| `StuckOnlyForCause` | the run reaches `stuck` only from a cap, a CI wait with no run, or an unknown CI conclusion or verdict | holds |
| `ResumeGoesToCi` | a resumed `handoff` goes to `ci` | holds |
| `EveryStepUsesAVisit` | each step before the end uses a visit, so every run reaches `end` or fails with `MaxVisitsExceeded`, `ExpressionError` or `AgentFailed` | holds |
| `HighRiskGetsBothReviews` | at high risk, `adversarial_review` and `independent_review` pass on the head before `approve` | breaks |
| `MediumRiskGetsAdversary` | at medium or high risk, `adversarial_review` passes on the head before `approve` | breaks |
| `SeparationOfDuties` | the independent reviewer and the merge approver are different people | breaks |
| `MergeOnCheckedHead` | `merge` runs only after CI passed on the pull request's head | breaks |
| `CiWaitsOnPrHead` | `ci` waits for the pull request's head commit | breaks |
| `NoVisitCapFailure` | no run fails with `MaxVisitsExceeded` | breaks |
| `NoExpressionError` | no run fails on a `when` or template that reads a missing key | breaks |

`IssueToMerge.cfg` checks the rules that hold on 4,515,416 states. It stops exploring at two
`handoff` visits and leaves out the variables these rules don't read, which never change a
step. Without the bound, the same rules hold on 21,507,112 states, in 7 minutes 39 seconds on 10
cores. `EveryStepUsesAVisit` replaces a liveness check that every run ends, because TLC can't check
liveness with `VIEW`. No stage stays put, visits never go down, and each stays at or below its
`maxVisits`, so every run reaches `end` or fails.

## Shortest paths to each broken rule

TLC searches breadth first, so each path is a shortest one.

**`HighRiskGetsBothReviews` and `MediumRiskGetsAdversary`.** A reviewer's `needs_human`
sends the run to `independent_review`, and an approval there goes to `approve`. That skips
`adversarial_review` at any risk.
1. `intake` returns high risk, or a person sets a `risk/medium` label.
2. The coder pushes. CI passes.
3. `review` returns `needs_human`, and the run goes to `independent_review`.
4. A reviewer approves, and the run goes to `approve` with no adversarial review.

A second path breaks `HighRiskGetsBothReviews` without `needs_human`. The transitions read
only the latest review's risk, so a later review can lower it:
1. `intake` returns low risk.
2. The coder pushes. CI passes. `review` returns `changes` with high risk.
3. The coder pushes. CI passes. `review` returns `approve` with low risk.
4. The run goes to `approve`. Neither review stage ran, though a review said high risk. The
   design says only a person can lower the level.

**`SeparationOfDuties`.** The YAML names groups, not a rule between the gates:
1. A person sets `risk/medium`. The coder pushes and CI passes.
2. `review` returns `needs_human`. `bob` approves `independent_review`.
3. `bob` approves `approve`, and the run merges.

**`MergeOnCheckedHead`.** A resumed run waits for CI on the commit it last heard of:
1. The coder pushes commit A. No CI run arrives within 2 hours, so the run goes to `stuck`.
2. A maintainer takes over. The person pushes commit B and resumes the run.
3. `ci` waits on A. A's late CI run passes.
4. `review` approves, a maintainer approves, and the merger merges B. CI never passed on B
   in this run.

**`CiWaitsOnPrHead`.**
1. The coder pushes A. CI concludes `cancelled`, so the run goes to `stuck`.
2. A maintainer takes over. The person pushes B and resumes.
3. `ci` waits on A again. A's event was taken already, so the wait can only time out.

**`NoVisitCapFailure`.** 28 steps. Each take-over without a new push sends the run through
`ci`, which can only time out:
1. The coder pushes A. No CI run within 2 hours, so the run goes to `stuck`. A person takes
   over and resumes without a push.
2. A's CI run arrives late and fails. The coder pushes, and CI fails on the next three
   commits too, so the coder pushes four times in all.
3. CI concludes `cancelled` on the fifth commit. A person takes over and resumes.
4. That resume and three more each wait 2 hours for an event the wait already took, and go
   back to `stuck`.
5. The next resume enters `ci` for the eleventh time. The run fails with `MaxVisitsExceeded`.

**`NoExpressionError`.** Three paths:
1. The coder pushes and CI passes. `review` returns `approve` with no `risk` field. Intake's
   risk is low and there's no label, so the fourth `when` reads the missing key, and the run
   fails. A reply in the wrong shape should go to `stuck`.
2. The coder's sixth visit is skipped, which empties its output, and the run goes to
   `stuck`. A person takes over and resumes. `ci`'s correlation reads
   `steps.implement.output.data.headSha`, which is missing, and the run fails. A take-over
   after the implement cap can't resume.
3. A high alignment need sends the run to `spec`. The plan gate rejects three times, so the
   run goes to `stuck`. A person takes over and resumes. `implement` never ran, so `ci`'s
   correlation fails the same way.

## What this means for the design

- When a reviewer or a label asks for a person, `independent_review` replaces
  `adversarial_review`. A transition from `independent_review` to `adversarial_review` at medium or high
  risk, or a check of the risk before the `needs_human` transition, would close it.
- The risk the transitions read can fall. Only a person should lower it, so the transitions
  need the highest risk any stage returned.
- Nothing stops one person from answering both `independent_review` and `approve`.
- A take-over doesn't tell the run about the person's commits, so a resumed `ci` waits on a
  stale or missing commit. `handoff` needs to return the new head, and `ci` should read it.
- Take-overs have no cap. They end in `MaxVisitsExceeded`.
- A missing key in a reply fails the run instead of sending it to `stuck`. Each `when` that
  reads a reply's field needs a `has()` test first.

Two smaller findings. The stage table gives `plan_approval` a 48 h deadline, and its
`maintainers` policy in the YAML says 72 h. A missed deadline on `stuck` or `handoff` ends
the run, so when nobody answers, the run ends as abandoned with no person choosing that.

## Leaves out

- Several CI runs on one commit, which the wait takes oldest first.
- Pushes during a gate, other than in `handoff`.
- `continueFrom` sessions, payload limits and the history budget.
- Retries inside a step.

## Charts

The stage graph, from `ruby tla/check-drift.rb --mermaid`:

```mermaid
stateDiagram-v2
  [*] --> intake
  intake --> [*]: !intake.actionable
  intake --> spec: input.alignment == 'high' || (input.alignment == '' && intake.alignment == 'high')
  intake --> implement
  spec --> plan_approval
  plan_approval --> implement: plan_approval.approved
  plan_approval --> stuck: plan_approval.visits >= 3
  plan_approval --> spec
  implement --> stuck: implement.visits > 5
  implement --> ci
  ci --> stuck: ci.status == 'timed_out'
  ci --> review: ci.event.workflow_run.conclusion in ['success', 'skipped', 'neutral']
  ci --> implement: ci.event.workflow_run.conclusion in ['failure', 'timed_out']
  ci --> stuck
  review --> implement: review.verdict == 'changes' && review.visits < 3
  review --> independent_review: review.verdict == 'needs_human' || input.needsHuman
  review --> stuck: !(has(review.verdict) && review.verdict in ['approve', 'changes'])
  review --> adversarial_review: input.risk in ['medium', 'high'] || (input.risk == '' && (intake.risk in ['medium', 'high'] || review.risk in ['medium', 'high']))
  review --> approve
  adversarial_review --> implement: adversarial_review.verdict == 'changes'
  adversarial_review --> stuck: !(has(adversarial_review.verdict) && adversarial_review.verdict in ['approve', 'changes', 'needs_human'])
  adversarial_review --> independent_review: adversarial_review.verdict == 'needs_human' || input.risk == 'high' || (input.risk == '' && (intake.risk == 'high' || review.risk == 'high'))
  adversarial_review --> approve
  independent_review --> approve: independent_review.approved
  independent_review --> implement
  approve --> merge: approve.approved
  approve --> implement
  merge --> [*]
  stuck --> handoff: stuck.approved
  stuck --> [*]
  handoff --> ci: handoff.approved
  handoff --> [*]
```

The shortest paths to the broken rules. TLC reaches more than 500 states, so the chart draws
only these paths. The chart misses the `NoVisitCapFailure` path, which takes 20,363,466 states
to find, and the two later `NoExpressionError` paths.

```mermaid
---
title: "issue-to-merge"
---
stateDiagram-v2
  state "Legend" as legend {
    lg0: Breaks NoExpressionError
    lg1: Breaks CiWaitsOnPrHead or HighRiskGetsBothReviews or MediumRiskGetsAdversary or MergeOnCheckedHead or SeparationOfDuties in some cases
    lg2: Path to the CiWaitsOnPrHead or HighRiskGetsBothReviews or MediumRiskGetsAdversary or MergeOnCheckedHead or NoExpressionError or SeparationOfDuties bug
  }
  class lg0 breaks
  class lg1 mayBreak
  class lg2 bugPath
  s0: intake
  s1: implement
  s2: ci
  s3: review
  s4: stuck
  s5: handoff
  s6: failed: ExpressionError
  s7: independent_review
  s8: approve
  s9: merge
  [*] --> s0
  s0 --> s1: the triager replies
  s1 --> s2: the coder pushes a commit
  s2 --> s3: CI concludes
  s2 --> s4: no CI run within 2 h or CI concludes
  s3 --> s6: the reviewer replies
  s3 --> s7: the reviewer replies
  s4 --> s5: a maintainer answers the stuck gate
  s5 --> s2: the person who took over answers
  s7 --> s8: a reviewer answers
  s8 --> s9: a maintainer answers the merge gate
  s3 --> s8: the reviewer replies
  classDef breaks fill:#ffecee,stroke:#e72e3b,stroke-width:2.5px,color:#cd2834
  classDef mayBreak fill:#fff3e6,stroke:#e8730c,stroke-width:2.5px,color:#b85a06
  class s0 bugPath
  class s1 bugPath
  class s2 mayBreak
  class s2 bugPath
  class s3 bugPath
  class s4 bugPath
  class s5 bugPath
  class s6 breaks
  class s6 bugPath
  class s7 bugPath
  class s8 mayBreak
  class s8 bugPath
  class s9 mayBreak
  class s9 bugPath
```
