#!/usr/bin/env bash
# Install and verify the repository-pinned developer toolchains.
set -Eeuo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_ROOT="$(cd -- "${SCRIPT_DIR}/../.." && pwd)"
readonly PACKAGE_JSON="${REPO_ROOT}/package.json"
readonly RUST_TOOLCHAIN_FILE="${REPO_ROOT}/rust-toolchain.toml"

CHECK_ONLY=0
DRY_RUN=0
ASSUME_YES=0
MISSING=0
ERRORS=0
NODE_READY=0

if [[ -t 1 ]]; then
  GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'; BLUE=$'\033[34m'; RESET=$'\033[0m'
else
  GREEN=''; YELLOW=''; RED=''; BLUE=''; RESET=''
fi

log() { printf '%s\n' "$*"; }
ok() { printf '%s[ok]%s %s\n' "$GREEN" "$RESET" "$*"; }
note() { printf '%s[note]%s %s\n' "$BLUE" "$RESET" "$*"; }
warn() { printf '%s[missing]%s %s\n' "$YELLOW" "$RESET" "$*"; }
error() { printf '%s[error]%s %s\n' "$RED" "$RESET" "$*" >&2; }

usage() {
  cat <<'HELP'
Usage: tools/scripts/install-deps.sh [options]

Check or install the repository-pinned developer toolchains.
When the Tauri desktop project exists, this script also runs pnpm install after checking Node.js.

Options:
  --check       Check only; exit non-zero when a required tool is missing.
  --dry-run     Print planned installation actions without changing the machine.
  --yes, -y     Install missing prerequisites without interactive prompts.
  --help, -h    Show this help.

Without options, check prerequisites and ask before installing.
Supported hosts: Linux and macOS. On Windows, run the script inside WSL2.
HELP
}

while (($#)); do
  case "$1" in
    --check) CHECK_ONLY=1 ;;
    --dry-run) DRY_RUN=1 ;;
    --yes|-y) ASSUME_YES=1 ;;
    --help|-h) usage; exit 0 ;;
    *) error "Unknown option: $1"; usage >&2; exit 2 ;;
  esac
  shift
done

if (( CHECK_ONLY && DRY_RUN )); then
  error "--check and --dry-run cannot be combined."
  exit 2
fi

if [[ ! -f "$PACKAGE_JSON" || ! -f "$RUST_TOOLCHAIN_FILE" ]]; then
  error "Run from a complete EMRA checkout; package.json or rust-toolchain.toml is missing."
  exit 2
fi

PNPM_VERSION="$(sed -nE 's/.*"packageManager"[[:space:]]*:[[:space:]]*"pnpm@([^"]+)".*/\1/p' "$PACKAGE_JSON" | head -n 1)"
RUST_TOOLCHAIN="$(sed -nE 's/^[[:space:]]*channel[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$RUST_TOOLCHAIN_FILE" | head -n 1)"

[[ -n "$PNPM_VERSION" ]] || { error 'package.json must declare an exact "packageManager": "pnpm@x.y.z".'; exit 2; }
[[ -n "$RUST_TOOLCHAIN" ]] || { error 'rust-toolchain.toml must declare a toolchain channel.'; exit 2; }

readonly PNPM_HOME="${PNPM_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/pnpm}"
export PNPM_HOME
export PATH="${PNPM_HOME}/bin:$HOME/.cargo/bin:$PATH"

approve_and_run() {
  local description="$1"
  shift

  if (( CHECK_ONLY )); then
    warn "$description"
    MISSING=1
    return 0
  fi
  if (( DRY_RUN )); then
    note "Would install: $description"
    return 0
  fi
  if (( ! ASSUME_YES )); then
    if [[ ! -t 0 ]]; then
      error "Cannot prompt in a non-interactive shell; rerun with --yes to install $description."
      MISSING=1
      return 0
    fi
    local answer
    read -r -p "Install $description? [y/N] " answer
    case "$answer" in
      y|Y|yes|YES) ;;
      *) warn "Skipped: $description"; MISSING=1; return 0 ;;
    esac
  fi

  if "$@"; then
    ok "$description is installed/configured."
  else
    error "Installation failed: $description"
    ERRORS=1
  fi
}

