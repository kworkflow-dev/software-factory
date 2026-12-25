export const title = "refactor";
const dependsOn = { api: [], client: ["api"], app: ["client"] };
const inOrder = (merged) => merged.every((u, i) => dependsOn[u].every((d) => merged.slice(0, i).includes(d)));
export const state = (v) => {
  const merged = Object.values(v.merged);
  if (v.pc !== "merge" && v.pc !== "end") return v.pc;
  if (!merged.length) return v.pc;
  return `${v.pc}, ${inOrder(merged) ? "in" : "out of"} dependency order`;
};
const words = {
  Planned: "the agent returns a plan",
  PlanApproved: "a person approves the plan",
  PlanRejected: "a person rejects the plan",
  PullRequestsOpen: "the pull requests open",
  CrossCheckPasses: "the cross-check passes and the plan's order is sorted",
  CrossCheckFails: "the cross-check fails",
  OrderApproved: "a person approves the order",
  OrderRejected: "a person rejects the order",
  MergeNext: "the next pull request in the order merges",
  MergeFails: "a merge fails",
};
const capped = ["PlanApproved", "PlanRejected", "CrossCheckFails", "OrderRejected"];
export const step = (action, from, to) =>
  words[action] && to.pc === "end" && capped.includes(action) ? `${words[action]} [at the cap]` : words[action] ?? null;
