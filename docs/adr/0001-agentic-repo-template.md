# ADR 0001: Adopt Agentic Repo Template

## Status

Accepted

## Context

Coding agents perform better when a repository gives them stable rules,
architecture context, verification commands, workflow conventions, and code
intelligence tools.

The template must be reusable across projects and must not force global tool
installs or agent-specific lock-in.

## Decision

Adopt a layered template:

- Rules: `AGENTS.md` and `CLAUDE.md`
- Architecture: `docs/architecture.md`, `docs/testing.md`, ADRs
- Verification: `scripts/verify.sh` and CI workflow
- AI workflow: `docs/agents/*`
- Code intelligence: CodeGraph and Semble guidance

The template does not generate `.cursor/` files.

External tools are opt-in:

- Matt Pocock skills
- Karpathy-style rules
- ECC
- CodeGraph
- Semble

## Consequences

- Agents get a clear default workflow in every repo.
- Project-specific rules remain in control.
- New repos can adopt the template without accepting global installs.
- Teams must keep architecture and testing docs current for best results.
