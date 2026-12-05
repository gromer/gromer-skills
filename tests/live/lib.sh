#!/usr/bin/env bash
# What the live (L5) tests in tests/live/<skill>/ share. It is read in with
# "source", not run. See "Testing a skill" in AGENTS.md.
#
# A live test makes a private throwaway repository in the signed-in account,
# named skilltest-<skill>-<yyyymmdd-hhmm> (UTC) and tagged with the topic
# skill-test. It deletes only a repository that has such a name, belongs to
# the signed-in account, is private, is not a fork, has that topic, and only
# after the owner types its name. Nothing deletes a repository on its own, so
# a failed run leaves its repository in place for inspection.
#
# What it prints for people names a repository by its short name only,
# skilltest-<skill>-<stamp>, never with the account in front, so a run's
# output can be posted on a public issue. The full owner/name appears in two
# places only: what setup.sh prints on standard output, for the next step, and
# the delete command teardown.sh prints for the owner to run.
#
# Fixture mode: with GH_FIXTURES=<dir>, nothing calls gh. A read of an API
# path is answered from <dir>/<path>.json (the path without its query
# string), and a path with no file reads as "Not Found (HTTP 404)". The
# token's scopes are read from the X-OAuth-Scopes line of <dir>/user.headers.
# Writes are not sent: with GH_FIXTURES_LOG=<file>, each is added to that file
# as one line, "METHOD path" and its fields, and a path the log shows deleted
# then reads as not found.
#
# Must run on macOS's own /bin/bash 3.2: no associative arrays, mapfile or
# ${var,,}.

live_topic="skill-test"
live_description="Throwaway repository for a gromer-skills live test (tests/live). Safe to delete."

# Where gh's error message goes, so a missing repository can be told apart
# from a failure.
live_errfile="$(mktemp "${TMPDIR:-/tmp}/live-test.XXXXXX")" || {
  echo "error: could not make a temporary file in ${TMPDIR:-/tmp}" >&2
  exit 2
}
trap 'rm -f "$live_errfile"' EXIT

live_stop() { # live_stop <message>: the script can't run. Exit 2.
  echo "error: $*" >&2
  exit 2
}

live_fixture_mode() { [ -n "${GH_FIXTURES:-}" ]; }

# Stop with exit 2 unless the tools are there: jq always, and gh unless in
# fixture mode.
live_need_tools() {
  command -v jq > /dev/null 2>&1 \
    || live_stop "this needs jq, and there is no jq on the PATH. On macOS: brew install jq"
  if live_fixture_mode; then
    [ -d "$GH_FIXTURES" ] || live_stop "GH_FIXTURES is $GH_FIXTURES, which is not a folder"
  else
    command -v gh > /dev/null 2>&1 \
      || live_stop "this needs the GitHub CLI (gh), and there is no gh on the PATH. See https://cli.github.com"
  fi
}

