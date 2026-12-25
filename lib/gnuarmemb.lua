--- GNU Arm Embedded toolchain (`arm-none-eabi`).
---
local log = require('log')
local file = require('file')
local http = require('http')
local archiver = require('archiver')
local registry = require('registry')
--- Unlike the Zephyr SDK toolchains, this is maintained by Arm, versioned on
--- its own cadence (e.g. "14.2.rel1") and installed outside the SDK tree. It is
--- therefore modelled as a standalone tool rather than a `toolchain` alias.
---
--- Zephyr selects it with `ZEPHYR_TOOLCHAIN_VARIANT=gnuarmemb` and locates the
--- compiler via `GNUARMEMB_TOOLCHAIN_PATH` (the toolchain root, i.e. the
--- directory that contains `bin/arm-none-eabi-gcc`).
local M = {}

local DOWNLOAD_BASE = "https://gitlab.arm.com/api/v4/projects/10698/packages/generic/gnu-toolchain"

-- Arm names its host/arch tokens differently from the Zephyr SDK convention.
local HOST_TOKENS = {
    linux = { x86_64 = "x86_64", aarch64 = "aarch64" },
    macos = { x86_64 = "darwin-x86_64", aarch64 = "darwin-arm64" },
    windows = { x86_64 = "mingw-w64-i686", aarch64 = "mingw-w64-i686" }
}

--- Resolve the Arm host token for the current platform.
---@return string
local function host_token()
    local os_name, arch = registry.os(), registry.arch()
    local token = (HOST_TOKENS[os_name] or {})[arch]
    if not token then
        error("Unsupported host for the gnuarmemb toolchain. os = " .. os_name .. " arch = " .. arch)
    end
    return token
end

--- Archive filename for a version on this host.
---@param version string
---@return string
local function asset_name(version)
    local ext = (registry.os() == "windows") and ".zip" or ".tar.xz"
    return string.format("arm-gnu-toolchain-%s-%s-arm-none-eabi%s", version, host_token(), ext)
end

--- Download and extract the GNU Arm Embedded toolchain into install_path.
--- The archive nests everything under a single directory, which is stripped so
--- install_path becomes the toolchain root (the GNUARMEMB_TOOLCHAIN_PATH value).
---@param ctx BackendInstallCtx
function M.install(ctx)
    local version, install_path, download_path = ctx.version, ctx.install_path, ctx.download_path

    local name = asset_name(version)
    local url = string.format("%s/%s/%s", DOWNLOAD_BASE, version, name)
    local archive = file.join_path(download_path, name)
    log.info("Downloading GNU Arm Embedded toolchain: version = " .. version .. " url = " .. url)
    local ok, err = http.try_download_file({ url = url }, archive)
    if not ok then
        error("Failed to download the gnuarmemb toolchain. url = " .. url .. " err = " .. tostring(err))
    end
    archiver.decompress(archive, install_path, { strip_components = 1 })
    log.info("Installed gnuarmemb toolchain at " .. install_path)
end

return M
