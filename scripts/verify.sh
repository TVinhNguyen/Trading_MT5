#!/usr/bin/env bash
set -euo pipefail

CI_MODE=0

usage() {
  cat <<'EOF'
Usage:
  verify.sh [--ci]

Runs the strongest practical verification checks for the current repo.
The script is intentionally stack-aware and safe to use in generic templates.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ci)
      CI_MODE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'error: unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

ROOT="$(pwd -P)"
CHECKS_RUN=0

log() {
  printf '%s\n' "$*"
}

run_check() {
  CHECKS_RUN=$((CHECKS_RUN + 1))
  log "+ $*"
  "$@"
}

has_script() {
  local script_name="$1"
  [[ -f package.json ]] || return 1
  command -v node >/dev/null 2>&1 || return 1
  node -e "const p=require('./package.json'); process.exit(p.scripts && p.scripts['$script_name'] ? 0 : 1)"
}

run_node_checks() {
  [[ -f package.json ]] || return 0

  local pm="npm"
  if [[ -f pnpm-lock.yaml ]] && command -v pnpm >/dev/null 2>&1; then
    pm="pnpm"
  elif [[ -f yarn.lock ]] && command -v yarn >/dev/null 2>&1; then
    pm="yarn"
  elif ! command -v npm >/dev/null 2>&1; then
    log "skip node checks: npm/pnpm/yarn not found"
    return 0
  fi

  if has_script lint; then
    run_check "$pm" "run" "lint"
  fi
  if has_script typecheck; then
    run_check "$pm" "run" "typecheck"
  fi
  if has_script test; then
    run_check "$pm" "test"
  fi
}

run_python_checks() {
  if [[ ! -f pyproject.toml && ! -f setup.py && ! -d tests ]]; then
    return 0
  fi

  if command -v ruff >/dev/null 2>&1; then
    run_check ruff check .
  else
    log "skip ruff: command not found"
  fi

  if command -v mypy >/dev/null 2>&1; then
    run_check mypy .
  else
    log "skip mypy: command not found"
  fi

  if command -v pytest >/dev/null 2>&1; then
    run_check pytest
  elif [[ -d tests ]] && command -v python3 >/dev/null 2>&1; then
    run_check python3 -m unittest discover -s tests
  else
    log "skip python tests: pytest/python3 not available"
  fi

  if [[ -f .importlinter ]] && command -v lint-imports >/dev/null 2>&1; then
    run_check lint-imports
  fi
}

run_go_checks() {
  [[ -f go.mod ]] || return 0
  if command -v go >/dev/null 2>&1; then
    run_check go test ./...
    run_check go vet ./...
  else
    log "skip go checks: go not found"
  fi
}

run_rust_checks() {
  [[ -f Cargo.toml ]] || return 0
  if command -v cargo >/dev/null 2>&1; then
    run_check cargo fmt --check
    run_check cargo clippy --all-targets -- -D warnings
    run_check cargo test
  else
    log "skip rust checks: cargo not found"
  fi
}

run_dependency_boundary_checks() {
  if [[ -f dependency-cruiser.config.js || -f .dependency-cruiser.js ]]; then
    if command -v npx >/dev/null 2>&1; then
      run_check npx depcruise --validate .
    else
      log "skip dependency-cruiser: npx not found"
    fi
  fi
}

log "verifying $ROOT"

run_node_checks
run_python_checks
run_go_checks
run_rust_checks
run_dependency_boundary_checks

if [[ "$CHECKS_RUN" -eq 0 ]]; then
  log "no stack-specific checks detected"
fi

log "verification complete"
