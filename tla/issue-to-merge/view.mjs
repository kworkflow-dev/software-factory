export const title = "issue-to-merge";
export const state = (v) => (v.pc === "failed" ? `failed: ${v.why}` : v.pc);
const words = {
  IntakeReplies: "the triager replies",
  SpecWritten: "the planner writes the spec",
  PlanAnswered: "a maintainer answers the plan gate",
  ImplementPushes: "the coder pushes a commit",
  ImplementSkipped: "the sixth visit skips the coder",
  CiHasNoHead: "the wait can't name a commit",
  CiConcludes: "CI concludes",
  CiTimesOut: "no CI run within 2 h",
  ReviewReplies: "the reviewer replies",
  AdversaryReplies: "the adversary replies",
  IndependentReviewAnswered: "a reviewer answers",
  MergeGateAnswered: "a maintainer answers the merge gate",
  Merged: "the merger merges",
  StuckAnswered: "a maintainer answers the stuck gate",
  HandoffAnswered: "the person who took over answers",
  AgentFails: "an agent call fails",
};
export const step = (action) => words[action] ?? null;
