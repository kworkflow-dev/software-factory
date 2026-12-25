---------------------------- MODULE IssueToMerge ----------------------------
(***************************************************************************)
(* The issue-to-merge Workflow in docs/design.md, run with kworkflow's     *)
(* stage semantics (kworkflow docs/stages.md).                             *)
(*                                                                         *)
(* Transitions and Settings are the Workflow's next lists and stage        *)
(* settings, copied from the YAML. tla/check-drift.rb fails when they      *)
(* differ from the design. Eval gives each when its meaning, so a new or   *)
(* changed when that Eval doesn't know stops TLC.                          *)
(*                                                                         *)
(* The environment picks every agent reply, CI conclusion, gate answer,    *)
(* missed deadline and agent failure.                                      *)
(***************************************************************************)
EXTENDS Naturals, Sequences

CONSTANTS DefaultMaxVisits, People

Transitions == <<
    <<"intake", "!(has(steps.intake.output.data.actionable) && has(steps.intake.output.data.alignment) && has(steps.intake.output.data.risk))", "stuck">>,
    <<"intake", "!steps.intake.output.data.actionable", "end">>,
    <<"intake", "input.alignment == 'high' || (input.alignment == '' && steps.intake.output.data.alignment == 'high')", "spec">>,
    <<"intake", "", "implement">>,
    <<"spec", "", "plan_approval">>,
    <<"plan_approval", "steps.plan_approval.output.approved", "implement">>,
    <<"plan_approval", "steps.plan_approval.visits >= 3", "stuck">>,
    <<"plan_approval", "", "spec">>,
    <<"implement", "steps.implement.visits > 5", "stuck">>,
    <<"implement", "", "pr_head">>,
    <<"pr_head", "!(has(steps.pr_head.output.data.pr) && has(steps.pr_head.output.data.headSha))", "stuck">>,
    <<"pr_head", "", "ci">>,
    <<"ci", "steps.ci.status == 'timed_out'", "stuck">>,
    <<"ci", "steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']", "review">>,
    <<"ci", "steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']", "implement">>,
    <<"ci", "", "stuck">>,
    <<"review", "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes', 'needs_human'] && has(steps.review.output.data.risk) && steps.review.output.data.risk in ['low', 'medium', 'high'])", "stuck">>,
    <<"review", "steps.review.output.data.verdict == 'changes' && steps.review.visits < 3", "implement">>,
    <<"review", "input.risk in ['medium', 'high'] || (input.risk == '' && ((has(steps.intake.output.data.risk) && steps.intake.output.data.risk in ['medium', 'high']) || steps.review.output.data.risk in ['medium', 'high']))", "adversarial_review">>,
    <<"review", "steps.review.output.data.verdict == 'needs_human' || input.needsHuman", "independent_review">>,
    <<"review", "", "approve">>,
    <<"adversarial_review", "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])", "stuck">>,
    <<"adversarial_review", "steps.adversarial_review.output.data.verdict == 'changes'", "implement">>,
    <<"adversarial_review", "steps.adversarial_review.output.data.verdict == 'needs_human' || steps.review.output.data.verdict == 'needs_human' || input.needsHuman || input.risk == 'high' || (input.risk == '' && ((has(steps.intake.output.data.risk) && steps.intake.output.data.risk == 'high') || steps.review.output.data.risk == 'high'))", "independent_review">>,
    <<"adversarial_review", "", "approve">>,
    <<"independent_review", "steps.independent_review.output.approved", "approve">>,
    <<"independent_review", "", "implement">>,
    <<"approve", "steps.approve.output.approved", "merge">>,
    <<"approve", "", "implement">>,
    <<"merge", "has(steps.merge.output.data.merged) && steps.merge.output.data.merged == true", "end">>,
    <<"merge", "", "stuck">>,
    <<"stuck", "steps.stuck.output.approved && steps.handoff.visits < 2", "handoff">>,
    <<"stuck", "", "end">>,
    <<"handoff", "steps.handoff.output.approved && steps.implement.visits == 0", "implement">>,
    <<"handoff", "steps.handoff.output.approved", "pr_head">>,
    <<"handoff", "", "end">>
  >>

Settings == <<
    <<"", "start", "intake">>,
    <<"policy:maintainers", "groups", "maintainers">>,
    <<"policy:maintainers", "deadline", "72h">>,
    <<"policy:reviewers", "groups", "reviewers">>,
    <<"policy:reviewers", "deadline", "72h">>,
    <<"policy:takeover", "groups", "maintainers">>,
    <<"policy:takeover", "deadline", "168h">>,
    <<"policy:takeover", "onDeadline", "fail">>,
    <<"intake", "kind", "agent">>,
    <<"intake", "policy", "maintainers">>,
    <<"intake", "data.issue", "${{ input.issue }}">>,
    <<"spec", "kind", "agent">>,
    <<"plan_approval", "kind", "approval">>,
    <<"plan_approval", "policy", "maintainers">>,
    <<"plan_approval", "onReject", "continue">>,
    <<"implement", "kind", "agent">>,
    <<"implement", "if", "steps.implement.visits <= 5">>,
    <<"implement", "maxVisits", "8">>,
    <<"pr_head", "kind", "agent">>,
    <<"ci", "kind", "waitEvent">>,
    <<"ci", "timeout", "2h">>,
    <<"ci", "correlation", "${{ input.repo + '@' + steps.pr_head.output.data.headSha }}">>,
    <<"ci", "filter", "event.type == 'workflow_run.completed' && event.data.workflow_run.name == input.ciWorkflow">>,
    <<"ci", "onTimeout", "continue">>,
    <<"review", "kind", "agent">>,
    <<"review", "data.acceptanceCriteria", "${{ input.issue.acceptanceCriteria }}">>,
    <<"review", "data.riskFloor", "${{ steps.review.visits == 1 ? (has(steps.intake.output.data.risk) ? steps.intake.output.data.risk : 'high') : (has(steps.review.output.data.risk) ? steps.review.output.data.risk : 'high') }}">>,
    <<"adversarial_review", "kind", "agent">>,
    <<"adversarial_review", "data.acceptanceCriteria", "${{ input.issue.acceptanceCriteria }}">>,
    <<"independent_review", "kind", "approval">>,
    <<"independent_review", "policy", "reviewers">>,
    <<"independent_review", "onReject", "continue">>,
    <<"approve", "kind", "approval">>,
    <<"approve", "policy", "maintainers">>,
    <<"approve", "onReject", "continue">>,
    <<"merge", "kind", "agent">>,
    <<"stuck", "kind", "approval">>,
    <<"stuck", "policy", "takeover">>,
    <<"stuck", "onReject", "continue">>,
    <<"handoff", "kind", "approval">>,
    <<"handoff", "policy", "takeover">>,
    <<"handoff", "onReject", "continue">>
  >>

Stages == {Transitions[i][1] : i \in 1..Len(Transitions)}

Setting(s, k) == LET m == {i \in 1..Len(Settings) : Settings[i][1] = s /\ Settings[i][2] = k}
                 IN IF m = {} THEN "" ELSE Settings[CHOOSE i \in m : TRUE][3]

Numbers == [n \in {"8"} |-> 8]
MaxV(s) == IF Setting(s, "maxVisits") = "" THEN DefaultMaxVisits ELSE Numbers[Setting(s, "maxVisits")]

AgentStages == {s \in Stages : Setting(s, "kind") = "agent"}

(* A missed deadline rejects the task unless the stage's policy sets onDeadline: fail. *)
FailsOnDeadline(s) ==
  CASE Setting("policy:" \o Setting(s, "policy"), "onDeadline") \in {"", "reject"} -> FALSE
    [] Setting("policy:" \o Setting(s, "policy"), "onDeadline") = "fail" -> TRUE

(* The stage whose reply ci's correlation reads the commit from. *)
CiHeadFrom ==
  CASE Setting("ci", "correlation") = "${{ input.repo + '@' + steps.pr_head.output.data.headSha }}" -> "pr_head"

(* "absent" is a key the reply left out. *)
Risks == {"low", "medium", "high"}
Verdicts == {"approve", "changes", "needs_human", "absent"}
Answers == {"approved", "rejected", "missed"}
Rank(r) == CASE r = "low" -> 1 [] r = "medium" -> 2 [] r = "high" -> 3

VARIABLES
  pc,         \* the current stage, "end" or "failed"
  visits,     \* steps.<stage>.visits
  why,        \* why the run failed
  stuckWhy,   \* the stage that last sent the run to stuck, and its reply
  in,         \* the run's risk label and needsHuman
  o,          \* the latest outputs a later stage reads
  runHead,    \* the commit steps.pr_head.output.data.headSha names: "pr" is the PR's head, "stale" an older one, "none" empty
  onHead,     \* what passed on the PR's current head
  maxRisk,    \* the highest risk any review visit returned
  approver,   \* who last approved the merge gate
  reviewer,   \* who last approved independent_review
  merged      \* <<what had passed on the head the merger merged>>, or <<>>

vars == <<pc, visits, why, stuckWhy, in, o, runHead, onHead, maxRisk, approver, reviewer, merged>>

NewHead == [ci |-> FALSE, adv |-> FALSE, ind |-> FALSE, approved |-> FALSE]

(* CEL's error-absorbing || and &&, over "T", "F" and "E" (an error). *)
B(x) == IF x THEN "T" ELSE "F"
Or(a, b) == IF a = "T" \/ b = "T" THEN "T" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "F"
And(a, b) == IF a = "F" \/ b = "F" THEN "F" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "T"
Not(a) == IF a = "E" THEN "E" ELSE B(a = "F")
(* == and in on a missing key are errors, and has() tests the key. *)
Eq(v, c) == IF v = "absent" THEN "E" ELSE B(v = c)
In(v, S) == IF v = "absent" THEN "E" ELSE B(v \in S)
Has(v) == B(v # "absent")

Eval(w, x, v) ==
  CASE w = "" -> "T"
    [] w = "!(has(steps.intake.output.data.actionable) && has(steps.intake.output.data.alignment) && has(steps.intake.output.data.risk))" ->
         Not(And(Has(x.actionable), And(Has(x.intakeAlign), Has(x.intakeRisk))))
    [] w = "!steps.intake.output.data.actionable" -> Not(Eq(x.actionable, "true"))
    [] w = "input.alignment == 'high' || (input.alignment == '' && steps.intake.output.data.alignment == 'high')" ->
         Or(B(x.alignLabel = "high"), And(B(x.alignLabel = ""), Eq(x.intakeAlign, "high")))
    [] w = "steps.plan_approval.output.approved" -> B(x.plan = "approved")
    [] w = "steps.plan_approval.visits >= 3" -> B(v["plan_approval"] >= 3)
    [] w = "steps.implement.visits <= 5" -> B(v["implement"] <= 5)
    [] w = "steps.implement.visits > 5" -> B(v["implement"] > 5)
    [] w = "!(has(steps.pr_head.output.data.pr) && has(steps.pr_head.output.data.headSha))" -> Not(Has(x.prHead))
    [] w = "steps.ci.status == 'timed_out'" -> B(x.ciStatus = "timed_out")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']" -> B(x.ciConcl = "success")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']" -> B(x.ciConcl = "failure")
    [] w = "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes', 'needs_human'] && has(steps.review.output.data.risk) && steps.review.output.data.risk in ['low', 'medium', 'high'])" ->
         Not(And(And(Has(x.review), In(x.review, {"approve", "changes", "needs_human"})),
                 And(Has(x.reviewRisk), In(x.reviewRisk, Risks))))
    [] w = "steps.review.output.data.verdict == 'changes' && steps.review.visits < 3" ->
         And(Eq(x.review, "changes"), B(v["review"] < 3))
    [] w = "input.risk in ['medium', 'high'] || (input.risk == '' && ((has(steps.intake.output.data.risk) && steps.intake.output.data.risk in ['medium', 'high']) || steps.review.output.data.risk in ['medium', 'high']))" ->
         Or(B(in.risk \in {"medium", "high"}),
            And(B(in.risk = ""), Or(And(Has(x.intakeRisk), In(x.intakeRisk, {"medium", "high"})),
                                    In(x.reviewRisk, {"medium", "high"}))))
    [] w = "steps.review.output.data.verdict == 'needs_human' || input.needsHuman" ->
         Or(Eq(x.review, "needs_human"), B(in.needsHuman))
    [] w = "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])" ->
         Not(And(Has(x.adv), In(x.adv, {"approve", "changes", "needs_human"})))
    [] w = "steps.adversarial_review.output.data.verdict == 'changes'" -> Eq(x.adv, "changes")
    [] w = "steps.adversarial_review.output.data.verdict == 'needs_human' || steps.review.output.data.verdict == 'needs_human' || input.needsHuman || input.risk == 'high' || (input.risk == '' && ((has(steps.intake.output.data.risk) && steps.intake.output.data.risk == 'high') || steps.review.output.data.risk == 'high'))" ->
         Or(Eq(x.adv, "needs_human"),
            Or(Eq(x.review, "needs_human"),
               Or(B(in.needsHuman),
                  Or(B(in.risk = "high"),
                     And(B(in.risk = ""), Or(And(Has(x.intakeRisk), Eq(x.intakeRisk, "high")),
                                             Eq(x.reviewRisk, "high")))))))
    [] w = "steps.independent_review.output.approved" -> B(x.ind = "approved")
    [] w = "steps.approve.output.approved" -> B(x.approve = "approved")
    [] w = "has(steps.merge.output.data.merged) && steps.merge.output.data.merged == true" ->
         And(Has(x.merged), Eq(x.merged, "true"))
    [] w = "steps.stuck.output.approved && steps.handoff.visits < 2" -> And(B(x.stuck = "approved"), B(v["handoff"] < 2))
    [] w = "steps.handoff.output.approved && steps.implement.visits == 0" ->
         And(B(x.handoff = "approved"), B(v["implement"] = 0))
    [] w = "steps.handoff.output.approved" -> B(x.handoff = "approved")

(* The first transition of s whose when isn't false. *)
Route(s, x, v) ==
  LET ts == SelectSeq(Transitions, LAMBDA t : t[1] = s)
      i == CHOOSE i \in 1..Len(ts) : Eval(ts[i][2], x, v) # "F" /\ \A j \in 1..(i - 1) : Eval(ts[j][2], x, v) = "F"
  IN IF Eval(ts[i][2], x, v) = "E" THEN <<s, ts[i][2], "error">> ELSE ts[i]

Blank == [alignLabel |-> "", actionable |-> "absent", intakeRisk |-> "absent", intakeAlign |-> "absent", plan |-> "none",
          prHead |-> "absent", ciStatus |-> "none", ciConcl |-> "none", review |-> "absent", reviewRisk |-> "absent",
          adv |-> "absent", ind |-> "none", approve |-> "none", merged |-> "absent", stuck |-> "none", handoff |-> "none"]

(* The reply fields StuckOnlyForCause reads for each stage that can send the run to stuck. *)
Cause(s, x) ==
  CASE s = "intake" -> <<x.actionable, x.intakeAlign, x.intakeRisk>>
    [] s = "plan_approval" -> <<x.plan = "approved">>
    [] s = "pr_head" -> <<x.prHead>>
    [] s = "ci" -> <<x.ciStatus, x.ciConcl>>
    [] s = "review" -> <<x.review, x.reviewRisk>>
    [] s = "adversarial_review" -> <<x.adv>>
    [] s = "merge" -> <<x.merged>>
    [] OTHER -> <<>>

Go(s, x, t) ==
  /\ stuckWhy' = IF t[3] = "stuck" THEN <<s, Cause(s, x)>> ELSE <<"", <<>>>>
  /\ CASE t[3] = "error" -> pc' = "failed" /\ why' = "ExpressionError" /\ UNCHANGED visits
       [] t[3] = "end" -> pc' = "end" /\ UNCHANGED <<why, visits>>
       [] visits[t[3]] >= MaxV(t[3]) -> pc' = "failed" /\ why' = "MaxVisitsExceeded" /\ UNCHANGED visits
       [] OTHER -> pc' = t[3] /\ visits' = [visits EXCEPT ![t[3]] = @ + 1] /\ UNCHANGED why

(* Later stages read intake's risk and review's risk, and adversarial_review, which only *)
(* review leads to, reads review's verdict. o keeps those and drops the rest.            *)
Finish(s, x) ==
  /\ o' = [Blank EXCEPT !.intakeRisk = x.intakeRisk, !.reviewRisk = x.reviewRisk,
                         !.review = IF s = "review" THEN x.review ELSE "absent"]
  /\ Go(s, x, Route(s, x, visits))

Fail(w) == pc' = "failed" /\ why' = w /\ UNCHANGED <<visits, stuckWhy, o>>

(* A gate's answer. A missed deadline is a rejection unless the policy fails the step. *)
Answer(s, a, x) == IF a = "missed" /\ FailsOnDeadline(s) THEN Fail("DeadlineMissed") ELSE Finish(s, x)

Init ==
  /\ pc = Setting("", "start")
  /\ visits = [s \in Stages |-> IF s = Setting("", "start") THEN 1 ELSE 0]
  /\ why = ""
  /\ stuckWhy = <<"", <<>>>>
  \* A risk/low label sends every run the way no label and low risks do, so the model leaves it out.
  /\ in \in [risk : {"", "medium", "high"}, needsHuman : BOOLEAN]
  /\ o = Blank
  /\ runHead = "none"
  /\ onHead = NewHead
  /\ maxRisk = "low"
  /\ approver = "none"
  /\ reviewer = "none"
  /\ merged = <<>>

Max(a, b) == IF a = "high" \/ b = "high" THEN "high" ELSE IF a = "medium" \/ b = "medium" THEN "medium" ELSE "low"

IntakeReplies ==
  /\ pc = "intake"
  \* Only intake reads input.alignment, so the label is chosen here. A low label routes
  \* like no label and a low assessment, so the model leaves it out.
  /\ \E label \in {"", "high"}, a \in {"true", "false", "absent"}, r \in Risks \cup {"absent"},
        al \in {"low", "high", "absent"} :
       Finish("intake", [o EXCEPT !.alignLabel = label, !.actionable = a, !.intakeRisk = r, !.intakeAlign = al])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

SpecWritten ==
  /\ pc = "spec"
  /\ Finish("spec", o)
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

PlanAnswered ==
  /\ pc = "plan_approval"
  /\ \E a \in Answers : Answer("plan_approval", a, [o EXCEPT !.plan = a])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

ImplementPushes ==
  /\ pc = "implement"
  /\ Eval(Setting("implement", "if"), o, visits) = "T"
  /\ runHead' = IF runHead = "pr" THEN "stale" ELSE runHead
  /\ onHead' = NewHead
  /\ reviewer' = "none"
  /\ Finish("implement", o)
  /\ UNCHANGED <<in, maxRisk, approver, merged>>

ImplementSkipped ==
  /\ pc = "implement"
  /\ Eval(Setting("implement", "if"), o, visits) = "F"
  /\ Finish("implement", o)
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

(* pr_head reads the head from GitHub, so a reply with a SHA names the PR's head. *)
PrHeadReplies ==
  /\ pc = "pr_head"
  /\ \E h \in {"present", "absent"} :
       /\ Finish("pr_head", [o EXCEPT !.prHead = h])
       /\ runHead' = IF h = "present" THEN "pr" ELSE "none"
  /\ UNCHANGED <<in, onHead, maxRisk, approver, reviewer, merged>>

(* pr_head's first transition makes this unreachable. It stays so that a design that reaches *)
(* ci without a head breaks NoExpressionError.                                                *)
CiHasNoHead ==
  /\ pc = "ci"
  /\ CiHeadFrom = "pr_head"
  /\ runHead = "none"
  /\ Fail("ExpressionError")
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

(* The wait skips events an earlier visit took, by event ID. A re-run of CI on the same *)
(* commit sends a new event, so any visit can see a conclusion.                        *)
CiConcludes ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ \E c \in {"success", "failure", "other"} :
       /\ Finish("ci", [o EXCEPT !.ciStatus = "done", !.ciConcl = c])
       /\ onHead' = IF c = "success" /\ runHead = "pr" THEN [onHead EXCEPT !.ci = TRUE] ELSE onHead
  /\ UNCHANGED <<in, runHead, maxRisk, approver, reviewer, merged>>

CiTimesOut ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ Finish("ci", [o EXCEPT !.ciStatus = "timed_out", !.ciConcl = "none"])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

(* review's riskFloor template: intake's risk on the first visit, then the last review's, *)
(* and high when the key is missing.                                                      *)
Floor ==
  CASE Setting("review", "data.riskFloor") = "${{ steps.review.visits == 1 ? (has(steps.intake.output.data.risk) ? steps.intake.output.data.risk : 'high') : (has(steps.review.output.data.risk) ? steps.review.output.data.risk : 'high') }}" ->
         LET r == IF visits["review"] = 1 THEN o.intakeRisk ELSE o.reviewRisk
         IN IF r = "absent" THEN "high" ELSE r

(* Assumes the reviewer's risk is at least riskFloor, as its message asks. *)
ReviewReplies ==
  /\ pc = "review"
  /\ \E vd \in Verdicts, r \in {x \in Risks : Rank(x) >= Rank(Floor)} \cup {"absent"} :
       /\ Finish("review", [o EXCEPT !.review = vd, !.reviewRisk = r])
       /\ maxRisk' = Max(maxRisk, r)
  /\ UNCHANGED <<in, runHead, onHead, approver, reviewer, merged>>

AdversaryReplies ==
  /\ pc = "adversarial_review"
  /\ \E vd \in Verdicts :
       /\ Finish("adversarial_review", [o EXCEPT !.adv = vd])
       /\ onHead' = IF vd \in {"approve", "needs_human"} /\ runHead = "pr" THEN [onHead EXCEPT !.adv = TRUE] ELSE onHead
  /\ UNCHANGED <<in, runHead, maxRisk, approver, reviewer, merged>>

IndependentReviewAnswered ==
  /\ pc = "independent_review"
  /\ \E a \in Answers, p \in People :
       /\ Answer("independent_review", a, [o EXCEPT !.ind = a])
       /\ onHead' = IF a = "approved" /\ runHead = "pr" THEN [onHead EXCEPT !.ind = TRUE] ELSE onHead
       /\ reviewer' = IF a = "approved" /\ runHead = "pr" THEN p ELSE reviewer
  /\ UNCHANGED <<in, runHead, maxRisk, approver, merged>>

(* The gate's title names the SHA pr_head read, so an approval is of that commit. *)
MergeGateAnswered ==
  /\ pc = "approve"
  /\ \E a \in Answers, p \in People :
       /\ Answer("approve", a, [o EXCEPT !.approve = a])
       /\ onHead' = IF a = "approved" /\ runHead = "pr" THEN [onHead EXCEPT !.approved = TRUE] ELSE onHead
       /\ approver' = IF a = "approved" THEN p ELSE approver
  /\ UNCHANGED <<in, runHead, maxRisk, reviewer, merged>>

(* GitHub refuses the merge when the head isn't the SHA the merger names. A refused merge *)
(* and a reply without merged take the same transition, so "absent" stands for both.   *)
MergerReplies ==
  /\ pc = "merge"
  /\ \E m \in IF runHead = "pr" THEN {"true", "absent"} ELSE {"absent"} :
       /\ Finish("merge", [o EXCEPT !.merged = m])
       /\ merged' = IF m = "true" THEN <<onHead>> ELSE merged
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

StuckAnswered ==
  /\ pc = "stuck"
  /\ \E a \in Answers : Answer("stuck", a, [o EXCEPT !.stuck = a])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

(* The person who took over may push commits. *)
HandoffAnswered ==
  /\ pc = "handoff"
  /\ \E a \in Answers, pushed \in BOOLEAN :
       /\ Answer("handoff", a, [o EXCEPT !.handoff = a])
       /\ runHead' = IF pushed /\ runHead = "pr" THEN "stale" ELSE runHead
       /\ onHead' = IF pushed THEN NewHead ELSE onHead
       /\ reviewer' = IF pushed THEN "none" ELSE reviewer
  /\ UNCHANGED <<in, maxRisk, approver, merged>>

(* A person pushes to the pull request while the merge gate is open. A push while the run *)
(* waits on CI or a review has the same effect on what passed on the head.               *)
PersonPushes ==
  /\ pc = "approve"
  /\ runHead = "pr"
  /\ runHead' = "stale"
  /\ onHead' = NewHead
  /\ reviewer' = "none"
  /\ UNCHANGED <<pc, visits, why, stuckWhy, in, o, maxRisk, approver, merged>>

(* A failed agent call fails the run once its retries, if any, have failed too. *)
AgentFails ==
  /\ pc \in AgentStages
  /\ pc = "implement" => Eval(Setting("implement", "if"), o, visits) = "T"
  /\ Fail("AgentFailed")
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer, merged>>

Done == pc \in {"end", "failed"} /\ UNCHANGED vars

Next ==
  \/ IntakeReplies \/ SpecWritten \/ PlanAnswered \/ ImplementPushes \/ ImplementSkipped
  \/ PrHeadReplies \/ CiHasNoHead \/ CiConcludes \/ CiTimesOut \/ ReviewReplies \/ AdversaryReplies
  \/ IndependentReviewAnswered \/ MergeGateAnswered \/ MergerReplies \/ StuckAnswered
  \/ HandoffAnswered \/ PersonPushes \/ AgentFails \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

RiskEver == IF in.risk # "" THEN in.risk ELSE Max(o.intakeRisk, maxRisk)

Range(f) == {f[i] : i \in DOMAIN f}

(* Rules *)
MergeOnApprovedHead == \A m \in Range(merged) : m.approved
MergeOnCheckedHead == \A m \in Range(merged) : m.ci
HighRiskGetsBothReviews == \A m \in Range(merged) : RiskEver = "high" => m.adv /\ m.ind
MediumRiskGetsAdversary == \A m \in Range(merged) : RiskEver \in {"medium", "high"} => m.adv
SeparationOfDuties == \A m \in Range(merged) : m.ind => reviewer # approver
(* The reply or count that sent the run to stuck shows a cap, a CI result the coder can't *)
(* fix, a reply the graph can't read, or a merge GitHub refused.                          *)
StuckOnlyForCause ==
  pc = "stuck" =>
    LET s == stuckWhy[1]
        x == stuckWhy[2]
    IN \/ s = "intake" /\ "absent" \in {x[1], x[2], x[3]}
       \/ s = "plan_approval" /\ ~x[1] /\ visits["plan_approval"] >= 3
       \/ s = "implement" /\ visits["implement"] > 5
       \/ s = "pr_head" /\ x[1] = "absent"
       \/ s = "ci" /\ (x[1] = "timed_out" \/ x[2] = "other")
       \/ s = "review" /\ (x[1] \notin {"approve", "changes", "needs_human"} \/ x[2] = "absent")
       \/ s = "adversarial_review" /\ x[1] \notin {"approve", "changes", "needs_human"}
       \/ s = "merge" /\ x[1] # "true"
CiWaitsOnPrHead == [][pc # "ci" /\ pc' = "ci" => runHead' = "pr"]_vars
VisitsBounded == \A s \in Stages : visits[s] <= MaxV(s)
NoVisitCapFailure == why # "MaxVisitsExceeded"
NoExpressionError == why # "ExpressionError"
(* Every step before the run ends uses a visit or moves the PR's head, and both are bounded. *)
EveryStepUsesAVisit ==
  [][pc \notin {"end", "failed"} =>
       \/ pc' \in {"end", "failed"}
       \/ \E s \in Stages : visits'[s] = visits[s] + 1
       \/ runHead = "pr" /\ runHead' = "stale"]_vars
ResumeReadsTheHead ==
  [][pc = "handoff" /\ pc' \notin {"handoff", "end", "failed"} =>
       pc' = "pr_head" \/ (pc' = "implement" /\ visits["implement"] = 0)]_vars

(* For the check in IssueToMerge.cfg. The rules it checks read only these variables, and the *)
(* others never change a step, so states that agree on them have the same future. CI stops    *)
(* exploring after the first take-over to stay under its timeout; README.md has the full run. *)
Routing == <<pc, visits, why, stuckWhy, in, o, runHead, onHead, maxRisk, merged>>
AtMostOneTakeOver == visits["handoff"] <= 1
=============================================================================
