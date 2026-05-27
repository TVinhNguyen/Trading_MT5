#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
SRC_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"

TARGET="."
DRY_RUN=0
FORCE=0
INSTALL_SKILLS=0
INSTALL_KARPATHY=0
INSTALL_CODEGRAPH=0
INIT_CODEGRAPH=0
INSTALL_SEMBLE=0
INSTALL_ECC=""

usage() {
  cat <<'EOF'
Usage:
  bootstrap-agentic-repo.sh --target /path/to/repo [options]

Options:
  --target PATH              Target repository path. Defaults to current dir.
  --dry-run                  Print actions without writing files or installing.
  --force                    Overwrite non-agent files after creating .bak files.
  --install-skills           Install Matt Pocock skills with npx.
  --install-karpathy-rules   Install Karpathy Claude plugin if claude exists.
  --install-codegraph        Install CodeGraph via npx.
  --init-codegraph           Run codegraph init -i in target repo.
  --install-semble           Install Semble with uv, pipx, or local venv.
  --install-ecc=plugin       Install ECC Claude plugin if claude exists.
  -h, --help                 Show this help.

Defaults are local-only and non-destructive. No network installs happen unless
an install flag is provided.
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] $*"
  else
    log "+ $*"
    "$@"
  fi
}

run_in_target_shell() {
  local command="$1"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] (cd $TARGET && $command)"
  else
    log "+ (cd $TARGET && $command)"
    (cd "$TARGET" && bash -lc "$command")
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      [[ $# -ge 2 ]] || die "--target requires a value"
      TARGET="$2"
      shift 2
      ;;
    --target=*)
      TARGET="${1#--target=}"
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --install-skills)
      INSTALL_SKILLS=1
      shift
      ;;
    --install-karpathy-rules)
      INSTALL_KARPATHY=1
      shift
      ;;
    --install-codegraph)
      INSTALL_CODEGRAPH=1
      shift
      ;;
    --init-codegraph)
      INIT_CODEGRAPH=1
      shift
      ;;
    --install-semble)
      INSTALL_SEMBLE=1
      shift
      ;;
    --install-ecc=*)
      INSTALL_ECC="${1#--install-ecc=}"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

if [[ "$DRY_RUN" -eq 0 ]]; then
  mkdir -p "$TARGET"
  TARGET="$(cd -- "$TARGET" && pwd -P)"
fi

copy_file() {
  local rel="$1"
  local src="$SRC_ROOT/$rel"
  local dst="$TARGET/$rel"

  [[ -f "$src" ]] || die "missing template file: $rel"

  if [[ "$(cd -- "$(dirname -- "$src")" && pwd -P)/$(basename -- "$src")" == "$(cd -- "$(dirname -- "$dst")" 2>/dev/null && pwd -P)/$(basename -- "$dst")" ]]; then
    log "skip self $rel"
    return
  fi

  if [[ -e "$dst" && "$FORCE" -eq 0 ]]; then
    log "skip existing $rel"
    return
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] copy $rel"
    return
  fi

  mkdir -p "$(dirname -- "$dst")"
  if [[ -e "$dst" && "$FORCE" -eq 1 ]]; then
    cp "$dst" "$dst.bak.$(date +%Y%m%d%H%M%S)"
  fi
  cp "$src" "$dst"
}

merge_agent_file() {
  local rel="$1"
  local src="$SRC_ROOT/$rel"
  local dst="$TARGET/$rel"
  local start="<!-- AGENTIC_TEMPLATE_START:$rel -->"
  local end="<!-- AGENTIC_TEMPLATE_END:$rel -->"

  [[ -f "$src" ]] || die "missing template file: $rel"

  if [[ "$(cd -- "$(dirname -- "$src")" && pwd -P)/$(basename -- "$src")" == "$(cd -- "$(dirname -- "$dst")" 2>/dev/null && pwd -P)/$(basename -- "$dst")" ]]; then
    log "skip self $rel"
    return
  fi

  if [[ ! -e "$dst" ]]; then
    copy_file "$rel"
    return
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] update managed block in $rel"
    return
  fi

  mkdir -p "$(dirname -- "$dst")"
  local block_file tmp_file
  block_file="$(mktemp)"
  tmp_file="$(mktemp)"

  {
    printf '%s\n' "$start"
    cat "$src"
    printf '%s\n' "$end"
  } > "$block_file"

  if grep -qF "$start" "$dst"; then
    awk -v start="$start" -v end="$end" -v block_file="$block_file" '
      BEGIN {
        while ((getline line < block_file) > 0) {
          block = block line "\n"
        }
      }
      $0 == start {
        printf "%s", block
        skip = 1
        next
      }
      $0 == end {
        skip = 0
        next
      }
      skip != 1 {
        print
      }
    ' "$dst" > "$tmp_file"
    mv "$tmp_file" "$dst"
  else
    {
      printf '\n\n%s\n' "$start"
      cat "$src"
      printf '%s\n' "$end"
    } >> "$dst"
  fi

  rm -f "$block_file" "$tmp_file"
}

