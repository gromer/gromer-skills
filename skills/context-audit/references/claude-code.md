# Claude Code guide

How to run `context-audit` in Claude Code. The CLI, the desktop app's Code tab and the IDE extensions read the same settings files, so this guide covers all three.

## Measure the baseline

Ask the user to start a fresh session in the repo and run `/context all`. Plain `/context` collapses the per-item breakdown in fullscreen mode. `all` expands it, listing MCP tools by tool (deferred ones are marked) and memory files by file. Pasted text or a screenshot both work.

A large "Messages" figure in a fresh session, before any prompt, usually means a SessionStart hook added content.

## Where things load from

| Item | Global | This repo | Harness and managed |
|---|---|---|---|
| Memory files | `~/.claude/CLAUDE.md`, `~/.claude/rules/` | `CLAUDE.md` or `.claude/CLAUDE.md` and `CLAUDE.local.md`, in the repo and each parent folder; `.claude/rules/`; their `@path` imports; auto memory | The managed policy `CLAUDE.md` (on macOS, `/Library/Application Support/ClaudeCode/CLAUDE.md`) |
| MCP servers | User scope (in `~/.claude.json`), plugin servers, claude.ai connectors | `.mcp.json` (project scope); local scope (in `~/.claude.json`, under this project) | Managed MCP config |
| Settings | `~/.claude/settings.json` | `.claude/settings.json`, `.claude/settings.local.json` | Managed settings |
| Skills | `~/.claude/skills/`, plugin skills, skills enabled on claude.ai (desktop app sessions load them) | `.claude/skills/`, `.claude/commands/` | |
| Agents | `~/.claude/agents/`, plugin agents | `.claude/agents/` | |
| Hooks | User settings, enabled plugins | Project settings | Managed settings |

Settings precedence, highest first: managed, the command line, `.claude/settings.local.json`, `.claude/settings.json`, `~/.claude/settings.json`.

### Memory files

- `CLAUDE.md` files in the repo and its parent folders load at startup. One in a subfolder loads only when Claude reads or edits a file there, so it isn't part of the baseline.
- Files in `.claude/rules/` (searched recursively) load at startup unless their frontmatter has `paths:`. Those load only when Claude touches a matching file. `~/.claude/rules/` loads before the project's rules.
- `@path` imports resolve relative to the importing file, up to four hops deep.
- `AGENTS.md`: Claude Code reads it by itself only when the repo has no `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md`. Otherwise it loads only through an `@AGENTS.md` import, or when the "Project instructions" setting is `claude-md-and-agents-md`. Both together load it twice. So does a SessionStart hook that prints `AGENTS.md` once Claude also reads it natively.
- Auto memory: `MEMORY.md` in the project's folder under `~/.claude/projects/`. The folder is named after the repo's path, with `/` replaced by `-`, and worktrees share the main checkout's folder. The first 200 lines or 25 KB load at startup; topic files beside it load on demand. It belongs to this repo.

### MCP servers

- `claude mcp list` prints one line per server: `name: command-or-URL - status`. Statuses include `✔ Connected`, `! Needs authentication`, `✘ Failed to connect`, `Not configured`, `⏸ Pending approval`, `⊘ Disabled for this project` and blocked by managed policy. It checks each server's health, which starts local servers the way a session start does.
- Plugin servers are named `plugin:<plugin>:<server>`, and claude.ai connectors `claude.ai <name>`. For any other server, `claude mcp get <name>` shows its scope.
- These can hold credentials, so don't print them whole: `~/.claude.json` and `.mcp.json` (server URLs, `headers` and `env`), and the `env` block of every settings file. If you need one value, read that key alone with `jq`, and redact it.
- `claude mcp list` and `claude mcp get` print each server's command or URL, which can carry a token in a query string or an argument such as `--api-key`. Redact their output before you quote it.
- Tool search is on by default: MCP tool schemas are deferred, and only tool names and server instructions load at startup. If `/context` shows many MCP tools loaded upfront, look for `ENABLE_TOOL_SEARCH` set to `auto`, `auto:<N>` or `false`, in a settings file's `env` or in the shell.
- Server instructions load in full whether or not the tools are deferred.

### Skills, plugins, agents and hooks

- Each skill's `description` (with `when_to_use`, if set) sits in the skill listing on every call, cut at 1,536 characters. The rest of the skill loads only when it runs. Commands in `.claude/commands/` are listed the same way.
- `enabledPlugins` in the settings files records which plugins are on. A plugin can bring skills, agents, hooks and MCP servers, so one unused plugin can cost in several rows of `/context`.
- SessionStart hooks: their plain output (on exit 0) and any `additionalContext` are added before the first prompt, up to 10,000 characters each. Check the hooks in every settings file and in enabled plugins.

## Turning things off

| To | Do |
|---|---|
| Turn an MCP server off for this repo only (a user, plugin or claude.ai connector server) | `/mcp`, pick the server, disable it. Claude Code remembers this for the project. |
| Remove a user or local server everywhere | `claude mcp remove <name> --scope user` (or `--scope local`) |
| Remove a project server | Delete its entry from `.mcp.json`. This affects everyone who works on the repo. |
| Remove a claude.ai connector everywhere | In claude.ai, Settings > Connectors. This removes it from chat too. |
| Turn a plugin off for this repo only | `"enabledPlugins": { "<plugin>@<marketplace>": false }` in `.claude/settings.local.json` (just the user) or `.claude/settings.json` (everyone on the repo) |
| Turn a plugin off everywhere | `/plugin`, the **Installed** tab: disable or uninstall it |
| Hide a skill that isn't from a plugin | `skillOverrides` in the repo's settings, set to `off`, or `name-only` to keep it listed by name alone |
| Trim a memory file | Edit it, moving material to docs as step 4 of the skill says |
| Stop a SessionStart hook | Remove it from the settings file or turn off the plugin that defines it |

After any change, run `/context all` again in a fresh session to confirm the saving.

## Pitfalls

- Run in a sandbox that blocks the network, `claude mcp list` reports every remote server as `Failed to connect` (for example with `ERR_PROXY_TUNNEL`), and it can leave out claude.ai connectors. Don't call those servers broken. Ask the user to run `claude mcp list` in their own terminal and paste the output, or to open `/mcp` in a fresh session.
- `Needs authentication` on a server the user never set up is a real cut. On one they use in other repos, it only needs signing in, and the cut, if any, is for this repo only.
- `claude mcp list` shows no sizes. Sizes come from `/context`.
