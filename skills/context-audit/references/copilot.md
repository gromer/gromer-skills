# GitHub Copilot guide

How to run `context-audit` in GitHub Copilot. It covers the Copilot CLI and agent mode in VS Code. VS Code sessions run on a harness you pick. The Copilot harness shares its runtime with the CLI and reads the same `~/.copilot` and repo files, so most of this guide holds for both. Where VS Code differs, it says so. If the session runs on the deprecated Local harness (removed in February 2027), the VS Code-only rows below matter more. If it runs on the Claude harness, it reads Claude Code's files, so the Claude Code guide fits better.

`COPILOT_HOME`, when set, replaces `~/.copilot` everywhere below.

## Measure the baseline

**Copilot CLI.** Ask the user to start a fresh session in the repo (`/new`, or a new `copilot` run) and run two commands, pasting both outputs:

- `/context`: the model, tokens used out of its window, then tokens and % for System Prompt, System Tools, MCP Tools, Custom Instructions (shown only when there are some), Messages, Free Space and Buffer. It has no row for skills or agents. Their listing is inside the other rows.
- `/env`: what loaded, by name: instructions, MCP servers, skills, agents, hooks, plugins, LSPs and extensions. It has no sizes, but it's the best check that you've found every item.

**VS Code.** Ask the user to open a new chat session in the repo, on the harness they normally use, then:

