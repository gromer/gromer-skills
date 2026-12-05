# AGENTS.md

Guidance for coding agents working in this repository.

## What this is

A collection of agent skills in the open [Agent Skills](https://agentskills.io)
format, distributed three ways from the same files: `gh skill install`, a
Claude Code / Codex plugin marketplace, and upload zips for the Claude apps.
There is no application code. The repository is markdown skills plus the bash
scripts that check and package them.

## Commands

The scripts need `yq` (the Go one by mikefarah, v4 or later, not the Python
wrapper) and `jq`. On macOS: `brew install yq jq`. `package.sh` also needs
`git`, `test-package.sh` also needs `unzip`, and `gh skill` needs GitHub CLI
2.90 or later. `test-skills.sh` needs `jq`, and the live tests also need `gh`.

```bash
./scripts/validate.sh                 # check the manifest and every skill
./scripts/validate.sh --skill <name>  # check one skill only, not the manifest
./scripts/test-validate.sh            # check that validate.sh catches broken examples
./scripts/package.sh                  # zip uploadable skills into dist/
./scripts/test-package.sh             # check that package.sh makes the right zips
./scripts/test-skills.sh              # run the L2 tests (tests/**/test-*.sh)
gh skill publish --dry-run            # check against the Agent Skills spec
```

CI (`.github/workflows/validate.yml`) runs all of these except the `--skill`
form (which `package.sh` calls for each skill) on every push to `main` and
every pull request, so run them before pushing a change to a script or skill.

The test scripts have no way to run a single case. Each runs every case
and ends with `all N cases behaved as expected` or `M of N cases FAILED`. To
work on one case, find its `FAILED` line in the output.

## How the pieces fit

- `skills/<name>/SKILL.md` is a skill. Supporting files sit beside it in
  `references/`, `scripts/` or `assets/`.
- `.claude-plugin/marketplace.json` lists every skill folder in its one
  plugin's `skills` array. `validate.sh` fails if that list and the folders
  under `skills/` differ, so adding or renaming a skill means editing both.
- `README.md` has a skills table with a "Works in" and an "Upload to the Claude
  apps" column. Nothing checks it, so keep it in step by hand.
- `docs/skill-template.md` is the starting point for a new skill. The README's
  "Adding a skill" section has the full steps.
- `tests/` and `evals/` hold the tests of what skills do, outside `skills/` so
  installs and zips don't carry them. See [Testing a skill](#testing-a-skill).

`validate.sh` is the single source of the frontmatter rules. `package.sh` reads
no frontmatter itself: it calls `validate.sh --skill <name>` for each skill and
makes a zip only when that prints no `error:` and no `note:` line. A `note:`
means the frontmatter has a key outside the six the Claude apps accept on
upload (`name`, `description`, `license`, `compatibility`, `metadata`,
`allowed-tools`). It can appear beside `error:` lines, so it doesn't say the
skill is valid. So a rule about which frontmatter can be uploaded belongs in
`validate.sh`, not `package.sh`.

`package.sh` skips three more kinds of skill on its own, because they are
about what git holds and not about frontmatter: one whose `SKILL.md` is a
symbolic link, one whose folder under `skills/` is itself a symbolic link, and
one with nothing committed.

`package.sh` zips each skill from `HEAD` with `git archive`, not from the
working tree. Uncommitted changes are not in the zip, and it won't run outside
a git checkout. It replaces `dist/` only after every skill is handled.

## Releases

`gh skill install` and `gh skill update` read the latest release tag, while
the plugin routes follow `main`. A skill change that is merged but not released
reaches plugin users only.

Make a release by starting `.github/workflows/release.yml` by hand: Actions >
Release > Run workflow, on `main`, with the version as `vX.Y.Z`. Don't release
with `gh skill publish --tag`: it publishes before anything is checked, and it
can't attach zips. The workflow has two jobs. `check` can only read: it refuses
a branch other than the default one, a version that is not `vX.Y.Z` and a tag
that already exists, then runs `validate.sh` and `gh skill publish --dry-run`.
`release` runs only when `check` passed and is the only job that can write: it
runs `package.sh`, then creates the tag and the release together with
`gh release create`, on the commit that was checked. So a run that fails
leaves no tag and no release, and any zips are attached before the release is
published. An empty `dist/` is not a failure there: `issue-flow`, the only
skill today, can't be uploaded, so releases currently carry no zip.

## Conventions in the scripts

- They must run on macOS's own `/bin/bash` 3.2 as well as newer ones: no
  associative arrays, `mapfile`, `${var,,}` and the like.
- When `validate.sh` could run (exit 0 or 1), every line it prints starts with
  `error: `, `note: `, `ok: ` or `validation failed: `. `test-validate.sh` fails
  a case if a raw message from bash, jq or yq gets through, so catch tool
  errors and reword them. Exit-2 messages may also have `usage: ` lines, and
  indented continuation lines under an `error: ` or `usage: ` line.
- In `validate.sh`, exit 1 means a problem was found in what was checked. In
  `package.sh`, exit 1 means only that the last commit has no skill: a skill
  that `validate.sh` finds an error in is skipped with a line saying why, and
  the exit is still 0. In both, exit 2 means the script couldn't run (bad
  usage, missing tool). The test scripts exit 1 for any failure, including
  when they can't make their temporary folder; `test-skills.sh` also exits 2
  for bad usage.