# The API path without a leading slash or a query string, or exit 2 if it
# could leave the fixtures folder.
live_fixture_path() {
  local p="${1%%\?*}"
  p="${p#/}"
  case "/$p/" in
    */../* | */./* | *//*) live_stop "not an API path a fixture can answer: $1" ;;
  esac
  printf '%s' "$p"
}

# live_get <api path>: print the JSON at that path. Returns 1 if GitHub (or
# the fixtures) answers 404, and 2, with gh's message, for any other failure.
live_get() {
  local p
  if live_fixture_mode; then
    p="$(live_fixture_path "$1")" || exit 2
    if [ -n "${GH_FIXTURES_LOG:-}" ] && [ -f "$GH_FIXTURES_LOG" ] \
      && grep -qxF "DELETE $p" "$GH_FIXTURES_LOG"; then
      return 1
    fi
    [ -f "$GH_FIXTURES/$p.json" ] || return 1
    cat "$GH_FIXTURES/$p.json"
    return 0
  fi
  if gh api "$1" 2> "$live_errfile"; then
    return 0
  fi
  if grep -q 'HTTP 404' "$live_errfile"; then
    return 1
  fi
  sed 's/^/error: /' "$live_errfile" >&2
  return 2
}

# live_get_all <api path>: like live_get, for a list that comes in pages.
live_get_all() {
  if live_fixture_mode; then
    live_get "$1"
    return
  fi
  local pages
  pages="$(gh api --paginate "$1" 2> "$live_errfile")" || {
    sed 's/^/error: /' "$live_errfile" >&2
    return 2
  }
  jq -s 'add // []' <<< "$pages"
}

# live_write <METHOD> <api path> [gh api field options]: send a change. In
# fixture mode, log it instead (see the top of this file).
live_write() {
  local method="$1" path="$2" p line
  shift 2
  if live_fixture_mode; then
    p="$(live_fixture_path "$path")" || exit 2
    line="$method $p"
    [ $# -eq 0 ] || line="$line $*"
    [ -z "${GH_FIXTURES_LOG:-}" ] || printf '%s\n' "$line" >> "$GH_FIXTURES_LOG"
    return 0
  fi
  gh api -X "$method" "$path" "$@" > /dev/null 2> "$live_errfile" || {
    sed 's/^/error: /' "$live_errfile" >&2
    return 1
  }
}

# The signed-in account's login.
live_login() {
  local login
  login="$(live_get user | jq -r '.login // empty' 2> /dev/null)"
  [ -n "$login" ] || live_stop "could not read the signed-in account. Check gh auth status"
  printf '%s' "$login"
}

# The scopes of gh's token, as GitHub reports them: "delete_repo, repo" and so
# on, or nothing when GitHub doesn't say (fine-grained tokens).
live_scopes() {
  local headers
  if live_fixture_mode; then
    headers="$(cat "$GH_FIXTURES/user.headers" 2> /dev/null)"
  else
    headers="$(gh api -i user 2> /dev/null)"
  fi
  printf '%s\n' "$headers" | awk '
    /^\r?$/ { exit }
    tolower($0) ~ /^x-oauth-scopes:/ { sub(/^[^:]*:[ \t]*/, ""); sub(/\r$/, ""); print; exit }'
}

# live_has_scope <scope>: whether gh's token has that scope.
live_has_scope() {
  case ",$(live_scopes | tr -d ' \t')," in
    *",$1,"*) return 0 ;;
  esac
  return 1
}

# Whether the text follows the skill naming rules in AGENTS.md: lowercase
# letters, numbers and hyphens, at most 64, no hyphen at either end and no two
# in a row. The letters are spelled out so the locale can't widen a range.
live_valid_skill() {
  case "$1" in
    '' | -* | *- | *--* | *[!abcdefghijklmnopqrstuvwxyz0123456789-]*) return 1 ;;
  esac
  [ "${#1}" -le 64 ]
}

# A UTC time in the form the names use, yyyymmdd-hhmm.
live_valid_stamp() {
  case "$1" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]) return 0 ;;
  esac
  return 1
}

# live_is_harness_name <skill> <name>: whether the name is one live_setup
# gives for that skill: skilltest-<skill>-<yyyymmdd-hhmm>.
live_is_harness_name() {
  local rest="${2#skilltest-"$1"-}"
  [ "$rest" != "$2" ] && live_valid_stamp "$rest"
}

live_lower() { printf '%s' "$1" | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz'; }

# live_check_name <skill> <repo>: check that <repo>, given as name or
# owner/name, is a name this harness gives for the skill, in the signed-in
# account. Sets live_full to login/name. Prints "refused: ..." and returns 1 if
# not.
live_full=""
live_check_name() {
  local skill="$1" arg="$2" owner name login
  case "$arg" in
    */*/*) owner="" name="$arg" ;;
    */*) owner="${arg%%/*}" name="${arg#*/}" ;;
    *) owner="" name="$arg" ;;
  esac
  if ! live_is_harness_name "$skill" "$name"; then
    echo "refused: $name is not a name this harness gives for $skill. It only touches repositories named skilltest-$skill-<yyyymmdd-hhmm>."
    return 1
  fi
  login="$(live_login)" || exit 2
  if [ -n "$owner" ] && [ "$(live_lower "$owner")" != "$(live_lower "$login")" ]; then
    echo "refused: $arg is not in the signed-in account. This harness only touches that account's repositories."
    return 1
  fi
  live_full="$login/$name"
}

