# sdlc blueprint stage model: AI-DLC and the alternatives (research, 2026-12-18)

## Answer in brief

Don't adopt AI-DLC, or any other published model, as the stage graph. Borrow parts of them. All of them except Spec Kit's new workflow engine have an LLM conductor or a person in an IDE pick the next step. kworkflow picks it with CEL recorded in Temporal history. The model closest to kworkflow's mechanism is **Spec Kit's YAML workflows**: deterministic expressions, verdict-input review gates, resumable, forward-only replay. The model with the best gate and ceremony design is **AI-DLC v2**, which has depth profiles ("scopes"), bounded loop-backs, and plan approval that is asked again after a loop-back. Use the AI-DLC phase split (inception, construction, operation). Use Spec Kit's artifact names (spec, plan, tasks) for large issues only. Make each loop a capped CEL transition.

The one discriminating question is **who evaluates the transition**:

| Model | Who routes |
|---|---|
| AI-DLC v2 | An LLM "conductor" in an IDE or CLI harness. TypeScript hooks guard state changes (`aidlc-state-transition-guard.ts`, `aidlc-plan-approval-guard.ts`). |
| BMAD v7 | The `bmad` agent ("Chief of Staff") and the user, in the IDE |
| Kiro | The user, clicking through the IDE, CLI or web UI |
| Warp / OFS | The foreman. Plan §H says prose `when` conditions are LLM-judged. |
| Factory.ai Workstreams | A goal-based orchestrator. Only marketing and press coverage are available. |
| Spec Kit workflows | Deterministic YAML engine with `{{ steps.x.output }}` expressions and verdict inputs |
| kworkflow | CEL, recorded in Temporal history |

## 1. Comparison table