- Hover the context-window control in the chat input. It shows token counts and a breakdown by category. Ask for a screenshot.
- Run **Chat: Open Customizations** with that session selected (it shows only the selected session's harness). It lists the instructions, skills, agents, hooks, MCP servers and tools that were discovered.
- For proof of what actually loaded, **Developer: Open Agent Debug Logs** lists each customization as loaded, skipped or rejected. On the Copilot harness this needs the `chat.agentHost.agentDebugLog.enabled` setting turned on first.

A large Messages figure in a fresh session, before any prompt, usually means a `sessionStart` hook added content.

## Where things load from

| Item | Global | This repo | Harness and managed |
|---|---|---|---|
| Instructions | `~/.copilot/copilot-instructions.md`, `~/.copilot/instructions/**/*.instructions.md`, folders in `COPILOT_CUSTOM_INSTRUCTIONS_DIRS` | `.github/copilot-instructions.md`, `AGENTS.md`, `CLAUDE.md` or `.claude/CLAUDE.md`, `GEMINI.md`; `.github/instructions/**/*.instructions.md` and `.claude/rules/**/*.md` (on demand, see below) | Organization custom instructions apply on github.com, not in the CLI or VS Code |
| MCP servers | `~/.copilot/mcp-config.json`, plugin servers, the built-in GitHub MCP server | `.mcp.json` and `.github/mcp.json`, from the current folder up to the repo root, in trusted folders only | Managed settings: `allowedMcpServers`, `deniedMcpServers`, `allowManagedMcpServersOnly`; the organization's MCP policy |
| Settings | `~/.copilot/settings.json` | `.github/copilot/settings.json` (shared), `.github/copilot/settings.local.json` (just the user); some keys from `.claude/settings.json` and `.claude/settings.local.json` | Managed settings (see below) |
| Skills | `~/.copilot/skills`, `~/.agents/skills`, plugin skills, folders in `COPILOT_SKILLS_DIRS` | `.github/skills`, `.agents/skills`, `.claude/skills` | Built-in skills; organization and enterprise skills, fetched when used |
| Agents | `~/.copilot/agents`, plugin agents | `.github/agents`, `.claude/agents` | Organization and enterprise agents |
| Hooks | `~/.copilot/hooks/*.json`, `hooks` in `~/.copilot/settings.json`, plugin hooks | `.github/hooks/*.json`, `hooks` in the repo's settings files (trusted folders only) | Policy hooks; `allowManagedHooksOnly` |
| Plugins | `enabledPlugins` in `~/.copilot/settings.json` | `enabledPlugins` in the repo's settings files | Plugins pinned on in managed settings; `strictKnownMarketplaces`, `strictPluginOnlyCustomization` |

Managed settings live in `/Library/Application Support/GitHubCopilot/managed-settings.json` or the `com.github.copilot` profile on macOS, `/etc/github-copilot/managed-settings.json` on Linux, and `%ProgramFiles%\GitHubCopilot\managed-settings.json` or the registry on Windows. Settings sent from the server also apply. Policy hooks live in a `policy.d` folder (on Linux, `/etc/github-copilot/policy.d`). Content exclusion is set by the organization on github.com.

Settings precedence, highest first: command-line flags, environment variables, `.github/copilot/settings.local.json`, `.github/copilot/settings.json`, `~/.copilot/settings.json`, then managed settings, then built-in defaults. The docs disagree on whether the user can override a managed key: one passage says most keys are a baseline the user can override, another that most managed keys lock the whole key and a local edit is silently replaced on the next load. So treat any key in managed settings as one the user can't cut, unless a test shows the user's own value wins. `enabledPlugins` and `extraKnownMarketplaces` lock per entry: only the entries the admin set are fixed. The docs name these as enforced: the MCP allow and deny lists (`allowedMcpServers`, `deniedMcpServers`, with `allowManagedMcpServersOnly`), plugins pinned on or blocked in `enabledPlugins`, `strictPluginOnlyCustomization`, `allowManagedHooksOnly`, `sandbox` values (a floor the user can't relax) and `permissions.disableBypassPermissionsMode`. For `disabledMcpServers` and `disabledSkills`, a repo can only add names, never remove the user's.

### Instructions

- Instruction files load from the repo root, the current folder and every folder between them. Files in folders on the path of a file the agent works on also load, at that point, so they aren't part of the baseline unless they sit on the path to the current folder.
- `.github/instructions/` is read in those places but not in intermediate folders. Its files, and those in `.claude/rules/`, load only when their `applyTo` (or `paths`) pattern matches a file the agent touches. List them apart.
- All the files are merged, with exact duplicates removed. There's no precedence between them, so the same rule in two files costs twice unless the text is identical.
- `@path` imports expand in `.github/copilot-instructions.md`, `AGENTS.md` and `CLAUDE.md`, not in `GEMINI.md` or `*.instructions.md`. Only imports inside the repo load: absolute and `~/` paths are skipped.
- In the CLI, `/instructions` shows each file and whether it's on.

### MCP servers

- Load order, first wins on a name clash: `--additional-mcp-config`, plugins, the repo's `.mcp.json` and `.github/mcp.json`, then `~/.copilot/mcp-config.json`.
- The built-in GitHub MCP server (`github-mcp-server`) is on by default whenever the user is signed in and the organization's policy allows MCP. It's harness, not global, unless the user added it again themselves.
- `/env` in the CLI lists the servers that loaded. One configured but missing from it may be disabled, untrusted or blocked by policy.
- In VS Code on the Copilot harness, servers from `.vscode/mcp.json` and the user profile `mcp.json` aren't read directly. VS Code forwards the eligible ones into the session, so they count too. Servers that use `${input:...}` or `${command:...}` aren't forwarded. **Chat: Open Customizations > MCP Servers** shows the result.
- Tool search defers MCP tool schemas when the model supports it. The point where it starts depends on the model and isn't documented as a fixed number. If `/context` shows a large MCP Tools figure, look for `toolSearch: false` in a settings file, or `deferTools: "never"` on a server.
- Server instructions load upfront only for servers on an allowlist. The others are fetched on demand. `--allow-all-mcp-server-instructions` loads all of them, so check how the user starts the CLI (an alias or script).
- Each server in `mcp-config.json` has a `tools` list. `["*"]` loads every tool the server has.
- These can hold credentials, so don't print them whole: `~/.copilot/mcp-config.json`, `.mcp.json`, `.github/mcp.json`, `.vscode/mcp.json` and the VS Code profile `mcp.json` (server URLs, `headers` and `env`), and every settings file. `~/.copilot/config.json` holds the CLI's own state, including trusted folders: read only `trustedFolders` from it, with `jq`. If you need one other value, read that key alone and redact it.

### Skills, agents, plugins and hooks

- Copilot picks skills by their `description`, and loads the rest of a skill when one is used. Treat each enabled skill's description as part of the baseline. `/skills` in the CLI lists them.
- Agents are picked by their description too. Treat each enabled agent's description as part of the baseline. `/env` lists them.
- A plugin can bring skills, agents, hooks and MCP servers, so one unused plugin can cost in several rows. `/plugin` in the CLI lists them.
- `sessionStart` hooks can return `additionalContext`, which is added before the first prompt. Several hooks' contexts are joined. Check every hooks location in the table, and enabled plugins.

## Turning things off

| To | Do |
|---|---|
| Turn an MCP server off for this repo only | Add its name to `disabledMcpServers` in `.github/copilot/settings.local.json` (just the user) or `.github/copilot/settings.json` (everyone on the repo). In VS Code, **Chat: Open Customizations > MCP Servers**, then disable it for the workspace where the harness offers that scope. |
| Turn an MCP server off everywhere | `/mcp disable <name>` in the CLI, or add it to `disabledMcpServers` in `~/.copilot/settings.json` |
| Remove a user server | Delete its entry from `~/.copilot/mcp-config.json` |
| Remove a project server | Delete its entry from `.mcp.json` or `.github/mcp.json`. This affects everyone who works on the repo. |
| Load fewer of a server's tools | List only the needed tools in the server's `tools` field instead of `["*"]` |
| Turn the built-in GitHub MCP server off | Start the CLI with `--disable-builtin-mcps`. Only if the repo's work doesn't need GitHub, which is rare. |
| Turn a plugin off for this repo only | `"enabledPlugins": { "<plugin>": false }` in `.github/copilot/settings.local.json` (just the user) or `.github/copilot/settings.json` (everyone). A plugin pinned on in managed settings stays on. |
| Turn a plugin off everywhere | `/plugin` in the CLI, or `false` for it in `enabledPlugins` in `~/.copilot/settings.json` |
| Hide a skill | `/skills` in the CLI, or add it to `disabledSkills`: in `~/.copilot/settings.json` for everywhere, or the repo's settings files for this repo |
| Turn an agent off | `/subagents` in the CLI, or `subagents.disabledSubagents` in a settings file |
| Turn off tool groups in VS Code | **Chat: Open Customizations > Tools** on the Copilot harness; **Configure Tools** in the chat input on the Local harness |
| Skip one instruction file | `/instructions` in the CLI, which toggles files one by one |
| Trim an instruction file | Edit it, moving material to docs as step 4 of the skill says |
| Stop a `sessionStart` hook | Remove it from its hooks file or settings file, or turn off the plugin that defines it. `disableAllHooks` turns off every hook except policy hooks. |

After any change, measure again in a fresh session to confirm the saving.

### What to raise with an admin

Items the admin enforces (see the precedence note above: the MCP allow and deny lists, pinned plugins, policy hooks, organization skills and agents) can't be cut by the user, and at work they're often the largest group. Treat every other key in managed settings the same way: list it to raise with an admin, and say to confirm first whether the user's own value wins, never as a global action. Report all of them in the "Harness and managed" group, and in the report say what the user could ask whoever manages Copilot for, only where it costs a lot:

- a server pinned on, or allowed for everyone, that this kind of repo never uses: ask whether it can be allowed per team instead.
- a plugin pinned on in managed settings: ask what it brings and whether it can be optional.
- policy hooks that add `sessionStart` context: ask how large that context is meant to be.
- organization skills and agents: ask whether unused ones can be retired, since their descriptions are in every session.

Name the item and its measured size. Don't name the organization, its servers or its policies anywhere public.

## Pitfalls

- A folder the user hasn't trusted skips the repo's `.mcp.json`, `.github/mcp.json`, repo hooks and some repo settings. A repo server missing from `/mcp` may only need the folder trusted. In VS Code, a workspace in Restricted mode doesn't run agents at all.
- Instruction edits don't apply to a running session. Measure again after `/new` or `--continue`, not in the same session.
- Organization custom instructions set on github.com don't load in the CLI or VS Code, so don't count them.
- Whether VS Code's Copilot harness reads `CLAUDE.md` and `GEMINI.md` isn't documented. The CLI reads both. In VS Code, confirm it with **Chat: Open Customizations** or the Agent Debug Logs before counting either file in a VS Code baseline.
- `/env` and **Chat: Open Customizations** show no sizes. Sizes come from `/context` or the context-window control.
- In VS Code, `chat.mcp.autostart` set to `never` doesn't stop the Copilot harness from starting its servers. Disabling them does.
- Settings such as `chat.useAgentsMdFile` and `chat.useClaudeMdFile` apply only to the Local harness. Changing them doesn't affect a Copilot harness session.
