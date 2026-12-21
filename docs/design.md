# Software factory design

Status: draft for review, 2026-12-21.

## Goal

The software factory turns a request into merged, verified code. Agents do the work. People decide at gates, steer a run from Slack, and can take over from an agent at any point.

The first deployment works on issues in the `kworkflow-dev` organisation, so the factory builds kworkflow itself. Anyone can install the same charts in their own cluster.

Out of scope for the first version:
- trackers other than GitHub Issues and Jira;
- letting a model invent the next step. A model may choose among the transitions the workflow declares, and nothing else (see [How a stage decides where to go](#how-a-stage-decides-where-to-go)).

## Use cases

| Use case | Blueprint | Status |
|---|---|---|
| An issue to a merged pull request | [`issue-to-merge`](#the-issue-to-merge-blueprint) | designed |
| The pilot, which takes a kworkflow issue labelled `factory` to a pull request the owner merges | `issue-to-merge`, [first cut](#rollout) | pilot |
| A Slack conversation to units of work | [`ai-dlc`](#the-ai-dlc-blueprint) | designed |
| Watching a deploy | [`deploy-watch`](#the-deploy-watch-blueprint) | designed |
| A designer's prototype, deployed to a test environment and shared with screenshots | [`prototype`](#the-prototype-blueprint) | issue ([#2](https://github.com/kworkflow-dev/software-factory/issues/2)) |
| A large refactor across many repositories | [`refactor`](#the-refactor-blueprint) | draft, waiting on kworkflow#76 |
| A business problem, worked by a team of agents to a decision and the work it needs | [`swat`](#the-swat-blueprint) | draft |
| Reviewing a pull request and replying in its conversation | `pr-review` | rollout step 1 |
| CI | `ci` | rollout step 1, stages not written |
| A Jira ticket, a plan approved in Slack, a person's Coder workspace, and a pull request | `issue-to-merge` with a Jira start and [`handoff`](#from-jira-to-a-persons-workspace) | designed, needs kworkflow work |

## How it is built

The factory is a set of Helm charts. It holds no runtime code of its own.

| Layer | What it provides |
|---|---|
| [kworkflow](https://github.com/kworkflow-dev/kworkflow) | Workflow, WorkflowTrigger and EventSource resources. Stage graphs with CEL transitions recorded in Temporal history, visit caps, human gates with policies and deadlines, event waits, and the run's conversation. |
| [kagent](https://github.com/kagent-dev/kagent) 1.1 | Agents and their harnesses (kagent, Claude Code, Codex), gVisor sandboxes, egress policy, and MCP tool servers. |
| This repository | One chart per blueprint, plus a library chart for the pieces blueprints share: agents, MCP servers, event sources, policies, network rules and credentials. |

A **blueprint** is one chart. It installs a Workflow, its triggers, the agents it uses and their tools. The Workflow body is a static file read with `.Files.Get`, because Helm templating would break kworkflow's `${{ }}` holes. Only names, namespaces and values are templated.

Charts are published to `oci://ghcr.io/kworkflow-dev/software-factory/charts/<name>`. CI renders each chart, validates it against the kworkflow and kagent CRDs, and compiles every Workflow with `kworkflow compile -f`.

### The kworkflow API

The factory is the first large user of kworkflow's API, so it will show where the API is hard to use. An earlier review of the API against Argo, Tekton, Testkube and GitHub Actions ([kworkflow#83](https://github.com/kworkflow-dev/kworkflow/issues/83)) found the core shape small, and these gaps at the edges:
- a Workflow declares no inputs;
- nobody can start a run by hand, which kworkflow#98 has since fixed with `POST /v1/runs`;
- there is no offline lint;
- there are two expression forms, bare CEL and `${{ }}` templates;
- a wait's meaning is split between the Workflow and the EventSource.

The factory needs the first three, and stages add more surface. We should settle the API before v1beta1, using the blueprints in this repository as the test cases: each proposed change is judged by how it changes these files.

## Blueprints

| Blueprint | Starts from | Ends with |
|---|---|---|
| `issue-to-merge` | An issue that is ready to work on | A merged pull request that closes the issue |
| `ai-dlc` | A conversation in Slack about something to build | An approved spec, the units of work as issues, and each unit merged through `issue-to-merge` |
| `deploy-watch` | A release or deploy of merged work | A verdict on the change's metrics, and a revert proposal if they regressed |
| `pr-review` | A pull request that opens, or a reply in its conversation | Review comments, and a reply to each question asked of the reviewer |
| `ci` | A CI result on a pull request | Not written yet |
| `prototype` | A designer's request in Slack | A deployed prototype, its screenshots and its link, shared in the thread |
| `refactor` | A change that spans many repositories | One pull request per repository, merged in dependency order |
| `swat` | A business problem, framed with people in Slack | A decision the business owner makes from an evidence brief, and the issues that carry it out |

`pr-review` and `ci` are linear Workflows. `pr-review` starts from kworkflow's [`examples/pr-review`](https://github.com/kworkflow-dev/kworkflow/tree/main/examples/pr-review), which reviews a pull request when it opens and doesn't yet reply in its conversation. kworkflow has no `ci` example. `issue-to-merge` comes first among the stage blueprints, and the others build on it.

### Where the models come from

We compared AWS AI-DLC v2, GitHub Spec Kit, Kiro specs, BMAD, Warp's factory blueprints and Factory.ai's workstreams. In all of them except Spec Kit's workflow engine, a model or a person in an IDE chooses the next step. In the factory, a CEL condition over structured output chooses it, and Temporal records the choice.

- **`issue-to-merge`** is the traditional flow. Its stages come from Spec Kit's spec, plan and tasks artifacts, kept in the pull request as files, and from Warp's rule that a revision pushes to the same pull request.
- **`ai-dlc`** follows AI-DLC's inception and construction. AI-DLC's inception is a group session that elaborates an intent into units of work. That matches a Slack thread better than a GitHub issue, because the issue is the output of inception, not its input.
- **`deploy-watch`** is AI-DLC's operation part. It watches what a merge did in production.

All three borrow AI-DLC's capped loop-backs and its rule that a rework asks for approval again. The [comparison report](comparison/sdlc-models.md) has the sources.

## Starting a run

| Start | How |
|---|---|
| A GitHub issue | Labelling an issue `factory`, or assigning it to the factory's account. The trigger filters on the label or assignee. |
| A Jira ticket | Moving a ticket to In Progress while it is assigned to the factory's service account. A Jira webhook EventSource and a trigger filter on the transition and assignee. |
| A Slack message | A person asks the coordinator agent in a channel. The coordinator answers quick questions itself, and starts a run for real work through kworkflow's `startRun` tool, linking the thread as the run's conversation. |
| By hand | The inbox or the CLI, through kworkflow's run API. |

The coordinator is one kagent agent with four MCP tools from kworkflow's authoring server: `startRun`, `sendToRun`, `runStatus` and `listRuns` (kworkflow#99). It never holds the only copy of where work stands. Anything with gates, loops or deadlines runs as a workflow run. No tool answers a gate. People answer gates, in the inbox or with Slack buttons.

A Workflow that the coordinator starts lists it in `spec.allowedStarters.agents`. kworkflow refuses an agent's `startRun` on a Workflow whose task policy sets `excludeInitiator`, because the run can't name the person who asked the agent (see [Separation of duties](#separation-of-duties)).

## The `issue-to-merge` blueprint

### Stages

| Stage | Kind | Does | Gate a person answers | Next |
|---|---|---|---|---|
| `intake` | agent, read-only | SCOPE's initial review. Reads the issue and the code it touches, and sets the [oversight record](#proportionate-oversight): risk, alignment need and the signals behind them. Returns `{actionable, risk, alignment, signals, summary}`. For a medium alignment need, posts a short plan as an issue comment. | Agent questions, under the `maintainers` policy | Not actionable: end. High alignment need: `spec`. Otherwise: `implement`. |
| `spec` | agent | Writes `specs/<issue>/spec.md`, `plan.md` and `tasks.md` and opens a draft pull request that says "Fixes #N". Reads the plan gate's last reason on a rework. | none | `plan_approval` |
| `plan_approval` | approval | Shows the spec and plan. | "Approve the plan for #N?" with a link. 48 h deadline. | Approved: `implement`. Rejected 3 times: `stuck`. Rejected: `spec`. |
| `implement` | agent, `continueFrom: implement` | Writes code and tests, and pushes to the same branch and pull request on every visit. Reads the latest CI failure, review findings or merge-gate reason. Returns `{pr, headSha}`. | Tool approvals, per the tool policy | 5 visits used: `stuck`. Otherwise: `ci`. |
| `ci` | waitEvent | Waits for the named CI workflow's run on `headSha` to complete. | none | Success, skipped or neutral: `review`. Failure or timed out: `implement`. Cancelled, needing approval, any other conclusion, or no run within 2 h: `stuck`. |
| `review` | agent, read-only, isolated | Reviews the diff with no access to the other agents' reasoning (see [Context](#what-each-agent-sees)). For a large issue, checks the diff against the spec and tasks. Posts findings as review comments. Returns `{verdict, findings, risk}`, and can raise the risk from what the diff touches. | none | Changes requested, and fewer than 3 visits: `implement`. Medium or high risk: `adversarial_review`. A reply without a known verdict: `stuck`. Otherwise: `approve`, with open findings shown. |
| `adversarial_review` | agent, read-only, isolated from `review` | Tries to break the change. Medium and high risk only. Returns `{verdict, findings}`. | none | Changes: `implement`. High risk: `independent_review`. Otherwise: `approve`. |
| `independent_review` | approval, `reviewers` policy | SCOPE's independent review: a person other than the merge approver challenges the change. Runs on high risk, when a review agent returns `needs_human`, or when the issue has a `needs-human-review` label. | "Independent review of PR #M", with the reason it was asked for | Approved: `approve`. Rejected: `implement`. |
| `approve` | approval | Shows CI, the review verdict, open findings and the diff link. | "Merge PR #M for #N?" 72 h deadline. A missed deadline counts as a rejection. | Approved: `merge`. Rejected: `implement`. |
| `merge` | agent with a write token, later a tool step | Merges. "Fixes #N" closes the issue. | Behind `approve` | end |
| `stuck` | approval | Explains which cap was hit. | "#N is stuck after K tries. Take over or abandon?" | Take over: `handoff`. Abandon: end. |
| `handoff` | approval | Opens a workspace for the person (see [Taking over](#taking-over-from-an-agent)). | "Done? Resume the run or end it." | Resume: `ci`. End: end. |

The fast path, for low risk and a low alignment need, is `intake`, `implement`, `ci`, `review`, `approve`, `merge`. A high alignment need adds `spec` and `plan_approval`. Medium risk adds `adversarial_review`, and high risk adds `independent_review` too. A person answers one gate on the fast path and at most three on the longest one, plus `stuck` when a cap is hit.

### Choosing the path

The run's oversight level decides which optional stages run (see [Proportionate oversight](#proportionate-oversight)). A high alignment need adds `spec` and `plan_approval`. A higher change risk adds an adversarial review and an independent human review before `approve`. A transition reads labels and enum fields only, never free text.

### Loops and caps

Every loop passes through `implement`, so `implement` holds the cap. In a stage's own expressions, `visits` counts the current visit. `implement` works on its first five visits. On the sixth, its `if` skips the work, so no unchecked commit is pushed, and its `next` sends the run to `stuck`. `maxVisits` is 6, a hard limit that only a mistake in the graph can reach. kworkflow's [review-loop example](https://github.com/kworkflow-dev/kworkflow/tree/main/examples/review-loop) uses the same pattern, and its end-to-end test covers it.

### The Workflow

This is the full resource as kworkflow PR #71 defines it. Agent messages and data are shortened.

```yaml
apiVersion: kworkflow.dev/v1alpha1
kind: Workflow
metadata:
  name: issue-to-merge
spec:
  humanPolicies:
    maintainers:
      groups: [maintainers]
      deadline: 72h
    reviewers:
      groups: [reviewers]
      deadline: 72h
  start: intake
  stages:
    intake:
      agent:
        agentRef:
          name: triager
        message: >-
          Triage issue ${{ input.issue.url }}. Reply with JSON
          {actionable, risk, alignment, signals, summary}, where risk and alignment are low, medium or high.
        data:
          issue: ${{ input.issue }}
        policy: maintainers
      next:
        - when: "!steps.intake.output.data.actionable"
          to: end
        # A person's alignment/* label wins over the agent's assessment.
        - when: >-
            input.alignment == 'high' ||
            (input.alignment == '' && steps.intake.output.data.alignment == 'high')
          to: spec
        - to: implement
    spec:
      agent:
        agentRef:
          name: planner
        continueFrom: spec
        message: Write the spec, plan and tasks for ${{ input.issue.url }}.
      next:
        - to: plan_approval
    plan_approval:
      approval:
        policy: maintainers
        title: Approve the plan for ${{ input.issue.url }}?
        onReject: continue
      next:
        - when: steps.plan_approval.output.approved
          to: implement
        - when: steps.plan_approval.visits >= 3
          to: stuck
        - to: spec
    implement:
      agent:
        agentRef:
          name: coder
        continueFrom: implement
        message: >-
          Implement ${{ input.issue.url }}. Reply with JSON {pr, headSha}, where headSha is the
          full 40-character SHA of the commit you pushed.
      if: steps.implement.visits <= 5
      maxVisits: 6
      next:
        - when: steps.implement.visits > 5
          to: stuck
        - to: ci
    ci:
      timeout: 2h
      waitEvent:
        sourceRef:
          name: github
        correlation:
          key: workflowRun
          value: ${{ input.repo + '@' + steps.implement.output.data.headSha }}
        # One named CI workflow, and only finished runs. GitHub also sends requested and
        # in_progress events, and other workflows complete on the same commit.
        filter: >-
          event.type == 'workflow_run.completed' &&
          event.data.workflow_run.name == input.ciWorkflow
        onTimeout: continue
      next:
        - when: steps.ci.status == 'timed_out'
          to: stuck
        - when: steps.ci.output.event.data.workflow_run.conclusion in ['success', 'skipped', 'neutral']
          to: review
        # The coder can fix a failure or a timeout. A person looks at any other conclusion.
        - when: steps.ci.output.event.data.workflow_run.conclusion in ['failure', 'timed_out']
          to: implement
        - to: stuck
    review:
      agent:
        agentRef:
          name: reviewer
        message: >-
          Review pull request ${{ steps.implement.output.data.pr }}. Reply with JSON
          {verdict, findings, risk}. verdict is approve, changes or needs_human; risk is your own assessment from the diff.
        data:
          acceptanceCriteria: ${{ input.issue.acceptanceCriteria }}
      next:
        - when: steps.review.output.data.verdict == 'changes' && steps.review.visits < 3
          to: implement
        # The reviewer, or a needs-human label, can ask for a person at any risk level.
        - when: steps.review.output.data.verdict == 'needs_human' || input.needsHuman
          to: independent_review
        # A reply without a verdict the graph knows goes to a person, never on to approve.
        - when: "!(has(steps.review.output.data.verdict) && steps.review.output.data.verdict in ['approve', 'changes'])"
          to: stuck
        # Medium or high risk, from a risk/* label, or from intake or review if there is no label.
        - when: >-
            input.risk in ['medium', 'high'] ||
            (input.risk == '' && (steps.intake.output.data.risk in ['medium', 'high'] ||
                                  steps.review.output.data.risk in ['medium', 'high']))
          to: adversarial_review
        - to: approve
    adversarial_review:
      agent:
        agentRef:
          name: adversary
        message: Try to break pull request ${{ steps.implement.output.data.pr }}. Reply with JSON {verdict, findings}, where verdict is approve, changes or needs_human.
        data:
          acceptanceCriteria: ${{ input.issue.acceptanceCriteria }}
      next:
        - when: steps.adversarial_review.output.data.verdict == 'changes'
          to: implement
        - when: >-
            !(has(steps.adversarial_review.output.data.verdict) &&
              steps.adversarial_review.output.data.verdict in ['approve', 'changes', 'needs_human'])
          to: stuck
        - when: >-
            steps.adversarial_review.output.data.verdict == 'needs_human' ||
            input.risk == 'high' ||
            (input.risk == '' && (steps.intake.output.data.risk == 'high' ||
                                  steps.review.output.data.risk == 'high'))
          to: independent_review
        - to: approve
    independent_review:
      approval:
        policy: reviewers
        title: Independent review of ${{ steps.implement.output.data.pr }}
        onReject: continue
      next:
        - when: steps.independent_review.output.approved
          to: approve
        - to: implement
    approve:
      approval:
        policy: maintainers
        title: Merge ${{ steps.implement.output.data.pr }}?
        onReject: continue
      next:
        - when: steps.approve.output.approved
          to: merge
        - to: implement
    merge:
      agent:
        agentRef:
          name: merger
        message: Merge ${{ steps.implement.output.data.pr }}.
      next:
        - to: end
    stuck:
      approval:
        policy: maintainers
        title: ${{ input.issue.url }} is stuck. Take it over?
        onReject: continue
      next:
        - when: steps.stuck.output.approved
          to: handoff
        - to: end
    handoff:
      approval:
        policy: maintainers
        title: Resume ${{ input.issue.url }} after your changes?
        onReject: continue
      next:
        - when: steps.handoff.output.approved
          to: ci
        - to: end
```

How this relates to today's kworkflow:
- **Stages replace `steps` in the same Workflow kind.** A Workflow has either a `steps` list or a `stages` map. Every step kind works as a stage. Existing linear Workflows don't change.
- **Triggers and event sources don't change.** A WorkflowTrigger still filters an event and maps it to `input`, and the run then starts at `start`.
- **`next` is new.** Each stage names where the run goes next, so the graph can loop. It is a list, because each entry can carry a condition. A stage key such as `implement` names the stage, the same way a step's `name` does.

### What goes into a rework

Each agent stage reads what sent the run back, through its `data`:
- `implement` gets the CI event's failing checks, `review`'s findings, and the merge gate's `reason` (`steps.approve.output.reason`);
- `spec` gets the plan gate's `reason`.

`continueFrom` keeps the agent's conversation, so a revision builds on its earlier turns instead of starting over.

### Separation of duties

With one maintainer, the gates use `separationOfDuties: none`.

With more, a Workflow can't yet have both `excludeInitiator` and starts from the coordinator:
- **Trigger starts.** The merge gate can use `excludeInitiator`. Then the trigger must start on an event whose sender is the issue's author, such as `issues.opened`, and not on a maintainer adding a label.
- **Coordinator starts.** kworkflow refuses an agent's `startRun` on any Workflow whose task policy sets `excludeInitiator` ([kworkflow#99](https://github.com/kworkflow-dev/kworkflow/pull/99)). So the gates on a Workflow the coordinator starts name their approvers in `users` or `groups`. This holds until kworkflow records the person behind a coordinator's start ([kworkflow#93](https://github.com/kworkflow-dev/kworkflow/issues/93), item 2).

### From Jira to a person's workspace

A Jira ticket starts `issue-to-merge`. A person approves the plan in Slack, finishes the work in their own Coder workspace and opens the pull request. This uses the same blueprint with three changes:
- a Jira start, which needs a Jira webhook profile in kworkflow (not filed yet);
- a `plan_approval` that a person answers with Slack buttons, which needs the Slack bridge (kworkflow#67, and #93 items 1 to 3);
- a transition from `plan_approval` to `handoff`. Today `handoff` is reached only from `stuck`, so the graph needs that new edge, chosen by an input such as a `handoff` label or by the gate's answer. `handoff` opens Coder by default, which settles open question 5 for this case.

## The `ai-dlc` blueprint

| Stage | Does | Gate |
|---|---|---|
| `elaborate` | The coordinator works with the people in the Slack thread to turn a request into an intent: the goal, who it is for, constraints, and what done means. The thread is the run's conversation. A loop of wait and reply until someone says the intent is ready. | none |
| `intent_approval` | Shows the intent. | "Is this what we're building?" |
| `decompose` | An agent splits the intent into units of work: a domain sketch, and one issue per unit with its acceptance criteria, linked from a parent issue. | none |
| `units_approval` | Shows the units and their order. | "Build these units?" Rejected: back to `decompose` with the reason. |
| `construct` | Starts one `issue-to-merge` run per unit, in dependency order, and waits for them. | The units' own gates |
| `integrate` | Checks the merged units together against the intent. | "Is the intent met?" Rejected: back to `decompose` for the missing units. |

It needs two kworkflow features that `issue-to-merge` doesn't: a conversation stage that listens to a Slack thread, and a way for one run to start other runs and wait for them, either a workflow-call step or triggers on the issues it opens.

## The `deploy-watch` blueprint

| Stage | Does | Gate |
|---|---|---|
| `wait_rollout` | Waits for the deploy event or the rollout to finish. | none |
| `baseline` | Records the metrics that the change could affect, chosen from the pull request and the service's dashboards. | none |
| `watch` | Polls those metrics, for example every 2 minutes for 30 minutes, and compares them with the baseline. | none |
| `verdict` | Clear: comments on the pull request and ends. Regressed: goes to `revert_approval`. | none |
| `revert_approval` | Shows the metrics, the change, and a revert pull request. | "Revert PR #M?" |

The comparison is a deterministic threshold check on the queried numbers. A model chooses the metrics and writes the summary, but doesn't decide the verdict. It needs a delay step for the poll loop, and a compute step for the comparison.

## The `prototype` blueprint

A designer wants to try a change to a product, or build a proof of concept, and show it running to other people. The code may never reach production. [Issue #2](https://github.com/kworkflow-dev/software-factory/issues/2) has the full proposal.

| Stage | Does | Gate |
|---|---|---|
| `brief` | The coordinator agrees with the designer in the Slack thread what to build and who will see it. | "Build this?" |
| `repo` | Pushes to a `proto/<slug>` branch of the product's repository, or creates a repository from a template. | none |
| `build` | A coder agent builds it. A reply in the thread sends the stage round again with `continueFrom`. | none |
| `deploy` | Deploys the branch to a test environment and waits until it is healthy. | none |
| `proof` | Takes Playwright screenshots or a short video of the deployed app. | none |
| `share` | Posts the link, the screenshots and the commit to the thread and the issue. | "Share it, or another round?" Another round goes back to `build`. |
| `retire` | Keeps the run open while the prototype is deployed. | "Is this still in use?" |

The run merges nothing.

**Cleanup.** The factory doesn't tear prototypes down. `retire` is an approval whose policy sets kworkflow's `remind`, so a notifier asks the owner every 14 days whether the prototype is still in use. The blueprint's open runs are the list of live prototypes, and `listRuns` shows them. A person removes the deployment, then answers the task.

**Two factories.** When the product's repository exists, each prototype is a branch in it, and nothing merges to `main`. When none exists, `repo` creates one from a template in a configured organisation. Only this blueprint needs the GitHub App's permission to create repositories.

It needs the `proof` stage earlier in the rollout, the Slack bridge, and a way to deploy to the test environment. The coordinator's run tools and `remind` exist in kworkflow. The issue's open questions are how `deploy` works, who may open the link, and where screenshots live (open question 4).

## The `refactor` blueprint

This blueprint is a draft. A refactor changes many repositories at once, such as renaming an API that other repositories call. The run plans the change, opens one pull request per repository, and merges them in dependency order.

| Stage | Does | Gate |
|---|---|---|
| `plan` | An agent inventories the repositories and the change, and returns a plan with one unit per repository: the repository, the change, and the units it depends on. | none |
| `plan_approval` | Shows the plan. | "Refactor these repositories?" Rejected: back to `plan` with the reason. |
| `change` | For each unit, a coder changes the repository and opens a pull request. The item then waits for that pull request's CI and has it reviewed. | none |
| `cross_check` | An agent checks the pull requests together, for example by building each dependent repository against the changed ones. | none |
| `merge_order` | Shows the pull requests, their CI and review results, and the merge order. | "Merge in this order?" |
| `merge` | Merges the pull requests in dependency order, one at a time. | Behind `merge_order` |

**Workspaces in kagent 1.1.** In kagent 1.1's CRDs, `Agent.spec.workspace.repositories` and `SandboxTemplate.spec.workspace.repositories` take at most one repository. kagent clones it into `/data/workspace` during the agent's golden preparation. kagent resolves a branch or tag then, and the workspace doesn't follow later moves. kagent grants the repository's credential only to preparation. The credential is either `credentialRef`, a Secret that holds the full `Authorization` value, or `credentialProvider`, through the egress gateway. So the running agent can't push with it.

A spike on kagent 1.1.0 in a kind cluster tested this with an in-cluster Git server and a mock model. It found:
- **Each session gets its own copy of `/data/workspace`.** A file one session wrote wasn't in another session of the same Agent.
- **A prepared workspace goes stale.** kagent prepares it when the Agent is created, and again only when the Agent's spec changes. A push to the branch afterwards doesn't reach new sessions. Re-preparing took 18 to 45 seconds for a 100 MB repository. Agent status shows no commit, only revision hashes.
- **A running agent can clone and push through an EgressPolicy.** The policy adds the `Authorization` header for the Git host, and git sends a placeholder that the Harness's `GIT_CONFIG_*` env sets. A search of each sandbox's files and process environments didn't find the credential. This held in a prepared workspace and an empty one.
- **One agent turn cloned three repositories and pushed a branch to each.** The spike found no disk limit beyond the node's disk.
- **Files survive.** A second turn on the same context saw the first turn's files and clones, also after the session had suspended.
- **Snapshots are full copies.** Each suspend uploaded all of `/data`, about 315 MB for a 300 MB workspace, even with nothing changed.
- **Each session holds one actor,** which reserves 1 CPU and 1 GiB. A 4-CPU worker ran 4 at once, and golden preparation competes for the same slots.
- **A run can't pick the repository or the ref.** Both are fixed per Agent or SandboxTemplate. kagent#3971 (several repositories in one workspace) is open and needs design, with a draft in kagent#3994.
- **Changing the ref broke `kagent agent session upgrade` once.** The session stayed stuck, and the worker logged "workspace receipt conflicts with the configured source". Start new sessions instead.

**The design that follows.** One Agent with an empty workspace serves every repository. Each repository gets its own session, which clones that repository at run time through the EgressPolicy grant, makes the change and opens the pull request. Sessions are separate and run in parallel, so no Agent per repository is needed, nothing goes stale, and no session is upgraded. The costs:
- Every session clones from scratch.
- Every suspend uploads the whole workspace, so a session holds one repository, not all of them.
- The run's fan-out must stay under the worker pool's free actor slots.
- The EgressPolicy grant reaches every repository on the Git host it names for the whole session, so the GitHub App behind it is installed only on the repositories the blueprint may change.

`cross_check` is the one stage that needs several repositories together. It clones the changed branches into one session.

**Fan-out limits.** A `forEach` takes at most 200 items. Its item body is a list of agent, approval and `waitEvent` steps with no loop, so a pull request that fails review can't go back to its coder inside the item. Today a `forEach` stage compiles only as the one stage of its Workflow, with one step and `maxVisits: 1`, because of the stage history budget ([kworkflow#76](https://github.com/kworkflow-dev/kworkflow/issues/76)). So the stage graph above doesn't compile yet. Until #76 lands, the blueprint is either a linear Workflow with no rework loops, or a parent that starts a child run per repository, such as an `issue-to-merge` run. A large fan-out needs child runs anyway, to keep each repository's events out of the parent's history.

## The `swat` blueprint

This blueprint is a draft. A business problem, such as falling renewals in one segment or whether to enter a market, gets a team of agents that each work one angle at the same time. The run ends with a decision a person makes, not with code. The work the decision needs then runs through the other blueprints.

| Stage | Does | Gate |
|---|---|---|
| `frame` | The coordinator works with the people in the Slack thread on the problem, the metric that shows it is solved, the constraints, the business owner, and a time box. | "Is this the problem?" |
| `investigate` | Agents work in parallel, one per angle: the numbers from metrics and BI, the customers from support tickets and the CRM, the market from web research, and earlier decisions from documents and memory. Each returns findings with their sources. | none |
| `synthesize` | An agent turns the findings into two to four options, each with its evidence, cost and risk, and recommends one. | none |
| `challenge` | A red-team agent, isolated from `synthesize`, tries to break the recommendation. Missing evidence sends the run back to `investigate`, at most twice. | none |
| `decide` | The business owner reads the brief. | "Which option?" They pick one, send the run back to `investigate` with what is missing, or drop the problem. |
| `act` | Opens the issues the decision needs, which start `ai-dlc` or `issue-to-merge`. It publishes the brief and schedules a check of the metric after the time the decision gives it. | none |

**Rules.**
- The `investigate` agents read only. They reach data through MCP servers scoped to this blueprint, such as a warehouse or BI tool, the CRM, the support desk and web search. Customer data stays in `data`, never in an agent's instructions.
- Every claim in the brief cites its source, so the owner can check it. `challenge` refuses a claim without one.
- The time box is the run's deadline. At the deadline, the run goes to `decide` with what it has, and the brief says what is missing.
- A person decides. No agent picks the option or opens the work before `decide` is answered.

**What kworkflow needs.** The four `investigate` branches are a `parallel` step, which exists. The loop from `challenge` back to `investigate` needs a `parallel` stage in a graph that loops, which waits on [kworkflow#76](https://github.com/kworkflow-dev/kworkflow/issues/76). Until then, the loop can be dropped, and `decide` sends the run back. The check of the metric after the decision is a schedule, or a `waitEvent` with a long timeout.

## Proportionate oversight

Not every change needs every stage. The factory scales its stages to each change's risk, following [SCOPE](https://michaelagreiler.com/scope/) ("Staged Change Oversight with Proportionate Escalation", Michaela Greiler, 2026). SCOPE is a candidate model. It names the dimensions and the review stages, and leaves the levels and thresholds to each team, so the values below are this factory's choices.

**Two dimensions, each low, medium or high:**
- **Change risk:** what happens if the change goes wrong. Low is limited and easy to undo. High is serious or hard to reverse.
- **Alignment need:** how much shared understanding the change needs. Low is a familiar, local change. High means the team needs a new shared picture: a new concept, an API change, or work across ownership boundaries.

**Who sets the level.** `intake` plays SCOPE's "initial review":
1. Deterministic signals set a floor. A blueprint value lists sensitive paths, such as `api/`, `deploy/crds/`, `charts/`, migrations and auth code. A change that touches them is at least medium risk, and dependency changes raise the floor too. At intake only the issue exists, so the floor comes from the areas the issue names. Once there is a diff, `review` checks the paths it touches and can raise the risk. A deterministic path check replaces that judgment when kworkflow has a tool step.
2. The intake agent assesses both dimensions and can only raise them above the floor.
3. A `risk/*` or `alignment/*` label set by a person overrides both.

The result is the run's **oversight record**: the two levels, the signals behind them, and who set them. It is written to a section of the pull request body, so every reviewer sees it. A later stage can raise the level, for example when review finds the change touches more than intake thought. Only a person can lower it.

**What each level adds:**

| | Low | Medium | High |
|---|---|---|---|
| Alignment need adds | nothing | a short plan in the issue | `spec` and `plan_approval` |
| Change risk adds | one agent review | an adversarial agent review, isolated from the first | both agent reviews, an independent human review by someone other than the merge approver, and a `deploy-watch` run after merge |

Every change keeps CI, one agent review and the human merge gate. SCOPE is explicit that an agent review "cannot provide accountability", so a person always approves the merge. The merge gate plays SCOPE's developer review: the approver takes responsibility for the change.

Low risk, low alignment is the fast path: `intake`, `implement`, `ci`, `review`, `approve`, `merge`.

**Asking for a person at any level.** Risk is one signal for a human review. Others can trigger it whatever the risk level:
- a review agent returns `needs_human`, because it can't judge something, such as a security trade-off, a product decision, or code it doesn't understand;
- the issue or pull request has a `needs-human-review` label, which the trigger maps to `input.needsHuman`.

Each signal routes to `independent_review`, and the gate shows which signal asked for it. The signals are values a transition reads, so a blueprint can add its own, such as a low confidence score from a review agent, without changing the engine.

## How a stage decides where to go

Each transition reads the result of one of three kinds of decision. A transition can combine them, such as "the review approves, CI passed, and the risk is low".

| Kind | Example | How it runs | What the transition reads |
|---|---|---|---|
| **An agent's judgment** | A code review whose answers to its findings are good enough to merge, or that asks for a person | An agent stage, with an LLM | An enum the agent returns, such as `verdict: approve \| changes \| needs_human` |
| **A deterministic check** | e2e tests pass. An error rate hasn't moved for 30 minutes. | A `waitEvent` on CI, or a poll loop with a delay step and a compute step | The event's fields, or the computed comparison |
| **A decision model** | Should this release be promoted? | A trained model, such as a classifier or a canary scorer, called without an LLM | The model's label and score |

### An agent's judgment

A model already decides some transitions: `intake` sets the levels, and `review` sets the verdict. The factory allows that under three rules:
1. **The agent chooses from a closed set.** Its answer is an enum field, and each value maps to a declared transition. A missing or unknown value fails the run, so a malformed answer can't pick an edge by accident.
2. **The graph stays fixed.** An agent never adds a stage or names a target that isn't in the Workflow.
3. **The choice is recorded.** The answer is in the stage's output, and the transition taken is in the run's history.

Routing by prose, where a model reads a free-text condition and picks the next step, stays out. Warp's factories do that, and it makes a run's path impossible to predict or replay.

### A deterministic check

Today kworkflow can wait for an event, such as a CI result, and test its fields. "A metric hasn't changed in 30 minutes" also needs a delay step, so a stage can poll, and a compute step, so a stage can compare numbers without a model. Both are missing (see [What kworkflow needs](#what-kworkflow-needs)). Until they exist, an agent with a Grafana tool can run the query and return the numbers, and the transition compares them in CEL. The agent then only fetches. It doesn't judge.

### A decision model

A decision model isn't an agent. It takes structured input, such as metric deltas, and returns a label and a score, with no conversation. kagent runs conversational agents, so it is the wrong place for it. There are three ways to call one:

1. **A tool step that calls a model server.** The model runs behind a standard inference API, such as KServe's or an OpenAI-compatible endpoint. A deterministic kworkflow step sends the input and records the label. No LLM, no harness, and the call is recorded in history. This is the recommended route. It needs kworkflow's tool step, which is also how safe outputs work.
2. **A custom kagent harness.** A `byo` harness wraps the model behind A2A, so it looks like an agent. It works with today's agent step, but adds a session, a sandbox and a conversation the model doesn't need.
3. **An MCP tool that an agent calls.** This puts an LLM in front of the model, which is what a decision model is meant to avoid.

For promotion specifically, an existing tool may already be the decision model. Argo Rollouts' analysis and Flagger's canary checks score a rollout against metrics and record pass or fail. The factory's `deploy-watch` can wait for their result as an event, instead of running its own model.

## What each agent sees

An agent sees only what its stage passes it. Each agent stage opens a new session unless it sets `continueFrom`, and its `message` and `data` templates name exactly what it reads. Nothing is handed on by default.

This matters most for reviews. An adversarial reviewer should judge the change, not the author's reasoning. So review stages:
- never set `continueFrom`;
- read the pull request through their tools, and get only its number and the issue's acceptance criteria in `data`;
- never read `implement`'s `output.text`, or another reviewer's output.

Two reviewers in a row, for example a correctness review and an adversarial one, run as two stages, or as a `parallel` stage so neither sees the other's findings.

kworkflow could enforce this with an `isolated: true` flag on an agent stage. The compiler would then reject any template in that stage that reads another agent stage's output. Until then, the blueprint's CI checks it with a lint.

## Taking over from an agent

When a run is stuck, or a person wants to finish the work themselves, the `handoff` stage gives them a workspace:
- a development environment on the pull request's branch, built from the same devcontainer image the coding agent runs in, so the tools and versions match. Coder workspaces and GitHub Codespaces both build from a devcontainer;
- the spec, the plan and a link to the agent's conversation, so the person sees what was tried.

The person pushes to the branch and answers the `handoff` gate. Resuming sends the run back to `ci`, and the run continues from there with the person's commits.

A lighter option is to keep talking to the same agent session in the kagent UI, which uses the same conversation as `continueFrom`.

## People in the loop

- **Slack is the first chat client.** Each run gets a thread. The bridge posts stage changes. A reply in the thread goes to the run as the person who wrote it. A gate appears with Approve and Reject buttons, and the server checks a click the same way it checks an answer in the inbox.
- **Who may steer a run** is set per Workflow by `conversation.allowedSenders`: the person who started it, a policy's approvers, or named users and groups.
- **The inbox** stays the fallback for every gate. A terminal client is optional.
- **Where messages land.** See [Steering a run](#steering-a-run).

### @factory, a teammate in Slack

People should be able to work with the factory the way they work with a colleague: mention `@factory` in a channel, ask it for something, ask how it's going, and get a reply in the same thread. These are the behaviours that make it feel like a teammate:
- **Takes requests.** "@factory can you fix the flaky budget test?" It asks what it needs to know, then opens an issue and starts `issue-to-merge`, or says why it won't.
- **Knows where its work stands.** "@factory where's #86 at?" It answers from the run's real state, in a sentence, with a link.
- **Speaks up in the run's thread.** It posts when a stage starts and ends, when CI fails, and when it needs a person. Each update says what happened and what comes next, not raw events.
- **Asks, rather than guesses.** An agent's question arrives in the thread, addressed to the person who can answer it.
- **Takes direction mid-run.** A reply in the thread reaches the agent working on the change (see [Steering a run](#steering-a-run)).
- **Hands off cleanly.** When it's stuck, it says what it tried and offers the `handoff` workspace.
- **Remembers the team.** It knows the repositories, who owns what, and earlier decisions, through kagent's memory and the trackers it can read.

It never approves on anyone's behalf. Gates stay buttons a person clicks.

### How @factory is built

Two ways to build it, recommended first.

**Option A: a thin bridge in front of a coordinator agent.**

```
Slack ──► bridge (no model: Socket Mode, identity mapping, buttons)
            ├─ gate button or slash command ───► kworkflow API, as the person who clicked
            ├─ message in a run's thread ──────► kworkflow run messages, attributed to the sender
            ├─ @factory mention or DM ─────────► coordinator agent (kagent, A2A), with the sender's identity
            └─ run status events ──────────────► coordinator, which writes the update in the thread
coordinator ──MCP──► kworkflow: startRun, runStatus, listRuns, sendToRun
stages ──A2A──► coder, reviewer, adversary and the other subagents
```

- The **bridge** is a small deterministic service. It maps a Slack user to a person, and kworkflow checks that mapping through its impersonation rules. Anything that carries authority, such as a gate click, goes straight from the bridge to kworkflow, with no model in between.
- The **coordinator** is a kagent agent named `factory`. It holds the conversation: it reads mentions, asks questions, starts runs and writes the status updates in each thread. It has no tool that answers a gate. Asked to approve something, it replies with the gate's own buttons.
- **Stages** keep routing the work. The coordinator starts and reports on runs. It doesn't decide which subagent works next, because that would make an LLM route the SDLC.
- The **run's state** lives in kworkflow, not in the coordinator's session. If the coordinator's session is reset, it reads the state back through `runStatus`.

**Option B: the coordinator is the bridge.** A kagent agent receives Slack events directly, through a Slack MCP server or kagent's own Slack integration if it has one, and calls kworkflow for everything.
- Fewer services to run, and every interaction is conversational.
- An LLM sits in the path of every gate answer. A message such as "lgtm, ship it", or text quoted from an issue, could lead the model to answer a merge gate. Gates would lose their guarantee of a signed, attributable answer from a person.
- Every Slack event costs a model call, including status updates that need none.

Option A keeps the teammate experience, which comes from the coordinator, and keeps gates out of the model's reach. Option B is worth revisiting only if the bridge's cost of running turns out higher than expected.

**What kagent already offers (checked 2026-12-19 against v1.1.0).** kagent ships no Slack integration. The 0.x `AgentHarness` Slack channel was removed in 1.0, a community Slack bot ([kagent#1017](https://github.com/kagent-dev/kagent/pull/1017), now `apexlnc/kslack`) closed unmerged and speaks the 0.x approval format, and `kagent-dev/a2a-slack-template` is a one-command sample. No Slack MCP server can post Block Kit buttons, and MCP can't push a mention to an agent, so Option B would need a bridge anyway.

kagent does cover the coordinator's side of Option A:
- the `factory` agent, with kworkflow's MCP tools through a `RemoteMCPServer`;
- one kagent session per Slack thread, keyed by the thread;
- memory;
- the 1.x human-in-the-loop extension, so the bridge can relay the coordinator's questions into the thread and send the answer back on the same task;
- attributing each session to a person, through `X-User-Id` in kagent's default auth mode, or a per-user token behind a trusted proxy.

So the bridge is ours to build, as one small Go service. It handles:
- Slack events over Socket Mode;
- the map from a Slack user to a person;
- routing with no model in it;
- relaying the coordinator's questions;
- run threads and their gate buttons.

kslack's thread-to-session keying and CAIPE's Slack bot (`cnoe-io/ai-platform-engineering`, fail-closed on-behalf-of authorization) are worth copying as patterns, not deploying.

kagent's default auth mode trusts `X-User-Id` from anyone who can reach its controller. Until the bridge moves to per-user tokens behind a trusted proxy, a NetworkPolicy must let only the bridge reach kagent's A2A port. Gate authority doesn't depend on this, because gate clicks go from the bridge to kworkflow directly.

### Steering a run

A message in a run's thread is steering: "use the existing helper in pkg/foo", "skip the docs change". Two ways to deliver it, simpler first:
1. **Queued for the next agent visit.** kworkflow stores the message on the run, attributed to its sender. The next `implement` or `spec` visit receives the queued messages in its `data`. No interrupts are needed, because the agent reads them at the start of its next turn. A message waits until that stage runs again.
2. **Listening stages.** A stage marked `listen: true` delivers each thread message to the agent as its next turn while the stage is running. This is closer to talking to the coder live. It needs queueing while a turn runs, which the busy-session handling built for `continueFrom` already covers.

`issue-to-merge` starts with the first. `ai-dlc`'s `elaborate` stage needs the second.

## Integrations

| Integration | Agents use (MCP) | The workflow does without a model | Events in |
|---|---|---|---|
| GitHub | read issues, PRs, diffs and checks; comment; push; open a PR | merge, label, comment (tool step, later) | `github` webhook profile: issues, pull_request, workflow_run, issue_comment |
| Slack | read a thread, reply, look up a user | post status and gate summaries | Socket Mode, through the kworkflow bridge |
| Jira | read, comment, transition, attach | transition, comment | Jira webhooks |
| Kubernetes, for dev and test | get, describe, logs and events; helm into a per-run namespace | create and delete the namespace; run a test Job and wait for it | Job completion |
| Grafana | query metrics and logs | annotate deploys; check a query against a threshold | Alertmanager and Grafana alerts |

Trackers plug in through a normalised work item: `{id, title, body, url, labels, assignee, tracker}`. The trigger maps each tracker's event into it, and no stage calls a tracker directly. GitHub Issues comes first, then Jira, then Linear, each proven in a sandbox project.

## Proof of work

A `proof` stage, after `review` and before `approve`, records evidence:
- Playwright screenshots or video for web changes, from a sandbox with headless Chromium;
- `vhs` terminal recordings for CLI and TUI changes.

Artifacts go to S3-compatible storage under a per-run prefix. One comment on the pull request links them, with the commands run, the commit SHA and the test results. In the first version, the CI result and the review summary are the proof, and the `proof` stage comes later.

## Safety

- **Agents read, the workflow writes.** Review and intake agents get read-only credentials. Writers get the narrowest token their stage needs. Later, agents propose writes as structured intents, and a deterministic tool step checks each one against the stage's allowlist and performs it, so a merge can only happen behind the gate.
- **Credentials.** Tokens live in Secrets, scoped per blueprint. Where kagent's egress gateway supports it, the agent sees a placeholder and the gateway adds the real credential per host.
- **Network.** Each blueprint sets the hosts its agents may reach, at blueprint and stage scope. A deny at either scope wins.
- **Untrusted input.** Issue bodies, comments, Slack messages and webhook payloads go in an agent's `data`, never in its instructions. Public repositories keep interaction limits and required review on `main`.
- **Per-tool policy.** Each tool is allowed, needs approval, or is blocked. "Needs approval" becomes a kworkflow gate.
- **Model budget.** Each consumer has its own key and spend cap. Running out of credit is a named failure that pauses the trigger, not a step that retries forever. Low-stakes agents can fall back to a local model. Gate, review and merge stages never do.

## Limits

These limits come from measuring kworkflow 0.23 on a dev server, 11 days of real runs, and recent pull request timelines ([kworkflow#76](https://github.com/kworkflow-dev/kworkflow/issues/76)).

| Design | Typical (one day) | Heavy (multi-day) |
|---|---|---|
| `issue-to-merge` | about 300 events, 0.35 MB | about 2,300 events, 5 MB |
| Per-file review, 7 files, 2 passes | about 90 events | 100 files, 7 passes: 3,560 events |
| Slack conversation | 20 messages: about 800 events | 200 messages: about 7,500 events |

- `issue-to-merge` fits kworkflow's 8,000-event budget at every percentile seen.
- **Bytes bind before events.** A run's result holds every step's output. Without external storage, a result over 1.5 MiB fails the run with `ResultTooLarge`, and an agent reply over 256 KiB fails its step with `OutputTooLarge` ([kworkflow#91](https://github.com/kworkflow-dev/kworkflow/pull/91), which fixed the stuck runs in #77). Agents keep replies short and put logs, diffs and recordings in storage as links.
- Most of `issue-to-merge`'s bytes are GitHub CI events. The CI wait takes only completed runs of one named workflow.
- A long Slack conversation, as in `ai-dlc`'s `elaborate`, needs continue-as-new. A per-file review over about 30 files needs a child workflow per item. Both are open in kworkflow#76.
- A gate open for more than 6 days ends the agent's session, so `continueFrom` starts a new conversation after it.

## What kworkflow needs

| Need | kworkflow work | Needed for |
|---|---|---|
| Stages, transitions, visit counts | done: #71, #82 | `issue-to-merge` |
| `continueFrom` | done: #84 | `issue-to-merge` |
| Fix stuck oversize runs | done: #91 fixed #77 | `issue-to-merge` |
| Unknown fields on a step result | #78 | safe `visits` guards |
| Run status | done: #88 | Slack, the coordinator |
| Messages queued on a run for the next agent visit | done: #92 | steering `issue-to-merge` |
| Starting a run by API, `POST /v1/runs` | done: #98 | starting by hand |
| The coordinator's MCP run tools | done: #99 | @factory, Slack starts |
| Recording the person behind a coordinator's start | #93 item 2 | `excludeInitiator` on runs the coordinator starts |
| Slack bridge | #67, #93 items 1 to 3 | @factory, Slack gates and steering |
| Jira webhook profile | to file | Jira starts |
| Listening conversation stage | #67 | `ai-dlc` |
| Workflow-call step, or a run that waits on runs it starts | roadmap | `ai-dlc` |
| Delay step and compute step | roadmap, to file | `deploy-watch` |
| Tool step with safe outputs | roadmap, to file | merges without an agent |
| Cleanup stage that always runs | to file | Kubernetes dev and test |
| `isolated` agent stages, a `decide` step | to file | reviews, model decisions |
| Separation of duties across gates, so the independent reviewer can't also approve the merge | to file | high-risk changes |
| Measured budget, `forEach` items | #76 | per-file review, `refactor` |
| A child run per `forEach` item, or a `forEach` stage in a looping graph | #76 | `refactor` |
| Model-quota failure and trigger auto-pause | to file | model budget |
| Offline `kworkflow compile -f` | roadmap | this repository's CI |
| API review before v1beta1 | #83 | every blueprint |

## Rollout

1. The repository skeleton: library chart, CI, and the linear `pr-review` and `ci` blueprints.
2. The pilot, a first cut of `issue-to-merge` on kworkflow-dev/kworkflow itself. A `factory` label on an issue starts a run. A coder opens a pull request, and the run loops on CI and on review, with review capped at 3 visits. A gate then names the owner, and the owner merges by hand. The run has no `merge` stage, so the gate and the manual merge are what protect `main`. The coder runs on a local Qwen 4 model at first. Review stays on a hosted model, as [Safety](#safety) requires.
3. The rest of the small path: `intake`, the oversight levels and the `merger` agent.
4. The large path: `spec` and `plan_approval`.
5. Slack: threads, gate buttons, and starting a run from the coordinator.
6. `handoff`, Jira starts, `proof`, then the tool step for merges.
7. `deploy-watch`.
8. `ai-dlc`.
9. `prototype`, then `refactor`.
10. `swat`, once the data sources it reads have MCP servers.

Before agents push code, the owner installs the factory's GitHub App on kworkflow-dev, adds rulesets requiring review on `main`, creates the Slack app, and sets the model spend caps.

## Later

- **Open Factory Spec.** `kworkflow convert ofs` translates Warp's `factory.yaml` to and from Workflows. CEL goes in `x-kworkflow` keys, and prose conditions become TODO stubs.
- **Scorers.** Compare models and harnesses on the same issues, through the agent-evals plan.
- **Linear** as a tracker.

## Open questions

1. Answered. kagent 1.1 accepts a new message on a finished task's context, and kworkflow's `continueFrom` relies on it (kworkflow#84).
2. Can an agent's output be checked against a schema, so CEL can rely on `verdict`, `risk` and `alignment`? Until then, a missing field makes the transition's condition fail, which fails the run.
3. Should the merge gate ask again when the head commit changes after approval? Until it does, branch protection that dismisses stale reviews covers it.
4. Where do proof artifacts live for public repositories: signed URLs, or an authenticated viewer?
5. Which workspace does `handoff` open by default: Coder, Codespaces, or a local devcontainer?
6. Does `ai-dlc` start its unit runs through a workflow-call step, or by opening labelled issues that `issue-to-merge`'s trigger picks up? The second needs no new kworkflow feature, but the parent run then waits on events, not on its children.
7. Answered. `refactor` uses one Agent with an empty workspace, and a session per repository that clones it at run time. See [The `refactor` blueprint](#the-refactor-blueprint).
8. Which data sources does `swat` read first, and who may see a brief that quotes customer data?
