#!/usr/bin/env bash
# Live (L5) test, step 1 of 3: make a private throwaway repository named
# skilltest-<skill>-<yyyymmdd-hhmm> with the topic skill-test, seed its
# starting state, and print its full name, alone, on standard output.
#
#   repo="$(tests/live/<skill>/setup.sh)"
#
# This is the template: copy this folder to tests/live/<skill>/ and change
# seed() to set up the state the skill starts from. The skill's name is taken
# from the folder's name. If anything fails after the repository exists, it
# is left in place for inspection. Run it only with the owner's approval for
# that run, with the owner's own gh login; its token needs the repo scope.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tests/live/lib.sh
source "$here/../lib.sh"

if [ $# -ne 0 ]; then
  echo "usage: $0" >&2
  exit 2
fi

# seed <owner/name>: set up the starting state. GitHub has already made the
# repository with a README on main. The template adds one file, so verify.sh
# has something to check.
seed() {
  live_write PUT "repos/$1/contents/skill-test.txt" \
    -f "message=Seed the starting state for a live test" \
    -f "content=$(printf 'Starting state for a live test.\n' | base64 | tr -d '\n')"
}

live_setup "$(basename "$here")"
