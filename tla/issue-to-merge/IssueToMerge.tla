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
    <<"plan_approval", "onReject", "continue">>,
    <<"implement", "if", "steps.implement.visits <= 5">>,
    <<"implement", "maxVisits", "6">>,
    <<"ci", "timeout", "2h">>,
    <<"ci", "onTimeout", "continue">>,
    <<"independent_review", "onReject", "continue">>,
    <<"approve", "onReject", "continue">>,
    <<"stuck", "onReject", "continue">>,
    <<"handoff", "onReject", "continue">>
  >>

Stages == {Transitions[i][1] : i \in 1..Len(Transitions)}

Setting(s, k) == LET m == {i \in 1..Len(Settings) : Settings[i][1] = s /\ Settings[i][2] = k}
                 IN IF m = {} THEN "" ELSE Settings[CHOOSE i \in m : TRUE][3]

Numbers == [n \in {"6"} |-> 6]
MaxV(s) == IF Setting(s, "maxVisits") = "" THEN DefaultMaxVisits ELSE Numbers[Setting(s, "maxVisits")]

Risks == {"low", "medium", "high"}
Verdicts == {"approve", "changes", "needs_human", "none"}
Answers == {"approved", "rejected", "missed"}
AgentStages == {"intake", "spec", "implement", "review", "adversarial_review", "merge"}

VARIABLES
  pc,         \* the current stage, "end" or "failed"
  visits,     \* steps.<stage>.visits
  why,        \* why the run failed
  stuckWhy,   \* the transition that last entered stuck
  in,         \* the run's risk label and needsHuman
  o,          \* the latest outputs a later stage reads
  runHead,    \* the commit steps.implement.output.data.headSha names: "pr" is the PR's head, "stale" an older one, "none" empty
  consumed,   \* an earlier ci visit took runHead's CI event
  onHead,     \* what passed on the PR's current head
  maxRisk,    \* the highest risk any review visit returned
  approver,   \* who last approved the merge gate
  reviewer    \* who last approved independent_review

vars == <<pc, visits, why, stuckWhy, in, o, runHead, consumed, onHead, maxRisk, approver, reviewer>>

NewHead == [ci |-> FALSE, adv |-> FALSE, ind |-> FALSE, approved |-> FALSE]

