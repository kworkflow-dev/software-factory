----------------------------- MODULE Prototype -----------------------------
(***************************************************************************)
(* The prototype stage table in docs/design.md. A rejected brief and a     *)
(* deploy that never turns healthy have no next stage in the table;        *)
(* "unspecified" marks such an outcome. No stage merges, so merged stays     *)
(* FALSE unless a stage is added that sets it.                             *)
(***************************************************************************)
VARIABLES pc, merged, tick  \* tick: a stage runs again in place

vars == <<pc, merged, tick>>

Init == pc = "brief" /\ merged = FALSE /\ tick = FALSE

BuildThis == pc = "brief" /\ pc' = "repo" /\ UNCHANGED <<merged, tick>>
NotThis == pc = "brief" /\ pc' = "unspecified" /\ UNCHANGED <<merged, tick>>
BranchReady == pc = "repo" /\ pc' = "build" /\ UNCHANGED <<merged, tick>>
Built == pc = "build" /\ pc' = "deploy" /\ UNCHANGED <<merged, tick>>
ThreadReply == pc = "build" /\ tick' = ~tick /\ UNCHANGED <<pc, merged>>
Healthy == pc = "deploy" /\ pc' = "proof" /\ UNCHANGED <<merged, tick>>
NeverHealthy == pc = "deploy" /\ pc' = "unspecified" /\ UNCHANGED <<merged, tick>>
Screenshots == pc = "proof" /\ pc' = "share" /\ UNCHANGED <<merged, tick>>
ShareIt == pc = "share" /\ pc' = "retire" /\ UNCHANGED <<merged, tick>>
AnotherRound == pc = "share" /\ pc' = "build" /\ UNCHANGED <<merged, tick>>
StillInUse == pc = "retire" /\ tick' = ~tick /\ UNCHANGED <<pc, merged>>
NoLongerUsed == pc = "retire" /\ pc' = "end" /\ UNCHANGED <<merged, tick>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ BuildThis \/ NotThis \/ BranchReady \/ Built \/ ThreadReply \/ Healthy
  \/ NeverHealthy \/ Screenshots \/ ShareIt \/ AnotherRound \/ StillInUse
  \/ NoLongerUsed \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

NeverMerges == ~merged
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
=============================================================================
