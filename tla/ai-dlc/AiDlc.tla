------------------------------- MODULE AiDlc -------------------------------
(***************************************************************************)
(* The ai-dlc stage table in docs/design.md. Turns bounds the thread,      *)
(* which the table ends after 14 days with no ready intent.                *)
(***************************************************************************)
EXTENDS Naturals

CONSTANT Turns  \* how many replies the thread gets before its 14 days run out

VARIABLES pc, unitsApproved, turns, intentRejects, decomposes

vars == <<pc, unitsApproved, turns, intentRejects, decomposes>>

Init == pc = "elaborate" /\ unitsApproved = FALSE /\ turns = 0 /\ intentRejects = 0 /\ decomposes = 0

ThreadTurn == pc = "elaborate" /\ turns < Turns /\ turns' = turns + 1 /\ UNCHANGED <<pc, unitsApproved, intentRejects, decomposes>>
ThreadExpires == pc = "elaborate" /\ pc' = "end" /\ UNCHANGED <<unitsApproved, turns, intentRejects, decomposes>>
IntentReady == pc = "elaborate" /\ pc' = "intent_approval" /\ UNCHANGED <<unitsApproved, turns, intentRejects, decomposes>>
IntentApproved == pc = "intent_approval" /\ pc' = "decompose" /\ decomposes' = decomposes + 1 /\ UNCHANGED <<unitsApproved, turns, intentRejects>>
IntentRejected ==
  /\ pc = "intent_approval"
  /\ IF intentRejects < 2 THEN pc' = "elaborate" /\ intentRejects' = intentRejects + 1 ELSE pc' = "end" /\ UNCHANGED intentRejects
  /\ UNCHANGED <<unitsApproved, turns, decomposes>>
Decomposed == pc = "decompose" /\ pc' = "units_approval" /\ unitsApproved' = FALSE /\ UNCHANGED <<turns, intentRejects, decomposes>>
UnitsApproved == pc = "units_approval" /\ pc' = "construct" /\ unitsApproved' = TRUE /\ UNCHANGED <<turns, intentRejects, decomposes>>
(* A rejection at units_approval or integrate goes back to decompose, at most 4 visits in all. *)
BackToDecompose ==
  /\ IF decomposes < 4 THEN pc' = "decompose" /\ decomposes' = decomposes + 1 ELSE pc' = "end" /\ UNCHANGED decomposes
  /\ UNCHANGED <<unitsApproved, turns, intentRejects>>
UnitsRejected == pc = "units_approval" /\ BackToDecompose
UnitRunsFinish == pc = "construct" /\ pc' = "integrate" /\ UNCHANGED <<unitsApproved, turns, intentRejects, decomposes>>
IntentMet == pc = "integrate" /\ pc' = "end" /\ UNCHANGED <<unitsApproved, turns, intentRejects, decomposes>>
IntentNotMet == pc = "integrate" /\ BackToDecompose
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ ThreadTurn \/ ThreadExpires \/ IntentReady \/ IntentApproved \/ IntentRejected \/ Decomposed
  \/ UnitsApproved \/ UnitsRejected \/ UnitRunsFinish \/ IntentMet \/ IntentNotMet \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

ConstructOnlyApprovedUnits == pc = "construct" => unitsApproved
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
