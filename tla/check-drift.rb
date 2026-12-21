#!/usr/bin/env ruby
# Fails when the issue-to-merge Workflow in docs/design.md and the Transitions and Settings
# in tla/issue-to-merge/IssueToMerge.tla disagree. Run from the repository root.
# --print writes the TLA+ text the design's YAML implies, and --mermaid its stage graph.
require "yaml"

SETTING_KEYS = %w[if maxVisits timeout onReject onTimeout].freeze

def design_rows(path)
  doc = File.read(path)
  block = doc.scan(/```yaml\n(.*?)```/m).map(&:first).find { |y| y.include?("name: issue-to-merge") }
  abort "#{path}: no issue-to-merge Workflow block" unless block
  spec = YAML.safe_load(block)["spec"]
  norm = ->(s) { s.to_s.gsub(/\s+/, " ").strip }
  transitions = spec["stages"].flat_map do |name, stage|
    stage["next"].map { |t| [name, norm.(t["when"]), t["to"]] }
  end
  settings = [["", "start", spec["start"]]]
  spec["stages"].each do |name, stage|
    step = stage.merge(stage["approval"] || {}, stage["waitEvent"] || {})
    SETTING_KEYS.each { |k| settings << [name, k, norm.(step[k])] if step.key?(k) }
  end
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

transitions, settings = design_rows("docs/design.md")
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
  warn "#{name} in #{spec} differs from the Workflow in docs/design.md."
  (want - have).each { |r| warn "  only in design.md: #{r.inspect}" }
  (have - want).each { |r| warn "  only in the spec:  #{r.inspect}" }
  warn "  same rows, different order" if (want - have).empty? && (have - want).empty?
end
abort "Update the spec to match, then rerun TLC. ruby tla/check-drift.rb --print shows the design's rows." unless ok
puts "IssueToMerge.tla matches docs/design.md"
