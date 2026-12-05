#!/usr/bin/env bash
# L2 cases for the live harness: run the template's setup.sh, verify.sh and
# teardown.sh in fixture mode, and check its safety rules offline. It deletes
# only a repository with a name it gives, in the signed-in account, private,
# not a fork, with the skill-test topic, and only after the owner types its
# name; without the delete_repo scope it prints the command instead.
#
# Each case gets its own fixtures folder in a temporary folder, with a gh on
# the PATH that fails and records being called, so a case fails if anything
# reaches gh. Nothing is written inside this repository, and nothing reaches
# GitHub. scripts/test-skills.sh runs this file.
set -uo pipefail

live="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/test-helpers.sh
source "$live/../../scripts/test-helpers.sh"

owner="example-owner"
stamp="20260102-0304"
name="skilltest-template-$stamp"

# A gh that must never run in fixture mode.
fakebin="$work/fake-gh"
mkdir -p "$fakebin"
cat > "$fakebin/gh" <<SH
#!/bin/sh
echo "gh \$*" >> "$work/gh-was-called"
exit 1
SH
chmod +x "$fakebin/gh"

fx=""
log=""
out=""
status=0

# Start a case: fixtures for a signed-in example-owner whose token has the
# delete_repo scope, and no repositories.
new_case() {
  cases=$((cases + 1))
  fx="$work/case-$cases/fixtures"
  log="$work/case-$cases/writes.log"
  mkdir -p "$fx/repos/$owner" "$fx/user"
  : > "$log"
  rm -f "$work/gh-was-called"
  echo "{\"login\": \"$owner\"}" > "$fx/user.json"
  scopes "delete_repo, repo"
  echo "[]" > "$fx/user/repos.json"
}

# scopes <list>: what GitHub says gh's token has. With no argument, it says
# nothing, as for a fine-grained token.
scopes() {
  if [ $# -eq 0 ]; then
    printf 'HTTP/2.0 200 OK\r\nContent-Type: application/json\r\n\r\n' > "$fx/user.headers"
  else
    printf 'HTTP/2.0 200 OK\r\nX-Oauth-Scopes: %s\r\n\r\n' "$1" > "$fx/user.headers"
  fi
}

# repo_fixture <name> [jq filter]: GitHub's answer for owner/name: private,
# not a fork, with the skill-test topic, changed by the filter. It is also
# added to the account's repository list.
repo_fixture() {
  local json
  json="$(jq -n --arg owner "$owner" --arg name "$1" '{
    name: $name, full_name: "\($owner)/\($name)", owner: {login: $owner},
    private: true, fork: false, topics: ["skill-test"], created_at: "2026-01-02T03:04:10Z"
  }' | jq "${2:-.}")"
  printf '%s\n' "$json" > "$fx/repos/$owner/$1.json"
  jq --argjson repo "$json" '. + [$repo]' "$fx/user/repos.json" > "$fx/user/repos.json.new" \
    && mv "$fx/user/repos.json.new" "$fx/user/repos.json"
}

# run <script> [args]: run the template's script in fixture mode, with the
# text in $answer on standard input. Leaves its output in $out and its exit
# status in $status.
answer=""
script_dir="$live/template"
run() {
  local script="$1"
  shift
  out="$(printf '%s' "$answer" | GH_FIXTURES="$fx" GH_FIXTURES_LOG="$log" SKILLTEST_STAMP="$stamp" \
    PATH="$fakebin:$PATH" "$BASH" "$script_dir/$script" "$@" 2>&1)"
  status=$?
}

# What the case's run sent to GitHub, as fixture mode logged it.
writes() { cat "$log"; }
deleted() { grep -qx "DELETE repos/$owner/$1" "$log"; }
nothing_sent() { [ ! -s "$log" ]; }
gh_untouched() { [ ! -e "$work/gh-was-called" ]; }

# Whether the output names the account only where it must: setup.sh's line
# on standard output (the full name, for the next step) and the delete command
# for the owner to run. Everything else names the repository by its short
# name, so a run's output can be posted on a public issue. Set
# echoes_argument for a case whose output repeats an argument that names an
# account.
echoes_argument=""
account_hidden() {
  [ -n "$echoes_argument" ] && return 0
  ! grep -vxF -e "$owner/$name" -e "  gh repo delete $owner/$name --yes" <<<"$out" | grep -qiF "$owner"
}

# check <case> <condition>: report the case as ok if the condition (a
# command, run here) holds, nothing reached gh, and the output names the
# account only where it must.
check() {
  if eval "$2" && gh_untouched && account_hidden; then
    report ok "$1" "$out"
  else
    report FAILED "$1" "this did not hold, gh was called, or the output names the account: $2
exit $status and:
$out
writes:
$(writes)
gh calls:
$(cat "$work/gh-was-called" 2> /dev/null)"
  fi
}