# live_check_repo <skill> <repo>: everything live_check_name checks, and that
# GitHub has the repository, private, not a fork, with the skill-test topic.
# Sets live_full. Prints "refused: ..." and returns 1 if not.
live_check_repo() {
  local json status why
  live_check_name "$1" "$2" || return 1
  json="$(live_get "repos/$live_full")"
  status=$?
  case "$status" in
    0) ;;
    1)
      echo "refused: GitHub has no repository ${live_full#*/} in the signed-in account (or gh can't see it)."
      return 1
      ;;
    *) live_stop "could not read ${live_full#*/} from GitHub" ;;
  esac
  why="$(jq -r --arg full "$live_full" --arg topic "$live_topic" '
    [ (if ((.full_name // "") | ascii_downcase) != ($full | ascii_downcase) then "GitHub gives it another owner or name" else empty end),
      (if .private != true then "it is not private" else empty end),
      (if .fork != false then "it is a fork" else empty end),
      (if ((.topics // []) | index($topic)) == null then "it has no \($topic) topic" else empty end)
    ] | join("; ")' <<< "$json" 2> /dev/null)" || live_stop "could not read GitHub's answer for ${live_full#*/}"
  if [ -n "$why" ]; then
    echo "refused: ${live_full#*/} doesn't look like a repository this harness made: $why."
    return 1
  fi
}

# live_setup <skill>: make the throwaway repository and print its full name on
# standard output, alone. Progress goes to standard error. If the caller has
# defined a function "seed", it is run with the full name to set up the
# starting state. Once the repository exists, any failure leaves it in place.
# SKILLTEST_STAMP=<yyyymmdd-hhmm> replaces the time in the name, for the
# offline tests.
live_setup() {
  local skill="$1" login stamp name full json
  live_need_tools
  live_valid_skill "$skill" \
    || live_stop "the folder name \"$skill\" is not a skill name (lowercase letters, numbers and single hyphens)"
  stamp="${SKILLTEST_STAMP:-$(date -u +%Y%m%d-%H%M)}"
  live_valid_stamp "$stamp" || live_stop "SKILLTEST_STAMP must look like 20260102-0304, not $stamp"
  login="$(live_login)" || exit 2
  name="skilltest-$skill-$stamp"
  full="$login/$name"

  if ! live_write POST user/repos -f "name=$name" -F private=true -F auto_init=true \
    -f "description=$live_description" -F has_wiki=false -F has_projects=false; then
    echo "error: GitHub would not create $name. If a run in the same minute made it, wait a minute and try again." >&2
    exit 1
  fi
  echo "created $name (private)" >&2

  live_write PUT "repos/$full/topics" -f "names[]=$live_topic" \
    || live_left_in_place "$skill" "$full" "could not give it the $live_topic topic"

  json="$(live_get "repos/$full")" || live_left_in_place "$skill" "$full" "could not read it back from GitHub"
  [ "$(jq -r --arg t "$live_topic" '(.private == true) and (((.topics // []) | index($t)) != null)' <<< "$json" 2> /dev/null)" = true ] \
    || live_left_in_place "$skill" "$full" "GitHub does not show it as private with the $live_topic topic"
  echo "checked: private, topic $live_topic" >&2

  if [ "$(type -t seed)" = function ]; then
    seed "$full" || live_left_in_place "$skill" "$full" "seeding the starting state failed"
    echo "seeded the starting state" >&2
  fi
  printf '%s\n' "$full"
}

live_left_in_place() { # live_left_in_place <skill> <full name> <reason>
  echo "error: $3. ${2#*/} is left in place for inspection. To delete it later: tests/live/$1/teardown.sh ${2#*/}" >&2
  exit 1
}

# --- verify.sh ---------------------------------------------------------------

live_assertions=0
live_failed=0

# live_verify_start <skill> <repo>: check the name before any assertion.
live_verify_start() {
  live_need_tools
  live_check_name "$1" "$2" || exit 1
  echo "verifying ${live_full#*/}"
}

# live_assert <what should hold> <command...>: print one line, "ok: " or
# "FAILED: ", for the assertion.
live_assert() {
  local what="$1"
  shift
  live_assertions=$((live_assertions + 1))
  if "$@"; then
    echo "ok: $what"
  else
    live_failed=$((live_failed + 1))
    echo "FAILED: $what"
  fi
}

# live_json_is <api path> <jq filter> <expected>: whether the filter on the
# JSON at that path prints the expected text.
live_json_is() {
  local json
  json="$(live_get "$1")" || return 1
  [ "$(jq -r "$2" <<< "$json" 2> /dev/null)" = "$3" ]
}

# live_exists <api path>: whether GitHub has something at that path.
live_exists() { live_get "$1" > /dev/null; }

live_verify_end() {
  if [ "$live_failed" -gt 0 ]; then
    echo "$live_failed of $live_assertions assertions FAILED"
    exit 1
  fi
  echo "all $live_assertions assertions held"
  exit 0
}

# --- teardown.sh -------------------------------------------------------------

# live_teardown <skill> <repo>: delete the repository after the owner types
# its name on standard input. Exits 0 when deleted, 1 when refused or when the
# owner keeps it, 2 when it can't run, and 3 when gh's token can't delete
# repositories: then it prints the command for the owner to run.
live_teardown() {
  local skill="$1" answer name scopes
  live_need_tools
  live_check_repo "$skill" "$2" || exit 1
  name="${live_full#*/}"
  echo "This deletes $name and everything in it."
  printf 'Type the repository name (%s) to delete it, or anything else to keep it: ' "$name"
  answer=""
  read -r answer || true
  echo
  if [ "$answer" != "$name" ] && [ "$answer" != "$live_full" ]; then
    echo "kept $name: nothing was deleted."
    exit 1
  fi
  if ! live_has_scope delete_repo; then
    scopes="$(live_scopes)"
    if [ -n "$scopes" ]; then
      scopes="it has: $scopes"
    else
      scopes="GitHub did not say which scopes it has"
    fi
    echo "gh's token doesn't have the delete_repo scope ($scopes), so nothing was deleted."
    echo "To delete it, run this yourself:"
    echo "  gh repo delete $live_full --yes"
    echo "Or give gh the scope (gh auth refresh -h github.com -s delete_repo) and run teardown.sh again."
    exit 3
  fi
  live_write DELETE "repos/$live_full" || {
    echo "GitHub did not delete $name. It is left in place."
    exit 1
  }
  live_get "repos/$live_full" > /dev/null
  if [ $? -ne 1 ]; then
    echo "GitHub still shows $name after the delete. Check it with teardown.sh --list."
    exit 1
  fi
  echo "deleted $name (GitHub now answers 404 for it)"
  exit 0
}

# live_list: print every repository of the signed-in account that has the
# skill-test topic or a skilltest- name, with what teardown.sh would say.
live_list() {
  local login json lines full name rest skill note
  live_need_tools
  login="$(live_login)" || exit 2
  json="$(live_get_all "user/repos?affiliation=owner&per_page=100")"
  [ $? -eq 0 ] || live_stop "could not list the signed-in account's repositories"
  lines="$(jq -r --arg topic "$live_topic" '
    .[] | select((((.topics // []) | index($topic)) != null) or ((.name // "") | startswith("skilltest-")))
    | [.full_name, (if .private then "private" else "PUBLIC" end), (.created_at // "?"),
       (if ((.topics // []) | index($topic)) != null then "topic" else "no-topic" end)] | @tsv' <<< "$json" 2> /dev/null)" \
    || live_stop "could not read GitHub's list of the signed-in account's repositories"
  if [ -z "$lines" ]; then
    echo "no repositories with the $live_topic topic or a skilltest- name in the signed-in account"
    return 0
  fi
  printf '%s\n' "$lines" | while IFS="$(printf '\t')" read -r full vis created topic; do
    name="${full#*/}"
    rest="${name#skilltest-}"
    skill="${rest%-*-*}"
    note="teardown: tests/live/$skill/teardown.sh $name"
    if ! live_is_harness_name "$skill" "$name" || ! live_valid_skill "$skill"; then
      note="not a name this harness gives: teardown.sh refuses it; check it by hand"
    elif [ "$topic" != topic ]; then
      note="no $live_topic topic: teardown.sh refuses it; check it by hand"
    elif [ "$vis" != private ]; then
      note="not private: teardown.sh refuses it; check it by hand"
    fi
    printf '%s  %s  created %s  %s\n' "$name" "$vis" "$created" "$note"
  done
}
