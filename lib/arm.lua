local M = {}

--- Installs the Zephyr SDK with only the `arm-zephyr-eabi` GNU toolchain.
---@param ctx BackendInstallCtx The mise-provided install context
function M.install(ctx)
    local patched = ctx
    patched.options = patched.options or {}
    patched.options.target = 'arm-zephyr-eabi'
    return require('zephyr').install(patched)
end
return M
