------------------------------- MODULE Swat --------------------------------
(***************************************************************************)
(* The swat stage table and rules in docs/design.md. challenge sends the   *)
(* run back to investigate at most twice; after that, missing evidence     *)
(* goes on to decide. The time box sends the run to decide from any stage  *)
(* before it. A rejected frame has no next stage in the table; "unspecified" *)
(* marks it.                                                               *)
(***************************************************************************)
EXTENDS Naturals

VARIABLES pc, challenges, timeBoxOver, decided, actedOn

vars == <<pc, challenges, timeBoxOver, decided, actedOn>>

Init == pc = "frame" /\ challenges = 0 /\ timeBoxOver = FALSE /\ decided = FALSE /\ actedOn = FALSE

Framed == pc = "frame" /\ pc' = "investigate" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
NotTheProblem == pc = "frame" /\ pc' = "unspecified" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
Findings == pc = "investigate" /\ pc' = "synthesize" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
Options == pc = "synthesize" /\ pc' = "challenge" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
Holds == pc = "challenge" /\ pc' = "decide" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
MissingEvidence ==
  /\ pc = "challenge"
  /\ IF challenges < 2
       THEN pc' = "investigate" /\ challenges' = challenges + 1
       ELSE pc' = "decide" /\ UNCHANGED challenges
  /\ UNCHANGED <<timeBoxOver, decided, actedOn>>
TimeBoxEnds ==
  /\ pc \in {"investigate", "synthesize", "challenge"}
  /\ ~timeBoxOver
  /\ timeBoxOver' = TRUE
  /\ pc' = "decide"
  /\ UNCHANGED <<challenges, decided, actedOn>>
OwnerPicks == pc = "decide" /\ pc' = "act" /\ decided' = TRUE /\ UNCHANGED <<challenges, timeBoxOver, actedOn>>
OwnerWantsMore == pc = "decide" /\ pc' = "investigate" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
OwnerDrops == pc = "decide" /\ pc' = "end" /\ UNCHANGED <<challenges, timeBoxOver, decided, actedOn>>
OpensIssues == pc = "act" /\ actedOn' = TRUE /\ pc' = "end" /\ UNCHANGED <<challenges, timeBoxOver, decided>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ Framed \/ NotTheProblem \/ Findings \/ Options \/ Holds \/ MissingEvidence \/ TimeBoxEnds
  \/ OwnerPicks \/ OwnerWantsMore \/ OwnerDrops \/ OpensIssues \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

ActsOnlyAfterDecide == actedOn \/ pc = "act" => decided
ChallengeLoopsAtMostTwice == challenges <= 2
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
