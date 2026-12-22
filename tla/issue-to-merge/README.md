# issue-to-merge

`IssueToMerge.tla` models the Workflow YAML in [docs/design.md](../../docs/design.md#the-workflow),
not the stage table. It follows kworkflow's [stage semantics](https://github.com/kworkflow-dev/kworkflow/blob/main/docs/stages.md):
- The run takes the first transition whose `when` is true.
- `visits` counts the current visit in a stage's own `if`, `next` and templates.
- A transition into a stage at its `maxVisits` fails the run with `MaxVisitsExceeded`. The
  default is 10.
- A skipped visit leaves the stage's output empty.
- A wait never takes an event that an earlier visit of the same wait took. kworkflow tracks
  taken events by event ID, and a re-run of CI on the same commit sends a new event, so a
  wait on a commit whose event was taken can still see a conclusion.
- A rejection continues with `approved` false. A missed deadline does the same, unless the
  stage's policy sets `onDeadline: fail`, which fails the run.
- A `when` or template that reads a missing key fails the run. `==`, `in` and `!` on a key
  an agent's reply left out are errors, and CEL's `||` and `&&` absorb an error only when
  the other side decides the result. A reply that isn't a JSON object leaves every key out.
- A failed agent call fails the run, once its `retry` attempts, if any, have failed too.

The state holds the current stage, each stage's visits, the latest outputs that a later stage
reads, whether the commit `pr_head` last read is still the pull request's head, what passed
on the head, the highest risk any review returned, who answered the two review gates, what
had passed on the head the merger merged, and the stage and reply that last sent the run to
`stuck`. `ann` and `bob` are in both the `maintainers` and `reviewers` groups. A person can
push while the merge gate is open.

The model assumes two things the YAML asks of agents. `pr_head` reports the head GitHub has,
and `review` returns a risk at least its `riskFloor`. The merger passes the approved commit
to GitHub's merge API, which refuses the merge when the head has moved.

## Rules

| Rule | Says | Result |
|---|---|---|
| `MergeOnApprovedHead` | the merger merges only a head that `approve` approved | holds |
| `MergeOnCheckedHead` | the merger merges only a head CI passed on in this run | holds |
| `HighRiskGetsBothReviews` | at high risk, `adversarial_review` and `independent_review` passed on the merged head | holds |
| `MediumRiskGetsAdversary` | at medium or high risk, `adversarial_review` passed on the merged head | holds |
| `StuckOnlyForCause` | the reply or count that sent the run to `stuck` shows a cap, a CI result the coder can't fix, a reply the graph can't read, or a merge GitHub refused | holds |
| `VisitsBounded` | no stage's visits pass its `maxVisits` | holds |
| `NoVisitCapFailure` | no run fails with `MaxVisitsExceeded` | holds |
| `NoExpressionError` | no run fails on a `when` or template that reads a missing key | holds |
| `CiWaitsOnPrHead` | each entry into `ci` waits on the pull request's head | holds |
| `ResumeReadsTheHead` | a resumed `handoff` goes to `pr_head`, or to `implement` if the coder never ran | holds |
| `EveryStepUsesAVisit` | each step before the end uses a visit or moves the head, so every run reaches `end` or fails | holds |
| `SeparationOfDuties` | the independent reviewer and the merge approver are different people | breaks |

"Risk" in these rules is the run's `risk/*` label, or with no label the highest of intake's
risk and every review's. `EveryStepUsesAVisit` replaces a liveness check that every run ends,
because TLC can't check liveness with `VIEW`. No stage stays put, visits never go down, each
stays at or below its `maxVisits`, and only `pr_head` sets the head the run knows, so every run
reaches `end` or fails with `AgentFailed` or `DeadlineMissed`.

`IssueToMerge.cfg` checks the rules that hold on 13,049,963 states. On a 10-core laptop that
other work shared, TLC took 5 minutes alone and 10 minutes 43 seconds inside `check.sh`. It leaves out the variables these rules don't read, which never change a step, and
it stops exploring after the first take-over so CI stays under its timeout. TLC checks the
rules in the states that the second take-over reaches, but not the steps after it. Without
that bound, all eleven rules hold on 63,098,483 states, in 30 minutes 11 seconds on 10 cores.

## Shortest path to the broken rule

TLC searches breadth first, so the path is a shortest one.

**`SeparationOfDuties`.** A human policy can exclude the run's initiator, not the person who
answered an earlier gate ([kworkflow#125](https://github.com/kworkflow-dev/kworkflow/issues/125)):
1. Intake returns low risk. The coder pushes, `pr_head` reads the head, and CI passes.
2. `review` returns `needs_human`. `ann` approves `independent_review`.
3. `ann` approves `approve`, and the merger merges.

## What the design changed

The earlier Workflow broke seven of these rules. The design now:
- checks the risk before `needs_human` in `review`, so medium and high risk always reach
  `adversarial_review`;
- gives `review` a `riskFloor` from intake and the last review, so a later review can't lower
  the risk;
- reads the pull request's head in `pr_head` before every CI wait, so a resume waits on the
  person's commits, and later stages read the pull request from there;
- caps take-overs at two and raises `implement`'s `maxVisits` to 8, so repeated take-overs
  can't reach a visit cap;
- tests every agent field with `has()` before reading it, and sends intake's malformed
  reply to `stuck`;
- merges only the approved commit, so a push during the gate sends the run to `stuck`;
- gives `stuck` and `handoff` a `takeover` policy whose missed deadline fails the run.

## Leaves out

- Several CI runs on one commit, which the wait takes oldest first.
- Pushes while the run waits on CI or a review. They leave the head the run knows stale, the
  same as a push during the merge gate.
- A `risk/low` label, which routes every run the way no label and low risks do, and an
  `alignment/low` label for the same reason.
- Messages and `data` templates, other than `riskFloor` and `ci`'s correlation.
- A verdict the graph doesn't know, which takes the same transition as a missing one.
- Agent fields of the wrong type, such as `actionable: "yes"`, which also fail a `when`.
- `continueFrom` sessions, payload limits and the history budget.

## Chart

The stage graph, from `ruby tla/check-drift.rb --mermaid`:

```mermaid
stateDiagram-v2
  [*] --> intake
  intake --> stuck: !(has(intake.actionable) && has(intake.alignment) && has(intake.risk))
  intake --> [*]: !intake.actionable
  intake --> spec: input.alignment == 'high' || (input.alignment == '' && intake.alignment == 'high')
  intake --> implement
  spec --> plan_approval
  plan_approval --> implement: plan_approval.approved
  plan_approval --> stuck: plan_approval.visits >= 3
  plan_approval --> spec
  implement --> stuck: implement.visits > 5
  implement --> pr_head
  pr_head --> stuck: !(has(pr_head.pr) && has(pr_head.headSha))
  pr_head --> ci
  ci --> stuck: ci.status == 'timed_out'
  ci --> review: ci.event.workflow_run.conclusion in ['success', 'skipped', 'neutral']
  ci --> implement: ci.event.workflow_run.conclusion in ['failure', 'timed_out']
  ci --> stuck
  review --> stuck: !(has(review.verdict) && review.verdict in ['approve', 'changes', 'needs_human'] && has(review.risk) && review.risk in ['low', 'medium', 'high'])
  review --> implement: review.verdict == 'changes' && review.visits < 3
  review --> adversarial_review: input.risk in ['medium', 'high'] || (input.risk == '' && ((has(intake.risk) && intake.risk in ['medium', 'high']) || review.risk in ['medium', 'high']))
  review --> independent_review: review.verdict == 'needs_human' || input.needsHuman
  review --> approve
  adversarial_review --> stuck: !(has(adversarial_review.verdict) && adversarial_review.verdict in ['approve', 'changes', 'needs_human'])
  adversarial_review --> implement: adversarial_review.verdict == 'changes'
  adversarial_review --> independent_review: adversarial_review.verdict == 'needs_human' || review.verdict == 'needs_human' || input.needsHuman || input.risk == 'high' || (input.risk == '' && ((has(intake.risk) && intake.risk == 'high') || review.risk == 'high'))
  adversarial_review --> approve
  independent_review --> approve: independent_review.approved
  independent_review --> implement
  approve --> merge: approve.approved
  approve --> implement
  merge --> [*]: has(merge.merged) && merge.merged == true
  merge --> stuck
  stuck --> handoff: stuck.approved && handoff.visits < 2
  stuck --> [*]
  handoff --> implement: handoff.approved && implement.visits == 0
  handoff --> pr_head: handoff.approved
  handoff --> [*]
```
