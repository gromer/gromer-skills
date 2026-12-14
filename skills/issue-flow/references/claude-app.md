# App guide: Claude desktop app

How to do the seven things `SKILL.md` names, in the Claude desktop app.

## Load the tools

The app lists these tools without loading them. Load them together in one ToolSearch call:

`select:mcp__ccd_session__start_session,SendMessage,PushNotification,mcp__ccd_pr__get_status,mcp__ccd_session_mgmt__list_sessions,mcp__ccd_session_mgmt__get_session`

If `start_session` isn't there after that, tell the owner this needs the desktop app's session tools, and stop.

## Start a session

Use `mcp__ccd_session__start_session`: initiation `user_asked`, context `fresh`, `use_worktree: true`, `wake_when_done: true`, a short `name` (e.g. `code-<n>`), the brief as `prompt`, a `background` of the issue, the flow so far and the owner's rules, and the role's `model` and `effort` (see the next section). Write a bold title line and one sentence just before the call.

**Working folder.** If the work repo isn't the launch repo (the current folder), use `start_session`'s option for the working folder. If it has none, start with `use_worktree: false` and have the session make its own worktree, as `SKILL.md` says.

**Docs paths.** When a brief gives docs paths, they are absolute and point into the docs repo, outside the session's working folder. The session reads them where they are. Don't copy the docs into the worktree, and don't start the session in the docs repo. The one exception is a docs PR (stage 5 of `SKILL.md`): its coding and review sessions start in the docs repo's local clone, each in its own worktree, like any work repo's.

**When the app won't start it.** A session can't start another session from a turn that began with another session's note (for example, the note that a PR just opened). If the next step needs a new session and that's the case:
- Notify the owner to reply in this session. Any short reply works, e.g. "Reply here to start review of PR <pr>".
- When they reply, start the session in that turn.
- Don't say a card was made or that the owner should click anything. No card is made.

## Choose a session's model

`start_session` takes `model` and `effort`, with context `fresh` only. Leave either out to give the session the same as this one.

- **Model.** A valid id is one the app's model picker lists. This session's own model is the ceiling: the app gives a sub-session this session's model or a cheaper family, and ignores a higher one without an error. So never offer a model above this session's.
- **Effort.** At or below this session's effort.
- **Choices for the step-0 question.** Call `mcp__ccd_session_mgmt__get_session` with `session_id: "self"` to read this session's model and effort. Offer that model and the cheaper families by the names the app's model picker shows, each with the effort levels up to this session's, and pass the id the owner picks to `start_session`. The next step catches an id the app didn't accept.
- **Check what it got.** After the session starts, call `mcp__ccd_session_mgmt__get_session` with its id and read its `model`.
- **A higher model.** If the owner asks for a model above this session's, say that the orchestrator has to be started on that model. Don't start the sub-session and then switch its model.

Never call `mcp__ccd_session_mgmt__set_session_model` in this flow, on this session or any other, not even to look up model ids: it can change a session's model or ask the owner to approve a change.

## Message a session

Use `SendMessage` with `to` set to the session's id, never its name.

## Wait for a session

Don't wait or poll. `wake_when_done` brings you back with a note when the session ends a turn, quoting the start of its report. This covers several sessions at once, as when sub-issues run side by side: each one's note comes when it ends a turn, so act on each as it arrives. The testing session's first turn ends when its form is showing, which is your cue to notify the owner.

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

## Notify the owner

Use `PushNotification`. The app has its own, so the owner's notify script isn't needed here.

## Check CI

`mcp__ccd_pr__get_status` (pass the coding session's id) works as well as `gh pr checks`.

## Naming sessions to the owner

Link sessions as `[title](#<session id>)`.
