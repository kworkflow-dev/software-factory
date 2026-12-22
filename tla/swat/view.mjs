export const title = "swat";
export const state = (v) => v.pc;
const words = {
  Framed: "the people agree on the problem",
  NotTheProblem: "the people reject the framing",
  Findings: "the agents return findings",
  Options: "the agent writes the options",
  Holds: "the recommendation holds",
  MissingEvidence: "evidence is missing",
  TimeBoxEnds: "the time box ends",
  OwnerPicks: "the owner picks an option",
  OwnerWantsMore: "the owner asks for more evidence",
  OwnerDrops: "the owner drops the problem",
  OpensIssues: "the issues open",
};
const capped = ["NotTheProblem"];
export const step = (action, from, to) =>
  action === "MissingEvidence" && to.pc === "decide" ? `${words[action]} [after two loops]` :
  words[action] && to.pc === "end" && capped.includes(action) ? `${words[action]} [at the cap]` : words[action] ?? null;
