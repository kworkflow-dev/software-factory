#!/usr/bin/env ruby
# Fails when the issue-to-merge Workflow in docs/design.md and the Transitions and Settings
# in tla/issue-to-merge/IssueToMerge.tla disagree. Run from the repository root.
# --print writes the TLA+ text the design's YAML implies, and --mermaid its stage graph.
# An argument that isn't an option names the design file to read instead of docs/design.md.
require "yaml"

KINDS = %w[agent approval waitEvent parallel forEach].freeze
POLICY_KEYS = %w[groups users deadline onDeadline separationOfDuties].freeze

def norm(v)
  (v.is_a?(Array) ? v.join(", ") : v).to_s.gsub(/\s+/, " ").strip
end

def workflow(path)
  block = File.read(path).scan(/```yaml\n(.*?)```/m).map(&:first).find { |y| y.include?("name: issue-to-merge") }
  abort "#{path}: no issue-to-merge Workflow block" unless block
  YAML.safe_load(block)["spec"]
end

def stage_settings(name, stage)
  kind = KINDS.find { |k| stage.key?(k) }
  body = stage[kind] || {}
  wait = stage["waitEvent"] || {}
  {
    "kind" => kind,
    "policy" => body["policy"],
    "if" => stage["if"],
    "maxVisits" => stage["maxVisits"],
    "timeout" => stage["timeout"],
    "retry" => stage.dig("retry", "maxAttempts") || stage["retry"],
    "onReject" => body["onReject"],
    "correlation" => wait.dig("correlation", "value"),
    "filter" => wait["filter"],
    "onTimeout" => wait["onTimeout"]
  }.merge((body["data"] || {}).transform_keys { |k| "data.#{k}" })
    .reject { |_, v| v.nil? }.map { |k, v| [name, k, norm(v)] }
end

def design_rows(spec)
  transitions = spec["stages"].flat_map do |name, stage|
    stage["next"].map { |t| [name, norm(t["when"]), t["to"]] }
  end
  settings = [["", "start", spec["start"]]]
  (spec["humanPolicies"] || {}).each do |policy, p|
    POLICY_KEYS.each { |k| settings << ["policy:#{policy}", k, norm(p[k])] if p.key?(k) }
  end
  spec["stages"].each { |name, stage| settings.concat(stage_settings(name, stage)) }
  [transitions, settings]
end

def spec_rows(path, name)
  body = File.read(path)[/^#{name} ==\s*<<\n(.*?)^\s*>>\s*$/m, 1]
  abort "#{path}: no #{name} definition" unless body
  body.scan(/<<\s*"([^"]*)",\s*"([^"]*)",\s*"([^"]*)"\s*>>/)
end

def tla(name, rows)
  "#{name} == <<\n" + rows.map { |r| "    <<#{r.map { |v| %("#{v}") }.join(', ')}>>" }.join(",\n") + "\n  >>"
end

design = ARGV.reject { |a| a.start_with?("--") }.first || "docs/design.md"
transitions, settings = design_rows(workflow(design))
if ARGV.include?("--mermaid")
  puts "stateDiagram-v2", "  [*] --> #{settings.first[2]}"
  transitions.each do |from, w, to|
    puts "  #{from} --> #{to == 'end' ? '[*]' : to}#{w.empty? ? '' : ": #{w.gsub(/steps\.|\.output|\.data/, '').gsub(':', '')}"}"
  end
  exit
end
if ARGV.include?("--print")
  puts tla("Transitions", transitions), "", tla("Settings", settings)
  exit
end
spec = "tla/issue-to-merge/IssueToMerge.tla"
ok = true
{ "Transitions" => transitions, "Settings" => settings }.each do |name, want|
  have = spec_rows(spec, name)
  next if have == want
  ok = false
  warn "#{name} in #{spec} differs from the Workflow in #{design}."
  (want - have).each { |r| warn "  only in the design: #{r.inspect}" }
  (have - want).each { |r| warn "  only in the spec:   #{r.inspect}" }
  warn "  same rows, different order" if (want - have).empty? && (have - want).empty?
end
abort "Update the spec to match, then rerun TLC. ruby tla/check-drift.rb --print shows the design's rows." unless ok
puts "IssueToMerge.tla matches #{design}"
