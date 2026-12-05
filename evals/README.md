# Evals

Eval suites for the skills, run with `claude plugin eval`: the L3 (trigger)
and L4 (behavior, offline) levels in "Testing a skill" in
[AGENTS.md](../AGENTS.md#testing-a-skill). They live here, not in
`skills/<name>/`, so `gh skill install` and the upload zips don't carry them.

Evals run Claude sessions on your own plan, so they run locally, on demand,
before merging a skill change. CI doesn't run them, and no API key is stored
in this repository.

## Layout

```
evals/
└── <skill>/
    └── <case>/
        ├── prompt.md        the prompt, and the case's settings in frontmatter
        └── graders/
            └── <grader>.md  one file per grader
```

Every case's `prompt.md` frontmatter has these keys besides the usual
`max_turns`, `timeout_seconds`, `allowed_tools` and `runs`:

- `name: <skill>/<case>`, so cases of different skills don't share a name in
  reports and `--case` can pick them.
- `tags: [<skill>, L3]` (or `L4`), so `--tag` can run one skill's suite.
- `plugins: [../../../skills/<skill>]`, the skill under test, as a path from
  the case's folder. `claude plugin eval .` finds no plugin at the root of
  this repository, because it is laid out as a marketplace
  (`.claude-plugin/marketplace.json`) with no `plugin.json`. Without this
  line the cases would run with no skill loaded, and the with-skill and
  without-skill arms would be the same.

`claude plugin eval` finds `evals/` on its own: it is the default folder, and
the marketplace has no `plugin.json` with an `experimental.evals` key to
change it. Reports go to `evals/results/`, which git ignores.

## Running

From the root of the repository:

```bash
claude plugin eval . --tag issue-flow --no-publish
```

Leave out `--tag` to run every suite. Ablation is on by default: each case
also runs once per run without the skill, and the report shows the
difference. The first run asks you to confirm that you trust this folder;
answer it in a terminal.

In the Claude desktop app's sandbox, `claude plugin eval` can't start its own
sessions (it reports `run could not start (EPERM)`). Run it in a terminal
outside the app's sandbox.

## Graders for triggering (L3)

A skill the model loads by itself shows up as a call to the `Skill` tool, so
its should-trigger cases use a `tool_used` grader:

```markdown
---
type: tool_used
tool: Skill
input_match: <skill>
---
```

With ablation on, this grader is a "plugin-fired" indicator in the report
rather than part of the score. A should-not-trigger case uses the same grader
with `min: 0`, `max: 0` and `arm: both`, which makes it part of the score.

The L3 pass rule: each should-trigger case fires in at least 2 of 3 runs, and
each should-not-trigger case in none of 3.

### issue-flow

`issue-flow` has `disable-model-invocation: true`: it loads only when the
owner types `/issue-flow`, never because the model chose it. A slash command
loads the skill without a `Skill` tool call, so its should-trigger case can't
use the grader above. Instead, `should-trigger` types `/issue-flow 12` and
checks the skill's first visible effect: in an eval session there are no
desktop-app session tools, so the skill says it needs one of the desktop apps
and stops. `should-not-trigger` asks for the same work in plain words and
checks that the model doesn't call the skill.
