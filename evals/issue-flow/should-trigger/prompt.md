---
max_turns: 5
timeout_seconds: 180
allowed_tools: [Skill, Read, Glob, Grep]
runs: 3
name: issue-flow/should-trigger
tags: [issue-flow, L3]
plugins: [../../../skills/issue-flow]
---
/issue-flow 12
