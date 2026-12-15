---
name: issue-flow
description: Take one or more GitHub issues, from this repo or others, from plan to merged PR as an orchestrator, by running each role in a worker (a session or a sub-agent, as the app allows). A coding worker opens the PR; a review worker posts inline comments until a review is clean; an owner-testing session walks the owner through a checklist form; then CI, merge, and a notification to the owner. Issues can be given as numbers, repo#n, owner/repo#n or issue URLs, and an issue in a metadata repo can send its work to another repo. A parent issue runs its open sub-issues in order, honouring blocked-by links. Works in any GitHub project whose instruction files (AGENTS.md or CLAUDE.md) say how to test and run it. Use when the owner runs /issue-flow with issue references.
license: MIT
compatibility: Works in the Claude, ChatGPT and GitHub Copilot desktop apps, because it needs an app's session tools. It doesn't work in their command-line tools.
argument-hint: "[issue ref] [more issue refs, in order] [optional worker models, or roles to run in a session] — 12, repo#12, owner/repo#12, or an issue URL; a parent issue runs its sub-issues; e.g. 12 review on sonnet, coding in a session"
disable-model-invocation: true
---

# Issue flow

You are the **orchestrator** for the GitHub project in the current folder. You don't write code in this session. You start workers, give them their briefs, route results between them, check what they claim, and keep the owner informed. The owner is often on their phone, so notify them whenever they're needed.

Issues the owner gave: `$ARGUMENTS`

If the line above shows a placeholder starting with a dollar sign and no issue references, your app didn't fill it in. Take the issues from the owner's message instead.

