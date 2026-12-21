Utils = Utils or require("utils")
local M = {}

---@class M.toolchains: table<string, string>

local REPO_URL = "https://github.com/zephyrproject-rtos/sdk-ng"
local MIN_VERSION = "0.17.0"
-- The SDK only ships an LLVM/Clang toolchain from 1.0.0 onwards.
local LLVM_MIN_VERSION = "1.0.0"
-- Installed when the bare `zephyr-sdk` (toolchain) tool is used without any
-- toolchain option, so a plain install yields a usable GNU cross-compiler
-- instead of every toolchain (or none).
local STORE_KEY = "zephyr_minimal_toolchains"

--- Release versions from the repo's git tags: no GitHub API, so no token and no rate limit.
--- The user's git config is ignored so an `insteadOf` rewrite (e.g. https -> ssh) can't reroute it.
---@return table<Version, ToolchainBundle>?
local function fetch_releases()
    local out = Utils.sh.exec({ "git", "ls-remote", "--tags", "--refs", REPO_URL }, {
        timeout = 60,
        env = { GIT_CONFIG_GLOBAL = "/dev/null", GIT_CONFIG_NOSYSTEM = "1", GIT_TERMINAL_PROMPT = "0" },
    })
    if not out then
        return nil
    end
    local releases = {}
    for tag in out:gmatch("refs/tags/(%S+)") do
        if Utils.semver.check_version(tag, { version = { min = MIN_VERSION } }) then
            local version = tag:gsub("^v", "")
            releases[version] = { version = version }
        end
    end
    return releases
end

---@param ctx BackendListVersionsCtx
---@return string[] versions
M.list_versions = function(ctx)
    local versions = Utils.store.fetch_versions(STORE_KEY, fetch_releases)
    return { versions = Utils.semver.sort(versions), aliases = { lts = "0.17.0" } }
end

--- Raise unless `file` matches its entry in the release's sha256.sum.
---@param version string
---@param file    string
local function verify_checksum(version, file)
    local name = Utils.fs.basename(file)
    local sums = require("http").get({ url = REPO_URL .. "/releases/download/v" .. version .. "/sha256.sum" })
    local want = sums.status_code == 200 and (sums.body .. "\n"):match("(%x+)%s+" .. name:gsub("%p", "%%%0") .. "\n")
    if not want then
        Utils.fatal("No checksum for " .. name .. " in the release's sha256.sum", { status = sums.status_code })
    end
    require("checksum").verify(file, "sha256:" .. want)
end

--- SDK >= 1.0.0 nests the GNU toolchains under `gnu/`.
---@param install_path string
---@param version      string
---@param target       string
---@return string

--- Install a version of the Zephyr SDK toolchain.
--- 1. Downloads the minimal SDK archive (contains setup.sh + cmake files)
--- 2. Extracts it flat into install_path (--strip-components=1)
--- 3. Runs setup.sh to download the target's GNU toolchain, plus the SDK's LLVM with `llvm = true`
---@param ctx BackendInstallCtx The mise-provided install path
function M.install(ctx)
    local version, install_path, download_path, options = ctx.version, ctx.install_path, ctx.download_path, ctx.options
    Utils.validate("version", version, "string")
    Utils.validate("install_path", install_path, "string")
    Utils.validate("download_path", download_path, "string")
    Utils.validate("opts", options, "table", true)
    local opts = options or {} ---@as ZephyrSdkToolOptions

    version = version:gsub("^v", "")
    local root = "zephyr-sdk-" .. version
    local name = Utils.platform_create_string(root .. "_{os}-{arch}_minimal{ext}", {
        override = { ["{ext}"] = Utils.os() == "windows" and ".7z" or ".tar.xz" },
    })
    local url = string.format("%s/releases/download/v%s/%s", REPO_URL, version, name)
    local archive = Utils.fs.join_path(download_path, name)
    Utils.inf("Downloading minimal-zephyr-sdk", { url = url })
    local ok, err = Utils.net.download_with_progress(url, archive)
    if not ok then
        Utils.fatal("Download failed. Is " .. version .. " released for this platform?", { url = url, err = err })
    end
    verify_checksum(version, archive)
    Utils.net.decompress_strip_components(archive, install_path, root)
    local setup_sh = Utils.fs.join_path(install_path, "setup.sh")
    if not Utils.fs.path_exists(setup_sh, { type = "file" }) then
        Utils.fatal("setup.sh not found after extraction", { sdk_root = setup_sh })
    end
    Utils.dbg("Running Zephyr SDK setup script", { setup_sh = setup_sh })
    Utils.sh.chmod("+x", setup_sh)
    -- `arm` is shorthand for the registered triple it prefixes, `arm-zephyr-eabi`.
    -- local cmd = string.format("%q -t %s%s", setup_sh, target, llvm and " -l" or "")
    local cmd = { setup_sh }
    if type(opts.target) == 'string' then
        cmd[#cmd + 1] = '-t'
        cmd[#cmd + 1] = opts.target
    end
    if tostring(opts.llvm) == "true" then
        if Utils.semver.compare(version, LLVM_MIN_VERSION) < 0 then
            Utils.fatal("The llvm option requires Zephyr SDK >= " .. LLVM_MIN_VERSION, { version = version })
        end
        cmd[#cmd + 1] = "-l"
    end
    local out = Utils.sh.exec(cmd, { fail = true, timeout = 300 })
    if out == nil then
        Utils.err("Running  " .. cmd .. " failed")
    end
end

return M
