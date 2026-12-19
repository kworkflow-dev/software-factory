# software-factory

Reusable blueprints for running a software development lifecycle with agents on
[kworkflow](https://github.com/kworkflow-dev/kworkflow) and [kagent](https://github.com/kagent-dev/kagent).
Each blueprint is a Helm chart in an OCI registry. It installs the workflows and agents for one
part of the lifecycle. The first, `issue-to-merge`, takes a ready issue to a merged pull request.

The project is at the design stage, and no chart exists yet. The design is in
[docs/design.md](docs/design.md).

## License

Apache License 2.0. See [LICENSE](LICENSE).
