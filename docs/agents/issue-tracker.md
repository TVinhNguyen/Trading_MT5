# Agent Issue Tracker

Record where issues live for this repo.

## Default

Use the project's existing issue tracker.

Recommended priority:

1. GitHub Issues if the repo has a GitHub remote.
2. GitLab Issues if the repo has a GitLab remote.
3. Local markdown under `.scratch/issues/` for private or early-stage repos.

## Local Markdown Format

If using local issues, create one markdown file per issue:

```text
.scratch/issues/0001-short-title.md
```

Each issue should include:

- Problem
- Desired outcome
- Acceptance criteria
- Verification command
- Notes or links

## Agent Rule

Agents must not silently switch issue trackers. If the issue tracker is unclear,
ask the user before creating issues.
