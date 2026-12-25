# zephyr-sdk

## Overview

A [mise](https://mise.jdx.dev/) backend plugin for the [Zephyr SDK](https://github.com/zephyrproject-rtos/sdk-ng) toolchain and other companion tools useful for Zephyr development

- `arm`: Zephyr SDK with the `arm-zephyr-eabi` toolchain
- `zephyr`: Zephyr SDK with the [target of your choice](#other-zephyr-sdk-targets)
- `gnuarmemb`: [GNU Arm Embedded toolchain](#gnu-arm-embedded)
- `west`: West with all its dependencies included

### Zephyr-SDK versions provided and Compatibility matrix with Zephyr Release

The Zephyr SDK versions are fetched on demand from the `zephyrproject-rtos/sdk-ng` release tags, so they are always up to date
with what is released officially by Zephyr. The plugin provides `0.17.0` and newer, and `lts` is an alias for `0.17.0`. You should
pick the toolchain according to the version of Zephyr in your workspace. Below is a summary of the [compatibility matrix](https://docs.google.com/spreadsheets/d/1wzGJLRuR6urTgnDFUqKk7pEB8O6vWu6Sxziw_KROxMA)

| version | 4.4.0 | 4.3.0 | 4.2.0 | 4.1.0 | 4.0.0 |
| ------- | ----- | ----- | ----- | ----- | ----- |
| 1.0.0+  | Y     | N     | N     | N     | N     |
| 0.17.0  | N     | Y     | Y     | Y     | Y     |

In short if you are using a Zephyr release older than 4.4 use the 0.17.0 toolchain version, otherwise use the 1.0.0 or newer.

---

## Usage

1. Install the plugin.

```sh
> mise plugin add zephyr-sdk https://github.com/ale-alfaro/vfox-zephyr-sdk.git
```

Once installed `zephyr-sdk` should show up as a backend

```sh
> mise plugin ls
zephyr-sdk
```

2. Add a toolchain and west as tools to your mise.local.toml

```sh
touch mise.local.toml
mise --env=local use zephyr-sdk:arm@0.17.0 # arm-zephyr-eabi-* tools
mise --env=local use zephyr-sdk:west # West python package + other required dependencies (`pyelftools`, `intelhex`, ...)
```

3. Build!

```bash
mise exec -- west build -p -b my/awesome/board path/to/your/app
```

---

## Alternative toolchains

### GNU Arm Embedded

```sh
mise use zephyr-sdk:gnuarmemb@16.2.rel1  # ZEPHYR_TOOLCHAIN_VARIANT=gnuarmemb
```

`gnuarmemb` is managed independently of the Zephyr SDK: its own download source
(Arm), version scheme (e.g. `16.2.rel1`), and install path. Only the latest
release of each major version is provided:

| major | version     |
| ----- | ----------- |
| 16    | `16.2.rel1` |
| 15    | `15.3.rel2` |
| 14    | `14.3.rel1` |
| 13    | `13.3.rel1` |

### LLVM (Zephyr v4.4.0+ only!)

Add or update your mise toml file:

```toml
"zephyr-sdk:arm" = { version = "latest", llvm = true }
```

Or if you haven't installed the tool yet, change the invocation to:

```sh
mise use "zephyr-sdk:arm@1.0.0[llvm=true]"
```

To build with the LLVM toolchain you must specify the `ZEPHYR_TOOLCHAIN_VARIANT` argument as a CMake variable

```bash
mise exec -- west build -p -b my/awesome/board path/to/your/app -- -DZEPHYR_TOOLCHAIN_VARIANT=zephyr/llvm
# OR set it in the west config for your workspace
west config --local build.cmake-args -- -DZEPHYR_TOOLCHAIN_VARIANT=zephyr/llvm
```

### Other Zephyr SDK targets

Always set `target`, either to a GNU toolchain name such as `riscv64-zephyr-elf` or to `all`:

```toml
"zephyr-sdk:zephyr" = { version = "latest", target = "riscv64-zephyr-elf" }
```
