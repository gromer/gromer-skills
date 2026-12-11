# context-audit

`context-audit` finds out what a coding agent session in one repository loads
before your first prompt. That covers instruction files such as `CLAUDE.md` and
`AGENTS.md`, MCP tools and server instructions, skills, plugins, custom agents
and startup hooks. It splits them into what is global (the same in every repo)
and what belongs to this repo, then recommends cuts with an estimated token
saving. It changes nothing unless you ask it to afterwards.

## Install and run

The steps in `SKILL.md` work in any agent. Where each agent keeps its config
differs, so each agent gets a guide in `references/`:

| Agent | Guide | Status |
|---|---|---|
| Claude Code: the CLI, the desktop app's Code tab and the IDE extensions | [claude-code.md](references/claude-code.md) | Ready |
| Codex: the CLI and the ChatGPT desktop app | None yet | [#53](https://github.com/gromer/gromer-skills/issues/53) |
| GitHub Copilot: the Copilot CLI and agent mode in VS Code | [copilot.md](references/copilot.md) | Ready |

In an agent with no guide, the skill says so and audits only the repo's
instruction files, with every figure marked as an estimate.

With GitHub CLI 2.99 or later:

```bash
gh skill install gromer/gromer-skills context-audit --agent claude-code --scope user
gh skill install gromer/gromer-skills context-audit --agent github-copilot --scope user
```

Run the line for your agent. `--scope user` installs it once for every repo, which is what you want for a
skill you run in each of them. It's also in the
[Claude Code plugin](../../README.md#as-a-claude-code-plugin), as
`/gromer-skills:context-audit`, and in each release as an upload zip for the
Claude apps. An uploaded copy also loads in the desktop app's Code tab. In chat
it can't read your config, so it can't audit.

In the repo you want to audit, ask for it, for example:

```text
/context-audit
why is my context so big before I've typed anything?
```

## What it asks of you

**A measurement from a fresh session.** The skill can't run your agent's
context view itself, and the session it runs in already holds the skill and
your conversation. It asks you to start a new session in the same repo, run
the command its guide names (`/context all` in Claude Code; `/context` and
`/env` in the Copilot CLI; the context-window control in VS Code), and paste
the output or a screenshot. You can skip this. Every figure is then an estimate,
and the report says which characters-per-token ratio it used.

**Your call count and models, optionally.** With them, it turns the saving per
call into cache-read tokens over a period. It doesn't quote prices from memory,
and it calls the result an API-equivalent estimate, since subscriptions aren't
billed per token.

## The report

1. Current baseline → projected baseline, in one line.
2. A table of every item: global, this repo, or harness and managed, with its
   size and a recommendation. The system prompt, built-in tools and anything an
   admin sets are reported but never recommended for cutting.
3. **Do once (global)** and **Do in this repo**, as numbered actions, biggest
   saving first, each ending with a re-measure.
4. Anything it can't explain, such as a large message count in a fresh session.
   That often means a startup hook adds content.
5. An offer to draft slimmed instruction files and the docs that the moved
   material goes to. Nothing is edited unless you say yes.

For instruction files, it sorts content into what must stay loaded (rules that
hold on every call, a short file map, everyday commands), what can move to a
docs file with a one-line pointer, and any "never" rule buried in moving
material, which it hoists into a hard-rules list so it stays loaded.

## Auditing several repos

Run it once in each repo. Global items, such as connectors, plugins and your
own MCP servers and instruction files, are the same everywhere. Fix them in the
first audit. Later audits notice the global list is already lean, say so in one
line, and focus on that repo's own items.

Some global items are needed in some repos and not others. Each guide shows
how to turn a server, plugin or skill off for one repo only, where the agent
allows it, so you don't have to remove it everywhere.

At work, much of what loads may be set by your organization: policies, org
instructions and agents, and plugins or servers it turns on. The skill reports
those but never recommends cutting them. Where one costs a lot, the report says
what to raise with whoever manages it.

## Privacy

The skill reads your agent's config, which can hold credentials in server
URLs, headers and env values. It redacts tokens, keys and credentials before
quoting anything. From settings files it reports key names and hook event types
only, and it doesn't print config files that can hold credentials. The report
names your connectors and servers, so check it before you paste it anywhere
public.