| | AWS AI-DLC v2 | GitHub Spec Kit | Kiro specs | BMAD Method v7 | Warp Factories / OFS | Factory.ai Workstreams |
|---|---|---|---|---|---|---|
| Current version (2026-12) | v2.12.0. Preview v2.12.1 tagged 2026-12-19. Repo created 2025-11-13. | v1.5.1, 2026-12-15 | Docs page updated 2026-12-15 | v7.2.1, 2026-12-07. v6.12 frozen. | OFS v0.2 (plan §H) | Rolling out Dec 2026, succeeding "Missions" (New Stack, 2026-12-15, snippet only, fetch 403) |
| License | MIT-0 | MIT | Proprietary product | README says MIT. GitHub API reports NOASSERTION. | OFS MIT, Warp proprietary | Proprietary |
| Phases | 5 phases, 33 stages: initialization 3, ideation 7, inception 9, construction 7, operation 7. v1 (mid-2025) had Inception, Construction and Operations, with Operations marked "future". | constitution → specify → clarify → plan → (checklist) → tasks → analyze → implement → converge | requirements (or bugfix analysis) → design → tasks → execute. Requirements-first or design-first. | Fast Lane goes straight to build. Full Depth runs Clarify (Mary) → Plan & Design (John PM, Sally UX, Winston architect) → Slice (Sofia PO) → Build & Verify (Amelia dev), plus a Learn & Adjust loop. | Default blueprint: triage, spec, implement, review. The issue-to-PR guide adds intake and handoff. Some coverage says research is a fifth stage. | Goal, then an orchestrator, then fleets of droids |
| Key artifacts | Intent; unit-of-work + dependency DAG; domain design and component design; requirements; stories; code + `source-manifest.json`; `test-results.md` with a Loop-Back Log; audit log of 145 event types. v2 stores them under `aidlc/spaces/<space>/` (one reference in `code-generation.md`). v1 used `aidlc-docs/`. | `constitution.md`; `spec.md`; `plan.md` + `research.md`, `data-model.md`, `contracts/`, `quickstart.md`; `tasks.md`; checklists. One feature dir per branch. | `requirements.md` (EARS user stories and acceptance criteria) or `bugfix.md`; `design.md`; `tasks.md` (waves) | Brief, PRD, UX, architecture, initiative or epic, a "ticket tree" | A spec committed to the repo, a draft PR, review findings | PR with code, tests and docs (marketing) |
| Human decisions | Approval at every stage gate. Plan approval before code generation. Optional "summary confirmation" before writing an artifact. Mob Elaboration and Mob Construction are team rituals (v1 and the whitepaper; IBM and AWS secondary). | Gates after spec and after plan in the bundled `speckit` workflow (`review-spec`, `review-plan`). `clarify` asks at most 5 questions. | Review button and comments on each doc between phases. Quick Spec skips the gates. | The user decides each step ("You make the calls") | `spec-review` gate (a stale approval needs a fresh one), `handoff-decision` gate | Not documented |
| Loop-back | Build-and-test failure goes back to code-generation for the named units only. At most 3 per intent, counted in `test-results.md`. Plan approval is required again on re-entry. A reviewer loop per stage (`reviewer_max_iterations`, default 2), either `adversarial` or `advisory`. Human-directed jumps don't count against the cap. | `converge` appends unbuilt work to `tasks.md` as new tasks for `implement`. Never rewrites. A rejected gate can abort, skip or pause for retry. | Manual: edit the doc and regenerate | Learn & Adjust; review inside `bmad-build` | Spec revision goes back to spec-review. A revision request keeps the same branch and PR and gets a fresh independent review. | Not documented |
| Small vs large | One method. 11 "scopes" mark each stage EXECUTE or SKIP: `bugfix` runs 7 stages (init 3, reverse-engineering, requirements, code-gen, build-and-test, deploy pipeline and execution), `express` about 10, `feature` and `enterprise` all 33. Selected by keyword triggers or a flag. | **Separate workflows**: `speckit`, `bugfix`, `assess` | One tool. Quick Spec versus the full spec flow, and a separate bugfix spec. | One method: Fast Lane or Full Depth | One blueprint per factory | n/a |
| Entry / exit criteria | Entry: `consumes[].required` artifacts. Exit: `produces[]` written, a reviewer pass, the stage gate. | Entry: `check-prerequisites` scripts (spec or tasks must exist). Exit: constitution gates in `plan` ("ERROR on gate failures or unresolved clarifications"). | Entry: the previous doc reviewed | None formal | Gate approval. A stale approval is invalidated. | n/a |
| Brownfield | A `reverse-engineering` stage (CONDITIONAL; runs in `bugfix` and `express`) and `consumes[].conditional_on: brownfield\|greenfield` | Thoughtworks reports mostly brownfield use | The design-first variant | README: "greenfield projects or existing codebases" | n/a | n/a |
| Tooling assumed | A coding harness (Claude Code, Kiro, Codex, Cursor, opencode, Copilot) plus Bun TS tools and hooks, run locally | A coding agent CLI plus Python `specify`. Workflows run locally. | The Kiro IDE, CLI or web | A skills-capable IDE agent, uv, Node 22 | Warp's hosted runtime | Factory's hosted droids |
| Machine-readable definition | **Yes.** YAML frontmatter on each stage file (`phase`, `execution` ALWAYS or CONDITIONAL, `lead_agent`, `mode`, `reviewer`, `produces`, `consumes`, `requires_stage`, `scopes`, `for_each`) is compiled to `stage-graph.json`, a build output that isn't committed. | **Yes.** Workflow YAML with step types, gates, fan-out and fan-in, and overlays. | No | No. Skills and agents in markdown. | Yes, `factory.yaml`, but transitions are prose | No |
| Fit to a deterministic gated stage graph | Medium. Gate design maps well. 33 stages, IDE-centric rituals and a markdown-heavy flow are too heavy, and the conductor is an LLM. | **High.** Same shape: steps, expressions, verdict gates, resume. Its artifacts are reviewable files. | Low to medium. Artifacts are useful, the flow is IDE-driven. | Low. Persona chat. | Medium. Same stage names; transitions are LLM-judged. | Low. Opaque. |

Other published guidance, none of it a stage model you could adopt:
- **Thoughtworks Radar.** Vol 34 (April 2026) put GitHub Spec Kit in Assess. Teams use it mostly on brownfield systems and report "instruction bloat" and context rot. One team's flow was spec → plan → tasks → code → review. Spec-driven development itself was Assess in Nov 2025.
- **Böckeler, martinfowler.com (2025-10-15).** Splits SDD into spec-first, spec-anchored and spec-as-source, and puts Kiro and spec-kit at spec-first. Kiro turned a small bug into 4 stories with 16 acceptance criteria, and spec-kit's markdown was tedious to review.
- **Microsoft.** A Tech Community walkthrough (Feb 2026) uses Spec Kit to feed a coding agent. Command Line (Build 2026) advises letting agents do the first-pass review while humans keep architectural oversight.
- **Google Cloud.** A CTO piece says review and integration, not code writing, is now the bottleneck. A security whitepaper covers harnesses and governance. Both give direction, not stages.

## 2. Recommended stage model for `sdlc`

Shape: one blueprint with three parts, after AI-DLC.

- **Inception:** `intake`, then `spec` and `plan_approval`, which run only for large issues.
- **Construction:** `implement` ⇄ `ci` ⇄ `review`, then `proof`, `approve` and `merge`.
- **Operation:** a separate `release` blueprint, later.

