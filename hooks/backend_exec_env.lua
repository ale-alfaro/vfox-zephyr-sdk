local function gnu_bin_paths(ctx, envs)
    local file = require("file") ---@as file
    local semver = require("semver") ---@as file
    local log = require("log") ---@as file
    local is_lts = semver.compare(ctx.version, "1.0.0") < 0
    local root = file.join_path(ctx.install_path, "gnu")
    if is_lts then
        root = ctx.install_path
        log.info("LTS supports only the Zephyr SDK toolchain")
        envs[#envs + 1] = { key = "ZEPHYR_TOOLCHAIN_VARIANT", value = "zephyr" }
    end
    if not file.exists(root) then
        error("Zephyr SDK GNU toolchain dir not found at " .. root)
    end
    local pat = file.join_path(root, "*", "bin")
    for _, tgt in ipairs(file.glob(pat)) do
        envs[#envs + 1] = { key = "PATH", value = tgt }
    end
    return envs
end
---@param ctx BackendExecEnvCtx
---@return BackendExecEnvResult
function PLUGIN:BackendExecEnv(ctx)
    if ctx.tool == "west" then
        return { env_vars = {} }
    end
    print("Preparing envs for tool: ", ctx.tool)
    local envs = { { key = "PATH", value = require('file').join_path(ctx.install_path, "bin") } }
    if ctx.tool == "gnuarmemb" then
        envs[#envs + 1] = { key = "GNUARMEMB_TOOLCHAIN_PATH", value = ctx.install_path }
    else
        envs[#envs + 1] = { key = "ZEPHYR_SDK_INSTALL_DIR", value = ctx.install_path }
        envs = gnu_bin_paths(ctx, envs)
    end
    print("Envs: ")
    for _, e in ipairs(envs) do
        print(e.key .. ' = ' .. e.value)
    end
    return { env_vars = envs }
end
