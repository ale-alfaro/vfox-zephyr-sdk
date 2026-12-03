---@class ZephyrTool
local M = {}

---@class M.toolchains: table<string, string>

local REPO_URL = "https://github.com/zephyrproject-rtos/sdk-ng"
local MIN_VERSION = "0.17.0"
-- The SDK only ships an LLVM/Clang toolchain from 1.0.0 onwards.
local LLVM_MIN_VERSION = "1.0.0"
-- Installed when the bare `zephyr-sdk` (toolchain) tool is used without any
-- toolchain option, so a plain install yields a usable GNU cross-compiler
-- instead of every toolchain (or none).
local DEFAULT_TARGET = "arm-zephyr-eabi"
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
    Utils.validate_ctx(ctx, "list-versions")
    return Utils.store.fetch_versions(STORE_KEY, fetch_releases)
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
local function gnu_bin(install_path, version, target)
    local root = Utils.semver.compare(version, "1.0.0") >= 0 and Utils.fs.join_path(install_path, "gnu") or install_path
    return Utils.fs.join_path(root, target, "bin")
end

--- Install a version of the Zephyr SDK toolchain.
--- 1. Downloads the minimal SDK archive (contains setup.sh + cmake files)
--- 2. Extracts it flat into install_path (--strip-components=1)
--- 3. Runs setup.sh to download the target's GNU toolchain, plus the SDK's LLVM with `llvm = true`
---@param ctx BackendInstallCtx The mise-provided install path
function M.install(ctx)
    Utils.validate_ctx(ctx, "install")
    local opts = ctx.options or {} ---@as ZephyrSdkToolOptions
    local version, install_path, download_path = ctx.version, ctx.install_path, ctx.download_path
    local llvm = tostring(opts.llvm) == "true" -- tool options arrive as strings
    if llvm and Utils.semver.compare(version, LLVM_MIN_VERSION) < 0 then
        Utils.fatal("The llvm option requires Zephyr SDK >= " .. LLVM_MIN_VERSION, { version = version })
    end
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
    local target = opts.target or DEFAULT_TARGET
    local cmd = string.format("%q -t %s%s", setup_sh, target, llvm and " -l" or "")

    local out = Utils.sh.exec(Utils.strings.split(cmd, " "), { fail = true, timeout = 300 })
    if out == nil then
        Utils.err("Running  " .. cmd .. " failed")
    end
    -- The SDK's gdb-py needs a host libpython it never ships; the `gdb-py` tool
    -- provides a working one under the same name, so drop these to keep PATH unambiguous.
    local bin = gnu_bin(install_path, version, target)
    Utils.sh.exec({ "rm", "-f", bin .. "/" .. target .. "-gdb-py", bin .. "/" .. target .. "-gdb-add-index-py" })
end

---@param ctx BackendExecEnvCtx
---@return EnvKey[] env_vars Array of {key, value} tables
function M.envs(ctx) -- luacheck: no unused args
    Utils.validate_ctx(ctx, "exec")
    local opts = ctx.options or {} ---@as ZephyrSdkToolOptions
    local version, install_dir = ctx.version, ctx.install_path
    -- Both GNU and LLVM ship inside the SDK root, so Zephyr only needs ZEPHYR_SDK_INSTALL_DIR
    -- plus the variant. SDK >= 1.0.0 namespaces it as `zephyr/<compiler>`; the default is gnu and
    -- a build picks the SDK's clang with -DZEPHYR_TOOLCHAIN_VARIANT=zephyr/llvm. Its bin stays
    -- off PATH so it never shadows a host clang.
    local variant = Utils.semver.compare(version, "1.0.0") >= 0 and "zephyr/gnu" or "zephyr"
    return {
        { key = "ZEPHYR_TOOLCHAIN_VARIANT", value = variant }, { key = "ZEPHYR_SDK_INSTALL_DIR", value = install_dir },
        { key = "PATH", value = gnu_bin(install_dir, version, opts.target) },
    }
end
return M