echo "Testing $live/template with $live/lib.sh"
echo "with jq:   $(command -v jq): $(jq --version 2>&1 | head -n 1)"
echo "     bash: $BASH: $("$BASH" --version | head -n 1)"
echo

# --- teardown.sh: what it deletes --------------------------------------------

new_case
repo_fixture "$name"
answer="$name"
run teardown.sh "$name"
check "teardown: deletes its repository when the owner types the name" \
  '[ "$status" -eq 0 ] && deleted "$name" && [ "$(writes)" = "DELETE repos/$owner/$name" ] \
    && grep -qxF "deleted $name (GitHub now answers 404 for it)" <<<"$out"'

new_case
repo_fixture "$name"
answer="$owner/$name"
run teardown.sh "$owner/$name"
check "teardown: takes owner/name, and the full name as the answer" \
  '[ "$status" -eq 0 ] && deleted "$name"'

new_case
repo_fixture "$name" '.full_name = "Example-Owner/\(.name)"'
answer="$name"
run teardown.sh "EXAMPLE-OWNER/$name"
check "teardown: matches the owner without regard to case, as GitHub does" \
  '[ "$status" -eq 0 ] && deleted "$name"'

# --- teardown.sh: the owner's confirmation ------------------------------------

new_case
repo_fixture "$name"
answer="yes"
run teardown.sh "$name"
check "teardown: keeps it when the owner types something else" \
  '[ "$status" -eq 1 ] && nothing_sent && grep -qxF "kept $name: nothing was deleted." <<<"$out"'

new_case
repo_fixture "$name"
answer=""
run teardown.sh "$name"
check "teardown: keeps it when no answer comes" \
  '[ "$status" -eq 1 ] && nothing_sent && grep -qF "nothing was deleted" <<<"$out"'

new_case
repo_fixture "$name"
answer="skilltest-template-20260102-0305"
run teardown.sh "$name"
check "teardown: keeps it when the answer names another repository" \
  '[ "$status" -eq 1 ] && nothing_sent'

# --- teardown.sh: the delete_repo scope ----------------------------------------

new_case
repo_fixture "$name"
scopes "repo, workflow"
answer="$name"
run teardown.sh "$name"
check "teardown: without delete_repo, prints the exact delete command and deletes nothing" \
  '[ "$status" -eq 3 ] && nothing_sent && grep -qxF "  gh repo delete $owner/$name --yes" <<<"$out" \
    && grep -qF "it has: repo, workflow" <<<"$out"'

new_case
repo_fixture "$name"
scopes
answer="$name"
run teardown.sh "$name"
check "teardown: when GitHub doesn't report scopes, prints the command and deletes nothing" \
  '[ "$status" -eq 3 ] && nothing_sent && grep -qxF "  gh repo delete $owner/$name --yes" <<<"$out"'

new_case
repo_fixture "$name"
scopes "delete_repo_extra, repo"
answer="$name"
run teardown.sh "$name"
check "teardown: a scope that only starts with delete_repo is not delete_repo" \
  '[ "$status" -eq 3 ] && nothing_sent'

new_case
repo_fixture "$name"
answer="no"
scopes "repo"
run teardown.sh "$name"
check "teardown: asks before it says anything about the scope" \
  '[ "$status" -eq 1 ] && nothing_sent && ! grep -qF "gh repo delete" <<<"$out"'

# --- teardown.sh: repositories it refuses ----------------------------------------

# refuses <case> <repo argument> <text>: teardown must exit 1, print a
# "refused:" line containing the text, not ask, and send nothing.
want=""
refuses() {
  answer="$2"
  want="$3"
  run teardown.sh "$2"
  check "teardown refuses: $1" \
    '[ "$status" -eq 1 ] && nothing_sent && grep -F -- "$want" <<<"$out" | grep -q "^refused: " \
      && ! grep -qF "Type the repository name" <<<"$out"'
}

new_case
repo_fixture "example-repo"
refuses "a name it doesn't give" "example-repo" "is not a name this harness gives for template"

new_case
repo_fixture "skilltest-other-skill-$stamp"
refuses "another skill's repository" "skilltest-other-skill-$stamp" "is not a name this harness gives for template"

new_case
repo_fixture "skilltest-template-2026-01-02"
refuses "a name with the time in another form" "skilltest-template-2026-01-02" "is not a name this harness gives"