- Tests build each case as a small repository in a temporary folder, starting
  from `new_repo` in `scripts/test-helpers.sh` and changing one thing. They
  write nothing inside this repository. A new rule in `validate.sh` or
  `package.sh` gets a case in the matching test script, and a new rule in
  `test-skills.sh` or `tests/live/lib.sh` gets a case in `test-skills.sh` or
  `tests/live/test-live.sh`.
- Workflow actions are pinned to a commit SHA with the version in a comment.

## Writing skills

- The folder name must equal the frontmatter `name`: lowercase letters, numbers
  and hyphens, at most 64 characters, with no hyphen at the start or end and
  no two hyphens in a row.
- Tools decide whether to load a skill from `description` alone, so lead with
  the main use and the words someone would use to ask for it. It can't be
  empty or longer than 1024 characters.
- Keep `license: MIT` in the frontmatter. Installs and zips carry only the
  skill's folder, so the repository's `LICENSE` doesn't travel with it.
- Add a frontmatter key outside the six above only when a tool needs it, since
  it costs the skill its upload zip.

`issue-flow` is written for three desktop apps at once. `SKILL.md` holds the
flow and names seven abstract actions (start a session, choose a session's
model, message a session, wait for a session, ask the owner, show a form, notify
the owner) without saying which tool does each. Each file in
`skills/issue-flow/references/` is one app's guide: it maps those actions to
that app's tools.

The one place `SKILL.md` names app tools is the table in its "Which app" step,
which uses them to tell the apps apart and pick the guide. Leave that table in
place, and keep app-specific tool names out of the rest of `SKILL.md`.

The three guides also share sections beyond the seven actions: "Test-build
credential boundary", "Reporting back", "Check CI" and "Naming sessions to the
owner". When the flow gains or changes an action, or one of these shared
sections changes, update all three guides.

## Testing a skill

`validate.sh` and `package.sh` check a skill's structure. These levels check
what it does. A skill's issue lists cases for each level by these names.

| Level | What it checks | Where and how | When it runs | Pass |
|---|---|---|---|---|
| L1 Static | Frontmatter, folder name, manifest in step | `./scripts/validate.sh`, `gh skill publish --dry-run` | CI, every PR | exit 0 |
| L2 Script unit | Each helper script in a skill's `scripts/`, against fixtures, one changed thing per case | `tests/skills/<skill>/test-*.sh`, run by `./scripts/test-skills.sh` | CI, every PR | `all N cases behaved as expected` |
| L3 Trigger | The skill loads for the asks it's for, and not for near-misses | `evals/<skill>/`, `claude plugin eval` | Locally, before merging a skill change | Each should-trigger case fires in at least 2 of 3 runs; each should-not case in 0 of 3 |
| L4 Behavior (offline) | The skill follows its process, with its helper scripts in fixture mode | `evals/<skill>/`, `claude plugin eval --threshold 1.0` | Locally | Case score 1.0 |
| L5 Live end-to-end | The real effect on GitHub, in a throwaway repository | `tests/live/<skill>/`: `setup.sh`, the skill in a real session, `verify.sh`, `teardown.sh` | Locally, with the owner's approval for each run | `verify.sh` exits 0 and teardown is confirmed |
| L6 Cross-provider | The skill loads and works in Codex and GitHub Copilot | `gh skill install … --agent codex` and `--agent github-copilot`, then the first L3 prompt and the first L4 case by hand | By hand, once per release | The skill loads and the case passes |

CI runs only L1 and L2. Evals run Claude sessions on the owner's plan, so they
run locally, and no API key is stored in this repository.

