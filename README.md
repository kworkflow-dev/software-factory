# software-factory

Reusable blueprints for running a software development lifecycle with agents on
[kworkflow](https://github.com/kworkflow-dev/kworkflow) and [kagent](https://github.com/kagent-dev/kagent).
Each blueprint is a Helm chart in an OCI registry. It installs the workflows and agents for one
part of the lifecycle. The first, `issue-to-merge`, takes a ready issue to a merged pull request.

The project is at the design stage, and no chart exists yet. The design is in
[docs/design.md](docs/design.md).

| Blueprint | Does | Status |
|---|---|---|
| `issue-to-merge` | Takes an issue to a merged pull request. A first cut is the pilot. | designed, pilot run once |
| `pr-review` | Classifies a pull request's review depth and merge class, reviews it, and replies in its conversation. | rollout step 1 |
| `ci` | Tells a flaky CI failure from a real one, re-runs a flaky check once, and reports. | rollout step 1 |
| `ai-dlc` | Turns a Slack conversation into an approved intent, then builds its units of work. | designed, rollout step 4 |
| `deploy-watch` | Watches a deploy's metrics. | designed |
| `prototype` | Deploys a designer's prototype to a test environment and shares screenshots. | [issue #2](https://github.com/kworkflow-dev/software-factory/issues/2) |
| `refactor` | Changes many repositories in waves, such as adopting gRPC or replacing an API version. | draft, waiting on a kworkflow step that starts another Workflow |
| `swat` | Works a business problem with a team of agents, to a decision a person makes. | draft |
| `dependency-update` | Reviews and merges Renovate updates, and turns security advisories into issues. | draft, review path at rollout step 5 |
| `release` | Cuts a release with release-please and rolls it out, watched by `deploy-watch`. | draft |
| `incident` | Investigates a firing alert, mitigates it with approval, and files the follow-up. | draft |
| `agent-evals` | Scores model configurations on the same tasks. | draft |

## License

Apache License 2.0. See [LICENSE](LICENSE).
