# issue-flow

`issue-flow` takes one or more GitHub issues through coding, a review loop,
owner testing, CI, and merge. Each role runs in a separate worker: a session
you can open in the app, or a sub-agent that reports back to the orchestrator.
In the Claude app, coding and review run as sub-agents, so review starts as
soon as coding reports and only the testing session shows in the sidebar. In
the ChatGPT and GitHub Copilot apps, every role runs in a session. Owner
testing is always a session, and the flow asks you to check the result before
it merges. It can work on issues from another repository when the issue or
project instructions identify the repository where the PR belongs.

## Install and run

This skill needs session tools in the **Claude, ChatGPT, or GitHub Copilot desktop
app**. It does not run in their command-line tools. The
[Claude](references/claude-app.md) guide has been used for real runs, though
not yet with coding and review as sub-agents from start to merge. The
[ChatGPT](references/chatgpt-app.md) and
[GitHub Copilot](references/copilot-app.md) guides have not been through a full
run. The three-app flow has not had a full run since those guides were added.

With GitHub CLI 2.99 or later, install for the agent used by your desktop app:

```bash
# Claude desktop app (Code sessions)
gh skill install gromer/gromer-skills issue-flow --agent claude-code --scope user
# ChatGPT desktop app
gh skill install gromer/gromer-skills issue-flow --agent codex --scope user
# GitHub Copilot desktop app
gh skill install gromer/gromer-skills issue-flow --agent github-copilot --scope user
```

In a project folder, invoke `/issue-flow` with one or more issue references, in
the order you want them handled. For example:

```text
/issue-flow 12 repo#12 owner/repo#12 https://github.com/owner/repo/issues/12
```

The **launch repo** is the repository in the folder you start the flow in. `12`
means an issue in the launch repo. If it isn't there, the flow says so, lists
the other forms, and doesn't look in other repositories. `repo#12` uses the
same owner as the launch repo. An `owner/repo#12` reference or issue URL names
both. If the app does not pass the references to the skill, put them in your
message.

A parent issue runs its open sub-issues in order, honouring GitHub's blocked-by
links: a sub-issue blocked by a later one moves to just after it. Closed
sub-issues are listed as already done, sub-issues with sub-issues of their own
are expanded in place, and no parent gets a PR. When some sub-issues don't
depend on each other, the flow asks whether to run them side by side.

## Launch from a docs repo

You can keep the docs for a platform of several code repos in one repository,
and run the flow from there on issues that live in the code repos, for example
`/issue-flow api#12`. The flow then treats the launch repo as the **docs repo**.
It reads the docs repo's `AGENTS.md` or `CLAUDE.md` on every run, puts the
platform-wide rules it finds there in every brief, picks the docs that bear on
the issue, and gives their paths to the coding and review workers as read-only
context. The review worker checks the change against them.

A change can also leave the docs out of date. When there is a docs repo, the
flow asks you once, at the start, what to do about that: open a docs PR, file a
follow-up issue in the docs repo, or do nothing. Unless you say otherwise, it
files a follow-up issue. Each review report then ends with
`DOCS: NO CHANGE NEEDED` or `DOCS: OUT OF DATE (<files>)`, with a line per file
saying what no longer matches. A follow-up issue links the code PR. A docs PR
gets its own coding worker and review loop in the docs repo, has no owner
testing, links the code PR, and is never merged before it. Those docs PR
workers are the only ones that change anything in the docs repo.

The docs repo's instruction file can say where each code repo's local clone is.
For example:

```markdown
## Repositories

| Repository | Local path | What it covers |
|---|---|---|
| `acme/api` | `~/Code/acme/api` | The HTTP API and its database migrations |
| `acme/web` | `~/Code/acme/web` | The web app |
| `acme/infra` | `~/Code/acme/infra` | Deploy scripts and cloud setup |

## Rules for every repository

- Public API changes need a line in `docs/api/changelog.md`.
```

Without a path there, the flow looks for a sibling folder with the
repository's name, then asks you.

When you launch from the code repo the work happens in, its instruction file
can name the docs repo and its local path, and the flow gives the coding and
review workers the docs in the same way. Platform-wide rules are read only
from the launch repo's instruction file, so the docs repo's own rules don't
reach the briefs in that case. With no docs repo named there, the flow runs
without any docs steps and asks nothing about docs.

When you launch from any other repository than the one the work happens in,
the flow treats the launch repo as the docs repo, unless its instruction file
or the work repo's names a different one.

## Prepare your project

The flow reads the work repository's `AGENTS.md` or `CLAUDE.md` for project
facts. Include test commands and setup; how to run and remove a separate test
copy, including any owner data and device access; which isolated test-scoped
credentials to use for PR test builds and what to do if they are unavailable;
what the agent must never touch without your approval; review look-fors and
project rules; and who may merge and by which method. The flow asks you for a
missing fact rather than guessing it. The exception is a work repository that
is markdown only and gives no test or run steps: the flow doesn't ask for them.

At the start, it asks whether it may merge after owner testing, review, and CI
pass. If the project has no stated merge method and allows more than one, it
asks which to use. If the project keeps your data, it asks whether testing
should use a separate copy of real data, separate empty data, or real data. If
an issue has no manual check-off steps, it asks whether to skip owner testing.
If there is a docs repo, it asks what to do when a PR leaves the docs out of
date.
On every run it shows the issues it resolved, each as `repo#n: title`, and asks
you to confirm the list. Other questions you already answered are skipped.

You can choose the model and effort for each role's worker: coding, review and
testing. Name them after the issues in your `/issue-flow` request (for example
`/issue-flow 12 review on sonnet`), or in the project's `AGENTS.md` or
`CLAUDE.md`:

```markdown
issue-flow workers: coding opus-5.5 high, review sonnet-5.5 medium, testing same
```

An older `issue-flow sub-sessions:` line works the same way. The request wins
over the instruction file. For a role set in neither, the flow asks you at the
start, with "same as this session" as the default. It never offers a model
above the one the orchestrator runs on: to use a higher one, start the
orchestrator on it. Where the app can't choose a worker's model, the flow says
so once and doesn't ask, and you can switch each session in the app. In the
Claude app a sub-agent takes a model family, such as `sonnet`, rather than an
exact version, and the flow can't read back which model a sub-agent got.

In the Claude app you can also put coding or review back in a session of its
own, for example to watch it in the sidebar. Say so after the issues in your
request (`/issue-flow 12 coding in a session`), or add a line to the project's
`AGENTS.md` or `CLAUDE.md`:

```markdown
issue-flow workers: coding in a session
```

The request wins over the instruction file, and both win over the app's
default. In the ChatGPT and GitHub Copilot apps every role is already a
session, so this changes nothing there. Owner testing is always a session.

## Notifications

The Claude desktop app can send its own notification. For ChatGPT and GitHub
Copilot, the flow looks for an executable script at
`~/.config/issue-flow/notify`. It passes one short notification line as the
script's only argument. For example, to send through [ntfy](https://ntfy.sh),
save this script at that path, replace `<your-topic>` with a topic name only you
know, and run `chmod +x ~/.config/issue-flow/notify`:

```sh
#!/bin/sh
curl -fsS -d "$1" "https://ntfy.sh/<your-topic>" > /dev/null
```

If the script is missing or fails, the flow writes the line in its own session
for you to see when you return to the app.