scaffold_local_files() {
  log "Scaffolding local agentic template files into: $TARGET"

  merge_agent_file "AGENTS.md"
  merge_agent_file "CLAUDE.md"

  copy_file "CONTEXT.md"
  copy_file "agentic-template.config.example.toml"
  ensure_gitignore_entries
  copy_file "docs/architecture.md"
  copy_file "docs/status.md"
  copy_file "docs/testing.md"
  copy_file "docs/adr/0001-agentic-repo-template.md"
  copy_file "docs/adr/template.md"
  copy_file "docs/agents/issue-tracker.md"
  copy_file "docs/agents/triage-labels.md"
  copy_file "docs/agents/domain.md"
  copy_file "docs/agents/karpathy-guidelines.md"
  copy_file "docs/agents/workflows.md"
  copy_file "scripts/bootstrap-agentic-repo.sh"
  copy_file "scripts/verify.sh"
  copy_file ".github/workflows/agentic-ci.yml"

  if [[ "$DRY_RUN" -eq 0 ]]; then
    chmod +x "$TARGET/scripts/bootstrap-agentic-repo.sh" "$TARGET/scripts/verify.sh"
  fi
}

ensure_gitignore_entries() {
  local dst="$TARGET/.gitignore"
  local entries=(".venv-tools/" ".codegraph/")

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] ensure .gitignore contains ${entries[*]}"
    return
  fi

  touch "$dst"
  for entry in "${entries[@]}"; do
    if ! grep -qxF "$entry" "$dst"; then
      printf '%s\n' "$entry" >> "$dst"
    fi
  done
}

install_skills() {
  command -v npx >/dev/null 2>&1 || die "npx is required for --install-skills"
  run_in_target_shell "npx skills@latest add mattpocock/skills"
}

install_karpathy_rules() {
  log "Karpathy-style rules are already included in AGENTS.md and CLAUDE.md."
  if command -v claude >/dev/null 2>&1; then
    run_in_target_shell "claude plugin marketplace add --scope project multica-ai/andrej-karpathy-skills"
    run_in_target_shell "claude plugin install -s project andrej-karpathy-skills@karpathy-skills"
  else
    log "Claude CLI not found. Run later:"
    log "  claude plugin marketplace add --scope project multica-ai/andrej-karpathy-skills"
    log "  claude plugin install -s project andrej-karpathy-skills@karpathy-skills"
  fi
}

install_codegraph() {
  command -v npx >/dev/null 2>&1 || die "npx is required for --install-codegraph"
  run_in_target_shell "npx @colbymchenry/codegraph"
}

init_codegraph() {
  command -v codegraph >/dev/null 2>&1 || die "codegraph is required for --init-codegraph"
  run_in_target_shell "codegraph init -i"
}

install_semble() {
  local command_path="semble"
  if command -v uv >/dev/null 2>&1; then
    run "uv" "tool" "install" "semble[mcp]"
  elif command -v pipx >/dev/null 2>&1; then
    run "pipx" "install" "semble[mcp]"
  elif command -v python3 >/dev/null 2>&1; then
    run "python3" "-m" "venv" "$TARGET/.venv-tools/semble"
    run "$TARGET/.venv-tools/semble/bin/pip" "install" "semble[mcp]"
    command_path="$TARGET/.venv-tools/semble/bin/semble"
  else
    die "uv, pipx, or python3 is required for --install-semble"
  fi
  configure_mcp_server "semble" "$command_path" "[]"
  log "For Codex CLI, add this to ~/.codex/config.toml and restart Codex:"
  log "[mcp_servers.semble]"
  log "command = \"$command_path\""
  log "args = []"
}

configure_mcp_server() {
  local name="$1"
  local command_path="$2"
  local args_json="$3"
  local mcp_file="$TARGET/.mcp.json"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    log "[dry-run] configure .mcp.json server $name -> $command_path"
    return
  fi

  if ! command -v python3 >/dev/null 2>&1; then
    log "python3 not found; skipping automatic .mcp.json update for $name"
    log "Add this server manually to .mcp.json: $name -> $command_path"
    return
  fi

  python3 - "$mcp_file" "$name" "$command_path" "$args_json" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
name = sys.argv[2]
command = sys.argv[3]
args = json.loads(sys.argv[4])

if path.exists():
    try:
        data = json.loads(path.read_text())
    except json.JSONDecodeError:
        data = {}
else:
    data = {}

servers = data.setdefault("mcpServers", {})
servers[name] = {"type": "stdio", "command": command, "args": args}
path.write_text(json.dumps(data, indent=2) + "\n")
PY
}

install_ecc() {
  case "$INSTALL_ECC" in
    "")
      return
      ;;
    plugin)
      if command -v claude >/dev/null 2>&1; then
        run_in_target_shell "claude plugin marketplace add --scope project https://github.com/affaan-m/everything-claude-code"
        run_in_target_shell "claude plugin install -s project ecc@ecc"
      else
        log "Claude CLI not found. Run later:"
        log "  claude plugin marketplace add --scope project https://github.com/affaan-m/everything-claude-code"
        log "  claude plugin install -s project ecc@ecc"
      fi
      log "Do not also run manual/full ECC installers in the same environment."
      ;;
    *)
      die "unsupported ECC install mode: $INSTALL_ECC (supported: plugin)"
      ;;
  esac
}

scaffold_local_files

if [[ "$INSTALL_SKILLS" -eq 1 ]]; then
  install_skills
fi

if [[ "$INSTALL_KARPATHY" -eq 1 ]]; then
  install_karpathy_rules
fi

if [[ "$INSTALL_CODEGRAPH" -eq 1 ]]; then
  install_codegraph
fi

if [[ "$INIT_CODEGRAPH" -eq 1 ]]; then
  init_codegraph
fi

if [[ "$INSTALL_SEMBLE" -eq 1 ]]; then
  install_semble
fi

install_ecc

log "Done."
