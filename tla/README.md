# TLA+ models of the blueprints

Each directory models one blueprint in [docs/design.md](../docs/design.md) as a TLA+ spec,
and TLC checks the spec's rules. The environment chooses every agent reply, CI conclusion,
gate answer, missed deadline and agent failure, so TLC tries each order of them.

| Directory | Models | States TLC checks |
|---|---|---|
| [issue-to-merge](issue-to-merge/README.md) | The Workflow YAML, with kworkflow's stage semantics | 13,049,963 |
| [ai-dlc](ai-dlc/README.md) | The stage table | 324 |
| [deploy-watch](deploy-watch/README.md) | The stage table | 36 |
| [prototype](prototype/README.md) | The stage table | 27 |
| [refactor](refactor/README.md) | The stage table, for three repositories | 124 |
| [swat](swat/README.md) | The stage table and its rules | 354 |

Each directory holds:
- `<Spec>.tla`, the model and its rules.
- `<Spec>.cfg`, the rules that hold. TLC must pass it.
- `breaks.txt`, the rules the design breaks today, one `INVARIANT` or `PROPERTY` per line.
  TLC must still find a counterexample for each. When a design change fixes one, the check
  fails until you move the rule into `<Spec>.cfg`. A third word, `intended`, marks a rule
  the design breaks on purpose.
- `view.mjs`, the labels for the chart.
- `README.md`, the chart and the shortest path to each broken rule.

Only `issue-to-merge` models a Workflow, and only its spec has a drift check against the
design. The other five model their stage tables, so a gate there holds only because the
table puts it before the action, and nothing fails when the table changes and the spec
doesn't. A table outcome with no next stage would go to `unspecified` and break
`EveryOutcomeHasANextStage`, and a loop with no cap would break `Terminates`. Every table now
names both, so these rules hold, except that prototype's `retire` stays open on purpose.

## Run TLC

You need Java 11 or later and `tla2tools.jar` v1.7.4, which CI downloads with its SHA-256:

```sh
curl -fsSLo tla2tools.jar https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  tla2tools.jar" | shasum -a 256 -c -
```

Check every spec as CI does, from the repository root:

```sh
sh tla/check.sh tla2tools.jar
```

Check one config:

```sh
cd tla/swat
java -Xmx8g -XX:+UseParallelGC -cp ../../tla2tools.jar tlc2.TLC -workers auto -config Swat.cfg Swat.tla
```

To see one broken rule's counterexample, write a config with the `CONSTANTS` and
`SPECIFICATION` lines of `<Spec>.cfg` and that rule's line from `breaks.txt`, and run TLC on it.
Leave out `VIEW` and `CONSTRAINT`. `check.sh` builds these configs the same way.

## Keep the issue-to-merge model in step with the design

`IssueToMerge.tla` holds the Workflow's `next` lists in `Transitions`, copied from the YAML.
`Settings` holds the rest of what the model depends on: each stage's kind, policy, `if`,
`maxVisits`, `timeout`, `retry`, `onReject`, `onTimeout`, wait correlation and filter, and agent
`data`, and each human policy's groups, users, deadline, `onDeadline` and
`separationOfDuties`. `check-drift.rb` reads the Workflow block in `docs/design.md` and fails
when either differs. `check-drift-test.rb` edits a copy of the Workflow in each of those
places and checks that `check-drift.rb` fails on every edit:

```sh
ruby tla/check-drift.rb           # compare
ruby tla/check-drift.rb --print   # the TLA+ text the YAML implies
ruby tla/check-drift.rb --mermaid # the stage graph, as Mermaid
ruby tla/check-drift-test.rb      # check that each kind of edit fails the drift check
```

The spec's `Eval` gives each `when` its meaning. A `when` that `Eval` doesn't know stops TLC
with an error, so a changed condition needs a change to `Eval` too. The kind, the correlation
and `onDeadline` work the same way, through `AgentStages`, `CiHeadFrom` and
`FailsOnDeadline`. A changed deadline, group or filter fails only the drift check, because
the model has no clock, people per group or event payloads.

## Draw the charts

The charts come from the `pstack:statechart` skill. Its command takes the spec, a config with
every rule from `<Spec>.cfg` and `breaks.txt`, and the view:

```sh
statechart tla/swat/Swat.tla --config chart.cfg --view tla/swat/view.mjs --out /tmp/swat-chart
```
