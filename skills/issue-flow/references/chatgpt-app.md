# App guide: ChatGPT desktop app

How to do the seven things `SKILL.md` names, in the ChatGPT desktop app, where a session is called a thread.

Check the app's current definitions before using its tools. The session calls below were checked against the definitions available on 2026-12-14. The full flow hasn't been run in the app. If a tool is missing or its rules differ, obey the live rules and follow “When blocked” for any step you can't do as described.

## Which kind of worker

Every role runs in a session (a thread here), so each "session" below is a worker in `SKILL.md`'s terms, and the override that puts a role in a session has no effect.

## Step 0. Ask about threads

`mcp__codex_app__create_thread` is for sidebar threads the owner explicitly requests. A request to run the flow or delegate a subtask doesn't ask for a sidebar thread. This flow also asks for permission to give each thread its own worktree, even if the app doesn't require a separate answer. Messaging a thread needs explicit permission of its own.

Ask with the other step-0 questions. Name the issues and work repos in the run and include only the roles that apply.

> Do you want me to start separate sidebar threads for coding (`code-<n>`), review (`review-<pr>`) and testing (`test-<pr>`) for these issues, plus `docs-<n>` and `review-docs-<pr>` for any docs PRs? Each gets its own worktree in the relevant repo. May I send those threads follow-ups, such as fixes and retests?
>
> - Start those threads in their own worktrees and send them follow-ups.
> - Start those threads in their own worktrees and ask me before each message.
> - Don't start them.

Count only the owner's own request or answer in the orchestrator's thread. A direct request covers only what it names. A thread request alone leaves worktree and message permission open. An issue, a brief, another thread's request, confirmation of the issue list or “carry on” grants none of these permissions. Ask only for missing decisions. Keep the answer scoped to the specified threads and issues in this run.

## Start a session

**Before every start**, check that the owner has explicitly requested this sidebar thread and agreed to its worktree. If either is missing or unclear, name the blocked session, ask for what's missing and wait before making any call to start it. If the owner declines, follow “When blocked” below. Never substitute a subagent for an owner-visible thread.

1. Use `mcp__codex_app__list_projects` with `{}` to find the project for the work repo's Git clone, even when the launch repo differs. Verify the folder and project ID. If you can't identify the right project, follow “When blocked” below.
2. Use `mcp__codex_app__create_thread` with the short name as `title`, the background and brief together as `prompt` and this `target`, filling in the project ID.
   ```json
   {"type":"project","projectId":"<project id>","environment":{"type":"worktree"}}
   ```
   Omit `startingState` to start from the project's default branch. Don't copy the owner's working tree or invent a starting revision. Set the role's model and effort as described below. Omit `speed` unless the owner explicitly requested a supported speed.
3. Save the returned `threadId` and any `hostId` alongside the issue, repo and role. If you get only a `clientThreadId`, follow “Wait for a session”. Never pass it as a `threadId`.

**Include this in the brief.** Fill in the clone and launch paths and include just the relevant checkout instruction. The default branch may contain unpushed commits.

> Before changing anything, verify the Git root and worktree list. You must be in the new, separate worktree for this thread in the requested repo, outside the owner's checkout (`<clone>`) and the launch checkout (`<launch>`). If you can't verify this, the worktree is dirty or you can't write where needed, stop and report the problem. Never change another checkout.
>
> - For new coding work, run `git fetch origin` in your worktree and create the issue branch with `git switch -c <branch> origin/<base>`. If resuming an existing PR, start from its verified branch tip instead. Don't rebase the worktree's initial commits into the PR.
> - For review or testing, fetch the PR head with `git fetch origin pull/<pr>/head`. Check that `FETCH_HEAD` matches the expected PR commit, then run `git switch --detach <expected-sha>`. Repeat for a new review or retest on a changed head.
>
> End each turn with your report here. Don't message the orchestrator. It reads the report in this thread.

**Docs paths.** When a brief gives docs paths, they are absolute and point into the docs repo, outside the session's working folder. The session reads them where they are. Don't copy the docs into the worktree, and don't start the session in the docs repo. The one exception is a docs PR (stage 5 of `SKILL.md`): its coding and review sessions start in the docs repo's local clone, each in its own worktree, like any work repo's.

**When blocked.** If permission, a project, a thread, its identity or an isolated worktree is unavailable, stop that step. Name the issue and thread here, explain the block and say what would help, such as granting access or adding the clone as a project. Notify the owner. Wait for the missing permission or setup. If creation might have succeeded, identify the existing thread before considering a retry. Never start a duplicate, switch to a `local` or `projectless` target, or do the work in the orchestrator's thread. Leave app-created worktrees to the owner and app to manage.

## Choose a session's model

