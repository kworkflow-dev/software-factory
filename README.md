# software-factory

Reusable blueprints for running a software development lifecycle with agents on
[kworkflow](https://github.com/kworkflow-dev/kworkflow) and [kagent](https://github.com/kagent-dev/kagent).
Each blueprint is a Helm chart in an OCI registry. It installs the workflows and agents for one
part of the lifecycle. The first, `issue-to-merge`, takes a ready issue to a merged pull request.

The project is at the design stage, and no chart exists yet. The design is in
[docs/design.md](docs/design.md).

| Blueprint | Does | Status |
|---|---|---|
| `issue-to-merge` | Takes an issue to a merged pull request. A first cut is the pilot. | designed, pilot next |
| `pr-review` | Reviews a pull request and replies in its conversation. | rollout step 1 |
| `ci` | Handles CI on a pull request. | rollout step 1, stages not written |
| `ai-dlc` | Turns a Slack conversation into units of work. | designed |
| `deploy-watch` | Watches a deploy's metrics. | designed |
| `prototype` | Deploys a designer's prototype to a test environment and shares screenshots. | [issue #2](https://github.com/kworkflow-dev/software-factory/issues/2) |
| `refactor` | Changes many repositories and merges them in order. | draft, waiting on kworkflow#76 |
| `swat` | Works a business problem with a team of agents, to a decision a person makes. | draft |

## License

Apache License 2.0. See [LICENSE](LICENSE).