(* CEL's error-absorbing || and &&, over "T", "F" and "E" (an error). *)
B(x) == IF x THEN "T" ELSE "F"
Or(a, b) == IF a = "T" \/ b = "T" THEN "T" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "F"
And(a, b) == IF a = "F" \/ b = "F" THEN "F" ELSE IF a = "E" \/ b = "E" THEN "E" ELSE "T"
RiskIn(r, S) == IF r = "absent" THEN "E" ELSE B(r \in S)

Eval(w, x, v) ==
  CASE w = "" -> "T"
    [] w = "!steps.intake.output.data.actionable" -> B(~x.actionable)
    [] w = "input.alignment == 'high' || (input.alignment == '' && steps.intake.output.data.alignment == 'high')" ->
         B(x.alignLabel = "high" \/ (x.alignLabel = "" /\ x.intakeAlign = "high"))
    [] w = "steps.plan_approval.output.approved" -> B(x.plan = "approved")
    [] w = "steps.plan_approval.visits >= 3" -> B(v["plan_approval"] >= 3)
    [] w = "steps.implement.visits <= 5" -> B(v["implement"] <= 5)
    [] w = "steps.implement.visits > 5" -> B(v["implement"] > 5)
    [] w = "steps.ci.status == 'timed_out'" -> B(x.ciStatus = "timed_out")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']" -> B(x.ciConcl = "success")
    [] w = "steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']" -> B(x.ciConcl = "failure")
    [] w = "steps.review.output.data.verdict == 'changes' && steps.review.visits < 3" ->
         B(x.review = "changes" /\ v["review"] < 3)
    [] w = "steps.review.output.data.verdict == 'needs_human' || input.needsHuman" ->
         B(x.review = "needs_human" \/ in.needsHuman)
    [] w = "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes'])" ->
         B(x.review \notin {"approve", "changes"})
    [] w = "input.risk in ['medium', 'high'] || (input.risk == '' && (steps.intake.output.data.risk in ['medium', 'high'] || steps.review.output.data.risk in ['medium', 'high']))" ->
         Or(B(in.risk \in {"medium", "high"}),
            And(B(in.risk = ""), Or(B(x.intakeRisk \in {"medium", "high"}), RiskIn(x.reviewRisk, {"medium", "high"}))))
    [] w = "steps.adversarial_review.output.data.verdict == 'changes'" -> B(x.adv = "changes")
    [] w = "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])" ->
         B(x.adv = "none")
    [] w = "steps.adversarial_review.output.data.verdict == 'needs_human' || input.risk == 'high' || (input.risk == '' && (steps.intake.output.data.risk == 'high' || steps.review.output.data.risk == 'high'))" ->
         Or(B(x.adv = "needs_human"),
            Or(B(in.risk = "high"),
               And(B(in.risk = ""), Or(B(x.intakeRisk = "high"), RiskIn(x.reviewRisk, {"high"})))))
    [] w = "steps.independent_review.output.approved" -> B(x.ind = "approved")
    [] w = "steps.approve.output.approved" -> B(x.approve = "approved")
    [] w = "steps.stuck.output.approved" -> B(x.stuck = "approved")
    [] w = "steps.handoff.output.approved" -> B(x.handoff = "approved")

(* The first transition of s whose when isn't false. *)
Route(s, x, v) ==
  LET ts == SelectSeq(Transitions, LAMBDA t : t[1] = s)
      i == CHOOSE i \in 1..Len(ts) : Eval(ts[i][2], x, v) # "F" /\ \A j \in 1..(i - 1) : Eval(ts[j][2], x, v) = "F"
  IN IF Eval(ts[i][2], x, v) = "E" THEN <<s, ts[i][2], "error">> ELSE ts[i]

Blank == [alignLabel |-> "", actionable |-> FALSE, intakeRisk |-> "low", intakeAlign |-> "low", plan |-> "none",
          ciStatus |-> "none", ciConcl |-> "none", review |-> "none", reviewRisk |-> "absent",
          adv |-> "none", ind |-> "none", approve |-> "none", stuck |-> "none", handoff |-> "none"]

Go(t) ==
  /\ stuckWhy' = IF t[3] = "stuck" THEN <<t[1], t[2]>> ELSE <<"", "">>
  /\ CASE t[3] = "error" -> pc' = "failed" /\ why' = "ExpressionError" /\ UNCHANGED visits
       [] t[3] = "end" -> pc' = "end" /\ UNCHANGED <<why, visits>>
       [] visits[t[3]] >= MaxV(t[3]) -> pc' = "failed" /\ why' = "MaxVisitsExceeded" /\ UNCHANGED visits
       [] OTHER -> pc' = t[3] /\ visits' = [visits EXCEPT ![t[3]] = @ + 1] /\ UNCHANGED why

(* Only intake's and review's risk are read after their own next, so o keeps only those. *)
Finish(s, x) == o' = [Blank EXCEPT !.intakeRisk = x.intakeRisk, !.reviewRisk = x.reviewRisk] /\ Go(Route(s, x, visits))

Init ==
  /\ pc = Setting("", "start")
  /\ visits = [s \in Stages |-> IF s = Setting("", "start") THEN 1 ELSE 0]
  /\ why = ""
  /\ stuckWhy = <<"", "">>
  /\ in \in [risk : {""} \cup Risks, needsHuman : BOOLEAN]
  /\ o = Blank
  /\ runHead = "none"
  /\ consumed = FALSE
  /\ onHead = NewHead
  /\ maxRisk = "low"
  /\ approver = "none"
  /\ reviewer = "none"

Max(a, b) == IF a = "high" \/ b = "high" THEN "high" ELSE IF a = "medium" \/ b = "medium" THEN "medium" ELSE "low"

IntakeReplies ==
  /\ pc = "intake"
  \* Only intake reads input.alignment, so the label is chosen here.
  /\ \E label \in {"", "low", "high"}, a \in BOOLEAN, r \in Risks, al \in {"low", "high"} :
       Finish("intake", [o EXCEPT !.alignLabel = label, !.actionable = a, !.intakeRisk = r, !.intakeAlign = al])
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

SpecWritten ==
  /\ pc = "spec"
  /\ Finish("spec", o)
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

PlanAnswered ==
  /\ pc = "plan_approval"
  /\ \E a \in Answers : Finish("plan_approval", [o EXCEPT !.plan = a])
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

ImplementPushes ==
  /\ pc = "implement"
  /\ Eval(Setting("implement", "if"), o, visits) = "T"
  /\ runHead' = "pr"
  /\ consumed' = FALSE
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
  /\ UNCHANGED <<in, consumed, onHead, maxRisk, approver, reviewer>>

(* The correlation template reads steps.implement.output.data.headSha. *)
CiHasNoHead ==
  /\ pc = "ci"
  /\ runHead = "none"
  /\ pc' = "failed"
  /\ why' = "ExpressionError"
  /\ UNCHANGED <<visits, stuckWhy, in, o, runHead, consumed, onHead, maxRisk, approver, reviewer>>

(* A wait never takes an event an earlier visit took, so a consumed head can only time out. *)
CiConcludes ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ ~consumed
  /\ \E c \in {"success", "failure", "other"} :
       /\ Finish("ci", [o EXCEPT !.ciStatus = "done", !.ciConcl = c])
       /\ onHead' = IF c = "success" /\ runHead = "pr" THEN [onHead EXCEPT !.ci = TRUE] ELSE onHead
  /\ consumed' = TRUE
  /\ UNCHANGED <<in, runHead, maxRisk, approver, reviewer>>

CiTimesOut ==
  /\ pc = "ci"
  /\ runHead # "none"
  /\ Finish("ci", [o EXCEPT !.ciStatus = "timed_out", !.ciConcl = "none"])
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

ReviewReplies ==
  /\ pc = "review"
  /\ \E vd \in Verdicts, r \in Risks \cup {"absent"} :
       /\ Finish("review", [o EXCEPT !.review = vd, !.reviewRisk = r])
       /\ maxRisk' = IF r = "absent" THEN maxRisk ELSE Max(maxRisk, r)
  /\ UNCHANGED <<in, runHead, consumed, onHead, approver, reviewer>>

AdversaryReplies ==
  /\ pc = "adversarial_review"
  /\ \E vd \in Verdicts :
       /\ Finish("adversarial_review", [o EXCEPT !.adv = vd])
       /\ onHead' = IF vd \in {"approve", "needs_human"} THEN [onHead EXCEPT !.adv = TRUE] ELSE onHead
  /\ UNCHANGED <<in, runHead, consumed, maxRisk, approver, reviewer>>

IndependentReviewAnswered ==
  /\ pc = "independent_review"
  /\ \E a \in Answers, p \in People :
       /\ Finish("independent_review", [o EXCEPT !.ind = a])
       /\ onHead' = IF a = "approved" THEN [onHead EXCEPT !.ind = TRUE] ELSE onHead
       /\ reviewer' = IF a = "approved" THEN p ELSE reviewer
  /\ UNCHANGED <<in, runHead, consumed, maxRisk, approver>>

MergeGateAnswered ==
  /\ pc = "approve"
  /\ \E a \in Answers, p \in People :
       /\ Finish("approve", [o EXCEPT !.approve = a])
       /\ onHead' = IF a = "approved" THEN [onHead EXCEPT !.approved = TRUE] ELSE onHead
       /\ approver' = IF a = "approved" THEN p ELSE approver
  /\ UNCHANGED <<in, runHead, consumed, maxRisk, reviewer>>

Merged ==
  /\ pc = "merge"
  /\ Finish("merge", o)
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

StuckAnswered ==
  /\ pc = "stuck"
  /\ \E a \in Answers : Finish("stuck", [o EXCEPT !.stuck = a])
  /\ UNCHANGED <<in, runHead, consumed, onHead, maxRisk, approver, reviewer>>

(* The person who took over may push commits the run doesn't hear about. *)
HandoffAnswered ==
  /\ pc = "handoff"
  /\ \E a \in Answers, pushed \in BOOLEAN :
       /\ Finish("handoff", [o EXCEPT !.handoff = a])
       /\ runHead' = IF pushed /\ runHead = "pr" THEN "stale" ELSE runHead
       /\ onHead' = IF pushed THEN NewHead ELSE onHead
       /\ reviewer' = IF pushed THEN "none" ELSE reviewer
  /\ UNCHANGED <<in, consumed, maxRisk, approver>>

(* No stage sets retry, so a failed agent call fails the run. *)
AgentFails ==
  /\ pc \in AgentStages
  /\ pc = "implement" => Eval(Setting("implement", "if"), o, visits) = "T"
  /\ pc' = "failed"
  /\ why' = "AgentFailed"
  /\ UNCHANGED <<visits, stuckWhy, in, o, runHead, consumed, onHead, maxRisk, approver, reviewer>>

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
StuckOnlyForCause ==
  pc = "stuck" => stuckWhy \in {
    <<"plan_approval", "steps.plan_approval.visits >= 3">>,
    <<"implement", "steps.implement.visits > 5">>,
    <<"ci", "steps.ci.status == 'timed_out'">>,
    <<"ci", "">>,
    <<"review", "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes'])">>,
    <<"adversarial_review", "!(has(steps.adversarial_review.output.data.verdict) && steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])">>}
CiWaitsOnPrHead == pc = "ci" => runHead = "pr"
NoVisitCapFailure == why # "MaxVisitsExceeded"
NoExpressionError == why # "ExpressionError"
(* Every step before the run ends uses a visit, and visits stop at maxVisits, so every run ends. *)
EveryStepUsesAVisit ==
  [][pc \notin {"end", "failed"} => pc' \in {"end", "failed"} \/ \E s \in Stages : visits'[s] = visits[s] + 1]_vars
ResumeGoesToCi == [][pc = "handoff" /\ pc' \notin {"handoff", "end"} => pc' \in {"ci", "failed"}]_vars

(* For the check in IssueToMerge.cfg. The rules it checks read only these variables, and the *)
(* others never change a step, so states that agree on them have the same future.            *)
Routing == <<pc, visits, why, stuckWhy, in, o, runHead, consumed, onHead.approved>>
AtMostOneTakeOver == visits["handoff"] <= 1
=============================================================================
