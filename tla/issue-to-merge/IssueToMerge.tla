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
    <<"intake", "!steps.intake.output.data.actionable", "end">>,
    <<"intake", "input.alignment == 'high' || (input.alignment == '' && steps.intake.output.data.alignment == 'high')", "spec">>,
    <<"intake", "", "implement">>,
    <<"spec", "", "plan_approval">>,
    <<"plan_approval", "steps.plan_approval.output.approved", "implement">>,
    <<"plan_approval", "steps.plan_approval.visits >= 3", "stuck">>,
    <<"plan_approval", "", "spec">>,
    <<"implement", "steps.implement.visits > 5", "stuck">>,
    <<"implement", "", "ci">>,
    <<"ci", "steps.ci.status == 'timed_out'", "stuck">>,
    <<"ci", "steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']", "review">>,
    <<"ci", "steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']", "implement">>,
    <<"ci", "", "stuck">>,
    <<"review", "steps.review.output.data.verdict == 'changes' && steps.review.visits < 3", "implement">>,
    <<"review", "steps.review.output.data.verdict == 'needs_human' || input.needsHuman", "independent_review">>,
    <<"review", "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes'])", "stuck">>,
    <<"review", "input.risk in ['medium', 'high'] || (input.risk == '' && (steps.intake.output.data.risk in ['medium', 'high'] || steps.review.output.data.risk in ['medium', 'high']))", "adversarial_review">>,
    <<"review", "", "approve">>,
    <<"adversarial_review", "steps.adversarial_review.output.data.verdict == 'changes'", "implement">>,
    <<"adversarial_review", "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])", "stuck">>,
    <<"adversarial_review", "steps.adversarial_review.output.data.verdict == 'needs_human' || input.risk == 'high' || (input.risk == '' && (steps.intake.output.data.risk == 'high' || steps.review.output.data.risk == 'high'))", "independent_review">>,
    <<"adversarial_review", "", "approve">>,
    <<"independent_review", "steps.independent_review.output.approved", "approve">>,
    <<"independent_review", "", "implement">>,
    <<"approve", "steps.approve.output.approved", "merge">>,
    <<"approve", "", "implement">>,
    <<"merge", "", "end">>,
    <<"stuck", "steps.stuck.output.approved", "handoff">>,
    <<"stuck", "", "end">>,
    <<"handoff", "steps.handoff.output.approved", "ci">>,
    <<"handoff", "", "end">>
  >>

Settings == <<
    <<"", "start", "intake">>,
    <<"policy:maintainers", "groups", "maintainers">>,
    <<"policy:maintainers", "deadline", "72h">>,
    <<"policy:reviewers", "groups", "reviewers">>,
    <<"policy:reviewers", "deadline", "72h">>,
    <<"intake", "kind", "agent">>,
    <<"intake", "policy", "maintainers">>,
    <<"intake", "data.issue", "${{ input.issue }}">>,
    <<"spec", "kind", "agent">>,
    <<"plan_approval", "kind", "approval">>,
    <<"plan_approval", "policy", "maintainers">>,
    <<"plan_approval", "onReject", "continue">>,
    <<"implement", "kind", "agent">>,
    <<"implement", "if", "steps.implement.visits <= 5">>,
    <<"implement", "maxVisits", "6">>,
    <<"ci", "kind", "waitEvent">>,
    <<"ci", "timeout", "2h">>,
    <<"ci", "correlation", "${{ input.repo + '@' + steps.implement.output.data.headSha }}">>,
    <<"ci", "filter", "event.type == 'workflow_run.completed' && event.data.workflow_run.name == input.ciWorkflow">>,
    <<"ci", "onTimeout", "continue">>,
    <<"review", "kind", "agent">>,
    <<"review", "data.acceptanceCriteria", "${{ input.issue.acceptanceCriteria }}">>,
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
    <<"stuck", "policy", "maintainers">>,
    <<"stuck", "onReject", "continue">>,
    <<"handoff", "kind", "approval">>,
    <<"handoff", "policy", "maintainers">>,
    <<"handoff", "onReject", "continue">>
  >>

Stages == {Transitions[i][1] : i \in 1..Len(Transitions)}

