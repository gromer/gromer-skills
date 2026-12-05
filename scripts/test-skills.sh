#!/usr/bin/env bash
# Run the L2 (script unit) tests: every tests/**/test-*.sh in the repository,
# such as a skill's helper-script cases in tests/skills/<skill>/ and the live
# harness's own cases in tests/live/. See "Testing a skill" in AGENTS.md.
#
# Each test file is a bash script in the style of scripts/test-validate.sh: it
# ends with "all N cases behaved as expected" and exit 0, or "M of N cases
# FAILED" and exit 1. A file that ends any other way counts as one failed
# case. It also fails any fixture file (a file under a fixtures/ folder in
# tests/) that holds text shaped like a GitHub token or a private key, naming
# the file and line but not the text.
#
#   ./scripts/test-skills.sh           check this script itself, then run
#                                      this repository's tests
#   ./scripts/test-skills.sh <folder>  run only that repository's tests
#
# The self-checks build small repositories in a temporary folder, as the
# other test scripts do. Nothing is written inside this repository.
set -uo pipefail

self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
# shellcheck source=scripts/test-helpers.sh
source "$(dirname "$0")/test-helpers.sh"

if [ $# -gt 1 ]; then
  echo "usage: $(basename "$0") [repository folder]" >&2
  exit 2
fi
if [ $# -eq 1 ] && [ ! -d "$1" ]; then
  echo "error: $1 is not a folder" >&2
  echo "usage: $(basename "$0") [repository folder]" >&2
  exit 2
fi

# Text shaped like a GitHub token (classic, OAuth, user-to-server,
# server-to-server, refresh, fine-grained) or a private key.
token_pattern='gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----'

# check_fixtures <root>: one case. Print the file and line of each fixture
# line that matches token_pattern, never the line itself.
check_fixtures() {
  local root="$1" files hits=""
  files="$(cd "$root" && find tests -type f -path '*/fixtures/*' 2> /dev/null | LC_ALL=C sort)"
  cases=$((cases + 1))
  if [ -z "$files" ]; then
    report ok "fixtures: no fixture files in tests/" ""
    return
  fi
  hits="$(cd "$root" && printf '%s\n' "$files" | while IFS= read -r f; do
    grep -nE -- "$token_pattern" "$f" 2> /dev/null | cut -d: -f1 | sed "s|^|$f:|"
  done)"
  if [ -z "$hits" ]; then
    report ok "fixtures: no token-like text in $(printf '%s\n' "$files" | wc -l | tr -d ' ') fixture file(s)" ""
  else
    report FAILED "fixtures: token-like text (fixtures must be sanitized; see AGENTS.md)" "$hits"
  fi
}

# run_suites <root>: run each test file under <root>/tests, add its cases to
# the count, and report it as one line.
run_suites() {
  local root="$1" suites suite rel out status last n m
  local re_ok='^all ([0-9]+) cases behaved as expected$'
  local re_failed='^([0-9]+) of ([0-9]+) cases FAILED$'
  suites="$(cd "$root" && find tests -type f -name 'test-*.sh' 2> /dev/null | LC_ALL=C sort)"
  if [ -z "$suites" ]; then
    echo "no test files (tests/**/test-*.sh) in $root"
    return
  fi
  while IFS= read -r rel; do
    suite="$root/$rel"
    echo "--- $rel"
    out="$(cd "$root" && "$BASH" "$suite" < /dev/null 2>&1)"
    status=$?
    printf '%s\n' "$out" | sed 's/^/   /'
    last="$(printf '%s\n' "$out" | sed '/^[[:space:]]*$/d' | tail -n 1)"
    if [ "$status" -eq 0 ] && [[ $last =~ $re_ok ]]; then
      n="${BASH_REMATCH[1]}"
      cases=$((cases + n))
      report ok "$rel: $last" ""
    elif [ "$status" -eq 1 ] && [[ $last =~ $re_failed ]]; then
      m="${BASH_REMATCH[1]}"
      n="${BASH_REMATCH[2]}"
      cases=$((cases + n))
      failures=$((failures + m - 1))
      report FAILED "$rel: $last" ""
    else
      cases=$((cases + 1))
      report FAILED "$rel: did not end with \"all N cases behaved as expected\" and exit 0, or \"M of N cases FAILED\" and exit 1" \
        "exit $status, last line: ${last:-(nothing)}"
    fi
  done <<< "$suites"
}

finish() {
  echo
  if [ "$failures" -gt 0 ]; then
    echo "$failures of $cases cases FAILED"
    exit 1
  fi
  echo "all $cases cases behaved as expected"
  exit 0
}

if [ $# -eq 1 ]; then
  root="$(cd "$1" && pwd)"
  echo "Running the L2 tests in $root"
  echo "with bash: $BASH: $("$BASH" --version | head -n 1)"
  echo
  check_fixtures "$root"
  run_suites "$root"
  finish
fi

# --- Self-checks: this script, on small repositories --------------------------

# Start a case: an empty repository folder.
new_case() {
  cases=$((cases + 1))
  repo="$work/case-$cases"
  mkdir -p "$repo"
}

# suite <path under tests/> <exit> <line>...: a test file that prints the
# lines and exits with that status.
suite() {
  local path="$repo/tests/$1" code="$2" line
  shift 2
  mkdir -p "$(dirname "$path")"
  {
    echo '#!/usr/bin/env bash'
    for line in "$@"; do
      printf "echo '%s'\n" "$line"
    done
    echo "exit $code"
  } > "$path"
}

out=""
status=0
run_self() {
  out="$("$BASH" "$self" "$@" 2>&1)"
  status=$?
}

# check <case> <condition>: as in test-package.sh. The condition is a command
# run here, so it can't use $1, $2 and so on.
check() {
  if eval "$2"; then
    report ok "$1" "$(grep -E '^(ok|FAILED|all|[0-9]+ of) ' <<< "$out")"
  else
    report FAILED "$1" "this did not hold: $2
exit $status and:
$out"
  fi
}

echo "Testing $self"
echo "with bash: $BASH: $("$BASH" --version | head -n 1)"
echo

new_case
run_self "$repo"
check "passes a repository with no test files" \
  '[ "$status" -eq 0 ] && grep -qF "no test files" <<<"$out" && [ "$(tail -n 1 <<<"$out")" = "all 1 cases behaved as expected" ]'

new_case
suite skills/example-skill/test-example.sh 0 "ok     case one" "ok     case two" "ok     case three" "" "all 3 cases behaved as expected"
run_self "$repo"
check "runs a skill's test file and counts its cases" \
  '[ "$status" -eq 0 ] && grep -qxF "   ok     case two" <<<"$out" \
    && grep -qF "ok     tests/skills/example-skill/test-example.sh: all 3 cases behaved as expected" <<<"$out" \
    && [ "$(tail -n 1 <<<"$out")" = "all 4 cases behaved as expected" ]'

new_case
suite skills/example-skill/test-example.sh 1 "ok     case one" "FAILED case two" "" "1 of 2 cases FAILED"
run_self "$repo"
check "fails when a skill's case fails, and shows which" \
  '[ "$status" -eq 1 ] && grep -qxF "   FAILED case two" <<<"$out" \
    && grep -qF "FAILED tests/skills/example-skill/test-example.sh: 1 of 2 cases FAILED" <<<"$out" \
    && [ "$(tail -n 1 <<<"$out")" = "1 of 3 cases FAILED" ]'

new_case
suite skills/a-skill/test-a.sh 0 "all 3 cases behaved as expected"
suite skills/b-skill/test-b.sh 1 "2 of 4 cases FAILED"
suite live/test-live.sh 0 "all 2 cases behaved as expected"
run_self "$repo"
check "adds up the cases of every test file, the live harness's too" \
  '[ "$status" -eq 1 ] && [ "$(tail -n 1 <<<"$out")" = "2 of 10 cases FAILED" ] \
    && grep -qF "ok     tests/live/test-live.sh" <<<"$out" && grep -qF "ok     tests/skills/a-skill/test-a.sh" <<<"$out"'

new_case
suite skills/example-skill/test-example.sh 1 "all 3 cases behaved as expected"
run_self "$repo"
check "fails a test file that says all passed but exits 1" \
  '[ "$status" -eq 1 ] && grep -qF "did not end with" <<<"$out" && grep -qF "exit 1, last line: all 3 cases" <<<"$out" \
    && [ "$(tail -n 1 <<<"$out")" = "1 of 2 cases FAILED" ]'

new_case
suite skills/example-skill/test-example.sh 0 "1 of 3 cases FAILED"
run_self "$repo"
check "fails a test file that says a case failed but exits 0" \
  '[ "$status" -eq 1 ] && grep -qF "did not end with" <<<"$out" && [ "$(tail -n 1 <<<"$out")" = "1 of 2 cases FAILED" ]'

new_case
suite skills/example-skill/test-example.sh 127
run_self "$repo"
check "fails a test file that stops without its last line" \
  '[ "$status" -eq 1 ] && grep -qF "exit 127, last line: (nothing)" <<<"$out" && [ "$(tail -n 1 <<<"$out")" = "1 of 2 cases FAILED" ]'

new_case
suite skills/example-skill/test-example.sh 0 "all 1 cases behaved as expected"
mkdir -p "$repo/tests/skills/example-skill/fixtures/repos/example-owner"
echo '{"name": "example-repo", "private": true}' > "$repo/tests/skills/example-skill/fixtures/repos/example-owner/example-repo.json"
run_self "$repo"
check "passes sanitized fixtures" \
  '[ "$status" -eq 0 ] && grep -qF "ok     fixtures: no token-like text in 1 fixture file(s)" <<<"$out"'

# The token is put together here, so this file holds nothing shaped like one.
new_case
suite skills/example-skill/test-example.sh 0 "all 1 cases behaved as expected"
mkdir -p "$repo/tests/skills/example-skill/fixtures"
fake_token="gh""p_$(printf '%036d' 0 | tr 0 a)"
printf '{\n  "login": "example-owner",\n  "token": "%s"\n}\n' "$fake_token" > "$repo/tests/skills/example-skill/fixtures/user.json"
run_self "$repo"
check "fails a fixture with a token in it, naming the line but not the token" \
  '[ "$status" -eq 1 ] && grep -qF "FAILED fixtures: token-like text" <<<"$out" \
    && grep -qxF "         tests/skills/example-skill/fixtures/user.json:3" <<<"$out" \
    && ! grep -qF "$fake_token" <<<"$out" && [ "$(tail -n 1 <<<"$out")" = "1 of 2 cases FAILED" ]'

new_case
run_self "$repo" extra
check "stops with usage when given two folders" '[ "$status" -eq 2 ] && grep -q "^usage: " <<<"$out"'

new_case
run_self "$work/no-such-folder"
check "stops when the folder doesn't exist" '[ "$status" -eq 2 ] && grep -qF "is not a folder" <<<"$out"'

# --- This repository's tests --------------------------------------------------

root="$(cd "$(dirname "$self")/.." && pwd)"
echo
echo "Running the L2 tests in $root"
echo
check_fixtures "$root"
run_suites "$root"
finish
