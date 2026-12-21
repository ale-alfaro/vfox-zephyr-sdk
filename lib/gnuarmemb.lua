--- GNU Arm Embedded toolchain (`arm-none-eabi`).
---
Utils = Utils or require("utils")
--- Unlike the Zephyr SDK toolchains, this is maintained by Arm, versioned on
--- its own cadence (e.g. "14.2.rel1") and installed outside the SDK tree. It is
--- therefore modelled as a standalone tool rather than a `toolchain` alias.
---
--- Zephyr selects it with `ZEPHYR_TOOLCHAIN_VARIANT=gnuarmemb` and locates the
--- compiler via `GNUARMEMB_TOOLCHAIN_PATH` (the toolchain root, i.e. the
--- directory that contains `bin/arm-none-eabi-gcc`).
local M = {}

local DOWNLOAD_BASE = "https://gitlab.arm.com/api/v4/projects/10698/packages/generic/gnu-toolchain"

-- Versions surfaced by `ls-remote`. install() builds the download URL on demand
-- so any Arm-published version string also works, matching the requirement to
-- support gnuarmemb "regardless of version".
local KNOWN_VERSIONS = { "16.2.rel1" }

-- Arm names its host/arch tokens differently from the Zephyr SDK convention, so
-- map explicitly (keyed by Utils.os()/Utils.arch()).
local HOST_TOKENS = {
    linux = { x86_64 = "x86_64", aarch64 = "aarch64" },
    macos = { x86_64 = "darwin-x86_64", aarch64 = "darwin-arm64" },
    windows = { x86_64 = "mingw-w64-i686", aarch64 = "mingw-w64-i686" },
}

--- Resolve the Arm host token for the current platform.
---@return string
local function host_token()
    local os_name, arch = Utils.os(), Utils.arch()
    local token = (HOST_TOKENS[os_name] or {})[arch]
    if not token then
        Utils.fatal("Unsupported host for the gnuarmemb toolchain", { os = os_name, arch = arch })
    end
    return token
end

--- Archive basename (no extension) for a version on this host. Also the name of
--- the single top-level directory inside the archive, used to strip it away.
---@param version string
---@return string
local function asset_basename(version)
    return string.format("arm-gnu-toolchain-%s-%s-arm-none-eabi", version, host_token())
end

--- Full download URL for a version on this host.
---@param version string
---@return string
local function asset_url(version)
    local ext = (Utils.os() == "windows") and ".zip" or ".tar.xz"
    return Utils.fs.join_path(DOWNLOAD_BASE, version, asset_basename(version) .. ext)
end

local MONTHS = {
    Jan = 1,
    Feb = 2,
    Mar = 3,
    Apr = 4,
    May = 5,
    Jun = 6,
    Jul = 7,
    Aug = 8,
    Sep = 9,
    Oct = 10,
    Nov = 11,
    Dec = 12,
}

--- Arm publishes no release feed, so date each version by the artifact's Last-Modified header.
--- HTTP dates ("Tue, 15 Nov 1994 08:12:31 GMT") are converted to RFC 3339.
---@param ctx BackendListVersionsCtx
---@return BackendListVersionsResult
M.list_versions = function(ctx)
    local http = require("http")
    local out = {}
    -- local sorted_versions = Utils.semver.sort(KNOWN_VERSIONS)
    for _, version in ipairs(KNOWN_VERSIONS) do
        local resp = http.try_head({
            url = asset_url(version),
            headers = { ["User-Agent"] = "mise-plugin" },
        })
        local modified = resp and resp.headers and (resp.headers["Last-Modified"] or resp.headers["last-modified"])
        local d, mon, y, hms = (modified or ""):match("(%d+) (%a+) (%d+) (%d+:%d+:%d+)")
        if MONTHS[mon] then
            out[#out + 1] = {
                version = version,
                created_at = string.format("%s-%02d-%02dT%sZ", y, MONTHS[mon], tonumber(d), hms),
            }
        end
    end
    return { versions = out }
end

--- Download and extract the GNU Arm Embedded toolchain into install_path.
--- The archive nests everything under a single directory, which is stripped so
--- install_path becomes the toolchain root (the GNUARMEMB_TOOLCHAIN_PATH value).
---@param ctx BackendInstallCtx
function M.install(ctx)
    Utils.validate("ctx", ctx, "table")
    local version, install_path, download_path = ctx.version, ctx.install_path, ctx.download_path
    Utils.validate("version", version, "string")
    Utils.validate("install_path", install_path, "string")
    Utils.validate("download_path", download_path, "string")

    local url = asset_url(version)
    Utils.inf("Downloading GNU Arm Embedded toolchain", { version = version, url = url })
    local res = Utils.net.archived_asset_download(url, install_path, download_path, {
        name = asset_basename(version),
        strip_components = 1,
    })
    if not res then
        Utils.fatal("Failed to install the gnuarmemb toolchain", { version = version, url = url })
    end
    Utils.inf("Installed gnuarmemb toolchain at", { res = res })
end

return M
