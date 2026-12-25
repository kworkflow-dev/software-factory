---------------------------- MODULE DeployWatch ----------------------------
(***************************************************************************)
(* The deploy-watch stage table in docs/design.md. Waits bounds the        *)
(* checks wait_rollout makes before its 24 h timeout.                      *)
(***************************************************************************)
EXTENDS Naturals

CONSTANTS Polls,  \* how many times watch polls, 15 for every 2 minutes over 30
          Waits   \* how many times wait_rollout sees no deploy before it times out

VARIABLES pc, polls, revertApproved, reverted, waited

vars == <<pc, polls, revertApproved, reverted, waited>>

Init == pc = "wait_rollout" /\ polls = 0 /\ revertApproved = FALSE /\ reverted = FALSE /\ waited = 0

NoDeployYet == pc = "wait_rollout" /\ waited < Waits /\ waited' = waited + 1 /\ UNCHANGED <<pc, polls, revertApproved, reverted>>
RolloutTimesOut == pc = "wait_rollout" /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
RolloutDone == pc = "wait_rollout" /\ pc' = "baseline" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
BaselineRecorded == pc = "baseline" /\ pc' = "watch" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
Poll == pc = "watch" /\ polls < Polls /\ polls' = polls + 1 /\ UNCHANGED <<pc, revertApproved, reverted, waited>>
WatchEnds == pc = "watch" /\ polls = Polls /\ pc' = "verdict" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
Clear == pc = "verdict" /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
Regressed == pc = "verdict" /\ pc' = "revert_approval" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
RevertApproved == pc = "revert_approval" /\ pc' = "revert" /\ revertApproved' = TRUE /\ UNCHANGED <<polls, reverted, waited>>
RevertRejected == pc = "revert_approval" /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, reverted, waited>>
Reverts == pc = "revert" /\ reverted' = TRUE /\ pc' = "end" /\ UNCHANGED <<polls, revertApproved, waited>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ NoDeployYet \/ RolloutTimesOut \/ RolloutDone \/ BaselineRecorded \/ Poll \/ WatchEnds
  \/ Clear \/ Regressed \/ RevertApproved \/ RevertRejected \/ Reverts \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

RevertOnlyAfterApproval == reverted => revertApproved
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
