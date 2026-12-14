---
name: context-audit
description: Audit what a coding agent session loads before the first prompt (instruction files like CLAUDE.md and AGENTS.md, MCP tools and server instructions, skills, plugins, custom agents, startup hooks) and recommend what to cut, split into global fixes and fixes for this repo, with an estimated token saving. Use when the user asks to audit, trim or explain their starting context, baseline context, /context output, token overhead, or "why is my context so big" in a repo.
license: MIT
compatibility: Needs a shell and read access to the agent's own config in the user's home folder. Has full guides for Claude Code (the CLI, the desktop app's Code tab and the IDE extensions) and GitHub Copilot (the Copilot CLI and agent mode in VS Code). In other agents it audits only the repo's instruction files until their guides are added.
---

# Context audit

Find out what this repo's agent sessions carry before any work starts, split it into what is global (the same in every repo) and what belongs to this repo, and recommend cuts with an estimated saving. This skill is read-only: it changes no settings, plugins, MCP servers or instruction files unless the user asks afterwards.

The steps hold for any coding agent. Where things live and which commands show them differ by tool, so each tool has a guide in `references/`. Step 0 picks it, and later steps point to its sections by name.

## 0. Which tool

| You are running in | How to tell | Guide |
|---|---|---|
| Claude Code: the CLI, the desktop app's Code tab or an IDE extension | Your system prompt says Claude Code, or `CLAUDECODE=1` is set in your shell | [references/claude-code.md](references/claude-code.md) |
| Codex: the CLI or the ChatGPT desktop app | Your system prompt says Codex | None yet |
| GitHub Copilot: the Copilot CLI, or agent mode in VS Code | Your system prompt says GitHub Copilot | [references/copilot.md](references/copilot.md) |
| GitHub Copilot in another editor | Your system prompt says GitHub Copilot, and you're not in the Copilot CLI or VS Code | None yet |

Read the guide before step 1.

If there's no guide for your tool, tell the user, then audit only what doesn't depend on it: the repo's instruction files, and the MCP servers and skills you can see in your own context. Label every figure an estimate, and leave out the global fixes, since you don't know where that tool keeps them.

If you can't run shell commands (for example, as a skill uploaded to a chat app), you can't read the repo or the config. Say so and stop.

## 1. Get the measured numbers

You can't run the tool's context view yourself, and this session's context already holds this skill and the conversation. Ask the user to start a **fresh session in this repo**, run what the guide's "Measure the baseline" section says, and paste the text or a screenshot. If they'd rather skip it, carry on and label every figure as an estimate.

Treat the measured view as the source of truth whenever you have it. Your own estimates only fill gaps.

## 2. Gather the inputs (read-only)

The guide's "Where things load from" section has the locations and commands. Cover:

- **MCP servers**: each one, its source (a connector, a plugin, the user's own config or the repo's), its status, and whether its tools load upfront or on demand.
- **Instruction files**: every file loaded at startup, with the files they import. Follow the imports. Files that load only when the agent touches matching paths aren't part of the baseline, so list them apart.
- **Skills, plugins, custom agents and startup hooks**: what's enabled, and where it's configured.
- **Your own context**: this session started from the same baseline, so the instruction files, skill listing, tool names and server instructions you were given show what loads. Use them to check you haven't missed an item, not for sizes.

Keep secrets out of your output. **Redact** tokens, keys or credentials in URLs, headers, env values or commands before you quote anything. From settings files, report key names and hook event types only, never values that look like secrets. Don't print a config file whole when it can hold credentials. The guide says which ones do.

For instruction files with no measured size, estimate tokens from character count (`wc -c`). Markdown full of code, paths and backticks runs about 2.6 characters per token; plain prose about 4. Say which ratio you used. If the measured view gives one file's size, use it to calibrate the ratio for the rest.

## 3. Classify every item

Put each item in one of three groups, because the fix differs:

- **Global**, the same in every repo: connectors, plugins and what they bring, and the user's own MCP servers, skills, agents and instruction files. Fix once, and every repo benefits.
- **This repo**: the repo's MCP config, instruction files and imports, skills, agents, settings and hooks, and any memory the tool keeps for this project.
- **Harness and managed**: the system prompt, built-in tools, and anything an organization or admin sets. Report them, but don't recommend cutting them. At most, suggest raising one with whoever manages it.

The guide's "Where things load from" section says which location is in which group. A global item that other repos need but this one doesn't can often be turned off for this repo alone. List that as a "this repo" action.

## 4. Judge each item

For each MCP server, plugin and skill set, ask: **does work in this repo use it?** Infer the repo's purpose from its README, its instruction files and the languages and tools it uses. Flag:

- servers that are broken (failed to connect, needing authentication that was never set up, a missing executable). They add startup cost and noise and do nothing. Check the guide's "Pitfalls" first: a status check run in a sandbox can make working servers look broken.
- duplicates: the same URL connected more than once, or the same file loaded twice. Note that duplicate servers may be separate accounts needed elsewhere, just not here.
- servers that run unpinned code at every start (for example `@latest`): a security note, not only a size one.
- long server instructions. They can load in full even when the server's tools load on demand.
- tools that load upfront from servers this repo doesn't need. These cost tokens on every call; tools loaded on demand mostly don't.
- skills whose descriptions sit in the listing on every call but never fit this repo's work.

For each instruction file, sort its content into:

- **Keep loaded**: rules that must hold on every call (privacy, never-do rules, safety limits, conventions, PR process), a short file map, and the few commands used in almost every session.
- **Move to docs**: architecture detail, design history, long walkthroughs and rarely used recipes. Leave a one-line pointer to each new doc. Prefer a plain docs file over a skill when other agents read the same file.
- **Hoist before moving**: any "never" or safety rule buried inside material that's moving out. It must stay loaded, gathered in one hard-rules list.

## 5. Estimate the saving

Saving per call = tokens removed from the baseline. If the user knows their API call count and model mix (a usage page, or ask), give:

`tokens removed × API calls ≈ cache-read tokens saved`, priced at the cache-read rate of the models they use. Don't quote prices from memory: use the rates the user gives or the current pricing page, and call it an API-equivalent estimate, since subscriptions aren't billed per token.

Also mention the room it frees before the context window fills and the tool compacts the conversation.

## 6. Report

Reply with:

1. One line: current baseline → projected baseline.
2. A table: item, group (global, this repo, or harness and managed), tokens (measured or est.), recommendation.
3. **Do once (global)** and **Do in this repo**, as short numbered action lists, biggest saving first. Use the commands and files in the guide's "Turning things off" section, and say what each does. End each list with measuring again in a fresh session, to confirm the saving.
4. Anything unexplained, such as a large conversation figure in a fresh session, which can point to a startup hook adding content.
5. An offer to draft the slimmed instruction files and the docs they point to. Don't edit them unless the user says yes.

If the global items are already lean (for example, cleaned up in an earlier audit), say so in one line and focus the report on this repo's items.
