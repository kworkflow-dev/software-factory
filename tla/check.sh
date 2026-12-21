#!/bin/sh
# Runs TLC on every spec under tla/. Each <Spec>.cfg must pass. Each line of breaks.txt,
# such as "INVARIANT X", names a rule the design breaks today, and TLC must still find
# its counterexample, so a design change that fixes it shows up here. Those runs drop
# VIEW and CONSTRAINT, so they search the whole model.
# Usage: tla/check.sh path/to/tla2tools.jar
set -eu
jar=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
root=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
status=0

tlc() {
  java -XX:+UseParallelGC -cp "$jar" tlc2.TLC -workers auto -cleanup -metadir "$(mktemp -d "$out/meta.XXXXXX")" "$@"
}

for cfg in "$root"/*/*.cfg; do
  dir=$(dirname "$cfg")
  spec=$(basename "$cfg" .cfg)
  name=$(basename "$dir")/$spec
  log=$out/$(basename "$dir").log
  if (cd "$dir" && tlc -config "$spec.cfg" "$spec.tla") >"$log" 2>&1; then
    echo "ok    $name: $(grep 'states left on queue' "$log" | tail -1)"
  else
    echo "FAIL  $name: the rules in $spec.cfg should hold"
    cat "$log"
    status=1
  fi
  [ -f "$dir/breaks.txt" ] || continue
  while read -r kind rule; do
    want=12
    [ "$kind" = PROPERTY ] && want=13
    { sed '/^INVARIANTS\{0,1\}$/,$d; /^PROPERTIES\{0,1\}$/,$d; /^VIEW /d; /^CONSTRAINT /d' "$cfg"; echo "$kind $rule"; } >"$dir/.$rule.cfg"
    set +e
    (cd "$dir" && tlc -config ".$rule.cfg" "$spec.tla") >"$log" 2>&1
    got=$?
    set -e
    rm -f "$dir/.$rule.cfg"
    if [ "$got" = "$want" ]; then
      echo "ok    $name: $rule breaks, as breaks.txt expects"
    else
      echo "FAIL  $name: breaks.txt expects $rule to break, and TLC exited $got"
      cat "$log"
      status=1
    fi
  done <"$dir/breaks.txt"
done
rm -rf "$out"
exit $status
