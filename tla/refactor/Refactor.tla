----------------------------- MODULE Refactor ------------------------------
(***************************************************************************)
(* The refactor stage table in docs/design.md, for a few repositories. A   *)
(* deterministic step sorts the units by the plan's dependencies, and a    *)
(* person approves the order.                                              *)
(***************************************************************************)
EXTENDS Naturals, Sequences, FiniteSets

(* A library, a client that calls it, and an app that uses the client. *)
Units == {"api", "client", "app"}
DependsOn == [u \in Units |-> CASE u = "api" -> {} [] u = "client" -> {"api"} [] u = "app" -> {"client"}]

VARIABLES pc, order, orderApproved, merged, plans, changes

vars == <<pc, order, orderApproved, merged, plans, changes>>

Orders == {s \in [1..Cardinality(Units) -> Units] : \A i, j \in DOMAIN s : i # j => s[i] # s[j]}
Respects(s) == \A i \in 1..Len(s) : DependsOn[s[i]] \subseteq {s[j] : j \in 1..(i - 1)}

Init == pc = "plan" /\ order = <<>> /\ orderApproved = FALSE /\ merged = <<>> /\ plans = 1 /\ changes = 0

(* plan and change run at most 3 times each; a transition past a cap ends the run. *)
ToPlan == IF plans < 3 THEN pc' = "plan" /\ plans' = plans + 1 ELSE pc' = "end" /\ UNCHANGED plans
ToChange == IF changes < 3 THEN pc' = "change" /\ changes' = changes + 1 ELSE pc' = "end" /\ UNCHANGED changes

Planned == pc = "plan" /\ pc' = "plan_approval" /\ UNCHANGED <<order, orderApproved, merged, plans, changes>>
PlanApproved == pc = "plan_approval" /\ ToChange /\ UNCHANGED <<order, orderApproved, merged, plans>>
PlanRejected == pc = "plan_approval" /\ ToPlan /\ UNCHANGED <<order, orderApproved, merged, changes>>
PullRequestsOpen == pc = "change" /\ pc' = "cross_check" /\ UNCHANGED <<order, orderApproved, merged, plans, changes>>
CrossCheckPasses ==
  /\ pc = "cross_check"
  /\ pc' = "merge_order"
  /\ order' \in {s \in Orders : Respects(s)}
  /\ UNCHANGED <<orderApproved, merged, plans, changes>>
CrossCheckFails == pc = "cross_check" /\ ToChange /\ UNCHANGED <<order, orderApproved, merged, plans>>
OrderApproved == pc = "merge_order" /\ pc' = "merge" /\ orderApproved' = TRUE /\ UNCHANGED <<order, merged, plans, changes>>
OrderRejected == pc = "merge_order" /\ ToPlan /\ UNCHANGED <<order, orderApproved, merged, changes>>
MergeNext ==
  /\ pc = "merge"
  /\ Len(merged) < Len(order)
  /\ merged' = Append(merged, order[Len(merged) + 1])
  /\ pc' = IF Len(merged') = Len(order) THEN "end" ELSE "merge"
  /\ UNCHANGED <<order, orderApproved, plans, changes>>
MergeFails == pc = "merge" /\ pc' = "end" /\ UNCHANGED <<order, orderApproved, merged, plans, changes>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ Planned \/ PlanApproved \/ PlanRejected \/ PullRequestsOpen \/ CrossCheckPasses
  \/ CrossCheckFails \/ OrderApproved \/ OrderRejected \/ MergeNext \/ MergeFails \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

MergeOnlyAfterMergeOrder == Len(merged) > 0 => orderApproved
MergesFollowApprovedOrder == merged = SubSeq(order, 1, Len(merged))
MergesRespectDependencies == Respects(merged)
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
