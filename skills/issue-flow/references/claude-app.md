# App guide: Claude desktop app

How to do the seven things `SKILL.md` names, in the Claude desktop app.

## Load the tools

The app lists these tools without loading them. Load them together in one ToolSearch call:

`select:mcp__ccd_session__start_session,SendMessage,PushNotification,mcp__ccd_pr__get_status,mcp__ccd_session_mgmt__list_sessions,mcp__ccd_session_mgmt__get_session`

If `start_session` isn't there after that, tell the owner this needs the desktop app's session tools, and stop. The `Agent` tool, which starts sub-agents, is loaded already.

## Which kind of worker

| Role | Worker |
|---|---|
| Coding (`code-<n>`), and a docs PR's coding (`docs-<n>`) | Sub-agent |
| Review (`review-<pr>`), and a docs PR's review (`review-docs-<pr>`) | Sub-agent |
| Owner testing (`test-<pr>`) | Session |

A sub-agent's report comes back into this session, so review can start as soon as coding reports, with no reply from the owner in between. Sub-agents don't appear in the sidebar, so a run leaves only its testing sessions there.

The override in `SKILL.md` ("Session or sub-agent") can put coding or review in a session. Testing is always a session.

## Start a worker

### A sub-agent

Use the `Agent` tool with:
- `subagent_type: "general-purpose"`.
- `description`: the short name, e.g. `code-<n>`.
- `prompt`: the background (the issue, the flow so far and the owner's rules) and the brief together. A sub-agent knows only its prompt.
- `isolation: "worktree"`, so it gets its own worktree of this session's repository. The worktree may be cut from this session's checkout rather than the latest `origin/<base>`, so the brief's "fetch first" step matters.
- The role's `model` and `effort` (see "Choose a worker's model").

Keep the agent id the result gives, with the issue, repo and role. You message the sub-agent by it. The sub-agent runs in the background. When it finishes, its note gives the path and branch of its worktree (e.g. `.claude/worktrees/agent-<id>` and `worktree-agent-<id>`; its PR is on the branch it made inside that worktree). Keep that path with the agent id: it is the only worktree you may later remove for it.

**Working folder.** If the work repo isn't the launch repo (the current folder), `isolation: "worktree"` would give a worktree of the wrong repository. Leave `isolation` out and have the sub-agent make its own worktree in the work repo's clone, as `SKILL.md` says, at a path you give in its brief. Keep that path. Whether the app's command sandbox lets a sub-agent make and write a worktree in another clone hasn't been checked. If it reports that it can't, follow "When a worker is blocked" in `SKILL.md`: notify the owner, and don't do the work in this session.

### A session

Use this for the testing session, and for any role the override puts in a session.

Use `mcp__ccd_session__start_session`: initiation `user_asked`, context `fresh`, `use_worktree: true`, `wake_when_done: true`, a short `name` (e.g. `test-<pr>`), the brief as `prompt`, a `background` of the issue, the flow so far and the owner's rules, and the role's `model` and `effort` (see "Choose a worker's model"). Write a bold title line and one sentence just before the call.

**Working folder.** If the work repo isn't the launch repo (the current folder), use `start_session`'s option for the working folder. If it has none, start with `use_worktree: false` and have the session make its own worktree, as `SKILL.md` says.

**When the app won't start it.** A session can't start another session from a turn that began with another session's note (for example, a retest report from the testing session). Whether a turn that began with a sub-agent's report may start a session, or send a push notification, hasn't been checked yet. So if the next step needs a new session, such as testing after a clean review, and the app refuses to start it from this turn:
- Notify the owner to reply in this session. Any short reply works, e.g. "Reply here to start testing of PR <pr>". If `PushNotification` is refused too, write that line as your last message here.
- When they reply, start the session in that turn.
- Don't say a card was made or that the owner should click anything. No card is made.

### Docs paths

When a brief gives docs paths, they are absolute and point into the docs repo, outside the worker's working folder. The worker reads them where they are. Don't copy the docs into the worktree, and don't start the worker in the docs repo. The one exception is a docs PR (stage 5 of `SKILL.md`): its coding and review workers start in the docs repo's local clone, each in its own worktree, like any work repo's. When this session isn't in the docs repo, that means a sub-agent without `isolation` that makes its own worktree there.

## Choose a worker's model

**A sub-agent.** The `Agent` tool takes `model` as a model family from the tool's own list (for example `opus`, `sonnet` or `haiku`), not an exact id. Leave `model` out to give the sub-agent this session's own. `effort` is `low` to `max`. Pass `effort` only when the owner or the project facts set one for the role, and leave it out for "same".

- **Choices for the step-0 question.** Call `mcp__ccd_session_mgmt__get_session` with `session_id: "self"` to read this session's model and effort. For a sub-agent role, offer this session's family and the cheaper families, each with the effort levels up to this session's. If the owner names an exact id, such as `sonnet-5.5`, pass its family.
- **Check what it got.** No tool reads back a sub-agent's model or effort. Skip the check for a sub-agent, as `SKILL.md` says.

**A session.** `start_session` takes `model` and `effort`, with context `fresh` only. Leave either out to give the session the same as this one.

- **Model.** A valid id is one the app's model picker lists. This session's own model is the ceiling: the app gives a session this session's model or a cheaper family, and ignores a higher one without an error. So never offer a model above this session's.
- **Effort.** At or below this session's effort.
- **Choices for the step-0 question.** Offer this session's model and the cheaper families by the names the app's model picker shows, each with the effort levels up to this session's, and pass the id the owner picks to `start_session`. The next step catches an id the app didn't accept.
- **Check what it got.** After the session starts, call `mcp__ccd_session_mgmt__get_session` with its id and read its `model`.

**A higher model.** If the owner asks for a model above this session's, say that the orchestrator has to be started on that model. Don't start the worker and then switch its model.

Never call `mcp__ccd_session_mgmt__set_session_model` in this flow, on this session or any other, not even to look up model ids: it can change a session's model or ask the owner to approve a change.

## Message a worker

Use `SendMessage` with `to` set to the worker's id: the agent id from `Agent` for a sub-agent, the session id for a session. Never a session's name.

A message to a sub-agent that has finished resumes it, and its next report comes back the same way as its first. In one run, a coding sub-agent that had finished was resumed this way by its agent id minutes later, with its earlier context. It hasn't been checked after hours, after an app restart, or after this session's context has been summarised. If the send fails, or the sub-agent answers without knowing its earlier work, it is lost: follow "A lost worker" in `SKILL.md`.

## Wait for a worker

Don't wait or poll.

- **A sub-agent.** When it finishes, a note with its final report arrives in this session and starts a turn. The owner doesn't see that report, so tell them what matters from it. Never write or guess a sub-agent's report before its note comes.
- **A session.** `wake_when_done` brings you back with a note when the session ends a turn, quoting the start of its report. The testing session's first turn ends when its form is showing, which is your cue to notify the owner.

This covers several workers at once, as when sub-issues run side by side: each one's note comes when it finishes or ends a turn, so act on each as it arrives.

## Ask the owner

Use one `AskUserQuestion` call for all the questions in step 0.

## Test-build credential boundary

When you copy stage 3 testing instructions into a testing brief, keep `SKILL.md`'s credential boundary intact: PR test builds use isolated, test-scoped credentials only. Never copy production credentials into test setup, and if suitable test credentials are unavailable, stop setup and report what is needed from the owner.

## Show a form

Copy this part into the testing session's brief.

> Show the checklist as an inline form with the visualize `show_widget` tool, loading its `read_me` first. Each step must be self-contained inside the form: the setup note (where, which device), the numbered actions, a "Look for" line, Pass / Fail / Skip, and a comment box. Put a progress count at the top. A Submit button sends all results with `sendPrompt` as one message. Say at the top of the form that Skip means the step was not tested, and that the orchestrator will ask about each skipped step before the PR can merge.

## Reporting back

Copy this part into the testing session's brief.

> Send the full results report to the orchestrator session with `SendMessage`. Leave the same report as your last message here so the owner can read it too.
>
> In the results table and the report, mark every step as Pass, Fail or Skipped. A step the owner left unanswered is Skipped. A skipped step is not a pass: never write `ALL PASSED` when a step was skipped, whatever the owner's comment says. Don't decide that a skipped step doesn't matter. Report it with the owner's comment, and the orchestrator asks the owner whether to test it or waive it.

A sub-agent needs nothing from this part: its final message is its report.

## Notify the owner

Use `PushNotification`. The app has its own, so the owner's notify script isn't needed here.

## Check CI

`mcp__ccd_pr__get_status` (pass the coding session's id) works as well as `gh pr checks`. When coding runs in a sub-agent, there is no session id to pass: use `gh pr checks`.

## Remove a sub-agent's worktree

The app removes a sub-agent's worktree on its own only when the sub-agent changed nothing in it. A coding sub-agent's worktree has commits, so it is left behind. After the PR is merged (stage 4 step 5 of `SKILL.md`), remove each of this issue's sub-agent worktrees by the path you kept for it: `git -C <clone> worktree remove <kept path>`. Remove only a kept path. Never pick a worktree from `git worktree list` alone, and never remove the owner's checkout, this session's own worktree or any other worktree. If you have no kept path for a sub-agent, tell the owner instead. If it has uncommitted changes, don't force it: ask the owner. If the app's command sandbox blocks the removal, use the app's approval for that one command, since it changes only the repository's own worktree list.

## Naming sessions to the owner

Link sessions as `[title](#<session id>)`. A sub-agent isn't in the sidebar and has no link: name it by its role and short name, e.g. "the coding sub-agent (`code-12`)".
