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
2.90 or later.

```bash
./scripts/validate.sh                 # check the manifest and every skill
./scripts/validate.sh --skill <name>  # check one skill only, not the manifest
./scripts/test-validate.sh            # check that validate.sh catches broken examples
./scripts/package.sh                  # zip uploadable skills into dist/
./scripts/test-package.sh             # check that package.sh makes the right zips
gh skill publish --dry-run            # check against the Agent Skills spec
```

CI (`.github/workflows/validate.yml`) runs all of these except the `--skill`
form (which `package.sh` calls for each skill) on every push to `main` and
every pull request, so run them before pushing a change to a script or skill.

The two test scripts have no way to run a single case. Each runs every case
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
published. An empty `dist/` is not a failure there: a release whose skills
can't be uploaded carries no zip. Today `context-audit` gets a zip and
`issue-flow` doesn't.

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
  usage, missing tool). The two test scripts exit 1 for any failure, including
  when they can't make their temporary folder.
- Tests build each case as a small repository in a temporary folder, starting
  from `new_repo` in `scripts/test-helpers.sh` and changing one thing. They
  write nothing inside this repository. A new rule in `validate.sh` or
  `package.sh` gets a case in the matching test script.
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
flow and names seven abstract actions (start a worker, choose a worker's
model, message a worker, wait for a worker, ask the owner, show a form, notify
the owner) without saying which tool does each. A worker is a session or a
sub-agent. `SKILL.md` leaves which kind each role gets to the guides, apart
from owner testing, which is always a session. Each file in `skills/issue-flow/references/` is one app's guide: it says
which kind of worker each role runs in, and maps those actions to that app's
tools. Today the Claude guide runs coding and review as sub-agents and testing
as a session, and the ChatGPT and Copilot guides run every role in a session.

The one place `SKILL.md` names app tools is the table in its "Which app" step,
which uses them to tell the apps apart and pick the guide. Leave that table in
place, and keep app-specific tool names out of the rest of `SKILL.md`.

The three guides also share sections beyond the seven actions: "Which kind of
worker", "Test-build credential boundary", "Reporting back", "Check CI" and
"Naming sessions to the owner". When the flow gains or changes an action, or one of these shared
sections changes, update all three guides.

`context-audit` has the same shape for a different reason: each coding agent
keeps its config in different places. `SKILL.md` holds the audit steps and
names no tool's commands or config paths. Each file in
`skills/context-audit/references/` is one tool's guide, with the four sections
the steps point to by name: "Measure the baseline", "Where things load from",
"Turning things off" and "Pitfalls". The one place `SKILL.md` names tools is
the table in its "Which tool" step. A new guide adds its row there. When a
step starts pointing to a new section, add that section to every guide.