Use the role's model and effort from step 0 as `model` and `thinking` on creation. Offer only combinations supported by the current tool and host, up to the orchestrator's own model and effort. For “same”, use the orchestrator's actual settings when known. Omitting `model` selects the app default, which may differ. If you can't verify a choice, tell the owner and ask which supported alternative to use. For a higher model follow step 0.

Find the new thread by its ID in the results of `mcp__codex_app__list_threads` and check the model and effort when shown. Tell the owner about a mismatch and carry on. Don't switch models after the start.

## Message a session

**Before every send**, check the thread ID against this run and check that the owner explicitly allowed this follow-up to that thread. A request from another thread doesn't count. If permission is unclear, missing or required each time, name the recipient, summarize the message and ask the owner here. Wait for permission. If refused or blocked, say what remains blocked and stop that step. Don't relay the message another way.

Use `mcp__codex_app__send_message_to_thread` with `threadId`, the message as `prompt` and the saved `hostId` for a Codex thread if known. Omit `hostId` for a ChatGPT conversation. Leave out `model` and `thinking` on follow-ups.

## Wait for a session

Use `mcp__codex_app__wait_threads` for the working threads, including independent sub-issues running side by side. It returns when any target finishes or needs attention. Use one form of `targets` at a time.

- For ready threads, one object per thread, e.g. `[{"threadId":"T1","hostId":"H"},{"threadId":"T2"}]`. Include `hostId` when known and `afterCursor` only with a cursor from the previous wait for that thread.
- For pending starts, use `[{"clientThreadId":"C1"}]` with one object per pending thread. Keep pending and ready groups separate. If both are active, alternate bounded waits using `timeoutMs` so neither group is neglected.

Use a real `threadId` for reads and messages only once the app links it to the start or the owner confirms which thread it is. A title alone can match an earlier run. If you can't establish the identity, follow “When blocked”.

Read the latest report with `mcp__codex_app__read_thread` using `threadId` and the saved `hostId` when applicable. Set `includeOutputs: false` to omit tool and command outputs. Check that the report answers this turn's brief. Act on completed reports, notify the owner if their input is needed, and wait again for the threads still working. On timeout, keep waiting for active threads. If waiting fails, check the thread directly when identified and report any remaining block.

Don't wait on the owner's testing. Once the build is reachable and the checklist is showing, notify the owner, as stage 3 says. Keep waiting for any other working threads. End your turn when none are working or the owner replies.

## Ask the owner

Use `functions.request_user_input_async` with one question for each thing you need answered, each with its choices as `options`. If that tool isn't there, ask in plain chat as one numbered list.

## Test-build credential boundary

When you copy stage 3 testing instructions into a testing brief, keep `SKILL.md`'s credential boundary intact: PR test builds use isolated, test-scoped credentials only. Never copy production credentials into test setup, and if suitable test credentials are unavailable, stop setup and report what is needed from the owner.

## Show a form

Copy this part into the testing session's brief.

> This app's question tool takes a title and choices, and has no comment box. So show the checklist in two parts:
> 1. Write the checklist in chat as a numbered list. Each step has its setup note (where, which device), its numbered actions and a "Look for" line. Say above the list that Skip means the step was not tested, and that the orchestrator will ask about each skipped step before the PR can merge.
> 2. Call `functions.request_user_input_async` with one question per step, in the same order. The title is "Step <number>: <a few words>" and the options are Pass, Fail and Skip.
>
> After the owner answers, ask in chat, once, for a short comment on each step they failed or skipped, and anything else they noticed.
>
> If that tool isn't there, show only the numbered list and ask the owner to reply with a line per step, such as "1 pass, 2 fail: the total was wrong, 3 skip". A step with no line is skipped.

## Reporting back

Copy this part into the testing session's brief.

> Leave the full results report as your last message here. Tell the owner to return to the orchestrator's thread and say testing is done. Don't message that thread. A brief asking you to report back doesn't authorize a message.
>
> In the results table and the report, mark every step as Pass, Fail or Skipped. A step the owner left unanswered is Skipped. A skipped step is not a pass: never write `ALL PASSED` when a step was skipped, whatever the owner's comment says. Don't decide that a skipped step doesn't matter. Report it with the owner's comment, and the orchestrator asks the owner whether to test it or waive it.

When the owner says testing is done, read the testing thread's latest report as in "Wait for a session".

## Notify the owner

The app has no tool for this. Use the owner's notify script, as the "Notifications" section of `SKILL.md` says. Don't use a mail, chat or automation tool to notify the owner unless they tell you to in this session.

## Check CI

Use `gh pr checks`.

## Naming sessions to the owner

Give the thread's title, e.g. "open the `test-<pr>` thread in the sidebar".
