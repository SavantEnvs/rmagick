#!/usr/bin/env bash
# mayhem/test.sh — runs upstream's RSpec suite (spec/, about 1430 examples with known-answer
# assertions) against the normal-flags build of RMagick2.so (mayhem/build-test, made by build.sh).
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SRC:=/mayhem}"
cd "$SRC"

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

[ -f mayhem/build-test/RMagick2.so ] || { echo "test.sh: mayhem/build-test/RMagick2.so missing (run build.sh)" >&2; emit_ctrf rspec 0 1; exit 1; }
command -v rspec >/dev/null || { echo "test.sh: rspec missing (installed by mayhem/Dockerfile)" >&2; emit_ctrf rspec 0 1; exit 1; }

# Upstream's RSpec suite (what `bundle exec rake spec` runs in upstream CI), against the normal-flags
# RMagick2.so. RUBYLIB rather than -I so the specs that spawn a child ruby load the same extension.
# mayhem/rspec_skips.rb marks the few examples that cannot pass here as skipped, each with its reason.
json="${TMPDIR:-/tmp}/rmagick-rspec.$$.json"
rm -f "$json"
RUBYLIB="$SRC/lib:$SRC/mayhem/build-test${RUBYLIB:+:$RUBYLIB}" \
  rspec --require "$SRC/mayhem/rspec_skips.rb" --no-color --format progress --format json --out "$json"
rc=$?

counts=$(ruby -rjson -e '
  d = JSON.parse(File.read(ARGV[0])) rescue (puts "0 0 0 0"; exit)
  s = d["summary"]
  d["examples"].select { |e| e["status"] == "pending" }.each { |e| warn "SKIP #{e["id"]}: #{e["pending_message"]}" }
  puts [s["example_count"], s["failure_count"] + s["errors_outside_of_examples_count"], s["pending_count"],
        s["example_count"] - s["failure_count"] - s["pending_count"]].join(" ")' "$json")
read -r total failed skipped passed <<<"$counts"
rm -f "$json"
echo "rspec: exit $rc, $total examples: $passed passed, $failed failed, $skipped skipped"
# A run that crashed, loaded no specs, or exited non-zero with no recorded failure is a failure:
# upstream has ~1430 examples, so far fewer means the suite did not really run.
if [ "$rc" -ne 0 ] && [ "$failed" -eq 0 ]; then failed=1; fi
if [ "$total" -lt 1000 ]; then failed=$(( failed + 1 )); fi
emit_ctrf rspec "$passed" "$failed" "$skipped"
