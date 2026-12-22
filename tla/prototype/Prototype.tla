----------------------------- MODULE Prototype -----------------------------
(***************************************************************************)
(* The prototype stage table in docs/design.md. MaxBuilds stands for       *)
(* build's cap of 10 visits. No stage merges, so merged stays FALSE unless *)
(* a stage is added that sets it.                                          *)
(***************************************************************************)
EXTENDS Naturals

CONSTANT MaxBuilds

VARIABLES pc, merged, builds, tick  \* tick: retire asks again

vars == <<pc, merged, builds, tick>>

Init == pc = "brief" /\ merged = FALSE /\ builds = 0 /\ tick = FALSE

ToBuild == builds < MaxBuilds /\ pc' = "build" /\ builds' = builds + 1

BuildThis == pc = "brief" /\ pc' = "repo" /\ UNCHANGED <<merged, builds, tick>>
NotThis == pc = "brief" /\ pc' = "end" /\ UNCHANGED <<merged, builds, tick>>
BranchReady == pc = "repo" /\ ToBuild /\ UNCHANGED <<merged, tick>>
Built == pc = "build" /\ pc' = "deploy" /\ UNCHANGED <<merged, builds, tick>>
ThreadReply == pc = "build" /\ ToBuild /\ UNCHANGED <<merged, tick>>
Healthy == pc = "deploy" /\ pc' = "proof" /\ UNCHANGED <<merged, builds, tick>>
NeverHealthy ==
  /\ pc = "deploy"
  /\ IF builds < MaxBuilds THEN ToBuild ELSE pc' = "share" /\ UNCHANGED builds
  /\ UNCHANGED <<merged, tick>>
Screenshots == pc = "proof" /\ pc' = "share" /\ UNCHANGED <<merged, builds, tick>>
ShareIt == pc = "share" /\ pc' = "retire" /\ UNCHANGED <<merged, builds, tick>>
AnotherRound == pc = "share" /\ ToBuild /\ UNCHANGED <<merged, tick>>
StillInUse == pc = "retire" /\ tick' = ~tick /\ UNCHANGED <<pc, merged, builds>>
NoLongerUsed == pc = "retire" /\ pc' = "end" /\ UNCHANGED <<merged, builds, tick>>
Done == pc \in {"end", "unspecified"} /\ UNCHANGED vars

Next ==
  \/ BuildThis \/ NotThis \/ BranchReady \/ Built \/ ThreadReply \/ Healthy
  \/ NeverHealthy \/ Screenshots \/ ShareIt \/ AnotherRound \/ StillInUse
  \/ NoLongerUsed \/ Done

Spec == Init /\ [][Next]_vars /\ WF_vars(Next)

NeverMerges == ~merged
EveryOutcomeHasANextStage == pc # "unspecified"
Terminates == <>(pc \in {"end", "unspecified"})
(* retire stays open while the prototype is in use, as the design intends. *)
EndsOrRetires == <>(pc \in {"end", "retire"})
=============================================================================