require_curl() {
  if ! command -v curl >/dev/null 2>&1; then
    error "curl is required to install pnpm and rustup; install curl with your OS package manager and rerun."
    ERRORS=1
    return 1
  fi
}

install_pnpm() {
  require_curl || return 1
  mkdir -p "$PNPM_HOME"
  local installer_dir
  installer_dir="$(mktemp -d)"
  if ! (
    cd -- "$installer_dir"
    curl -fsSL https://get.pnpm.io/install.sh |
      env PNPM_HOME="$PNPM_HOME" PNPM_VERSION="$PNPM_VERSION" SHELL="${SHELL:-/bin/bash}" sh -
  ); then
    rm -rf "$installer_dir"
    return 1
  fi
  rm -rf "$installer_dir"
}

install_rustup() {
  require_curl || return 1
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
    sh -s -- -y --default-toolchain none
  # shellcheck disable=SC1091
  [[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"
  export PATH="$HOME/.cargo/bin:$PATH"
}

install_rust_toolchain() {
  rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal --component rustfmt --component clippy
}

install_rust_components() {
  rustup component add rustfmt clippy --toolchain "$RUST_TOOLCHAIN"
}

installed_pnpm_version() {
  local probe_dir version
  probe_dir="$(mktemp -d)"

  # pnpm 12 resolves the packageManager pin from the current project and
  # records that resolution in pnpm-lock.yaml. Probe a temporary copy so
  # this check never creates or changes a lockfile in the checkout.
  cp "$PACKAGE_JSON" "$probe_dir/package.json"
  if [[ -f "$REPO_ROOT/.npmrc" ]]; then
    cp "$REPO_ROOT/.npmrc" "$probe_dir/.npmrc"
  fi

  if ! version="$(cd -- "$probe_dir" && pnpm --version 2>/dev/null)"; then
    rm -rf "$probe_dir"
    return 1
  fi
  rm -rf "$probe_dir"
  printf '%s\n' "$version"
}

ensure_pnpm() {
  local installed
  installed="$(installed_pnpm_version || true)"
  if [[ "$installed" == "$PNPM_VERSION" ]]; then
    ok "pnpm $PNPM_VERSION"
    return
  fi

  approve_and_run "pnpm $PNPM_VERSION" install_pnpm
  installed="$(installed_pnpm_version || true)"
  if [[ "$installed" == "$PNPM_VERSION" ]]; then
    ok "pnpm $PNPM_VERSION is available."
  elif (( ! CHECK_ONLY && ! DRY_RUN && ! MISSING )); then
    error "Expected pnpm $PNPM_VERSION; found ${installed:-not found}. Check PNPM_HOME ($PNPM_HOME) and PATH."
    ERRORS=1
  fi
}

ensure_rust() {
  if ! command -v rustup >/dev/null 2>&1; then
    approve_and_run 'rustup (Rust toolchain manager)' install_rustup
  fi

  if ! command -v rustup >/dev/null 2>&1; then
    if (( CHECK_ONLY )); then
      warn "rustup and Rust $RUST_TOOLCHAIN"
      MISSING=1
    elif (( DRY_RUN )); then
      note "Would install Rust $RUST_TOOLCHAIN via rustup."
    elif (( ! MISSING )); then
      error "rustup is still unavailable; review the installer output and PATH."
      ERRORS=1
    fi
    return
  fi

  local installed_toolchains
  installed_toolchains="$(rustup toolchain list 2>/dev/null || true)"
  if ! grep -Eq "^$RUST_TOOLCHAIN([[:space:]-]|$)" <<<"$installed_toolchains"; then
    approve_and_run "Rust $RUST_TOOLCHAIN with rustfmt and clippy" install_rust_toolchain
  else
    local installed_components
    installed_components="$(rustup component list --toolchain "$RUST_TOOLCHAIN" --installed 2>/dev/null || true)"
    if ! grep -q '^rustfmt-' <<<"$installed_components" || ! grep -q '^clippy-' <<<"$installed_components"; then
      approve_and_run "rustfmt and clippy for Rust $RUST_TOOLCHAIN" install_rust_components
    else
      ok "Rust $RUST_TOOLCHAIN, rustfmt, and clippy"
    fi
  fi

  if (( CHECK_ONLY )); then
    if grep -Eq "^$RUST_TOOLCHAIN([[:space:]-]|$)" <<<"$installed_toolchains"; then
      ok "Rust $RUST_TOOLCHAIN toolchain is installed."
    else
      warn "Rust $RUST_TOOLCHAIN toolchain is not installed."
      MISSING=1
    fi
  elif (( ! DRY_RUN && ! MISSING )); then
    if cargo "+$RUST_TOOLCHAIN" --version >/dev/null 2>&1 &&
       rustc "+$RUST_TOOLCHAIN" --version >/dev/null 2>&1; then
      ok "cargo and rustc for Rust $RUST_TOOLCHAIN"
    else
      error "Rust $RUST_TOOLCHAIN is not ready; review rustup output and rerun."
      ERRORS=1
    fi
  fi
}

is_tauri_project() {
  [[ -f "$REPO_ROOT/apps/desktop/src-tauri/Cargo.toml" ]]
}

ensure_node_runtime() {
  if ! is_tauri_project; then
    return
  fi

  # Vite 8 (used by the Tauri frontend) supports Node 20.19+ or 22.12+.
  if ! command -v node >/dev/null 2>&1; then
    warn 'Node.js is required to install and build the Tauri frontend.'
    note 'Install Node.js 22.12+ (or 20.19+) from https://nodejs.org/en/download/, then rerun this script.'
    MISSING=1
    return
  fi

  if node -e 'const [major, minor] = process.versions.node.split(".").map(Number); const supported = (major === 20 && minor >= 19) || (major >= 22 && (major > 22 || minor >= 12)); process.exit(supported ? 0 : 1);'; then
    ok "Node.js $(node --version)"
    NODE_READY=1
  else
    warn "Node.js $(node --version) is too old for Vite 8."
    note 'Install Node.js 22.12+ (or 20.19+) from https://nodejs.org/en/download/, then rerun this script.'
    MISSING=1
  fi
}

install_workspace_dependencies() {
  (cd -- "$REPO_ROOT" && pnpm install)
}

generate_cargo_lockfile() {
  (cd -- "$REPO_ROOT" && cargo generate-lockfile)
}

ensure_cargo_lockfile() {
  if [[ -f "$REPO_ROOT/Cargo.lock" ]]; then
    ok 'Cargo workspace lockfile'
    return
  fi

  if ! command -v cargo >/dev/null 2>&1; then
    if (( CHECK_ONLY )); then
      warn 'Cargo.lock is missing and Cargo is unavailable.'
      MISSING=1
    elif (( DRY_RUN )); then
      note 'Would generate Cargo.lock after the Rust toolchain is available.'
    else
      error 'Cargo is unavailable; cannot generate the workspace lockfile.'
      ERRORS=1
    fi
    return
  fi

  approve_and_run 'Cargo workspace lockfile (cargo generate-lockfile)' generate_cargo_lockfile
}

ensure_workspace_dependencies() {
  if ! is_tauri_project || (( ! NODE_READY )); then
    return
  fi

  local tauri_cli="$REPO_ROOT/apps/desktop/node_modules/.bin/tauri"
  local vite_cli="$REPO_ROOT/apps/desktop/node_modules/.bin/vite"

  if [[ -x "$tauri_cli" && -x "$vite_cli" ]]; then
    ok 'Desktop frontend dependencies and local Tauri CLI'
    return
  fi

  approve_and_run 'JavaScript workspace dependencies (pnpm install)' install_workspace_dependencies

  if (( ! CHECK_ONLY && ! DRY_RUN && ! ERRORS )); then
    if [[ -x "$tauri_cli" && -x "$vite_cli" ]]; then
      ok 'Desktop frontend dependencies are installed.'
    else
      error 'Desktop Vite/Tauri executables are still missing; review pnpm output and rerun setup.'
      ERRORS=1
    fi
  fi
}

missing_apt_packages() {
  local package
  local missing=()
  for package in "$@"; do
    if ! dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q 'install ok installed'; then
      missing+=("$package")
    fi
  done
  if (("${#missing[@]}" > 0)); then
    printf '%s\n' "${missing[@]}"
  fi
}

install_tauri_apt_dependencies() {
  sudo apt-get update
  sudo apt-get install -y "$@"
}

ensure_tauri_prerequisites() {
  if ! is_tauri_project; then
    note 'Tauri prerequisites: not applicable yet; apps/desktop/src-tauri/Cargo.toml does not exist.'
    return
  fi

  case "$(uname -s)" in
    Linux)
      if command -v dpkg-query >/dev/null 2>&1 && command -v apt-get >/dev/null 2>&1; then
        local -a required=(build-essential curl wget file libxdo-dev libssl-dev libayatana-appindicator3-dev librsvg2-dev libwebkit2gtk-4.1-dev)
        local -a missing_packages=()
        mapfile -t missing_packages < <(missing_apt_packages "${required[@]}")
        if (("${#missing_packages[@]}" == 0)); then
          ok 'Tauri 2 Linux system libraries'
        else
          approve_and_run "Tauri 2 Linux system libraries (${missing_packages[*]})" install_tauri_apt_dependencies "${missing_packages[@]}"
        fi
      else
        note 'Tauri Linux dependencies need distro-specific installation; see https://v2.tauri.app/start/prerequisites/.'
        MISSING=1
      fi
      ;;
    Darwin)
      if xcode-select -p >/dev/null 2>&1; then
        ok 'Xcode Command Line Tools'
      else
        note 'Install Xcode Command Line Tools with: xcode-select --install'
        MISSING=1
      fi
      ;;
    *)
      note 'Review Tauri prerequisites for this operating system: https://v2.tauri.app/start/prerequisites/.'
      MISSING=1
      ;;
  esac

  ensure_node_runtime

  if [[ -f "$REPO_ROOT/apps/desktop/package.json" ]] &&
     grep -q '"@tauri-apps/cli"' "$REPO_ROOT/apps/desktop/package.json"; then
    ensure_workspace_dependencies
    if [[ -x "$REPO_ROOT/apps/desktop/node_modules/.bin/tauri" ]]; then
      "$REPO_ROOT/apps/desktop/node_modules/.bin/tauri" --version
    fi
  else
    note 'Tauri CLI is not declared in apps/desktop/package.json.'
    MISSING=1
  fi
}

case "$(uname -s)" in
  Linux|Darwin) ;;
  MINGW*|MSYS*|CYGWIN*)
    error 'Run this Bash installer inside WSL2 on Windows.'
    exit 2
    ;;
  *)
    error "Unsupported operating system: $(uname -s)."
    exit 2
    ;;
esac

log 'EMRA development prerequisites'
log "  pnpm:       $PNPM_VERSION"
log "  Rust:       $RUST_TOOLCHAIN"
log "  Repository: $REPO_ROOT"

ensure_pnpm
ensure_rust
ensure_cargo_lockfile
ensure_tauri_prerequisites

if (( ERRORS )); then
  error 'One or more prerequisite installations/checks failed.'
  exit 1
elif (( MISSING )); then
  if (( CHECK_ONLY )); then
    error 'Prerequisite check failed. Run tools/scripts/install-deps.sh to install missing tools.'
  else
    error 'Some prerequisites remain missing or were skipped.'
  fi
  exit 1
elif (( DRY_RUN )); then
  ok 'Dry run complete; no changes were made.'
elif (( CHECK_ONLY )); then
  ok 'All applicable prerequisites are installed.'
else
  ok 'Prerequisite setup complete.'
fi
