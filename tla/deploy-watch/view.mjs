export const title = "deploy-watch";
export const state = (v) => (v.pc === "watch" ? `watch (${v.polls} polls)` : v.pc);
const words = {
  RolloutTimesOut: "no deploy within 24 h",
  NoDeployYet: "time passes with no deploy event",
  RolloutDone: "the rollout finishes",
  BaselineRecorded: "the baseline is recorded",
  Poll: "a poll",
  WatchEnds: "the watch window ends",
  Clear: "the metrics are clear",
  Regressed: "the metrics regressed",
  RevertApproved: "a person approves the revert",
  RevertRejected: "a person rejects the revert",
  Reverts: "the revert merges",
};
export const step = (action) => words[action] ?? null;