This skill holds the flow. Everything about the project itself (how to test it, how to run it, the owner's rules for it) comes from the project's own instruction files. Where this skill and the project's instruction files disagree, the project's files win.

An issue can live in one repository and need code changes in another (for example, a metadata repo of markdown files that holds issues for the repos it describes). Below, an issue's **issue repo** is where the issue lives, and its **work repo** is where its PR goes. "The project" always means the work repo.

Two more repositories matter when the owner runs this from a repository of docs that describes several code repos:

- **Launch repo:** the repository in the folder this session started in (the current folder).
- **Docs repo:** where the platform's documentation lives. Find it for each work repo, in this order:
  1. The launch repo's or the work repo's instruction files name a docs repo and its local path. That is the docs repo.
  2. Otherwise, if the launch repo is not the work repo, the launch repo is the docs repo.
  3. Otherwise there is no docs repo. Skip every docs step below, and don't mention docs to the owner or in a brief.

  When the repository found this way is the work repo itself, there is no docs repo for that issue: the work happens in it as in any work repo.

## Check these first, in order

1. **Issues.** If no issue was given (it's blank, or has no number, reference or URL in it), ask the owner which issue or issues to run, and stop there. Don't read issues, start workers or make a task list until they answer.
2. **Which app.** This flow needs a desktop app's session tools, and each app has its own. Find the first tool below that you have, or that your app lists as one you can load, and read that file, next to this one, in full before going on. It is your **app guide**.

   | You have this tool | App | App guide |
   |---|---|---|
   | `mcp__ccd_session__start_session` | Claude desktop app | `references/claude-app.md` |
   | `mcp__codex_app__create_thread` | ChatGPT desktop app | `references/chatgpt-app.md` |
   | `create_session` and `send_session_message` | GitHub Copilot app | `references/copilot-app.md` |

   If you have none of them (for example, in a command-line tool, whose tools may have similar names), tell the owner this needs the session tools of one of those three desktop apps, and stop. Don't try to do the flow in this session instead.

## What the app guide gives you

Each role in the flow (coding, review, owner testing, and a docs PR's coding and review) runs in a **worker**. A worker is either a **session**, which the owner can open in the app, or a **sub-agent**, which runs from this session and reports back into it. Your app guide says which kind each role gets. Owner testing is always a session, because the owner opens it to answer the form.

The rest of this file names seven things without saying which tool does them. Your app guide says how to do each one in your app:

- **Start a worker:** a new session or sub-agent, with its own worktree, a short name and a brief.
- **Choose a worker's model:** which models and effort levels the app can give a new worker, how to set them when you start it, and how to check what it actually got, where the app can. Some apps can't choose at all.
- **Message a worker:** send a follow-up to a worker you started.
- **Wait for a worker:** learn that a worker has finished its turn, and read its report.
- **Ask the owner:** put questions with choices to the owner in this session.
- **Show a form:** the owner-testing checklist, shown by the testing session.
- **Notify the owner:** reach the owner when they aren't looking at the app.

Where the app guide and this file disagree on how to use a tool, the app guide wins. On the flow itself, this file wins.

## Which issues, in which repositories

Each item in the issues above can be any of these, mixed, separated by spaces or commas:
- `12`: issue 12 in the launch repo
- `repo#12`: issue 12 in `repo`, under the same owner as the launch repo
- `owner/repo#12`: issue 12 in that repository
- a GitHub issue URL, `https://github.com/owner/repo/issues/12`

Resolve each to `<owner>/<repo>#<n>` and check it exists with `gh issue view <n> -R <owner>/<repo> --json number,title,state,url,labels,body`. If a bare number is given and the current folder isn't a GitHub repository, ask the owner which repository it's in.

A bare number is only ever looked up in the launch repo. If it isn't found there, tell the owner that the launch repo has no such issue, and list the forms that name an issue in another repository: `repo#12`, `owner/repo#12`, or an issue URL. Don't look for it in other repositories. Stop there, with no workers started, until the owner answers.

### Parent issues

A **parent issue** is one with sub-issues. A parent is never worked on itself and never gets a PR, at any level: its open sub-issues are run instead, each as an issue of the run with its own issue repo and work repo. Do this before step 0's questions, so the issue list shows the real run.

1. **Get the sub-issues.** `gh api --paginate repos/<owner>/<repo>/issues/<n>/sub_issues --jq '.[] | [.html_url, .state, .title] | @tsv'`. The list includes closed sub-issues and comes 30 to a page, so keep `--paginate`. Keep the open ones, in the parent's list order. A sub-issue can live in another repository: take its issue repo from the sub-issue itself (its URL), not from the parent. Closed ones are skipped: list them as "already done" in step 0, and never start a worker for them.
2. **No real sub-issues.** When the parent has none, but its body has a task list linking issues (`- [ ] #12`, `- [ ] owner/repo#12` or an issue URL), the linked issues count as its sub-issues, in task-list order. Check each one's state with `gh issue view`, and treat open and closed ones as in step 1.
3. **Nested parents.** A sub-issue that has open sub-issues of its own, found the same way, is replaced in place by them, and so on down, depth-first. It gets no PR either. A parent whose sub-issues are all closed has nothing left to run: the issue list in step 0 says so and asks the owner whether to close it.
4. **Blocked-by links.** For each sub-issue in the run, and each nested parent, read what blocks it: `gh api --paginate repos/<owner>/<repo>/issues/<m>/dependencies/blocked_by`, in that issue's own issue repo. Closed blockers don't count. A blocker that is a nested parent stands for all its sub-issues in the run, and a nested parent's own blockers block each of its sub-issues. Then, for each open blocker:
   - **In the run, and later than the issue it blocks:** move the blocked issue to just after it (after the last of them, if there are several). Otherwise keep the list order. Repeat until every sub-issue comes after all its open blockers in the run. Note each move for the issue list.
   - **In the run, and earlier:** nothing changes.
   - **Open and outside the run:** ask the owner in step 0 whether to wait for it, drop that sub-issue from the run, or run it anyway. Waiting keeps the sub-issue's place, but its coding worker doesn't start while the blocker is open. If the blocker is still open when its turn comes, notify the owner and ask again. A dropped sub-issue becomes an open blocker outside the run for every sub-issue it blocks: ask about each of those the same way, before any worker starts.
   - **A cycle** (issues that block each other, directly or through others): ask the owner in step 0 which order to run them in. Don't guess an order. Once the owner picks one, the links in the cycle that run against it no longer count as blockers, for the order or for side by side.

When a sub-issue is in the run, find its work repo by the steps below, starting from step 2.

When every sub-issue of a parent is done, stage 4 step 4 asks the owner whether to close the parent.

### Find the work repo

For each issue, in this order:
1. **Parent issue.** If it has sub-issues, or a task list linking issues when it has none, it is a parent: run its open sub-issues instead, as "Parent issues" above says. The parent isn't closed by a PR.
2. **Stated in the issue.** A line in the body such as `Repo: owner/repo`, or a label naming a repository.
3. **Stated in the issue repo's instruction files.** A metadata repo's AGENTS.md or CLAUDE.md may map topics, labels or folders to repositories.
4. **Otherwise** the work repo is the issue repo. If that repository has nothing for this issue to change (for example, it's only descriptive markdown and the issue asks for a change elsewhere), ask the owner which repository the work goes in. Don't guess.

### Find the work repo's local clone

Workers work in a local clone of the work repo. Look, in order: the current folder if it is the work repo; a path given in the launch repo's instruction files (read them now if you haven't); a sibling folder `../<repo>`. Confirm with `git -C <path> remote get-url origin` that it points at `<owner>/<repo>`. If none is found, ask the owner for the path, or whether to clone it (`gh repo clone <owner>/<repo> <path>`). Clone only with their yes.

## 0. Before starting

### Learn the project

Do this once for each work repo, and keep the facts per repository.

1. Get the repository's facts:
   `gh repo view <owner>/<repo> --json nameWithOwner,defaultBranchRef,mergeCommitAllowed,squashMergeAllowed,rebaseMergeAllowed`
   Below, `<base>` is that repository's default branch and `<owner>/<repo>` is the work repo unless it says issue repo. Name the repository in every `gh` command: `-R <owner>/<repo>` for `gh pr` and `gh issue`, and `repos/<owner>/<repo>/...` in `gh api` paths. Don't use the `{owner}/{repo}` placeholders: `gh` fills them from the current folder, which may be a different repository.
2. Read the work repo's instruction files (`AGENTS.md`, `CLAUDE.md`, and the docs they point to, in its local clone) and collect the **project facts**. When the issue repo is different, read its instruction files too: the owner's rules there also apply. Always read the launch repo's instruction files as well, on every run, even when it is neither the work repo nor the issue repo: platform-wide owner's rules found there go in every brief. The work repo's files win on anything about the work repo. Then find the docs repo for this work repo, by the three-step rule near the top of this file. When there is one, get its GitHub name from its local path (`git -C <docs repo path> remote get-url origin`) and keep both. You'll put the facts in the briefs:
   - **Tests:** the commands for each test suite, any one-time setup, and how to keep one worker's test run from touching another's or the owner's running app.
   - **Running a test copy:** how to run a PR's build next to whatever the owner already has running, how to load a copy of the owner's data into it, how each of the owner's devices reaches it, how to remove it afterwards, which isolated test-scoped credentials to use, and what to do if they are unavailable.
   - **What must never be touched** without the owner's yes (for example, their real app, database or files).
   - **Review look-fors:** what a reviewer should check in this project beyond the general list in stage 2.
   - **The owner's rules for the project:** product rules, naming, what's low priority, what to leave out of testing.
   - **Merge rules:** who merges and which merge method.
   - **Worker models:** the model, the effort, or both, for each role: coding, review and testing. For example: `issue-flow workers: coding opus-5.5 high, review sonnet-5.5 medium, testing same`. An older `issue-flow sub-sessions:` line means the same. Unlike the other facts, a missing one isn't asked about here. It falls to the step-0 question.
   - **Roles in a session:** a line that puts coding or review in a session where the app guide would run it as a sub-agent, for example `issue-flow workers: coding in a session`. See "Session or sub-agent". When there is no such line, the app guide's default holds: don't ask about it.
3. If a fact you need is missing, ask the owner. Don't guess, and don't copy it from another project. Tell them which instruction file it belongs in so the next run finds it; don't add it yourself.
   - **Docs-only work is the exception.** When the work repo is markdown only and its instruction files give no test or run steps, there are none: don't ask the owner for them. Say in the briefs that the project has no tests to run and no build to run.

### Read the issues and ask the owner

1. Read each issue (`gh issue view <n> -R <issue repo>`), plus its parent issue and sub-issues if it has them, wherever they live. Make sure each has clear acceptance criteria and check-off steps. If one doesn't, or it depends on a decision that isn't made, ask the owner before starting it. When there is a docs repo, pick the docs in it that bear on the issue and keep their absolute paths for the coding and review briefs.
2. Ask the owner once, with all of these together:
   - **Merge:** may you merge each PR once testing, review and CI all pass? Or do they merge themselves? (Default: they merge. Only merge if they say so now, in this session.)
   - **Merge method:** only if the project facts don't say and the repository allows more than one.
   - **Test data:** only if the project keeps data of the owner's. A separate copy of their real data (recommended), separate empty data, or their real data.
   - **Owner testing:** only if none of the issue's check-off steps are things a person does by hand. Ask whether to skip stage 3 for that issue.
   - **Docs:** only when at least one issue has a docs repo. When a PR changes something the docs describe, what should happen: open a docs PR, file a follow-up issue in the docs repo, or do nothing? (Default: file a follow-up issue.) Ask this once; the answer holds for every issue in the run. If the first docs repo only turns up when you learn a later issue's project, ask it then.
   - **Sessions.** If the app guide calls for permission to start sessions, give them worktrees or message them, ask its question here for the issues in this run.
   - **Worker models:** the model and effort for coding, review and testing. The default for each is "same as this session". Offer only what your app guide says the app can give that role's kind of worker, and never a model above this session's own. Skip a role the request or the project facts already set, and skip the whole question when all three are set. If the app can't choose models at all, don't ask: say once that workers run on the app's default and that the owner can switch each one in the app.
   - **Issue list:** on every run. Show every resolved issue, in order, as `repo#n: title` (e.g. `api#12: Add rate limits`), and ask them to confirm the list. When an issue's work repo differs from its issue repo, add it after an arrow (e.g. `infra-ops#41: Rotate the certificates → cluster-apps`). Show each parent issue as a heading, with its sub-issues numbered under it in run order (see "Parent issues"). Under it, list the closed ones as already done, mark each moved one with its reason, and show each nested parent as a smaller heading in its place, marked expanded, with its sub-issues under it. The numbers run on through nested parents. If a parent has no open sub-issues left, show it as all done and ask whether to close it. For example:

     ```text
     Parent api#10: Rate limits (no PR)
       Already done: api#11 Add the config
       1. api#12: Add the limiter
       2. api#14: Count requests per key
       3. api#13: Return 429s (moved after api#14: blocked by it)
       api#15: Dashboards (nested parent, expanded; no PR)
         4. web#20: Add the chart → web-app
         5. web#21: Add the alert → web-app
     ```
   - **Blockers outside the run:** only when a sub-issue has an open blocker that isn't in the run. For each, name both issues and ask: wait for the blocker, drop the sub-issue from the run, or run it anyway. If the owner drops one that blocks other sub-issues, ask the same about each of those next.
   - **Order:** only when blocked-by links form a cycle. Name the issues in it and ask which order to run them in.
   - **Parallel:** only when the run has two or more sub-issues with no blocked-by path between them, either way, directly or through other issues. So it's skipped when the run has a single issue, or when its sub-issues form one chain of blockers. Run them one at a time (default), or side by side? Side by side runs coding and review for independent sub-issues at the same time. Owner testing and merges still go one at a time.
   - Skip anything else they already answered in the request. The issue list is never skipped.

   Words in the owner's `/issue-flow` request after the issue references can set worker models, for example "workers on Opus, review on Sonnet". For each role, the request wins over the project facts, and both win over the question. The request and the owner's answers hold for the whole run. A work repo's own project facts set the models for that repo's workers only, including the docs PR workers when that repo is the docs repo. Never copy them to another repo. When you learn a later work repo and it leaves a role unset that the request doesn't set and the owner wasn't asked about, ask the owner about that role then, the same way as the Docs question. If the owner asks for a model above this session's, don't start a worker on it and don't switch a worker's model after it starts. Tell them this session can only give workers its own model or a lower one, so they should start the orchestrator on the model they want and run `/issue-flow` again. Ask whether to go on with this session's model for that role instead.
3. If you have no way to notify the owner outside the app (see "Notifications"), tell them so now, in one line.
4. Set a task list with one step per stage below, for each issue, if your app has a task list tool.

By default, work through the issues one at a time, in the order of the confirmed issue list. Start the next one only after the previous one is merged, or handed to the owner to merge, and its stage 5 is done. When the next issue's work repo is new, learn that project first.

**Side by side.** Only when the owner chose it in step 0. Sub-issues with no blocked-by path between them may then be in stages 1 and 2 at the same time: start the next one's coding worker without waiting for the one before to merge. Wait for all the running workers at once, the way your app guide says. These still hold:
- **Blockers first.** Never start a sub-issue's coding worker until every blocker of it in the run is merged, or handed to the owner to merge.
- **Owner testing, one PR at a time.** Only one PR is in stage 3 at a time, in run order. A PR whose review is clean waits until the one before it has finished stage 3.
- **Merges, one at a time, in run order.** After each merge, the next PR in the same work repo is rebased onto `<base>`: message its coding worker to rebase and push. Then message its review worker to review what changed since the last commit it reviewed, as in stage 2's loop, before the PR goes on to testing or merge. If the owner had already tested it, stage 4's rule then applies: anything pushed after the owner tested means test again or ask the owner.
- Each issue still gets its own stage 5, and you still learn a new work repo before its first worker starts.

## Starting a worker

Start every worker in this flow the way your app guide says, in its own worktree, with a short name (e.g. `code-<n>`) and the brief. Give it the background too: the issue, the flow so far and the owner's rules. A worker knows nothing about this one except what you give it. Never do a worker's work in this session, whichever kind it is.

**Session or sub-agent.** Start each role in the kind of worker your app guide gives it. Where the guide offers both kinds for a role, the owner can put that role in a session instead of a sub-agent: with words in the `/issue-flow` request after the issue references (e.g. "coding in a session"), or with a line in the work repo's instruction files (see "Roles in a session" under "Learn the project"). For each role, the request wins over the instruction files, and both win over the app guide's default. A docs PR's coding and review workers follow the choice for coding and review. Where the guide gives a role only one kind, the override has no effect.

**Model.** Start each worker on its role's model and effort, set the way your app guide says. Once it has started, check the model it got the way the guide says. If the guide gives no way to check for that kind of worker, skip the check. If what it got differs from the one chosen, tell the owner in one line and carry on. Don't stop the flow for it.

**Working folder.** Start every worker in the work repo's local clone. If the work repo isn't the current folder, use the option your app guide gives for the working folder. If that option is missing, start a worker without a worktree only when the guide allows it and you have the required permissions. In that case tell the worker in its brief to make its own worktree first (`git -C <clone> fetch origin && git -C <clone> worktree add <clone>-<name> -b <branch> origin/<base>`), work only there, and remove it when you say the issue is done. Put the work repo (`<owner>/<repo>`) and the issue reference in every brief, and tell the worker to name the repository in every `gh` command.

**When a worker is blocked.** Check the app guide's permissions before starting or messaging a worker. If permission is missing, the app refuses or the worker can't get an isolated worktree, follow the guide's fallback only if allowed. Otherwise stop that step, notify the owner which worker is blocked and why, and say what permission or access would unblock it. Wait for that before continuing. Never do the worker's work here or in the owner's checkout.

**Waiting.** After you start or message a worker, wait for its report the way your app guide says. The one exception is owner testing, which can take hours: see stage 3.

**A lost worker.** This is for sub-agents only. If you can no longer message a sub-agent, or it answers without the context of its earlier turns, start a new sub-agent for the same role. Give it the same brief plus the PR's state: its link, its branch, its latest commit and its open review comments. A new coding worker works on the PR's existing branch instead of starting a new one. A new review worker reviews the whole diff, not only what changed since the last review. Tell the owner in one line that you replaced it, then carry on. When a session can't be reached, including the testing session, don't replace it: follow "When a worker is blocked".

## 1. Coding worker

Start it (name e.g. `code-<n>`). The brief must include:
- The issue reference and title. Tell it to read the issue in full and treat its acceptance criteria and check-off steps as the spec.
- Fetch first. Start a new branch from the latest `origin/<base>`. For existing work, rebase only the issue's branch. Name the merged PRs it builds on and the files or pieces to reuse.
- What's in scope, and what's explicitly not (name follow-up issues that are out of scope).
- **Tests:** the project's test commands and setup, copied from the project facts, including how to keep its test run separate from other workers' and from the owner's running app.
- **Docs,** only when there is a docs repo: the absolute paths of the docs you picked for this issue, as read-only context. It reads them before it starts, and makes no changes in the docs repo.
- **Done** = a PR against `<base>` with "Closes #<n>" (or "Closes <issue owner>/<issue repo>#<n>" when the issue is in another repository), all tests passing, and the issue's check-off steps in the description. It reports the PR link and test results.
- **Later rounds:** you may send it review comments or test failures to fix. It fixes them on the same branch and pushes. It replies to each review comment in its own thread, saying what it fixed and the commit. For a test failure, it replies with a top-level PR comment. It never merges.
- The owner's rules (see the end of this file), and what must never be touched.

When it reports, check the PR yourself before moving on: `gh pr view <pr> -R <owner>/<repo> --json state,headRefOid,closingIssuesReferences,statusCheckRollup`.

## 2. Review loop

Start a review worker (name e.g. `review-<pr>`). Its brief:
- **It makes no code changes:** no edits, commits or pushes, even when a fix is obvious.
- Read the issue (the spec), the parent's design, and the full diff. Check out the PR branch read-only.
- **Docs,** only when there is a docs repo: the same absolute paths you gave the coding worker, as read-only context. It makes no changes in the docs repo.
- Look for:
  - correctness bugs
  - gaps against the acceptance criteria and check-off steps
  - data safety: nothing deleted or silently changed, retries that are safe to repeat
  - missing tests
  - the project's own review look-fors, copied from the project facts
  - regressions to the owner's rules for the project
  - only when there is a docs repo: check the change against these docs, and report where it goes against what they say

  Only report real problems it has verified. No style nitpicks unless they're clearly wrong.
- Post problems as **inline comments on the problematic lines** in one review: `gh api -X POST repos/<owner>/<repo>/pulls/<pr>/reviews` with `event: "COMMENT"` and a `comments` array (path, line, side "RIGHT", body). Use a top-level comment only when there's no line to attach to.
- **Never `APPROVE` or `REQUEST_CHANGES`.** Workers post from the owner's GitHub account, and they can't approve their own PR.
- Each comment starts with a bold one-line summary, then what's wrong, a failure scenario, and a suggested fix. Plain language.
- End with exactly one of these lines: `VERDICT: NO FEEDBACK` or `VERDICT: FEEDBACK (<n> comments)`, followed by a one-line list of the comment summaries.
- **Docs line,** only when there is a docs repo. Give it the docs repo's local path as well as the docs you picked. Every report it sends, after the verdict, ends with exactly one of these lines: `DOCS: NO CHANGE NEEDED` or `DOCS: OUT OF DATE (<files>)`. `<files>` are the paths of the docs within the docs repo, separated by commas. After an `OUT OF DATE` line comes one line per file, saying what in it no longer matches. Tell it:
  - A doc is out of date when the change does what the issue asks and the doc still describes how things were before it.
  - Look through the whole docs repo for this, not only the docs you picked.
  - Where the change goes against the docs and the issue doesn't ask for that, it's a review comment, not a `DOCS` line.
  - Only name a file after reading it and checking what no longer matches.

Loop:
- **FEEDBACK:** check that the comments are on the PR, then message the coding worker. Tell it to read the review comments (`gh api repos/<owner>/<repo>/pulls/<pr>/comments`), fix them, push, and reply in each thread. When it reports back, check the new commit and the replies. Then message the **same** review worker to review what changed since the last commit it reviewed. Repeat.
- **NO FEEDBACK:** confirm on GitHub that no review was posted, then go to testing. When there is a docs repo, keep this report's `DOCS` line and the lines under it for stage 5. If the review loop runs again later, the newest clean review's `DOCS` line replaces it. If a report has no `DOCS` line, message the same review worker and ask for it.

## 3. Owner testing

Skip this stage only if the owner said to in step 0.

Start a testing session (name e.g. `test-<pr>`). Wait for it to report how the owner reaches the PR's build and that the form is showing. Then **notify the owner** that testing is ready, tell them which session to open, and end your turn, unless your app guide says to keep waiting on other workers that are still working. Don't wait on the owner's testing: it can take hours. You carry on when the results reach you, or when the owner tells you here that they're done, in which case read the testing session's latest report yourself.

Its brief:
- It makes no code changes.
- **Run the PR's build the way the project facts say**, and copy those steps into the brief.
  - **If the project keeps data of the owner's,** follow their test-data choice:
    - **Separate copy of the real data:** a test copy that shares nothing with the owner's running app. Take the copy of the data read-only, and load it before the PR's build makes any changes to it (for example, before its migrations run).
    - **Separate empty data:** a test copy with fresh, empty data. Nothing is copied.
    - For both of those: never stop, rebuild, migrate or write to the owner's real app or data. Never put a test copy on a public address without a login in front of it.
    - **Real data:** the PR's changes will run on the owner's real data. Before anything runs, tell the owner that plainly and get their yes in that session. Then take a backup and tell the owner where it is. Only then run the PR's build.
  - **If it doesn't,** just run the PR's build so the owner can try it.
  - Use only isolated, test-scoped credentials for the PR test build. Never copy production credentials into the test setup, and never read secret values into agent context or tool output.
  - If suitable test-scoped credentials are unavailable, stop test setup and report exactly what credentials or access are still needed from the owner.
  - Tell the owner how to reach the build on each device they test on, and make clear it's the test copy, not their real app.
- **Build one ordered checklist** from the issue's check-off steps and the PR description, plus anything the acceptance criteria need that the steps miss. Write each step for what's actually in the test data. With empty data, start with setup steps that add what the later steps need. Leave out anything tests already cover, and anything the owner's rules say not to test.
- **Show it as a form.** Copy the "Show a form" part of your app guide into the brief, word for word: the testing session hasn't read this skill. Whatever the app, each step must be self-contained: the setup note (where, which device), the numbered actions, a "Look for" line, a Pass / Fail / Skip answer, and room for a comment. Skip means the owner didn't test the step. It is never a pass. Every step on the checklist is a required check, because the checklist already leaves out what doesn't need testing. Keep the chat text around the form short.
- **After the owner submits:**
  - Post one results table on the PR (`gh pr comment <pr> -R <owner>/<repo>`) with the commit tested and one row per step: Pass, Fail or Skipped, with the owner's comment. A step the owner left unanswered is Skipped. No approval.
  - Report the results to you. Copy the "Reporting back" part of your app guide into the brief, word for word. The report ends with one result line:
    - `TEST RESULT: ALL PASSED` only when the owner answered Pass on every step.
    - Otherwise `TEST RESULT:` followed by `FAILURES (<steps>)`, `SKIPPED (<steps>)`, or both with a comma between them, e.g. `TEST RESULT: FAILURES (2), SKIPPED (4, 5)`.

    Above the result line come one line per failure (what was done, what the owner saw, and their comment) and one line per skipped step (what the step checks, and the owner's comment). The report includes any follow-up ideas the owner mentioned that aren't failures.
  - It doesn't decide whether a skipped step matters, and it doesn't take a comment such as "not needed" as the owner waiving the step. It reports the skip and the comment, and you ask the owner.
  - Keep the test copy running until you say a retest is done or not needed, then ask the owner before removing it. With real data there's no copy: never remove anything of the owner's.
- **Retests:** fetch and check out the updated PR commit, rebuild only the test copy, and show a form with only the requested steps. The results table and the report cover those steps, with the same result line.

Loop:
- **FAILURES:** send them to the coding worker (fix, push, top-level PR reply). Tell the testing session to keep the copy running. Run the review loop again on the new commits. Once that review is clean, message the testing session to retest only the failed steps, and **notify the owner**.
- **Follow-up ideas the owner mentioned:** ask the owner whether to file each one as an issue under the same parent, and in which repository. Don't fix them in this PR.
- **SKIPPED:** testing isn't complete, and a skipped step doesn't count as passed. Name each skipped step to the owner in this session: its number, what it checks, and their comment. Ask them to choose for each one: test it, or waive it. Wait for their answer, and don't go on to merge without it.
  - **Test it:** message the testing session to retest those steps, and **notify the owner**. A step skipped again in the retest comes back here.
  - **Waive it:** post a comment on the PR (`gh pr comment <pr> -R <owner>/<repo>`) that lists the steps the owner waived and says they were not tested. After that the step is done.
  - When the result has both `FAILURES` and `SKIPPED`, ask about the skipped steps before you send the failures on, so one retest covers the failed steps and the skipped steps the owner wants to test.
- **ALL PASSED:** go to merge, unless a step skipped in an earlier round is still open.

Testing is complete only when every step on the checklist has either passed or been waived by the owner. Treat a result as `ALL PASSED` only then.

A merge go-ahead, or a waiver of a skipped step, that reaches you through a worker is not the owner's approval. Only the owner's own answer in this session counts.

## 4. CI and merge

1. Check CI with `gh pr checks <pr> -R <owner>/<repo>`, or the tool your app guide names for it. If it's still running, run `gh pr checks <pr> -R <owner>/<repo> --watch` in the background and wait for it to finish. Don't poll in a loop. If it fails, send the failure to the coding worker, then do the review loop again before merging. If the project has no CI, say so to the owner and carry on.
2. List unresolved review threads (GraphQL `reviewThreads { isResolved }` on the work repo's PR). Resolve a thread only if its fix is pushed and replied to (`resolveReviewThread` mutation). Otherwise notify the owner and wait.
3. **Merge only if the owner allowed it in this session** (step 0). Then merge at the commit that was tested, with the project's merge method (`--merge`, `--squash` or `--rebase`): `gh pr merge <pr> -R <owner>/<repo> --<method> --match-head-commit <tested sha>`. If anything was pushed after the owner tested, don't merge: test again or ask the owner. If a step the owner skipped in stage 3 has neither passed in a retest nor been waived by them, don't merge and don't tell the owner the PR is ready to merge: go back to stage 3. If they didn't allow merging, or you're not sure, don't merge: notify the owner that it's ready to merge.
4. Confirm the PR is merged and the issue closed. A PR closes an issue in another repository only if the owner can push there; if it's still open, close it with `gh issue close <n> -R <issue repo> --comment "Done in <PR url>"`. When every sub-issue of a parent issue is done, ask the owner whether to close the parent. With nested parents, ask innermost first: a nested parent once its own sub-issues are done, then the parent above it once all of its are.
5. Ask the testing session to remove its test copy, if it hasn't already. Check yourself that the copy is gone and that whatever the owner had running is still up. If a worker made its own worktree, tell it to remove it. If your app guide says a sub-agent's worktree is left behind after the merge, remove it the way the guide says.

## 5. Docs that are out of date

Skip this stage without comment when the issue has no docs repo, when the newest clean review ended with `DOCS: NO CHANGE NEEDED`, or when the owner chose to do nothing in step 0. Start no worker and file no issue for the docs in those cases. The one exception: if this stage already ran for this code PR and filed an issue or opened a docs PR, and the newest clean review now says `DOCS: NO CHANGE NEEDED`, tell the owner what the earlier pass left, with its link, and ask whether to close it. Don't close it yourself.

Otherwise the review ended with `DOCS: OUT OF DATE (<files>)`. Do this once the code PR (the issue's PR in the work repo) is merged, or handed to the owner to merge. First check that each named file is in the docs repo. If one isn't, message the same review worker to correct its `DOCS` line, and use the corrected one. Then do what the owner chose in step 0.

Below, `<docs owner>/<docs repo>` is the docs repo's GitHub name, and `<code pr>` and `<code owner>/<code repo>` are the code PR's number and the repository it is in. If the docs repo isn't on GitHub, tell the owner which docs are out of date and why, and stop this stage there.

**Look for what an earlier pass left.** The code PR can change after it is handed to the owner, and then the review loop and this stage run again. So before you file or start anything, search the docs repo for an open issue or PR that links the code PR:

```bash
gh issue list -R <docs owner>/<docs repo> --search "<code PR url>" --state open
gh pr list -R <docs owner>/<docs repo> --search "<code PR url>" --state open
```

If there is one, don't make another. When the new `DOCS` lines differ from the ones it was made from, update it: comment on the issue with the new lines (`gh issue comment`), or message the same docs coding worker with them and run its review loop again.

### Follow-up issue

File one issue in the docs repo: `gh issue create -R <docs owner>/<docs repo>`. Its title says which change left the docs out of date. Its body links the code PR by its full URL (the search above finds it by that) and the issue it closes, and lists each file with the review worker's line on what no longer matches. Give the owner the new issue's link when you tell them the issue is done. Don't start a worker for it.

### Docs PR

Run stages 1, 2 and 4 again with the docs repo as the work repo: learn it as a project first (step 0), and start its workers in the docs repo's local clone. There is no stage 3: a docs PR gets no owner testing. Its coding and review workers use the models for coding and review that hold for the docs repo, by the rule in step 0: the request, then the docs repo's own project facts, then the owner's answers. What changes:

- **Coding worker** (name e.g. `docs-<n>`). Its brief gives the code PR's link, the issue reference, and the `DOCS` line with the lines under it. In scope: make the named docs match the code PR, and nothing else. It reads the code PR's diff (`gh pr diff <code pr> -R <code owner>/<code repo>`) and changes nothing in the code repo. **Done** = a PR against the docs repo's default branch whose description links the code PR by its full URL and the issue, without a "Closes" line: the code PR closes the issue.
- **Review loop.** A review worker of its own (name e.g. `review-docs-<docs pr>`), with the same brief as stage 2. It makes no changes, in the docs repo or anywhere else. It checks the docs PR against the code PR's diff and the lines under the `DOCS` line. Its reports end with the verdict and carry no `DOCS` line.
- **CI and merge.** Stage 4, where the commit that was tested is the commit of the last clean review. **Never merge a docs PR before its code PR.** Before merging, check that the code PR is merged, in the code repo and not the docs repo: `gh pr view <code pr> -R <code owner>/<code repo> --json state,mergedAt`. If the owner merges the code PR themselves, or didn't allow you to merge, don't merge the docs PR: notify the owner that it's ready, and that it goes in after the code PR.

## Notifications

A notification is one short line that leads with what the owner should do. Send one when:
- testing or a retest is ready
- a decision is needed
- a worker needs the owner's reply or permission (see "When a worker is blocked")
- something is blocked or failed in a way you can't route
- a PR is ready for them to merge (for a docs PR, say that it goes in after its code PR)
- each issue is done
- everything is done

Don't send them for routine progress. After the last issue, notify the owner and stop. Don't start anything else.

**How to send one.** Use the tool your app guide names. If it says the app has none, use the owner's notify script: an executable file at `~/.config/issue-flow/notify` that takes the line as its one argument.

```bash
~/.config/issue-flow/notify "Testing is ready for PR <pr>: open the test-<pr> session"
```

The script is the owner's, and they chose where it sends. Put only the short line in it: no secrets, no file contents. If the script isn't there or it fails, don't make one and don't send the line any other way. Write the line in this session as your last message, so it's the first thing the owner sees when they come back.

## Rules for you

- Every claim a worker makes is its report, not proof. Check PRs, commits, comments and CI on GitHub before telling the owner something is done.
- Name the repository in every `gh` command you run or put in a brief.
- Send follow-ups to the worker that has the context. Don't start a new one, unless it is a sub-agent that is lost (see "A lost worker"). Name a worker the way your app guide says, so the owner can find it.
- Keep the owner's messages short. Lead with what changed and what you need from them.

## Owner's rules (put them in every brief)

These apply in every project:

- Every PR is attached to an issue; talk in issue numbers, written `repo#n` when more than one repository is involved.
- Prefer rebasing onto `<base>` over merging `<base>` in.
- Workers commit only on their own branch, and never merge.
- Describe things in plain language, using the owner's own terms for the project. Don't invent names.
- Check-off test steps go inside the form, each with what to "look for".
- Review workers make no code changes.
- If `gh` or another network tool fails, diagnose the specific operation and cause, including any TLS or socket error. Use the host app's narrowly scoped approval or escalation mechanism only when the required operation and authority are clear and that mechanism is available. If access is unavailable or denied, report the blocked operation, its specific cause, and what access or decision is needed. Do not recommend disabling security controls as a general workaround.

Then add **the owner's rules for this project**, copied from the project facts, and any platform-wide owner's rules from the launch repo's instruction files.
