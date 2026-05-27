# Agent Instructions

This file is the canonical rule surface for coding agents working in this repo.
Keep it short, operational, and easy to obey.

## Mission

- Understand the request and the existing code before changing files.
- Prefer the repo's existing architecture, naming, and tooling over inventing a
  new local style.
- Make small, reversible changes unless the user explicitly asks for a broader
  redesign.
- Preserve working behavior. If behavior changes, document why and verify it.

## Operating Rules

- Read `docs/architecture.md`, `docs/testing.md`, and relevant ADRs before
  substantial changes.
- Read `CONTEXT.md` for durable domain language, project purpose, invariants,
  and current stable priorities.
- Use `docs/status.md` for short-lived work state, open questions, next steps,
  and handoff notes. Keep it current and delete stale notes.
- Use `rg` for exact text search.
- Use CodeGraph for structural questions after it is initialized: definitions,
  callers, callees, impact, and symbol context.
- Use Semble for semantic code search when you know the concept but not the
  exact symbol or file.
- Do not modify generated files, secrets, vendored dependencies, or large data
  artifacts unless the task explicitly requires it.
- Do not store full chat transcripts, secrets, or long command logs in
  `CONTEXT.md` or `docs/status.md`.
- Do not run destructive git commands unless the user explicitly asks.
- Before finalizing implementation work, run the strongest practical subset of
  `scripts/verify.sh`.

## Karpathy-Style Agent Rules

This repo includes the upstream Karpathy-inspired guidance at
`docs/agents/karpathy-guidelines.md`. Treat it as required behavior for
non-trivial coding work:

- Do exactly the requested task; avoid opportunistic rewrites.
- Prefer simple, direct code over clever abstractions.
- Do not paper over uncertainty. Investigate or state the assumption.
- Never claim success without verification.
- If tests fail, fix the underlying cause or clearly report the blocker.
- Keep the human in control of scope, destructive actions, and external installs.

## Skill And Tool Router

Agents should choose tools and skills from user intent. The user should not need
to remember skill names for routine work.

- Unknown area: use CodeGraph for structure, Semble for semantic discovery, and
  ECC `codebase-onboarding` or `code-tour` when useful.
- Debug, error, or failing test: use a diagnosis/debugging workflow, inspect
  callers and data flow with CodeGraph, and add a regression test when practical.
- New feature: use `tdd` when behavior is clear; use `to-prd` or `to-issues`
  only when scope is broad enough to need planning artifacts.
- Refactor: use CodeGraph impact first, then ECC `refactor-cleaner` or
  `code-simplifier`; verify before and after.
- Review: use code-review/quality-gate behavior; prioritize bugs, regressions,
  missing tests, security risks, and API/contract drift.
- Architecture change: use `improve-codebase-architecture` or ECC
  `architecture-decision-records`; create/update ADRs for durable decisions.
- Frontend/UI: use design-system, accessibility, browser QA, or e2e-testing
  guidance only when the task touches UI.
- Stack-specific work: use only matching stack skills; do not load unrelated
  domain or language skills.

## Architecture Expectations

- Public interfaces must be documented.
- Cross-module dependencies must follow the architecture boundary notes.
- New decisions with lasting impact should get an ADR in `docs/adr/`.
- Tests should scale with risk: broader tests for shared logic, public APIs, data
  contracts, and user-facing behavior.

## Verification

Use:

```bash
scripts/verify.sh
```

If the repo has stack-specific commands, the script should detect and run them.
If a command cannot run because dependencies are missing, report that clearly.

## AI Workflow Docs

- Issue tracker conventions: `docs/agents/issue-tracker.md`
- Triage labels: `docs/agents/triage-labels.md`
- Durable project context: `CONTEXT.md`
- Current work status: `docs/status.md`
- Domain docs: `docs/agents/domain.md`
- Karpathy guidelines: `docs/agents/karpathy-guidelines.md`
- Agent workflows and optional tools: `docs/agents/workflows.md`

## Code Intelligence

- CodeGraph: structural symbol graph and impact analysis.
- Semble: semantic code search and MCP-friendly retrieval.
- `rg`: exact literal search.

If CodeGraph is not initialized, ask before running `codegraph init -i`.
