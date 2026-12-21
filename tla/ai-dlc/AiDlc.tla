------------------------------- MODULE AiDlc -------------------------------
(***************************************************************************)
(* The ai-dlc stage table in docs/design.md. The table gives no caps and   *)
(* no next stage for a rejected intent; "unspecified" marks such an outcome. *)
(***************************************************************************)
VARIABLES pc, unitsApproved, turn  \* turn: who speaks next in the elaborate thread

vars == <<pc, unitsApproved, turn>>

Init == pc = "elaborate" /\ unitsApproved = FALSE /\ turn = "people"

ThreadTurn == pc = "elaborate" /\ turn' = (IF turn = "people" THEN "coordinator" ELSE "people") /\ UNCHANGED <<pc, unitsApproved>>
IntentReady == pc = "elaborate" /\ pc' = "intent_approval" /\ UNCHANGED <<unitsApproved, turn>>
IntentApproved == pc = "intent_approval" /\ pc' = "decompose" /\ UNCHANGED <<unitsApproved, turn>>
IntentRejected == pc = "intent_approval" /\ pc' = "unspecified" /\ UNCHANGED <<unitsApproved, turn>>
Decomposed == pc = "decompose" /\ pc' = "units_approval" /\ unitsApproved' = FALSE /\ UNCHANGED turn
UnitsApproved == pc = "units_approval" /\ pc' = "construct" /\ unitsApproved' = TRUE /\ UNCHANGED turn
UnitsRejected == pc = "units_approval" /\ pc' = "decompose" /\ UNCHANGED <<unitsApproved, turn>>
UnitRunsFinish == pc = "construct" /\ pc' = "integrate" /\ UNCHANGED <<unitsApproved, turn>>
IntentMet == pc = "integrate" /\ pc' = "end" /\ UNCHANGED <<unitsApproved, turn>>
IntentNotMet == pc = "integrate" /\ pc' = "decompose" /\ UNCHANGED <<unitsApproved, turn>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ ThreadTurn \/ IntentReady \/ IntentApproved \/ IntentRejected \/ Decomposed
  \/ UnitsApproved \/ UnitsRejected \/ UnitRunsFinish \/ IntentMet \/ IntentNotMet \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

ConstructOnlyApprovedUnits == pc = "construct" => unitsApproved
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
