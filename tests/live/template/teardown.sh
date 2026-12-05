#!/usr/bin/env bash
# Live (L5) test, last step: delete the throwaway repository, or list the ones
# left over.
#
#   tests/live/<skill>/teardown.sh <owner/name>
#   tests/live/<skill>/teardown.sh --list
#
# It deletes only a repository named skilltest-<skill>-<yyyymmdd-hhmm> for
# this folder's skill, in the signed-in account, private, not a fork and with
# the skill-test topic, and only after the owner types its name. An agent
# running it asks the owner first, and passes the name only after the owner
# says yes. If gh's token lacks the delete_repo scope, it deletes nothing and
# prints the command for the owner to run (exit 3).
#
# Exit: 0 deleted (or listed), 1 refused or kept, 2 can't run, 3 the owner
# must delete it with the printed command.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tests/live/lib.sh
source "$here/../lib.sh"

if [ $# -ne 1 ]; then
  echo "usage: $0 <owner/name>" >&2
  echo "usage: $0 --list" >&2
  exit 2
fi

if [ "$1" = --list ]; then
  live_list
  exit $?
fi
live_teardown "$(basename "$here")" "$1"
