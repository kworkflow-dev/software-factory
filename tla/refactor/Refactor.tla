----------------------------- MODULE Refactor ------------------------------
(***************************************************************************)
(* The refactor stage table in docs/design.md, for a few repositories.    *)
(* An agent proposes the merge order and a person approves it. A failed    *)
(* cross_check, a rejected merge order and a failed merge have no next     *)
(* stage in the table; "unspecified" marks such an outcome.                  *)
(***************************************************************************)
EXTENDS Naturals, Sequences, FiniteSets

(* A library, a client that calls it, and an app that uses the client. *)
Units == {"api", "client", "app"}
DependsOn == [u \in Units |-> CASE u = "api" -> {} [] u = "client" -> {"api"} [] u = "app" -> {"client"}]

VARIABLES pc, order, orderApproved, merged, tick  \* tick: plan runs again

vars == <<pc, order, orderApproved, merged, tick>>

Orders == {s \in [1..Cardinality(Units) -> Units] : \A i, j \in DOMAIN s : i # j => s[i] # s[j]}

Init == pc = "plan" /\ order = <<>> /\ orderApproved = FALSE /\ merged = <<>> /\ tick = FALSE

Planned == pc = "plan" /\ pc' = "plan_approval" /\ UNCHANGED <<order, orderApproved, merged, tick>>
PlanApproved == pc = "plan_approval" /\ pc' = "change" /\ UNCHANGED <<order, orderApproved, merged, tick>>
PlanRejected == pc = "plan_approval" /\ pc' = "plan" /\ tick' = ~tick /\ UNCHANGED <<order, orderApproved, merged>>
PullRequestsOpen == pc = "change" /\ pc' = "cross_check" /\ UNCHANGED <<order, orderApproved, merged, tick>>
CrossCheckPasses ==
  /\ pc = "cross_check"
  /\ pc' = "merge_order"
  /\ order' \in Orders
  /\ UNCHANGED <<orderApproved, merged, tick>>
CrossCheckFails == pc = "cross_check" /\ pc' = "unspecified" /\ UNCHANGED <<order, orderApproved, merged, tick>>
OrderApproved == pc = "merge_order" /\ pc' = "merge" /\ orderApproved' = TRUE /\ UNCHANGED <<order, merged, tick>>
OrderRejected == pc = "merge_order" /\ pc' = "unspecified" /\ UNCHANGED <<order, orderApproved, merged, tick>>
MergeNext ==
  /\ pc = "merge"
  /\ Len(merged) < Len(order)
  /\ merged' = Append(merged, order[Len(merged) + 1])
  /\ pc' = IF Len(merged') = Len(order) THEN "end" ELSE "merge"
  /\ UNCHANGED <<order, orderApproved, tick>>
MergeFails == pc = "merge" /\ pc' = "unspecified" /\ UNCHANGED <<order, orderApproved, merged, tick>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ Planned \/ PlanApproved \/ PlanRejected \/ PullRequestsOpen \/ CrossCheckPasses
  \/ CrossCheckFails \/ OrderApproved \/ OrderRejected \/ MergeNext \/ MergeFails \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

MergeOnlyAfterMergeOrder == Len(merged) > 0 => orderApproved
MergesFollowApprovedOrder == merged = SubSeq(order, 1, Len(merged))
MergesRespectDependencies ==
  \A i \in 1..Len(merged) : DependsOn[merged[i]] \subseteq {merged[j] : j \in 1..(i - 1)}
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
