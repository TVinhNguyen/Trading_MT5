# Claude Code Instructions

Claude Code should follow `AGENTS.md` as the canonical project rule file.

## Claude-Specific Notes

- Keep edits scoped to the user's request.
- Read `CONTEXT.md` for durable project context and `docs/status.md` for
  current work state when the task is substantial.
- Use `docs/architecture.md`, `docs/testing.md`, and ADRs as project context.
- Follow `docs/agents/karpathy-guidelines.md` for non-trivial coding work.
- Run `scripts/verify.sh` or the strongest practical subset before reporting
  implementation work as complete.
- If ECC is installed, do not combine multiple ECC install methods. Use one
  path only, preferably the plugin path recorded in `docs/agents/workflows.md`.

## Optional Skill Sources

- Matt Pocock skills: https://github.com/mattpocock/skills
- Karpathy-style rules: https://github.com/multica-ai/andrej-karpathy-skills
- ECC: https://github.com/affaan-m/everything-claude-code

Local project rules override generic external skill guidance.
