#!/usr/bin/env ruby
# Edits a copy of the issue-to-merge Workflow and checks that tla/check-drift.rb fails on
# each edit and passes on the unedited copy. Run from the repository root.
require "yaml"
require "tmpdir"

EDITS = {
  "nothing" => ->(s) {},
  "onDeadline: fail on maintainers" => ->(s) { s["humanPolicies"]["maintainers"]["onDeadline"] = "fail" },
  "retry on review" => ->(s) { s["stages"]["review"]["retry"] = { "maxAttempts" => 2 } },
  "plan_approval's policy" => ->(s) { s["stages"]["plan_approval"]["approval"]["policy"] = "reviewers" },
  "ci's correlation reads another field" => lambda { |s|
    c = s["stages"]["ci"]["waitEvent"]["correlation"]
    c["value"] = c["value"].sub("headSha", "sha")
  },
  "ci's filter" => ->(s) { s["stages"]["ci"]["waitEvent"]["filter"] = "event.type == 'workflow_run.completed'" },
  "a stage's kind" => lambda { |s|
    s["stages"]["merge"] = { "approval" => { "policy" => "maintainers", "title" => "Merge?" }, "next" => [{ "to" => "end" }] }
  },
  "a policy's groups" => ->(s) { s["humanPolicies"]["reviewers"]["groups"] = ["maintainers"] },
  "a policy's users" => ->(s) { s["humanPolicies"]["reviewers"]["users"] = ["ann"] },
  "a policy's separationOfDuties" => ->(s) { s["humanPolicies"]["maintainers"]["separationOfDuties"] = "excludeInitiator" },
  "a policy's deadline" => ->(s) { s["humanPolicies"]["maintainers"]["deadline"] = "48h" },
  "an agent's data" => ->(s) { s["stages"]["review"]["agent"]["data"]["acceptanceCriteria"] = "${{ input.issue.body }}" }
}.freeze

doc = File.read("docs/design.md")
block = doc.scan(/```yaml\n(.*?)```/m).map(&:first).find { |y| y.include?("name: issue-to-merge") }
failed = false
Dir.mktmpdir do |dir|
  EDITS.each do |name, edit|
    wf = YAML.safe_load(block)
    edit.(wf["spec"])
    path = File.join(dir, "design.md")
    File.write(path, "```yaml\n#{wf.to_yaml.sub(/\A---\n/, '')}```\n")
    passed = system("ruby", "tla/check-drift.rb", path, out: File::NULL, err: File::NULL)
    want = name == "nothing"
    failed ||= passed != want
    puts "#{passed == want ? 'ok  ' : 'FAIL'}  #{name}: check-drift.rb #{passed ? 'passes' : 'fails'}"
  end
end
exit 1 if failed
