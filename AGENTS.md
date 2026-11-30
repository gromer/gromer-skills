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
wrapper) and `jq`. On macOS: `brew install yq jq`.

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

`validate.sh` is the single source of the rules. `package.sh` reads no
frontmatter itself: it calls `validate.sh --skill <name>` for each skill and
makes a zip exactly when that prints no `error:` and no `note:` line. A `note:`
means the skill is valid but its frontmatter has a key outside the six the
Claude apps accept on upload (`name`, `description`, `license`,
`compatibility`, `metadata`, `allowed-tools`). So a rule about what can be
uploaded belongs in `validate.sh`, not `package.sh`.

`package.sh` zips each skill from `HEAD` with `git archive`, not from the
working tree. Uncommitted changes are not in the zip, and it won't run outside
a git checkout. It replaces `dist/` only after every skill is handled.

## Releases

`gh skill install` and `gh skill update` read the latest release tag, while
the plugin routes follow `main`. A skill change that is merged but not released
reaches plugin users only. Cut a release with `gh skill publish --tag vX.Y.Z`;
`.github/workflows/release.yml` then validates, packages and attaches the zips.
An empty `dist/` is not a failure there: `issue-flow`, the only skill today,
can't be uploaded, so releases currently carry no zip.

## Conventions in the scripts

- They must run on macOS's own `/bin/bash` 3.2 as well as newer ones: no
  associative arrays, `mapfile`, `${var,,}` and the like.
- When `validate.sh` could run (exit 0 or 1), every line it prints
  starts with `error: `, `note: `, `ok: ` or `validation failed: `. `test-validate.sh` fails a case if a raw message from
  bash, jq or yq gets through, so catch tool errors and reword them. Exit-2
  messages may also have `usage: ` lines and indented continuation lines under
  an `error: ` line.
- Exit 1 means a problem was found in what was checked. Exit 2 means the script
  couldn't run (bad usage, missing tool).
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
  the main use and the words someone would use to ask for it.
- Keep `license: MIT` in the frontmatter. Installs and zips carry only the
  skill's folder, so the repository's `LICENSE` doesn't travel with it.
- Add a frontmatter key outside the six above only when a tool needs it, since
  it costs the skill its upload zip.

`issue-flow` is written for three desktop apps at once. `SKILL.md` holds the
flow and names six abstract actions (start a session, message a session, wait
for a session, ask the owner, show a form, notify the owner) without naming
tools. Each file in `skills/issue-flow/references/` maps those actions to one
app's tools. Keep app-specific tool names out of `SKILL.md`, and when the flow
gains or changes an action, update all three app guides.
