# Domain Docs

This repo uses a single-context domain layout by default.

## Canonical Files

- `docs/architecture.md`: system structure and boundaries
- `docs/testing.md`: verification strategy
- `docs/adr/`: durable technical decisions
- `CONTEXT.md`: durable domain language, purpose, invariants, and stable priorities
- `docs/status.md`: short-lived current work state, open questions, and handoff notes
- `docs/agents/karpathy-guidelines.md`: behavioral guardrails for coding agents

Optional:

- `CONTEXT.md`: project-specific domain language and glossary
- `CONTEXT-MAP.md`: map to multiple contexts in a monorepo

## Agent Rule

Before substantial design, refactor, or feature work, agents should read the
relevant domain docs and ADRs.

Agents should not use `CONTEXT.md` or `docs/status.md` as full chat logs. Keep
`CONTEXT.md` stable and concise; keep `docs/status.md` fresh and temporary.
