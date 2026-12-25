# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

A mise backend plugin for the Zephyr SDK. It installs the Zephyr SDK toolchains (GNU/LLVM), the GNU Arm Embedded toolchain, and a `west` CLI shim powered by uv scripts (no venv needed).

## Commands

```bash
# Lint (steps in hk.pkl)
hk check                 # `hk fix` also formats

# Full tests: installs every tool and builds Zephyr samples in a temporary, isolated mise setup.
# Downloads several GB.
export MISE_GITHUB_TOKEN=$(mise token github --raw)
tests/run_test_local.sh    # latest and lts
tests/run_test.sh latest   # one version: latest | lts

# Local plugin testing
mise plugin link --force test-plugin .
mise cache clear
mise ls-remote test-plugin:arm
MISE_DEBUG=1 mise install test-plugin:arm@0.17.0

# Open a release PR
mise run release:new --dry-run
```

`run_test.sh` runs the tasks in `tests/workspace/mise-tasks/tests/` against `tests/workspace/mise.{latest,lts}.toml`. They cover `west`, `arm` and `gnuarmemb` (`latest` only), not `zephyr`.

## Lua Runtime

The plugin runs under mise's embedded **Lua 5.1**, not Lua 5.4. `.emmyrc.json` pins the checker to `Lua5.1`.

## Architecture

### Hooks

Mise calls the hooks in `hooks/`:
- `backend_list_tools.lua`, `backend_search_tools.lua` -- list the tools in the registry
- `backend_list_versions.lua` -- returns the registry entry's `versions`
- `backend_install.lua` -- runs `require(ctx.tool).install(ctx)`
- `backend_exec_env.lua` -- sets PATH, `ZEPHYR_SDK_INSTALL_DIR`, `GNUARMEMB_TOOLCHAIN_PATH`, etc.

### Tools

`lib/registry.lua` describes each tool and its versions (a static table or a function), and normalizes OS/arch names. Each key must match a `lib/<key>.lua` module exporting `install(ctx)`:
- `zephyr` -- Zephyr SDK: minimal archive plus its `setup.sh`. Requires the `target` option; `llvm = true` adds LLVM (SDK >= 1.0.0)
- `arm` -- `zephyr` with the target fixed to `arm-zephyr-eabi`
- `gnuarmemb` -- GNU Arm Embedded toolchain from Arm
- `west` -- the west shim

List static versions oldest first: mise resolves `latest` to the last one.

### Mise-provided globals and modules

Mise injects the globals `PLUGIN` (from `metadata.lua`) and `RUNTIME`.

Use its built-in modules via `require` before writing helpers: `cmd`, `http`, `json`, `archiver`, `file`, `log`, `semver`, `strings`, `checksum`. `log` functions don't format tables, so pass strings.

### Version caching

`lib/store.lua` caches the Zephyr SDK version list to a JSON file with a 12-hour TTL.

### West shim (PEP 723)

`bin/west` is a tracked uv script with inline dependency metadata, resolved by uv at runtime. `lib/west.lua` symlinks it into the install path, and regenerates it from `scripts/requirements-west.in` only if it is missing.

## Code Style

- luafmt formatting: 4-space indent, 120-char line width (`.luafmt.toml`)
- Unused args prefixed with `_`
- Type annotations in `types/mise-plugin.lua` and `types/lib.lua`
