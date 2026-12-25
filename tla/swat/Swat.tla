------------------------------- MODULE Swat --------------------------------
(***************************************************************************)
(* The swat stage table and rules in docs/design.md. The time box sends    *)
(* the run to decide from any stage before it.                             *)
(***************************************************************************)
EXTENDS Naturals

VARIABLES pc, frames, challenges, sendBacks, timeBoxOver, decided, actedOn

vars == <<pc, frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>

Init == pc = "frame" /\ frames = 0 /\ challenges = 0 /\ sendBacks = 0 /\ timeBoxOver = FALSE /\ decided = FALSE /\ actedOn = FALSE

Framed == pc = "frame" /\ pc' = "investigate" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>
NotTheProblem ==
  /\ pc = "frame"
  /\ IF frames < 2 THEN frames' = frames + 1 /\ UNCHANGED pc ELSE pc' = "end" /\ UNCHANGED frames
  /\ UNCHANGED <<challenges, sendBacks, timeBoxOver, decided, actedOn>>
Findings == pc = "investigate" /\ pc' = "synthesize" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>
Options == pc = "synthesize" /\ pc' = "challenge" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>
Holds == pc = "challenge" /\ pc' = "decide" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>
MissingEvidence ==
  /\ pc = "challenge"
  /\ IF challenges < 2
       THEN pc' = "investigate" /\ challenges' = challenges + 1
       ELSE pc' = "decide" /\ UNCHANGED challenges
  /\ UNCHANGED <<frames, sendBacks, timeBoxOver, decided, actedOn>>
TimeBoxEnds ==
  /\ pc \in {"investigate", "synthesize", "challenge"}
  /\ ~timeBoxOver
  /\ timeBoxOver' = TRUE
  /\ pc' = "decide"
  /\ UNCHANGED <<frames, challenges, sendBacks, decided, actedOn>>
OwnerPicks == pc = "decide" /\ pc' = "act" /\ decided' = TRUE /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, actedOn>>
OwnerWantsMore ==
  /\ pc = "decide"
  /\ sendBacks < 2
  /\ pc' = "investigate"
  /\ sendBacks' = sendBacks + 1
  /\ UNCHANGED <<frames, challenges, timeBoxOver, decided, actedOn>>
OwnerDrops == pc = "decide" /\ pc' = "end" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided, actedOn>>
OpensIssues == pc = "act" /\ actedOn' = TRUE /\ pc' = "end" /\ UNCHANGED <<frames, challenges, sendBacks, timeBoxOver, decided>>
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