**Where results go.** Post each L5 and L6 run as a comment on that skill's
issue: the commit, what ran, each `verify.sh` line or what was tried by hand,
and for L5 the repository's short name, `skilltest-<skill>-<stamp>`, and how
teardown ended. This repository and its issues are public, so the comment
names no account: follow the rule in [L5: live tests](#l5-live-tests) under
"Login and scopes". The harness prints the short name in everything meant for
people, so its lines can be pasted as they are. L6 failures also go in the
README's "Works in" column.

### L2: helper scripts

A new helper script in `skills/<name>/scripts/` needs L2 cases in the same
PR. Put them in `tests/skills/<name>/test-<script>.sh`, in the style of
`scripts/test-validate.sh`: source `scripts/test-helpers.sh`, build each case
in its temporary folder, report each case with `report`, and end with
`all N cases behaved as expected` (exit 0) or `M of N cases FAILED` (exit 1).
`./scripts/test-skills.sh` runs every `tests/**/test-*.sh` and adds up their
cases; a file that ends any other way counts as one failed case. Like the
other scripts, the tests must run on macOS's `/bin/bash` 3.2 and write
nothing inside the repository.

### Fixture mode

Every read-only helper script that calls `gh` also takes `GH_FIXTURES=<dir>`.
Then it calls no API and reads recorded JSON instead:

- One file per API path: the answer for `repos/example-owner/example-repo/topics`
  is `<dir>/repos/example-owner/example-repo/topics.json`. Leave out the
  leading slash and the query string.
- A path with no file is "Not Found (HTTP 404)", so a missing file is how a
  case says something doesn't exist.
- The token's scopes, where a script needs them, are the `X-OAuth-Scopes:`
  line of `<dir>/user.headers`.
- A script that writes sends nothing in fixture mode. With
  `GH_FIXTURES_LOG=<file>` it adds each write to that file as one line,
  `METHOD path` and its fields, so a case can check what would have been
  sent.

Installs carry only the skill's folder, so a helper script can't source a file
from elsewhere in this repository. Copy this into the script instead:

```bash
# gh_api <path>: the JSON at an API path, or the recorded fixture for it.
gh_api() {
  if [ -n "${GH_FIXTURES:-}" ]; then
    local p="${1#/}"
    p="${p%%\?*}"
    [ -f "$GH_FIXTURES/$p.json" ] || { echo "gh: Not Found (HTTP 404)" >&2; return 1; }
    cat "$GH_FIXTURES/$p.json"
  else
    gh api "$1"
  fi
}
```

`tests/live/lib.sh` follows the same rules, and is the fuller example.

Fixtures are sanitized. They hold no tokens and no secret values, and they use
made-up owners and repositories (`example-owner`, `example-repo`), never real
ones. Put a skill's fixtures under `tests/skills/<name>/fixtures/`.
`test-skills.sh` fails any file under a `fixtures/` folder in `tests/` that
holds text shaped like a GitHub token or a private key.

### L3 and L4: evals

Eval cases live in `evals/<skill>/<case>/`. [evals/README.md](evals/README.md)
has the layout, the frontmatter every case needs (the `plugins:` line among
it, without which the skill isn't loaded), the run command and the graders.

### L5: live tests

`tests/live/template/` is a working live test, and `tests/live/lib.sh` holds
what live tests share. For a skill, copy the template folder to
`tests/live/<skill>/` (the folder's name is the skill's name), then change
`seed()` in `setup.sh` and the assertions in `verify.sh`.

**Login and scopes.** A live run uses the owner's own `gh` login: check it
with `gh auth status` before setup. A session may run `setup.sh` and
`verify.sh` with that login, and the owner approves each run. The token needs
the `repo` scope to create the private repository, set its topic and seed it,
and the `delete_repo` scope to delete it. Without `delete_repo`, `teardown.sh`
prints the exact delete command for the owner to run; the owner can add the
scope themselves with `gh auth refresh -h github.com -s delete_repo`. No token
is stored in this repository or given to a session for the run. This
repository is public, so the run's comment on the skill's issue says that the
owner's own login was used without naming it, and records no other account
details beyond scope names. It names the repository by its short name only,
never by the `<owner>/<name>` that `setup.sh` prints for the next step or the
delete command `teardown.sh` prints for the owner. Those two are the only
places the harness prints the account.

1. The owner approves the run.
2. `repo="$(tests/live/<skill>/setup.sh)"` makes a private repository named
   `skilltest-<skill>-<yyyymmdd-hhmm>` (UTC) in the signed-in account, with
   the topic `skill-test`, seeds it and prints its full name.
3. Run the skill against it in a real session.
4. `tests/live/<skill>/verify.sh "$repo"` prints one `ok: ` or `FAILED: `
   line per assertion and exits 0 only when every one held.
5. `tests/live/<skill>/teardown.sh "$repo"` deletes it after the owner types
   its name, and only then. An agent asks the owner first, and passes the
   name only after the owner says yes. If gh's token has no `delete_repo`
   scope, it deletes nothing, prints `gh repo delete <owner/name> --yes` for
   the owner to run, and exits 3.

Teardown refuses, and touches nothing, unless the repository has a name
`setup.sh` gives for that skill, is in the signed-in account, is private, is
not a fork and has the `skill-test` topic. Nothing deletes a repository on its
own: a failed run leaves its repository in place for inspection.
`teardown.sh --list` lists the leftovers, with the command to remove each or
why teardown would refuse it. Live tests never run in CI.

`tests/live/test-live.sh` checks these rules offline, in fixture mode, with a
`gh` on the `PATH` that fails the case if anything calls it. A change to
`lib.sh` or the template gets a case there.
