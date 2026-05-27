# Agent Workflows

This document records optional agent tooling and how to use it safely.

## Matt Pocock Skills

Source: https://github.com/mattpocock/skills

Install only when desired:

```bash
npx skills@latest add mattpocock/skills
```

Use these skills for PRDs, issues, triage, TDD, diagnosis, and architecture
improvement workflows.

Matt Pocock engineering skills expect `CONTEXT.md` for project/domain language
and `docs/adr/` for durable architectural decisions.

## Karpathy-Style Rules

Source: https://github.com/multica-ai/andrej-karpathy-skills

These rules are behavioral guardrails. They should be merged into local
`AGENTS.md` / `CLAUDE.md`, not used to replace project-specific instructions.
This repo keeps the per-project copy in `docs/agents/karpathy-guidelines.md`.

For Claude Code project-scope plugin install:

```bash
claude plugin marketplace add --scope project multica-ai/andrej-karpathy-skills
claude plugin install -s project andrej-karpathy-skills@karpathy-skills
```

## ECC

Source: https://github.com/affaan-m/everything-claude-code

ECC is useful for Claude Code workflows, but install it through exactly one path.
Do not stack plugin, manual, and marketplace installs in the same environment.

Recommended default:

```bash
./scripts/bootstrap-agentic-repo.sh --install-ecc=plugin
```

This repo has the Claude Code plugin installed at project scope as `ecc@ecc`.

Use ECC selectively. Do not ask agents to load or apply the whole ECC catalog for
ordinary work.

### Recommended ECC Defaults

Use these often:

- `codebase-onboarding`: understand an unfamiliar repo.
- `code-tour`: explain an area before editing it.
- `coding-standards`: establish or audit repo conventions.
- `architecture-decision-records`: create or update ADRs.
- `git-workflow`: prepare clean changes and review diffs.
- `context-budget`: keep long sessions from overloading context.
- `error-handling`: review failure paths.
- `eval-harness` or `ai-regression-testing`: when agent behavior itself needs tests.

Use these when the repo has matching stack:

- Python/API: `fastapi-patterns`, `python-review`, `database-migrations`.
- Frontend: `frontend-patterns`, `design-system`, `accessibility`, `browser-qa`, `e2e-testing`.
- Go/Rust/etc.: use only the matching language review/build/test skills.
- Security: `security-scan` or a security reviewer only when touching auth,
  secrets, payments, permissions, deployment, or data exposure.

Avoid by default:

- Domain-specific ECC skills unrelated to the project, such as healthcare,
  homelab, investor, billing, DeFi, mobile, or network skills.
- Multi-agent/council/loop workflows for small edits.
- Costly external-search workflows when local docs, CodeGraph, Semble, or `rg`
  are enough.

Good prompt pattern:

```text
Use ECC code-tour to explain docs/agents/workflows.md, then suggest a minimal edit.
```

```text
Use ECC architecture-decision-records to draft an ADR for adopting CodeGraph and Semble.
```

```text
Use ECC python-review only if this change touches Python code.
```

### Skill Router

You should not need to memorize ECC. Ask for the outcome; the agent should route
to the smallest useful skill set.

| User intent | Default routing |
|---|---|
| "Explain this area" | CodeGraph + Semble + ECC `code-tour` |
| "I am new to this repo" | ECC `codebase-onboarding` |
| "Fix this bug" | diagnose/debugging workflow + CodeGraph + regression test |
| "Build this feature" | `tdd`; add `to-prd`/`to-issues` only for broad scope |
| "Refactor this" | CodeGraph impact + ECC `refactor-cleaner` / `code-simplifier` |
| "Review this" | code-review + quality-gate + stack-specific reviewer if relevant |
| "Make an architecture decision" | `improve-codebase-architecture` + ECC `architecture-decision-records` |
| "Improve UI" | design-system + accessibility + browser/e2e QA when available |
| "Continue from last session" | read `docs/status.md`, then use `handoff` only when transferring to another session |

Avoid vague prompts like "use ECC for this." Prefer outcome prompts like:

```text
Review this change for regressions, missing tests, and unnecessary complexity.
```

## Context And Handoff

- Use `CONTEXT.md` for durable project memory: purpose, domain language,
  invariants, non-goals, architecture map, and stable priorities.
- Use `docs/status.md` for temporary state: current focus, recent progress, open
  questions, next steps, and handoff notes.
- Use the `handoff` skill to create a compact handoff document for another
  session. The skill writes to the OS temp directory by design.
- Do not store full chat transcripts, secrets, or long command logs in repo
  context files.

## CodeGraph

Source: https://github.com/colbymchenry/codegraph

Use for structural questions:

- Where is this symbol defined?
- What calls this function?
- What would break if this changes?
- What is the impact radius?

Initialize only after user approval:

```bash
codegraph init -i
```

## Semble

Source: https://github.com/MinishLab/semble

Use for semantic code search when exact names are unknown.

Install the CLI/MCP package:

```bash
pip install "semble[mcp]"
# or run without permanent install:
uvx --from "semble[mcp]" semble
```

This repo uses a local virtualenv install:

```bash
.venv-tools/semble/bin/semble search "authentication flow" .
.venv-tools/semble/bin/semble find-related path/to/file.py 42 .
```

Codex MCP example:

```toml
[mcp_servers.semble]
command = "/absolute/path/to/repo/.venv-tools/semble/bin/semble"
args = []
```

Claude Code reads `.mcp.json` in this repo. Codex reads `~/.codex/config.toml`,
so add the same `mcp_servers.semble` block there and restart Codex.

Do not confuse this with `henhagg/semple`, which is a simulation-based
inference project rather than an agent code-search tool.