GitHub Issues is the record, so small issues keep their plan in the issue or PR body. Large issues commit `spec.md`, `plan.md` and `tasks.md` (Spec Kit names) to the PR branch under `specs/<issue>-<slug>/`. That is spec-first, not spec-anchored: the files merge with the change and nothing maintains them afterwards.

Dependencies:
- **[A]** needs the stages API from A1 and A2: `stages`, `next[].when/to`, `maxVisits`, `onMaxVisits`.
- **[A3]** needs `continueFrom`.
- **[T]** needs the tool step (E3/G1) for writes. Until it exists, the write is an agent step with a scoped token.

Steps available today: `agent`, `approval` (`onReject: fail|continue`), `waitEvent`, `parallel`, `forEach`, and `if`.

| Stage | Purpose | Inputs → outputs and artifacts | Gate (who answers in Slack or the inbox) | Transitions and loop-backs | Exit | Version |
|---|---|---|---|---|---|---|
| `intake` (agent, read-only) | Triage: is the issue actionable, how big is it, brownfield context (AI-DLC reverse-engineering, folded in) | Issue body, labels, repo. Output: `{actionable, depth: small\|large, summary, plan?}`. For small issues it posts a short plan comment on the issue. | Agent questions under the `maintainers` policy, as a human task: "Issue #N is unclear: <question>". No approval. | `!actionable` → `end` (comment and label). A `size/large` label, or the agent's `depth=="large"` when no label is set, → `spec`. Otherwise → `implement`. A label always overrides the agent. CEL reads only enums, never prose. | Valid structured output | v1 [A] |
| `spec` (agent, branch write) | Spec Kit specify + plan + tasks in one stage, plus AI-DLC units as the task list | Issue and intake output. Artifacts: `specs/<n>/spec.md` (testable acceptance criteria, EARS optional), `plan.md`, `tasks.md`, pushed as a draft PR "Fixes #N". | none | → `plan_approval` | Draft PR exists with the three files | v1.1 [A] |
| `plan_approval` (approval) | Human checks intent before code is written | Title shows the PR files link and the intake summary | **`maintainers`: "Approve the plan for #N? <link>"**, 48h deadline, `onReject: continue` | Approved → `implement`. Rejected → `spec` (`continueFrom`). `maxVisits: 3`, then `onMaxVisits` → `stuck`. | Decision | v1.1 [A] |
| `implement` (agent, `continueFrom` on revisit) | Code + tests. For large issues, work `tasks.md`. Same branch and PR on every visit (G7). | Plan or spec, CI logs or review findings from the earlier visit. Output: `{pr, headSha}`. | Agent tool approvals per G4 (needs-approval tools) | → `ci` | Push done, `headSha` set | v1 [A][A3] |
| `ci` (waitEvent `check_suite`, correlated on `headSha`) | Deterministic verification | Event. Output: conclusion. | none | `success` → `review`. Failure → `implement`. Timeout → `stuck`. CI failures and review loops share one budget through `implement.maxVisits: 5`. | Event or timeout | v1 [A] |
| `review` (agent, read-only, a different agent from the implementer) | Independent review. For large issues also Spec Kit `analyze`/`converge`: is every acceptance criterion and task met? | Diff, spec files. Output: `{verdict: approve\|changes, findings[]}` posted as PR review comments. | none. This loop is agent to agent. | `changes` → `implement`. `approve` → `proof` or `approve`. `review.maxVisits: 3` (AI-DLC caps loop-backs at 3 and reviewer iterations at 2). `onMaxVisits` → `approve`, with findings shown as advisory (AI-DLC's `advisory` class). | Verdict | v1 [A] |
| `proof` (agent, conditional) | Capture and post proof of work (§D) | Output: one PR comment with commands run, test results, SHA and artifact links | none | `if: changed paths include UI/CLI` (intake or review flags it) → otherwise skipped. → `approve`. | Comment posted | later. In v1 the CI result plus the review summary is the proof. |
| `approve` (approval) | Merge gate | Title: PR link, CI status, review verdict, any unresolved findings, proof link | **`maintainers`: "Merge PR #M for #N?"** (`excludeInitiator` only once the initiator caveat below is settled), deadline 72h, `onDeadline: reject`, `onReject: continue` | Approved → `merge`. Rejected → `implement` (`maxVisits` shared). An `approval` has only `policy`, `title` and `onReject`, so no reject reason reaches `steps.approve.output`. The approver leaves a PR review comment, and the implement prompt reads PR comments on every revisit. That is a prompt requirement, not a kworkflow feature. The same holds for `plan_approval` → `spec`. A head SHA changed since the gate opened means re-approve (Warp's stale-approval rule). That is v1.1: `merge` checks the SHA and routes back to `approve`. | Decision | v1 [A] |
| `merge` | Merge with "Fixes #N" in the PR body, so GitHub closes the issue. That drops the draft's `close` stage. | Output: merge SHA | Behind `approve` by structure | → `end` | Merged | v1 agent step, then [T] |
| `stuck` (approval) | Loop budget exhausted, or CI timed out | Title: which cap was hit, PR link | **`maintainers`: "#N is stuck after K tries: take over or abandon?"** | Approved (take over) → `end`, leaving the PR open for a person. Rejected → a `cleanup` agent step that closes the draft PR (a write, so a tool step later), then `end`. | Decision | v1 [A] |
| `release` / `deploy` / `observe` | AI-DLC operation phase | Merge or tag events | A deploy gate | A separate blueprint triggered by release events | — | later. |
| `jira_done`, tracker transition | Pluggable tracker (§F) | — | — | — | — | later |

Sketch against the A1 API (field names follow the plan, not a shipped CRD):

```yaml
start: intake
stages:
  intake:    {agent: {...}, next: [{when: '!steps.intake.output.actionable', to: end},
                                   {when: 'input.size == "large" || (input.size == "" && steps.intake.output.depth == "large")', to: spec},
                                   {to: implement}]}
  spec:      {agent: {...}, next: [{to: plan_approval}]}
  plan_approval: {approval: {policy: maintainers, onReject: continue}, maxVisits: 3, onMaxVisits: stuck,
                  next: [{when: 'steps.plan_approval.status == "rejected"', to: spec}, {to: implement}]}
  implement: {agent: {continueFrom: <A3 decides: this stage's prior visit>, ...}, maxVisits: 5, onMaxVisits: stuck, next: [{to: ci}]}
  ci:        {waitEvent: {...}, next: [{when: 'steps.ci.output.conclusion != "success"', to: implement}, {to: review}]}
  review:    {agent: {...}, maxVisits: 3, onMaxVisits: approve,
              next: [{when: 'steps.review.output.verdict == "changes"', to: implement}, {to: approve}]}
  approve:   {approval: {policy: maintainers, onReject: continue},
              next: [{when: 'steps.approve.status == "rejected"', to: implement}, {to: merge}]}
  merge:     {agent: {...}, next: [{to: end}]}
  stuck:     {approval: {...}, next: [{to: end}]}
```

Open points to check against A1 and A2:
- `onMaxVisits` is in the plan, but its target type isn't specified. A stage name is assumed.
- Whether agent output can be schema-checked enough for `verdict` and `depth`.
- `excludeInitiator` on a GitHub run bars the event sender. If the run starts on `issues.labeled`, the sender is the labeler, usually a maintainer, and the wrong person is excluded. Either trigger on `issues.opened` (and on `labeled` only from non-maintainers), or use `separationOfDuties: none` in v1 and have different people answer the plan and merge gates by convention. A Jira or `genericHMAC` intake fails with `InitiatorUnmapped`.
- Whether `continueFrom` may name its own stage (the prior visit) or only an earlier stage. A1 says "a preceding agent stage".
- The history budget. Visits are roughly 1 + 3 + 3 + 5×(implement + ci) + 3 + … ≈ 25 stage visits × ~40 events ≈ 1k events. That is well under the 8k cap.

## 3. Small versus large issues

Use **one blueprint with a depth branch**, not two. AI-DLC (scopes), BMAD (Fast Lane / Full Depth) and Kiro (Quick Spec) all chose one method with a depth selector. Spec Kit chose separate workflows (`speckit`, `bugfix`, `assess`). In kworkflow the branch costs one CEL transition out of `intake`, and the small path never visits `spec` or `plan_approval`. A skipped stage is simply not reached, so the `if:` question doesn't arise.
- **Selector order:** a `size/*` label set by a maintainer, then the intake agent's enum. Never prose. The trigger's `spec.input` maps the label to `input.size`. Add `kind/bug`, mapped to the small path with a reproduce-first instruction in `implement` (AI-DLC `bugfix`, Kiro bugfix spec), only if bug runs show a need.
- **Fallback to two blueprints** if A2's reachability or history-budget rules charge unreached stages in a way that hurts, or if the large path's triggers, policies or agents diverge a lot.
- **One escape hatch:** let a maintainer re-label `size/large` mid-run. That requires a `waitEvent` on label changes, so leave it out of v1. Re-triggering the run is enough.

## 4. Risks

| Risk | Mitigation |
|---|---|
| Ceremony on small changes (Böckeler: a small bug became 16 acceptance criteria) | The small path has no spec files and no plan gate. The intake plan is a short comment. |
| Artifacts nobody reads (Böckeler; Thoughtworks "instruction bloat") | Spec files only on the large path. The gate title links the files. Cap length in the prompt. Delete or keep the files per repo; spec-anchored maintenance isn't promised. |
| Approval fatigue, or rubber-stamping the merge gate | Two gates at most (plan and merge). The merge gate shows unresolved findings and the CI and proof links. Separation of duties, once the initiator caveat is settled. |
| Infinite or expensive loops (and §I spend) | `maxVisits` on `implement`, `review` and `plan_approval`, plus `stuck` as a human task, not a silent fail. One shared implement budget for CI and review. |
| Stale approval: a push after the approval | v1.1: re-check the head SHA at `merge` and go back to `approve` if it changed. v1 relies on branch protection dismissing stale reviews. |
| LLM output routing the graph | CEL reads only enums from structured output. Labels override the agent. |
| Version drift in borrowed models (AI-DLC v1 → v2, BMAD v6 → v7, Spec Kit adding `converge`) | Borrow concepts and names, never file formats. Don't depend on their tooling. |
| Spec in the issue versus in the repo diverging | The issue is the record of intent. On the large path the spec PR links back to it, and the merge closes the issue. |
| Public repo and prompt injection via issues | The issue body goes in `agent.data`, not `message`. The intake agent is read-only. Writes go through the tool step later. |

## 5. Sources

Primary, fetched:
- AI-DLC repo: https://github.com/awslabs/aidlc-workflows (README, MIT-0, v2.12.x). Files read through the GitHub API: `core/scopes/aidlc-{bugfix,feature,express}.md`, `core/aidlc-common/protocols/stage-definition.md`, `stage-protocol-loopback.md`, `stages/inception/units-generation.md`, `core/tools/aidlc-bolt.ts`. Spec PDF: https://github.com/awslabs/aidlc-workflows/blob/main/assets/AI-DLC-Workflows-2.0-Specification.pdf (not read).
- AWS landing page: https://aws.amazon.com/lp/ai-dlc/ (marketing; customer metrics self-reported)
- AWS blogs: https://aws.amazon.com/blogs/devops/ai-driven-development-life-cycle/ and https://aws.amazon.com/blogs/devops/open-sourcing-adaptive-workflows-for-ai-driven-development-life-cycle-ai-dlc (the fetches returned navigation only, so the bodies weren't read)
- Whitepaper: https://prod.d13rzhkk8cj2z0.amplifyapp.com/ (JS-rendered, not read)
- Spec Kit: https://github.com/github/spec-kit (`templates/commands/*.md`, `plan-template.md`, `docs/workflows/overview.md`, `design/workflow-step.md`; v1.5.1)
- Kiro: https://kiro.dev/docs/specs/ (updated 2026-12-15), https://kiro.dev/docs/hooks/, https://kiro.dev/docs/specs/feature-specs/ (EARS, via search snippet)
- BMAD: https://github.com/bmad-code-org/BMAD-METHOD (README, v7.2.1), https://docs.bmad-method.org/
- Warp: https://docs.warp.dev/guides/agent-workflows/running-an-issue-to-pr-blueprint.md, https://docs.warp.dev/factories/blueprints/stages/
- Böckeler: https://www.martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html

Secondary:
- IBM explainer: https://www.ibm.com/think/topics/ai-dlc (Intent, Unit and Bolt definitions; the 10 principles)
- dev.to AI-DLC v1: https://dev.to/tharindukn/ai-dlc-giving-structure-to-ai-assisted-development-3k4f
- Thoughtworks Radar: https://www.thoughtworks.com/radar/techniques/spec-driven-development (search snippets)
- Microsoft: https://techcommunity.microsoft.com/t5/apps-on-azure-blog/an-ai-led-sdlc-building-an-end-to-end-agentic-software/ba-p/4491896, https://commandline.microsoft.com/new-rules-for-builders-agentic-ai-development-jay-parikh-build-2026/ (search snippets)
- Google: https://cloud.google.com/transform/when-ai-writes-the-code-who-reviews-it-cto-google-cloud (search snippet)
- Factory.ai: https://thenewstack.io/factory-workstreams-coding-agents/ (snippet; fetch 403), https://factory.ai/product/droids (marketing)

From memory, not verified this session: a bolt lasts "hours or days" in place of a sprint (AWS blog, 2025). Mob Elaboration is a whole-team session in one room (whitepaper).