Setting(s, k) == LET m == {i \in 1..Len(Settings) : Settings[i][1] = s /\ Settings[i][2] = k}
                 IN IF m = {} THEN "" ELSE Settings[CHOOSE i \in m : TRUE][3]

Numbers == [n \in {"6"} |-> 6]
MaxV(s) == IF Setting(s, "maxVisits") = "" THEN DefaultMaxVisits ELSE Numbers[Setting(s, "maxVisits")]

AgentStages == {s \in Stages : Setting(s, "kind") = "agent"}

(* A missed deadline rejects the task unless the stage's policy sets onDeadline: fail. *)
FailsOnDeadline(s) ==
  CASE Setting("policy:" \o Setting(s, "policy"), "onDeadline") \in {"", "reject"} -> FALSE
    [] Setting("policy:" \o Setting(s, "policy"), "onDeadline") = "fail" -> TRUE

(* The stage whose reply ci's correlation reads the commit from. *)
CiHeadFrom ==
  CASE Setting("ci", "correlation") = "${{ input.repo + '@' + steps.implement.output.data.headSha }}" -> "implement"

(* "absent" is a key the reply left out. *)
Risks == {"low", "medium", "high"}
Verdicts == {"approve", "changes", "needs_human", "other", "absent"}
Answers == {"approved", "rejected", "missed"}

VARIABLES
  pc,         \* the current stage, "end" or "failed"
  visits,     \* steps.<stage>.visits
  why,        \* why the run failed
  stuckWhy,   \* the stage that last sent the run to stuck, and its reply
  in,         \* the run's risk label and needsHuman
  o,          \* the latest outputs a later stage reads
  runHead,    \* the commit steps.implement.output.data.headSha names: "pr" is the PR's head, "stale" an older one, "none" empty
  onHead,     \* what passed on the PR's current head
  maxRisk,    \* the highest risk any review visit returned
  approver,   \* who last approved the merge gate
  reviewer    \* who last approved independent_review

vars == <<pc, visits, why, stuckWhy, in, o, runHead, onHead, maxRisk, approver, reviewer>>

NewHead == [ci |-> FALSE, adv |-> FALSE, ind |-> FALSE, approved |-> FALSE]

(* CEL's error-absorbing || and &&, over "T", "F" and "E" (an error). *)
B(x) == IF x THEN "T" ELSE "F"
Or(a, b) == IF a = "T" \/ b = "T" THEN "T" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "F"
And(a, b) == IF a = "F" \/ b = "F" THEN "F" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "T"
Not(a) == IF a = "E" THEN "E" ELSE B(a = "F")
(* == and in on a missing key are errors. *)
Eq(v, c) == IF v = "absent" THEN "E" ELSE B(v = c)
In(v, S) == IF v = "absent" THEN "E" ELSE B(v \in S)

Eval(w, x, v) ==
  CASE w = "" -> "T"
    [] w = "!steps.intake.output.data.actionable" -> Not(Eq(x.actionable, "true"))
    [] w = "input.alignment == 'high' || (input.alignment == '' && steps.intake.output.data.alignment == 'high')" ->
         Or(B(x.alignLabel = "high"), And(B(x.alignLabel = ""), Eq(x.intakeAlign, "high")))
    [] w = "steps.plan_approval.output.approved" -> B(x.plan = "approved")
    [] w = "steps.plan_approval.visits >= 3" -> B(v["plan_approval"] >= 3)
    [] w = "steps.implement.visits <= 5" -> B(v["implement"] <= 5)
    [] w = "steps.implement.visits > 5" -> B(v["implement"] > 5)
    [] w = "steps.ci.status == 'timed_out'" -> B(x.ciStatus = "timed_out")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']" -> B(x.ciConcl = "success")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']" -> B(x.ciConcl = "failure")
    [] w = "steps.review.output.data.verdict == 'changes' && steps.review.visits < 3" ->
         And(Eq(x.review, "changes"), B(v["review"] < 3))
    [] w = "steps.review.output.data.verdict == 'needs_human' || input.needsHuman" ->
         Or(Eq(x.review, "needs_human"), B(in.needsHuman))
    [] w = "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes'])" ->
         Not(And(B(x.review # "absent"), In(x.review, {"approve", "changes"})))
    [] w = "input.risk in ['medium', 'high'] || (input.risk == '' && (steps.intake.output.data.risk in ['medium', 'high'] || steps.review.output.data.risk in ['medium', 'high']))" ->
         Or(B(in.risk \in {"medium", "high"}),
            And(B(in.risk = ""), Or(In(x.intakeRisk, {"medium", "high"}), In(x.reviewRisk, {"medium", "high"}))))
    [] w = "steps.adversarial_review.output.data.verdict == 'changes'" -> Eq(x.adv, "changes")
    [] w = "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])" ->
         Not(And(B(x.adv # "absent"), In(x.adv, {"approve", "changes", "needs_human"})))
    [] w = "steps.adversarial_review.output.data.verdict == 'needs_human' || input.risk == 'high' || (input.risk == '' && (steps.intake.output.data.risk == 'high' || steps.review.output.data.risk == 'high'))" ->
         Or(Eq(x.adv, "needs_human"),
            Or(B(in.risk = "high"),
               And(B(in.risk = ""), Or(Eq(x.intakeRisk, "high"), Eq(x.reviewRisk, "high")))))
    [] w = "steps.independent_review.output.approved" -> B(x.ind = "approved")
    [] w = "steps.approve.output.approved" -> B(x.approve = "approved")
    [] w = "steps.stuck.output.approved" -> B(x.stuck = "approved")
    [] w = "steps.handoff.output.approved" -> B(x.handoff = "approved")

(* The first transition of s whose when isn't false. *)
Route(s, x, v) ==
  LET ts == SelectSeq(Transitions, LAMBDA t : t[1] = s)
      i == CHOOSE i \in 1..Len(ts) : Eval(ts[i][2], x, v) # "F" /\ \A j \in 1..(i - 1) : Eval(ts[j][2], x, v) = "F"
  IN IF Eval(ts[i][2], x, v) = "E" THEN <<s, ts[i][2], "error">> ELSE ts[i]

Blank == [alignLabel |-> "", actionable |-> "absent", intakeRisk |-> "absent", intakeAlign |-> "absent", plan |-> "none",
          ciStatus |-> "none", ciConcl |-> "none", review |-> "absent", reviewRisk |-> "absent",
          adv |-> "absent", ind |-> "none", approve |-> "none", stuck |-> "none", handoff |-> "none"]

Go(s, x, t) ==
  /\ stuckWhy' = IF t[3] = "stuck" THEN [stage |-> s, reply |-> x] ELSE [stage |-> "", reply |-> Blank]
  /\ CASE t[3] = "error" -> pc' = "failed" /\ why' = "ExpressionError" /\ UNCHANGED visits
       [] t[3] = "end" -> pc' = "end" /\ UNCHANGED <<why, visits>>
       [] visits[t[3]] >= MaxV(t[3]) -> pc' = "failed" /\ why' = "MaxVisitsExceeded" /\ UNCHANGED visits
       [] OTHER -> pc' = t[3] /\ visits' = [visits EXCEPT ![t[3]] = @ + 1] /\ UNCHANGED why

(* Only intake's and review's risk are read after their own next, so o keeps only those. *)
Finish(s, x) == o' = [Blank EXCEPT !.intakeRisk = x.intakeRisk, !.reviewRisk = x.reviewRisk] /\ Go(s, x, Route(s, x, visits))

Fail(w) == pc' = "failed" /\ why' = w /\ UNCHANGED <<visits, stuckWhy, o>>

(* A gate's answer. A missed deadline is a rejection unless the policy fails the step. *)
Answer(s, a, x) == IF a = "missed" /\ FailsOnDeadline(s) THEN Fail("DeadlineMissed") ELSE Finish(s, x)

Init ==
  /\ pc = Setting("", "start")
  /\ visits = [s \in Stages |-> IF s = Setting("", "start") THEN 1 ELSE 0]
  /\ why = ""
  /\ stuckWhy = [stage |-> "", reply |-> Blank]
  /\ in \in [risk : {""} \cup Risks, needsHuman : BOOLEAN]
  /\ o = Blank
  /\ runHead = "none"
  /\ onHead = NewHead
  /\ maxRisk = "low"
  /\ approver = "none"
  /\ reviewer = "none"

Max(a, b) == IF a = "high" \/ b = "high" THEN "high" ELSE IF a = "medium" \/ b = "medium" THEN "medium" ELSE "low"

IntakeReplies ==
  /\ pc = "intake"
  \* Only intake reads input.alignment, so the label is chosen here.
  /\ \E label \in {"", "low", "high"}, a \in {"true", "false", "absent"}, r \in Risks \cup {"absent"},
        al \in {"low", "high", "absent"} :
       Finish("intake", [o EXCEPT !.alignLabel = label, !.actionable = a, !.intakeRisk = r, !.intakeAlign = al])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

SpecWritten ==
  /\ pc = "spec"
  /\ Finish("spec", o)
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

PlanAnswered ==
  /\ pc = "plan_approval"
  /\ \E a \in Answers : Answer("plan_approval", a, [o EXCEPT !.plan = a])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

ImplementPushes ==
  /\ pc = "implement"
  /\ Eval(Setting("implement", "if"), o, visits) = "T"
  /\ runHead' = "pr"
  /\ onHead' = NewHead
  /\ reviewer' = "none"
  /\ Finish("implement", o)
  /\ UNCHANGED <<in, maxRisk, approver>>

(* A skipped visit leaves the stage's output empty. *)
ImplementSkipped ==
  /\ pc = "implement"
  /\ Eval(Setting("implement", "if"), o, visits) = "F"
  /\ runHead' = "none"
  /\ Finish("implement", o)
  /\ UNCHANGED <<in, onHead, maxRisk, approver, reviewer>>

CiHasNoHead ==
  /\ pc = "ci"
  /\ CiHeadFrom = "implement"
  /\ runHead = "none"
  /\ Fail("ExpressionError")
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

(* The wait skips events an earlier visit took, by event ID. A re-run of CI on the same *)
(* commit sends a new event, so any visit can see a conclusion.                        *)
CiConcludes ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ \E c \in {"success", "failure", "other"} :
       /\ Finish("ci", [o EXCEPT !.ciStatus = "done", !.ciConcl = c])
       /\ onHead' = IF c = "success" /\ runHead = "pr" THEN [onHead EXCEPT !.ci = TRUE] ELSE onHead
  /\ UNCHANGED <<in, runHead, maxRisk, approver, reviewer>>

CiTimesOut ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ Finish("ci", [o EXCEPT !.ciStatus = "timed_out", !.ciConcl = "none"])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

ReviewReplies ==
  /\ pc = "review"
  /\ \E vd \in Verdicts, r \in Risks \cup {"absent"} :
       /\ Finish("review", [o EXCEPT !.review = vd, !.reviewRisk = r])
       /\ maxRisk' = Max(maxRisk, r)
  /\ UNCHANGED <<in, runHead, onHead, approver, reviewer>>

AdversaryReplies ==
  /\ pc = "adversarial_review"
  /\ \E vd \in Verdicts :
       /\ Finish("adversarial_review", [o EXCEPT !.adv = vd])
       /\ onHead' = IF vd \in {"approve", "needs_human"} THEN [onHead EXCEPT !.adv = TRUE] ELSE onHead
  /\ UNCHANGED <<in, runHead, maxRisk, approver, reviewer>>

IndependentReviewAnswered ==
  /\ pc = "independent_review"
  /\ \E a \in Answers, p \in People :
       /\ Answer("independent_review", a, [o EXCEPT !.ind = a])
       /\ onHead' = IF a = "approved" THEN [onHead EXCEPT !.ind = TRUE] ELSE onHead
       /\ reviewer' = IF a = "approved" THEN p ELSE reviewer
  /\ UNCHANGED <<in, runHead, maxRisk, approver>>

MergeGateAnswered ==
  /\ pc = "approve"
  /\ \E a \in Answers, p \in People :
       /\ Answer("approve", a, [o EXCEPT !.approve = a])
       /\ onHead' = IF a = "approved" THEN [onHead EXCEPT !.approved = TRUE] ELSE onHead
       /\ approver' = IF a = "approved" THEN p ELSE approver
  /\ UNCHANGED <<in, runHead, maxRisk, reviewer>>

Merged ==
  /\ pc = "merge"
  /\ Finish("merge", o)
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

StuckAnswered ==
  /\ pc = "stuck"
  /\ \E a \in Answers : Answer("stuck", a, [o EXCEPT !.stuck = a])
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

(* The person who took over may push commits the run doesn't hear about. *)
HandoffAnswered ==
  /\ pc = "handoff"
  /\ \E a \in Answers, pushed \in BOOLEAN :
       /\ Answer("handoff", a, [o EXCEPT !.handoff = a])
       /\ runHead' = IF pushed /\ runHead = "pr" THEN "stale" ELSE runHead
       /\ onHead' = IF pushed THEN NewHead ELSE onHead
       /\ reviewer' = IF pushed THEN "none" ELSE reviewer
  /\ UNCHANGED <<in, maxRisk, approver>>

(* A failed agent call fails the run once its retries, if any, have failed too. *)
AgentFails ==
  /\ pc \in AgentStages
  /\ pc = "implement" => Eval(Setting("implement", "if"), o, visits) = "T"
  /\ Fail("AgentFailed")
  /\ UNCHANGED <<in, runHead, onHead, maxRisk, approver, reviewer>>

Done == pc \in {"end", "failed"} /\ UNCHANGED vars

Next ==
  \/ IntakeReplies \/ SpecWritten \/ PlanAnswered \/ ImplementPushes \/ ImplementSkipped
  \/ CiHasNoHead \/ CiConcludes \/ CiTimesOut \/ ReviewReplies \/ AdversaryReplies
  \/ IndependentReviewAnswered \/ MergeGateAnswered \/ Merged \/ StuckAnswered
  \/ HandoffAnswered \/ AgentFails \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

RiskEver == IF in.risk # "" THEN in.risk ELSE Max(o.intakeRisk, maxRisk)

(* Rules *)
MergeOnApprovedHead == pc = "merge" => onHead.approved
MergeOnCheckedHead == pc = "merge" => onHead.ci
HighRiskGetsBothReviews == pc = "approve" /\ RiskEver = "high" => onHead.adv /\ onHead.ind
MediumRiskGetsAdversary == pc = "approve" /\ RiskEver \in {"medium", "high"} => onHead.adv
SeparationOfDuties == pc = "merge" /\ onHead.ind => reviewer # approver
(* The reply or count that sent the run to stuck shows a cap, a CI result the coder can't *)
(* fix, or a verdict the graph doesn't know.                                              *)
StuckOnlyForCause ==
  pc = "stuck" =>
    LET s == stuckWhy.stage
        x == stuckWhy.reply
    IN \/ s = "plan_approval" /\ x.plan # "approved" /\ visits["plan_approval"] >= 3
       \/ s = "implement" /\ visits["implement"] > 5
       \/ s = "ci" /\ (x.ciStatus = "timed_out" \/ x.ciConcl = "other")
       \/ s = "review" /\ x.review \notin {"approve", "changes", "needs_human"}
       \/ s = "adversarial_review" /\ x.adv \notin {"approve", "changes", "needs_human"}
CiWaitsOnPrHead == pc = "ci" => runHead = "pr"
VisitsBounded == \A s \in Stages : visits[s] <= MaxV(s)
NoVisitCapFailure == why # "MaxVisitsExceeded"
NoExpressionError == why # "ExpressionError"
(* Every step before the run ends uses a visit, and visits stop at maxVisits, so every run ends. *)
EveryStepUsesAVisit ==
  [][pc \notin {"end", "failed"} => pc' \in {"end", "failed"} \/ \E s \in Stages : visits'[s] = visits[s] + 1]_vars
ResumeGoesToCi == [][pc = "handoff" /\ pc' \notin {"handoff", "end"} => pc' \in {"ci", "failed"}]_vars

(* For the check in IssueToMerge.cfg. The rules it checks read only these variables, and the *)
(* others never change a step, so states that agree on them have the same future.            *)
Routing == <<pc, visits, why, stuckWhy, in, o, runHead, onHead.approved>>
AtMostOneTakeOver == visits["handoff"] <= 1
=============================================================================