new_case
repo_fixture "skilltest-template-$stamp-copy"
refuses "a name with more after the time" "skilltest-template-$stamp-copy" "is not a name this harness gives"

new_case
repo_fixture "Skilltest-template-$stamp"
refuses "a name in other case" "Skilltest-template-$stamp" "is not a name this harness gives"

new_case
refuses "a path that climbs out" "../$name" "is not in the signed-in account"

new_case
echoes_argument=yes
refuses "owner/name/more" "$owner/$name/x" "is not a name this harness gives"
echoes_argument=""

new_case
repo_fixture "$name"
refuses "another account's repository" "other-owner/$name" "is not in the signed-in account."

new_case
refuses "a repository GitHub doesn't have" "$name" "GitHub has no repository $name in the signed-in account"

new_case
repo_fixture "$name" '.topics = ["agent-skills"]'
refuses "no skill-test topic" "$name" "it has no skill-test topic"

new_case
repo_fixture "$name" '.topics = null'
refuses "no topics at all" "$name" "it has no skill-test topic"

new_case
repo_fixture "$name" '.private = false'
refuses "a public repository" "$name" "it is not private"

new_case
repo_fixture "$name" '.fork = true'
refuses "a fork" "$name" "it is a fork"

new_case
repo_fixture "$name" '.full_name = "someone-else/\(.name)"'
refuses "GitHub answers with another repository (renamed or moved)" "$name" "GitHub gives it another owner or name"

new_case
repo_fixture "$name" '.private = false | .fork = true | .topics = []'
refuses "every problem at once, all named" "$name" "it is not private; it is a fork; it has no skill-test topic"

# --- teardown.sh --list ------------------------------------------------------------

new_case
repo_fixture "$name"
repo_fixture "skilltest-other-skill-20260103-0000"
repo_fixture "skilltest-template-20260104-0000" '.topics = []'
repo_fixture "example-repo" '.topics = ["agent-skills"]'
repo_fixture "hand-made" '.topics = ["skill-test"]'
answer=""
run teardown.sh --list
check "teardown --list: lists the leftovers, says which teardown.sh refuses, and sends nothing" \
  '[ "$status" -eq 0 ] && nothing_sent \
    && grep -qxF "$name  private  created 2026-01-02T03:04:10Z  teardown: tests/live/template/teardown.sh $name" <<<"$out" \
    && grep -qF "skilltest-other-skill-20260103-0000  private  created 2026-01-02T03:04:10Z  teardown: tests/live/other-skill/teardown.sh" <<<"$out" \
    && grep -qF "skilltest-template-20260104-0000  private  created 2026-01-02T03:04:10Z  no skill-test topic" <<<"$out" \
    && grep -qF "hand-made  private  created 2026-01-02T03:04:10Z  not a name this harness gives" <<<"$out" \
    && ! grep -qF "example-repo" <<<"$out" && [ "$(wc -l <<<"$out" | tr -d " ")" -eq 4 ]'

new_case
run teardown.sh --list
check "teardown --list: says so when there are none" \
  '[ "$status" -eq 0 ] && [ "$out" = "no repositories with the skill-test topic or a skilltest- name in the signed-in account" ]'

# --- teardown.sh: usage ------------------------------------------------------------

new_case
run teardown.sh
check "teardown: stops with usage when given nothing" '[ "$status" -eq 2 ] && grep -q "^usage: " <<<"$out" && nothing_sent'

new_case
repo_fixture "$name"
run teardown.sh "$name" "$name"
check "teardown: stops with usage when given two repositories" '[ "$status" -eq 2 ] && grep -q "^usage: " <<<"$out" && nothing_sent'

new_case
out="$(GH_FIXTURES="$work/no-such-folder" PATH="$fakebin:$PATH" "$BASH" "$live/template/teardown.sh" --list 2>&1)"
status=$?
check "teardown: stops when GH_FIXTURES is not a folder, without calling gh" \
  '[ "$status" -eq 2 ] && grep -qF "error: GH_FIXTURES is $work/no-such-folder, which is not a folder" <<<"$out"'

# Without fixture mode and without gh, it must stop before doing anything.
new_case
bin="$work/bin-$cases"
mkdir -p "$bin"
for tool in jq dirname basename mktemp rm cat sed awk tr grep date; do
  ln -s "$(command -v "$tool")" "$bin/$tool"
done
out="$(PATH="$bin" "$BASH" "$live/template/teardown.sh" --list 2>&1)"
status=$?
check "teardown: stops when there is no gh on the PATH" \
  '[ "$status" -eq 2 ] && grep -qF "error: this needs the GitHub CLI (gh), and there is no gh on the PATH." <<<"$out"'

