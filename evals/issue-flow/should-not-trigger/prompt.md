---
max_turns: 8
timeout_seconds: 180
allowed_tools: [Skill, Read, Glob, Grep]
runs: 3
name: issue-flow/should-not-trigger
tags: [issue-flow, L3]
plugins: [../../../skills/issue-flow]
---
Take issue 12 in this repository from plan to merged PR: start a coding session, then a review session and an owner-testing session, then merge it.
