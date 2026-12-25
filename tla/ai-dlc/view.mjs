export const title = "ai-dlc";
export const state = (v) => v.pc;
const words = {
  ThreadExpires: "14 days pass with no ready intent",
  ThreadTurn: "someone replies in the thread",
  IntentReady: "someone says the intent is ready",
  IntentApproved: "a person approves the intent",
  IntentRejected: "a person rejects the intent",
  Decomposed: "the agent splits the intent into units",
  UnitsApproved: "a person approves the units",
  UnitsRejected: "a person rejects the units",
  UnitRunsFinish: "the unit runs finish",
  IntentMet: "a person says the intent is met",
  IntentNotMet: "a person says units are missing",
};
const capped = ["IntentRejected", "UnitsRejected", "IntentNotMet"];
export const step = (action, from, to) =>
  words[action] && to.pc === "end" && capped.includes(action) ? `${words[action]} [at the cap]` : words[action] ?? null;