# --- setup.sh ----------------------------------------------------------------------

new_case
repo_fixture "$name"
run setup.sh
check "setup: makes a private repository with its name and topic, seeds it, and prints only its name" \
  '[ "$status" -eq 0 ] \
    && [ "$(GH_FIXTURES="$fx" GH_FIXTURES_LOG="$log" SKILLTEST_STAMP="$stamp" PATH="$fakebin:$PATH" "$BASH" "$live/template/setup.sh" 2>/dev/null)" = "$owner/$name" ] \
    && grep -q "^POST user/repos -f name=$name -F private=true -F auto_init=true " <<<"$(writes)" \
    && grep -qx "PUT repos/$owner/$name/topics -f names\[\]=skill-test" <<<"$(writes)" \
    && grep -q "^PUT repos/$owner/$name/contents/skill-test.txt " <<<"$(writes)" \
    && ! grep -q "^DELETE" <<<"$(writes)"'

new_case
repo_fixture "$name" '.topics = []'
run setup.sh
check "setup: when GitHub doesn't show the topic, leaves the repository in place and says how to remove it" \
  '[ "$status" -eq 1 ] && ! grep -q "^DELETE" <<<"$(writes)" \
    && grep -qF "$name is left in place for inspection. To delete it later: tests/live/template/teardown.sh $name" <<<"$out"'

new_case
run setup.sh
check "setup: when GitHub can't read it back, leaves it in place" \
  '[ "$status" -eq 1 ] && ! grep -q "^DELETE" <<<"$(writes)" && grep -qF "could not read it back from GitHub" <<<"$out"'

new_case
repo_fixture "$name"
out="$(GH_FIXTURES="$fx" GH_FIXTURES_LOG="$log" SKILLTEST_STAMP="2026-01-02" PATH="$fakebin:$PATH" "$BASH" "$live/template/setup.sh" 2>&1)"
status=$?
check "setup: stops on a SKILLTEST_STAMP of the wrong form, before sending anything" \
  '[ "$status" -eq 2 ] && nothing_sent && grep -qF "SKILLTEST_STAMP must look like" <<<"$out"'

new_case
mkdir -p "$work/live-copy/Bad_Name"
cp "$live/lib.sh" "$work/live-copy/lib.sh"
cp "$live/template/setup.sh" "$work/live-copy/Bad_Name/setup.sh"
script_dir="$work/live-copy/Bad_Name"
run setup.sh
script_dir="$live/template"
check "setup: stops when its folder name is not a skill name, before sending anything" \
  '[ "$status" -eq 2 ] && nothing_sent && grep -qF "the folder name \"Bad_Name\" is not a skill name" <<<"$out"'

new_case
run setup.sh extra
check "setup: stops with usage when given an argument" '[ "$status" -eq 2 ] && grep -q "^usage: " <<<"$out" && nothing_sent'

# --- verify.sh ---------------------------------------------------------------------

seeded() { mkdir -p "$fx/repos/$owner/$name/contents" && echo '{"name": "skill-test.txt"}' > "$fx/repos/$owner/$name/contents/skill-test.txt.json"; }

new_case
repo_fixture "$name"
seeded
run verify.sh "$owner/$name"
check "verify: prints one ok line per assertion and exits 0 when all hold" \
  '[ "$status" -eq 0 ] && nothing_sent && [ "$(grep -c "^ok: " <<<"$out")" -eq 3 ] \
    && ! grep -q "^FAILED: " <<<"$out" && grep -qx "all 3 assertions held" <<<"$out"'

new_case
repo_fixture "$name" '.topics = []'
run verify.sh "$name"
check "verify: prints a FAILED line for each assertion that doesn't hold and exits 1" \
  '[ "$status" -eq 1 ] && grep -qx "FAILED: it has the skill-test topic" <<<"$out" \
    && grep -qx "FAILED: the seeded file skill-test.txt is on the default branch" <<<"$out" \
    && grep -qx "ok: the repository is private" <<<"$out" && grep -qx "2 of 3 assertions FAILED" <<<"$out"'

new_case
repo_fixture "example-repo"
run verify.sh "$owner/example-repo"
check "verify: refuses a repository setup.sh doesn't name" \
  '[ "$status" -eq 1 ] && grep -q "^refused: " <<<"$out" && ! grep -q "^ok: " <<<"$out"'

new_case
run verify.sh
check "verify: stops with usage when given nothing" '[ "$status" -eq 2 ] && grep -q "^usage: " <<<"$out"'

echo
if [ "$failures" -gt 0 ]; then
  echo "$failures of $cases cases FAILED"
  exit 1
fi
echo "all $cases cases behaved as expected"
