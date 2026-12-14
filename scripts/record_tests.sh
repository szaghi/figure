#!/usr/bin/env bash
# Record the recorded tests' expectations again, then replay them (szaghi/figure#15 P27, K12; docs/guide/testing.md,
# "Recorded tests").
#
# Usage: scripts/record_tests.sh [--exe DIR] [--replays N] [--no-record] [PROGRAM...]
#   --exe DIR      the directory of the built tests (default: exe, a default mode's build: tests-gnu records)
#   --replays N    replays after the recording (default: 3); each must pass
#   --no-record    replay only
#   PROGRAM...     the programs (default: every program of src/tests/recorded)
#
# Run from the repository's root, on a commit where the side-by-side suite passed (the recording's warrant) or where
# the changes the new data show have been examined; the data (src/tests/data/sbs) then go in a commit of their own.
# Exit status 0 when every recording and replay passed.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
exe=exe
replays=3
record=1
programs=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --exe ) exe="${2%/}"; shift 2 ;;
    --replays ) replays="$2"; shift 2 ;;
    --no-record ) record=0; shift ;;
    -* ) printf 'record_tests.sh: unknown option %s\n' "$1" >&2; exit 2 ;;
    * ) programs+=("$1"); shift ;;
  esac
done
if [[ ${#programs[@]} -eq 0 ]]; then
  for f in src/tests/recorded/*.F90; do
    grep -qiE '^[[:space:]]*program[[:space:]]+' "$f" && programs+=("$(basename "${f%.F90}")")
  done
fi
mkdir -p src/tests/data/sbs
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0
run() { # run <label> <program> [env...]: the program, its outcome printed
  local label=$1 p=$2; shift 2
  if [[ ! -x "$exe/$p" ]]; then
    printf '  %-8s %s: not built in %s\n' "$label" "$p" "$exe"; failed=$((failed + 1)); return
  fi
  if env "$@" "$exe/$p" > "$log" 2>&1; then
    printf '  %-8s %s: %s\n' "$label" "$p" "$(grep -a 'figure_test_expect:' "$log" | tail -1 | sed 's/^figure_test_expect: //')"
  else
    printf '  %-8s %s: FAILED\n' "$label" "$p"; grep -a 'FAIL' "$log" | head -5 | sed 's/^/      /'
    failed=$((failed + 1))
  fi
}
if [[ $record -eq 1 ]]; then
  echo "record (FIGURE_EXPECT=record):"
  for p in "${programs[@]}"; do run record "$p" FIGURE_EXPECT=record; done
fi
for ((r = 1; r <= replays; r++)); do
  echo "replay $r:"
  for p in "${programs[@]}"; do run replay "$p" FIGURE_EXPECT=; done
done
echo "data: $(du -sb src/tests/data/sbs | cut -f1) bytes in src/tests/data/sbs"
if [[ $failed -gt 0 ]]; then
  echo "record_tests.sh: $failed runs failed"
  exit 1
fi
echo "record_tests.sh: every run passed"
