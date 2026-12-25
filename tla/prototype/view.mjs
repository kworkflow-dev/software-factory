export const title = "prototype";
export const state = (v) => v.pc;
const words = {
  BuildThis: "the designer says build it",
  NotThis: "the designer says no",
  BranchReady: "the branch or repository is ready",
  Built: "the coder finishes",
  ThreadReply: "a reply in the thread",
  Healthy: "the deployment turns healthy",
  NeverHealthy: "the deployment never turns healthy",
  Screenshots: "the screenshots are taken",
  ShareIt: "the designer shares it",
  AnotherRound: "the designer asks for another round",
  StillInUse: "the owner says it is still in use",
  NoLongerUsed: "the owner removes it",
};
export const step = (action, from, to) =>
  action === "NeverHealthy" && to.pc === "share" ? `${words[action]} [at the cap]` : words[action] ?? null;
