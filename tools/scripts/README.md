# Repository scripts

This directory contains repository-level setup and maintenance scripts. Each script should have one narrow purpose, document its side effects, and provide actionable diagnostics.

## `install-deps.sh`

Checks and, with approval, installs the pinned developer toolchains declared by the repository:

- **pnpm** — exact version from the root `package.json` `packageManager` field. Uses pnpm's official installer and places the binary in `PNPM_HOME/bin`.
- **Rust** — exact toolchain from root `rust-toolchain.toml`, including `rustfmt` and `clippy`.
- **Tauri system prerequisites** — checked only when `apps/desktop/src-tauri/Cargo.toml` exists. On Debian/Ubuntu, only missing Tauri 2 build packages are installed.
- **Tauri CLI** — remains a desktop-app-local dependency (for example, `@tauri-apps/cli`). The script does not install a global Tauri CLI.

The script does **not** install frontend/application dependencies, run `pnpm install`, install Node.js, install Android SDKs, or modify dependency lockfiles. pnpm 12 is distributed as a standalone executable and does not itself require Node.js.

### Usage

Run from the repository root through pnpm, or invoke the script directly from any directory inside the checkout:

~~~sh
pnpm run deps:install
pnpm run deps:install --yes
pnpm run deps:check
~~~

Use the first command in an interactive terminal, the second in a non-interactive setup, and the third for verification.


~~~sh
# Check and ask before installing missing prerequisites
tools/scripts/install-deps.sh

# Install missing prerequisites without prompts
tools/scripts/install-deps.sh --yes

# Check only; exits non-zero when a required tool is missing
tools/scripts/install-deps.sh --check

# Preview the actions without changing the machine
tools/scripts/install-deps.sh --dry-run

tools/scripts/install-deps.sh --help
~~~

Supported hosts are Linux and macOS. On Windows, run the script inside WSL2. Debian/Ubuntu Tauri libraries are installed automatically when applicable; other Linux distributions should follow the current [Tauri prerequisites](https://v2.tauri.app/start/prerequisites/).

### Behavior and safety

- Detects the installed version before installing and leaves correctly pinned tools untouched.
- Open a new terminal after first-time installation so the shell PATH changes written by pnpm and rustup are loaded.
- Uses repository pins rather than silently selecting whatever version is latest.
- Prompts before making changes unless `--yes` is supplied.
- Runs pnpm installation and version probes from temporary directories outside the checkout, so they cannot create or alter repository lockfiles.
- Does not run a system-wide package upgrade.
- Uses `sudo` only for applicable system package installation.
- `--check` and `--dry-run` never install or modify tools.
- Reports skipped or unavailable prerequisites and exits non-zero when setup is incomplete.

## Adding a script

1. Give the file a descriptive kebab-case name and one clear responsibility.
2. Prefer Bash with `set -Eeuo pipefail` for portable setup tasks; document any platform or shell constraints.
3. Include `--help` and document usage, prerequisites, side effects, and supported platforms here.
4. Check installed state before installing; make repeated runs idempotent.
5. Ask before privileged or destructive actions. Avoid broad upgrades and unrelated repository changes.
6. Do not add application dependencies or mutate lockfiles unless that is the script's explicit, documented purpose.
7. Test syntax, help, check/dry-run paths, and the actual installation path in a disposable environment.
8. Commit scripts as executable (Git mode `100755`) and update this README in the same change.
