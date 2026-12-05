# App guide: ChatGPT desktop app

How to do the seven things `SKILL.md` names, in the ChatGPT desktop app, where a session is called a thread.

The tool and parameter names below come from the app's own list of its tools, and haven't been tried in a full run. Before the first call to each tool, read its definition as your app shows it. Where the definition differs from this file, follow the definition. If a tool named here is missing, use the fallback given for it; if none is given, tell the owner which tool is missing and stop.

## Start a session

Use `mcp__codex_app__create_thread` with:
- `prompt`: the brief, with the background (the issue, the flow so far and the owner's rules) at the top of it. There is no separate background field.
- `title`: the short name, e.g. `code-<n>`.
- `target`: the form of it that gives the thread its own worktree of the work repo's clone, from `origin/<base>`. Read the tool's definition for the exact shape.

Keep the thread id it returns: every later call needs it.

**If `target` can't make a worktree,** make one first with `mcp__codex_app__create_worktree` (`allowAsync: true`, `ref: origin/<base>`, `name`, and `sourceRoot` set to the clone), check `mcp__codex_app__get_worktree_creation_status` with the operation id until it's done, and point `target` at the new worktree's folder. If that isn't possible either, start the thread in the clone and have it make its own worktree, as `SKILL.md` says.

**Working folder.** For a work repo that isn't the launch repo (the current folder), the worktree's source is that repo's local clone (`sourceRoot`, or the matching part of `target`).

**Docs paths.** When a brief gives docs paths, they are absolute and point into the docs repo, outside the session's working folder. The session reads them where they are. Don't copy the docs into the worktree, and don't start the session in the docs repo. The one exception is a docs PR (stage 5 of `SKILL.md`): its coding and review sessions start in the docs repo's local clone, each in its own worktree, like any work repo's.

Don't use `collaboration.spawn_agent` for the sessions in this flow. It starts a subagent inside this thread, which the owner can't open on their own.

## Choose a session's model

It isn't known yet whether `mcp__codex_app__create_thread` can set a thread's model. Read its definition for a model field and an effort (or reasoning) field.

- **If it has them,** set them to the role's choice when you start each thread. For the step-0 question, offer the values the definition allows, up to this thread's own model and effort. Never offer a model above this thread's.
- **If it has neither,** the app can't choose models. Say so once in step 0, as `SKILL.md` says, and don't ask the question. Every thread runs on the app's default.
- **Check what it got.** If `mcp__codex_app__read_thread` reports a thread's model, read it after the thread starts. If it doesn't, skip this check.
- **A higher model.** If the owner asks for a model above this thread's, say that the orchestrator has to be started on that model. Don't start the thread and then switch its model.

## Message a session

Use `mcp__codex_app__send_message_to_thread` with the `threadId` and the message as `prompt`.

## Wait for a session

Use `mcp__codex_app__wait_threads` with every thread that is working as its targets and a `timeoutMs` of a few minutes. That is one thread most of the time, and several when sub-issues run side by side. If it times out and they are still working, call it again. When a thread's turn has ended, read its report with `mcp__codex_app__read_thread` and act on it. Then call `wait_threads` again with the threads still working.

Don't wait this way on the owner's testing. Once the testing thread reports that its build is reachable and its checklist is showing, notify the owner, as stage 3 says. This app has no way to bring you back when a thread ends its turn, so if other threads are still working (sub-issues running side by side), keep calling `wait_threads` on them and act on their reports. End your turn only when no other thread is working, or when the owner replies.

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

Copy this part into the testing session's brief, filling in this thread's id if you know it.

> End your turn with the full results report as your last message. If you were given the orchestrator's thread id, also send it the report with `mcp__codex_app__send_message_to_thread`. Then tell the owner to go back to the orchestrator's thread and say testing is done.
>
> In the results table and the report, mark every step as Pass, Fail or Skipped. A step the owner left unanswered is Skipped. A skipped step is not a pass: never write `ALL PASSED` when a step was skipped, whatever the owner's comment says. Don't decide that a skipped step doesn't matter. Report it with the owner's comment, and the orchestrator asks the owner whether to test it or waive it.

When the owner says testing is done, read the testing thread's latest report with `mcp__codex_app__read_thread`, whether or not a message from it reached you.

## Notify the owner

The app has no tool for this. Use the owner's notify script, as the "Notifications" section of `SKILL.md` says. Don't use a mail, chat or automation tool to notify the owner unless they tell you to in this session.

## Check CI

Use `gh pr checks`.

## Naming sessions to the owner

Give the thread's title, e.g. "open the `test-<pr>` thread in the sidebar".
