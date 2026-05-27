# Testing And Verification

This document defines how agents should prove work is complete.

## Verification Command

The default command is:

```bash
scripts/verify.sh
```

It should detect the stack and run the strongest practical checks available.

## Test Strategy

- Unit tests for pure logic and edge cases.
- Integration tests for database, API, file system, external service boundaries,
  or cross-module flows.
- Contract tests for public schemas, event payloads, CLI outputs, and API shapes.
- Regression tests for bugs before fixing them.
- Smoke tests for deployable services and critical workflows.

## Static Checks

Recommended by stack:

- Python: `ruff`, `mypy`, `pytest`, optional `import-linter`
- TypeScript/JavaScript: package lint script, typecheck script, test script
- Go: `go test ./...`, optional `go vet ./...`
- Rust: `cargo fmt --check`, `cargo clippy`, `cargo test`

## Boundary Checks

Boundary checks should be explicit. Prefer a small config or script over hidden
convention.

Examples:

- Python: import-linter contracts
- TypeScript: dependency-cruiser
- Go: package import checks with `go list`

## Acceptance Criteria

For each task, define:

- What behavior changed
- What behavior must remain unchanged
- Which command proves it
- Which known risk remains, if any

If verification cannot run, the final response must say exactly why.
