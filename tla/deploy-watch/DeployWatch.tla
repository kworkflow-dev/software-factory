---------------------------- MODULE DeployWatch ----------------------------
(***************************************************************************)
(* The deploy-watch stage table in docs/design.md. wait_rollout has no     *)
(* timeout in the table, and a rejected revert has no next stage;          *)
(* "unspecified" marks such an outcome.                                      *)
(***************************************************************************)
EXTENDS Naturals

CONSTANT Polls  \* how many times watch polls, 15 for every 2 minutes over 30

VARIABLES pc, polls, revertApproved, reverted, tick  \* tick: time passes with no deploy event

vars == <<pc, polls, revertApproved, reverted, tick>>

Init == pc = "wait_rollout" /\ polls = 0 /\ revertApproved = FALSE /\ reverted = FALSE /\ tick = FALSE

NoDeployYet == pc = "wait_rollout" /\ tick' = ~tick /\ UNCHANGED <<pc, polls, revertApproved, reverted>>
RolloutDone == pc = "wait_rollout" /\ pc' = "baseline" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
BaselineRecorded == pc = "baseline" /\ pc' = "watch" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
Poll == pc = "watch" /\ polls < Polls /\ polls' = polls + 1 /\ UNCHANGED <<pc, revertApproved, reverted, tick>>
WatchEnds == pc = "watch" /\ polls = Polls /\ pc' = "verdict" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
Clear == pc = "verdict" /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
Regressed == pc = "verdict" /\ pc' = "revert_approval" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
RevertApproved == pc = "revert_approval" /\ pc' = "revert" /\ revertApproved' = TRUE /\ UNCHANGED <<polls, reverted, tick>>
RevertRejected == pc = "revert_approval" /\ pc' = "unspecified" /\ UNCHANGED <<polls, revertApproved, reverted, tick>>
Reverts == pc = "revert" /\ reverted' = TRUE /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, tick>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ NoDeployYet \/ RolloutDone \/ BaselineRecorded \/ Poll \/ WatchEnds
  \/ Clear \/ Regressed \/ RevertApproved \/ RevertRejected \/ Reverts \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

RevertOnlyAfterApproval == reverted => revertApproved
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
