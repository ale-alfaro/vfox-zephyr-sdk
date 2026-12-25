---@type file
local file = require('file')
---@type log
local log = require('log')
---@type http
local http = require('http')
---@type archiver
local archiver = require('archiver')
---@type semver
local semver = require('semver')
---@type cmd
local cmd = require('cmd')
local registry = require('registry')
local store = require('store')
local M = {}

local REPO_URL = "https://github.com/zephyrproject-rtos/sdk-ng"
local MIN_VERSION = "0.17.0"
-- The SDK only ships an LLVM/Clang toolchain from 1.0.0 onwards.
local LLVM_MIN_VERSION = "1.0.0"
local STORE_KEY = "zephyr_minimal_toolchains"

--- Release versions from the repo's git tags: no GitHub API, so no token and no rate limit.
--- The user's git config is ignored so an `insteadOf` rewrite (e.g. https -> ssh) can't reroute it.
---@return Version[]?
local function fetch_releases()
    local ok, out = pcall(cmd.exec, "git ls-remote --tags --refs " .. REPO_URL, {
        timeout = 60,
        env = { GIT_CONFIG_GLOBAL = "/dev/null", GIT_CONFIG_NOSYSTEM = "1", GIT_TERMINAL_PROMPT = "0" }
    })
    if not ok then
        log.warn(tostring(out))
        return nil
    end
    local versions = {}
    for tag in out:gmatch("refs/tags/(%S+)") do
        local version = tag:match("^v(%d+%.%d+%.%d+)$")
        if version and semver.compare(version, MIN_VERSION) >= 0 then
            versions[#versions + 1] = version
        end
    end
    return semver.sort(versions)
end

---@return Version[]
M.list_versions = function ()
    return store.fetch_versions(STORE_KEY, fetch_releases)
end

--- Raise unless `archive` matches the entry for `name` in the release's sha256.sum.
---@param version string
---@param name    string
---@param archive string
local function verify_checksum(version, name, archive)
    local sums = http.get({ url = REPO_URL .. "/releases/download/v" .. version .. "/sha256.sum" })
    local want = sums.status_code == 200 and (sums.body .. "\n"):match("(%x+)%s+" .. name:gsub("%p", "%%%0") .. "\n")
    if not want then
        error("No checksum for " .. name .. " in the release's sha256.sum status = " .. tostring(sums.status_code))
    end
    require("checksum").verify(archive, "sha256:" .. want)
end

--- Install a version of the Zephyr SDK toolchain.
--- 1. Downloads the minimal SDK archive (contains setup.sh + cmake files)
--- 2. Extracts it flat into install_path (--strip-components=1)
--- 3. Runs setup.sh to download the target's GNU toolchain, plus the SDK's LLVM with `llvm = true`
---@param ctx BackendInstallCtx The mise-provided install path
function M.install(ctx)
    local version, install_path, download_path, options = ctx.version, ctx.install_path, ctx.download_path, ctx.options
    local opts = options or {} ---@as ZephyrSdkToolOptions
    -- Without arguments setup.sh prompts for input, which hangs or fails under mise.
    if type(opts.target) ~= "string" then
        error('The zephyr tool requires a target option, e.g. target = "riscv64-zephyr-elf" or "all"')
    end

    version = version:gsub("^v", "")
    local ext = registry.os() == "windows" and ".7z" or ".tar.xz"
    local name = string.format("zephyr-sdk-%s_%s-%s_minimal%s", version, registry.os(), registry.arch(), ext)
    local url = string.format("%s/releases/download/v%s/%s", REPO_URL, version, name)
    local archive = file.join_path(download_path, name)
    log.info("Downloading minimal-zephyr-sdk " .. url)
    local ok, err = http.try_download_file({ url = url }, archive)
    if not ok then
        error("Download failed. Is " .. version
                .. " released for this platform? url = " .. url
                .. " err = " .. tostring(err))
    end
    verify_checksum(version, name, archive)
    archiver.decompress(archive, install_path, { strip_components = 1 })
    local setup_sh = file.join_path(install_path, "setup.sh")
    if not file.exists(setup_sh) then
        error("setup.sh not found after extraction" .. setup_sh)
    end
    log.debug("Running Zephyr SDK setup script" .. setup_sh)
    cmd.exec("chmod +x " .. setup_sh)
    local setup_cmd = { setup_sh, "-t", opts.target }
    if tostring(opts.llvm) == "true" then
        if semver.compare(version, LLVM_MIN_VERSION) < 0 then
            error("The llvm option requires Zephyr SDK >= " .. LLVM_MIN_VERSION .. " version = " .. version)
        end
        setup_cmd[#setup_cmd + 1] = "-l"
    end
    cmd.exec(table.concat(setup_cmd, " "), { timeout = 300 })
end

return M
