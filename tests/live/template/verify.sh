#!/usr/bin/env bash
# Live (L5) test, step 3 of 3, after the skill has run: check the repository
# against the API. Prints one line per assertion, "ok: " or "FAILED: ", then a
# total, and exits 0 when every assertion held and 1 when one didn't. It only
# reads, and refuses a repository that setup.sh doesn't name.
#
#   tests/live/<skill>/verify.sh <owner/name>
#
# This is the template: in a copy, replace the assertions below with what the
# skill should have done.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tests/live/lib.sh
source "$here/../lib.sh"

if [ $# -ne 1 ]; then
  echo "usage: $0 <owner/name>" >&2
  exit 2
fi

live_verify_start "$(basename "$here")" "$1"
repo="repos/$live_full"

live_assert "the repository is private" live_json_is "$repo" '.private' true
live_assert "it has the skill-test topic" live_json_is "$repo" '(.topics // []) | index("skill-test") != null' true
live_assert "the seeded file skill-test.txt is on the default branch" live_exists "$repo/contents/skill-test.txt"

live_verify_end
